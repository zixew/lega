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
            .toolbarBackground(.hidden, for: .navigationBar)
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
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 20)

                // Animated glowing biometric shield
                ZStack {
                    Circle()
                        .fill(Lega.accentSubtle)
                        .frame(width: 130, height: 130)

                    Circle()
                        .stroke(
                            AngularGradient(colors: [Lega.accent, Color.clear, Lega.accent], center: .center),
                            lineWidth: 3
                        )
                        .frame(width: 140, height: 140)
                        .shadow(color: Lega.accent.opacity(0.35), radius: 12)

                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(AnyShapeStyle(Lega.accentGradient))
                }

                VStack(spacing: 6) {
                    Text("Brankas Aman")
                        .font(Lega.display(.title))
                    Text("Dienkripsi secara lokal dengan proteksi perangkat. Tersembunyi dari galeri foto utama.")
                        .font(Lega.body())
                        .foregroundStyle(Lega.fgMuted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                // Security badges
                HStack(spacing: 10) {
                    securityPill(icon: "lock.fill", text: "Enkripsi Perangkat")
                    securityPill(icon: "faceid", text: "Biometrik")
                    securityPill(icon: "network.slash", text: "100% Offline")
                }

                if store.lockoutRemaining > 0 {
                    Text("Terlalu banyak percobaan gagal. Coba lagi dalam \(store.lockoutRemaining)d")
                        .font(Lega.label().weight(.semibold))
                        .foregroundStyle(Lega.danger)
                        .padding()
                } else {
                    Button {
                        store.authenticate()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "faceid")
                                .font(.title3)
                            Text("Buka Brankas")
                                .font(Lega.body(.headline))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 32)
                    .padding(.top, 10)
                }

                Spacer(minLength: 40)
            }
            .padding(Lega.gutter)
            .padding(.bottom, 70)
        }
    }

    private func securityPill(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundStyle(Lega.accent)
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Lega.fgMuted)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Lega.surface, in: Capsule())
        .overlay(Capsule().stroke(Lega.line, lineWidth: 1))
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
