import SwiftUI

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

/// Used storage as a ring, with the part Lega can free shown as a lime segment at its end.
struct SpaceRing: View {
    let storage: StorageSnapshot
    let reclaimable: Int64
    let centerTitle: String
    let centerCaption: LocalizedStringKey

    private var usedFraction: Double {
        storage.total > 0 ? Double(storage.used) / Double(storage.total) : 0
    }
    private var reclaimFraction: Double {
        storage.total > 0 ? min(Double(reclaimable) / Double(storage.total), usedFraction) : 0
    }

    var body: some View {
        ZStack {
            Circle().stroke(Lega.line, lineWidth: 26)
            Circle()
                .trim(from: 0, to: usedFraction)
                .stroke(Lega.fg, style: StrokeStyle(lineWidth: 26, lineCap: .butt))
                .rotationEffect(.degrees(-90))
            Circle()
                .trim(from: max(usedFraction - reclaimFraction, 0), to: usedFraction)
                .stroke(Lega.lime, style: StrokeStyle(lineWidth: 26, lineCap: .butt))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 4) {
                Text(centerTitle)
                    .font(Lega.display(.largeTitle))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(centerCaption)
                    .font(Lega.label())
                    .foregroundStyle(Lega.fgMuted)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(Lega.fg)
            .padding(44)
        }
        .frame(width: 260, height: 260)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Storage"))
        .accessibilityValue(Text("\(Format.bytes(storage.used)) of \(Format.bytes(storage.total)) used. \(centerTitle)"))
    }
}

struct HomeView: View {
    @EnvironmentObject private var scan: ScanStore
    @Binding var tab: AppTab
    @State private var storage = StorageSnapshot.read()

    var body: some View {
        NavigationStack {
            LegaScreen {
                ScrollView {
                    VStack(spacing: 28) {
                        HStack(spacing: 12) {
                            LogoMark(size: 40)
                            Text("Lega").font(Lega.display(.title))
                            Spacer()
                        }
                        .foregroundStyle(Lega.fg)

                        ring

                        Text("\(Format.bytes(storage.used)) used of \(Format.bytes(storage.total))")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)

                        controls

                        if scan.isLimited && scan.phase == .done {
                            Banner(text: "Lega can only see the photos you shared. Allow all photos in Settings for a full scan.")
                        }
                        if scan.phase == .done {
                            summary
                        }
                    }
                    .padding(Lega.gutter)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { storage = StorageSnapshot.read() }
        }
    }

    @ViewBuilder private var ring: some View {
        switch scan.phase {
        case .scanning:
            SpaceRing(storage: storage, reclaimable: 0, centerTitle: "\(Int(scan.progress * 100))%", centerCaption: "Scanning")
        case .done:
            SpaceRing(storage: storage, reclaimable: scan.reclaimable, centerTitle: Format.bytes(scan.reclaimable), centerCaption: "ready to free")
        default:
            SpaceRing(storage: storage, reclaimable: 0, centerTitle: Format.bytes(storage.available), centerCaption: "free now")
        }
    }

    @ViewBuilder private var controls: some View {
        switch scan.phase {
        case .idle:
            Button("Scan photo library") { scan.scan() }.buttonStyle(PrimaryButtonStyle())
        case .scanning:
            VStack(spacing: 12) {
                ProgressLine(value: scan.progress)
                Button("Cancel") { scan.cancel() }.buttonStyle(QuietButtonStyle())
            }
        case .done:
            VStack(spacing: 12) {
                Button("Review and clean") { tab = .sweep }.buttonStyle(PrimaryButtonStyle())
                Button("Scan again") { scan.scan() }.buttonStyle(QuietButtonStyle())
            }
        case .denied:
            PermissionState(
                symbol: "photo.badge.exclamationmark",
                title: "Photos access is off",
                message: "Lega needs to read your photo library to find clutter. Nothing leaves your phone."
            )
        case .failed(let message):
            VStack(spacing: 12) {
                Text(message).font(Lega.label()).foregroundStyle(Lega.danger)
                Button("Try again") { scan.scan() }.buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    private var summary: some View {
        VStack(spacing: 10) {
            ForEach(CleanCategory.allCases) { category in
                let items = scan.result.items(category)
                if !items.isEmpty {
                    Card {
                        HStack {
                            Image(systemName: category.symbol).frame(width: 28).accessibilityHidden(true)
                            Text(category.title).font(Lega.body(.headline))
                            Spacer()
                            Text("\(items.count)").font(Lega.body()).foregroundStyle(Lega.fgMuted)
                        }
                        .foregroundStyle(Lega.fg)
                    }
                }
            }
            if scan.result.total > 0 && scan.result.analyzed >= PhotoScanner.imageCap {
                Text("Scanned the \(PhotoScanner.imageCap) newest photos for blur and duplicates.")
                    .font(Lega.label()).foregroundStyle(Lega.fgMuted)
            }
            if scan.result.isEmpty {
                Text("Nothing to sweep right now.").font(Lega.body()).foregroundStyle(Lega.fgMuted)
            }
        }
    }
}
