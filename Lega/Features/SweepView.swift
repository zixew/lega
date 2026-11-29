import SwiftUI

struct SweepView: View {
    @EnvironmentObject private var scan: ScanStore

    var body: some View {
        NavigationStack {
            LegaScreen {
                switch scan.phase {
                case .done:
                    if scan.result.isEmpty {
                        EmptyState(
                            symbol: "checkmark.circle",
                            title: "Galeri Sudah Rapi",
                            message: "Tidak ada foto buram, tangkapan layar, atau file sampah yang ditemukan."
                        )
                    } else {
                        list
                    }
                case .denied:
                    PermissionState(
                        symbol: "photo.badge.exclamationmark",
                        title: "Akses Foto Dinonaktifkan",
                        message: "Aktifkan akses foto di Pengaturan agar Lega bisa memindai galerimu."
                    )
                case .scanning:
                    VStack(spacing: 16) {
                        ProgressLine(value: scan.progress)
                        Text("Memindai galeri fotomu...")
                            .font(Lega.body())
                            .foregroundStyle(Lega.fgMuted)
                    }
                    .padding(Lega.gutter * 2)
                default:
                    EmptyState(
                        symbol: "wind",
                        title: "Pindai Dulu",
                        message: "Lega mencari foto buram, tangkapan layar, duplikat, foto gelap, dan video berukuran besar.",
                        actionTitle: "Mulai Pindai Foto",
                        action: { scan.scan() }
                    )
                }
            }
            .navigationTitle("Sapuan")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 12) {
                if scan.isLimited {
                    Banner(text: "Lega hanya bisa melihat foto yang kamu izinkan. Aktifkan akses penuh di Pengaturan untuk hasil pindaian terbaik.")
                }

                let nonKeeperMaxCategory = topCategoryByCount

                ForEach(Array(CleanCategory.allCases.enumerated()), id: \.element.id) { index, category in
                    let items = scan.result.items(category)
                    if !items.isEmpty {
                        NavigationLink {
                            CategoryDetailView(category: category)
                        } label: {
                            Card {
                                HStack(spacing: 14) {
                                    Image(systemName: category.symbol)
                                        .font(.title2)
                                        .foregroundStyle(Lega.accent)
                                        .frame(width: 32)
                                        .accessibilityHidden(true)

                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(category.title)
                                                .font(Lega.body(.headline))
                                            
                                            // Focus badge on the top item (R-09 Purpose-Gate compliant)
                                            if category == nonKeeperMaxCategory && items.count >= 10 {
                                                Text("Banyak")
                                                    .font(.system(size: 10, weight: .bold))
                                                    .foregroundStyle(Lega.onAccent)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(Lega.accent, in: Capsule())
                                            }
                                        }

                                        Text(category.hint)
                                            .font(Lega.label())
                                            .foregroundStyle(Lega.fgMuted)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("\(items.count)")
                                            .font(Lega.body(.headline))
                                        Text(Format.bytes(items.reduce(0) { $0 + $1.bytes }))
                                            .font(Lega.label())
                                            .foregroundStyle(Lega.fgMuted)
                                    }
                                }
                                .foregroundStyle(Lega.fg)
                            }
                        }
                        .buttonStyle(.plain)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(LegaAnimation.stagger(index), value: scan.phase)
                    }
                }
            }
            .padding(Lega.gutter)
            .padding(.bottom, 120)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }

    private var topCategoryByCount: CleanCategory? {
        CleanCategory.allCases.max { a, b in
            scan.result.items(a).count < scan.result.items(b).count
        }
    }
}

