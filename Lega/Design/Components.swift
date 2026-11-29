import SwiftUI
import Photos

struct LegaScreen<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ZStack {
            Lega.bg.ignoresSafeArea()
            content
        }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Lega.body(.headline))
            .foregroundStyle(Lega.onLime)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Lega.lime, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
            .overlay(RoundedRectangle(cornerRadius: Lega.radiusSmall).stroke(Lega.fg.opacity(0.9), lineWidth: 1.5))
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Lega.body(.headline))
            .foregroundStyle(Lega.fg)
            .frame(maxWidth: .infinity, minHeight: 52)
            .overlay(RoundedRectangle(cornerRadius: Lega.radiusSmall).stroke(Lega.line, lineWidth: 1.5))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Lega.surface, in: RoundedRectangle(cornerRadius: Lega.radius))
            .overlay(RoundedRectangle(cornerRadius: Lega.radius).stroke(Lega.line, lineWidth: 1))
    }
}

struct EmptyState: View {
    let symbol: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var actionTitle: LocalizedStringKey?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 40))
                .foregroundStyle(Lega.fg)
                .accessibilityHidden(true)
            Text(title).font(Lega.display(.title2)).multilineTextAlignment(.center)
            Text(message).font(Lega.body()).foregroundStyle(Lega.fgMuted).multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 8)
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
            actionTitle: "Open Settings",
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
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle").accessibilityHidden(true)
            Text(text).font(Lega.label())
        }
        .foregroundStyle(Lega.fg)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Lega.lime.opacity(0.35), in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
    }
}

struct ProgressLine: View {
    let value: Double
    var body: some View {
        ProgressView(value: min(max(value, 0), 1))
            .tint(Lega.fg)
            .accessibilityValue(Text("\(Int(value * 100)) percent"))
    }
}

/// Thumbnail for a Photos asset, loaded lazily. Never triggers an iCloud download.
struct AssetThumb: View {
    let id: String
    var side: CGFloat = 110
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        ZStack {
            Lega.surface
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: failed ? "icloud" : "photo")
                    .foregroundStyle(Lega.fgMuted)
                    .accessibilityHidden(true)
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .task(id: id) {
            let loaded = await ThumbLoader.load(id: id, side: side)
            image = loaded
            failed = loaded == nil
        }
    }
}

enum ThumbLoader {
    static func load(id: String, side: CGFloat) async -> UIImage? {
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
                continuation.resume(returning: image)
            }
        }
    }
}
