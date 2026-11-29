import SwiftUI
import Photos

struct LegaScreen<Content: View>: View {
    @ObservedObject private var wallpaper = ThemeWallpaperStore.shared
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                ZStack {
                    Lega.bg.ignoresSafeArea()

                    if wallpaper.isCustomMode, let image = wallpaper.customImage {
                        wallpaperView(image)
                            .ignoresSafeArea()

                        // Scrim overlay for readability
                        Lega.bg.opacity(max(0.40, wallpaper.scrimOpacity))
                            .ignoresSafeArea()
                    }
                }
                .ignoresSafeArea()
            }
    }

    @ViewBuilder
    private func wallpaperView(_ image: UIImage) -> some View {
        Group {
            switch wallpaper.scaleMode {
            case .aspectFit:
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            case .aspectFill:
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            case .fill:
                Image(uiImage: image)
                    .resizable()
            case .center:
                Image(uiImage: image)
            }
        }
        .blur(radius: max(0, wallpaper.blurRadius))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Lega.body(.headline))
            .foregroundStyle(Lega.onAccent)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Lega.accent, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
            .overlay(
                RoundedRectangle(cornerRadius: Lega.radiusSmall)
                    .stroke(Lega.fg.opacity(0.15), lineWidth: 1)
            )
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Lega.body(.headline))
            .foregroundStyle(Lega.fg)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Lega.surface, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
            .overlay(
                RoundedRectangle(cornerRadius: Lega.radiusSmall)
                    .stroke(Lega.line, lineWidth: 1.5)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct Card<Content: View>: View {
    var elevated: Bool = false
    @ObservedObject private var wallpaper = ThemeWallpaperStore.shared
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                wallpaper.isCustomMode
                    ? AnyShapeStyle(Material.ultraThinMaterial)
                    : (elevated ? AnyShapeStyle(Lega.surface2) : AnyShapeStyle(Lega.surface)),
                in: RoundedRectangle(cornerRadius: Lega.radius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Lega.radius)
                    .stroke(wallpaper.isCustomMode ? Color.white.opacity(0.15) : Lega.line, lineWidth: 1)
            )
            .shadow(color: elevated ? Color.black.opacity(0.08) : Color.clear, radius: 8, x: 0, y: 4)
    }
}

struct EmptyState: View {
    let symbol: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var actionTitle: LocalizedStringKey?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 46))
                .foregroundStyle(Lega.accent)
                .accessibilityHidden(true)
            Text(title)
                .font(Lega.display(.title2))
                .multilineTextAlignment(.center)
            Text(message)
                .font(Lega.body())
                .foregroundStyle(Lega.fgMuted)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 10)
            }
        }
        .foregroundStyle(Lega.fg)
        .padding(Lega.gutter * 1.5)
        .frame(maxWidth: 480)
    }
}

struct PermissionState: View {
    let symbol: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    var body: some View {
        EmptyState(
            symbol: symbol,
            title: title,
            message: message,
            actionTitle: "Buka Pengaturan",
            action: {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        )
    }
}

struct Banner: View {
    let text: LocalizedStringKey
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(Lega.accent)
                .accessibilityHidden(true)
            Text(text)
                .font(Lega.label())
        }
        .foregroundStyle(Lega.fg)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Lega.accentSubtle, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
        .overlay(
            RoundedRectangle(cornerRadius: Lega.radiusSmall)
                .stroke(Lega.accent.opacity(0.25), lineWidth: 1)
        )
    }
}

struct ProgressLine: View {
    let value: Double
    var body: some View {
        ProgressView(value: min(max(value, 0), 1))
            .tint(Lega.accent)
            .accessibilityValue(Text("\(Int(value * 100)) percent"))
    }
}

