import SwiftUI

struct CompressTargetItem: Identifiable {
    let id: String
    let name: String
    let bytes: Int64
    let itemType: ItemType

    enum ItemType {
        case photo, video, document
        var symbol: String {
            switch self {
            case .photo: return "photo.fill"
            case .video: return "film.fill"
            case .document: return "doc.fill"
            }
        }
    }
}

struct CompressJobConfig {
    var quality: Double
    var maxDimension: Int
    var keepCopy: Bool
    var stripMetadata: Bool
}

struct CompressOptionsSheet: View {
    let items: [CompressTargetItem]
    let onConfirm: (CompressJobConfig) -> Void

    @Environment(\.dismiss) private var dismiss

    // Modes
    enum Mode: String, CaseIterable, Identifiable {
        case percentage = "Persentase (%)"
        case targetMB = "Target Ukuran (MB)"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .percentage
    @State private var qualityPercentage: Double = 60.0 // 60% compression
    @State private var targetMB: Double = 2.0
    @State private var maxDimension: Int = 2048 // 2K
    @State private var keepCopy: Bool = false
    @State private var stripMetadata: Bool = true

    private var totalBytes: Int64 {
        items.reduce(0) { $0 + $1.bytes }
    }

    private var totalMB: Double {
        Double(totalBytes) / (1024 * 1024)
    }

    private var effectiveQuality: Double {
        if mode == .percentage {
            // qualityPercentage: 20% means compress lightly (quality 0.8), 80% means compress heavily (quality 0.3)
            let q = 1.0 - (qualityPercentage / 100.0)
            return max(0.25, min(0.95, q))
        } else {
            // Target MB mode
            guard totalMB > 0.1 else { return 0.75 }
            let ratio = targetMB / totalMB
            return max(0.25, min(0.95, ratio))
        }
    }

    private var estimatedOutputBytes: Int64 {
        let est = Int64(Double(totalBytes) * effectiveQuality)
        return max(est, 100 * 1024)
    }

    private var estimatedSavedBytes: Int64 {
        max(totalBytes - estimatedOutputBytes, 0)
    }

    private var estimatedSavedPercent: Int {
        guard totalBytes > 0 else { return 0 }
        return Int((Double(estimatedSavedBytes) / Double(totalBytes)) * 100)
    }

    var body: some View {
        NavigationStack {
            LegaScreen {
                ScrollView {
                    VStack(spacing: 20) {
                        // Header summary card
                        headerCard

                        // Mode Selector (Persentase vs Target MB)
                        Picker("Mode Kompresi", selection: $mode) {
                            ForEach(Mode.allCases) { m in
                                Text(m.rawValue).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal, Lega.gutter)

                        // Mode controls
                        if mode == .percentage {
                            percentageControls
                        } else {
                            targetMBControls
                        }

                        // Comparison bar
                        comparisonVisual

                        // Advanced options
                        advancedToggles

                        // Action button
                        Button {
                            LegaHaptic.success()
                            let config = CompressJobConfig(
                                quality: effectiveQuality,
                                maxDimension: maxDimension,
                                keepCopy: keepCopy,
                                stripMetadata: stripMetadata
                            )
                            dismiss()
                            onConfirm(config)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.down.circle.fill")
                                    .font(.title3)
                                Text("Mulai Kompresi (\(Format.bytes(estimatedOutputBytes)))")
                                    .font(Lega.body(.headline))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.horizontal, Lega.gutter)
                        .padding(.top, 10)
                        .padding(.bottom, 24)
                    }
                    .padding(.top, 16)
                }
            }
            .navigationTitle("Atur Kompresi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Batal") { dismiss() }
                        .foregroundStyle(Lega.fgMuted)
                }
            }
            .onAppear {
                targetMB = max(0.5, (totalMB * 0.5).rounded())
            }
        }
    }

    // MARK: - Subviews

