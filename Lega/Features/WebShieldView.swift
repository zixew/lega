import SwiftUI
import WebKit

struct WebShieldView: View {
    @ObservedObject private var shield = WebShieldService.shared
    @State private var showSafeBrowser = false
    @State private var shareURL: URL?
    @State private var showShareSheet = false

    var body: some View {
        LegaScreen {
            ScrollView {
                VStack(spacing: 20) {
                    // Shield visual hero
                    shieldStatusHero

                    // Metrics stats grid
                    metricsStatsGrid

                    // Feature toggles
                    togglesCard

                    // System-wide DNS Profile Install Card
                    dnsProfileCard

                    // Safe Web Browser test launcher
                    safeBrowserCard
                }
                .padding(.horizontal, Lega.gutter)
                .padding(.top, 16)
                .padding(.bottom, 90) // Bottom floating tab clearance
            }
        }
        .navigationTitle("Lega Web Shield")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showSafeBrowser) {
            SafeBrowserSheet()
        }
        .sheet(isPresented: $showShareSheet) {
            if let shareURL {
                ShareActivityView(activityItems: [shareURL])
            }
        }
    }

    // MARK: - Subviews

    private var shieldStatusHero: some View {
        Card(elevated: true) {
            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(shield.isShieldActive ? Lega.accent.opacity(0.15) : Lega.surface2)
                        .frame(width: 100, height: 100)

                    Circle()
                        .stroke(shield.isShieldActive ? Lega.accent : Lega.line, lineWidth: 3)
                        .frame(width: 100, height: 100)
                        .shadow(color: shield.isShieldActive ? Lega.accent.opacity(0.4) : Color.clear, radius: 10)

                    Image(systemName: shield.isShieldActive ? "shield.checkered" : "shield.slash.fill")
                        .font(.system(size: 42))
                        .foregroundStyle(shield.isShieldActive ? Lega.accent : Lega.fgMuted)
                }
                .animation(LegaAnimation.spring, value: shield.isShieldActive)

                VStack(spacing: 4) {
                    Text(shield.isShieldActive ? "Perlindungan Aktif" : "Perlindungan Nonaktif")
                        .font(Lega.display(.title2))
                        .foregroundStyle(Lega.fg)
                    Text(shield.isShieldActive ? "Memblokir iklan, judol, dan redirect berbahaya" : "Aktifkan untuk memblokir pintasan otomatis")
                        .font(Lega.label())
                        .foregroundStyle(Lega.fgMuted)
                }

                Toggle("", isOn: $shield.isShieldActive)
                    .labelsHidden()
                    .tint(Lega.accent)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
        }
    }

    private var metricsStatsGrid: some View {
        HStack(spacing: 10) {
            statMetric(title: "Iklan", value: "\(shield.totalBlockedCount)", icon: "nosign")
            statMetric(title: "Judol/Scam", value: "\(shield.judolBlockedCount)", icon: "exclamationmark.shield.fill")
            statMetric(title: "Redirect", value: "\(shield.redirectsBlockedCount)", icon: "arrow.triangle.branch")
        }
    }

    private func statMetric(title: String, value: String, icon: String) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Lega.accent)
                Text(value)
                    .font(Lega.display(.title3))
                    .foregroundStyle(Lega.fg)
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(Lega.fgMuted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var togglesCard: some View {
        Card {
            VStack(spacing: 14) {
                Toggle(isOn: $shield.blockJudol) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Blokir Situs Judol & Slot")
                            .font(Lega.body())
                        Text("Cegah redirect otomatis ke judi online & scam")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
                .tint(Lega.accent)

                Divider().background(Lega.line)

                Toggle(isOn: $shield.blockRedirects) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Blokir Pintasan E-Commerce")
                            .font(Lega.body())
                        Text("Hentikan buka otomatis aplikasi Shopee/Lazada saat nonton")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
                .tint(Lega.accent)

                Divider().background(Lega.line)

                Toggle(isOn: $shield.blockPopups) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Anti Buka Tab Baru")
                            .font(Lega.body())
                        Text("Larang klik yang memicu popup tab kosong atau jebakan")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
                .tint(Lega.accent)

                Divider().background(Lega.line)

                Toggle(isOn: $shield.blockAds) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Filter Banner & Iklan Layar")
                            .font(Lega.body())
                        Text("Bersihkan banner pelacak yang memperlambat browser")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
                .tint(Lega.accent)
            }
        }
    }

    private var dnsProfileCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "lock.shield.fill")
                        .font(.title2)
                        .foregroundStyle(Lega.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Proteksi DNS Sistem (Safari & App)")
                            .font(Lega.body(.headline))
                        Text("Enkripsi DoH otomatis di level iOS untuk semua aplikasi")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }

                Button {
                    LegaHaptic.impact(.medium)
                    if let fileURL = shield.exportDNSProfile() {
                        shareURL = fileURL
                        showShareSheet = true
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.down.doc.fill")
                        Text("Pasang Profil DNS Shield")
                            .font(Lega.body(.subheadline).weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(QuietButtonStyle())
            }
        }
    }

    private var safeBrowserCard: some View {
        Button {
            LegaHaptic.impact(.light)
            showSafeBrowser = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "safari.fill")
                    .font(.title3)
                Text("Buka Safe Browser Bebas Iklan")
                    .font(Lega.body(.headline))
                Spacer()
                Image(systemName: "chevron.right")
            }
            .foregroundStyle(Lega.onAccent)
            .padding()
            .background(AnyShapeStyle(Lega.accentGradient), in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
        }
        .buttonStyle(BouncyButtonStyle())
    }
}

