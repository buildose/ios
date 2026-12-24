import Foundation

final class ProcurementRepository: Sendable {
    private let client: GraphQLClient

    init(client: GraphQLClient) {
        self.client = client
    }

    func fetchRfqs(projectId: String, status: String? = nil) async throws -> [RfqSummary] {
        let data = try await client.execute(
            query: GraphQLQueries.getRfqs,
            variables: ["projectId": projectId, "status": status]
        )
        return data.dictArray("rfqs").map(Self.parseRfq)
    }

    func fetchRfqDetail(id: String) async throws -> RfqSummary? {
        let data = try await client.execute(
            query: GraphQLQueries.getRfqDetail,
            variables: ["id": id]
        )
        guard let raw = data.dict("rfq") else { return nil }
        return Self.parseRfq(raw)
    }

    func createRfq(projectId: String, message: String, requiredBy: String? = nil) async throws -> String {
        var input: [String: Any] = ["projectId": projectId, "message": message]
        if let requiredBy, !requiredBy.isEmpty { input["requiredBy"] = requiredBy }
        let data = try await client.execute(
            query: GraphQLQueries.createRfq,
            variables: ["input": input]
        )
        guard let payload = data.dict("createRfq"), payload.bool("success", default: false),
              let rfqId = payload.dict("rfq")?.str("id") else {
            let errors = data.dict("createRfq")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Could not create RFQ."] : errors)
        }
        return rfqId
    }

    func fetchOrders(projectId: String? = nil, status: String? = nil) async throws -> [OrderSummary] {
        let data = try await client.execute(
            query: GraphQLQueries.getOrders,
            variables: ["projectId": projectId, "status": status]
        )
        return data.dictArray("orders").map { Self.parseOrder($0) }
    }

    func fetchOrderDetail(id: String) async throws -> OrderSummary? {
        let data = try await client.execute(
            query: GraphQLQueries.getOrderDetail,
            variables: ["id": id]
        )
        guard let raw = data.dict("order") else { return nil }
        return Self.parseOrder(raw)
    }

    func approveOrder(id: String) async throws {
        let data = try await client.execute(
            query: GraphQLQueries.approveOrder,
            variables: ["input": ["id": id]]
        )
        guard let payload = data.dict("approveOrder"), payload.bool("success", default: false) else {
            let errors = data.dict("approveOrder")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Failed to approve order."] : errors)
        }
    }

    func cancelOrder(id: String, reason: String? = nil) async throws {
        var input: [String: Any] = ["id": id]
        if let reason, !reason.isEmpty { input["reason"] = reason }
        let data = try await client.execute(
            query: GraphQLQueries.cancelOrder,
            variables: ["input": input]
        )
        guard let payload = data.dict("cancelOrder"), payload.bool("success", default: false) else {
            let errors = data.dict("cancelOrder")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Failed to cancel order."] : errors)
        }
    }

    private static func parseRfq(_ raw: [String: Any]) -> RfqSummary {
        let project = raw.dict("project")
        let linesRaw = raw.dictArray("rfqLines")
        let lines = linesRaw.map { line -> RfqLineSummary in
            let sku = line.dict("productSku")
            let product = sku?.dict("product")
            return RfqLineSummary(
                id: line.str("id") ?? UUID().uuidString,
                productName: product?.str("name") ?? "Material",
                skuCode: sku?.str("skuCode") ?? "",
                quantity: line.str("quantity") ?? "1",
                unit: sku?.str("unitOfMeasure") ?? "unit",
                notes: line.str("note")
            )
        }
        let thumbs = linesRaw.compactMap {
            $0.dict("productSku")?.dict("product")?.dictArray("images").first?.str("thumbnailUrl")
        }

        let quoteRequests = raw.dictArray("quoteRequests")
        let quotes = quoteRequests.compactMap { qr -> DealerQuoteSummary? in
            guard let response = qr.dict("quoteResponse") else { return nil }
            let dealer = qr.dict("dealer")
            let qrLines = response.dictArray("quoteResponseLines")
            let subtotal = qrLines.reduce(0.0) { acc, line in
                let unit = line.double("unitPrice") ?? 0
                let qty = line.dict("rfqLine")?.double("quantity") ?? 1
                return acc + unit * qty
            }
            let freight = response.double("freightAmount") ?? 0
            let totalFormatted = BuildoseFormatters.currencyAmount(currency: "INR", amount: String(format: "%.0f", subtotal + freight))
            return DealerQuoteSummary(
                id: response.str("id") ?? UUID().uuidString,
                dealerName: dealer?.str("name") ?? "Dealer",
                city: dealer?.str("city") ?? "",
                totalAmount: totalFormatted,
                deliveryDays: qrLines.compactMap { $0.int("deliveryDays") }.max(),
                freightType: response.str("freightType"),
                paymentTerms: response.str("payoutTerms"),
                deliveryTerms: qrLines.first?.str("deliveryTerms"),
                status: response.str("status") ?? "submitted",
                validUntil: BuildoseFormatters.isoDateLabel(response.str("validUntil"))
            )
        }

        let awardedDealer = raw.dict("award")?.dictArray("awardLines").first?.dict("dealer")?.str("name")
        return RfqSummary(
            id: raw.str("id") ?? UUID().uuidString,
            title: raw.str("message") ?? "RFQ #\(raw.str("id") ?? "")",
            description: raw.str("message"),
            projectId: project?.str("id") ?? "",
            projectName: project?.str("name") ?? "Project",
            status: raw.str("status") ?? "open",
            lineCount: lines.count,
            quotedDealers: quotes.count,
            invitedDealers: quoteRequests.count,
            closesAtLabel: BuildoseFormatters.isoDateLabel(raw.str("requiredBy")),
            bestQuoteAmount: quotes.first?.totalAmount,
            awardedDealerName: awardedDealer,
            lines: lines,
            quotes: quotes,
            thumbnailUrls: Array(thumbs.prefix(4))
        )
    }