struct InsightCard: View {
    let icon: String
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let actionTitle: LocalizedStringKey
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(Lega.accent)
                    .frame(width: 36)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Lega.body(.headline))
                        .foregroundStyle(Lega.fg)
                    Text(subtitle)
                        .font(Lega.label())
                        .foregroundStyle(Lega.fgMuted)
                }

                Spacer()

                HStack(spacing: 4) {
                    Text(actionTitle)
                        .font(Lega.label().weight(.semibold))
                        .foregroundStyle(Lega.accent)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Lega.accent)
                }
            }
            .padding(16)
            .background(Lega.surface, in: RoundedRectangle(cornerRadius: Lega.radius))
            .overlay(
                RoundedRectangle(cornerRadius: Lega.radius)
                    .stroke(Lega.accent.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct SparklineView: View {
    let points: [Int64]
    
    var body: some View {
        if points.count >= 2 {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Riwayat Pembersihan")
                            .font(Lega.label().weight(.medium))
                            .foregroundStyle(Lega.fgMuted)
                        Spacer()
                        if let first = points.first, let last = points.last {
                            let diff = last - first
                            Text(diff <= 0 ? "Membaik" : "Meningkat")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(diff <= 0 ? Lega.success : Lega.warning)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background((diff <= 0 ? Lega.success : Lega.warning).opacity(0.15), in: Capsule())
                        }
                    }
                    
                    GeometryReader { geo in
                        let maxVal = Double(max(points.max() ?? 1, 1))
                        let minVal = Double(max(points.min() ?? 0, 0))
                        let range = max(maxVal - minVal, 1.0)
                        
                        Path { path in
                            for (i, p) in points.enumerated() {
                                let x = (geo.size.width / CGFloat(points.count - 1)) * CGFloat(i)
                                let normalizedY = CGFloat((Double(p) - minVal) / range)
                                let y = geo.size.height - (normalizedY * (geo.size.height - 8)) - 4
                                if i == 0 {
                                    path.move(to: CGPoint(x: x, y: y))
                                } else {
                                    path.addLine(to: CGPoint(x: x, y: y))
                                }
                            }
                        }
                        .stroke(Lega.accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    }
                    .frame(height: 36)
                }
            }
        }
    }
}

/// Thumbnail for a Photos asset, loaded lazily. Never triggers an iCloud download.
struct AssetThumb: View {
    let id: String
    var side: CGFloat = 110
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Lega.surface
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                } else {
                    Image(systemName: failed ? "icloud" : "photo")
                        .foregroundStyle(Lega.fgMuted)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipShape(RoundedRectangle(cornerRadius: Lega.radiusSmall))
        }
        .aspectRatio(1, contentMode: .fit)
        .task(id: id) {
            let loaded = await ThumbLoader.load(id: id, side: side)
            image = loaded
            failed = loaded == nil
        }
    }
}

enum ThumbLoader {
    private static let cache = NSCache<NSString, UIImage>()
    
    static func load(id: String, side: CGFloat) async -> UIImage? {
        let key = "\(id)_\(Int(side))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let assets = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
        guard let asset = assets.firstObject else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false
        let scale = await MainActor.run { UIScreen.main.scale }
        let size = CGSize(width: side * scale, height: side * scale)
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(for: asset, targetSize: size, contentMode: .aspectFill, options: options) { image, _ in
                if let image {
                    cache.setObject(image, forKey: key)
                }
                continuation.resume(returning: image)
            }
        }
    }
}

// MARK: - CompressRing

/// Per-file animated progress ring for compression tasks.
struct CompressRing: View {
    let progress: Double
    let size: CGFloat
    var done: Bool = false
    var failed: Bool = false

    init(progress: Double, size: CGFloat = 52, done: Bool = false, failed: Bool = false) {
        self.progress = progress
        self.size = size
        self.done = done
        self.failed = failed
    }

    private var arcColor: Color {
        if failed { return Lega.danger }
        if done { return Lega.success }
        return Lega.accent
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Lega.line, lineWidth: 4)
            Circle()
                .trim(from: 0, to: max(0.02, progress))
                .stroke(arcColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(LegaAnimation.spring, value: progress)
            Group {
                if done {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Lega.success)
                        .transition(.scale.combined(with: .opacity))
                } else if failed {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Lega.danger)
                        .transition(.scale.combined(with: .opacity))
                } else if progress > 0 {
                    Text("\(Int(progress * 100))%")
                        .font(.system(size: size * 0.22, weight: .semibold, design: .rounded))
                        .foregroundStyle(Lega.fg)
                        .transition(.opacity)
                }
            }
            .animation(LegaAnimation.spring, value: done)
            .animation(LegaAnimation.spring, value: failed)
        }
        .frame(width: size, height: size)
        .accessibilityLabel(done ? "Selesai" : failed ? "Gagal" : "Kompresi \(Int(progress * 100))%")
    }
}

// MARK: - BeforeAfterBadge

/// Animated badge showing before/after file size + savings percentage.
struct BeforeAfterBadge: View {
    let original: Int64
    let compressed: Int64

    private var savedBytes: Int64 { max(original - compressed, 0) }
    private var savedPercent: Int {
        guard original > 0 else { return 0 }
        return Int((Double(savedBytes) / Double(original)) * 100)
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(Format.bytes(original))
                .font(Lega.label())
                .foregroundStyle(Lega.fgMuted)
                .strikethrough(color: Lega.fgMuted)
            Image(systemName: "arrow.right")
                .font(.caption2)
                .foregroundStyle(Lega.accent)
                .accessibilityHidden(true)
            Text(Format.bytes(compressed))
                .font(Lega.label().weight(.semibold))
                .foregroundStyle(Lega.fg)
            Text("-\(savedPercent)%")
                .font(Lega.label().weight(.bold))
                .foregroundStyle(Lega.success)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Lega.success.opacity(0.15), in: Capsule())
        }
        .transition(.scale(scale: 0.8).combined(with: .opacity))
        .accessibilityLabel("Disimpan \(Format.bytes(savedBytes)), berkurang \(savedPercent)%")
    }
}