    private var headerCard: some View {
        Card(elevated: true) {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: items.count == 1 ? items[0].itemType.symbol : "square.stack.3d.up.fill")
                        .font(.title2)
                        .foregroundStyle(Lega.accent)
                        .frame(width: 44, height: 44)
                        .background(Lega.accentSubtle, in: Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text(items.count == 1 ? items[0].name : "\(items.count) item dipilih")
                            .font(Lega.body(.headline))
                            .foregroundStyle(Lega.fg)
                            .lineLimit(1)
                        Text("Ukuran Asli: \(Format.bytes(totalBytes))")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    }
                    Spacer()

                    Text("-\(estimatedSavedPercent)%")
                        .font(Lega.display(.title3).weight(.bold))
                        .foregroundStyle(Lega.success)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Lega.success.opacity(0.15), in: Capsule())
                }
            }
        }
        .padding(.horizontal, Lega.gutter)
    }

    private var percentageControls: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Tingkat Kompresi")
                        .font(Lega.body(.headline))
                    Spacer()
                    Text("\(Int(qualityPercentage))%")
                        .font(Lega.display(.title3))
                        .foregroundStyle(Lega.accent)
                }

                Slider(value: $qualityPercentage, in: 15...85, step: 5)
                    .tint(Lega.accent)

                // Quick presets
                HStack(spacing: 8) {
                    quickPill(title: "Ringan (30%)", value: 30)
                    quickPill(title: "Seimbang (50%)", value: 50)
                    quickPill(title: "Agresif (75%)", value: 75)
                }
            }
        }
        .padding(.horizontal, Lega.gutter)
    }

    private var targetMBControls: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Target Ukuran Hasil")
                        .font(Lega.body(.headline))
                    Spacer()
                    Text(String(format: "%.1f MB", targetMB))
                        .font(Lega.display(.title3))
                        .foregroundStyle(Lega.accent)
                }

                Slider(value: $targetMB, in: 0.3...max(0.5, totalMB * 0.9), step: 0.2)
                    .tint(Lega.accent)

                HStack(spacing: 8) {
                    quickTargetPill(title: "1 MB", value: 1.0)
                    quickTargetPill(title: "2 MB", value: 2.0)
                    quickTargetPill(title: "5 MB", value: 5.0)
                }
            }
        }
        .padding(.horizontal, Lega.gutter)
    }

    private var comparisonVisual: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Perbandingan Ukuran")
                    .font(Lega.label().weight(.semibold))
                    .foregroundStyle(Lega.fgMuted)

                // Original bar
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Sebelum")
                            .font(.caption2)
                            .foregroundStyle(Lega.fgMuted)
                        Spacer()
                        Text(Format.bytes(totalBytes))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Lega.fg)
                    }
                    GeometryReader { geo in
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Lega.line)
                            .frame(width: geo.size.width, height: 10)
                    }
                    .frame(height: 10)
                }

                // Estimated bar
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Sesudah (Perkiraan)")
                            .font(.caption2)
                            .foregroundStyle(Lega.accent)
                        Spacer()
                        Text(Format.bytes(estimatedOutputBytes))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Lega.accent)
                    }
                    GeometryReader { geo in
                        let ratio = totalBytes > 0 ? CGFloat(estimatedOutputBytes) / CGFloat(totalBytes) : 0.5
                        RoundedRectangle(cornerRadius: 6)
                            .fill(AnyShapeStyle(Lega.accentGradient))
                            .frame(width: max(20, geo.size.width * min(1.0, ratio)), height: 10)
                            .animation(LegaAnimation.spring, value: estimatedOutputBytes)
                    }
                    .frame(height: 10)
                }
            }
        }
        .padding(.horizontal, Lega.gutter)
    }

    private var advancedToggles: some View {
        Card {
            VStack(spacing: 12) {
                Toggle(isOn: $keepCopy) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Simpan Sebagai Salinan")
                            .font(Lega.body())
                        Text("Jangan hapus file asli dari galeri/folder")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
                .tint(Lega.accent)

                Divider().background(Lega.line)

                Toggle(isOn: $stripMetadata) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hapus Metadata Privasi")
                            .font(Lega.body())
                        Text("Bersihkan koordinat GPS dan data kamera")
                            .font(.caption)
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
                .tint(Lega.accent)
            }
        }
        .padding(.horizontal, Lega.gutter)
    }

    private func quickPill(title: String, value: Double) -> some View {
        Button {
            LegaHaptic.impact(.light)
            withAnimation(LegaAnimation.spring) {
                qualityPercentage = value
            }
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(qualityPercentage == value ? Lega.onAccent : Lega.fg)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    qualityPercentage == value ? Lega.accent : Lega.surface2,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private func quickTargetPill(title: String, value: Double) -> some View {
        Button {
            LegaHaptic.impact(.light)
            withAnimation(LegaAnimation.spring) {
                targetMB = min(value, max(0.5, totalMB * 0.9))
            }
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(targetMB == value ? Lega.onAccent : Lega.fg)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    targetMB == value ? Lega.accent : Lega.surface2,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }
}
