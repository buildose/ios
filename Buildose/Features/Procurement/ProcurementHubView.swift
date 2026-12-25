import SwiftUI

struct ProcurementHubView: View {
    @Environment(AppEnvironment.self) private var env

    enum Mode: String, CaseIterable, Identifiable {
        case orders = "Orders"
        case rfqs = "RFQs"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .orders
    @State private var orders: [OrderSummary] = []
    @State private var rfqs: [RfqSummary] = []
    @State private var isLoading = false

    var body: some View {
        NavigationStack {
            Group {
                if !env.auth.isAuthenticated {
                    AuthRequiredView(
                        title: "Orders & RFQs",
                        message: "Sign in to compare dealer quotations, approve purchase orders, and track site dispatches.",
                        icon: "doc.text.magnifyingglass"
                    ) {
                        Task { await env.auth.signIn() }
                    }
                } else {
                    VStack(spacing: 0) {
                        Picker("Procurement View", selection: $mode) {
                            ForEach(Mode.allCases) { m in
                                Text(m.rawValue).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal, BuildoseSpacing.md)
                        .padding(.vertical, 10)
                        .background(BuildoseColor.cardSurface)

                        if isLoading && orders.isEmpty && rfqs.isEmpty {
                            ProgressView("Loading…")
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            List {
                                switch mode {
                                case .orders:
                                    ordersList
                                case .rfqs:
                                    rfqsList
                                }
                            }
                            .listStyle(.insetGrouped)
                            .scrollContentBackground(.hidden)
                            .background(BuildoseColor.paper)
                            .refreshable { await load() }
                        }
                    }
                }
            }
            .background(BuildoseColor.paper)
            .navigationTitle("Procurement")
            .task(id: env.auth.isAuthenticated) {
                if env.auth.isAuthenticated {
                    await load()
                }
            }
        }
    }

    @ViewBuilder
    private var ordersList: some View {
        if orders.isEmpty {
            Text("No orders yet.")
                .font(.subheadline)
                .foregroundStyle(BuildoseColor.inkMuted)
        } else {
            ForEach(orders) { order in
                NavigationLink {
                    OrderDetailView(orderId: order.id, initialOrder: order)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(order.orderNumber)
                                .font(.headline.monospacedDigit())
                            Spacer()
                            StatusPill(status: order.status)
                        }
                        Text("\(order.projectName) · \(order.dealerName)")
                            .font(.caption)
                            .foregroundStyle(BuildoseColor.inkMuted)
                        HStack {
                            Text("Delivery: \(order.expectedDelivery)")
                                .font(.caption)
                                .foregroundStyle(BuildoseColor.inkMuted)
                            Spacer()
                            Text(order.totalAmount)
                                .font(.subheadline.weight(.bold).monospacedDigit())
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    @ViewBuilder
    private var rfqsList: some View {
        if rfqs.isEmpty {
            Text("No RFQs found across your projects.")
                .font(.subheadline)
                .foregroundStyle(BuildoseColor.inkMuted)
        } else {
            ForEach(rfqs) { rfq in
                NavigationLink {
                    RfqDetailView(rfq: rfq)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(rfq.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            Spacer()
                            StatusPill(status: rfq.status)
                        }
                        Text(rfq.projectName)
                            .font(.caption)
                            .foregroundStyle(BuildoseColor.inkMuted)
                        HStack {
                            Text("\(rfq.quotedDealers)/\(rfq.invitedDealers) dealers quoted")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(BuildoseColor.inkMuted)
                            Spacer()
                            if let best = rfq.bestQuoteAmount {
                                Text("Best: \(best)")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(BuildoseColor.blueprintTeal)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        async let ordersTask = try? env.procurementRepository.fetchOrders()
        async let projectsTask = try? env.projectsRepository.fetchProjects()
        let (fetchedOrders, projects) = await (ordersTask, projectsTask)
        if let fetchedOrders { self.orders = fetchedOrders }
        if let projects {
            env.cachedProjects = projects
            var allRfqs: [RfqSummary] = []
            for project in projects.prefix(5) {
                if let projectRfqs = try? await env.procurementRepository.fetchRfqs(projectId: project.id) {
                    allRfqs.append(contentsOf: projectRfqs)
                }
            }
            self.rfqs = allRfqs
        }
    }
}

struct OrderDetailView: View {
    @Environment(AppEnvironment.self) private var env
    let orderId: String
    let initialOrder: OrderSummary

    @State private var order: OrderSummary
    @State private var isUpdating = false
    @State private var showCancelDialog = false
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
                    Button {
                        Task { await approve() }
                    } label: {
                        Label("Approve Order", systemImage: "checkmark.circle.fill")
                            .frame(maxWidth: .infinity)
                            .fontWeight(.semibold)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BuildoseColor.signalOrange)
                    .disabled(isUpdating)

                    Button(role: .destructive) {
                        showCancelDialog = true
                    } label: {
                        Label("Cancel Order", systemImage: "xmark.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(isUpdating)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(BuildoseColor.paper)
        .navigationTitle(order.orderNumber)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Cancel this order?", isPresented: $showCancelDialog, titleVisibility: .visible) {
            Button("Cancel Order", role: .destructive) {
                Task { await cancel() }
            }
            Button("Keep Order", role: .cancel) {}
        }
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

    private func approve() async {
        isUpdating = true
        defer { isUpdating = false }
        do {
            try await env.procurementRepository.approveOrder(id: orderId)
            BuildoseHaptics.notification(.success)
            messageToast = "Order approved"
            if let detailed = try? await env.procurementRepository.fetchOrderDetail(id: orderId) {
                order = detailed
            }
        } catch {
            messageToast = error.localizedDescription
        }
    }

    private func cancel() async {
        isUpdating = true
        defer { isUpdating = false }
        do {
            try await env.procurementRepository.cancelOrder(id: orderId)
            BuildoseHaptics.notification(.warning)
            messageToast = "Order cancelled"
            if let detailed = try? await env.procurementRepository.fetchOrderDetail(id: orderId) {
                order = detailed
            }
        } catch {
            messageToast = error.localizedDescription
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
#Preview("ProcurementHubView") {
    ProcurementHubView()
        .environment(PreviewFixtures.makeEnvironment())
}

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