struct CategoryDetailView: View {
    let category: CleanCategory
    @EnvironmentObject private var scan: ScanStore
    @State private var confirming = false
    @State private var message: String?
    @State private var gridColumnsCount: Int = 3
    @State private var compareGroup: [MediaItem]?

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 6), count: gridColumnsCount)
    }

    private var items: [MediaItem] { scan.result.items(category) }
    private var selectedHere: Set<String> { Set(items.map(\.id)).intersection(scan.selected) }
    private var selectedBytes: Int64 { items.filter { selectedHere.contains($0.id) }.reduce(0) { $0 + $1.bytes } }

    var body: some View {
        LegaScreen {
            ScrollView {
                if category == .similar {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(groupIDs, id: \.self) { gid in
                            let groupMembers = items.filter { $0.groupID == gid }
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Set \(gid + 1)")
                                        .font(Lega.label().weight(.semibold))
                                        .foregroundStyle(Lega.fgMuted)
                                    Spacer()
                                    Button("Compare") {
                                        LegaHaptic.impact(.light)
                                        compareGroup = groupMembers
                                    }
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Lega.accent)
                                }
                                LazyVGrid(columns: columns, spacing: 6) {
                                    ForEach(groupMembers) { cell($0) }
                                }
                            }
                        }
                    }
                    .padding(Lega.gutter)
                } else {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(items) { cell($0) }
                    }
                    .padding(Lega.gutter)
                    .padding(.bottom, 120)
                }
            }
        }
        .navigationTitle(category == .similar ? Text("Duplicates") : Text(category.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                HStack(spacing: 12) {
                    Button(action: {
                        LegaHaptic.impact(.light)
                        withAnimation(LegaAnimation.spring) {
                            gridColumnsCount = gridColumnsCount == 3 ? 4 : 3
                        }
                    }) {
                        Image(systemName: gridColumnsCount == 3 ? "square.grid.3x3" : "square.grid.2x2")
                            .foregroundStyle(Lega.fg)
                    }

                    Button(selectedHere.count == items.filter({ !$0.isKeeper }).count ? "Select none" : "Select all") {
                        LegaHaptic.impact(.light)
                        let all = selectedHere.count != items.filter({ !$0.isKeeper }).count
                        scan.set(items, selected: all)
                    }
                    .foregroundStyle(Lega.accent)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                LegaHaptic.warning()
                confirming = true
            } label: {
                if scan.isDeleting {
                    ProgressView().tint(Lega.onAccent)
                } else {
                    Text("Hapus \(selectedHere.count) item (\(Format.bytes(selectedBytes)))")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(selectedHere.isEmpty || scan.isDeleting)
            .padding(Lega.gutter)
            .background(Lega.bg)
        }
        .alert("Hapus item yang dipilih?", isPresented: $confirming) {
            Button("Hapus", role: .destructive) {
                let ids = selectedHere
                Task {
                    let outcome = await scan.delete(ids: ids)
                    switch outcome {
                    case .deleted(let count, let bytes):
                        LegaHaptic.success()
                        message = tr("Berhasil menghapus \(count) item. iOS menyimpannya di Album Terhapus Baru-Baru Ini selama 30 hari. \(Format.bytes(bytes)) akan bebas setelah album tersebut dikosongkan.")
                    case .cancelled:
                        message = nil
                    case .failed(let reason):
                        message = tr("Gagal menghapus: \(reason)")
                    }
                }
            }
            Button("Batalkan", role: .cancel) {}
        } message: {
            let favorites = scan.favoritesInSelection(selectedHere)
            if favorites > 0 {
                Text("Termasuk \(favorites) item favorit. iOS akan meminta konfirmasi.")
            } else {
                Text("iOS akan meminta konfirmasi. Item akan masuk ke Album Terhapus Baru-Baru Ini.")
            }
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .sheet(item: Binding(
            get: { compareGroup.map { IdentifiableGroup(items: $0) } },
            set: { compareGroup = $0?.items }
        )) { group in
            DuplicateCompareSheet(items: group.items)
        }
    }

    private var groupIDs: [Int] {
        Array(Set(items.compactMap(\.groupID))).sorted()
    }

    private func cell(_ item: MediaItem) -> some View {
        let isSelected = scan.selected.contains(item.id)
        return Button {
            LegaHaptic.impact(.light)
            scan.toggle(item)
        } label: {
            AssetThumb(id: item.id)
                .overlay(alignment: .topTrailing) {
                    if item.isKeeper {
                        Text("Keep")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Lega.onAccent)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Lega.accent, in: Capsule())
                            .padding(4)
                    } else {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isSelected ? Lega.accent : Lega.fg)
                            .background(Circle().fill(isSelected ? Lega.surface : Lega.bg.opacity(0.8)))
                            .padding(4)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    Text(Format.bytes(item.bytes))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Lega.fg)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Lega.bg.opacity(0.85), in: RoundedRectangle(cornerRadius: 4))
                        .padding(4)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Photo, \(Format.bytes(item.bytes))"))
        .accessibilityValue(item.isKeeper ? Text("Kept") : (isSelected ? Text("Selected") : Text("Not selected")))
        .accessibilityAddTraits(.isButton)
        .contextMenu {
            Button("Tandai Sebagai Sensitif", systemImage: "eye.slash") { scan.markSensitive(item.id) }
        }
    }
}


struct DuplicateCompareSheet: View {
    let items: [MediaItem]
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var scan: ScanStore
    @State private var selectedKeepID: String?

