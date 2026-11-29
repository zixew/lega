import SwiftUI
import PDFKit
import UniformTypeIdentifiers

// MARK: - Compression state per file

struct CompressSheetPayload: Identifiable {
    let id = UUID()
    let items: [CompressTargetItem]
}

final class CompressJob: ObservableObject, Identifiable {
    let id: String
    let fileName: String
    let originalBytes: Int64

    @Published var progress: Double = 0
    @Published var compressedBytes: Int64 = 0
    @Published var state: State = .idle

    enum State { case idle, running, done, failed(String) }

    init(id: String, fileName: String, originalBytes: Int64) {
        self.id = id
        self.fileName = fileName
        self.originalBytes = originalBytes
    }

    var isDone: Bool {
        if case .done = state { return true }
        return false
    }
    var isFailed: Bool {
        if case .failed = state { return true }
        return false
    }
    var errorMessage: String? {
        if case .failed(let msg) = state { return msg }
        return nil
    }
}

// MARK: - Hub

struct CompressHubView: View {
    @State private var tab: HubTab = .foto
    @ObservedObject private var settings = CompressSettingsStore.shared
    @State private var showSettings = false
    @Namespace private var tabNS

    enum HubTab: String, CaseIterable, Identifiable {
        case foto = "Foto"
        case video = "Video"
        case dokumen = "Dokumen"
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .foto: "photo.stack"
            case .video: "film.stack"
            case .dokumen: "doc.on.doc"
            }
        }
    }

    var body: some View {
        LegaScreen {
            VStack(spacing: 0) {
                // Animated pill tab bar
                tabBar
                    .padding(.horizontal, Lega.gutter)
                    .padding(.top, 12)
                    .padding(.bottom, 8)

                // Settings strip (preset cards)
                presetsBar
                    .padding(.bottom, 12)

                Divider().background(Lega.line)

                // Tab content
                Group {
                    switch tab {
                    case .foto:    CompressPhotoTab()
                    case .video:   CompressVideoTab()
                    case .dokumen: CompressDocTab()
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
                .animation(LegaAnimation.spring, value: tab)

                // Detailed settings link
                Button {
                    showSettings = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.caption)
                        Text("Pengaturan Kompresi")
                            .font(Lega.label())
                    }
                    .foregroundStyle(Lega.fgMuted)
                    .padding(.vertical, 10)
                }
                .sheet(isPresented: $showSettings) {
                    CompressSettingsDetailSheet()
                }
            }
        }
        .navigationTitle("Kompresi Hub")
        .navigationBarTitleDisplayMode(.large)
    }

    // MARK: Tab bar

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(HubTab.allCases) { t in
                Button {
                    withAnimation(LegaAnimation.spring) { tab = t }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: t.symbol)
                            .font(.caption.weight(.semibold))
                        Text(t.rawValue)
                            .font(Lega.label().weight(.semibold))
                    }
                    .foregroundStyle(tab == t ? Lega.onAccent : Lega.fgMuted)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background {
                        if tab == t {
                            Capsule()
                                .fill(Lega.accent)
                                .matchedGeometryEffect(id: "tabPill", in: tabNS)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Lega.surface, in: Capsule())
    }

    // MARK: Preset cards bar

    private var presetsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(CompressQualityPreset.allCases) { p in
                    CompressPresetCard(
                        preset: p,
                        isSelected: settings.activePreset == p
                    ) {
                        settings.preset = p.rawValue
                    }
                }
            }
            .padding(.horizontal, Lega.gutter)
        }
    }
}

// MARK: - Photo Tab

struct CompressPhotoTab: View {
    @ObservedObject private var settings = CompressSettingsStore.shared
    @State private var rows: [PhotoCompressRow] = []
    @State private var loading = true
    @State private var jobs: [String: CompressJob] = [:]
    @State private var selectedIDs: Set<String> = []
    @State private var selectAll = false
    @State private var toast: String?
    @State private var sheetPayload: CompressSheetPayload?

