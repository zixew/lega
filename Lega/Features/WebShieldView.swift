import SwiftUI
import WebKit
import AVFoundation

struct WebShieldView: View {
    @ObservedObject private var shield = WebShieldService.shared
    @State private var showSafeBrowser = false
    @State private var testURLInput: String = ""
    @State private var testResult: String?
    @State private var testIsBlocked: Bool = false

    var body: some View {
        LegaScreen {
            ScrollView {
                VStack(spacing: 20) {
                    // Shield visual hero
                    shieldStatusHero

                    // Metrics stats grid (Real counts)
                    metricsStatsGrid

                    // Feature toggles
                    togglesCard

                    // System-wide DNS Profile Install Card (Multi-Browser Safari, Chrome, Brave)
                    dnsProfileCard

                    // Live Interactive URL Tester / Simulator
                    urlTesterCard

                    // Safe Web Browser test launcher
                    safeBrowserCard

                    // Recent real block logs
                    if !shield.recentEvents.isEmpty {
                        recentBlockEventsSection
                    }
                }
                .padding(.horizontal, Lega.gutter)
                .padding(.top, 16)
                .padding(.bottom, 120) // 120pt bottom clearance for floating tab
            }
        }
        .navigationTitle("Lega Web Shield")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showSafeBrowser) {
            SafeBrowserSheet()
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
                    Text(shield.isShieldActive ? "Melindungi Safari, Chrome, Brave & aplikasi iOS" : "Aktifkan untuk memblokir pintasan otomatis & judol")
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
                        Text("Hentikan buka otomatis aplikasi Shopee/Lazada saat nonton film")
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
                        Text("Larang klik jebakan yang memicu popup tab kosong")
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

                Divider().background(Lega.line)

                Toggle(isOn: $shield.blockYouTubeAds) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Blokir Iklan Video YouTube")
                            .font(Lega.body())
                        Text("Lewati otomatis iklan video dan hilangkan banner sponsor")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
                .tint(Lega.accent)

                Divider().background(Lega.line)

                Toggle(isOn: $shield.youtubeBackgroundAudio) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Putar YouTube di Latar Belakang")
                            .font(Lega.body())
                        Text("Audio tetap menyala saat layar terkunci atau buka aplikasi lain")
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
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "lock.shield.fill")
                        .font(.title2)
                        .foregroundStyle(Lega.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Proteksi Multi-Browser (Chrome, Brave, Safari)")
                            .font(Lega.body(.headline))
                        Text("Enkripsi DNS DoH di level iOS untuk semua aplikasi")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }

                // 3-step visual instruction
                VStack(alignment: .leading, spacing: 8) {
                    guideStep(number: "1", text: "Tekan tombol 'Pasang Profil' di bawah (Safari akan meminta izin unduh)")
                    guideStep(number: "2", text: "Buka Pengaturan iPhone > ketuk 'Profil Diunduh'")
                    guideStep(number: "3", text: "Ketuk 'Pasang'. Selesai! Chrome, Brave, Safari terlindungi 100%")
                }
                .padding(10)
                .background(Lega.surface2.opacity(0.5), in: RoundedRectangle(cornerRadius: Lega.radiusSmall))

                Button {
                    LegaHaptic.impact(.medium)
                    shield.startProfileServerAndOpenInSafari()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.down.doc.fill")
                        Text("Pasang Profil DNS Shield Sekarang")
                            .font(Lega.body(.subheadline).weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    private func guideStep(number: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(number)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Lega.onAccent)
                .frame(width: 18, height: 18)
                .background(Lega.accent, in: Circle())
            Text(text)
                .font(.caption2)
                .foregroundStyle(Lega.fg)
        }
    }

    private var urlTesterCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("Uji Coba Filter Langsung", systemImage: "bolt.shield.fill")
                    .font(Lega.body(.headline))
                    .foregroundStyle(Lega.accent)

                Text("Ketik URL atau pilih contoh pintasan untuk menguji keampuhan filter secara langsung.")
                    .font(.caption2)
                    .foregroundStyle(Lega.fgMuted)

