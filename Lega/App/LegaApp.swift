import SwiftUI

@main
struct LegaApp: App {
    @StateObject private var scan = ScanStore()
    @StateObject private var sensitive = SensitiveStore.shared
    @AppStorage("lega.theme") private var selectedTheme: String = LegaTheme.system.rawValue

    private var activeColorScheme: ColorScheme? {
        LegaTheme(rawValue: selectedTheme)?.colorScheme
    }

    init() {
        let appearance = UITabBarAppearance()
        appearance.configureWithTransparentBackground()
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(scan)
                .environmentObject(sensitive)
                .preferredColorScheme(activeColorScheme)
        }
    }
}

enum AppTab: Hashable, CaseIterable {
    case home, sweep, organize, tools, vault

    var title: String {
        switch self {
        case .home: "Home"
        case .sweep: "Sweep"
        case .organize: "Organize"
        case .tools: "Tools"
        case .vault: "Vault"
        }
    }

    var symbol: String {
        switch self {
        case .home: "circle.dotted"
        case .sweep: "wind"
        case .organize: "square.grid.2x2"
        case .tools: "wrench.and.screwdriver"
        case .vault: "lock"
        }
    }
}

struct RootTabView: View {
    @State private var tab = AppTab.home

    var body: some View {
        TabView(selection: $tab) {
            HomeView(tab: $tab)
                .tabItem { Label("Home", systemImage: "circle.dotted") }
                .tag(AppTab.home)
            SweepView()
                .tabItem { Label("Sweep", systemImage: "wind") }
                .tag(AppTab.sweep)
            OrganizeView()
                .tabItem { Label("Organize", systemImage: "square.grid.2x2") }
                .tag(AppTab.organize)
            ToolsView()
                .tabItem { Label("Tools", systemImage: "wrench.and.screwdriver") }
                .tag(AppTab.tools)
            VaultView()
                .tabItem { Label("Vault", systemImage: "lock") }
                .tag(AppTab.vault)
        }
        .tint(Lega.accent)
    }
}