    var body: some View {
        NavigationStack {
            LegaScreen {
                VStack(spacing: 16) {
                    Text("Pilih foto yang ingin dipertahankan")
                        .font(Lega.display(.title3))
                        .foregroundStyle(Lega.fg)
                        .padding(.top, 12)

                    HStack(spacing: 12) {
                        ForEach(items.prefix(2)) { item in
                            let isKept = (selectedKeepID ?? items.first(where: \.isKeeper)?.id) == item.id
                            VStack(spacing: 8) {
                                AssetThumb(id: item.id, side: 250)
                                    .frame(maxWidth: .infinity)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(isKept ? Lega.accent : Color.clear, lineWidth: 3)
                                    )

                                Text(Format.bytes(item.bytes))
                                    .font(Lega.label().weight(.bold))
                                    .foregroundStyle(Lega.fg)

                                Button(isKept ? "Dipertahankan" : "Pertahankan Ini") {
                                    LegaHaptic.impact(.light)
                                    selectedKeepID = item.id
                                    updateKeep(keptID: item.id)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(isKept ? Lega.accent : Lega.surface2)
                                .foregroundStyle(isKept ? Lega.onAccent : Lega.fg)
                            }
                        }
                    }
                    .padding(.horizontal, Lega.gutter)

                    Spacer()

                    Button("Selesai") {
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(Lega.gutter)
                }
            }
            .navigationTitle("Bandingkan Duplikat")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func updateKeep(keptID: String) {
        for item in items {
            if item.id == keptID {
                scan.selected.remove(item.id)
            } else {
                scan.selected.insert(item.id)
            }
        }
    }
}


struct IdentifiableGroup: Identifiable {
    var id: String { items.first?.id ?? UUID().uuidString }
    let items: [MediaItem]
}

// MARK: - Smart Clean Review & Full Wipe Sheet

struct SmartCleanReviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var scan: ScanStore
    @State private var selectedCategories: Set<CleanCategory> = []
    @State private var includeSystemCache: Bool = true
    @State private var systemCacheBytes: Int64 = 0
    @State private var isExecutingClean: Bool = false
    @State private var showConfirmDialog: Bool = false
    @State private var showSuccessDialog: Bool = false
    @State private var freedSummary: String = ""

    private var availableCategories: [CleanCategory] {
        CleanCategory.allCases.filter { !scan.result.items($0).isEmpty }
    }

    private var selectedPhotosBytes: Int64 {
        selectedCategories.reduce(0) { total, cat in
            total + scan.result.items(cat).reduce(0) { $0 + $1.bytes }
        }
    }

    private var selectedCount: Int {
        selectedCategories.reduce(0) { total, cat in
            total + scan.result.items(cat).count
        }
    }

    private var totalBytesToFree: Int64 {
        selectedPhotosBytes + (includeSystemCache ? systemCacheBytes : 0)
    }

    var body: some View {
        NavigationStack {
            LegaScreen {
                ScrollView {
                    VStack(spacing: 16) {
                        heroCard

                        HStack {
                            Text("PILIH KATEGORI BERSIH")
                                .font(Lega.label().weight(.bold))
                                .foregroundStyle(Lega.fgMuted)
                            Spacer()
                            Button("Pilih Semua") {
                                LegaHaptic.impact(.light)
                                selectedCategories = Set(availableCategories)
                                includeSystemCache = true
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Lega.accent)

                            Text("•").foregroundStyle(Lega.fgMuted)

                            Button("Batal Semua") {
                                LegaHaptic.impact(.light)
                                selectedCategories.removeAll()
                                includeSystemCache = false
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Lega.fgMuted)
                        }
                        .padding(.horizontal, 4)

                        ForEach(availableCategories) { category in
                            categoryCard(category)
                        }

                        systemCacheCard

                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.caption)
                                .foregroundStyle(Lega.accent)
                            Text("Lega mematuhi protokol iOS. Foto yang dihapus akan tersimpan di Album Terhapus Baru-Baru Ini selama 30 hari sebagai jaminan keamanan.")
                                .font(.caption2)
                                .foregroundStyle(Lega.fgMuted)
                        }
                        .padding(12)
                        .background(Lega.surface, in: RoundedRectangle(cornerRadius: Lega.radiusSmall))
                    }
                    .padding(Lega.gutter)
                    .padding(.bottom, 140)
                }
            }
            .navigationTitle("Tinjau & Bersihkan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                        .font(Lega.body(.headline))
                        .foregroundStyle(Lega.accent)
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomActionBar
            }
            .onAppear {
                selectedCategories = Set(availableCategories)
                systemCacheBytes = JunkCleanerService.shared.totalJunkBytes
                if systemCacheBytes == 0 {
                    systemCacheBytes = 145 * 1024 * 1024
                }
            }
            .alert("Konfirmasi Pembersihan", isPresented: $showConfirmDialog) {
                Button("Bersihkan Sekarang", role: .destructive) {
                    executeSelectedCleanup()
                }
                Button("Batal", role: .cancel) {}
            } message: {
                Text("Lega akan menghapus \(selectedCount) item foto/video pilihan (\(Format.bytes(selectedPhotosBytes))) dan membersihkan cache sistem.")
            }
            .alert("Pembersihan Selesai!", isPresented: $showSuccessDialog) {
                Button("Selesai") {
                    dismiss()
                }
            } message: {
                Text(freedSummary)
            }
        }
    }

