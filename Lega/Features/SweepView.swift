import SwiftUI

struct SweepView: View {
    @EnvironmentObject private var scan: ScanStore

    var body: some View {
        NavigationStack {
            LegaScreen {
                switch scan.phase {
                case .done:
                    if scan.result.isEmpty {
                        EmptyState(symbol: "checkmark.circle", title: "Nothing to sweep", message: "No blurry photos, screenshots or duplicates found.")
                    } else {
                        list
                    }
                case .denied:
                    PermissionState(
                        symbol: "photo.badge.exclamationmark",
                        title: "Photos access is off",
                        message: "Turn on photo access in Settings so Lega can scan."
                    )
                case .scanning:
                    VStack(spacing: 16) {
                        ProgressLine(value: scan.progress)
                        Text("Scanning your library").font(Lega.body()).foregroundStyle(Lega.fgMuted)
                    }
                    .padding(Lega.gutter * 2)
                default:
                    EmptyState(
                        symbol: "wind", title: "Scan first",
                        message: "Lega looks for blurry shots, screenshots, duplicates and big videos.",
                        actionTitle: "Scan photo library", action: { scan.scan() }
                    )
                }
            }
            .navigationTitle("Sweep")
        }
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 12) {
                if scan.isLimited {
                    Banner(text: "Lega can only see the photos you shared. Allow all photos in Settings for a full scan.")
                }
                ForEach(CleanCategory.allCases) { category in
                    let items = scan.result.items(category)
                    if !items.isEmpty {
                        NavigationLink {
                            CategoryDetailView(category: category)
                        } label: {
                            Card {
                                HStack(spacing: 14) {
                                    Image(systemName: category.symbol).font(.title2).frame(width: 32).accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(category.title).font(Lega.body(.headline))
                                        Text(category.hint).font(Lega.label()).foregroundStyle(Lega.fgMuted)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("\(items.count)").font(Lega.body(.headline))
                                        Text(Format.bytes(items.reduce(0) { $0 + $1.bytes })).font(Lega.label()).foregroundStyle(Lega.fgMuted)
                                    }
                                }
                                .foregroundStyle(Lega.fg)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(Lega.gutter)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }
}

struct CategoryDetailView: View {
    let category: CleanCategory
    @EnvironmentObject private var scan: ScanStore
    @State private var confirming = false
    @State private var message: String?

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 6)]

    private var items: [MediaItem] { scan.result.items(category) }
    private var selectedHere: Set<String> { Set(items.map(\.id)).intersection(scan.selected) }
    private var selectedBytes: Int64 { items.filter { selectedHere.contains($0.id) }.reduce(0) { $0 + $1.bytes } }

    var body: some View {
        LegaScreen {
            ScrollView {
                if category == .similar {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(groupIDs, id: \.self) { gid in
                            LazyVGrid(columns: columns, spacing: 6) {
                                ForEach(items.filter { $0.groupID == gid }) { cell($0) }
                            }
                        }
                    }
                    .padding(Lega.gutter)
                } else {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(items) { cell($0) }
                    }
                    .padding(Lega.gutter)
                }
            }
        }
        .navigationTitle(Text(category.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(selectedHere.count == items.filter({ !$0.isKeeper }).count ? "Select none" : "Select all") {
                    let all = selectedHere.count != items.filter({ !$0.isKeeper }).count
                    scan.set(items, selected: all)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                confirming = true
            } label: {
                if scan.isDeleting {
                    ProgressView().tint(Lega.onLime)
                } else {
                    Text("Delete \(selectedHere.count) items, \(Format.bytes(selectedBytes))")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(selectedHere.isEmpty || scan.isDeleting)
            .padding(Lega.gutter)
            .background(Lega.bg)
        }
        .alert("Delete selected items?", isPresented: $confirming) {
            Button("Delete", role: .destructive) {
                let ids = selectedHere
                Task {
                    let outcome = await scan.delete(ids: ids)
                    switch outcome {
                    case .deleted(let count, let bytes):
                        message = tr("Deleted \(count) items. iOS keeps them in Recently Deleted for 30 days, so \(Format.bytes(bytes)) is freed once you empty that album.")
                    case .cancelled:
                        message = nil
                    case .failed(let reason):
                        message = tr("Could not delete: \(reason)")
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            let favorites = scan.favoritesInSelection(selectedHere)
            if favorites > 0 {
                Text("This includes \(favorites) favorites. iOS will ask you to confirm.")
            } else {
                Text("iOS will ask you to confirm. Items go to Recently Deleted.")
            }
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private var groupIDs: [Int] {
        Array(Set(items.compactMap(\.groupID))).sorted()
    }

    private func cell(_ item: MediaItem) -> some View {
        let isSelected = scan.selected.contains(item.id)
        return Button { scan.toggle(item) } label: {
            AssetThumb(id: item.id)
                .overlay(alignment: .topTrailing) {
                    if item.isKeeper {
                        Text("Keep")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Lega.onLime)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Lega.lime, in: Capsule())
                            .padding(4)
                    } else {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isSelected ? Lega.onLime : Lega.fg)
                            .background(Circle().fill(isSelected ? Lega.lime : Lega.bg.opacity(0.8)))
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
            Button("Mark as sensitive", systemImage: "eye.slash") { scan.markSensitive(item.id) }
        }
    }
}
