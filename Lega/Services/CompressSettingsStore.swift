import SwiftUI
import AVFoundation

// MARK: - Enums

enum CompressQualityPreset: Int, CaseIterable, Identifiable {
    case hemat = 0
    case seimbang = 1
    case kualitas = 2
    case custom = 3

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .hemat: "Hemat"
        case .seimbang: "Seimbang"
        case .kualitas: "Kualitas"
        case .custom: "Custom"
        }
    }
    var description: String {
        switch self {
        case .hemat: "Ruang maksimal"
        case .seimbang: "Rekomendasi"
        case .kualitas: "Visual terjaga"
        case .custom: "Atur sendiri"
        }
    }
    var isRecommended: Bool { self == .seimbang }

    // Photo JPEG quality
    var photoQuality: Double {
        switch self {
        case .hemat: 0.50
        case .seimbang: 0.75
        case .kualitas: 0.90
        case .custom: 0.75 // fallback; store reads customPhotoQuality
        }
    }
    // Video AVAsset preset string
    var videoPreset: String {
        switch self {
        case .hemat: AVAssetExportPresetLowQuality
        case .seimbang: AVAssetExportPresetMediumQuality
        case .kualitas: AVAssetExportPresetHighestQuality
        case .custom: AVAssetExportPresetMediumQuality
        }
    }
    // PDF render DPI
    var pdfDPI: Int {
        switch self {
        case .hemat: 72
        case .seimbang: 96
        case .kualitas: 150
        case .custom: 96
        }
    }
    // Photo max dimension (0 = keep original)
    var photoMaxDim: Int {
        switch self {
        case .hemat: 1920
        case .seimbang: 2048
        case .kualitas: 3840
        case .custom: 2048
        }
    }
}

enum PhotoMaxDimension: Int, CaseIterable, Identifiable {
    case original = 0
    case uhd = 3840
    case twoK = 2048
    case fhd = 1920
    case hd = 1280

    var id: Int { rawValue }
    var label: String {
        switch self {
        case .original: "Asli"
        case .uhd: "4K (3840)"
        case .twoK: "2K (2048)"
        case .fhd: "1080p"
        case .hd: "720p"
        }
    }
}

enum PhotoOutputFormat: String, CaseIterable, Identifiable {
    case jpeg = "JPEG"
    case heic = "HEIC"
    var id: String { rawValue }
}

enum VideoQualityPreset: String, CaseIterable, Identifiable {
    case low = "Rendah"
    case medium = "Sedang"
    case high = "Tinggi"
    case veryHigh = "Sangat Tinggi"

    var id: String { rawValue }
    var avPreset: String {
        switch self {
        case .low: AVAssetExportPresetLowQuality
        case .medium: AVAssetExportPresetMediumQuality
        case .high: AVAssetExportPresetHighestQuality
        case .veryHigh: AVAssetExportPresetPassthrough
        }
    }
}

enum PDFDPIOption: Int, CaseIterable, Identifiable {
    case low = 72
    case medium = 96
    case good = 150
    case high = 300

    var id: Int { rawValue }
    var label: String { "\(rawValue) DPI" }
}

// MARK: - Store

@MainActor
final class CompressSettingsStore: ObservableObject {
    static let shared = CompressSettingsStore()

    // Quick preset
    @AppStorage("lega.compress.preset") var preset: Int = CompressQualityPreset.seimbang.rawValue

    // --- Photo settings ---
    @AppStorage("lega.compress.photo.quality") var customPhotoQuality: Double = 0.75
    @AppStorage("lega.compress.photo.maxDim") var photoMaxDimRaw: Int = PhotoMaxDimension.twoK.rawValue
    @AppStorage("lega.compress.photo.format") var photoFormatRaw: String = PhotoOutputFormat.jpeg.rawValue
    @AppStorage("lega.compress.photo.minBytes") var photoMinBytes: Int = 2 * 1024 * 1024

    // --- Video settings ---
    @AppStorage("lega.compress.video.preset") var videoPresetRaw: String = VideoQualityPreset.medium.rawValue
    @AppStorage("lega.compress.video.stripAudio") var videoStripAudio: Bool = false
    @AppStorage("lega.compress.video.minBytes") var videoMinBytes: Int = 20 * 1024 * 1024

    // --- PDF settings ---
    @AppStorage("lega.compress.pdf.dpi") var pdfDPIRaw: Int = PDFDPIOption.medium.rawValue
    @AppStorage("lega.compress.pdf.compressImages") var pdfCompressImages: Bool = true
    @AppStorage("lega.compress.pdf.minBytes") var pdfMinBytes: Int = 500 * 1024

    // --- General ---
    @AppStorage("lega.compress.keepCopy") var keepCopy: Bool = false
    @AppStorage("lega.compress.confirmDelete") var confirmBeforeDelete: Bool = true

    // MARK: Derived

    var activePreset: CompressQualityPreset {
        CompressQualityPreset(rawValue: preset) ?? .seimbang
    }

    var effectivePhotoQuality: Double {
        activePreset == .custom ? customPhotoQuality : activePreset.photoQuality
    }

    var effectivePhotoMaxDim: Int {
        activePreset == .custom ? photoMaxDimRaw : activePreset.photoMaxDim
    }

    var effectiveVideoPreset: String {
        activePreset == .custom
            ? (VideoQualityPreset(rawValue: videoPresetRaw)?.avPreset ?? AVAssetExportPresetMediumQuality)
            : activePreset.videoPreset
    }

    var effectivePDFDPI: Int {
        activePreset == .custom ? pdfDPIRaw : activePreset.pdfDPI
    }

    // MARK: Reset

    func resetToRecommended() {
        preset = CompressQualityPreset.seimbang.rawValue
        customPhotoQuality = 0.75
        photoMaxDimRaw = PhotoMaxDimension.twoK.rawValue
        photoFormatRaw = PhotoOutputFormat.jpeg.rawValue
        photoMinBytes = 2 * 1024 * 1024
        videoPresetRaw = VideoQualityPreset.medium.rawValue
        videoStripAudio = false
        videoMinBytes = 20 * 1024 * 1024
        pdfDPIRaw = PDFDPIOption.medium.rawValue
        pdfCompressImages = true
        pdfMinBytes = 500 * 1024
        keepCopy = false
        confirmBeforeDelete = true
        LegaHaptic.success()
    }
}
