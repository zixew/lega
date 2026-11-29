import SwiftUI
import Network
import Photos

struct HealthView: View {
    @State private var storage = StorageSnapshot.read()
    @State private var photos = 0
    @State private var videos = 0
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var batteryLevel: Float {
        UIDevice.current.isBatteryMonitoringEnabled = true
        return UIDevice.current.batteryLevel
    }

    private var batteryText: String {
        guard batteryLevel >= 0 else { return tr("Not available") }
        return "\(Int(batteryLevel * 100))%"
    }

    private var batteryState: String {
        switch UIDevice.current.batteryState {
        case .charging: return "Sedang Mengisi Daya"
        case .full: return "Penuh"
        case .unplugged: return "Menggunakan Baterai"
        default: return "Tidak Diketahui"
        }
    }

    private var thermalState: ProcessInfo.ThermalState {
        ProcessInfo.processInfo.thermalState
    }

    private var thermalColor: Color {
        switch thermalState {
        case .nominal: return Lega.success
        case .fair: return Lega.warning
        case .serious, .critical: return Lega.danger
        @unknown default: return Lega.fgMuted
        }
    }

    private var thermalText: String {
        switch thermalState {
        case .nominal: return "Normal (Dingin)"
        case .fair: return "Sedikit Hangat"
        case .serious: return "Panas"
        case .critical: return "Sangat Panas"
        @unknown default: return "Tidak Diketahui"
        }
    }

    private var model: String {
        var system = utsname()
        uname(&system)
        return withUnsafePointer(to: &system.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
    }

    var body: some View {
        LegaScreen {
            ScrollView {
                VStack(spacing: 16) {
                    // VoltGuard-style Liquid Tank Battery Card
                    Card(elevated: true) {
                        HStack(spacing: 18) {
                            // Tank visualization
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Lega.line, lineWidth: 2)
                                    .frame(width: 58, height: 90)

                                let fraction = batteryLevel >= 0 ? CGFloat(batteryLevel) : 0.5
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(Lega.accent)
                                    .frame(width: 54, height: max(86 * fraction, 8))
                                    .padding(2)

                                Image(systemName: "bolt.fill")
                                    .font(.title2)
                                    .foregroundStyle(Lega.onAccent)
                                    .opacity(UIDevice.current.batteryState == .charging ? 0.9 : 0.3)
                                    .padding(.bottom, 32)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text(batteryState)
                                    .font(Lega.label().weight(.bold))
                                    .foregroundStyle(Lega.accent)

                                Text(batteryText)
                                    .font(Lega.display(.title))
                                    .foregroundStyle(Lega.fg)

                                Text(lowPower ? "Mode Hemat Daya Aktif" : "Daya Standar")
                                    .font(.caption)
                                    .foregroundStyle(Lega.fgMuted)
                            }
                            Spacer()
                        }
                        .padding(4)
                    }

                    // Thermal & System Status Card
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Circle()
                                    .fill(thermalColor)
                                    .frame(width: 10, height: 10)
                                Text("Kondisi Termal")
                                    .font(Lega.body(.headline))
                                Spacer()
                                Text(thermalText)
                                    .font(Lega.label().weight(.semibold))
                                    .foregroundStyle(thermalColor)
                            }

                            ProgressView(value: thermalProgress)
                                .tint(thermalColor)
                        }
                    }

                    // Device Metrics
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            line("Memori Fisik", Format.bytes(Int64(ProcessInfo.processInfo.physicalMemory)))
                            line("Foto di Galeri", "\(photos)")
                            line("Video di Galeri", "\(videos)")
                            line("Versi iOS", UIDevice.current.systemVersion)
                            line("Model Perangkat", model)
                        }
                        .foregroundStyle(Lega.fg)
                    }

                    Text("Lega tidak dapat menghapus cache atau RAM aplikasi lain secara langsung karena pembatasan sandbox iOS.")
                        .font(Lega.label())
                        .foregroundStyle(Lega.fgMuted)
                        .padding(.top, 4)
                }
                .padding(Lega.gutter)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Kesehatan Perangkat")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            storage = StorageSnapshot.read()
            let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            if status == .authorized || status == .limited {
                photos = PHAsset.fetchAssets(with: .image, options: nil).count
                videos = PHAsset.fetchAssets(with: .video, options: nil).count
            }
        }
    }

    private var thermalProgress: Double {
        switch thermalState {
        case .nominal: return 0.25
        case .fair: return 0.50
        case .serious: return 0.75
        case .critical: return 1.00
        @unknown default: return 0.25
        }
    }

    private func line(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(title).font(Lega.body())
            Spacer()
            Text(value).font(Lega.body()).foregroundStyle(Lega.fgMuted)
        }
    }
}

