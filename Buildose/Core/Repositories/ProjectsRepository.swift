import Foundation

final class ProjectsRepository: Sendable {
    private let client: GraphQLClient

    init(client: GraphQLClient) {
        self.client = client
    }

    func fetchProjects(status: String? = nil) async throws -> [ProjectSummary] {
        let data = try await client.execute(
            query: GraphQLQueries.getProjects,
            variables: ["status": status]
        )
        return data.dictArray("projects").map(Self.parseProjectSummary)
    }

    func fetchProjectDetail(id: String) async throws -> ProjectDetailData? {
        let data = try await client.execute(
            query: GraphQLQueries.getProjectDetail,
            variables: ["id": id]
        )
        guard let raw = data.dict("project") else { return nil }
        let summary = Self.parseProjectSummary(raw)

        let spaces = raw.dictArray("projectSpaces").map { s in
            let docs = s.dictArray("documents").map { d in
                ProductAttachment(
                    id: d.str("id") ?? UUID().uuidString,
                    name: d.str("name") ?? "Drawing",
                    contentType: d.str("contentType") ?? "application/pdf",
                    byteSize: d.int("byteSize") ?? 0,
                    url: d.str("url") ?? "",
                    previewUrl: d.str("thumbnailUrl")
                )
            }
            let unit = s.str("unit") ?? "sq.ft"
            let areaValue = s.str("area") ?? "—"
            return ProjectSpaceItem(
                id: s.str("id") ?? UUID().uuidString,
                name: s.str("name") ?? "Space",
                floor: s.str("floor") ?? "—",
                area: "\(areaValue) \(unit)",
                documents: docs
            )
        }

        let skus = raw.dictArray("projectSkus").map { item -> ProjectBoqSku in
            let sku = item.dict("productSku")
            let product = sku?.dict("product")
            let brand = product?.dict("brand")
            let space = item.dict("projectSpace")
            let imageUrl = product?.dictArray("images").first?.str("thumbnailUrl")
            let unitPrice = sku?.double("basePrice") ?? item.double("estimatedUnitCost")
            return ProjectBoqSku(
                id: item.str("id") ?? UUID().uuidString,
                productName: product?.str("name") ?? "Material",
                skuCode: sku?.str("skuCode") ?? "",
                brandName: brand?.str("name") ?? "",
                quantity: item.str("quantity") ?? "1",
                unit: sku?.str("unitOfMeasure") ?? "unit",
                status: item.str("status") ?? "planned",
                productSkuId: sku?.str("id") ?? "",
                unitPrice: unitPrice,
                imageUrl: imageUrl,
                notes: item.str("note"),
                spaceId: space?.str("id"),
                spaceName: space?.str("name")
            )
        }

        let rfqs = raw.dictArray("rfqs").map { r -> RfqSummary in
            let quoteRequests = r.dictArray("quoteRequests")
            let quotedCount = quoteRequests.filter { $0.dict("quoteResponse") != nil }.count
            return RfqSummary(
                id: r.str("id") ?? UUID().uuidString,
                title: r.str("message") ?? "RFQ #\(r.str("id") ?? "")",
                projectId: summary.id,
                projectName: summary.name,
                status: r.str("status") ?? "open",
                lineCount: r.dictArray("rfqLines").count,
                quotedDealers: quotedCount,
                invitedDealers: quoteRequests.count,
                closesAtLabel: BuildoseFormatters.isoDateLabel(r.str("requiredBy"))
            )
        }

        let orders = raw.dictArray("orders").map { o -> OrderSummary in
            let address = o.dict("shippingAddress")
            let firstFulfillment = o.dictArray("orderFulfillments").first
            let dealerName = firstFulfillment?.dict("dealer")?.str("name") ?? "Assigned Dealer"
            let rawTotal = o.str("total") ?? ""
            return OrderSummary(
                id: o.str("id") ?? UUID().uuidString,
                orderNumber: o.str("orderNumber") ?? o.str("id") ?? "PO",
                projectId: summary.id,
                projectName: summary.name,
                dealerName: dealerName,
                status: o.str("status") ?? "pending",
                paymentStatus: o.str("paymentStatus") ?? "unpaid",
                paymentMethod: o.str("paymentMethod") ?? "bank_transfer",
                totalAmount: BuildoseFormatters.currencyAmount(currency: "INR", amount: rawTotal),
                expectedDelivery: BuildoseFormatters.isoDateLabel(firstFulfillment?.str("expectedDeliveryDate")),
                shippingCity: address?.str("city") ?? "—",
                itemCount: o.dictArray("orderItems").count
            )
        }

        return ProjectDetailData(summary: summary, spaces: spaces, skus: skus, rfqs: rfqs, orders: orders)
    }

