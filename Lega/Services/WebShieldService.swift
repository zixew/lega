import Foundation
import SwiftUI
import WebKit
import Network

struct BlockEventItem: Identifiable, Codable {
    let id: UUID
    let domain: String
    let category: String
    let timestamp: Date
}

@MainActor
final class WebShieldService: ObservableObject {
    static let shared = WebShieldService()

    @AppStorage("lega.shield.enabled") var isShieldActive: Bool = true
    @AppStorage("lega.shield.blockAds") var blockAds: Bool = true
    @AppStorage("lega.shield.blockJudol") var blockJudol: Bool = true
    @AppStorage("lega.shield.blockRedirects") var blockRedirects: Bool = true
    @AppStorage("lega.shield.blockPopups") var blockPopups: Bool = true
    @AppStorage("lega.shield.blockYouTubeAds") var blockYouTubeAds: Bool = true
    @AppStorage("lega.shield.youtubeBackgroundAudio") var youtubeBackgroundAudio: Bool = true

    // Real counters initialized at 0 (never fake mock numbers)
    @AppStorage("lega.shield.totalBlocked") var totalBlockedCount: Int = 0
    @AppStorage("lega.shield.judolBlocked") var judolBlockedCount: Int = 0
    @AppStorage("lega.shield.redirectsBlocked") var redirectsBlockedCount: Int = 0
    @AppStorage("lega.shield.youtubeAdsBlocked") var youtubeAdsBlockedCount: Int = 0

    @Published var recentEvents: [BlockEventItem] = []
    @Published var isServerRunning: Bool = false

    private var profileListener: NWListener?

    // Blacklist keywords for gambling / judol / slot
    let judolKeywords: [String] = [
        "slot", "judol", "gacor", "zeus", "maxwin", "pragmatic",
        "sbobet", "bet88", "toto", "casino", "judi", "togel",
        "hoki88", "depo", "taruhan", "poker", "roulette"
    ]

    // Blacklist patterns for unwanted e-commerce / affiliate hijacking
    let redirectKeywords: [String] = [
        "shope.ee", "shopee.co.id/universal-link", "s.shopee.co.id",
        "lazada.co.id", "tokopedia.link", "invol.co", "accesstrade",
        "adclick", "clickadu", "adsterra", "popads", "trafficjunky",
        "doubleclick", "syndication", "exoclick", "propellerads"
    ]

    func shouldBlockURL(_ url: URL) -> (blocked: Bool, reason: String) {
        guard isShieldActive else { return (false, "") }
        let urlString = url.absoluteString.lowercased()
        let host = url.host ?? urlString

        // 1. Check Judol / Gambling
        if blockJudol {
            for kw in judolKeywords {
                if urlString.contains(kw) {
                    recordBlock(domain: host, category: "Judol & Slot", isJudol: true)
                    return (true, "Situs Perjudian / Judol")
                }
            }
        }

        // 2. Check E-Commerce & intrusive redirect popups
        if blockRedirects {
            for kw in redirectKeywords {
                if urlString.contains(kw) {
                    recordBlock(domain: host, category: "Pintasan Redirect", isRedirect: true)
                    return (true, "Pintasan Belanja / Pop-up Otomatis")
                }
            }
        }

        // 3. YouTube Ad endpoints
        if blockYouTubeAds {
            if urlString.contains("youtube.com/api/stats/ads") ||
               urlString.contains("youtube.com/pagead") ||
               urlString.contains("youtube.com/ptracking") ||
               (urlString.contains("googlevideo.com") && urlString.contains("adformat")) {
                youtubeAdsBlockedCount += 1
                recordBlock(domain: "YouTube Ad Stream", category: "Iklan YouTube")
                return (true, "Iklan Video YouTube")
            }
        }

        // 4. Generic ad / tracker domain blocking
        if blockAds {
            if urlString.contains("adservice") || urlString.contains("pagead") || urlString.contains("/ads/") || urlString.contains("doubleclick") {
                recordBlock(domain: host, category: "Iklan & Pelacak")
                return (true, "Iklan & Pelacak")
            }
        }

        return (false, "")
    }

    func recordBlock(domain: String = "Situs Pelacak", category: String = "Iklan", isJudol: Bool = false, isRedirect: Bool = false) {
        totalBlockedCount += 1
        if isJudol { judolBlockedCount += 1 }
        if isRedirect { redirectsBlockedCount += 1 }

        let event = BlockEventItem(id: UUID(), domain: domain, category: category, timestamp: Date())
        recentEvents.insert(event, at: 0)
        if recentEvents.count > 20 { recentEvents.removeLast() }

        LegaHaptic.warning()
    }

