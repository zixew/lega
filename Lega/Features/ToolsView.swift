import SwiftUI

struct ToolsView: View {
    var body: some View {
        NavigationStack {
            LegaScreen {
                ScrollView {
                    VStack(spacing: 12) {
                        row("photo.stack", "Compress photos", "Reduce large photos while keeping clarity", PhotoCompressView())
                        row("film.stack", "Compress videos", "Shrink big videos, keep the memory", CompressView())
                        row("livephoto", "Live Photos", "Turn them into still photos", LivePhotosView())
                        row("person.crop.circle.badge.minus", "Contacts", "Merge duplicates, remove empty ones", ContactsView())
                        row("calendar", "Calendar and reminders", "Remove old events and finished reminders", AgendaView())
                        row("heart.text.square", "Device health", "Storage, battery and system", HealthView())
                        row("wifi", "Network", "Speed test and connection checks", NetworkView())
                    }
                    .padding(Lega.gutter)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Tools")
        }
    }

    private func row<D: View>(_ symbol: String, _ title: LocalizedStringKey, _ hint: LocalizedStringKey, _ destination: D) -> some View {
        NavigationLink {
            destination
        } label: {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: symbol)
                        .font(.title2)
                        .foregroundStyle(Lega.accent)
                        .frame(width: 32)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(Lega.body(.headline))
                        Text(hint).font(Lega.label()).foregroundStyle(Lega.fgMuted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Lega.fgMuted).accessibilityHidden(true)
                }
                .foregroundStyle(Lega.fg)
            }
        }
        .buttonStyle(.plain)
    }
}

struct CompressView: View {
    @State private var rows: [VideoRow] = []
    @State private var denied = false
    @State private var loading = true
    @State private var busyID: String?
    @State private var message: String?

