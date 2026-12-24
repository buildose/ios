import Foundation

final class AccountRepository: Sendable {
    private let client: GraphQLClient

    init(client: GraphQLClient) {
        self.client = client
    }

    func fetchProfile() async throws -> AccountProfile? {
        let data = try await client.execute(query: GraphQLQueries.getMe)
        guard let me = data.dict("me") else { return nil }
        let builder = me.dict("builderProfile")
        let dealer = me.dict("workingDealer")
        let location = [dealer?.str("city"), dealer?.str("state")]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")

        return AccountProfile(
            id: me.str("id") ?? UUID().uuidString,
            displayName: me.str("fullName") ?? me.str("emailAddress") ?? "Buildose User",
            email: me.str("emailAddress") ?? "",
            phone: me.str("phoneNumber"),
            roles: me.strArray("roles"),
            companyName: builder?.str("companyName") ?? me.dict("workingBrand")?.str("name") ?? dealer?.str("name"),
            designation: builder?.str("profession"),
            location: location.isEmpty ? nil : location,
            verificationStatus: builder?.str("verificationStatus")
        )
    }
}