@MainActor
final class NetworkModel: ObservableObject {
    enum Phase: Equatable { case idle, running, done, failed(String) }

    @Published var phase = Phase.idle
    @Published var downloadMbps: Double?
    @Published var latencyMs: Int?
    @Published var connection = tr("Unknown")
    @Published var expensive = false
    @Published var constrained = false
    @Published var proxyOn = false
    @Published var vpnOn = false
    @Published var httpsOK: Bool?
    @Published var online = true

    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                guard let self else { return }
                self.online = path.status == .satisfied
                self.expensive = path.isExpensive
                self.constrained = path.isConstrained
                if path.usesInterfaceType(.wifi) { self.connection = tr("Wi-Fi") }
                else if path.usesInterfaceType(.cellular) { self.connection = tr("Cellular") }
                else if path.usesInterfaceType(.wiredEthernet) { self.connection = tr("Ethernet") }
                else { self.connection = path.status == .satisfied ? tr("Other") : tr("Offline") }
            }
        }
        monitor.start(queue: DispatchQueue(label: "lega.network"))
    }

    deinit { monitor.cancel() }

    func run() async {
        guard phase != .running else { return }
        phase = .running
        downloadMbps = nil; latencyMs = nil; httpsOK = nil
        readProxy()
        guard online else { phase = .failed(tr("No connection. Connect to Wi-Fi or cellular and try again.")); return }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 20
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: config)

        do {
            let pingStart = Date()
            _ = try await session.data(from: URL(string: "https://speed.cloudflare.com/__down?bytes=0")!)
            latencyMs = Int(Date().timeIntervalSince(pingStart) * 1000)

            let start = Date()
            let (data, _) = try await session.data(from: URL(string: "https://speed.cloudflare.com/__down?bytes=10000000")!)
            let seconds = max(Date().timeIntervalSince(start), 0.001)
            downloadMbps = Double(data.count) * 8 / seconds / 1_000_000
            httpsOK = true
            phase = .done
        } catch {
            httpsOK = false
            let nsError = error as NSError
            if nsError.code == NSURLErrorTimedOut {
                phase = .failed(tr("The test timed out. The connection is too slow or blocked."))
            } else {
                phase = .failed(tr("The test could not finish. Check your connection."))
            }
        }
    }

    private func readProxy() {
        guard let settings = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any] else { return }
        proxyOn = (settings["HTTPProxy"] != nil) || (settings["HTTPSProxy"] != nil)
        if let scoped = settings["__SCOPED__"] as? [String: Any] {
            vpnOn = scoped.keys.contains { $0.hasPrefix("utun") || $0.hasPrefix("ppp") || $0.hasPrefix("ipsec") || $0.hasPrefix("tap") || $0.hasPrefix("tun") }
        }
    }
}

struct NetworkView: View {
    @StateObject private var model = NetworkModel()

    var body: some View {
        LegaScreen {
            ScrollView {
                VStack(spacing: 16) {
                    Card {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Download speed").font(Lega.label()).foregroundStyle(Lega.fgMuted)
                            Text(model.downloadMbps.map { String(format: "%.1f Mbps", $0) } ?? "--")
                                .font(Lega.display(.largeTitle))
                            Text(model.latencyMs.map { tr("Response time \($0) ms") } ?? tr("Response time --"))
                                .font(Lega.label()).foregroundStyle(Lega.fgMuted)
                        }
                        .foregroundStyle(Lega.fg)
                    }
                    if case .failed(let reason) = model.phase {
                        Text(reason).font(Lega.label()).foregroundStyle(Lega.danger).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button {
                        Task { await model.run() }
                    } label: {
                        if model.phase == .running { ProgressView().tint(Lega.onLime) } else { Text("Run speed test") }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.phase == .running)

                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            row("Connection", model.connection)
                            row("Low Data Mode", model.constrained ? tr("On") : tr("Off"))
                            row("Metered network", model.expensive ? tr("Yes") : tr("No"))
                            row("VPN", model.vpnOn ? tr("Detected") : tr("Not detected"))
                            row("Proxy", model.proxyOn ? tr("Detected") : tr("Not detected"))
                            row("Secure web access (HTTPS)", model.httpsOK.map { $0 ? tr("Works") : tr("Failed") } ?? tr("Not tested"))
                        }
                        .foregroundStyle(Lega.fg)
                    }
                    Text("These checks describe your own connection. iOS does not let apps inspect other Wi-Fi networks, so Lega makes no safety promise.")
                        .font(Lega.label()).foregroundStyle(Lega.fgMuted)
                }
                .padding(Lega.gutter)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Network")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ title: LocalizedStringKey, _ value: String) -> some View {
        HStack {
            Text(title).font(Lega.body())
            Spacer()
            Text(value).font(Lega.body()).foregroundStyle(Lega.fgMuted)
        }
    }
}
