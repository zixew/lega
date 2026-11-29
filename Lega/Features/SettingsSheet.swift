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
            ScrollView {
                VStack(spacing: 16) {                        // MARK: Theme Card
                        Card {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("Tampilan & Tema", systemImage: "paintbrush.fill")
                                    .font(Lega.body(.headline))
                                    .foregroundStyle(Lega.accent)

                                Picker("Tema Aplikasi", selection: $selectedTheme) {
                                    ForEach(LegaTheme.allCases) { theme in
                                        Text(theme.rawValue).tag(theme.rawValue)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                        }

                        // MARK: Wallpaper Card
                        Card {
                            VStack(alignment: .leading, spacing: 14) {
                                Label("Latar Belakang", systemImage: "photo.artframe")
                                    .font(Lega.body(.headline))
                                    .foregroundStyle(Lega.accent)

                                Picker("Mode", selection: $wallpaperMode) {
                                    ForEach(WallpaperMode.allCases) { mode in
                                        Text(mode.rawValue).tag(mode)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .onChange(of: wallpaperMode) { _, newMode in
                                    if newMode == .solid {
                                        wallpaper.setSolidMode()
                                    }
                                }

                                if wallpaperMode == .custom {
                                    let hasCustomWallpaper = wallpaper.customImage != nil

                                    if let img = wallpaper.customImage {
                                        Image(uiImage: img)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 100)
                                            .clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: Lega.radiusSmall))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: Lega.radiusSmall)
                                                    .stroke(Lega.line, lineWidth: 1)
                                            )
                                    }

                                    PhotosPicker(selection: $pickerItem, matching: .images) {
                                        HStack {
                                            Image(systemName: "photo.badge.plus")
                                            Text(hasCustomWallpaper ? "Ganti Gambar Latar" : "Pilih Gambar dari Galeri")
                                                .font(Lega.body(.subheadline).weight(.semibold))
                                        }
                                        .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(QuietButtonStyle())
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

                                    Divider().background(Lega.line)

                                    // Scale Mode Picker
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("Mode Tampilan Gambar")
                                            .font(Lega.label())
                                            .foregroundStyle(Lega.fg)

                                        Picker("Mode Tampilan", selection: $wallpaper.scaleModeRaw) {
                                            ForEach(WallpaperScaleMode.allCases) { mode in
                                                Text(mode.rawValue).tag(mode.rawValue)
                                            }
                                        }
                                        .pickerStyle(.segmented)

                                        Text(wallpaper.scaleMode.description)
                                            .font(.caption2)
                                            .foregroundStyle(Lega.fgMuted)
                                    }

                                    Divider().background(Lega.line)

                                    // Scrim Opacity
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text("Kepekatan Pelindung Teks (Scrim)")
                                                .font(Lega.label())
                                            Spacer()
                                            Text("\(Int(wallpaper.scrimOpacity * 100))%")
                                                .font(Lega.label().weight(.bold))
                                                .foregroundStyle(Lega.accent)
                                        }
                                        Slider(value: $wallpaper.scrimOpacity, in: 0.2...0.9, step: 0.05)
                                            .tint(Lega.accent)
                                    }

                                    // Blur Radius
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text("Efek Blur Latar Belakang")
                                                .font(Lega.label())
                                            Spacer()
                                            Text("\(Int(wallpaper.blurRadius)) pt")
                                                .font(Lega.label().weight(.bold))
                                                .foregroundStyle(Lega.accent)
                                        }
                                        Slider(value: $wallpaper.blurRadius, in: 0...20, step: 1)
                                            .tint(Lega.accent)
                                    }
                                }
                            }
                        }

                        // MARK: Scan Limit Card
                        Card {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("Batas Pemindaian Foto", systemImage: "camera.metering.matrix")
                                    .font(Lega.body(.headline))
                                    .foregroundStyle(Lega.accent)

                                HStack {
                                    Text("Jumlah Foto per Pemindaian")
                                        .font(Lega.label())
                                    Spacer()
                                    Text(scanLimit == 0 ? "Semua (Tak Terbatas)" : "\(scanLimit) foto")
                                        .font(Lega.label().weight(.bold))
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
                                    Text("Memindai semua foto memerlukan waktu lebih lama pada perpustakaan besar.")
                                        .font(.caption2)
                                        .foregroundStyle(Lega.warning)
                                }
                            }
                        }

                        // MARK: Extra Features Card
                        Card {
                            VStack(alignment: .leading, spacing: 12) {
                                Label("Fitur Ekstra Sistem", systemImage: "sparkles")
                                    .font(Lega.body(.headline))
                                    .foregroundStyle(Lega.accent)

                                NavigationLink {
                                    JunkCleanerView()
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "trash.fill")
                                            .font(.title3)
                                            .foregroundStyle(Lega.accent)
                                            .frame(width: 28)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Pembersih Cache & Sampah")
                                                .font(Lega.body(.subheadline).weight(.semibold))
                                            Text("Bersihkan cache kernel & file sementara")
                                                .font(.caption2)
                                                .foregroundStyle(Lega.fgMuted)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption)
                                            .foregroundStyle(Lega.fgMuted)
                                    }
                                }
                                .buttonStyle(.plain)

                                Divider().background(Lega.line)

                                NavigationLink {
                                    WebShieldView()
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "shield.checkered")
                                            .font(.title3)
                                            .foregroundStyle(Lega.accent)
                                            .frame(width: 28)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("Lega Web Shield")
                                                .font(Lega.body(.subheadline).weight(.semibold))
                                            Text("Blokir iklan, judol, & tab otomatis")
                                                .font(.caption2)
                                                .foregroundStyle(Lega.fgMuted)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption)
                                            .foregroundStyle(Lega.fgMuted)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(Lega.gutter)
                    .padding(.bottom, 60)
                }
            .background(Lega.bg.ignoresSafeArea())
            .navigationTitle("Pengaturan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Selesai") { dismiss() }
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
