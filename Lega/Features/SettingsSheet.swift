import SwiftUI
import PhotosUI

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lega.theme") private var selectedTheme: String = LegaTheme.system.rawValue
    @AppStorage("lega.scan.limit") private var scanLimit: Int = 4000
    @ObservedObject private var history = ScanHistoryStore.shared
    @ObservedObject private var wallpaper = ThemeWallpaperStore.shared

    @State private var pickerItem: PhotosPickerItem?
    @State private var wallpaperMode: WallpaperMode = .solid

    private enum WallpaperMode: String, CaseIterable, Identifiable {
        case solid = "Solid"
        case custom = "Gambar Kustom"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            LegaScreen {
                List {
                    // MARK: Theme
                    Section("Tampilan & Tema") {
                        Picker("Tema Aplikasi", selection: $selectedTheme) {
                            ForEach(LegaTheme.allCases) { theme in
                                Text(theme.rawValue).tag(theme.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Lega.surface)
                    }

                    // MARK: Custom Wallpaper
                    Section("Latar Belakang") {
                        Picker("Mode", selection: $wallpaperMode) {
                            ForEach(WallpaperMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Lega.surface)
                        .onChange(of: wallpaperMode) { _, newMode in
                            if newMode == .solid {
                                wallpaper.setSolidMode()
                            }
                        }

                        if wallpaperMode == .custom {
                            let hasCustomWallpaper = wallpaper.customImage != nil
                            // Thumbnail preview
                            if let img = wallpaper.customImage {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 80)
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: Lega.radiusSmall))
                                    .listRowBackground(Lega.surface)
                                    .listRowInsets(.init(top: 8, leading: 16, bottom: 8, trailing: 16))
                            }

                            // Picker button
                            PhotosPicker(selection: $pickerItem, matching: .images) {
                                Label(
                                    hasCustomWallpaper ? "Ganti Gambar" : "Pilih Gambar",
                                    systemImage: "photo.badge.plus"
                                )
                                .foregroundStyle(Lega.accent)
                            }
                            .listRowBackground(Lega.surface)
                            .onChange(of: pickerItem) { _, item in
                                guard let item else { return }
                                Task {
                                    if let data = try? await item.loadTransferable(type: Data.self),
                                       let img = UIImage(data: data) {
                                        await MainActor.run {
                                            wallpaper.setCustomWallpaper(img)
                                        }
                                    }
                                }
                            }

                            // Scrim opacity
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Opasitas Scrim")
                                        .font(Lega.label())
                                    Spacer()
                                    Text("\(Int(wallpaper.scrimOpacity * 100))%")
                                        .font(Lega.label())
                                        .foregroundStyle(Lega.fgMuted)
                                }
                                Slider(value: $wallpaper.scrimOpacity, in: 0.2...0.9, step: 0.05)
                                    .tint(Lega.accent)
                            }
                            .padding(.vertical, 4)
                            .listRowBackground(Lega.surface)

                            // Blur radius
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Blur")
                                        .font(Lega.label())
                                    Spacer()
                                    Text("\(Int(wallpaper.blurRadius)) pt")
                                        .font(Lega.label())
                                        .foregroundStyle(Lega.fgMuted)
                                }
                                Slider(value: $wallpaper.blurRadius, in: 0...20, step: 1)
                                    .tint(Lega.accent)
                            }
                            .padding(.vertical, 4)
                            .listRowBackground(Lega.surface)
                        }
                    }

                    // MARK: Scan limit
                    Section("Pemindaian") {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Batas Foto Dipindai")
                                Spacer()
                                Text(scanLimit == 0 ? "Tidak Terbatas" : "\(scanLimit) foto")
                                    .foregroundStyle(Lega.fgMuted)
                            }
                            Picker("Batas", selection: $scanLimit) {
                                Text("1.000").tag(1000)
                                Text("2.000").tag(2000)
                                Text("4.000").tag(4000)
                                Text("Semua").tag(0)
                            }
                            .pickerStyle(.segmented)
                            if scanLimit == 0 {
                                Text("Memindai semua foto bisa memakan waktu lebih lama pada perpustakaan besar.")
                                    .font(Lega.label())
                                    .foregroundStyle(Lega.warning)
                            }
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Lega.surface)
                    }

                    // MARK: Kompresi
                    Section("Fitur Ekstra") {
                        NavigationLink {
                            JunkCleanerView()
                        } label: {
                            Label("Pembersih Cache & Sampah", systemImage: "trash.fill")
                                .foregroundStyle(Lega.fg)
                        }
                        .listRowBackground(Lega.surface)

                        NavigationLink {
                            WebShieldView()
                        } label: {
                            Label("Lega Web Shield (Anti-Iklan)", systemImage: "shield.checkered")
                                .foregroundStyle(Lega.fg)
                        }
                        .listRowBackground(Lega.surface)

                        NavigationLink {
                            CompressSettingsDetailSheet()
                        } label: {
                            HStack {
                                Label("Pengaturan Kompresi", systemImage: "arrow.down.doc.fill")
                                    .foregroundStyle(Lega.fg)
                                Spacer()
                                Text(CompressSettingsStore.shared.activePreset.label)
                                    .foregroundStyle(Lega.fgMuted)
                            }
                        }
                        .listRowBackground(Lega.surface)
                    }

                    // MARK: Scan history
                    Section("Riwayat & Tren") {
                        if history.records.isEmpty {
                            Text("Belum ada riwayat pemindaian.")
                                .font(Lega.label())
                                .foregroundStyle(Lega.fgMuted)
                                .listRowBackground(Lega.surface)
                        } else {
                            ForEach(history.records) { record in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(record.date.formatted(date: .abbreviated, time: .shortened))
                                            .font(Lega.body())
                                        Text("\(record.totalCategories) kategori terdeteksi")
                                            .font(.caption)
                                            .foregroundStyle(Lega.fgMuted)
                                    }
                                    Spacer()
                                    Text(Format.bytes(record.reclaimableBytes))
                                        .font(Lega.body().weight(.semibold))
                                        .foregroundStyle(Lega.accent)
                                }
                                .listRowBackground(Lega.surface)
                            }
                            Button("Hapus Riwayat", role: .destructive) {
                                history.clear()
                            }
                            .listRowBackground(Lega.surface)
                        }
                    }

                    // MARK: Privacy
                    Section("Privasi & Keamanan") {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("100% Offline & Lokal")
                                .font(Lega.body(.headline))
                            Text("Lega memproses dan menganalisis foto sepenuhnya di dalam perangkat. Tidak ada data foto yang dikirim ke server luar.")
                                .font(Lega.label())
                                .foregroundStyle(Lega.fgMuted)
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Lega.surface)
                    }

                    // MARK: About
                    Section("Tentang") {
                        HStack {
                            Text("Versi")
                            Spacer()
                            Text("1.4.0")
                                .foregroundStyle(Lega.fgMuted)
                        }
                        .listRowBackground(Lega.surface)
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Pengaturan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Selesai") {
                        dismiss()
                    }
                    .font(Lega.body(.headline))
                    .foregroundStyle(Lega.accent)
                }
            }
            .onAppear {
                wallpaperMode = wallpaper.isCustomMode ? .custom : .solid
            }
        }
    }
}