    private var pendingRows: [PhotoCompressRow] {
        rows.filter { r in
            guard let j = jobs[r.id] else { return true }
            return !j.isDone
        }
    }

    var body: some View {
        Group {
            if loading {
                ProgressView().tint(Lega.accent).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if rows.isEmpty {
                EmptyState(
                    symbol: "photo",
                    title: "Tidak ada foto besar",
                    message: "Foto \(Format.bytes(Int64(settings.photoMinBytes))) atau lebih akan muncul di sini."
                )
            } else {
                VStack(spacing: 0) {
                    batchBar(count: selectedIDs.count, total: pendingRows.count) {
                        batchCompress()
                    }
                    List {
                        ForEach(rows) { row in
                            photoRow(row)
                                .listRowBackground(jobs[row.id]?.isDone == true ? Lega.success.opacity(0.06) : Lega.surface)
                                .listRowInsets(.init(top: 8, leading: 12, bottom: 8, trailing: 12))
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .listStyle(.plain)
                    .safeAreaInset(edge: .bottom) {
                        Color.clear.frame(height: 120)
                    }
                }
            }
        }
        .task { load() }
        .onChange(of: settings.photoMinBytes) { _, _ in load() }
        .overlay(toastOverlay)
        .sheet(item: $sheetPayload) { payload in
            CompressOptionsSheet(items: payload.items) { config in
                for item in payload.items {
                    if let row = rows.first(where: { $0.id == item.id }) {
                        compressSingle(row, config: config)
                    }
                }
                selectedIDs.removeAll()
            }
        }
    }

    private func photoRow(_ row: PhotoCompressRow) -> some View {
        let job = jobs[row.id]
        let done = job?.isDone ?? false
        let failed = job?.isFailed ?? false
        let running = job != nil && !done && !failed
        let isSelected = selectedIDs.contains(row.id)

        return HStack(spacing: 12) {
            // Checkbox
            if !done {
                Button {
                    if isSelected { selectedIDs.remove(row.id) }
                    else { selectedIDs.insert(row.id) }
                } label: {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? Lega.accent : Lega.fgMuted)
                        .font(.title3)
                        .animation(LegaAnimation.spring, value: isSelected)
                }
                .buttonStyle(.plain)
            }

            AssetThumb(id: row.id, side: 56)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: Lega.radiusSmall))

            VStack(alignment: .leading, spacing: 4) {
                Text(Format.bytes(row.bytes))
                    .font(Lega.body(.subheadline).weight(.semibold))
                    .foregroundStyle(Lega.fg)
                if done, let j = job {
                    BeforeAfterBadge(original: j.originalBytes, compressed: j.compressedBytes)
                } else if let j = job, case .failed(let msg) = j.state {
                    Text(msg)
                        .font(Lega.label())
                        .foregroundStyle(Lega.danger)
                        .lineLimit(2)
                } else {
                    Text("Est. ~\(Format.bytes(Int64(Double(row.bytes) * settings.effectivePhotoQuality)))")
                        .font(Lega.label())
                        .foregroundStyle(Lega.fgMuted)
                }
            }

            Spacer()

            if running, let j = job {
                CompressRing(progress: j.progress, size: 40)
            } else if done {
                CompressRing(progress: 1, size: 40, done: true)
            } else if failed {
                CompressRing(progress: 1, size: 40, failed: true)
            } else {
                Button("Kompresi") {
                    sheetPayload = CompressSheetPayload(items: [
                        CompressTargetItem(id: row.id, name: "Foto (\(Format.bytes(row.bytes)))", bytes: row.bytes, itemType: .photo)
                    ])
                }
                .buttonStyle(.bordered)
                .tint(Lega.accent)
                .disabled(!jobs.isEmpty && jobs.values.contains { if case .running = $0.state { return true }; return false })
            }
        }
        .foregroundStyle(Lega.fg)
        .animation(LegaAnimation.spring, value: done)
    }

