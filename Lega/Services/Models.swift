import SwiftUI
import Photos

enum CleanCategory: String, CaseIterable, Identifiable {
    case blurry, screenshots, recordings, similar, largeVideos, darkPhotos, nightShots
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .blurry: "Blurry photos"
        case .screenshots: "Screenshots"
        case .recordings: "Screen recordings"
        case .similar: "Duplicates and similar"
        case .largeVideos: "Large videos"
        case .darkPhotos: "Dark photos"
        case .nightShots: "Night shots"
        }
    }
    var displayTitle: String {
        titleString
    }
    var titleString: String {
        switch self {
        case .blurry: "Foto buram"
        case .screenshots: "Tangkapan layar"
        case .recordings: "Rekaman layar"
        case .similar: "Foto duplikat & mirip"
        case .largeVideos: "Video ukuran besar"
        case .darkPhotos: "Foto gelap"
        case .nightShots: "Foto malam"
        }
    }
    var hint: LocalizedStringKey {
        switch self {
        case .blurry: "Out of focus or shaken"
        case .screenshots: "Old captures you no longer need"
        case .recordings: "Videos of your screen"
        case .similar: "Keeps the best shot in each set"
        case .largeVideos: "25 MB and larger"
        case .darkPhotos: "Underexposed and very dark"
        case .nightShots: "Night mode captures for review"
        }
    }
    var symbol: String {
        switch self {
        case .blurry: "camera.metering.unknown"
        case .screenshots: "iphone.gen3"
        case .recordings: "record.circle"
        case .similar: "square.on.square"
        case .largeVideos: "film"
        case .darkPhotos: "moon.fill"
        case .nightShots: "moon.stars"
        }
    }
    /// Categories that are safe to preselect. Videos and night shots need a human look first.
    var preselect: Bool {
        switch self {
        case .blurry, .screenshots, .recordings, .similar, .darkPhotos: true
        case .largeVideos, .nightShots: false
        }
    }
}

enum Topic: String, CaseIterable, Identifiable {
    case people, pets, food, outdoors, documents
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .people: "People"
        case .pets: "Pets"
        case .food: "Food"
        case .outdoors: "Outdoors and travel"
        case .documents: "Documents"
        }
    }
    var displayTitle: String {
        switch self {
        case .people: "People"
        case .pets: "Pets"
        case .food: "Food"
        case .outdoors: "Outdoors dan perjalanan"
        case .documents: "Documents"
        }
    }
    var symbol: String {
        switch self {
        case .people: "person.2"
        case .pets: "pawprint"
        case .food: "fork.knife"
        case .outdoors: "mountain.2"
        case .documents: "doc.text"
        }
    }
}

struct MediaItem: Identifiable, Hashable {
    let id: String
    let bytes: Int64
    let date: Date?
    let isFavorite: Bool
    var groupID: Int?
    var isKeeper = false
}

struct ScanResult {
    var cleanup: [CleanCategory: [MediaItem]] = [:]
    var topics: [Topic: [MediaItem]] = [:]
    var analyzed = 0
    var total = 0

    static let empty = ScanResult()

    var isEmpty: Bool { cleanup.values.allSatisfy(\.isEmpty) }

    func items(_ category: CleanCategory) -> [MediaItem] { cleanup[category] ?? [] }

    func lookup() -> [String: MediaItem] {
        var map: [String: MediaItem] = [:]
        for items in cleanup.values { for item in items { map[item.id] = item } }
        return map
    }
}

/// Photos the user marked as sensitive. They are skipped by every scan.
@MainActor
final class SensitiveStore: ObservableObject {
    static let shared = SensitiveStore()
    private let key = "lega.sensitive.ids"

    @Published private(set) var ids: Set<String> = []

    init() {
        if let stored = UserDefaults.standard.stringArray(forKey: key) {
            ids = Set(stored)
        }
    }

    func contains(_ id: String) -> Bool { ids.contains(id) }

    func add(_ id: String) {
        ids.insert(id)
        UserDefaults.standard.set(Array(ids), forKey: key)
    }

    func remove(_ id: String) {
        ids.remove(id)
        UserDefaults.standard.set(Array(ids), forKey: key)
    }

    func toggle(_ id: String) {
        if ids.contains(id) {
            remove(id)
        } else {
            add(id)
        }
    }
}
