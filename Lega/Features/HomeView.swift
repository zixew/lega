import SwiftUI
import Photos

struct StorageSnapshot {
    let total: Int64
    let available: Int64
    var used: Int64 { max(total - available, 0) }

    static func read() -> StorageSnapshot {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        let values = try? url.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
        return StorageSnapshot(
            total: Int64(values?.volumeTotalCapacity ?? 0),
            available: values?.volumeAvailableCapacityForImportantUsage ?? 0
        )
    }
}

/// Rough breakdown of used storage for the visual bar.
struct StorageBreakdownData {
    let photosBytes: Int64
    let videosBytes: Int64
    let junkBytes: Int64   // reclaimable from scan
    let totalUsed: Int64

    var freeBytes: Int64 { max(totalUsed - photosBytes - videosBytes - junkBytes, 0) }

    static let empty = StorageBreakdownData(photosBytes: 0, videosBytes: 0, junkBytes: 0, totalUsed: 0)

    /// Rough estimate from photo/video counts × typical median sizes.
    static func estimate(storage: StorageSnapshot, reclaimable: Int64) -> StorageBreakdownData {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else {
            return StorageBreakdownData(photosBytes: 0, videosBytes: 0, junkBytes: reclaimable, totalUsed: storage.used)
        }
        let photoCount = Int64(PHAsset.fetchAssets(with: .image, options: nil).count)
        let videoCount = Int64(PHAsset.fetchAssets(with: .video, options: nil).count)
        // median: ~4MB per photo, ~50MB per video (rough)
        let estimatedPhotos = min(photoCount * 4_000_000, storage.used)
        let estimatedVideos = min(videoCount * 50_000_000, max(storage.used - estimatedPhotos, 0))
        return StorageBreakdownData(
            photosBytes: estimatedPhotos,
            videosBytes: estimatedVideos,
            junkBytes: reclaimable,
            totalUsed: storage.used
        )
    }
}

/// Dynamic animated space ring with accent fill for reclaimable storage
struct SpaceRing: View {
    let storage: StorageSnapshot
    let reclaimable: Int64
    let centerTitle: String
    let centerCaption: LocalizedStringKey
    var isScanning: Bool = false
    /// When non-nil, overrides the ring fill fraction (used for real-time scan progress)
    var scanProgress: Double? = nil

    @State private var animatedFraction: Double = 0

    private var usedFraction: Double {
        storage.total > 0 ? Double(storage.used) / Double(storage.total) : 0
    }
    private var reclaimFraction: Double {
        storage.total > 0 ? min(Double(reclaimable) / Double(storage.total), usedFraction) : 0
    }

    var body: some View {
        ZStack {
            // Ambient glow halo behind ring
            Circle()
                .fill(Lega.glowGradient)
                .frame(width: 220, height: 220)
                .scaleEffect(isScanning ? 1.05 : 1.0)
                .animation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true), value: isScanning)

            // Track
            Circle()
                .stroke(Lega.line, lineWidth: 18)

