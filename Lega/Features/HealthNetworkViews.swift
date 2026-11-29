import SwiftUI
import Network
import Photos

struct HealthView: View {
    @State private var storage = StorageSnapshot.read()
    @State private var photos = 0
    @State private var videos = 0
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var battery: String {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        guard level >= 0 else { return tr("Not available") }
        return "\(Int(level * 100))%"
    }

    private var thermal: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: tr("Normal")
        case .fair: tr("Slightly warm")
        case .serious: tr("Hot")
        case .critical: tr("Very hot")
        @unknown default: tr("Unknown")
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
                VStack(spacing: 12) {
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Storage").font(Lega.body(.headline))
                            ProgressLine(value: storage.total > 0 ? Double(storage.used) / Double(storage.total) : 0)
                            Text("\(Format.bytes(storage.used)) used, \(Format.bytes(storage.available)) free of \(Format.bytes(storage.total))")
                                .font(Lega.label()).foregroundStyle(Lega.fgMuted)
                        }
                        .foregroundStyle(Lega.fg)
                    }
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            line("Photos", "\(photos)")
                            line("Videos", "\(videos)")
                            line("Battery", battery)
                            line("Low Power Mode", lowPower ? tr("On") : tr("Off"))
                            line("Temperature", thermal)
                            line("Memory", Format.bytes(Int64(ProcessInfo.processInfo.physicalMemory)))
                            line("iOS", UIDevice.current.systemVersion)
                            line("Model", model)
                        }
                        .foregroundStyle(Lega.fg)
                    }
                    Text("Lega cannot clear other apps' caches or memory. iOS does not allow it.")
                        .font(Lega.label()).foregroundStyle(Lega.fgMuted)
                }
                .padding(Lega.gutter)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Device health")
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