    private func load() {
        loading = true
        Task.detached(priority: .userInitiated) {
            let list = MediaService.largePhotos(minBytes: await MainActor.run { settings.photoMinBytes })
            await MainActor.run {
                rows = list
                loading = false
            }
        }
    }

    private func compressSingle(_ row: PhotoCompressRow, config: CompressJobConfig? = nil) {
        let job = CompressJob(id: row.id, fileName: "", originalBytes: row.bytes)
        job.state = .running
        jobs[row.id] = job
        Task {
            do {
                job.progress = 0.3
                let quality = config?.quality ?? settings.effectivePhotoQuality
                let maxDim = config?.maxDimension ?? settings.effectivePhotoMaxDim
                let keepCopy = config?.keepCopy ?? settings.keepCopy
                let result = try await MediaService.compressPhoto(
                    id: row.id,
                    quality: quality,
                    maxDimension: maxDim,
                    keepCopy: keepCopy
                )
                job.progress = 1.0
                job.compressedBytes = result.compressed
                job.state = .done
                LegaHaptic.success()
                rows.removeAll { $0.id == row.id && !keepCopy }
            } catch {
                job.state = .failed(error.localizedDescription)
                LegaHaptic.warning()
            }
        }
    }

    private func batchCompress() {
        let targets = rows.filter { selectedIDs.contains($0.id) && jobs[$0.id] == nil }
        guard !targets.isEmpty else { return }
        let items = targets.map { CompressTargetItem(id: $0.id, name: "Foto (\(Format.bytes($0.bytes)))", bytes: $0.bytes, itemType: .photo) }
        sheetPayload = CompressSheetPayload(items: items)
    }

    private var toastOverlay: some View {
        Group {
            if let msg = toast {
                VStack {
                    Spacer()
                    Text(msg)
                        .font(Lega.body())
                        .foregroundStyle(Lega.fg)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Lega.surface2, in: Capsule())
                        .padding(.bottom, 24)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                        withAnimation { toast = nil }
                    }
                }
            }
        }
        .animation(LegaAnimation.spring, value: toast)
    }
}

// MARK: - Video Tab

struct CompressVideoTab: View {
    @ObservedObject private var settings = CompressSettingsStore.shared
    @State private var rows: [VideoRow] = []
    @State private var loading = true
    @State private var jobs: [String: CompressJob] = [:]
    @State private var selectedIDs: Set<String> = []
    @State private var sheetPayload: CompressSheetPayload?

