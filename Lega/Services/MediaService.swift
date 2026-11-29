import Photos
import AVFoundation
import UIKit

enum MediaError: LocalizedError {
    case noPermission, iCloudOnly, notEnoughSpace, notSmaller, exportFailed

    var errorDescription: String? {
        switch self {
        case .noPermission: tr("Photos access is off.")
        case .iCloudOnly: tr("This video is stored in iCloud. Download it in Photos first.")
        case .notEnoughSpace: tr("Not enough free space to compress this video.")
        case .notSmaller: tr("Compression would not make this video smaller, so it was left untouched.")
        case .exportFailed: tr("Compression failed. The original is untouched.")
        }
    }
}

struct VideoRow: Identifiable {
    let id: String
    let bytes: Int64
    let duration: TimeInterval
}

struct LiveRow: Identifiable {
    let id: String
    let bytes: Int64
    let videoBytes: Int64
}

enum MediaService {
    static let minimumVideoBytes: Int64 = 20 * 1024 * 1024

    static func videos(minBytes: Int = 20 * 1024 * 1024) -> [VideoRow] {
        let threshold = Int64(minBytes)
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.video.rawValue)
        var rows: [VideoRow] = []
        PHAsset.fetchAssets(with: options).enumerateObjects { asset, _, _ in
            let bytes = PhotoScanner.fileSize(asset)
            if bytes >= threshold {
                rows.append(VideoRow(id: asset.localIdentifier, bytes: bytes, duration: asset.duration))
            }
        }
        return rows.sorted { $0.bytes > $1.bytes }
    }

    static func livePhotos() -> [LiveRow] {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "(mediaSubtypes & %d) != 0", PHAssetMediaSubtype.photoLive.rawValue)
        var rows: [LiveRow] = []
        PHAsset.fetchAssets(with: PHAssetMediaType.image, options: options).enumerateObjects { asset, _, _ in
            let resources = PHAssetResource.assetResources(for: asset)
            let video = resources.first { $0.type == .pairedVideo }
            let videoBytes = (video?.value(forKey: "fileSize") as? NSNumber)?.int64Value ?? 0
            rows.append(LiveRow(id: asset.localIdentifier, bytes: PhotoScanner.fileSize(asset), videoBytes: videoBytes))
        }
        return rows
    }

    static func freeSpace() -> Int64 {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        return (try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?
            .volumeAvailableCapacityForImportantUsage ?? 0
    }

    /// Compresses one video. The original is only removed together with saving the result, in one
    /// Photos change, so declining the iOS prompt leaves the library exactly as it was.
    static func compress(id: String, qualityPreset: String = AVAssetExportPresetMediumQuality) async throws -> DeleteOutcome {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else {
            return .deleted(count: 0, bytes: 0)
        }
        let original = PhotoScanner.fileSize(asset)
        guard freeSpace() > Int64(Double(original) * 1.2) else { throw MediaError.notEnoughSpace }

        let avAsset = try await loadAVAsset(asset)
        let output = FileManager.default.temporaryDirectory.appendingPathComponent("lega-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: output) }

        guard let session = AVAssetExportSession(asset: avAsset, presetName: qualityPreset) else {
            throw MediaError.exportFailed
        }
        session.outputURL = output
        session.outputFileType = .mov
        session.shouldOptimizeForNetworkUse = false
        await withCheckedContinuation { continuation in
            session.exportAsynchronously { continuation.resume() }
        }
        guard session.status == .completed else { throw MediaError.exportFailed }

        let newBytes = (try? output.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? Int.max
        guard Int64(newBytes) < Int64(Double(original) * 0.9) else { throw MediaError.notSmaller }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                let create = PHAssetCreationRequest.forAsset()
                create.addResource(with: .video, fileURL: output, options: nil)
                create.creationDate = asset.creationDate
                create.location = asset.location
                create.isFavorite = asset.isFavorite
                PHAssetChangeRequest.deleteAssets([asset] as NSArray)
            }
            return .deleted(count: 1, bytes: original - Int64(newBytes))
        } catch {
            return PhotoAccess.isUserCancel(error) ? .cancelled : .failed(error.localizedDescription)
        }
    }

    private static func loadAVAsset(_ asset: PHAsset) async throws -> AVAsset {
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = false
        options.deliveryMode = .highQualityFormat
        return try await withCheckedThrowingContinuation { continuation in
            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
                if let avAsset {
                    continuation.resume(returning: avAsset)
                } else {
                    continuation.resume(throwing: MediaError.iCloudOnly)
                }
            }
        }
    }

    struct LiveResult { var converted = 0; var failed = 0; var cancelled = false; var savedBytes: Int64 = 0 }

    /// Replaces Live Photos with still copies, 25 at a time. Each batch is one Photos change
    /// (copies saved, originals deleted), so a declined prompt keeps that batch as it was.
    static func convertLive(rows: [LiveRow], progress: @MainActor (Int) -> Void) async -> LiveResult {
        var result = LiveResult()
        for start in stride(from: 0, to: rows.count, by: 25) {
            let batch = Array(rows[start..<min(start + 25, rows.count)])
            var payloads: [(asset: PHAsset, data: Data, row: LiveRow)] = []
            for row in batch {
                guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [row.id], options: nil).firstObject,
                      let data = await stillData(for: asset) else { result.failed += 1; continue }
                payloads.append((asset, data, row))
            }
            guard !payloads.isEmpty else { continue }
            do {
                try await PHPhotoLibrary.shared().performChanges {
                    for payload in payloads {
                        let create = PHAssetCreationRequest.forAsset()
                        create.addResource(with: .photo, data: payload.data, options: nil)
                        create.creationDate = payload.asset.creationDate
                        create.location = payload.asset.location
                        create.isFavorite = payload.asset.isFavorite
                    }
                    PHAssetChangeRequest.deleteAssets(payloads.map(\.asset) as NSArray)
                }
                result.converted += payloads.count
                result.savedBytes += payloads.reduce(0) { $0 + $1.row.videoBytes }
                await progress(result.converted)
            } catch {
                if PhotoAccess.isUserCancel(error) { result.cancelled = true; return result }
                result.failed += payloads.count
            }
        }
        return result
    }

    private static func stillData(for asset: PHAsset) async -> Data? {
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = false
        options.version = .current
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, _ in
                continuation.resume(returning: data)
            }
        }
    }
}