    var body: some View {
        LegaScreen {
            if denied {
                PermissionState(symbol: "photo.badge.exclamationmark", title: "Photos access is off", message: "Turn on photo access in Settings to compress videos.")
            } else if loading {
                ProgressView()
            } else if rows.isEmpty {
                EmptyState(symbol: "film", title: "No big videos", message: "Videos of 20 MB or more show up here.")
            } else {
                List(rows) { row in
                    HStack(spacing: 12) {
                        AssetThumb(id: row.id, side: 64).frame(width: 64, height: 64)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Format.bytes(row.bytes)).font(Lega.body(.headline))
                            Text(durationText(row.duration)).font(Lega.label()).foregroundStyle(Lega.fgMuted)
                        }
                        Spacer()
                        if busyID == row.id {
                            ProgressView()
                        } else {
                            Button("Compress") { compress(row) }
                                .buttonStyle(.bordered)
                                .tint(Lega.fg)
                                .disabled(busyID != nil)
                        }
                    }
                    .listRowBackground(Lega.surface)
                    .foregroundStyle(Lega.fg)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("Compress videos")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func durationText(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func load() async {
        guard await PhotoAccess.ensure() else { denied = true; loading = false; return }
        rows = MediaService.videos()
        loading = false
    }

    private func compress(_ row: VideoRow) {
        busyID = row.id
        Task {
            defer { busyID = nil }
            do {
                switch try await MediaService.compress(id: row.id) {
                case .deleted(_, let saved):
                    message = tr("Saved \(Format.bytes(saved)). iOS keeps the original in Recently Deleted for 30 days.")
                    rows = MediaService.videos()
                case .cancelled:
                    message = tr("Nothing changed. The original video is still in your library.")
                case .failed(let reason):
                    message = reason
                }
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

struct LivePhotosView: View {
    @State private var rows: [LiveRow] = []
    @State private var denied = false
    @State private var loading = true
    @State private var converting = false
    @State private var done = 0
    @State private var confirming = false
    @State private var message: String?

    private var savings: Int64 { rows.reduce(0) { $0 + $1.videoBytes } }

    var body: some View {
        LegaScreen {
            if denied {
                PermissionState(symbol: "photo.badge.exclamationmark", title: "Photos access is off", message: "Turn on photo access in Settings to convert Live Photos.")
            } else if loading {
                ProgressView()
            } else if rows.isEmpty {
                EmptyState(symbol: "livephoto", title: "No Live Photos", message: "Your library has no Live Photos to convert.")
            } else {
                VStack(spacing: 20) {
                    Text(Format.bytes(savings)).font(Lega.display(.largeTitle))
                    Text("could be freed from \(rows.count) Live Photos").font(Lega.body()).foregroundStyle(Lega.fgMuted)
                    if converting {
                        ProgressLine(value: Double(done) / Double(max(rows.count, 1)))
                    }
                    Button("Convert to still photos") { confirming = true }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(converting)
                    Text("Done in batches of 25. iOS asks you to confirm each batch. The motion part is lost for good.")
                        .font(Lega.label()).foregroundStyle(Lega.fgMuted)
                }
                .foregroundStyle(Lega.fg)
                .padding(Lega.gutter)
                .frame(maxWidth: 480)
            }
        }
        .navigationTitle("Live Photos")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard await PhotoAccess.ensure() else { denied = true; loading = false; return }
            rows = MediaService.livePhotos()
            loading = false
        }
        .alert("Convert Live Photos?", isPresented: $confirming) {
            Button("Convert", role: .destructive) { convert() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Each Live Photo becomes a still photo with the same date and place. The motion is removed.")
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func convert() {
        converting = true
        done = 0
        Task {
            let result = await MediaService.convertLive(rows: rows) { done = $0 }
            converting = false
            rows = MediaService.livePhotos()
            if result.cancelled && result.converted == 0 {
                message = tr("Nothing changed.")
            } else {
                message = tr("Converted \(result.converted), failed \(result.failed). About \(Format.bytes(result.savedBytes)) freed after you empty Recently Deleted.")
            }
        }
    }
}


struct PhotoCompressView: View {
    @State private var rows: [PhotoCompressRow] = []
    @State private var loading = true
    @State private var busyID: String?
    @State private var message: String?

    var body: some View {
        LegaScreen {
            if loading {
                ProgressView().tint(Lega.accent)
            } else if rows.isEmpty {
                EmptyState(
                    symbol: "photo",
                    title: "No large photos",
                    message: "Photos of 4 MB or larger will appear here for space-saving compression."
                )
            } else {
                List(rows) { row in
                    HStack(spacing: 12) {
                        AssetThumb(id: row.id, side: 64).frame(width: 64, height: 64)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Format.bytes(row.bytes)).font(Lega.body(.headline))
                            Text("Est. ~\(Format.bytes(row.bytes / 3))")
                                .font(Lega.label())
                                .foregroundStyle(Lega.fgMuted)
                        }
                        Spacer()
                        if busyID == row.id {
                            ProgressView().tint(Lega.accent)
                        } else {
                            Button("Compress") {
                                compress(row)
                            }
                            .buttonStyle(.bordered)
                            .tint(Lega.accent)
                            .disabled(busyID != nil)
                        }
                    }
                    .listRowBackground(Lega.surface)
                    .foregroundStyle(Lega.fg)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("Compress photos")
        .navigationBarTitleDisplayMode(.inline)
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .task { load() }
    }

    private func load() {
        loading = true
        Task.detached(priority: .userInitiated) {
            let list = MediaService.largePhotos()
            await MainActor.run {
                rows = list
                loading = false
            }
        }
    }

    private func compress(_ row: PhotoCompressRow) {
        busyID = row.id
        Task {
            do {
                let saved = try await MediaService.compressPhoto(id: row.id)
                LegaHaptic.success()
                let freed = saved.original - saved.compressed
                message = "Compressed successfully! Saved \(Format.bytes(freed))."
                rows.removeAll { $0.id == row.id }
            } catch {
                LegaHaptic.warning()
                message = error.localizedDescription
            }
            busyID = nil
        }
    }
}
