import SwiftUI
import WebKit
import AVFoundation

struct WebShieldView: View {
    @ObservedObject private var shield = WebShieldService.shared
    @State private var showSafeBrowser = false
    @State private var showBlacklistManager = false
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

                    // System-wide DNS Profile Install Card with Status Check
                    dnsProfileCard

                    // Manage Blacklist Card (Search, Filter, Delete, Whitelist)
                    manageBlacklistCard

                    // Live Interactive URL Tester
                    urlTesterCard

                    // Safe Web Browser launcher
                    safeBrowserCard

                    // Recent real block logs
                    if !shield.recentEvents.isEmpty {
                        recentBlockEventsSection
                    }
                }
                .padding(.horizontal, Lega.gutter)
                .padding(.top, 16)
                .padding(.bottom, 120)
            }
        }
        .navigationTitle("Lega Web Shield")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showSafeBrowser) {
            SafeBrowserSheet()
        }
        .sheet(isPresented: $showBlacklistManager) {
            NavigationStack {
                BlacklistManagerView()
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
                    Text(shield.isShieldActive ? "Melindungi Safari, Chrome, Brave, YouTube & semua aplikasi" : "Aktifkan untuk memblokir pintasan otomatis & judol")
                        .font(Lega.label())
                        .foregroundStyle(Lega.fgMuted)
                }

                Toggle("", isOn: $shield.isShieldActive)
                    .labelsHidden()
                    .tint(Lega.accent)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
    }

    private var metricsStatsGrid: some View {
        HStack(spacing: 10) {
            metricCard(title: "Iklan", count: shield.totalBlockedCount - shield.judolBlockedCount - shield.redirectsBlockedCount, icon: "nosign")
            metricCard(title: "Judol/Slot", count: shield.judolBlockedCount, icon: "exclamationmark.shield")
            metricCard(title: "Redirect", count: shield.redirectsBlockedCount, icon: "arrow.triangle.branch")
        }
    }

    private func metricCard(title: String, count: Int, icon: String) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Lega.accent)

                Text("\(max(count, 0))")
                    .font(Lega.display(.title2))
                    .foregroundStyle(Lega.fg)
                    .contentTransition(.numericText())

                Text(title)
                    .font(.caption2)
                    .foregroundStyle(Lega.fgMuted)
            }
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
                        Text("Blokir Iklan YouTube & YouTube Music")
                            .font(Lega.body())
                        Text("Lewati otomatis iklan video/audio dan hilangkan banner sponsor")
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
                        Text("Musik tetap menyala saat layar terkunci atau buka aplikasi lain")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
                .tint(Lega.accent)
            }
        }
    }

    // MARK: - DNS Profile Card with Verification & Dynamic Button

    private var dnsProfileCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "lock.shield.fill")
                        .font(.title2)
                        .foregroundStyle(Lega.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Proteksi DNS Sistem (Multi-Browser)")
                                .font(Lega.body(.headline))
                            Spacer()
                            dnsStatusBadge
                        }
                        Text("Enkripsi DNS DoH di level iOS untuk Safari, Chrome, Brave & semua aplikasi")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    guideStep(number: "1", text: "Tekan tombol 'Pasang / Perbarui Profil' (Safari akan meminta izin unduh)")
                    guideStep(number: "2", text: "Buka Pengaturan iPhone > ketuk 'Profil Diunduh'")
                    guideStep(number: "3", text: "Ketuk 'Pasang'. Selesai! Chrome, Brave, Safari terlindungi 100%")
                }
                .padding(10)
                .background(Lega.surface2.opacity(0.5), in: RoundedRectangle(cornerRadius: Lega.radiusSmall))

                // Dynamic Action Button depending on status
                if shield.dnsStatus == .installed {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(Lega.success)
                        Text("Profil DNS Shield Aktif Terpasang")
                            .font(Lega.body(.subheadline).weight(.semibold))
                            .foregroundStyle(Lega.success)
                        Spacer()
                        Button("Perbarui") {
                            shield.startProfileServerAndOpenInSafari()
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Lega.accent)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(Lega.surface2, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
                    .overlay(RoundedRectangle(cornerRadius: Lega.radiusSmall).stroke(Lega.success.opacity(0.3), lineWidth: 1))
                } else if shield.dnsStatus == .updateAvailable {
                    Button {
                        LegaHaptic.impact(.medium)
                        shield.startProfileServerAndOpenInSafari()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                            Text("Perbarui Profil DNS Shield (v\(shield.currentProfileVersion).0)")
                                .font(Lega.body(.subheadline).weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else {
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
    }

    private var dnsStatusBadge: some View {
        Group {
            switch shield.dnsStatus {
            case .installed:
                Text("Aktif Terpasang")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Lega.success)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Lega.success.opacity(0.15), in: Capsule())
            case .updateAvailable:
                Text("Pembaruan Tersedia")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Lega.warning)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Lega.warning.opacity(0.15), in: Capsule())
            case .notInstalled:
                Text("Belum Terpasang")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Lega.fgMuted)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Lega.surface2, in: Capsule())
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

    // MARK: - Manage Blacklist Card

    private var manageBlacklistCard: some View {
        Button(action: {
            LegaHaptic.impact(.light)
            showBlacklistManager = true
        }) {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: "list.bullet.rectangle.portrait.fill")
                        .font(.title2)
                        .foregroundStyle(Lega.accent)
                        .frame(width: 32)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("Daftar Aturan Blacklist")
                                .font(Lega.body(.headline))
                                .foregroundStyle(Lega.fg)
                            Text("\(shield.rules.count) aturan")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Lega.onAccent)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Lega.accent, in: Capsule())
                        }
                        Text("Cari, filter kategori, hapus aturan atau whitelist agar bebas salah blokir")
                            .font(.caption2)
                            .foregroundStyle(Lega.fgMuted)
                            .lineLimit(1)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Lega.fgMuted)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - URL Tester Card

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

                if let result = testResult {
                    HStack(spacing: 8) {
                        Image(systemName: testIsBlocked ? "xmark.circle.fill" : "checkmark.circle.fill")
                            .foregroundStyle(testIsBlocked ? Lega.danger : Lega.success)
                        Text(result)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(testIsBlocked ? Lega.danger : Lega.success)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background((testIsBlocked ? Lega.danger : Lega.success).opacity(0.12), in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
                    .transition(.scale.combined(with: .opacity))
                }
            }
        }
    }

    private func presetButton(title: String, url: String) -> some View {
        Button(title) {
            testURLInput = url
            runTest(urlText: url)
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(Lega.fg)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Lega.surface2, in: Capsule())
    }

    private func runTest(urlText: String) {
        guard let target = URL(string: urlText.hasPrefix("http") ? urlText : "https://" + urlText) else {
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
            testResult = "AMAN: URL diizinkan lewat"
            LegaHaptic.success()
        }
    }

    // MARK: - Safe Web Browser Card

    private var safeBrowserCard: some View {
        Card {
            HStack(spacing: 14) {
                Image(systemName: "safari.fill")
                    .font(.title)
                    .foregroundStyle(Lega.accent)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Peramban Aman Lega (In-App)")
                        .font(Lega.body(.headline))
                        .foregroundStyle(Lega.fg)
                    Text("Nonton streaming & YouTube tanpa popup judol dan iklan")
                        .font(.caption2)
                        .foregroundStyle(Lega.fgMuted)
                }

                Spacer()

                Button("Buka") {
                    LegaHaptic.impact(.medium)
                    showSafeBrowser = true
                }
                .font(Lega.label().weight(.bold))
                .foregroundStyle(Lega.onAccent)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Lega.accent, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
            }
        }
    }

    // MARK: - Recent Real Block Events

    private var recentBlockEventsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Aktivitas Pemblokiran Terkini")
                    .font(Lega.label().weight(.bold))
                    .foregroundStyle(Lega.fg)
                Spacer()
                Button("Reset") {
                    shield.resetStats()
                }
                .font(.caption)
                .foregroundStyle(Lega.fgMuted)
            }

            ForEach(shield.recentEvents.prefix(6)) { event in
                Card {
                    HStack(spacing: 12) {
                        Image(systemName: "shield.slash.fill")
                            .foregroundStyle(Lega.danger)
                            .font(.caption)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.domain)
                                .font(Lega.body(.subheadline))
                                .foregroundStyle(Lega.fg)
                                .lineLimit(1)
                            Text(event.category)
                                .font(.caption2)
                                .foregroundStyle(Lega.fgMuted)
                        }

                        Spacer()

                        Text("Diblokir")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Lega.danger)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Lega.danger.opacity(0.15), in: Capsule())
                    }
                }
            }
        }
    }
}

