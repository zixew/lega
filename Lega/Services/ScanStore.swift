import Photos
import SwiftUI

enum DeleteOutcome: Equatable {
    case deleted(count: Int, bytes: Int64)
    case cancelled
    case failed(String)
}

enum PhotoAccess {
    /// Returns true when the app may read the library, fully or in part.
    static func ensure() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return status == .authorized || status == .limited
    }

    static func isUserCancel(_ error: Error) -> Bool {
        let ns = error as NSError
        return (ns.domain == PHPhotosErrorDomain && ns.code == PHPhotosError.userCancelled.rawValue)
            || (ns.domain == NSCocoaErrorDomain && ns.code == NSUserCancelledError)
    }

    /// Deletes assets. iOS shows its own confirmation, which the user may decline.
    static func delete(ids: [String]) async -> DeleteOutcome {
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        guard assets.count > 0 else { return .deleted(count: 0, bytes: 0) }
        var bytes: Int64 = 0
        assets.enumerateObjects { asset, _, _ in bytes += PhotoScanner.fileSize(asset) }
        let count = assets.count
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets)
            }
            return .deleted(count: count, bytes: bytes)
        } catch {
            return isUserCancel(error) ? .cancelled : .failed(error.localizedDescription)
        }
    }
}

@MainActor
final class ScanStore: ObservableObject {
    enum Phase: Equatable { case idle, denied, scanning, done, failed(String) }

    @Published private(set) var phase = Phase.idle
    @Published private(set) var progress = 0.0
    @Published private(set) var isLimited = false
    @Published private(set) var result = ScanResult.empty
    @Published var selected = Set<String>()
    @Published private(set) var isDeleting = false

    private var task: Task<Void, Never>?

    var totalClutterBytes: Int64 {
        var seen = Set<String>()
        var sum: Int64 = 0
        for category in CleanCategory.allCases {
            for item in result.items(category) where !item.isKeeper && !item.isFavorite {
                if !seen.contains(item.id) {
                    seen.insert(item.id)
                    sum += item.bytes
                }
            }
        }
        return sum
    }

    var reclaimable: Int64 {
        let map = result.lookup()
        let selectedBytes = selected.reduce(0) { $0 + (map[$1]?.bytes ?? 0) }
        return max(selectedBytes, totalClutterBytes)
    }

    func scan() {
        guard phase != .scanning else { return }
        phase = .scanning
        progress = 0
        task = Task { [weak self] in
            guard let self else { return }
            let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            guard status == .authorized || status == .limited else {
                self.phase = .denied
                return
            }
            self.isLimited = status == .limited
            let skip = SensitiveStore.shared.ids
            let scanLimit = UserDefaults.standard.integer(forKey: "lega.scan.limit")
            let outcome: Result<ScanResult, Error> = await Task.detached(priority: .userInitiated) {
                do {
                    let value = try PhotoScanner().run(limit: scanLimit, skipping: skip) { fraction in
                        Task { @MainActor [weak self] in self?.progress = fraction }
                    }
                    return .success(value)
                } catch {
                    return .failure(error)
                }
            }.value
            switch outcome {
            case .success(let value):
                self.result = value
                self.selected = Self.defaultSelection(for: value)
                self.phase = .done
                ScanHistoryStore.shared.record(value)
                LegaHaptic.success()
            case .failure(let error):
                self.result = .empty
                self.selected = []
                if error is CancellationError {
                    self.phase = .idle
                } else if let scanError = error as? ScanError, scanError == .permissionRevoked {
                    self.phase = .denied
                } else {
                    self.phase = .failed(error.localizedDescription)
                }
            }
        }
    }

    func cancel() {
        task?.cancel()
    }

    static func defaultSelection(for result: ScanResult) -> Set<String> {
        var ids = Set<String>()
        for category in CleanCategory.allCases where category.preselect {
            for item in result.items(category) where !item.isKeeper && !item.isFavorite {
                ids.insert(item.id)
            }
        }
        return ids
    }

    func toggle(_ item: MediaItem) {
        guard !item.isKeeper else { return }
        if selected.contains(item.id) { selected.remove(item.id) } else { selected.insert(item.id) }
    }

    func set(_ items: [MediaItem], selected value: Bool) {
        for item in items where !item.isKeeper {
            if value { selected.insert(item.id) } else { selected.remove(item.id) }
        }
    }

    func markSensitive(_ id: String) {
        SensitiveStore.shared.toggle(id)
        guard SensitiveStore.shared.ids.contains(id) else { return }
        selected.remove(id)
        for category in CleanCategory.allCases {
            result.cleanup[category]?.removeAll { $0.id == id }
        }
        for topic in Topic.allCases {
            result.topics[topic]?.removeAll { $0.id == id }
        }
    }

    func favoritesInSelection(_ ids: Set<String>) -> Int {
        let map = result.lookup()
        return ids.filter { map[$0]?.isFavorite == true }.count
    }

    func delete(ids: Set<String>) async -> DeleteOutcome {
        guard !isDeleting, !ids.isEmpty else { return .cancelled }
        isDeleting = true
        defer { isDeleting = false }
        let outcome = await PhotoAccess.delete(ids: Array(ids))
        if case .deleted = outcome {
            for category in CleanCategory.allCases {
                result.cleanup[category]?.removeAll { ids.contains($0.id) }
            }
            for topic in Topic.allCases {
                result.topics[topic]?.removeAll { ids.contains($0.id) }
            }
            selected.subtract(ids)
        }
        return outcome
    }
}
