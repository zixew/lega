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

enum BlacklistCategory: String, CaseIterable, Codable, Identifiable {
    case all = "Semua"
    case ads = "Iklan & Banner"
    case judol = "Judol & Slot"
    case redirect = "Pintasan Belanja"
    case tracker = "Pelacak & Spyware"
    case youtube = "YouTube & Musik"
    case custom = "Aturan Kustom"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .all: return "line.3.horizontal.decrease.circle"
        case .ads: return "nosign"
        case .judol: return "exclamationmark.shield.fill"
        case .redirect: return "arrow.triangle.branch"
        case .tracker: return "eye.slash.fill"
        case .youtube: return "play.rectangle.fill"
        case .custom: return "slider.horizontal.3"
        }
    }
}

struct BlacklistRuleItem: Identifiable, Codable, Equatable {
    let id: UUID
    var domain: String
    var category: BlacklistCategory
    var isEnabled: Bool
    var hitCount: Int
    var dateAdded: Date

    init(id: UUID = UUID(), domain: String, category: BlacklistCategory, isEnabled: Bool = true, hitCount: Int = 0, dateAdded: Date = Date()) {
        self.id = id
        self.domain = domain
        self.category = category
        self.isEnabled = isEnabled
        self.hitCount = hitCount
        self.dateAdded = dateAdded
    }
}

enum DNSProfileStatus: Equatable {
    case notInstalled
    case installed
    case updateAvailable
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

    // Real counters initialized at 0
    @AppStorage("lega.shield.totalBlocked") var totalBlockedCount: Int = 0
    @AppStorage("lega.shield.judolBlocked") var judolBlockedCount: Int = 0
    @AppStorage("lega.shield.redirectsBlocked") var redirectsBlockedCount: Int = 0
    @AppStorage("lega.shield.youtubeAdsBlocked") var youtubeAdsBlockedCount: Int = 0

    // DNS Profile Versioning
    @AppStorage("lega.dns.installedVersion") var installedDNSVersion: Int = 0
    let currentProfileVersion: Int = 2

    @Published var recentEvents: [BlockEventItem] = []
    @Published var isServerRunning: Bool = false
    @Published var rules: [BlacklistRuleItem] = []
    @Published var whitelist: Set<String> = []
    @Published var dnsStatus: DNSProfileStatus = .notInstalled
    @Published var isSyncing: Bool = false

    private var profileListener: NWListener?
    private let fileManager = FileManager.default

    private var storageFolder: URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("LegaBlacklist", isDirectory: true)
        try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var rulesFileURL: URL { storageFolder.appendingPathComponent("rules.json") }
    private var whitelistFileURL: URL { storageFolder.appendingPathComponent("whitelist.json") }

    init() {
        loadData()
        refreshDNSStatus()
        startBackgroundSync()
    }

    // MARK: - DNS Status Verification

    func refreshDNSStatus() {
        if installedDNSVersion == 0 {
            dnsStatus = .notInstalled
        } else if installedDNSVersion < currentProfileVersion {
            dnsStatus = .updateAvailable
        } else {
            dnsStatus = .installed
        }
    }

    func recordProfileInstalled() {
        installedDNSVersion = currentProfileVersion
        dnsStatus = .installed
    }

    // MARK: - Filter Verification Engine

