import SwiftUI

enum AppTab: Hashable, CaseIterable, Identifiable {
    case home
    case catalog
    case boards
    case projects
    case orders
    case account

    var id: Self { self }

    var label: String {
        switch self {
        case .home: return "Home"
        case .catalog: return "Catalog"
        case .boards: return "Boards"
        case .projects: return "Projects"
        case .orders: return "Orders"
        case .account: return "Account"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .catalog: return "square.grid.2x2.fill"
        case .boards: return "rectangle.stack.fill"
        case .projects: return "folder.fill"
        case .orders: return "doc.text.fill"
        case .account: return "person.crop.circle.fill"
        }
    }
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
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selectedTab: AppTab = .home
    @State private var sidebarSelection: AppTab? = .home
    @State private var catalogCategoryFilter: CatalogCategory?
    @State private var catalogBrandFilter: BrandSummary?

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                iPadSidebarLayout
            } else {
                iPhoneTabLayout
            }
        }
        .tint(BuildoseColor.signalOrange)
    }

    private var iPadSidebarLayout: some View {
        NavigationSplitView {
            List(AppTab.allCases, selection: $sidebarSelection) { tab in
                Label(tab.label, systemImage: tab.systemImage)
                    .tag(tab)
            }
            .navigationTitle("Buildose")
            .listStyle(.sidebar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    BuildoseWordmark(height: 18)
                }
            }
        } detail: {
            switch sidebarSelection ?? .home {
            case .home:
                HomeView(
                    onSelectCategory: { category in
                        catalogCategoryFilter = category
                        catalogBrandFilter = nil
                        sidebarSelection = .catalog
                    },
                    onSelectBrand: { brand in
                        catalogBrandFilter = brand
                        catalogCategoryFilter = nil
                        sidebarSelection = .catalog
                    },
                    onExploreCatalog: {
                        sidebarSelection = .catalog
                    }
                )
            case .catalog:
                CatalogView(
                    externalCategory: $catalogCategoryFilter,
                    externalBrand: $catalogBrandFilter
                )
            case .boards:
                NavigationStack {
                    IdeaBoardsView()
                }
            case .projects:
                ProjectsView()
            case .orders:
                ProcurementHubView()
            case .account:
                AccountView()
            }
        }
    }

    private var iPhoneTabLayout: some View {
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
    }
}

#if DEBUG
#Preview("Root TabView") {
    RootTabView()
        .environment(PreviewFixtures.makeEnvironment())
}
#endif
