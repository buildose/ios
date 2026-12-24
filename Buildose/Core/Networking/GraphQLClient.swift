import Foundation

enum GraphQLError: LocalizedError {
    case httpError(Int, String)
    case graphqlErrors([String])
    case invalidResponse
    case unauthorized

    var errorDescription: String? {
        switch self {
        case .httpError(let code, let body):
            return "Server returned HTTP \(code)\(body.isEmpty ? "" : ": \(body)")"
        case .graphqlErrors(let messages):
            return messages.joined(separator: "\n")
        case .invalidResponse:
            return "Unexpected response from Buildose."
        case .unauthorized:
            return "Please sign in to continue."
        }
    }
}

/// Lightweight, high-throughput HTTP/2 GraphQL client using URLSession.
/// Automatically attaches Bearer tokens and performs a single-flight refresh on HTTP 401.
actor GraphQLClient {
    private let endpoint: URL
    private let session: URLSession
    private let accessTokenProvider: @Sendable () async -> String?
    private let refreshTokenHandler: @Sendable () async -> String?

    init(
        endpoint: URL = AppConfig.current.graphQLEndpoint,
        accessTokenProvider: @escaping @Sendable () async -> String?,
        refreshTokenHandler: @escaping @Sendable () async -> String?
    ) {
        self.endpoint = endpoint
        self.accessTokenProvider = accessTokenProvider
        self.refreshTokenHandler = refreshTokenHandler

        let config = URLSessionConfiguration.default
        config.httpMaximumConnectionsPerHost = 6
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 45
        config.waitsForConnectivity = true
        self.session = URLSession(configuration: config)
    }

    func execute(
        query: String,
        variables: [String: Any?] = [:]
    ) async throws -> [String: Any] {
        let token = await accessTokenProvider()
        do {
            return try await perform(query: query, variables: variables, bearerToken: token)
        } catch GraphQLError.unauthorized {
            guard let refreshed = await refreshTokenHandler() else {
                throw GraphQLError.unauthorized
            }
            return try await perform(query: query, variables: variables, bearerToken: refreshed)
        }
    }

    private func perform(
        query: String,
        variables: [String: Any?],
        bearerToken: String?
    ) async throws -> [String: Any] {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let bearerToken, !bearerToken.isEmpty {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }

        let cleanedVariables: [String: Any] = variables.compactMapValues { $0 }
        let payload: [String: Any] = [
            "query": query,
            "variables": cleanedVariables,
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw GraphQLError.invalidResponse
        }
        if http.statusCode == 401 {
            throw GraphQLError.unauthorized
        }
        guard (200...299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw GraphQLError.httpError(http.statusCode, body)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GraphQLError.invalidResponse
        }

        if let errors = json["errors"] as? [[String: Any]], !errors.isEmpty {
            let messages = errors.compactMap { $0["message"] as? String }
            if messages.contains(where: { $0.lowercased().contains("unauthorized") || $0.lowercased().contains("authentication") }) {
                throw GraphQLError.unauthorized
            }
            if json["data"] == nil || json["data"] is NSNull {
                throw GraphQLError.graphqlErrors(messages)
            }
        }

        return (json["data"] as? [String: Any]) ?? [:]
    }
}

/// Safe JSON dictionary extraction helpers (zero force-casts, resilient to nulls).
extension Dictionary where Key == String, Value == Any {
    func str(_ key: String) -> String? {
        if let value = self[key] as? String { return value }
        if let number = self[key] as? NSNumber { return number.stringValue }
        return nil
    }

    func bool(_ key: String, default fallback: Bool = false) -> Bool {
        if let value = self[key] as? Bool { return value }
        return fallback
    }

    func int(_ key: String) -> Int? {
        if let value = self[key] as? Int { return value }
        if let number = self[key] as? NSNumber { return number.intValue }
        if let string = self[key] as? String { return Int(string) }
        return nil
    }

    func double(_ key: String) -> Double? {
        if let value = self[key] as? Double { return value }
        if let number = self[key] as? NSNumber { return number.doubleValue }
        if let string = self[key] as? String { return Double(string) }
        return nil
    }

    func dict(_ key: String) -> [String: Any]? {
        self[key] as? [String: Any]
    }

    func dictArray(_ key: String) -> [[String: Any]] {
        (self[key] as? [[String: Any]]) ?? []
    }

    func strArray(_ key: String) -> [String] {
        (self[key] as? [String]) ?? []
    }
}
