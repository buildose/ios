import SwiftUI

struct OrderDetailView: View {
    @Environment(AppEnvironment.self) private var env
    let orderId: String
    let initialOrder: OrderSummary

    @State private var order: OrderSummary
    @State private var messageToast: String?

    init(orderId: String, initialOrder: OrderSummary) {
        self.orderId = orderId
        self.initialOrder = initialOrder
        self._order = State(initialValue: initialOrder)
    }

    private var canApproveOrCancel: Bool {
        let s = order.status.lowercased()
        return s == "pending" || s == "pending_approval" || s == "awaiting_approval"
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Text("Status")
                    Spacer()
                    StatusPill(status: order.status)
                }
                HStack {
                    Text("Payment")
                    Spacer()
                    StatusPill(status: order.paymentStatus)
                }
                HStack {
                    Text("Total")
                    Spacer()
                    Text(order.totalAmount)
                        .font(.headline.monospacedDigit())
                }
                if let address = order.shippingAddressDetail {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Shipping Address").font(.caption).foregroundStyle(BuildoseColor.inkMuted)
                        Text(address).font(.subheadline)
                    }
                }
            }

            if !order.items.isEmpty {
                Section("Line Items") {
                    ForEach(order.items) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.productName).font(.subheadline.weight(.semibold))
                            HStack {
                                Text("\(item.quantity) \(item.unit) × \(item.unitPrice)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(BuildoseColor.inkMuted)
                                Spacer()
                                Text(item.totalPrice)
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                            }
                        }
                    }
                }
            }

            if !order.fulfillments.isEmpty {
                Section("Dispatch & Tracking") {
                    ForEach(order.fulfillments) { f in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(f.dealerName).font(.subheadline.weight(.semibold))
                                Spacer()
                                StatusPill(status: f.status)
                            }
                            if let vehicle = f.vehicleType, !vehicle.isEmpty {
                                Text("Vehicle: \(vehicle)").font(.caption).foregroundStyle(BuildoseColor.inkMuted)
                            }
                            if let tracking = f.trackingNumber, !tracking.isEmpty {
                                Text("Tracking: \(tracking)").font(.caption.monospaced()).foregroundStyle(BuildoseColor.inkMuted)
                            }
                        }
                    }
                }
            }

            if canApproveOrCancel {
                Section {
                    Label(
                        "Order approval and cancellation are managed on buildose.com in v1.",
                        systemImage: "info.circle"
                    )
                    .font(.caption)
                    .foregroundStyle(BuildoseColor.inkMuted)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(BuildoseColor.paper)
        .navigationTitle(order.orderNumber)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if let detailed = try? await env.procurementRepository.fetchOrderDetail(id: orderId) {
                order = detailed
            }
        }
        .overlay(alignment: .top) {
            if let toast = messageToast {
                Text(toast)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(BuildoseColor.obsidian, in: Capsule())
                    .padding(.top, 10)
            }
        }
    }
}

struct RfqDetailView: View {
    @Environment(AppEnvironment.self) private var env
    let initialRfq: RfqSummary
    @State private var rfq: RfqSummary
    @State private var isLoading = false

    init(rfq: RfqSummary) {
        self.initialRfq = rfq
        self._rfq = State(initialValue: rfq)
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Text("Status")
                    Spacer()
                    StatusPill(status: rfq.status)
                }
                HStack {
                    Text("Project")
                    Spacer()
                    Text(rfq.projectName).foregroundStyle(BuildoseColor.inkMuted)
                }
                HStack {
                    Text("Required By")
                    Spacer()
                    Text(rfq.closesAtLabel).monospacedDigit().foregroundStyle(BuildoseColor.inkMuted)
                }
                if let awarded = rfq.awardedDealerName {
                    HStack {
                        Text("Awarded To")
                        Spacer()
                        Text(awarded).fontWeight(.semibold).foregroundStyle(BuildoseColor.blueprintTeal)
                    }
                }
            }

            if !rfq.quotes.isEmpty {
                Section("Dealer Quotes (\(rfq.quotes.count))") {
                    ForEach(rfq.quotes) { quote in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(quote.dealerName).font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(quote.totalAmount)
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                            }
                            HStack {
                                Text(quote.city)
                                if let days = quote.deliveryDays {
                                    Text("· \(days) days")
                                }
                                Spacer()
                                StatusPill(status: quote.status)
                            }
                            .font(.caption)
                            .foregroundStyle(BuildoseColor.inkMuted)
                        }
                        .padding(.vertical, 3)
                    }
                }
            } else if isLoading {
                Section("Dealer Quotes") {
                    ProgressView()
                }
            }

            if !rfq.lines.isEmpty {
                Section("Requested Materials (\(rfq.lines.count))") {
                    ForEach(rfq.lines) { line in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(line.productName).font(.subheadline.weight(.semibold))
                                Text(line.skuCode).font(.caption.monospaced()).foregroundStyle(BuildoseColor.inkMuted)
                            }
                            Spacer()
                            Text("\(line.quantity) \(line.unit)")
                                .font(.subheadline.monospacedDigit())
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(BuildoseColor.paper)
        .navigationTitle("RFQ Details")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        if let fetched = try? await env.procurementRepository.fetchRfqDetail(id: initialRfq.id) {
            rfq = fetched
        }
    }
}

#if DEBUG
#Preview("OrderDetailView") {
    NavigationStack {
        OrderDetailView(orderId: PreviewFixtures.sampleOrder.id, initialOrder: PreviewFixtures.sampleOrder)
    }
    .environment(PreviewFixtures.makeEnvironment())
}

#Preview("RfqDetailView") {
    NavigationStack {
        RfqDetailView(rfq: PreviewFixtures.sampleRfq)
    }
    .environment(PreviewFixtures.makeEnvironment())
}
#endif