// MARK: - CompressPresetCard

/// Quick-select preset card for the Compression Hub settings bar.
struct CompressPresetCard: View {
    let preset: CompressQualityPreset
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: { LegaHaptic.impact(.light); onTap() }) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(preset.label)
                        .font(Lega.body(.subheadline).weight(.bold))
                        .foregroundStyle(isSelected ? Lega.onAccent : Lega.fg)
                        .fixedSize(horizontal: true, vertical: false)

                    if preset.isRecommended {
                        Text("Terbaik")
                            .font(.system(size: 9, weight: .heavy))
                            .foregroundStyle(isSelected ? Lega.onAccent : Lega.accent)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(
                                (isSelected ? Lega.onAccent : Lega.accent).opacity(0.18),
                                in: Capsule()
                            )
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                Text(preset.description)
                    .font(.caption2)
                    .foregroundStyle(isSelected ? Lega.onAccent.opacity(0.85) : Lega.fgMuted)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                isSelected ? AnyShapeStyle(Lega.accentGradient) : AnyShapeStyle(Lega.surface),
                in: RoundedRectangle(cornerRadius: Lega.radiusSmall)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Lega.radiusSmall)
                    .stroke(isSelected ? Lega.accent : Lega.line, lineWidth: 1)
            )
            .shadow(color: isSelected ? Lega.accent.opacity(0.3) : Color.clear, radius: 8, y: 2)
        }
        .buttonStyle(BouncyButtonStyle())
        .animation(LegaAnimation.spring, value: isSelected)
    }
}

// MARK: - Bouncy Button Style

struct BouncyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

// MARK: - StorageBreakdownBar

/// Multi-segment proportional bar: Photos | Videos | Junk | Free
struct StorageBreakdownBar: View {
    struct Segment {
        let label: String
        let color: Color
        let fraction: Double
    }

    let segments: [Segment]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Bar
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(segments.indices, id: \.self) { i in
                        let seg = segments[i]
                        let w = max(geo.size.width * seg.fraction, seg.fraction > 0 ? 4 : 0)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(seg.color)
                            .frame(width: w)
                    }
                }
                .frame(height: 8)
                .clipShape(Capsule())
            }
            .frame(height: 8)
            .animation(LegaAnimation.spring, value: segments.map(\.fraction))

            // Legend
            HStack(spacing: 12) {
                ForEach(segments.indices, id: \.self) { i in
                    let seg = segments[i]
                    if seg.fraction > 0.005 {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(seg.color)
                                .frame(width: 7, height: 7)
                            Text(seg.label)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Lega.fgMuted)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - DeviceStatusPill

/// Live battery + thermal capsule shown at top of HomeView
struct DeviceStatusPill: View {
    private var batteryLevel: Float {
        UIDevice.current.isBatteryMonitoringEnabled = true
        return UIDevice.current.batteryLevel
    }
    private var isCharging: Bool {
        let s = UIDevice.current.batteryState
        return s == .charging || s == .full
    }
    private var thermalOK: Bool {
        ProcessInfo.processInfo.thermalState == .nominal
    }
    private var thermalWarm: Bool {
        ProcessInfo.processInfo.thermalState == .fair
    }
    private var statusColor: Color {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return Lega.success
        case .fair: return Lega.warning
        default: return Lega.danger
        }
    }
    private var thermalLabel: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return "Stabil"
        case .fair: return "Hangat"
        case .serious: return "Panas"
        case .critical: return "Kritis"
        @unknown default: return "–"
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            // Battery
            HStack(spacing: 5) {
                Image(systemName: isCharging ? "bolt.fill" : (batteryLevel < 0.2 ? "battery.25" : "battery.100"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(batteryLevel < 0.2 && !isCharging ? Lega.danger : Lega.fg)
                if batteryLevel >= 0 {
                    Text("\(Int(batteryLevel * 100))%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Lega.fg)
                }
            }

            Divider()
                .frame(height: 12)
                .background(Lega.line)

            // Thermal
            HStack(spacing: 4) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 6, height: 6)
                Text(thermalLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Lega.fg)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Lega.surface, in: Capsule())
        .overlay(Capsule().stroke(Lega.line, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Baterai \(batteryLevel >= 0 ? "\(Int(batteryLevel*100))%" : "–"), suhu \(thermalLabel)")
    }
}
