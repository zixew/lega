import SwiftUI
import UIKit

enum WallpaperScaleMode: String, CaseIterable, Identifiable {
    case aspectFit = "Pas Layar"
    case aspectFill = "Penuh Layar"
    case fill = "Rentang Penuh"
    case center = "Ukuran Asli"

    var id: String { rawValue }

    var description: String {
        switch self {
        case .aspectFit: "Tampil proporsional utuh tanpa terpotong dan tidak gepeng"
        case .aspectFill: "Mengisi seluruh layar ponsel tanpa distorsi (memotong tepi)"
        case .fill: "Regang tepat ke seluruh dimensi layar ponsel"
        case .center: "Tampilkan di tengah dengan resolusi asli tanpa regangan"
        }
    }
}

@MainActor
final class ThemeWallpaperStore: ObservableObject {
    static let shared = ThemeWallpaperStore()

    @Published private(set) var customImage: UIImage?
    @AppStorage("lega.wallpaper.mode") var isCustomMode: Bool = false
    @AppStorage("lega.wallpaper.scrim") var scrimOpacity: Double = 0.65
    @AppStorage("lega.wallpaper.blur") var blurRadius: Double = 0.0
    @AppStorage("lega.wallpaper.scaleMode") var scaleModeRaw: String = WallpaperScaleMode.aspectFill.rawValue

    var scaleMode: WallpaperScaleMode {
        get { WallpaperScaleMode(rawValue: scaleModeRaw) ?? .aspectFill }
        set { scaleModeRaw = newValue.rawValue }
    }

    private let folder: URL
    private let filename = "custom_wallpaper.jpg"

    private var fileURL: URL {
        folder.appendingPathComponent(filename)
    }

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        folder = docs.appendingPathComponent("LegaTheme", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        loadSavedWallpaper()
    }

    private func loadSavedWallpaper() {
        if FileManager.default.fileExists(atPath: fileURL.path),
           let data = try? Data(contentsOf: fileURL),
           let img = UIImage(data: data) {
            customImage = img
        } else {
            customImage = nil
        }
    }

    func setCustomWallpaper(_ image: UIImage) {
        // Remove previous if exists
        clearCustomFile()

        guard let data = image.jpegData(compressionQuality: 0.85) else { return }
        try? data.write(to: fileURL)
        customImage = image
        isCustomMode = true
        LegaHaptic.success()
    }

    func setSolidMode() {
        clearCustomFile()
        customImage = nil
        isCustomMode = false
        LegaHaptic.impact(.light)
    }

    private func clearCustomFile() {
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try? FileManager.default.removeItem(at: fileURL)
        }
    }
}
