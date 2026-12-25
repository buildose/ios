import SwiftUI

enum AppTab: Hashable {
    case home
    case catalog
    case projects
    case orders
    case account
}

@main
struct BuildoseApp: App {
    @State private var env = AppEnvironment()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        BuildoseImagePipeline.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(env)
                .onOpenURL { url in
                    _ = env.auth.handleRedirectURL(url)
                }
                .task {
                    await env.bootstrap()
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background {
                        env.biometrics.lockIfEnabled()
                    }
                }
                .overlay {
                    if env.biometrics.isLocked {
                        BiometricLockOverlay(biometricName: env.biometrics.biometricName) {
                            Task { _ = await env.biometrics.unlock() }
                        }
                    }
                }
        }
    }
}

struct RootTabView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var selectedTab: AppTab = .home
    @State private var catalogCategoryFilter: CatalogCategory?
    @State private var catalogBrandFilter: BrandSummary?

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(
                onSelectCategory: { category in
                    catalogCategoryFilter = category
                    catalogBrandFilter = nil
                    selectedTab = .catalog
                },
                onSelectBrand: { brand in
                    catalogBrandFilter = brand
                    catalogCategoryFilter = nil
                    selectedTab = .catalog
                },
                onExploreCatalog: {
                    selectedTab = .catalog
                }
            )
            .tabItem {
                Label("Home", systemImage: "house.fill")
            }
            .tag(AppTab.home)

            CatalogView(
                externalCategory: $catalogCategoryFilter,
                externalBrand: $catalogBrandFilter
            )
            .tabItem {
                Label("Catalog", systemImage: "square.grid.2x2.fill")
            }
            .tag(AppTab.catalog)

            ProjectsView()
                .tabItem {
                    Label("Projects", systemImage: "folder.fill")
                }
                .tag(AppTab.projects)

            ProcurementHubView()
                .tabItem {
                    Label("Orders", systemImage: "doc.text.fill")
                }
                .tag(AppTab.orders)

            AccountView()
                .tabItem {
                    Label("Account", systemImage: "person.crop.circle.fill")
                }
                .tag(AppTab.account)
        }
        .tint(BuildoseColor.signalOrange)
    }
}

#if DEBUG
#Preview("Root TabView") {
    RootTabView()
        .environment(PreviewFixtures.makeEnvironment())
}
#endif
