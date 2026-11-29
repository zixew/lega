import SwiftUI
import LocalAuthentication

// MARK: - Store

@MainActor
final class VaultStore: ObservableObject {
    enum LockState { case locked, unlocked, unavailable }

    @Published private(set) var lock = LockState.locked
    @Published private(set) var items: [VaultItem] = []
    @Published var lockError: String?
    @Published private(set) var importError: String?
    private(set) var failCount = 0

    private static let dir: URL = {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let vault = base.appendingPathComponent("LegaVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: vault, withIntermediateDirectories: true)
        return vault
    }()

    static let maxFail = 3
    static let lockoutSeconds = 30.0

    init() {
        let ctx = LAContext()
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else {
            lock = .unavailable; return
        }
        reload()
    }

    func unlock() {
        guard lock == .locked else { return }
        guard failCount < Self.maxFail else {
            lockError = tr("Too many failed attempts. Try again in 30 seconds.")
            Task {
                try? await Task.sleep(for: .seconds(Self.lockoutSeconds))
                await MainActor.run { self.failCount = 0; self.lockError = nil }
            }
            return
        }
        let ctx = LAContext()
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: tr("Unlock your Lega vault")) { [weak self] ok, error in
            Task { @MainActor in
                guard let self else { return }
                if ok {
                    self.failCount = 0; self.lock = .unlocked; self.reload()
                } else {
                    self.failCount += 1
                    if let err = error { self.lockError = err.localizedDescription }
                }
            }
        }
    }

    func lockNow() { lock = .locked }

    func clearImportError() { importError = nil }

    func importItem(from url: URL) {
        guard lock == .unlocked else { return }
        importError = nil
        let name = url.lastPathComponent
        let dest = Self.dir.appendingPathComponent(name.isEmpty ? UUID().uuidString : name)
        do {
            var uniqueDest = dest
            var n = 0
            while FileManager.default.fileExists(atPath: uniqueDest.path) {
                n += 1
                uniqueDest = Self.dir.appendingPathComponent(
                    "\(url.deletingPathExtension().lastPathComponent)-\(n).\(url.pathExtension)"
                )
            }
            let data = try Data(contentsOf: url)
            try data.write(to: uniqueDest, options: .completeFileProtection)
            reload()
        } catch {
            importError = error.localizedDescription
        }
    }

    func delete(_ item: VaultItem) {
        guard lock == .unlocked else { return }
        try? FileManager.default.removeItem(at: item.url)
        reload()
    }

    func share(_ item: VaultItem) -> URL? { lock == .unlocked ? item.url : nil }

    private func reload() {
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: Self.dir,
            includingPropertiesForKeys: [.fileSizeKey, .creationDateKey],
            options: .skipsHiddenFiles
        ) else { return }
        items = files.compactMap { url -> VaultItem? in
            let res = try? url.resourceValues(forKeys: [.fileSizeKey, .creationDateKey])
            return VaultItem(url: url, bytes: Int64(res?.fileSize ?? 0), date: res?.creationDate)
        }.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }
}

// MARK: - Model

struct VaultItem: Identifiable {
    var id: String { url.lastPathComponent }
    let url: URL
    let bytes: Int64
    let date: Date?
}

struct ShareWrapper: Identifiable {
    var id: String { url.lastPathComponent }
    let url: URL
}

// MARK: - Root view

struct VaultView: View {
    @StateObject private var vault = VaultStore()
    @State private var showPicker = false
    @State private var shareItem: URL?
    @State private var confirmDelete: VaultItem?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VaultNavigationWrapper(vault: vault, showPicker: $showPicker, shareItem: $shareItem, confirmDelete: $confirmDelete)
            .onChange(of: phase) { _, new in if new == .background { vault.lockNow() } }
    }
}

// MARK: - Navigation wrapper (breaks the modifier chain so the type checker can breathe)

private struct VaultNavigationWrapper: View {
    @ObservedObject var vault: VaultStore
    @Binding var showPicker: Bool
    @Binding var shareItem: URL?
    @Binding var confirmDelete: VaultItem?

    var body: some View {
        NavigationStack {
            LegaScreen { VaultContent(vault: vault, showPicker: $showPicker, confirmDelete: $confirmDelete) }
                .navigationTitle("Vault")
                .toolbar { VaultToolbar(vault: vault, showPicker: $showPicker) }
        }
        .sheet(isPresented: $showPicker) { VaultPhotoPicker(vault: vault) }
        .sheet(item: shareBinding) { ShareSheet(url: $0.url) }
        .alert(vault.lockError ?? "", isPresented: lockErrorPresented) {
            Button("OK", role: .cancel) {}
        }
        .alert(vault.importError ?? "", isPresented: importErrorPresented) {
            Button("OK", role: .cancel) {}
        }
    }

    private var shareBinding: Binding<ShareWrapper?> {
        Binding(
            get: { shareItem.map { ShareWrapper(url: $0) } },
            set: { shareItem = $0?.url }
        )
    }
    private var lockErrorPresented: Binding<Bool> {
        Binding(get: { vault.lockError != nil }, set: { if !$0 { vault.lockError = nil } })
    }
    private var importErrorPresented: Binding<Bool> {
        Binding(get: { vault.importError != nil }, set: { if !$0 { vault.clearImportError() } })
    }
}

