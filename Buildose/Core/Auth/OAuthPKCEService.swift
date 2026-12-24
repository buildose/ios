import AppAuth
import CryptoKit
import Foundation
import Observation
#if canImport(UIKit)
import UIKit
#endif

struct PKCEPair: Sendable {
    let verifier: String
    let challenge: String

    static func generate() -> PKCEPair {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let verifier = Data(bytes).base64URLEncodedString()
        let digest = SHA256.hash(data: Data(verifier.utf8))
        let challenge = Data(digest).base64URLEncodedString()
        return PKCEPair(verifier: verifier, challenge: challenge)
    }
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

/// Doorkeeper OAuth 2.1 session powered by AppAuth-iOS (Authorization Code + S256 PKCE)
/// with hardware-backed Keychain token persistence.
@Observable
@MainActor
final class AuthSession: NSObject {
    enum State: Equatable {
        case unknown
        case unauthenticated
        case authenticated
        case error(String)
    }

    private(set) var state: State = .unknown
    private(set) var isBusy: Bool = false

    private let config: AppConfig
    private let tokenStore: TokenStoring
    private let serviceConfig: OIDServiceConfiguration
    private var currentAuthorizationFlow: OIDExternalUserAgentSession?
    private var refreshTask: Task<StoredTokens?, Never>?

    static let scopes: [String] = [
        "openid",
        "profile",
        "catalog:read",
        "projects:read",
        "projects:write",
        "rfqs:read",
        "rfqs:write",
        "products:read",
        "orders:read",
        "dealers:read",
        "wishlists:read",
        "wishlists:write",
    ]

    init(
        config: AppConfig = .current,
        tokenStore: TokenStoring = KeychainTokenStore()
    ) {
        self.config = config
        self.tokenStore = tokenStore
        self.serviceConfig = OIDServiceConfiguration(
            authorizationEndpoint: config.oauthAuthorizeURL,
            tokenEndpoint: config.oauthTokenURL
        )
        super.init()
    }

    var isAuthenticated: Bool {
        if case .authenticated = state { return true }
        return false
    }

    func restore() async {
        if let tokens = await tokenStore.load() {
            if !tokens.isExpired {
                state = .authenticated
            } else if await refreshTokens() != nil {
                state = .authenticated
            } else {
                state = .unauthenticated
            }
        } else {
            state = .unauthenticated
        }
    }

    func validAccessToken() async -> String? {
        guard let tokens = await tokenStore.load() else { return nil }
        if !tokens.isExpired {
            return tokens.accessToken
        }
        return await refreshTokens()?.accessToken
    }

    func handleRedirectURL(_ url: URL) -> Bool {
        guard let flow = currentAuthorizationFlow else { return false }
        if flow.resumeExternalUserAgentFlow(with: url) {
            currentAuthorizationFlow = nil
            return true
        }
        return false
    }

    func signIn() async {
        guard let redirectURL = URL(string: config.oauthRedirectURI) else {
            state = .error("Invalid OAuth redirect URI.")
            return
        }

        isBusy = true
        defer { isBusy = false }

        let request = OIDAuthorizationRequest(
            configuration: serviceConfig,
            clientId: config.oauthClientID,
            clientSecret: nil,
            scopes: Self.scopes,
            redirectURL: redirectURL,
            responseType: OIDResponseTypeCode,
            additionalParameters: nil
        )

        #if canImport(UIKit)
        guard let presentingVC = Self.topViewController() else {
            state = .error("Unable to present sign-in screen.")
            return
        }

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            self.currentAuthorizationFlow = OIDAuthState.authState(
                byPresenting: request,
                presenting: presentingVC
            ) { [weak self] authState, error in
                Task { @MainActor [weak self] in
                    guard let self else {
                        continuation.resume()
                        return
                    }
                    self.currentAuthorizationFlow = nil
                    if let error {
                        let nsError = error as NSError
                        if nsError.domain == OIDGeneralErrorDomain && nsError.code == OIDErrorCode.userCanceledAuthorizationFlow.rawValue {
                            self.state = .unauthenticated
                        } else {
                            self.state = .error(error.localizedDescription)
                            BuildoseHaptics.notification(.error)
                        }
                        continuation.resume()
                        return
                    }
                    guard let tokenResponse = authState?.lastTokenResponse,
                          let accessToken = tokenResponse.accessToken else {
                        self.state = .error("Missing access token from server.")
                        continuation.resume()
                        return
                    }
                    let expiresAt = tokenResponse.accessTokenExpirationDate ?? Date().addingTimeInterval(7200)
                    let stored = StoredTokens(
                        accessToken: accessToken,
                        refreshToken: tokenResponse.refreshToken ?? "",
                        expiresAt: expiresAt
                    )
                    do {
                        try await self.tokenStore.save(stored)
                        self.state = .authenticated
                        BuildoseHaptics.notification(.success)
                    } catch {
                        self.state = .error(error.localizedDescription)
                    }
                    continuation.resume()
                }
            }
        }
        #else
        state = .error("Interactive sign-in requires UIKit.")
        #endif
    }

    func refreshTokens() async -> StoredTokens? {
        if let existing = refreshTask {
            return await existing.value
        }
        let task = Task<StoredTokens?, Never> { [weak self] in
            guard let self else { return nil }
            guard let current = await self.tokenStore.load(), !current.refreshToken.isEmpty else {
                await self.tokenStore.clear()
                await MainActor.run { self.state = .unauthenticated }
                return nil
            }
            let tokenRequest = OIDTokenRequest(
                configuration: self.serviceConfig,
                grantType: OIDGrantTypeRefreshToken,
                authorizationCode: nil,
                redirectURL: nil,
                clientID: self.config.oauthClientID,
                clientSecret: nil,
                scope: nil,
                refreshToken: current.refreshToken,
                codeVerifier: nil,
                additionalParameters: nil
            )
            return await withCheckedContinuation { continuation in
                OIDAuthorizationService.perform(tokenRequest) { [weak self] response, error in
                    Task { [weak self] in
                        guard let self else {
                            continuation.resume(returning: nil)
                            return
                        }
                        guard error == nil, let accessToken = response?.accessToken else {
                            await self.tokenStore.clear()
                            await MainActor.run { self.state = .unauthenticated }
                            continuation.resume(returning: nil)
                            return
                        }
                        let fresh = StoredTokens(
                            accessToken: accessToken,
                            refreshToken: response?.refreshToken ?? current.refreshToken,
                            expiresAt: response?.accessTokenExpirationDate ?? Date().addingTimeInterval(7200)
                        )
                        try? await self.tokenStore.save(fresh)
                        await MainActor.run { self.state = .authenticated }
                        continuation.resume(returning: fresh)
                    }
                }
            }
        }
        refreshTask = task
        let result = await task.value
        refreshTask = nil
        return result
    }

    func signOut() async {
        await tokenStore.clear()
        state = .unauthenticated
        BuildoseHaptics.impact(.light)
    }

    #if canImport(UIKit)
    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let activeScene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        let root = activeScene?.keyWindow?.rootViewController ?? activeScene?.windows.first?.rootViewController
        var current = root
        while let presented = current?.presentedViewController {
            current = presented
        }
        return current
    }
    #endif
}
