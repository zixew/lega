import SwiftUI

struct ToolsView: View {
    var body: some View {
        NavigationStack {
            LegaScreen {
                ScrollView {
                    VStack(spacing: 12) {
                        row("arrow.down.doc.fill", "Kompresi Hub", "Foto, video, dan PDF dalam satu tempat", CompressHubView())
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