// MARK: - BlacklistManagerView (Search, Filter, Delete, Whitelist, Add Custom)

struct BlacklistManagerView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var shield = WebShieldService.shared
    @State private var searchText: String = ""
    @State private var selectedCategory: BlacklistCategory = .all
    @State private var showAddCustomSheet: Bool = false
    @State private var showWhitelistSheet: Bool = false

    @State private var newDomainInput: String = ""
    @State private var newCategoryInput: BlacklistCategory = .ads

    private var filteredRules: [BlacklistRuleItem] {
        shield.rules.filter { rule in
            let matchesCategory = selectedCategory == .all || rule.category == selectedCategory
            let matchesSearch = searchText.isEmpty || rule.domain.localizedCaseInsensitiveContains(searchText)
            return matchesCategory && matchesSearch
        }
    }

    var body: some View {
        LegaScreen {
            VStack(spacing: 0) {
                // Search Bar
                searchHeader

                // Category Filter Pills
                categoryFilterBar

                // Content list
                if filteredRules.isEmpty {
                    Spacer()
                    EmptyState(
                        symbol: "line.3.horizontal.decrease.circle",
                        title: "Tidak Ada Aturan",
                        message: "Tidak ditemukan aturan yang cocok dengan kata kunci pencarian Anda."
                    )
                    Spacer()
                } else {
                    List {
                        ForEach(filteredRules) { rule in
                            ruleRow(rule)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 4, leading: Lega.gutter, bottom: 4, trailing: Lega.gutter))
                        }
                        .onDelete(perform: deleteRules)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .navigationTitle("Kelola Blacklist")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Tutup") { dismiss() }
                    .font(Lega.body())
                    .foregroundStyle(Lega.accent)
            }
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 12) {
                    Button(action: {
                        shield.syncRemoteBlocklists()
                    }) {
                        if shield.isSyncing {
                            ProgressView().tint(Lega.accent)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .foregroundStyle(Lega.accent)
                        }
                    }
                    .disabled(shield.isSyncing)

                    Button(action: {
                        newDomainInput = ""
                        showAddCustomSheet = true
                    }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Lega.accent)
                    }
                }
            }
        }
        .sheet(isPresented: $showAddCustomSheet) {
            addCustomRuleSheet
        }
        .sheet(isPresented: $showWhitelistSheet) {
            whitelistManagerSheet
        }
    }

    private var searchHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Lega.fgMuted)
                TextField("Cari domain atau keyword...", text: $searchText)
                    .textFieldStyle(.plain)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
            }
            .padding(10)
            .background(Lega.surface, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))

            Button(action: { showWhitelistSheet = true }) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.title3)
                    .foregroundStyle(Lega.success)
                    .padding(8)
                    .background(Lega.surface, in: Circle())
            }
            .accessibilityLabel("Daftar Whitelist")
        }
        .padding(.horizontal, Lega.gutter)
        .padding(.top, 10)
    }

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(BlacklistCategory.allCases) { cat in
                    Button(action: {
                        LegaHaptic.impact(.light)
                        selectedCategory = cat
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: cat.symbol)
                                .font(.caption2)
                            Text(cat.rawValue)
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            selectedCategory == cat ? AnyShapeStyle(Lega.accent) : AnyShapeStyle(Lega.surface),
                            in: Capsule()
                        )
                        .foregroundStyle(selectedCategory == cat ? Lega.onAccent : Lega.fg)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Lega.gutter)
            .padding(.vertical, 10)
        }
    }

    private func ruleRow(_ rule: BlacklistRuleItem) -> some View {
        Card {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(rule.domain)
                        .font(Lega.body(.subheadline).weight(.semibold))
                        .foregroundStyle(rule.isEnabled ? Lega.fg : Lega.fgMuted)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Text(rule.category.rawValue)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(categoryColor(rule.category))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(categoryColor(rule.category).opacity(0.15), in: Capsule())

                        if rule.hitCount > 0 {
                            Text("\(rule.hitCount)x diblokir")
                                .font(.caption2)
                                .foregroundStyle(Lega.fgMuted)
                        }
                    }
                }

                Spacer()

                // Whitelist action (Avoid false positive)
                Button(action: {
                    shield.addToWhitelist(domain: rule.domain)
                }) {
                    Image(systemName: "hand.thumbsup.fill")
                        .font(.caption)
                        .foregroundStyle(Lega.success)
                        .padding(6)
                        .background(Lega.success.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tambahkan ke daftar aman (Whitelist)")

                // Enable/Disable switch
                Toggle("", isOn: Binding(
                    get: { rule.isEnabled },
                    set: { _ in shield.toggleRule(id: rule.id) }
                ))
                .labelsHidden()
                .tint(Lega.accent)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                shield.deleteRule(id: rule.id)
            } label: {
                Label("Hapus", systemImage: "trash.fill")
            }
        }
    }

    private func deleteRules(at offsets: IndexSet) {
        for idx in offsets {
            let item = filteredRules[idx]
            shield.deleteRule(id: item.id)
        }
    }

    private func categoryColor(_ category: BlacklistCategory) -> Color {
        switch category {
        case .all: return Lega.fg
        case .ads: return Color.orange
        case .judol: return Lega.danger
        case .redirect: return Color.purple
        case .tracker: return Color.blue
        case .youtube: return Color.red
        case .custom: return Lega.accent
        }
    }

    // MARK: - Add Custom Rule Sheet

    private var addCustomRuleSheet: some View {
        NavigationStack {
            LegaScreen {
                VStack(spacing: 16) {
                    Text("Tambahkan Domain ke Blacklist")
                        .font(Lega.display(.title3))
                        .foregroundStyle(Lega.fg)
                        .padding(.top, 10)

                    TextField("Domain (contoh: iklan-jelek.com)", text: $newDomainInput)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Lega.surface, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
                        .autocapitalization(.none)
                        .disableAutocorrection(true)

                    Picker("Kategori", selection: $newCategoryInput) {
                        ForEach(BlacklistCategory.allCases.filter { $0 != .all }) { cat in
                            Text(cat.rawValue).tag(cat)
                        }
                    }
                    .pickerStyle(.segmented)

                    Spacer()

                    Button("Simpan Aturan") {
                        shield.addRule(domain: newDomainInput, category: newCategoryInput)
                        showAddCustomSheet = false
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(newDomainInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(Lega.gutter)
            }
            .navigationTitle("Aturan Kustom")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Batal") { showAddCustomSheet = false }
                        .foregroundStyle(Lega.accent)
                }
            }
        }
    }

    // MARK: - Whitelist Manager Sheet

    private var whitelistManagerSheet: some View {
        NavigationStack {
            LegaScreen {
                if shield.whitelist.isEmpty {
                    EmptyState(
                        symbol: "checkmark.shield",
                        title: "Belum Ada Whitelist",
                        message: "Domain yang Anda kecualikan dari blokir akan tampil di sini untuk menghindari salah blokir."
                    )
                } else {
                    List {
                        ForEach(Array(shield.whitelist).sorted(), id: \.self) { domain in
                            Card {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(domain)
                                            .font(Lega.body(.subheadline).weight(.semibold))
                                            .foregroundStyle(Lega.fg)
                                        Text("Diizinkan (Tidak Pernah Diblokir)")
                                            .font(.caption2)
                                            .foregroundStyle(Lega.success)
                                    }
                                    Spacer()
                                    Button("Hapus") {
                                        shield.removeFromWhitelist(domain: domain)
                                    }
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Lega.danger)
                                }
                            }
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Daftar Whitelist (Aman)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Selesai") { showWhitelistSheet = false }
                        .foregroundStyle(Lega.accent)
                }
            }
        }
    }
}