    func resetStats() {
        totalBlockedCount = 0
        judolBlockedCount = 0
        redirectsBlockedCount = 0
        recentEvents = []
        LegaHaptic.impact(.light)
    }

    // MARK: - Local HTTP Profile Server for Safari
    // Opens .mobileconfig in Safari via localhost without black screen or third-party sheets

    func startProfileServerAndOpenInSafari() {
        stopProfileServer()

        do {
            let port = NWEndpoint.Port(integerLiteral: 8089)
            let params = NWParameters.tcp
            let listener = try NWListener(using: params, on: port)

            listener.newConnectionHandler = { [weak self] connection in
                connection.start(queue: .main)
                connection.receive(minimumIncompleteLength: 1, maximumLength: 1024) { data, _, _, _ in
                    guard let self else { return }
                    let profileXML = self.generateDNSProfileString()
                    let profileData = profileXML.data(using: .utf8) ?? Data()

                    let httpResponse = """
                    HTTP/1.1 200 OK\r
                    Content-Type: application/x-apple-aspen-config\r
                    Content-Disposition: attachment; filename="LegaWebShield.mobileconfig"\r
                    Content-Length: \(profileData.count)\r
                    Connection: close\r
                    \r

                    """
                    var fullData = httpResponse.data(using: .utf8) ?? Data()
                    fullData.append(profileData)

                    connection.send(content: fullData, completion: .contentProcessed({ _ in
                        connection.cancel()
                    }))
                }
            }

            listener.stateUpdateHandler = { [weak self] state in
                DispatchQueue.main.async {
                    switch state {
                    case .ready:
                        self?.isServerRunning = true
                        // Open localhost URL in Safari to trigger iOS Profile Download dialog
                        if let url = URL(string: "http://127.0.0.1:8089/LegaWebShield.mobileconfig") {
                            UIApplication.shared.open(url)
                        }
                    case .failed, .cancelled:
                        self?.isServerRunning = false
                    default:
                        break
                    }
                }
            }

            listener.start(queue: .main)
            profileListener = listener
        } catch {
            // Fallback: save to temp and open directly
            if let fileURL = exportDNSProfile() {
                UIApplication.shared.open(fileURL)
            }
        }
    }

    func stopProfileServer() {
        profileListener?.cancel()
        profileListener = nil
        isServerRunning = false
    }

    func generateDNSProfileString() -> String {
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>PayloadContent</key>
            <array>
                <dict>
                    <key>DNSSettings</key>
                    <dict>
                        <key>DNSProtocol</key>
                        <string>HTTPS</string>
                        <key>ServerURL</key>
                        <string>https://dns.adguard-dns.com/dns-query</string>
                    </dict>
                    <key>PayloadDescription</key>
                    <string>Lega Web Shield - Blokir otomatis iklan, judol, malware di Safari, Chrome, Brave dan semua aplikasi iOS.</string>
                    <key>PayloadDisplayName</key>
                    <string>Lega Web Shield DNS</string>
                    <key>PayloadIdentifier</key>
                    <string>id.lega.cleaner.dns</string>
                    <key>PayloadType</key>
                    <string>com.apple.dnsSettings.managed</string>
                    <key>PayloadUUID</key>
                    <string>F7A4D021-9C33-4D78-9B2F-9883E12D0304</string>
                    <key>PayloadVersion</key>
                    <integer>1</integer>
                    <key>ProhibitDisablement</key>
                    <false/>
                </dict>
            </array>
            <key>PayloadDescription</key>
            <string>Profil Perlindungan DNS Terenkripsi Lega Web Shield</string>
            <key>PayloadDisplayName</key>
            <string>Lega Web Shield (Multi-Browser)</string>
            <key>PayloadIdentifier</key>
            <string>id.lega.cleaner.profile</string>
            <key>PayloadOrganization</key>
            <string>Lega iOS Security</string>
            <key>PayloadRemovalDisallowed</key>
            <false/>
            <key>PayloadType</key>
            <string>Configuration</string>
            <key>PayloadUUID</key>
            <string>A1B2C3D4-E5F6-7890-ABCD-EF1234567890</string>
            <key>PayloadVersion</key>
            <integer>1</integer>
        </dict>
        </plist>
        """
    }

    func exportDNSProfile() -> URL? {
        let content = generateDNSProfileString()
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("LegaWebShield.mobileconfig")
        do {
            try content.write(to: tempURL, atomically: true, encoding: .utf8)
            return tempURL
        } catch {
            return nil
        }
    }
}