    private static func parseOrder(_ raw: [String: Any]) -> OrderSummary {
        let project = raw.dict("project")
        let addr = raw.dict("shippingAddress")
        let fulfillmentsRaw = raw.dictArray("orderFulfillments")
        let fulfillments = fulfillmentsRaw.map { f in
            OrderFulfillmentSummary(
                id: f.str("id") ?? UUID().uuidString,
                dealerName: f.dict("dealer")?.str("name") ?? "Dealer",
                status: f.str("status") ?? "pending",
                vehicleType: f.str("vehicleType"),
                vehicleNumber: f.str("consignmentNumber"),
                driverName: f.str("courierName"),
                trackingNumber: f.str("trackingNumber"),
                notes: f.str("dispatchNote")
            )
        }
        let itemsRaw = raw.dictArray("orderItems")
        let items = itemsRaw.map { item -> OrderItemSummary in
            let sku = item.dict("productSku")
            let product = sku?.dict("product")
            return OrderItemSummary(
                id: item.str("id") ?? UUID().uuidString,
                productName: product?.str("name") ?? "Material",
                skuCode: sku?.str("skuCode") ?? "",
                quantity: item.str("quantity") ?? "1",
                unit: sku?.str("unitOfMeasure") ?? "unit",
                unitPrice: BuildoseFormatters.currencyAmount(currency: "INR", amount: item.str("unitPrice") ?? "0"),
                totalPrice: BuildoseFormatters.currencyAmount(currency: "INR", amount: item.str("lineTotal") ?? "0"),
                deliveryTerms: ""
            )
        }
        let thumbs = itemsRaw.compactMap {
            $0.dict("productSku")?.dict("product")?.dictArray("images").first?.str("thumbnailUrl")
        }
        let addrDetail = [addr?.str("line1"), addr?.str("city"), addr?.str("state"), addr?.str("postalCode")]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")

        return OrderSummary(
            id: raw.str("id") ?? UUID().uuidString,
            orderNumber: raw.str("orderNumber") ?? raw.str("id") ?? "PO",
            projectId: project?.str("id") ?? "",
            projectName: project?.str("name") ?? "Project",
            dealerName: fulfillments.first?.dealerName ?? "Assigned Dealer",
            status: raw.str("status") ?? "pending",
            paymentStatus: raw.str("paymentStatus") ?? "unpaid",
            paymentMethod: raw.str("paymentMethod") ?? "bank_transfer",
            totalAmount: BuildoseFormatters.currencyAmount(currency: "INR", amount: raw.str("total") ?? "0"),
            expectedDelivery: BuildoseFormatters.isoDateLabel(fulfillmentsRaw.first?.str("expectedDeliveryDate")),
            shippingCity: addr?.str("city") ?? "—",
            shippingAddressDetail: addrDetail.isEmpty ? nil : addrDetail,
            itemCount: items.count,
            items: items,
            fulfillments: fulfillments,
            thumbnailUrls: Array(thumbs.prefix(4))
        )
    }
}