                HStack(spacing: 8) {
                    TextField("contoh: zeus-gacor88.com atau shope.ee", text: $testURLInput)
                        .textFieldStyle(.plain)
                        .padding(10)
                        .background(Lega.surface2, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
                        .autocapitalization(.none)
                        .disableAutocorrection(true)

                    Button("Tes") {
                        runTest(urlText: testURLInput)
                    }
                    .font(Lega.label().weight(.bold))
                    .foregroundStyle(Lega.onAccent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Lega.accent, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
                }

                // Quick presets
                HStack(spacing: 6) {
                    presetButton(title: "Judol Slot", url: "https://zeus-maxwin-gacor88.com")
                    presetButton(title: "Shopee Redirect", url: "https://shope.ee/universal-link")
                    presetButton(title: "Iklan Tracker", url: "https://pagead2.googlesyndication.com/ads/")
                }

                if let res = testResult {
                    HStack(spacing: 8) {
                        Image(systemName: testIsBlocked ? "xmark.shield.fill" : "checkmark.shield.fill")
                            .foregroundStyle(testIsBlocked ? Lega.danger : Lega.success)
                        Text(res)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(testIsBlocked ? Lega.danger : Lega.success)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        (testIsBlocked ? Lega.danger : Lega.success).opacity(0.12),
                        in: RoundedRectangle(cornerRadius: Lega.radiusSmall)
                    )
                }
            }
        }
    }

    private func presetButton(title: String, url: String) -> some View {
        Button {
            testURLInput = url
            runTest(urlText: url)
        } label: {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Lega.fg)
                .padding(.horizontal, 8).padding(.vertical, 5)
                .background(Lega.surface2, in: Capsule())
        }
    }

    private func runTest(urlText: String) {
        guard !urlText.isEmpty, let target = URL(string: urlText.contains("://") ? urlText : "https://\(urlText)") else {
            testResult = "Format URL tidak valid."
            testIsBlocked = false
            return
        }
        let check = shield.shouldBlockURL(target)
        if check.blocked {
            testIsBlocked = true
            testResult = "TERBLOKIR: \(check.reason)"
            LegaHaptic.warning()
        } else {
            testIsBlocked = false
            testResult = "LOLOS: Domain aman atau tidak masuk blacklist."
            LegaHaptic.success()
        }
    }

    private var safeBrowserCard: some View {
        Card {
            HStack(spacing: 12) {
                Image(systemName: "safari.fill")
                    .font(.title2)
                    .foregroundStyle(Lega.accent)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Peramban Aman Lega (In-App)")
                        .font(Lega.body(.subheadline).weight(.semibold))
                    Text("Jelajahi situs streaming tanpa gangguan pop-up atau tab judol")
                        .font(.caption2)
                        .foregroundStyle(Lega.fgMuted)
                }

                Spacer()

                Button {
                    showSafeBrowser = true
                } label: {
                    Text("Buka")
                        .font(Lega.label().weight(.bold))
                        .foregroundStyle(Lega.onAccent)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Lega.accent, in: Capsule())
                }
            }
        }
    }

    private var recentBlockEventsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Aktivitas Pemblokiran Terkini")
                    .font(Lega.body(.headline))
                Spacer()
                Button("Reset") {
                    shield.resetStats()
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(Lega.fgMuted)
            }

            ForEach(shield.recentEvents.prefix(5)) { ev in
                Card {
                    HStack(spacing: 10) {
                        Image(systemName: "nosign")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Lega.danger)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(ev.domain)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Text(ev.category)
                                .font(.caption2)
                                .foregroundStyle(Lega.fgMuted)
                        }
                        Spacer()
                        Text("Diblokir")
                            .font(.system(size: 9, weight: .heavy))
                            .foregroundStyle(Lega.danger)
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(Lega.danger.opacity(0.15), in: Capsule())
                    }
                }
            }
        }
    }
}

// MARK: - Safe Browser Sheet with WKWebView