struct PhotoCompressRow: Identifiable {
    let id: String
    let bytes: Int64
    let date: Date?
}

extension MediaService {
    static let minimumPhotoBytes: Int64 = 4 * 1024 * 1024 // 4 MB and larger

    static func largePhotos(minBytes: Int = 4 * 1024 * 1024) -> [PhotoCompressRow] {
        let threshold = Int64(minBytes)
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        var rows: [PhotoCompressRow] = []
        PHAsset.fetchAssets(with: options).enumerateObjects { asset, _, _ in
            let bytes = PhotoScanner.fileSize(asset)
            if bytes >= threshold && !asset.mediaSubtypes.contains(.photoScreenshot) {
                rows.append(PhotoCompressRow(id: asset.localIdentifier, bytes: bytes, date: asset.creationDate))
            }
        }
        return rows.sorted { $0.bytes > $1.bytes }
    }

    /// Compresses a photo at the given quality and optional max dimension, saves to library, optionally deletes original.
    static func compressPhoto(
        id: String,
        quality: Double = 0.75,
        maxDimension: Int = 0,
        keepCopy: Bool = false,
        deleteOriginal: Bool = true
    ) async throws -> (original: Int64, compressed: Int64) {
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
        guard let asset = assets.firstObject else { throw MediaError.noPermission }
        let originalBytes = PhotoScanner.fileSize(asset)

        let options = PHImageRequestOptions()
        options.isSynchronous = false
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = false

        let image: UIImage? = await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: PHImageManagerMaximumSize,
                contentMode: .aspectFit,
                options: options
            ) { img, _ in
                continuation.resume(returning: img)
            }
        }

        // Downscale if maxDimension is set
        guard let baseImage = image else { throw MediaError.exportFailed }
        var finalImage = baseImage
        if maxDimension > 0 {
            let longest = max(baseImage.size.width, baseImage.size.height)
            if longest > CGFloat(maxDimension) {
                let scale = CGFloat(maxDimension) / longest
                let newSize = CGSize(width: baseImage.size.width * scale, height: baseImage.size.height * scale)
                let renderer = UIGraphicsImageRenderer(size: newSize)
                finalImage = renderer.image { _ in baseImage.draw(in: CGRect(origin: .zero, size: newSize)) }
            }
        }

        guard let compressedData = finalImage.jpegData(compressionQuality: quality) else {
            throw MediaError.exportFailed
        }

        let compressedBytes = Int64(compressedData.count)
        guard compressedBytes < originalBytes else {
            throw MediaError.notSmaller
        }

        // Save compressed photo to library
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.addResource(with: .photo, data: compressedData, options: nil)
        }

        // Delete original if requested
        if deleteOriginal {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets([asset] as NSArray)
            }
        }

        return (original: originalBytes, compressed: compressedBytes)
    }
}
