import SwiftUI

struct OrganizeView: View {
    @EnvironmentObject private var scan: ScanStore

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            LegaScreen {
                switch scan.phase {
                case .done:
                    if scan.result.topics.values.allSatisfy(\.isEmpty) {
                        EmptyState(
                            symbol: "square.grid.2x2",
                            title: "No photo clusters",
                            message: "Lega didn't find enough photos of people, pets, or food to group."
                        )
                    } else {
                        content
                    }
                case .denied:
                    PermissionState(
                        symbol: "photo.badge.exclamationmark",
                        title: "Photos access is off",
                        message: "Turn on photo access in Settings to organize photos."
                    )
                case .scanning:
                    VStack(spacing: 16) {
                        ProgressLine(value: scan.progress)
                        Text("Clustering photos into topics...")
                            .font(Lega.body())
                            .foregroundStyle(Lega.fgMuted)
                    }
                    .padding(Lega.gutter * 2)
                default:
                    EmptyState(
                        symbol: "square.grid.2x2",
                        title: "Scan first",
                        message: "Lega sorts your photos into people, pets, food, travel and documents on-device.",
                        actionTitle: "Scan photo library",
                        action: { scan.scan() }
                    )
                }
            }
            .navigationTitle("Organize")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let featured = topTopic {
                    featuredCard(featured.0, items: featured.1)
                }

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Array(Topic.allCases.enumerated()), id: \.element.id) { index, topic in
                        let items = scan.result.topics[topic] ?? []
                        if !items.isEmpty && topic != topTopic?.0 {
                            NavigationLink {
                                TopicDetailView(topic: topic, items: items)
                            } label: {
                                Card {
                                    VStack(alignment: .leading, spacing: 12) {
                                        Image(systemName: topic.symbol)
                                            .font(.title2)
                                            .foregroundStyle(Lega.accent)
                                            .accessibilityHidden(true)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(topic.title)
                                                .font(Lega.body(.headline))
                                            Text("\(items.count) photos")
                                                .font(Lega.label())
                                                .foregroundStyle(Lega.fgMuted)
                                        }
                                    }
                                    .foregroundStyle(Lega.fg)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .buttonStyle(.plain)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                            .animation(LegaAnimation.stagger(index), value: scan.phase)
                        }
                    }
                }

                NavigationLink {
                    SensitiveListView()
                } label: {
                    Card {
                        HStack(spacing: 14) {
                            Image(systemName: "eye.slash")
                                .font(.title3)
                                .foregroundStyle(Lega.fgMuted)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Sensitive")
                                    .font(Lega.body(.headline))
                                Text("Skipped by every scan")
                                    .font(Lega.label())
                                    .foregroundStyle(Lega.fgMuted)
                            }
                            Spacer()
                            Text("\(SensitiveStore.shared.ids.count)")
                                .font(Lega.body())
                                .foregroundStyle(Lega.fgMuted)
                        }
                        .foregroundStyle(Lega.fg)
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(Lega.gutter)
            .padding(.bottom, 120)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }

    private var topTopic: (Topic, [MediaItem])? {
        Topic.allCases.compactMap { t -> (Topic, [MediaItem])? in
            guard let items = scan.result.topics[t], !items.isEmpty else { return nil }
            return (t, items)
        }.max { $0.1.count < $1.1.count }
    }

    private func featuredCard(_ topic: Topic, items: [MediaItem]) -> some View {
        NavigationLink {
            TopicDetailView(topic: topic, items: items)
        } label: {
            Card(elevated: true) {
                VStack(alignment: .leading, spacing: 14) {
                    // Header row: icon + text block + chevron
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: topic.symbol)
                            .font(.title2)
                            .foregroundStyle(Lega.accent)
                            .frame(width: 28, alignment: .center)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(topic.title)
                                .font(Lega.display(.title2))
                                .lineLimit(1)
                            Text("\(items.count) foto dikategorikan")
                                .font(Lega.label())
                                .foregroundStyle(Lega.fgMuted)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Lega.fgMuted)
                    }

                    // Photo strip — strictly bounded height and clipped
                    HStack(spacing: 8) {
                        ForEach(items.prefix(3)) { item in
                            AssetThumb(id: item.id, side: 90)
                                .frame(height: 88)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: Lega.radiusSmall))
                        }
                    }
                    .frame(height: 88)
                    .frame(maxWidth: .infinity)
                    .clipped()
                }
                .foregroundStyle(Lega.fg)
            }
        }
        .buttonStyle(.plain)
    }
}

struct TopicDetailView: View {
    let topic: Topic
    let items: [MediaItem]

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 6)]

    var body: some View {
        LegaScreen {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(items) { item in
                        AssetThumb(id: item.id)
                            .overlay(alignment: .bottomLeading) {
                                Text(Format.bytes(item.bytes))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Lega.fg)
                                    .padding(.horizontal, 5).padding(.vertical, 2)
                                    .background(Lega.bg.opacity(0.85), in: RoundedRectangle(cornerRadius: 4))
                                    .padding(4)
                            }
                    }
                }
                .padding(Lega.gutter)
                .padding(.bottom, 70)
            }
        }
        .navigationTitle(Text(topic.title))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SensitiveListView: View {
    @ObservedObject private var store = SensitiveStore.shared
    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 6)]

    var body: some View {
        LegaScreen {
            if store.ids.isEmpty {
                EmptyState(
                    symbol: "eye.slash",
                    title: "No sensitive photos",
                    message: "Long-press any photo in Sweep to mark it sensitive. Lega will ignore it completely."
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(Array(store.ids), id: \.self) { id in
                            AssetThumb(id: id)
                                .overlay(alignment: .topTrailing) {
                                    Button {
                                        LegaHaptic.impact(.light)
                                        store.remove(id)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(Lega.fg)
                                            .background(Circle().fill(Lega.bg))
                                    }
                                    .padding(4)
                                }
                        }
                    }
                    .padding(Lega.gutter)
                    .padding(.bottom, 70)
                }
            }
        }
        .navigationTitle("Sensitive Photos")
        .navigationBarTitleDisplayMode(.inline)
    }
}