// MARK: - Safe Web Browser Sheet with Full YouTube Premium Experience

struct SafeBrowserSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var currentURL: String = "https://m.youtube.com"
    @State private var addressBarInput: String = "https://m.youtube.com"
    @State private var isLoading = false
    @State private var canGoBack = false
    @State private var canGoForward = false
    @State private var blockedCount = 0
    @State private var lastBlockedReason: String?

    // YouTube Premium Features State
    @State private var currentSpeed: Double = 1.0
    @State private var isAudioOnlyMode: Bool = false
    @State private var sleepTimerMinutes: Int = 0
    @State private var sleepTimerSecondsRemaining: Int = 0
    @State private var sleepTimerActive: Bool = false
    @State private var triggerPiPToken = UUID()
    @State private var speedCommandToken: (UUID, Double) = (UUID(), 1.0)
    @State private var audioOnlyCommandToken: (UUID, Bool) = (UUID(), false)
    @State private var pauseCommandToken = UUID()

    let sleepTimerPublisher = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Top control bar
                topAddressBar

                // Premium Feature Bar (PiP, Speed, Audio Only, Sleep Timer)
                premiumToolbar

                // The shielded webview with Premium Engine
                ShieldedWebView(
                    urlString: $currentURL,
                    isLoading: $isLoading,
                    canGoBack: $canGoBack,
                    canGoForward: $canGoForward,
                    triggerPiPToken: triggerPiPToken,
                    speedCommand: speedCommandToken,
                    audioOnlyCommand: audioOnlyCommandToken,
                    pauseCommand: pauseCommandToken
                ) { reason in
                    blockedCount += 1
                    lastBlockedReason = reason
                    LegaHaptic.warning()
                }
            }
            .background(Lega.bg)
            .navigationBarHidden(true)
            .onReceive(sleepTimerPublisher) { _ in
                guard sleepTimerActive, sleepTimerSecondsRemaining > 0 else { return }
                sleepTimerSecondsRemaining -= 1
                if sleepTimerSecondsRemaining == 0 {
                    sleepTimerActive = false
                    pauseCommandToken = UUID()
                    LegaHaptic.warning()
                }
            }
        }
    }

    private var topAddressBar: some View {
        HStack(spacing: 8) {
            Button(action: { dismiss() }) {
                Image(systemName: "xmark")
                    .font(.body.weight(.bold))
                    .foregroundStyle(Lega.fg)
            }

            HStack(spacing: 6) {
                Image(systemName: "crown.fill")
                    .font(.caption2)
                    .foregroundStyle(Color.yellow)

                TextField("Ketik web atau cari...", text: $addressBarInput)
                    .textFieldStyle(.plain)
                    .font(.caption)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .onSubmit {
                        navigateTo(addressBarInput)
                    }

                if isLoading {
                    ProgressView().scaleEffect(0.7)
                }
            }
            .padding(8)
            .background(Lega.surface2, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))

            Button("Buka") {
                navigateTo(addressBarInput)
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(Lega.accent)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Lega.surface)
    }

    private var premiumToolbar: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                // Quick Web Presets
                presetWebButton(title: "YouTube", url: "https://m.youtube.com", icon: "play.rectangle.fill")
                presetWebButton(title: "YT Music", url: "https://music.youtube.com", icon: "music.note")

                Spacer()

                // PiP Floating Player Button
                Button(action: {
                    LegaHaptic.impact(.medium)
                    triggerPiPToken = UUID()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "pip.enter")
                            .font(.system(size: 10, weight: .bold))
                        Text("PiP")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Lega.accent, in: Capsule())
                    .foregroundStyle(Lega.onAccent)
                }

                // Playback Speed Menu
                Menu {
                    Button("0.75x") { setSpeed(0.75) }
                    Button("1.0x (Normal)") { setSpeed(1.0) }
                    Button("1.25x") { setSpeed(1.25) }
                    Button("1.5x (Cepat)") { setSpeed(1.5) }
                    Button("2.0x (Sangat Cepat)") { setSpeed(2.0) }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "gauge.with.needle")
                            .font(.system(size: 9))
                        Text(currentSpeed == 1.0 ? "1x" : "\(String(format: "%.2g", currentSpeed))x")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .background(Lega.surface2, in: Capsule())
                    .foregroundStyle(Lega.fg)
                }

                // Audio Only Toggle
                Button(action: {
                    LegaHaptic.impact(.light)
                    isAudioOnlyMode.toggle()
                    audioOnlyCommandToken = (UUID(), isAudioOnlyMode)
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: isAudioOnlyMode ? "headphones" : "tv")
                            .font(.system(size: 9))
                        Text(isAudioOnlyMode ? "Audio Saja" : "Video")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .background(isAudioOnlyMode ? AnyShapeStyle(Lega.accent) : AnyShapeStyle(Lega.surface2), in: Capsule())
                    .foregroundStyle(isAudioOnlyMode ? Lega.onAccent : Lega.fg)
                }

                // Sleep Timer Menu
                Menu {
                    Button("Matikan Timer") { stopSleepTimer() }
                    Button("15 Menit") { startSleepTimer(minutes: 15) }
                    Button("30 Menit") { startSleepTimer(minutes: 30) }
                    Button("45 Menit") { startSleepTimer(minutes: 45) }
                    Button("60 Menit") { startSleepTimer(minutes: 60) }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: sleepTimerActive ? "timer" : "moon.zzz.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(sleepTimerActive ? Lega.warning : Lega.fg)
                        if sleepTimerActive {
                            Text("\(sleepTimerSecondsRemaining / 60)m")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Lega.warning)
                        } else {
                            Text("Timer")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Lega.fg)
                        }
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .background(sleepTimerActive ? Lega.warning.opacity(0.18) : Lega.surface2, in: Capsule())
                }
            }

            // Zero Ads & Shield Indicator
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(Lega.success)
                    Text("YouTube Premium Experience Aktif (Bebas Iklan • Putar Latar Belakang)")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Lega.fgMuted)
                }

                Spacer()

                if blockedCount > 0 {
                    Text("\(blockedCount) iklan/pop-up ditepis")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Lega.danger)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Lega.danger.opacity(0.15), in: Capsule())
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Lega.surface.opacity(0.95))
    }

    private func setSpeed(_ speed: Double) {
        LegaHaptic.impact(.light)
        currentSpeed = speed
        speedCommandToken = (UUID(), speed)
    }

    private func startSleepTimer(minutes: Int) {
        LegaHaptic.impact(.medium)
        sleepTimerMinutes = minutes
        sleepTimerSecondsRemaining = minutes * 60
        sleepTimerActive = true
    }

    private func stopSleepTimer() {
        sleepTimerActive = false
        sleepTimerSecondsRemaining = 0
    }

    private func presetWebButton(title: String, url: String, icon: String) -> some View {
        Button(action: {
            addressBarInput = url
            navigateTo(url)
        }) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 9))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Lega.surface2, in: Capsule())
            .foregroundStyle(Lega.fg)
        }
    }

    private func navigateTo(_ text: String) {
        var str = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !str.hasPrefix("http://") && !str.hasPrefix("https://") {
            if str.contains(".") && !str.contains(" ") {
                str = "https://" + str
            } else {
                str = "https://www.google.com/search?q=" + (str.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? str)
            }
        }
        currentURL = str
    }
}

