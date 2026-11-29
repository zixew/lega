import SwiftUI

struct JunkCleanerView: View {
    @ObservedObject private var service = JunkCleanerService.shared
    @State private var radarRotation: Double = 0
    @State private var selectedAppForGuide: AppRecommendationItem?

    var body: some View {
        LegaScreen {
            ScrollView {
                VStack(spacing: 20) {
                    // Header radar or status card
                    statusVisualCard

                    if service.isScanning {
                        scanningProgressCard
                    } else if service.totalJunkBytes > 0 {
                        junkListSection
                        cleanActionButton
                    } else if service.freedBytes > 0 {
                        cleanedSuccessCard
                    } else {
                        idleStartCard
                    }

                    // App Manager & Storage Guidance Section
                    appManagerSection
                }
                .padding(.horizontal, Lega.gutter)
                .padding(.top, 16)
                .padding(.bottom, 120) // 120pt bottom clearance for floating tab
            }
        }
        .navigationTitle("Pembersih Cache & Sampah")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedAppForGuide) { app in
            AppCleanGuideSheet(app: app)
        }
        .task {
            if service.totalJunkBytes == 0 && service.freedBytes == 0 {
                await service.scanJunk()
            }
        }
    }

    // MARK: - Status Visual Card

    private var statusVisualCard: some View {
        Card(elevated: true) {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(Lega.accent.opacity(0.2), lineWidth: 2)
                        .frame(width: 130, height: 130)

                    if service.isScanning || service.isCleaning {
                        Circle()
                            .trim(from: 0, to: 0.3)
                            .stroke(
                                AngularGradient(colors: [Lega.accent, Color.clear], center: .center),
                                style: StrokeStyle(lineWidth: 6, lineCap: .round)
                            )
                            .frame(width: 130, height: 130)
                            .rotationEffect(.degrees(radarRotation))
                            .onAppear {
                                withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                                    radarRotation = 360
                                }
                            }
                    }

                    Image(systemName: service.freedBytes > 0 ? "checkmark.seal.fill" : "sparkles")
                        .font(.system(size: 44))
                        .foregroundStyle(service.freedBytes > 0 ? Lega.success : Lega.accent)
                }

                VStack(spacing: 4) {
                    if service.isScanning {
                        Text("Memindai Sampah...")
                            .font(Lega.display(.title2))
                        Text(service.currentScanningTarget)
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    } else if service.isCleaning {
                        Text("Membersihkan...")
                            .font(Lega.display(.title2))
                        Text("Mengosongkan cache kernel & file sisa")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    } else if service.totalJunkBytes > 0 {
                        Text(Format.bytes(service.totalJunkBytes))
                            .font(Lega.display(.largeTitle))
                            .foregroundStyle(Lega.accent)
                        Text("Sampah, sisa aplikasi & cache terdeteksi")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    } else if service.freedBytes > 0 {
                        Text("\(Format.bytes(service.freedBytes)) Bersih!")
                            .font(Lega.display(.largeTitle))
                            .foregroundStyle(Lega.success)
                        Text("Ruang penyimpanan berhasil dilepaskan")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
    }

    private var scanningProgressCard: some View {
        Card {
            VStack(spacing: 12) {
                ProgressLine(value: service.scanProgress)
                Text("Memeriksa cache temporary & folder sisa aplikasi...")
                    .font(Lega.label())
                    .foregroundStyle(Lega.fgMuted)
            }
        }
    }

    private var junkListSection: some View {
        VStack(spacing: 10) {
            ForEach(service.junkCategories) { cat in
                Card {
                    HStack(spacing: 12) {
                        Image(systemName: cat.icon)
                            .font(.title2)
                            .foregroundStyle(Lega.accent)
                            .frame(width: 32)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(cat.name)
                                .font(Lega.body(.subheadline).weight(.semibold))
                            Text(cat.description)
                                .font(.caption2)
                                .foregroundStyle(Lega.fgMuted)
                        }

                        Spacer()

                        Text(Format.bytes(cat.bytes))
                            .font(Lega.body(.subheadline).weight(.bold))
                            .foregroundStyle(Lega.fg)
                    }
                }
            }
        }
    }

    private var cleanActionButton: some View {
        Button {
            Task { await service.cleanSelectedJunk() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "trash.fill")
                Text("Bersihkan Sekarang (\(Format.bytes(service.totalJunkBytes)))")
                    .font(Lega.body(.headline))
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(service.isCleaning)
    }

    private var cleanedSuccessCard: some View {
        Card {
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Lega.success)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Penyimpanan Lebih Lega!")
                            .font(Lega.body(.headline))
                        Text("Cache kernel, buffer render, dan residu telah dieliminasi.")
                            .font(.caption2)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }

                Button {
                    Task { await service.scanJunk() }
                } label: {
                    Text("Pindai Ulang")
                        .font(Lega.label().weight(.bold))
                        .foregroundStyle(Lega.accent)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
    }

    private var idleStartCard: some View {
        Button {
            Task { await service.scanJunk() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.clockwise")
                Text("Mulai Pindai Sampah Sistem")
                    .font(Lega.body(.headline))
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryButtonStyle())
    }

    // MARK: - App Manager & Uninstaller Section

    private var appManagerSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kelola & Uninstall Aplikasi")
                        .font(Lega.body(.headline))
                        .foregroundStyle(Lega.fg)
                    Text("Hapus aplikasi menumpuk beserta sisa datanya")
                        .font(.caption2)
                        .foregroundStyle(Lega.fgMuted)
                }
                Spacer()
                Button {
                    service.openStorageSettings()
                } label: {
                    HStack(spacing: 4) {
                        Text("Buka Pengaturan")
                        Image(systemName: "arrow.up.right")
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Lega.accent)
                }
            }

            // Quick instructions card
            Card {
                HStack(spacing: 12) {
                    Image(systemName: "info.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Lega.accent)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Cara Uninstall Bersih di iOS")
                            .font(Lega.body(.subheadline).weight(.semibold))
                        Text("Pilih aplikasi di Pengaturan iPhone > ketuk 'Hapus App' untuk membuang app & seluruh dokumen/cache-nya. Gunakan 'Offload App' jika hanya ingin membuang ukuran aplikasi.")
                            .font(.caption2)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
            }

            ForEach(service.recommendedApps) { app in
                Button {
                    selectedAppForGuide = app
                } label: {
                    Card {
                        HStack(spacing: 12) {
                            Image(systemName: app.iconName)
                                .font(.title2)
                                .foregroundStyle(Lega.accent)
                                .frame(width: 34)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(app.appName)
                                        .font(Lega.body(.subheadline).weight(.semibold))
                                        .foregroundStyle(Lega.fg)
                                    Text(app.category)
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(Lega.accent)
                                        .padding(.horizontal, 4).padding(.vertical, 1)
                                        .background(Lega.accent.opacity(0.12), in: Capsule())
                                }
                                Text(app.reason)
                                    .font(.caption2)
                                    .foregroundStyle(Lega.fgMuted)
                                    .lineLimit(2)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 4) {
                                Text(app.estimatedSize)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Lega.warning)
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(Lega.fgMuted)
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            Button {
                service.openStorageSettings()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "trash.slash.fill")
                    Text("Buka Penyimpanan iPhone untuk Uninstall")
                        .font(Lega.body(.subheadline).weight(.semibold))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(QuietButtonStyle())
        }
        .padding(.top, 10)
    }
}