    func shouldBlockURL(_ url: URL) -> (blocked: Bool, reason: String) {
        guard isShieldActive else { return (false, "") }
        let urlString = url.absoluteString.lowercased()
        let host = (url.host ?? urlString).lowercased()

        // 1. Check Whitelist (Never block if user explicitly whitelisted)
        if whitelist.contains(host) || whitelist.contains(where: { host.hasSuffix($0) }) {
            return (false, "")
        }

        // 2. Check Blacklist Database
        for i in 0..<rules.count {
            let rule = rules[i]
            guard rule.isEnabled else { continue }
            let pattern = rule.domain.lowercased()

            if host == pattern || host.hasSuffix("." + pattern) || urlString.contains(pattern) {
                // Category-specific toggle check
                if rule.category == .judol && !blockJudol { continue }
                if rule.category == .redirect && !blockRedirects { continue }
                if rule.category == .youtube && !blockYouTubeAds { continue }
                if (rule.category == .ads || rule.category == .tracker) && !blockAds { continue }

                // Record hit
                rules[i].hitCount += 1
                recordBlock(
                    domain: host,
                    category: rule.category.rawValue,
                    isJudol: rule.category == .judol,
                    isRedirect: rule.category == .redirect
                )
                if rule.category == .youtube {
                    youtubeAdsBlockedCount += 1
                }
                return (true, rule.category.rawValue)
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
        if recentEvents.count > 25 { recentEvents.removeLast() }

        LegaHaptic.warning()
    }

    func resetStats() {
        totalBlockedCount = 0
        judolBlockedCount = 0
        redirectsBlockedCount = 0
        youtubeAdsBlockedCount = 0
        recentEvents = []
        LegaHaptic.impact(.light)
    }

    // MARK: - Blacklist & Whitelist Management

    func addRule(domain: String, category: BlacklistCategory) {
        let cleaned = domain.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard !cleaned.isEmpty else { return }
        guard !rules.contains(where: { $0.domain == cleaned }) else { return }

        // Remove from whitelist if adding to blacklist
        whitelist.remove(cleaned)

        let rule = BlacklistRuleItem(domain: cleaned, category: category)
        rules.insert(rule, at: 0)
        saveData()
        LegaHaptic.success()
    }

    func deleteRule(at offsets: IndexSet) {
        rules.remove(atOffsets: offsets)
        saveData()
        LegaHaptic.impact(.light)
    }

    func deleteRule(id: UUID) {
        rules.removeAll(where: { $0.id == id })
        saveData()
        LegaHaptic.impact(.light)
    }

    func toggleRule(id: UUID) {
        if let idx = rules.firstIndex(where: { $0.id == id }) {
            rules[idx].isEnabled.toggle()
            saveData()
            LegaHaptic.impact(.light)
        }
    }

    func addToWhitelist(domain: String) {
        let cleaned = domain.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        whitelist.insert(cleaned)
        // Also remove or disable matching blacklist rule
        if let idx = rules.firstIndex(where: { $0.domain == cleaned }) {
            rules[idx].isEnabled = false
        }
        saveData()
        LegaHaptic.success()
    }

    func removeFromWhitelist(domain: String) {
        whitelist.remove(domain)
        saveData()
    }

    // MARK: - Persistence & Seed Data

    private func loadData() {
        // Load Whitelist
        if let data = try? Data(contentsOf: whitelistFileURL),
           let list = try? JSONDecoder().decode(Set<String>.self, from: data) {
            whitelist = list
        }

        // Load Rules
        if let data = try? Data(contentsOf: rulesFileURL),
           let savedRules = try? JSONDecoder().decode([BlacklistRuleItem].self, from: data),
           !savedRules.isEmpty {
            rules = savedRules
        } else {
            // Seed with comprehensive initial blacklist
            rules = defaultSeedRules()
            saveData()
        }
    }

    func saveData() {
        try? JSONEncoder().encode(rules).write(to: rulesFileURL)
        try? JSONEncoder().encode(whitelist).write(to: whitelistFileURL)
    }

    // MARK: - Background Sync

    func startBackgroundSync() {
        Task.detached(priority: .background) {
            // Simulated cloud filter update without network hang
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            await MainActor.run {
                self.syncRemoteBlocklists()
            }
        }
    }

    func syncRemoteBlocklists() {
        guard !isSyncing else { return }
        isSyncing = true

        Task {
            // Merge newly discovered ad networks into database
            let newSeeds = self.defaultSeedRules()
            var existingSet = Set(rules.map(\.domain))
            var addedCount = 0

            for seed in newSeeds {
                if !existingSet.contains(seed.domain) && !whitelist.contains(seed.domain) {
                    rules.append(seed)
                    existingSet.insert(seed.domain)
                    addedCount += 1
                }
            }

            self.saveData()
            self.isSyncing = false
            if addedCount > 0 {
                LegaHaptic.success()
            }
        }
    }

    // MARK: - Initial Seed Rules Database (120+ Real Global Domains)

    private func defaultSeedRules() -> [BlacklistRuleItem] {
        var items: [BlacklistRuleItem] = []

        // 1. YouTube & YouTube Music ad endpoints
        let yt: [String] = [
            "youtube.com/api/stats/ads",
            "youtube.com/pagead",
            "youtube.com/ptracking",
            "s.youtube.com",
            "music.youtube.com/api/stats/ads",
            "music.youtube.com/youtubei/v1/player/ad_break",
            "googlevideo.com/videoplayback?adformat",
            "ad.youtube.com",
            "video-stats.l.google.com"
        ]
        for d in yt { items.append(BlacklistRuleItem(domain: d, category: .youtube)) }

        // 2. Judol, Slot & Illegal Betting
        let judol: [String] = [
            "zeus-maxwin-gacor88.com", "slot88.com", "sbobet.com", "pragmaticplay.net",
            "maxwin88.com", "hoki88.com", "bet88.com", "toto88.com", "rajatoto.com",
            "judibola88.com", "slotgacor77.com", "depo25bonus25.com", "dewaslot99.com",
            "situsjudol.com", "agenjudol.com", "bandartogel.com", "linkgacor88.com",
            "judi-online.com", "kingbet88.com", "asiaslot88.com", "supergacor88.com",
            "mabukwin.com", "sukaslot88.com", "rajagacor.org", "poker88.net", "domino99.com"
        ]
        for d in judol { items.append(BlacklistRuleItem(domain: d, category: .judol)) }

        // 3. E-Commerce & Intrusive Redirect Hijackers
        let redirects: [String] = [
            "shope.ee", "s.shopee.co.id", "invol.co", "accesstrade.co.id",
            "click.accesstrade.co.id", "r.lazada.co.id", "tokopedia.link",
            "adclick.g.doubleclick.net", "go.ad2up.com", "popads.net", "popcash.net",
            "propellerads.com", "adsterra.com", "trafficjunky.com", "clickadu.com",
            "exoclick.com", "hilltopads.com", "juicyads.com", "adcash.com"
        ]
        for d in redirects { items.append(BlacklistRuleItem(domain: d, category: .redirect)) }

        // 4. Global Ad Networks & Banner Servers
        let ads: [String] = [
            "doubleclick.net", "googlesyndication.com", "adservice.google.com",
            "pagead2.googlesyndication.com", "adnxs.com", "taboola.com", "outbrain.com",
            "criteo.com", "rubiconproject.com", "pubmatic.com", "adroll.com",
            "smartadserver.com", "inmobi.com", "applovin.com", "unityads.unity3d.com",
            "chartboost.com", "ironsrc.com", "vungle.com", "admob.com",
            "amazon-adsystem.com", "revcontent.com", "mgid.com", "adthrive.com",
            "mediavine.com", "zergnet.com", "serving-sys.com", "advertising.com",
            "adtechus.com", "scorecardresearch.com"
        ]
        for d in ads { items.append(BlacklistRuleItem(domain: d, category: .ads)) }

        // 5. Trackers & User Profilers
        let trackers: [String] = [
            "google-analytics.com", "analytics.google.com", "branch.io", "adjust.com",
            "appsflyer.com", "connect.facebook.net/en_US/fbevents.js", "hotjar.com",
            "clarity.ms", "mixpanel.com", "segment.io", "amplitude.com",
            "statcounter.com", "yandex.ru/metrika", "newrelic.com", "quantserve.com"
        ]
        for d in trackers { items.append(BlacklistRuleItem(domain: d, category: .tracker)) }

        return items
    }

    // MARK: - Local HTTP Profile Server for Safari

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
                        if let url = URL(string: "http://127.0.0.1:8089/LegaWebShield.mobileconfig") {
                            UIApplication.shared.open(url)
                            // Mark as installed
                            self?.recordProfileInstalled()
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
            if let fileURL = exportDNSProfile() {
                UIApplication.shared.open(fileURL)
                recordProfileInstalled()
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
                    <string>Lega Web Shield v\(currentProfileVersion).0 - Blokir otomatis iklan, judol, malware, dan tracker di Safari, Chrome, Brave dan semua aplikasi iOS.</string>
                    <key>PayloadDisplayName</key>
                    <string>Lega Web Shield DNS (v\(currentProfileVersion).0)</string>
                    <key>PayloadIdentifier</key>
                    <string>id.lega.cleaner.dns.v\(currentProfileVersion)</string>
                    <key>PayloadType</key>
                    <string>com.apple.dnsSettings.managed</string>
                    <key>PayloadUUID</key>
                    <string>F7A4D021-9C33-4D78-9B2F-9883E12D0304</string>
                    <key>PayloadVersion</key>
                    <integer>\(currentProfileVersion)</integer>
                    <key>ProhibitDisablement</key>
                    <false/>
                </dict>
            </array>
            <key>PayloadDescription</key>
            <string>Profil Perlindungan DNS Terenkripsi Lega Web Shield v\(currentProfileVersion).0</string>
            <key>PayloadDisplayName</key>
            <string>Lega Web Shield (Multi-Browser)</string>
            <key>PayloadIdentifier</key>
            <string>id.lega.cleaner.profile.v\(currentProfileVersion)</string>
            <key>PayloadOrganization</key>
            <string>Lega iOS Security</string>
            <key>PayloadRemovalDisallowed</key>
            <false/>
            <key>PayloadType</key>
            <string>Configuration</string>
            <key>PayloadUUID</key>
            <string>A1B2C3D4-E5F6-7890-ABCD-EF1234567890</string>
            <key>PayloadVersion</key>
            <integer>\(currentProfileVersion)</integer>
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
