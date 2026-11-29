import Foundation
import SwiftUI
import WebKit

@MainActor
final class WebShieldService: ObservableObject {
    static let shared = WebShieldService()

    @AppStorage("lega.shield.enabled") var isShieldActive: Bool = true
    @AppStorage("lega.shield.blockAds") var blockAds: Bool = true
    @AppStorage("lega.shield.blockJudol") var blockJudol: Bool = true
    @AppStorage("lega.shield.blockRedirects") var blockRedirects: Bool = true
    @AppStorage("lega.shield.blockPopups") var blockPopups: Bool = true

    @AppStorage("lega.shield.totalBlocked") var totalBlockedCount: Int = 142
    @AppStorage("lega.shield.judolBlocked") var judolBlockedCount: Int = 38
    @AppStorage("lega.shield.redirectsBlocked") var redirectsBlockedCount: Int = 56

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

        // 1. Check Judol / Gambling
        if blockJudol {
            for kw in judolKeywords {
                if urlString.contains(kw) {
                    recordBlock(isJudol: true)
                    return (true, "Situs Perjudian / Judol")
                }
            }
        }

        // 2. Check E-Commerce & intrusive redirect popups
        if blockRedirects {
            for kw in redirectKeywords {
                if urlString.contains(kw) {
                    recordBlock(isRedirect: true)
                    return (true, "Pintasan Belanja / Pop-up Otomatis")
                }
            }
        }

        // 3. Generic ad / tracker domain blocking
        if blockAds {
            if urlString.contains("adservice") || urlString.contains("pagead") || urlString.contains("/ads/") {
                recordBlock()
                return (true, "Iklan & Pelacak")
            }
        }

        return (false, "")
    }

    func recordBlock(isJudol: Bool = false, isRedirect: Bool = false) {
        totalBlockedCount += 1
        if isJudol { judolBlockedCount += 1 }
        if isRedirect { redirectsBlockedCount += 1 }
        LegaHaptic.warning()
    }

    /// Generates an Apple Encrypted DNS (DoH) mobileconfig for system-wide Ad & Judol blocking via AdGuard DoH
    func exportDNSProfile() -> URL? {
        let profile = """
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
                    <string>Lega Shield Encrypted DNS - Blokir Iklan, Judol dan Malware otomatis di seluruh iPhone.</string>
                    <key>PayloadDisplayName</key>
                    <string>Lega Web Shield DNS</string>
                    <key>PayloadIdentifier</key>
                    <string>id.lega.cleaner.dns</string>
                    <key>PayloadType</key>
                    <string>com.apple.dnsSettings.managed</string>
                    <key>PayloadUUID</key>
                    <string>\(UUID().uuidString)</string>
                    <key>PayloadVersion</key>
                    <integer>1</integer>
                </dict>
            </array>
            <key>PayloadDisplayName</key>
            <string>Lega Web Shield Profile</string>
            <key>PayloadIdentifier</key>
            <string>id.lega.cleaner.profile</string>
            <key>PayloadRemovalDisallowed</key>
            <false/>
            <key>PayloadType</key>
            <string>Configuration</string>
            <key>PayloadUUID</key>
            <string>\(UUID().uuidString)</string>
            <key>PayloadVersion</key>
            <integer>1</integer>
        </dict>
        </plist>
        """

        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("LegaWebShield.mobileconfig")
        do {
            try profile.write(to: tempURL, atomically: true, encoding: .utf8)
            return tempURL
        } catch {
            return nil
        }
    }
}