// MARK: - App Clean Guide Sheet

struct AppCleanGuideSheet: View {
    let app: AppRecommendationItem
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var service = JunkCleanerService.shared

    var body: some View {
        NavigationStack {
            LegaScreen {
                VStack(spacing: 20) {
                    Card(elevated: true) {
                        VStack(spacing: 12) {
                            Image(systemName: app.iconName)
                                .font(.system(size: 48))
                                .foregroundStyle(Lega.accent)

                            Text(app.appName)
                                .font(Lega.display(.title2))

                            Text("Potensi Hemat: \(app.estimatedSize)")
                                .font(Lega.label().weight(.bold))
                                .foregroundStyle(Lega.warning)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Panduan Pembersihan", systemImage: "sparkles")
                                .font(Lega.body(.headline))
                                .foregroundStyle(Lega.accent)

                            Text(app.cleanGuide)
                                .font(Lega.body())
                                .foregroundStyle(Lega.fg)
                        }
                    }

                    Spacer()

                    VStack(spacing: 10) {
                        Button {
                            dismiss()
                            service.openAppOrSettings(scheme: app.deepLinkScheme)
                        } label: {
                            HStack {
                                Image(systemName: "arrow.up.right.square.fill")
                                Text("Buka \(app.appName) Sekarang")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryButtonStyle())

                        Button {
                            dismiss()
                            service.openStorageSettings()
                        } label: {
                            HStack {
                                Image(systemName: "trash.fill")
                                Text("Uninstall di Pengaturan iPhone")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(QuietButtonStyle())
                    }
                }
                .padding(Lega.gutter)
                .padding(.bottom, 24)
            }
            .navigationTitle("Kelola \(app.appName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                        .foregroundStyle(Lega.accent)
                }
            }
        }
    }
}
