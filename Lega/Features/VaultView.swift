import SwiftUI
import LocalAuthentication
import PhotosUI

final class VaultStore: ObservableObject {
    @Published private(set) var isUnlocked = false
    @Published private(set) var items: [VaultItem] = []
    @Published private(set) var isBusy = false
    @Published private(set) var failedAttempts = 0
    @Published private(set) var lockoutRemaining = 0
    @Published var importError: String?

    private let folder: URL
    private var lockoutTimer: Timer?

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        folder = docs.appendingPathComponent("LegaVault", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    func authenticate() {
        guard lockoutRemaining == 0 else { return }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            // Biometrics unavailable, fallback to passcode
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock your Lega Vault") { success, _ in
                Task { @MainActor in
                    if success {
                        self.onAuthSuccess()
                    }
                }
            }
            return
        }

        context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Unlock your Lega Vault") { success, _ in
            Task { @MainActor in
                if success {
                    self.onAuthSuccess()
                } else {
                    self.onAuthFailure()
                }
            }
        }
    }

    private func onAuthSuccess() {
        LegaHaptic.success()
        failedAttempts = 0
        isUnlocked = true
        loadItems()
    }

    private func onAuthFailure() {
        LegaHaptic.warning()
        failedAttempts += 1
        if failedAttempts >= 3 {
            lockoutRemaining = 30
            lockoutTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if self.lockoutRemaining > 1 {
                        self.lockoutRemaining -= 1
                    } else {
                        self.lockoutRemaining = 0
                        self.failedAttempts = 0
                        timer.invalidate()
                    }
                }
            }
        }
    }

    func lock() {
        LegaHaptic.impact(.light)
        isUnlocked = false
        items = []
    }

    func loadItems() {
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]) else { return }
        items = files.compactMap { url in
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            return VaultItem(
                id: url.lastPathComponent,
                url: url,
                bytes: Int64(values?.fileSize ?? 0),
                addedDate: values?.contentModificationDate ?? Date()
            )
        }.sorted { $0.addedDate > $1.addedDate }
    }

    func importPhoto(from itemProvider: NSItemProvider) {
        isBusy = true
        itemProvider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] data, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                defer { self.isBusy = false }
                guard let data else {
                    self.importError = error?.localizedDescription ?? "Failed to read image"
                    return
                }
                let filename = UUID().uuidString + ".jpg"
                let target = self.folder.appendingPathComponent(filename)
                do {
                    try data.write(to: target, options: .completeFileProtection)
                    var resourceValues = URLResourceValues()
                    resourceValues.isExcludedFromBackup = true
                    var mutableTarget = target
                    try? mutableTarget.setResourceValues(resourceValues)
                    LegaHaptic.success()
                    self.loadItems()
                } catch {
                    self.importError = error.localizedDescription
                }
            }
        }
    }

    func delete(item: VaultItem) {
        LegaHaptic.impact(.medium)
        try? FileManager.default.removeItem(at: item.url)
        loadItems()
    }

    func clearImportError() {
        importError = nil
    }
}

struct VaultItem: Identifiable {
    let id: String
    let url: URL
    let bytes: Int64
    let addedDate: Date
}

struct VaultView: View {
    @StateObject private var store = VaultStore()
    @State private var pickerPresented = false

    var body: some View {
        NavigationStack {
            LegaScreen {
                if store.isUnlocked {
                    unlockedContent
                } else {
                    lockedContent
                }
            }
            .navigationTitle("Vault")
            .toolbar {
                if store.isUnlocked {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Lock") { store.lock() }
                            .foregroundStyle(Lega.accent)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            pickerPresented = true
                        } label: {
                            Image(systemName: "plus")
                                .foregroundStyle(Lega.accent)
                        }
                    }
                }
            }
            .sheet(isPresented: $pickerPresented) {
                VaultPhotoPicker(store: store)
            }
        }
    }

    private var lockedContent: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 64))
                .foregroundStyle(Lega.accent)
                .padding(.bottom, 8)

            Text("Secure Vault")
                .font(Lega.display(.title))

            Text("Encrypted locally with device protection. Hidden from the main library.")
                .font(Lega.body())
                .foregroundStyle(Lega.fgMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            if store.lockoutRemaining > 0 {
                Text("Too many failed attempts. Try again in \(store.lockoutRemaining)s")
                    .font(Lega.label().weight(.semibold))
                    .foregroundStyle(Lega.danger)
                    .padding()
            } else {
                Button("Unlock Vault") {
                    store.authenticate()
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 40)
                .padding(.top, 10)
            }
        }
        .foregroundStyle(Lega.fg)
        .padding(Lega.gutter)
    }

    private var unlockedContent: some View {
        Group {
            if store.items.isEmpty {
                EmptyState(
                    symbol: "lock.open",
                    title: "Vault is empty",
                    message: "Import photos into the encrypted vault so they remain protected.",
                    actionTitle: "Add photo",
                    action: { pickerPresented = true }
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                        ForEach(store.items) { item in
                            vaultCell(item)
                        }
                    }
                    .padding(Lega.gutter)
                }
            }
        }
    }

    private func vaultCell(_ item: VaultItem) -> some View {
        ZStack(alignment: .bottomTrailing) {
            if let uiImage = UIImage(contentsOfFile: item.url.path) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fit)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                Lega.surface
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .contextMenu {
            Button("Delete from Vault", systemImage: "trash", role: .destructive) {
                store.delete(item: item)
            }
        }
    }
}

struct VaultPhotoPicker: UIViewControllerRepresentable {
    let store: VaultStore

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 10
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(store: store) }

    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let store: VaultStore
        init(store: VaultStore) { self.store = store }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            for res in results {
                store.importPhoto(from: res.itemProvider)
            }
        }
    }
}
