import SwiftUI

struct OrganizeView: View {
    @EnvironmentObject private var scan: ScanStore
    @EnvironmentObject private var sensitive: SensitiveStore

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        NavigationStack {
            LegaScreen {
                switch scan.phase {
                case .done:
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(Topic.allCases) { topic in
                                    let items = scan.result.topics[topic] ?? []
                                    NavigationLink {
                                        TopicDetailView(title: topic.title, items: items)
                                    } label: {
                                        Card {
                                            VStack(alignment: .leading, spacing: 10) {
                                                Image(systemName: topic.symbol).font(.title2).accessibilityHidden(true)
                                                Text(topic.title).font(Lega.body(.headline))
                                                Text("\(items.count) photos").font(Lega.label()).foregroundStyle(Lega.fgMuted)
                                            }
                                            .foregroundStyle(Lega.fg)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(items.isEmpty)
                                    .opacity(items.isEmpty ? 0.5 : 1)
                                }
                            }
                            NavigationLink {
                                SensitiveListView()
                            } label: {
                                Card {
                                    HStack {
                                        Image(systemName: "eye.slash").accessibilityHidden(true)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Sensitive").font(Lega.body(.headline))
                                            Text("Skipped by every scan").font(Lega.label()).foregroundStyle(Lega.fgMuted)
                                        }
                                        Spacer()
                                        Text("\(sensitive.ids.count)").foregroundStyle(Lega.fgMuted)
                                    }
                                    .foregroundStyle(Lega.fg)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(Lega.gutter)
                        .frame(maxWidth: 560)
                        .frame(maxWidth: .infinity)
                    }
                case .denied:
                    PermissionState(
                        symbol: "photo.badge.exclamationmark",
                        title: "Photos access is off",
                        message: "Turn on photo access in Settings so Lega can organize."
                    )
                case .scanning:
                    VStack(spacing: 16) {
                        ProgressLine(value: scan.progress)
                        Text("Scanning your library").font(Lega.body()).foregroundStyle(Lega.fgMuted)
                    }
                    .padding(Lega.gutter * 2)
                default:
                    EmptyState(
                        symbol: "square.grid.2x2", title: "Scan first",
                        message: "Lega sorts photos into people, pets, food, travel and documents.",
                        actionTitle: "Scan photo library", action: { scan.scan() }
                    )
                }
            }
            .navigationTitle("Organize")
        }
    }
}

struct TopicDetailView: View {
    let title: LocalizedStringKey
    let items: [MediaItem]
    @EnvironmentObject private var scan: ScanStore
    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 6)]

    var body: some View {
        LegaScreen {
            if items.isEmpty {
                EmptyState(symbol: "photo", title: "Nothing here", message: "No photos matched this group.")
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(items) { item in
                            AssetThumb(id: item.id)
                                .contextMenu {
                                    Button("Mark as sensitive", systemImage: "eye.slash") { scan.markSensitive(item.id) }
                                }
                                .accessibilityLabel(Text("Photo"))
                                .accessibilityAction(named: Text("Mark as sensitive")) { scan.markSensitive(item.id) }
                        }
                    }
                    .padding(Lega.gutter)
                }
            }
        }
        .navigationTitle(Text(title))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SensitiveListView: View {
    @EnvironmentObject private var sensitive: SensitiveStore
    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 6)]

    var body: some View {
        LegaScreen {
            if sensitive.ids.isEmpty {
                EmptyState(symbol: "eye.slash", title: "No sensitive photos", message: "Press and hold a photo, then choose Mark as sensitive. Lega will skip it.")
            } else {
                ScrollView {
                    Text("Press and hold a photo to remove the mark. It takes effect on the next scan.")
                        .font(Lega.label()).foregroundStyle(Lega.fgMuted)
                        .padding(.horizontal, Lega.gutter).padding(.top, Lega.gutter)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(Array(sensitive.ids).sorted(), id: \.self) { id in
                            AssetThumb(id: id)
                                .contextMenu {
                                    Button("Remove mark", systemImage: "eye") { sensitive.toggle(id) }
                                }
                        }
                    }
                    .padding(Lega.gutter)
                }
            }
        }
        .navigationTitle("Sensitive")
        .navigationBarTitleDisplayMode(.inline)
    }
}
