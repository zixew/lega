import SwiftUI
import UIKit

/// Lega design tokens. Biru Laut Dalam palette. Every colour and type style in the app comes from here.
enum Lega {
    private static func ui(_ hex: UInt32, _ alpha: CGFloat = 1) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    // Palette: Biru Laut Dalam
    static let bg = adaptive(light: ui(0xE8F4FD), dark: ui(0x0F2E4A))
    static let surface = adaptive(light: ui(0xF5FAFF), dark: ui(0x163754))
    static let surface2 = adaptive(light: ui(0xEBF3FC), dark: ui(0x1C4268))
    static let fg = adaptive(light: ui(0x0F2E4A), dark: ui(0xE8F4FD))
    static let fgMuted = adaptive(light: ui(0x0F2E4A, 0.65), dark: ui(0xE8F4FD, 0.65))
    static let line = adaptive(light: ui(0x0F2E4A, 0.12), dark: ui(0xE8F4FD, 0.16))
    
    // Accent: Bright Cyan Blue
    static let accent = Color(uiColor: ui(0x3DBAFF))
    static let accentSubtle = adaptive(light: ui(0x3DBAFF, 0.15), dark: ui(0x3DBAFF, 0.20))
    static let onAccent = Color(uiColor: ui(0x0F2E4A))

    // Gradients for lively modern depth
    static let bgGradient = LinearGradient(
        colors: [
            adaptive(light: ui(0xF2F8FE), dark: ui(0x13385C)),
            adaptive(light: ui(0xE4F1FC), dark: ui(0x0A233A))
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let cardGradient = LinearGradient(
        colors: [
            adaptive(light: ui(0xFFFFFF), dark: ui(0x1A4269)),
            adaptive(light: ui(0xF3F8FD), dark: ui(0x143452))
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let accentGradient = LinearGradient(
        colors: [Color(uiColor: ui(0x56CCFF)), Color(uiColor: ui(0x2897FF))],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let glowGradient = RadialGradient(
        colors: [Color(uiColor: ui(0x3DBAFF, 0.25)), Color.clear],
        center: .center,
        startRadius: 10,
        endRadius: 140
    )

    // Backward compatibility aliases
    static let lime = accent
    static let onLime = onAccent

    // Semantic colors
    static let danger = adaptive(light: ui(0xB91C1C), dark: ui(0xFCA5A5))
    static let warning = adaptive(light: ui(0xD97706), dark: ui(0xFCD34D))
    static let success = adaptive(light: ui(0x059669), dark: ui(0x34D399))

    // Spacing & Radii
    static let radius: CGFloat = 20
    static let radiusSmall: CGFloat = 14
    static let gutter: CGFloat = 20

    // Typography
    static func display(_ style: Font.TextStyle = .largeTitle) -> Font {
        .system(style, design: .serif).weight(.semibold)
    }
    static func body(_ style: Font.TextStyle = .body) -> Font { .system(style) }
    static func label() -> Font { .system(.subheadline) }
}

enum LegaTheme: String, CaseIterable, Identifiable {
    case system = "System"
    case dark = "Dark"
    case light = "Light"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}

enum LegaAnimation {
    static var isReducedMotion: Bool {
        UIAccessibility.isReduceMotionEnabled
    }

    static var spring: Animation? {
        isReducedMotion ? nil : .spring(response: 0.38, dampingFraction: 0.76)
    }

    static var reveal: Animation? {
        isReducedMotion ? nil : .spring(response: 0.45, dampingFraction: 0.8)
    }

    static func stagger(_ index: Int) -> Animation? {
        isReducedMotion ? nil : .spring(response: 0.4, dampingFraction: 0.78).delay(Double(index) * 0.05)
    }
}

enum LegaHaptic {
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }

    static func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    static func warning() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
    }
}

enum Format {
    static func bytes(_ value: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useMB, .useGB, .useKB]
        return formatter.string(fromByteCount: value)
    }
}

func tr(_ key: String.LocalizationValue) -> String { String(localized: key) }
