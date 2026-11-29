import Photos
import Vision
import UIKit

enum ScanError: Error { case permissionRevoked }

struct PhotoScanner {
    /// Photos analysed per scan. Older photos are skipped so memory and time stay bounded.
    static let imageCap = 4000
    static let largeVideoBytes: Int64 = 25 * 1024 * 1024 // 25 MB and larger
    static let similarThreshold: Float = 0.35
    static let similarWindow: TimeInterval = 30 * 60

    static func fileSize(_ asset: PHAsset) -> Int64 {
        let resources = PHAssetResource.assetResources(for: asset)
        let primary = resources.first { [.photo, .video, .fullSizePhoto, .fullSizeVideo].contains($0.type) } ?? resources.first
        return (primary?.value(forKey: "fileSize") as? NSNumber)?.int64Value ?? 0
    }

    private static func checkAuthorization() throws {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else { throw ScanError.permissionRevoked }
    }

    private static func thumbnail(for asset: PHAsset) -> CGImage? {
        let options = PHImageRequestOptions()
        options.isSynchronous = true
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false
        var result: CGImage?
        PHImageManager.default().requestImage(
            for: asset, targetSize: CGSize(width: 256, height: 256),
            contentMode: .aspectFit, options: options
        ) { image, _ in result = image?.cgImage }
        return result
    }

    func run(limit: Int = 0, skipping skip: Set<String>, progress: (Double) -> Void) throws -> ScanResult {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let all = PHAsset.fetchAssets(with: options)
        var result = ScanResult()
        result.total = all.count

        var analyzed: [(item: MediaItem, print: VNFeaturePrintObservation)] = []
        var analyzedCount = 0

        // If limit is 0, scan all photos without cap
        let effectiveCap = limit > 0 ? limit : Int.max

        for index in 0..<all.count {
            if Task.isCancelled { throw CancellationError() }
            
            // Report granular progress on every 5 assets
            if index % 5 == 0 || index == all.count - 1 {
                try Self.checkAuthorization()
                let fraction = Double(index + 1) / Double(max(all.count, 1))
                progress(fraction)
            }
            let asset = all.object(at: index)
            if skip.contains(asset.localIdentifier) { continue }

            let bytes = Self.fileSize(asset)
            var item = MediaItem(
                id: asset.localIdentifier, bytes: bytes,
                date: asset.creationDate, isFavorite: asset.isFavorite
            )

            if asset.mediaType == .video {
                if asset.mediaSubtypes.contains(.videoScreenRecording) {
                    result.cleanup[.recordings, default: []].append(item)
                } else if bytes >= Self.largeVideoBytes {
                    result.cleanup[.largeVideos, default: []].append(item)
                }
                continue
            }
            guard asset.mediaType == .image else { continue }
            if asset.mediaSubtypes.contains(.photoScreenshot) {
                result.cleanup[.screenshots, default: []].append(item)
                continue
            }
            guard analyzedCount < effectiveCap else { continue }
            analyzedCount += 1

            autoreleasepool {
                guard let cg = Self.thumbnail(for: asset) else { return }
                
                // 1. Blur detection
                if BlurDetector.isBlurry(cg) {
                    result.cleanup[.blurry, default: []].append(item)
                }
                
                // 2. Dark photos detection (luminance sampling)
                if DarkPhotoDetector.isDark(cg) {
                    result.cleanup[.darkPhotos, default: []].append(item)
                }

                // 3. Vision classification & feature prints
                let classify = VNClassifyImageRequest()
                let featurePrint = VNGenerateImageFeaturePrintRequest()
                let handler = VNImageRequestHandler(cgImage: cg)
                try? handler.perform([classify, featurePrint])
                if let observations = classify.results {
                    let labels = observations.map { (identifier: $0.identifier, confidence: $0.confidence) }
                    if let topic = TopicMapper.topic(for: labels) {
                        result.topics[topic, default: []].append(item)
                    }
                }
                if let print = featurePrint.results?.first {
                    item.groupID = nil
                    analyzed.append((item, print))
                }
            }
        }
        result.analyzed = analyzedCount

        let groups = SimilarityGrouper.group(
            count: analyzed.count,
            time: { analyzed[$0].item.date?.timeIntervalSince1970 ?? 0 },
            distance: { a, b in
                var distance: Float = .greatestFiniteMagnitude
                try? analyzed[a].print.computeDistance(&distance, to: analyzed[b].print)
                return distance
            },
            threshold: Self.similarThreshold,
            window: Self.similarWindow
        )
        for (groupID, members) in groups.enumerated() {
            let sorted = members.map { analyzed[$0].item }
            let keeper = sorted.first(where: \.isFavorite) ?? sorted.max { $0.bytes < $1.bytes }
            for var member in sorted {
                member.groupID = groupID
                member.isKeeper = member.id == keeper?.id
                result.cleanup[.similar, default: []].append(member)
            }
        }
        progress(1)
        return result
    }
}