// MARK: - Toolbar

private struct VaultToolbar: ToolbarContent {
    @ObservedObject var vault: VaultStore
    @Binding var showPicker: Bool

    var body: some ToolbarContent {
        if vault.lock == .unlocked && !vault.items.isEmpty {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add", systemImage: "plus") { showPicker = true }.tint(Lega.fg)
            }
            ToolbarItem(placement: .topBarLeading) {
                Button("Lock") { vault.lockNow() }.tint(Lega.fg)
            }
        }
    }
}

// MARK: - Content switcher

private struct VaultContent: View {
    @ObservedObject var vault: VaultStore
    @Binding var showPicker: Bool
    @Binding var confirmDelete: VaultItem?

    var body: some View {
        switch vault.lock {
        case .unavailable:
            EmptyState(symbol: "lock.slash", title: "Vault not available",
                       message: "Set a device passcode in Settings to use the vault.")
        case .locked:
            VaultLockedView(vault: vault)
        case .unlocked:
            if vault.items.isEmpty {
                EmptyState(symbol: "lock.open", title: "Vault is empty",
                           message: "Move photos here and they won't appear in your main library.",
                           actionTitle: "Add photo", action: { showPicker = true })
            } else {
                VaultList(vault: vault, confirmDelete: $confirmDelete)
            }
        }
    }
}

// MARK: - Locked state

private struct VaultLockedView: View {
    @ObservedObject var vault: VaultStore
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.fill")
                .font(.system(size: 48))
                .foregroundStyle(Lega.fg)
                .accessibilityHidden(true)
            Text("Vault is locked")
                .font(Lega.display(.title2))
                .foregroundStyle(Lega.fg)
            Button("Unlock with Face ID / Passcode", action: vault.unlock)
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, Lega.gutter)
        }
    }
}

// MARK: - Item list

private struct VaultList: View {
    @ObservedObject var vault: VaultStore
    @Binding var confirmDelete: VaultItem?
    @State private var shareItem: URL?

    var body: some View {
        List {
            ForEach(vault.items) { item in
                VaultRow(item: item, vault: vault, shareItem: $shareItem, confirmDelete: $confirmDelete)
            }
        }
        .scrollContentBackground(.hidden)
        .alert("Delete from vault?", isPresented: Binding(
            get: { confirmDelete != nil },
            set: { if !$0 { confirmDelete = nil } }
        )) {
            Button("Delete", role: .destructive) {
                if let item = confirmDelete { vault.delete(item) }
                confirmDelete = nil
            }
            Button("Cancel", role: .cancel) { confirmDelete = nil }
        } message: {
            Text("This photo is not in your main library and cannot be recovered.")
        }
        .sheet(item: Binding(
            get: { shareItem.map { ShareWrapper(url: $0) } },
            set: { shareItem = $0?.url }
        )) { ShareSheet(url: $0.url) }
    }
}

private struct VaultRow: View {
    let item: VaultItem
    @ObservedObject var vault: VaultStore
    @Binding var shareItem: URL?
    @Binding var confirmDelete: VaultItem?

    var body: some View {
        HStack(spacing: 12) {
            thumb
            VStack(alignment: .leading, spacing: 2) {
                Text(item.url.lastPathComponent).font(Lega.body()).lineLimit(1)
                Text(Format.bytes(item.bytes)).font(Lega.label()).foregroundStyle(Lega.fgMuted)
            }
            Spacer()
            Button {
                shareItem = vault.share(item)
            } label: {
                Image(systemName: "square.and.arrow.up").accessibilityLabel(Text("Export"))
            }
            .buttonStyle(.plain)
            .tint(Lega.fg)
        }
        .foregroundStyle(Lega.fg)
        .listRowBackground(Lega.surface)
        .swipeActions(edge: .trailing) {
            Button("Delete", role: .destructive) { confirmDelete = item }
        }
    }

    private var thumb: some View {
        Group {
            if isImage(item.url) {
                AsyncImage(url: item.url) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        Lega.surface
                    }
                }
            } else {
                Image(systemName: "doc.fill")
                    .font(.largeTitle)
                    .foregroundStyle(Lega.fgMuted)
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func isImage(_ url: URL) -> Bool {
        ["jpg", "jpeg", "png", "heic", "heif", "gif", "webp"].contains(url.pathExtension.lowercased())
    }
}

// MARK: - Share sheet

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

// MARK: - Photo picker

struct VaultPhotoPicker: UIViewControllerRepresentable {
    let vault: VaultStore
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(vault: vault, dismiss: dismiss) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let vault: VaultStore
        let dismiss: DismissAction
        init(vault: VaultStore, dismiss: DismissAction) { self.vault = vault; self.dismiss = dismiss }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let url = info[.imageURL] as? URL { vault.importItem(from: url) }
            else if let url = info[.mediaURL] as? URL { vault.importItem(from: url) }
            dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { dismiss() }
    }
}