struct SafeBrowserSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var urlString = "https://duckduckgo.com"
    @State private var canGoBack = false
    @State private var canGoForward = false
    @State private var isLoading = false
    @State private var blockedToast: String?

    var body: some View {
        NavigationStack {
            LegaScreen {
                VStack(spacing: 0) {
                    // Browser URL bar
                    HStack(spacing: 8) {
                        Image(systemName: "shield.lefthalf.filled")
                            .foregroundStyle(Lega.accent)
                        TextField("Cari atau masukkan web...", text: $urlString)
                            .textFieldStyle(.plain)
                            .font(.caption)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Lega.surface, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
                    .padding(.horizontal, Lega.gutter)
                    .padding(.vertical, 8)

                    if let toast = blockedToast {
                        Text(toast)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Lega.danger)
                            .padding(.horizontal, 12).padding(.vertical, 4)
                            .background(Lega.danger.opacity(0.12), in: Capsule())
                            .transition(.move(edge: .top).combined(with: .opacity))
                            .padding(.bottom, 4)
                    }

                    // WebView Representable
                    ShieldedWebView(
                        urlString: $urlString,
                        isLoading: $isLoading,
                        canGoBack: $canGoBack,
                        canGoForward: $canGoForward,
                        onBlocked: { reason in
                            blockedToast = "Dicegah: \(reason)"
                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                blockedToast = nil
                            }
                        }
                    )
                }
            }
            .navigationTitle("Peramban Aman")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Tutup") { dismiss() }
                        .foregroundStyle(Lega.accent)
                }
            }
        }
    }
}

// MARK: - Shielded WKWebView Implementation

struct ShieldedWebView: UIViewRepresentable {
    @Binding var urlString: String
    @Binding var isLoading: Bool
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    let onBlocked: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        // Activate background audio playback
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)

        let config = WKWebViewConfiguration()
        let pref = WKWebpagePreferences()
        pref.allowsContentJavaScript = true
        config.defaultWebpagePreferences = pref
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        // Injected YouTube Ad-Block & Background Playback Script
        let userContentController = WKUserContentController()
        let scriptSource = """
        (function() {
            function skipAds() {
                var skipBtn = document.querySelector('.ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button');
                if (skipBtn) { skipBtn.click(); }
                var adInterrupt = document.querySelector('.ad-showing, .ad-interrupting');
                var video = document.querySelector('video');
                if (video && adInterrupt) {
                    video.muted = true;
                    if (!isNaN(video.duration) && video.duration > 0) {
                        video.currentTime = video.duration;
                    }
                }
                var banners = document.querySelectorAll('ytd-promoted-sparkles-web-renderer, ytd-display-ad-renderer, #player-ads, .ytp-ad-overlay-container, ytd-ad-slot-renderer');
                for (var i = 0; i < banners.length; i++) {
                    banners[i].style.display = 'none';
                }
            }
            setInterval(skipAds, 400);

            document.addEventListener('visibilitychange', function(e) {
                e.stopImmediatePropagation();
            }, true);
            try {
                Object.defineProperty(document, 'hidden', { value: false, writable: false });
                Object.defineProperty(document, 'visibilityState', { value: 'visible', writable: false });
            } catch(e) {}
        })();
        """
        let userScript = WKUserScript(source: scriptSource, injectionTime: .atDocumentEnd, forMainFrameOnly: false)
        userContentController.addUserScript(userScript)
        config.userContentController = userContentController

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator

        if let url = URL(string: urlString) {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let parent: ShieldedWebView

        init(_ parent: ShieldedWebView) {
            self.parent = parent
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            let check = WebShieldService.shared.shouldBlockURL(url)
            if check.blocked {
                parent.onBlocked(check.reason)
                decisionHandler(.cancel)
                return
            }

            // Block unexpected target=_blank popups
            if WebShieldService.shared.blockPopups && navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
                decisionHandler(.cancel)
                return
            }

            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.isLoading = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.isLoading = false
            parent.canGoBack = webView.canGoBack
            parent.canGoForward = webView.canGoForward
            if let currentURL = webView.url?.absoluteString {
                parent.urlString = currentURL
            }
        }
    }
}
