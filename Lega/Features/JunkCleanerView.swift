import SwiftUI

struct JunkCleanerView: View {
    @ObservedObject private var service = JunkCleanerService.shared
    @State private var radarRotation: Double = 0
    @State private var showCleaningDoneModal: Bool = false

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
                .padding(.bottom, 90) // Safe area bottom for floating tab
            }
        }
        .navigationTitle("Pembersih Cache & Sampah")
        .navigationBarTitleDisplayMode(.inline)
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
                    // Outer pulsing circle
                    Circle()
                        .stroke(Lega.accent.opacity(0.2), lineWidth: 2)
                        .frame(width: 130, height: 130)

                    if service.isScanning || service.isCleaning {
                        // Rotating radar wave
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

                    // Center icon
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
                        Text("Mengosongkan cache kernel & memori sisa")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    } else if service.totalJunkBytes > 0 {
                        Text(Format.bytes(service.totalJunkBytes))
                            .font(Lega.display(.largeTitle))
                            .foregroundStyle(Lega.accent)
                        Text("Sampah & cache siap dibersihkan")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    } else if service.freedBytes > 0 {
                        Text("\(Format.bytes(service.freedBytes)) Bersih!")
                            .font(Lega.display(.largeTitle))
                            .foregroundStyle(Lega.success)
                        Text("Sistem & cache aplikasi berhasil disegarkan")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    } else {
                        Text("Penyimpanan Bersih")
                            .font(Lega.display(.title2))
                        Text("Tidak ada sisa cache menumpuk")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
    }

    private var scanningProgressCard: some View {
        Card {
            VStack(spacing: 10) {
                ProgressLine(value: service.scanProgress)
                Text("Memeriksa log, temporary files, dan cache safari...")
                    .font(.caption)
                    .foregroundStyle(Lega.fgMuted)
            }
        }
    }

    private var junkListSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Detail File Sampah")
                .font(Lega.body(.headline))
                .foregroundStyle(Lega.fg)

            ForEach(service.junkCategories) { cat in
                Card {
                    HStack(spacing: 12) {
                        Image(systemName: cat.icon)
                            .font(.title2)
                            .foregroundStyle(Lega.accent)
                            .frame(width: 36)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(cat.name)
                                .font(Lega.body(.subheadline).weight(.semibold))
                            Text(cat.description)
                                .font(.caption2)
                                .foregroundStyle(Lega.fgMuted)
                        }

                        Spacer()

                        Text(Format.bytes(cat.bytes))
                            .font(Lega.body().weight(.bold))
                            .foregroundStyle(Lega.fg)
                    }
                }
            }
        }
    }

    private var cleanActionButton: some View {
        Button {
            LegaHaptic.impact(.heavy)
            Task {
                await service.cleanSelectedJunk()
            }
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
                        .font(.title)
                        .foregroundStyle(Lega.success)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pembersihan Tuntas")
                            .font(Lega.body(.headline))
                        Text("RAM dan cache sistem telah di-flush dengan sukses.")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    }
                }

                Button("Pindai Ulang") {
                    Task { await service.scanJunk() }
                }
                .buttonStyle(QuietButtonStyle())
            }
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

    // MARK: - App Manager Section

    private var appManagerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Kelola Aplikasi & Data Menumpuk")
                    .font(Lega.body(.headline))
                    .foregroundStyle(Lega.fg)
                Spacer()
                Button {
                    service.openStorageSettings()
                } label: {
                    HStack(spacing: 4) {
                        Text("Atur di iOS")
                        Image(systemName: "arrow.up.right")
                    }
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Lega.accent)
                }
            }

            Text("Sistem iOS tidak mengizinkan aplikasi pihak ketiga menghapus aplikasi lain secara langsung. Buka Pengaturan Penyimpanan iPhone untuk mencopot pemasangan aplikasi tak terpakai atau membersihkan data 'Offload App'.")
                .font(.caption)
                .foregroundStyle(Lega.fgMuted)

            ForEach(service.recommendedApps) { app in
                Card {
                    HStack(spacing: 12) {
                        Image(systemName: app.iconName)
                            .font(.title2)
                            .foregroundStyle(Lega.accent)
                            .frame(width: 36)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(app.appName)
                                .font(Lega.body(.subheadline).weight(.semibold))
                            Text(app.reason)
                                .font(.caption2)
                                .foregroundStyle(Lega.fgMuted)
                        }

                        Spacer()

                        Text(app.estimatedSize)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Lega.warning)
                    }
                }
            }

            Button {
                service.openStorageSettings()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "gearshape.fill")
                    Text("Buka Pengaturan Penyimpanan iPhone")
                        .font(Lega.body(.subheadline).weight(.semibold))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(QuietButtonStyle())
        }
        .padding(.top, 10)
    }
}