    func updateProjectSku(id: String, quantity: Double, note: String? = nil) async throws {
        var input: [String: Any] = ["id": id, "quantity": quantity]
        if let note { input["note"] = note }
        let data = try await client.execute(
            query: GraphQLQueries.updateProjectSku,
            variables: ["input": input]
        )
        guard let payload = data.dict("updateProjectSku"), payload.bool("success", default: false) else {
            let errors = data.dict("updateProjectSku")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Failed to update quantity."] : errors)
        }
    }

    func removeProjectSku(id: String) async throws {
        let data = try await client.execute(
            query: GraphQLQueries.removeProjectSku,
            variables: ["input": ["id": id]]
        )
        guard let payload = data.dict("removeProjectSku"), payload.bool("success", default: false) else {
            let errors = data.dict("removeProjectSku")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Failed to remove BOQ item."] : errors)
        }
    }

    func createProjectSpace(
        projectId: String,
        name: String,
        floor: String? = nil,
        area: String? = nil,
        unit: String? = "sq.ft",
        description: String? = nil
    ) async throws -> ProjectSpaceItem {
        var input: [String: Any] = ["projectId": projectId, "name": name]
        if let floor, !floor.isEmpty { input["floor"] = floor }
        if let area, !area.isEmpty { input["area"] = area }
        if let unit, !unit.isEmpty { input["unit"] = unit }
        if let description, !description.isEmpty { input["description"] = description }
        let data = try await client.execute(
            query: GraphQLQueries.createProjectSpace,
            variables: ["input": input]
        )
        guard let payload = data.dict("createProjectSpace"),
              payload.bool("success", default: false),
              let s = payload.dict("projectSpace") else {
            let errors = data.dict("createProjectSpace")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Failed to create space."] : errors)
        }
        let unitStr = s.str("unit") ?? "sq.ft"
        let areaValue = s.str("area") ?? "—"
        return ProjectSpaceItem(
            id: s.str("id") ?? UUID().uuidString,
            name: s.str("name") ?? name,
            floor: s.str("floor") ?? "—",
            area: "\(areaValue) \(unitStr)",
            documents: []
        )
    }

    private static func parseProjectSummary(_ raw: [String: Any]) -> ProjectSummary {
        let addresses = raw.dictArray("projectAddresses")
        let defaultAddr = addresses.first(where: { $0.bool("isDefault") }) ?? addresses.first
        let skus = raw.dictArray("projectSkus")
        let thumbs = skus.compactMap {
            $0.dict("productSku")?.dict("product")?.dictArray("images").first?.str("thumbnailUrl")
        }
        let checkoutTotal = raw.str("checkoutTotal")
        return ProjectSummary(
            id: raw.str("id") ?? UUID().uuidString,
            name: raw.str("name") ?? "Project",
            description: raw.str("description"),
            status: raw.str("status") ?? "active",
            projectType: raw.str("projectType"),
            coverImageUrl: raw.str("coverImageUrl"),
            organizationName: raw.dict("organization")?.str("name"),
            city: defaultAddr?.str("city"),
            state: defaultAddr?.str("state"),
            postalCode: defaultAddr?.str("postalCode"),
            spaceCount: raw.dictArray("projectSpaces").count,
            skuCount: skus.count,
            rfqCount: raw.dictArray("rfqs").count,
            estimatedTotal: checkoutTotal.map { BuildoseFormatters.currencyAmount(currency: "INR", amount: $0) },
            thumbnailUrls: Array(thumbs.prefix(4))
        )
    }
}