            if let progress = scanProgress {
                // Scanning mode: arc fills with real scan progress
                Circle()
                    .trim(from: 0, to: max(0.02, progress))
                    .stroke(
                        AnyShapeStyle(Lega.accentGradient),
                        style: StrokeStyle(lineWidth: 18, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(LegaAnimation.spring, value: progress)
            } else {
                // Normal mode: used storage arc fills on appear
                Circle()
                    .trim(from: 0, to: animatedFraction * usedFraction)
                    .stroke(
                        LinearGradient(
                            colors: [Lega.fg.opacity(0.85), Lega.fg.opacity(0.65)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 18, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                if reclaimable > 0 {
                    Circle()
                        .trim(from: max(usedFraction - reclaimFraction, 0), to: usedFraction)
                        .stroke(
                            AnyShapeStyle(Lega.accentGradient),
                            style: StrokeStyle(lineWidth: 18, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .shadow(color: Lega.accent.opacity(0.4), radius: 6)
                        .animation(LegaAnimation.spring, value: reclaimable)
                }
            }

            VStack(spacing: 4) {
                Text(centerTitle)
                    .font(Lega.display(.largeTitle))
                    .minimumScaleFactor(0.55)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                Text(centerCaption)
                    .font(Lega.label())
                    .foregroundStyle(Lega.fgMuted)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(Lega.fg)
            .padding(24)
        }
        .frame(width: 210, height: 210)
        .onAppear {
            guard scanProgress == nil else { return }
            if LegaAnimation.isReducedMotion {
                animatedFraction = 1.0
            } else {
                withAnimation(.easeOut(duration: 0.8)) {
                    animatedFraction = 1.0
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Storage Ring"))
        .accessibilityValue(Text("\(Format.bytes(storage.used)) of \(Format.bytes(storage.total)) used. \(centerTitle)"))
    }
}

struct HomeView: View {
    @EnvironmentObject private var scan: ScanStore
    @Binding var tab: AppTab
    @State private var storage = StorageSnapshot.read()
    @State private var breakdown = StorageBreakdownData.empty
    @State private var showSettings = false
    @State private var showJunkCleaner = false
    @State private var showWebShield = false
    @State private var showReviewSheet = false
    @ObservedObject private var history = ScanHistoryStore.shared

    var body: some View {
        NavigationStack {
            LegaScreen {
                ScrollView {
                    VStack(spacing: 20) {
                        header

                        // Live device status pill
                        HStack {
                            Spacer()
                            DeviceStatusPill()
                            Spacer()
                        }
                        .padding(.top, -8)

                        ring
                            .padding(.vertical, 4)

                        // Stat row (3 metrics)
                        statRow

                        // Storage breakdown visual bar
                        if storage.total > 0 {
                            breakdownBar
                        }

                        controls
                            .padding(.vertical, 2)

                        // Quick tool shortcuts
                        quickActionsRow

                        if let insight = topRecommendation {
                            InsightCard(
                                icon: insight.category.symbol,
                                title: "\(insight.category.titleString) siap dibersihkan",
                                subtitle: "\(insight.count) item (\(Format.bytes(insight.bytes)))",
                                actionTitle: "Tinjau",
                                onTap: { tab = .sweep }
                            )
                            .transition(.move(edge: .top).combined(with: .opacity))
                        }

                        if scan.isLimited && scan.phase == .done {
                            Banner(text: "Lega hanya bisa melihat foto yang kamu izinkan. Aktifkan akses penuh di Pengaturan untuk hasil pindaian terbaik.")
                        }

                        // Sparkline history trend
                        SparklineView(points: history.sparklinePoints())

                        if scan.phase == .done {
                            summary
                        }
                    }
                    .padding(Lega.gutter)
                    .padding(.bottom, 160)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showSettings) {
                SettingsSheet()
            }
            .sheet(isPresented: $showReviewSheet) {
                SmartCleanReviewSheet()
            }
            .fullScreenCover(isPresented: $showJunkCleaner) {
                NavigationStack {
                    JunkCleanerView()
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Selesai") { showJunkCleaner = false }
                                    .font(Lega.body(.headline))
                                    .foregroundStyle(Lega.accent)
                            }
                        }
                }
            }
            .fullScreenCover(isPresented: $showWebShield) {
                NavigationStack {
                    WebShieldView()
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Selesai") { showWebShield = false }
                                    .font(Lega.body(.headline))
                                    .foregroundStyle(Lega.accent)
                            }
                        }
                }
            }
            .onAppear {
                storage = StorageSnapshot.read()
                let snap = storage
                let reclaim = scan.reclaimable
                Task.detached(priority: .background) {
                    let bd = StorageBreakdownData.estimate(storage: snap, reclaimable: reclaim)
                    await MainActor.run { breakdown = bd }
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            LogoMark(size: 38)
            Text("Lega")
                .font(Lega.display(.title))
            Spacer()
            Button(action: {
                LegaHaptic.impact(.light)
                showSettings = true
            }) {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .foregroundStyle(Lega.fg)
                    .padding(8)
                    .background(Lega.surface, in: Circle())
            }
            .accessibilityLabel("Pengaturan")
        }
        .foregroundStyle(Lega.fg)
    }

    @ViewBuilder private var breakdownBar: some View {
        let total = Double(max(storage.used, 1))
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Rincian Penyimpanan")
                        .font(Lega.label().weight(.medium))
                        .foregroundStyle(Lega.fgMuted)
                    Spacer()
                    Text(Format.bytes(storage.used) + " terpakai")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Lega.fgMuted)
                }

                StorageBreakdownBar(segments: [
                    .init(label: "Foto",    color: Color.blue,   fraction: Double(breakdown.photosBytes) / total),
                    .init(label: "Video",   color: Color.indigo, fraction: Double(breakdown.videosBytes) / total),
                    .init(label: "Sampah",  color: Lega.warning, fraction: Double(max(breakdown.junkBytes, 0)) / total),
                    .init(label: "Lainnya", color: Lega.fgMuted.opacity(0.4), fraction: Double(breakdown.freeBytes) / total),
                ])
            }
        }
        .animation(LegaAnimation.spring, value: breakdown.photosBytes)
    }

    @ViewBuilder private var ring: some View {
        switch scan.phase {
        case .scanning:
            SpaceRing(
                storage: storage,
                reclaimable: 0,
                centerTitle: "\(Int(scan.progress * 100))%",
                centerCaption: "Memindai...",
                isScanning: true,
                scanProgress: scan.progress
            )
        case .done:
            SpaceRing(
                storage: storage,
                reclaimable: scan.reclaimable,
                centerTitle: Format.bytes(scan.reclaimable),
                centerCaption: "bisa dibebaskan"
            )
        default:
            SpaceRing(
                storage: storage,
                reclaimable: 0,
                centerTitle: Format.bytes(storage.available),
                centerCaption: "ruang kosong saat ini"
            )
        }
    }

    private var statRow: some View {
        HStack(spacing: 12) {
            statCard(title: "Terpakai", value: Format.bytes(storage.used), highlight: false)
            statCard(title: "Tersedia", value: Format.bytes(storage.available), highlight: false)
            statCard(
                title: "Bisa Dilepas",
                value: scan.phase == .done ? Format.bytes(scan.reclaimable) : "-",
                highlight: scan.phase == .done && scan.reclaimable > 0
            )
        }
    }

    private var quickActionsRow: some View {
        HStack(spacing: 10) {
            quickActionPill(icon: "trash.fill", title: "Sampah", color: Lega.accent) {
                showJunkCleaner = true
            }
            quickActionPill(icon: "arrow.down.doc.fill", title: "Kompresi", color: Lega.accent) {
                tab = .tools
            }
            quickActionPill(icon: "shield.checkered", title: "Web Shield", color: Lega.accent) {
                showWebShield = true
            }
        }
    }

    private func quickActionPill(icon: String, title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: {
            LegaHaptic.impact(.light)
            action()
        }) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(color)
                Text(title)
                    .font(Lega.label().weight(.semibold))
                    .foregroundStyle(Lega.fg)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Lega.surface, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
            .overlay(
                RoundedRectangle(cornerRadius: Lega.radiusSmall)
                    .stroke(Lega.line, lineWidth: 1)
            )
        }
        .buttonStyle(BouncyButtonStyle())
    }

    private func statCard(title: LocalizedStringKey, value: String, highlight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Lega.fgMuted)
            Text(value)
                .font(Lega.body(.subheadline).weight(.semibold))
                .foregroundStyle(highlight ? Lega.accent : Lega.fg)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(highlight ? Lega.accentSubtle : Lega.surface, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
        .overlay(
            RoundedRectangle(cornerRadius: Lega.radiusSmall)
                .stroke(highlight ? Lega.accent.opacity(0.3) : Lega.line, lineWidth: 1)
        )
    }

    @ViewBuilder private var controls: some View {
        switch scan.phase {
        case .idle:
            Button("Mulai Pindai Foto") {
                LegaHaptic.impact()
                scan.scan()
            }
            .buttonStyle(PrimaryButtonStyle())
        case .scanning:
            VStack(spacing: 12) {
                ProgressLine(value: scan.progress)
                    .animation(LegaAnimation.spring, value: scan.progress)
                Button("Batalkan") {
                    LegaHaptic.impact()
                    scan.cancel()
                }
                .buttonStyle(QuietButtonStyle())
            }
        case .done:
            VStack(spacing: 12) {
                Button {
                    LegaHaptic.impact()
                    showReviewSheet = true
                } label: {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Tinjau & Bersihkan")
                        Spacer()
                        Text(Format.bytes(scan.reclaimable))
                            .font(.subheadline.bold())
                        Image(systemName: "chevron.right")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                
                Button {
                    LegaHaptic.impact()
                    scan.scan()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text("Pindai Ulang")
                    }
                }
                .buttonStyle(QuietButtonStyle())
            }
        case .denied:
            PermissionState(
                symbol: "photo.badge.exclamationmark",
                title: "Akses Foto Dinonaktifkan",
                message: "Lega butuh izin baca galeri untuk menemukan file yang bisa dibersihkan. Data kamu tidak keluar dari ponsel."
            )
        case .failed(let message):
            VStack(spacing: 12) {
                Text(message)
                    .font(Lega.label())
                    .foregroundStyle(Lega.danger)
                Button("Coba Lagi") { scan.scan() }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    private var topRecommendation: (category: CleanCategory, count: Int, bytes: Int64)? {
        guard scan.phase == .done else { return nil }
        var highest: (CleanCategory, Int, Int64)?
        for cat in CleanCategory.allCases {
            let items = scan.result.items(cat)
            let totalBytes = items.reduce(0) { $0 + $1.bytes }
            if totalBytes > (highest?.2 ?? 0) && !items.isEmpty {
                highest = (cat, items.count, totalBytes)
            }
        }
        if let h = highest {
            return (h.0, h.1, h.2)
        }
        return nil
    }

    private var summary: some View {
        VStack(spacing: 10) {
            ForEach(Array(CleanCategory.allCases.enumerated()), id: \.element.id) { index, category in
                let items = scan.result.items(category)
                if !items.isEmpty {
                    Card {
                        HStack {
                            Image(systemName: category.symbol)
                                .foregroundStyle(Lega.accent)
                                .frame(width: 28)
                                .accessibilityHidden(true)
                            Text(category.title)
                                .font(Lega.body(.headline))
                            Spacer()
                            Text("\(items.count)")
                                .font(Lega.body())
                                .foregroundStyle(Lega.fgMuted)
                        }
                        .foregroundStyle(Lega.fg)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .animation(LegaAnimation.stagger(index), value: scan.phase)
                }
            }
            if scan.result.total > 0 && scan.result.analyzed >= scan.result.total {
                Text("Semua \(scan.result.total) foto telah dipindai.")
                    .font(Lega.label())
                    .foregroundStyle(Lega.fgMuted)
            } else if scan.result.total > 0 {
                Text("Memindai \(scan.result.analyzed) dari \(scan.result.total) foto terbaru untuk blur dan duplikat.")
                    .font(Lega.label())
                    .foregroundStyle(Lega.fgMuted)
            }
            if scan.result.isEmpty {
                Text("Galeri sudah bersih — tidak ada yang perlu dibersihkan saat ini.")
                    .font(Lega.body())
                    .foregroundStyle(Lega.fgMuted)
            }
        }
    }
}