    var body: some View {
        Group {
            if loading {
                ProgressView().tint(Lega.accent).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if rows.isEmpty {
                EmptyState(
                    symbol: "film",
                    title: "Tidak ada video besar",
                    message: "Video \(Format.bytes(Int64(settings.videoMinBytes))) atau lebih akan muncul di sini."
                )
            } else {
                VStack(spacing: 0) {
                    batchBar(count: selectedIDs.count, total: rows.count) { batchCompress() }
                    List {
                        ForEach(rows) { row in
                            videoRow(row)
                                .listRowBackground(jobs[row.id]?.isDone == true ? Lega.success.opacity(0.06) : Lega.surface)
                                .listRowInsets(.init(top: 8, leading: 12, bottom: 8, trailing: 12))
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .listStyle(.plain)
                    .safeAreaInset(edge: .bottom) {
                        Color.clear.frame(height: 120)
                    }
                }
            }
        }
        .task { await load() }
        .onChange(of: settings.videoMinBytes) { _, _ in Task { await load() } }
        .sheet(item: $sheetPayload) { payload in
            CompressOptionsSheet(items: payload.items) { config in
                for item in payload.items {
                    if let row = rows.first(where: { $0.id == item.id }) {
                        compressSingle(row)
                    }
                }
                selectedIDs.removeAll()
            }
        }
    }

    private func videoRow(_ row: VideoRow) -> some View {
        let job = jobs[row.id]
        let done = job?.isDone ?? false
        let failed = job?.isFailed ?? false
        let running = job != nil && !done && !failed
        let isSelected = selectedIDs.contains(row.id)

        return HStack(spacing: 12) {
            if !done {
                Button {
                    if isSelected { selectedIDs.remove(row.id) } else { selectedIDs.insert(row.id) }
                } label: {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? Lega.accent : Lega.fgMuted)
                        .font(.title3)
                        .animation(LegaAnimation.spring, value: isSelected)
                }
                .buttonStyle(.plain)
            }

            AssetThumb(id: row.id, side: 56)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: Lega.radiusSmall))

            VStack(alignment: .leading, spacing: 4) {
                Text(Format.bytes(row.bytes))
                    .font(Lega.body(.subheadline).weight(.semibold))
                    .foregroundStyle(Lega.fg)
                if done, let j = job {
                    BeforeAfterBadge(original: j.originalBytes, compressed: j.compressedBytes)
                } else if let j = job, case .failed(let msg) = j.state {
                    Text(msg).font(Lega.label()).foregroundStyle(Lega.danger).lineLimit(2)
                } else {
                    Text(durationLabel(row.duration))
                        .font(Lega.label())
                        .foregroundStyle(Lega.fgMuted)
                }
            }

            Spacer()

            if running, let j = job {
                CompressRing(progress: j.progress, size: 40)
            } else if done {
                CompressRing(progress: 1, size: 40, done: true)
            } else if failed {
                CompressRing(progress: 1, size: 40, failed: true)
            } else {
                Button("Kompresi") {
                    sheetPayload = CompressSheetPayload(items: [
                        CompressTargetItem(id: row.id, name: "Video (\(Format.bytes(row.bytes)))", bytes: row.bytes, itemType: .video)
                    ])
                }
                .buttonStyle(.bordered)
                .tint(Lega.accent)
            }
        }
        .foregroundStyle(Lega.fg)
        .animation(LegaAnimation.spring, value: done)
    }

    private func durationLabel(_ s: TimeInterval) -> String {
        let t = Int(s); return String(format: "%d:%02d", t / 60, t % 60)
    }

    private func load() async {
        guard await PhotoAccess.ensure() else { loading = false; return }
        rows = MediaService.videos(minBytes: settings.videoMinBytes)
        loading = false
    }

    private func compressSingle(_ row: VideoRow) {
        let job = CompressJob(id: row.id, fileName: "", originalBytes: row.bytes)
        job.state = .running
        jobs[row.id] = job
        Task {
            do {
                let outcome = try await MediaService.compress(id: row.id, qualityPreset: settings.effectiveVideoPreset)
                switch outcome {
                case .deleted(_, let saved):
                    job.compressedBytes = max(row.bytes - saved, 0)
                    job.progress = 1.0
                    job.state = .done
                    LegaHaptic.success()
                case .cancelled:
                    job.state = .failed("Dibatalkan")
                    LegaHaptic.warning()
                case .failed(let reason):
                    job.state = .failed(reason)
                    LegaHaptic.warning()
                }
            } catch {
                job.state = .failed(error.localizedDescription)
                LegaHaptic.warning()
            }
        }
    }

    private func batchCompress() {
        let targets = rows.filter { selectedIDs.contains($0.id) && jobs[$0.id] == nil }
        guard !targets.isEmpty else { return }
        let items = targets.map { CompressTargetItem(id: $0.id, name: "Video (\(Format.bytes($0.bytes)))", bytes: $0.bytes, itemType: .video) }
        sheetPayload = CompressSheetPayload(items: items)
    }
}

// MARK: - Document Tab

struct CompressDocTab: View {
    @ObservedObject private var settings = CompressSettingsStore.shared
    @State private var pickedURLs: [URL] = []
    @State private var jobs: [String: CompressJob] = [:]
    @State private var showPicker = false
    @State private var selectedIDs: Set<String> = []
    @State private var sheetPayload: CompressSheetPayload?

