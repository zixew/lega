import SwiftUI
import UIKit

/// Lega design tokens. Every colour and type style in the app comes from here.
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

    static let bg = adaptive(light: ui(0xF3EFE4), dark: ui(0x10231F))
    static let surface = adaptive(light: ui(0xFBF9F2), dark: ui(0x1A332E))
    static let fg = adaptive(light: ui(0x10231F), dark: ui(0xF3EFE4))
    static let fgMuted = adaptive(light: ui(0x10231F, 0.72), dark: ui(0xF3EFE4, 0.72))
    static let line = adaptive(light: ui(0x10231F, 0.14), dark: ui(0xF3EFE4, 0.18))
    static let danger = adaptive(light: ui(0xA32A1B), dark: ui(0xFF9C8F))
    static let lime = Color(uiColor: ui(0xD7F25A))
    static let onLime = Color(uiColor: ui(0x10231F))

    static let radius: CGFloat = 20
    static let radiusSmall: CGFloat = 12
    static let gutter: CGFloat = 20

    static func display(_ style: Font.TextStyle = .largeTitle) -> Font {
        .system(style, design: .serif).weight(.semibold)
    }
    static func body(_ style: Font.TextStyle = .body) -> Font { .system(style) }
    static func label() -> Font { .system(.subheadline) }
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
