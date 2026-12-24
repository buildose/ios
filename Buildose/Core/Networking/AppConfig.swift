import Foundation

struct AppConfig: Sendable {
    let graphQLEndpoint: URL
    let oauthAuthorizeURL: URL
    let oauthTokenURL: URL
    let oauthRedirectURI: String
    let oauthRedirectScheme: String
    let oauthClientID: String

    static let current: AppConfig = {
        let dict = Bundle.main.object(forInfoDictionaryKey: "BuildoseConfig") as? [String: String] ?? [:]
        let graphql = URL(string: dict["GraphQLEndpoint"] ?? "https://buildose.com/graphql")!
        let authURL = URL(string: dict["OAuthAuthorizeURL"] ?? "https://buildose.com/oauth/authorize")!
        let tokenURL = URL(string: dict["OAuthTokenURL"] ?? "https://buildose.com/oauth/token")!
        let redirect = dict["OAuthRedirectURI"] ?? "com.buildose.ios://oauth2redirect"
        let scheme = URL(string: redirect)?.scheme ?? "com.buildose.ios"
        let clientID = dict["OAuthClientID"] ?? "FFdg1uFgio0sWKy4t7YRriWawr0_-FLjUjY9To341fM"

        return AppConfig(
            graphQLEndpoint: graphql,
            oauthAuthorizeURL: authURL,
            oauthTokenURL: tokenURL,
            oauthRedirectURI: redirect,
            oauthRedirectScheme: scheme,
            oauthClientID: clientID
        )
    }()
}
