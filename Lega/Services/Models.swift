import SwiftUI
import Photos

enum CleanCategory: String, CaseIterable, Identifiable {
    case blurry, screenshots, recordings, similar, largeVideos, darkPhotos, nightShots
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .blurry: "Foto Buram"
        case .screenshots: "Tangkapan Layar"
        case .recordings: "Rekaman Layar"
        case .similar: "Foto Duplikat & Mirip"
        case .largeVideos: "Video Berukuran Besar"
        case .darkPhotos: "Foto Terlalu Gelap"
        case .nightShots: "Foto Mode Malam"
        }
    }
    var displayTitle: String {
        titleString
    }
    var titleString: String {
        switch self {
        case .blurry: "Foto Buram"
        case .screenshots: "Tangkapan Layar"
        case .recordings: "Rekaman Layar"
        case .similar: "Foto Duplikat & Mirip"
        case .largeVideos: "Video Berukuran Besar"
        case .darkPhotos: "Foto Terlalu Gelap"
        case .nightShots: "Foto Mode Malam"
        }
    }
    var hint: LocalizedStringKey {
        switch self {
        case .blurry: "Foto goyang atau tidak fokus"
        case .screenshots: "Tangkapan layar lama yang sudah tidak terpakai"
        case .recordings: "Video layar yang memakan banyak ruang"
        case .similar: "Menyimpan kualitas terbaik, memilih sisanya"
        case .largeVideos: "Video berdurasi panjang di atas 25 MB"
        case .darkPhotos: "Foto kurang cahaya atau gagal bidik"
        case .nightShots: "Tangkapan malam hari untuk ditinjau"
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
        case .people: "Wajah & Orang"
        case .pets: "Hewan Peliharaan"
        case .food: "Kuliner & Makanan"
        case .outdoors: "Alam & Liburan"
        case .documents: "Catatan & Dokumen"
        }
    }
    var displayTitle: String {
        switch self {
        case .people: "Wajah & Orang"
        case .pets: "Hewan Peliharaan"
        case .food: "Kuliner & Makanan"
        case .outdoors: "Alam & Liburan"
        case .documents: "Catatan & Dokumen"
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