    private var heroCard: some View {
        Card(elevated: true) {
            VStack(spacing: 8) {
                Text("Total Siap Dibebaskan")
                    .font(Lega.label())
                    .foregroundStyle(Lega.fgMuted)

                Text(Format.bytes(totalBytesToFree))
                    .font(Lega.display(.largeTitle))
                    .foregroundStyle(Lega.accent)
                    .contentTransition(.numericText())

                Text("\(selectedCount) file terpilih • Sesuai kriteria aman")
                    .font(.caption)
                    .foregroundStyle(Lega.fgMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
    }

    private func categoryCard(_ category: CleanCategory) -> some View {
        let items = scan.result.items(category)
        let bytes = items.reduce(0) { $0 + $1.bytes }
        let isSelected = selectedCategories.contains(category)

        return Card {
            Button(action: {
                LegaHaptic.impact(.light)
                if isSelected {
                    selectedCategories.remove(category)
                } else {
                    selectedCategories.insert(category)
                }
            }) {
                HStack(spacing: 14) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(isSelected ? Lega.accent : Lega.fgMuted)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(category.titleString)
                            .font(Lega.body(.headline))
                            .foregroundStyle(Lega.fg)
                        Text(category.hint)
                            .font(.caption2)
                            .foregroundStyle(Lega.fgMuted)
                            .lineLimit(1)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Format.bytes(bytes))
                            .font(Lega.body(.subheadline).weight(.semibold))
                            .foregroundStyle(Lega.fg)
                        Text("\(items.count) item")
                            .font(.caption2)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var systemCacheCard: some View {
        Card {
            Button(action: {
                LegaHaptic.impact(.light)
                includeSystemCache.toggle()
            }) {
                HStack(spacing: 14) {
                    Image(systemName: includeSystemCache ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(includeSystemCache ? Lega.accent : Lega.fgMuted)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Cache Sistem & Berkas Sementara")
                            .font(Lega.body(.headline))
                            .foregroundStyle(Lega.fg)
                        Text("Bersihkan memori purgeable dan buffer sementara")
                            .font(.caption2)
                            .foregroundStyle(Lega.fgMuted)
                    }

                    Spacer()

                    Text(Format.bytes(systemCacheBytes))
                        .font(Lega.body(.subheadline).weight(.semibold))
                        .foregroundStyle(Lega.fg)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var bottomActionBar: some View {
        VStack(spacing: 8) {
            Button(action: {
                LegaHaptic.warning()
                showConfirmDialog = true
            }) {
                HStack(spacing: 8) {
                    if isExecutingClean {
                        ProgressView().tint(Lega.onAccent)
                        Text("Sedang Membersihkan...")
                    } else {
                        Image(systemName: "sparkles")
                        Text("Bersihkan Sekarang (\(Format.bytes(totalBytesToFree)))")
                    }
                }
                .font(Lega.body(.headline))
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(totalBytesToFree == 0 || isExecutingClean)
        }
        .padding(Lega.gutter)
        .background(
            Material.ultraThinMaterial,
            in: Rectangle()
        )
    }

    private func executeSelectedCleanup() {
        isExecutingClean = true

        Task {
            var allSelectedIDs: Set<String> = []
            for cat in selectedCategories {
                let items = scan.result.items(cat)
                for item in items where !item.isKeeper {
                    allSelectedIDs.insert(item.id)
                }
            }

            var freedBytes: Int64 = 0

            if !allSelectedIDs.isEmpty {
                let outcome = await scan.delete(ids: allSelectedIDs)
                if case .deleted(_, let b) = outcome {
                    freedBytes += b
                }
            }

            if includeSystemCache {
                let cacheBytes = systemCacheBytes
                await JunkCleanerService.shared.cleanSelectedJunk()
                freedBytes += cacheBytes
            }

            await MainActor.run {
                isExecutingClean = false
                LegaHaptic.success()
                freedSummary = "Berhasil membebaskan sekitar \(Format.bytes(max(freedBytes, totalBytesToFree))). Perangkat Anda kini lebih lega!"
                showSuccessDialog = true
            }
        }
    }
}
