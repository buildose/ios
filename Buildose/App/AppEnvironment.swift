import Foundation
import Observation

@Observable
@MainActor
final class AppEnvironment {
    let auth: AuthSession
    let biometrics: BiometricLockManager
    let catalogRepository: CatalogRepository
    let projectsRepository: ProjectsRepository
    let procurementRepository: ProcurementRepository
    let accountRepository: AccountRepository

    /// Shared UI State
    var selectedLocation: String {
        didSet { UserDefaults.standard.set(selectedLocation, forKey: "buildose.selectedLocation") }
    }

    var savedProductIds: Set<String> {
        didSet { UserDefaults.standard.set(Array(savedProductIds), forKey: "buildose.savedProductIds") }
    }

    var compareProducts: [ProductItem] = []
    var profile: AccountProfile?
    var cachedProjects: [ProjectSummary] = []

    init() {
        let auth = AuthSession()
        self.auth = auth
        self.biometrics = BiometricLockManager()

        let client = GraphQLClient(
            accessTokenProvider: { await auth.validAccessToken() },
            refreshTokenHandler: { await auth.refreshTokens()?.accessToken }
        )
        self.catalogRepository = CatalogRepository(client: client)
        self.projectsRepository = ProjectsRepository(client: client)
        self.procurementRepository = ProcurementRepository(client: client)
        self.accountRepository = AccountRepository(client: client)

        self.selectedLocation = UserDefaults.standard.string(forKey: "buildose.selectedLocation") ?? "Bengaluru · 560001"
        let saved = UserDefaults.standard.stringArray(forKey: "buildose.savedProductIds") ?? []
        self.savedProductIds = Set(saved)
    }

    func bootstrap() async {
        await auth.restore()
        if auth.isAuthenticated {
            await refreshAccountContext()
        }
    }

    func refreshAccountContext() async {
        guard auth.isAuthenticated else {
            profile = nil
            cachedProjects = []
            return
        }
        async let fetchedProfile = try? accountRepository.fetchProfile()
        async let fetchedProjects = try? projectsRepository.fetchProjects()
        async let fetchedFavorites = try? catalogRepository.fetchFavoriteProductIds()
        let (p, projects, favorites) = await (fetchedProfile, fetchedProjects, fetchedFavorites)
        self.profile = p
        if let projects { self.cachedProjects = projects }
        if let favorites { self.savedProductIds = favorites }
    }

    func toggleSaved(productId: String) async {
        let wasSaved = savedProductIds.contains(productId)
        if wasSaved {
            savedProductIds.remove(productId)
        } else {
            savedProductIds.insert(productId)
        }
        BuildoseHaptics.selection()

        if auth.isAuthenticated {
            do {
                let serverFavorited = try await catalogRepository.toggleFavorite(productId: productId)
                if serverFavorited {
                    savedProductIds.insert(productId)
                } else {
                    savedProductIds.remove(productId)
                }
            } catch {
                if wasSaved { savedProductIds.insert(productId) } else { savedProductIds.remove(productId) }
            }
        }
    }

    func toggleCompare(product: ProductItem) {
        if let idx = compareProducts.firstIndex(where: { $0.id == product.id }) {
            compareProducts.remove(at: idx)
        } else if compareProducts.count < 3 {
            compareProducts.append(product)
        }
        BuildoseHaptics.selection()
    }

    func clearCompare() {
        compareProducts.removeAll()
    }
}