    var body: some View {
        VStack(spacing: 0) {
            if pickedURLs.isEmpty {
                EmptyState(
                    symbol: "doc.on.doc",
                    title: "Tambah dokumen PDF",
                    message: "Pilih file PDF dari Files app untuk dikompres.",
                    actionTitle: "Pilih Dokumen",
                    action: { showPicker = true }
                )
            } else {
                batchBar(count: selectedIDs.count, total: pickedURLs.count) { batchCompress() }
                List {
                    ForEach(pickedURLs, id: \.absoluteString) { url in
                        docRow(url)
                            .listRowBackground(jobs[url.absoluteString]?.isDone == true ? Lega.success.opacity(0.06) : Lega.surface)
                            .listRowInsets(.init(top: 8, leading: 12, bottom: 8, trailing: 12))
                    }
                }
                .scrollContentBackground(.hidden)
                .listStyle(.plain)
                .safeAreaInset(edge: .bottom) {
                    Color.clear.frame(height: 120)
                }

                Button {
                    showPicker = true
                } label: {
                    Label("Tambah Dokumen Lagi", systemImage: "plus.circle")
                        .font(Lega.body())
                        .foregroundStyle(Lega.accent)
                }
                .padding(.vertical, 10)
            }
        }
        .sheet(isPresented: $showPicker) {
            DocumentPickerView(allowedTypes: [.pdf]) { urls in
                for url in urls {
                    if !pickedURLs.contains(where: { $0.absoluteString == url.absoluteString }) {
                        pickedURLs.append(url)
                    }
                }
            }
        }
        .sheet(item: $sheetPayload) { payload in
            CompressOptionsSheet(items: payload.items) { config in
                for item in payload.items {
                    if let url = pickedURLs.first(where: { $0.absoluteString == item.id }) {
                        compressSingle(url, config: config)
                    }
                }
                selectedIDs.removeAll()
            }
        }
    }

    private func docRow(_ url: URL) -> some View {
        let key = url.absoluteString
        let job = jobs[key]
        let done = job?.isDone ?? false
        let failed = job?.isFailed ?? false
        let running = job != nil && !done && !failed
        let isSelected = selectedIDs.contains(key)
        let fileSize = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0

        return HStack(spacing: 12) {
            if !done {
                Button {
                    if isSelected { selectedIDs.remove(key) } else { selectedIDs.insert(key) }
                } label: {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? Lega.accent : Lega.fgMuted)
                        .font(.title3)
                        .animation(LegaAnimation.spring, value: isSelected)
                }
                .buttonStyle(.plain)
            }

            Image(systemName: "doc.fill")
                .font(.title2)
                .foregroundStyle(Lega.accent)
                .frame(width: 40)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(url.lastPathComponent)
                    .font(Lega.body(.subheadline).weight(.semibold))
                    .foregroundStyle(Lega.fg)
                    .lineLimit(1)
                if done, let j = job {
                    BeforeAfterBadge(original: j.originalBytes, compressed: j.compressedBytes)
                } else if let j = job, case .failed(let msg) = j.state {
                    Text(msg).font(Lega.label()).foregroundStyle(Lega.danger).lineLimit(2)
                } else {
                    Text(Format.bytes(fileSize))
                        .font(Lega.label())
                        .foregroundStyle(Lega.fgMuted)
                }
            }

            Spacer()