// MARK: - Shielded WKWebView with Full YouTube Premium Engine

struct ShieldedWebView: UIViewRepresentable {
    @Binding var urlString: String
    @Binding var isLoading: Bool
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    var triggerPiPToken: UUID = UUID()
    var speedCommand: (UUID, Double) = (UUID(), 1.0)
    var audioOnlyCommand: (UUID, Bool) = (UUID(), false)
    var pauseCommand: UUID = UUID()

    let onBlocked: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        // Activate background audio playback & AirPlay
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [.allowAirPlay, .mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)

        let config = WKWebViewConfiguration()
        let pref = WKWebpagePreferences()
        pref.allowsContentJavaScript = true
        config.defaultWebpagePreferences = pref
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        // Injected YouTube Premium Zero-Ad, PiP & Background Playback Script
        let userContentController = WKUserContentController()
        let scriptSource = """
        (function() {
            // 1. YouTube & YT Music Auto-Skip Zero Ad Engine
            function skipAds() {
                var skipBtn = document.querySelector('.ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button, .videoAdUiSkipButton');
                if (skipBtn) { skipBtn.click(); }

                var adInterrupt = document.querySelector('.ad-showing, .ad-interrupting');
                var video = document.querySelector('video');
                if (video && adInterrupt) {
                    video.muted = true;
                    if (!isNaN(video.duration) && video.duration > 0) {
                        video.currentTime = video.duration;
                    }
                }

                // Remove Promo & Sponsor Overlays
                var banners = document.querySelectorAll('ytd-promoted-sparkles-web-renderer, ytd-display-ad-renderer, #player-ads, .ytp-ad-overlay-container, ytd-ad-slot-renderer, ytmusic-promoted-sparkles-web-renderer, ytd-banner-promo-renderer, ytd-statement-banner-renderer');
                for (var i = 0; i < banners.length; i++) {
                    banners[i].style.display = 'none';
                }

                // YT Music Audio Ad & Dismiss dialogs
                if (location.hostname.includes('music.youtube.com')) {
                    var dismissBtn = document.querySelector('ytmusic-you-there-renderer paper-button, .ytmusic-popup-container button');
                    if (dismissBtn) { dismissBtn.click(); }
                }

                // Auto Dismiss "Video paused. Continue watching?"
                var confirmBtn = document.querySelector('yt-confirm-dialog-renderer #confirm-button');
                if (confirmBtn) { confirmBtn.click(); }

                // Auto Dismiss "Try YouTube Premium" popups
                var premiumDialog = document.querySelector('ytd-mealbar-promo-renderer #dismiss-button, ytd-popup-container #dismiss-button');
                if (premiumDialog) { premiumDialog.click(); }
            }
            setInterval(skipAds, 300);

            // 2. Prevent Background Audio Pause on Lock Screen
            document.addEventListener('visibilitychange', function(e) {
                e.stopImmediatePropagation();
            }, true);
            try {
                Object.defineProperty(document, 'hidden', { value: false, writable: false });
                Object.defineProperty(document, 'visibilityState', { value: 'visible', writable: false });
            } catch(e) {}

            // 3. Global Control Handlers for Native App
            window.triggerLegaPiP = function() {
                var video = document.querySelector('video');
                if (video) {
                    if (video.webkitSetPresentationMode) {
                        var mode = video.webkitPresentationMode === 'picture-in-picture' ? 'inline' : 'picture-in-picture';
                        video.webkitSetPresentationMode(mode);
                    } else if (video.requestPictureInPicture) {
                        video.requestPictureInPicture();
                    }
                }
            };

            window.setLegaPlaybackSpeed = function(speed) {
                var video = document.querySelector('video');
                if (video) { video.playbackRate = speed; }
            };

            window.setLegaAudioOnlyMode = function(enabled) {
                var video = document.querySelector('video');
                if (video) {
                    video.style.opacity = enabled ? '0.01' : '1.0';
                }
            };

            window.pauseLegaPlayback = function() {
                var video = document.querySelector('video');
                if (video) { video.pause(); }
            };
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

    func updateUIView(_ uiView: WKWebView, context: Context) {
        // Trigger PiP
        if context.coordinator.lastPiPToken != triggerPiPToken {
            context.coordinator.lastPiPToken = triggerPiPToken
            uiView.evaluateJavaScript("if (window.triggerLegaPiP) { window.triggerLegaPiP(); }", completionHandler: nil)
        }

        // Playback Speed
        if context.coordinator.lastSpeedToken != speedCommand.0 {
            context.coordinator.lastSpeedToken = speedCommand.0
            let speed = speedCommand.1
            uiView.evaluateJavaScript("if (window.setLegaPlaybackSpeed) { window.setLegaPlaybackSpeed(\(speed)); }", completionHandler: nil)
        }

        // Audio Only Mode
        if context.coordinator.lastAudioToken != audioOnlyCommand.0 {
            context.coordinator.lastAudioToken = audioOnlyCommand.0
            let enabled = audioOnlyCommand.1
            uiView.evaluateJavaScript("if (window.setLegaAudioOnlyMode) { window.setLegaAudioOnlyMode(\(enabled ? "true" : "false")); }", completionHandler: nil)
        }

        // Pause command
        if context.coordinator.lastPauseToken != pauseCommand {
            context.coordinator.lastPauseToken = pauseCommand
            uiView.evaluateJavaScript("if (window.pauseLegaPlayback) { window.pauseLegaPlayback(); }", completionHandler: nil)
        }
    }

    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        let parent: ShieldedWebView
        var lastPiPToken: UUID = UUID()
        var lastSpeedToken: UUID = UUID()
        var lastAudioToken: UUID = UUID()
        var lastPauseToken: UUID = UUID()

        init(_ parent: ShieldedWebView) {
            self.parent = parent
            self.lastPiPToken = parent.triggerPiPToken
            self.lastSpeedToken = parent.speedCommand.0
            self.lastAudioToken = parent.audioOnlyCommand.0
            self.lastPauseToken = parent.pauseCommand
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
