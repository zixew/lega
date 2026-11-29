import SwiftUI

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lega.theme") private var selectedTheme: String = LegaTheme.system.rawValue
    @AppStorage("lega.scan.limit") private var scanLimit: Int = 4000
    @ObservedObject private var history = ScanHistoryStore.shared

    var body: some View {
        NavigationStack {
            LegaScreen {
                List {
                    Section("Tampilan & Tema") {
                        Picker("Tema Aplikasi", selection: $selectedTheme) {
                            ForEach(LegaTheme.allCases) { theme in
                                Text(theme.rawValue).tag(theme.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Lega.surface)
                    }

                    Section("Pemindaian") {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Batas Foto Dipindai")
                                Spacer()
                                Text("\(scanLimit) foto")
                                    .foregroundStyle(Lega.fgMuted)
                            }
                            Picker("Batas", selection: $scanLimit) {
                                Text("1000").tag(1000)
                                Text("2000").tag(2000)
                                Text("4000").tag(4000)
                            }
                            .pickerStyle(.segmented)
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Lega.surface)
                    }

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

                    Section("Tentang") {
                        HStack {
                            Text("Versi")
                            Spacer()
                            Text("2.0.0")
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
        }
    }
}