            if running, let j = job {
                CompressRing(progress: j.progress, size: 40)
            } else if done {
                CompressRing(progress: 1, size: 40, done: true)
            } else if failed {
                CompressRing(progress: 1, size: 40, failed: true)
            } else {
                Button("Kompresi") {
                    sheetPayload = CompressSheetPayload(items: [
                        CompressTargetItem(id: key, name: url.lastPathComponent, bytes: fileSize, itemType: .document)
                    ])
                }
                .buttonStyle(.bordered)
                .tint(Lega.accent)
            }
        }
        .foregroundStyle(Lega.fg)
        .animation(LegaAnimation.spring, value: done)
    }

    private func compressSingle(_ url: URL, config: CompressJobConfig? = nil) {
        let key = url.absoluteString
        let fileSize = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
        let job = CompressJob(id: key, fileName: url.lastPathComponent, originalBytes: fileSize)
        job.state = .running
        jobs[key] = job
        Task {
            do {
                let quality = config?.quality ?? settings.effectivePhotoQuality
                let result = try await DocumentCompressService.compressPDF(
                    at: url,
                    dpi: settings.effectivePDFDPI,
                    compressImages: settings.pdfCompressImages,
                    imageQuality: quality
                ) { p in
                    Task { @MainActor in job.progress = p }
                }
                job.compressedBytes = result.compressedBytes
                job.progress = 1.0
                job.state = .done
                LegaHaptic.success()
            } catch {
                job.state = .failed(error.localizedDescription)
                LegaHaptic.warning()
            }
        }
    }

    private func batchCompress() {
        let targets = pickedURLs.filter { selectedIDs.contains($0.absoluteString) && jobs[$0.absoluteString] == nil }
        guard !targets.isEmpty else { return }
        let items = targets.map {
            let size = (try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
            return CompressTargetItem(id: $0.absoluteString, name: $0.lastPathComponent, bytes: size, itemType: .document)
        }
        sheetPayload = CompressSheetPayload(items: items)
    }
}

// MARK: - Batch bar

private func batchBar(count: Int, total: Int, action: @escaping () -> Void) -> some View {
    HStack(spacing: 10) {
        Text(count > 0 ? "\(count) dipilih" : "\(total) item")
            .font(Lega.label())
            .foregroundStyle(Lega.fgMuted)
        Spacer()
        if count > 0 {
            Button("Kompresi \(count) Item") { action() }
                .buttonStyle(PrimaryButtonStyle())
                .transition(.scale.combined(with: .opacity))
        }
    }
    .padding(.horizontal, Lega.gutter)
    .padding(.vertical, 8)
    .animation(LegaAnimation.spring, value: count)
}

// MARK: - Detailed Settings Sheet

struct CompressSettingsDetailSheet: View {
    @ObservedObject private var settings = CompressSettingsStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            LegaScreen {
                List {
                    // Quick presets
                    Section("Preset Cepat") {
                        HStack(spacing: 8) {
                            ForEach(CompressQualityPreset.allCases) { p in
                                CompressPresetCard(preset: p, isSelected: settings.activePreset == p) {
                                    settings.preset = p.rawValue
                                }
                            }
                        }
                        .listRowBackground(Lega.surface)
                        .listRowInsets(.init(top: 8, leading: 16, bottom: 8, trailing: 16))
                    }

                    // Photo
                    Section("Foto") {
                        settingRow("Kualitas JPEG") {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text("Kualitas JPEG")
                                        .font(Lega.body())
                                    Spacer()
                                    Text("\(Int(settings.customPhotoQuality * 100))%")
                                        .font(Lega.label())
                                        .foregroundStyle(Lega.fgMuted)
                                }
                                Slider(value: $settings.customPhotoQuality, in: 0.30...1.00, step: 0.05)
                                    .tint(Lega.accent)
                                    .disabled(settings.activePreset != .custom)
                                    .opacity(settings.activePreset == .custom ? 1 : 0.4)
                            }
                        }

                        Picker("Dimensi Maks", selection: $settings.photoMaxDimRaw) {
                            ForEach(PhotoMaxDimension.allCases) { d in
                                Text(d.label).tag(d.rawValue)
                            }
                        }
                        .disabled(settings.activePreset != .custom)
                        .foregroundStyle(settings.activePreset == .custom ? Lega.fg : Lega.fgMuted)
                        .listRowBackground(Lega.surface)

                        Picker("Format Output", selection: $settings.photoFormatRaw) {
                            ForEach(PhotoOutputFormat.allCases) { f in
                                Text(f.rawValue).tag(f.rawValue)
                            }
                        }
                        .listRowBackground(Lega.surface)

                        settingRow("Min Ukuran") {
                            Stepper(
                                "Min \(Format.bytes(Int64(settings.photoMinBytes)))",
                                value: $settings.photoMinBytes,
                                in: 1_048_576...20_971_520,
                                step: 524_288
                            )
                        }
                    }