// MARK: - SafeBrowserSheet

struct SafeBrowserSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var urlString: String = "https://duckduckgo.com"
    @State private var currentURL: URL? = URL(string: "https://duckduckgo.com")
    @State private var blockedBannerText: String? = nil

    var body: some View {
        NavigationStack {
            LegaScreen {
                VStack(spacing: 0) {
                    // Address bar
                    HStack(spacing: 8) {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(Lega.accent)

                        TextField("Ketik URL atau Cari...", text: $urlString)
                            .font(Lega.body(.subheadline))
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                            .onSubmit {
                                loadURL()
                            }

                        Button(action: loadURL) {
                            Image(systemName: "arrow.right.circle.fill")
                                .font(.title3)
                                .foregroundStyle(Lega.accent)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Lega.surface, in: Capsule())
                    .padding(.horizontal, Lega.gutter)
                    .padding(.vertical, 8)

                    // Blocked popup banner
                    if let banner = blockedBannerText {
                        HStack(spacing: 8) {
                            Image(systemName: "hand.raised.fill")
                                .foregroundStyle(Lega.danger)
                            Text("Diblokir: \(banner)")
                                .font(Lega.label())
                                .foregroundStyle(Lega.fg)
                            Spacer()
                            Button {
                                blockedBannerText = nil
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2)
                                    .foregroundStyle(Lega.fgMuted)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Lega.danger.opacity(0.18), in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
                        .padding(.horizontal, Lega.gutter)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    // Protected WebView
                    ProtectedWebView(currentURL: $currentURL) { blockedReason in
                        withAnimation(LegaAnimation.spring) {
                            blockedBannerText = blockedReason
                        }
                    }
                }
            }
            .navigationTitle("Safe Browser")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Tutup") { dismiss() }
                        .foregroundStyle(Lega.accent)
                }
            }
        }
    }

    private func loadURL() {
        var str = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !str.hasPrefix("http://") && !str.hasPrefix("https://") {
            if str.contains(".") && !str.contains(" ") {
                str = "https://" + str
            } else {
                str = "https://duckduckgo.com/?q=" + str.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
            }
        }
        if let u = URL(string: str) {
            currentURL = u
        }
    }
}

// MARK: - Protected WebView

struct ProtectedWebView: UIViewRepresentable {
    @Binding var currentURL: URL?
    let onBlocked: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // Prevent media autoplay
        config.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator

        if let currentURL {
            webView.load(URLRequest(url: currentURL))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if let currentURL, uiView.url != currentURL {
            uiView.load(URLRequest(url: currentURL))
        }
    }

    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let parent: ProtectedWebView

        init(parent: ProtectedWebView) {
            self.parent = parent
        }

        // Intercept navigation actions to block judol / popups / shopee redirects
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let url = navigationAction.request.url {
                let check = WebShieldService.shared.shouldBlockURL(url)
                if check.blocked {
                    decisionHandler(.cancel)
                    parent.onBlocked(check.reason)
                    return
                }
            }
            decisionHandler(.allow)
        }

        // Intercept window.open / target=_blank to prevent annoying new tabs
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if WebShieldService.shared.blockPopups {
                // If it's a popup, either block it or load within the same webview
                if let url = navigationAction.request.url {
                    let check = WebShieldService.shared.shouldBlockURL(url)
                    if check.blocked {
                        parent.onBlocked(check.reason)
                        return nil
                    }
                    webView.load(navigationAction.request)
                }
                return nil
            }
            return nil
        }
    }
}

// MARK: - ShareActivityView

struct ShareActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