                    // Video
                    Section("Video") {
                        Picker("Preset Kualitas", selection: $settings.videoPresetRaw) {
                            ForEach(VideoQualityPreset.allCases) { p in
                                Text(p.rawValue).tag(p.rawValue)
                            }
                        }
                        .disabled(settings.activePreset != .custom)
                        .listRowBackground(Lega.surface)

                        Toggle("Hapus Audio", isOn: $settings.videoStripAudio)
                            .tint(Lega.accent)
                            .listRowBackground(Lega.surface)

                        settingRow("Min Ukuran") {
                            Stepper(
                                "Min \(Format.bytes(Int64(settings.videoMinBytes)))",
                                value: $settings.videoMinBytes,
                                in: 5_242_880...209_715_200,
                                step: 5_242_880
                            )
                        }
                    }

                    // PDF
                    Section("Dokumen PDF") {
                        Picker("Resolusi DPI", selection: $settings.pdfDPIRaw) {
                            ForEach(PDFDPIOption.allCases) { d in
                                Text(d.label).tag(d.rawValue)
                            }
                        }
                        .disabled(settings.activePreset != .custom)
                        .listRowBackground(Lega.surface)

                        Toggle("Kompresi Gambar dalam PDF", isOn: $settings.pdfCompressImages)
                            .tint(Lega.accent)
                            .listRowBackground(Lega.surface)

                        settingRow("Min Ukuran") {
                            Stepper(
                                "Min \(Format.bytes(Int64(settings.pdfMinBytes)))",
                                value: $settings.pdfMinBytes,
                                in: 102_400...52_428_800,
                                step: 102_400
                            )
                        }
                    }

                    // General
                    Section("Umum") {
                        Toggle("Simpan Salinan (tidak hapus asli)", isOn: $settings.keepCopy)
                            .tint(Lega.accent)
                            .listRowBackground(Lega.surface)

                        Toggle("Konfirmasi Sebelum Hapus Asli", isOn: $settings.confirmBeforeDelete)
                            .tint(Lega.accent)
                            .listRowBackground(Lega.surface)
                    }

                    // Reset
                    Section {
                        Button("Reset ke Rekomendasi", role: .destructive) {
                            settings.resetToRecommended()
                        }
                        .listRowBackground(Lega.surface)
                    } footer: {
                        Text("Slider kualitas, dimensi, dan preset video hanya aktif saat preset Custom dipilih.")
                            .font(Lega.label())
                            .foregroundStyle(Lega.fgMuted)
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Pengaturan Kompresi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Selesai") { dismiss() }
                        .font(Lega.body(.headline))
                        .foregroundStyle(Lega.accent)
                }
            }
        }
    }

    private func settingRow(_ label: String, @ViewBuilder content: () -> some View) -> some View {
        content()
            .foregroundStyle(Lega.fg)
            .listRowBackground(Lega.surface)
    }
}

// MARK: - DocumentPickerView

struct DocumentPickerView: UIViewControllerRepresentable {
    let allowedTypes: [UTType]
    let onPick: ([URL]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: allowedTypes, asCopy: true)
        picker.allowsMultipleSelection = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: ([URL]) -> Void
        init(onPick: @escaping ([URL]) -> Void) { self.onPick = onPick }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(urls)
        }
    }
}
