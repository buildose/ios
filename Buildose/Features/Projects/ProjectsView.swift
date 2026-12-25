import SwiftUI

struct ProjectsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var projects: [ProjectSummary] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if !env.auth.isAuthenticated {
                    AuthRequiredView(
                        title: "Your Projects & BOQs",
                        message: "Sign in to manage Bills of Quantities, project spaces, drawings, and RFQs.",
                        icon: "folder.badge.person.crop"
                    ) {
                        Task { await env.auth.signIn() }
                    }
                } else if isLoading, projects.isEmpty {
                    ProgressView("Loading projects…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(BuildoseColor.paper)
                } else if let errorMessage, projects.isEmpty {
                    ContentUnavailableView {
                        Label("Unable to Load Projects", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        Button("Retry") { Task { await load() } }
                            .buttonStyle(.borderedProminent)
                            .tint(BuildoseColor.signalOrange)
                    }
                    .background(BuildoseColor.paper)
                } else if projects.isEmpty {
                    ContentUnavailableView(
                        "No Projects Yet",
                        systemImage: "building.2",
                        description: Text("Create a project on buildose.com to start specifying materials.")
                    )
                    .background(BuildoseColor.paper)
                } else {
                    List {
                        ForEach(projects) { project in
                            NavigationLink {
                                ProjectDetailView(projectId: project.id, initialTitle: project.name)
                            } label: {
                                ProjectRowView(project: project)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                    .background(BuildoseColor.paper)
                    .refreshable {
                        await load()
                    }
                }
            }
            .navigationTitle("Projects")
            .task(id: env.auth.isAuthenticated) {
                if env.auth.isAuthenticated {
                    await load()
                }
            }
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let list = try await env.projectsRepository.fetchProjects()
            projects = list
            env.cachedProjects = list
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ProjectRowView: View {
    let project: ProjectSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(project.name)
                        .font(.headline)
                        .foregroundStyle(BuildoseColor.ink)
                    if let org = project.organizationName, !org.isEmpty {
                        Text(org)
                            .font(.caption)
                            .foregroundStyle(BuildoseColor.inkMuted)
                    }
                }
                Spacer()
                StatusPill(status: project.status)
            }

            if let city = project.city, !city.isEmpty {
                Label(
                    [city, project.state].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "),
                    systemImage: "mappin.and.ellipse"
                )
                .font(.caption)
                .foregroundStyle(BuildoseColor.inkMuted)
            }

            HStack(spacing: 16) {
                metric(value: "\(project.skuCount)", label: "SKUs")
                metric(value: "\(project.spaceCount)", label: "Spaces")
                metric(value: "\(project.rfqCount)", label: "RFQs")
                Spacer()
                if let total = project.estimatedTotal {
                    Text(total)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(BuildoseColor.ink)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func metric(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(BuildoseColor.ink)
            Text(label)
                .font(.caption2)
                .foregroundStyle(BuildoseColor.inkMuted)
        }
    }
}

struct ProjectDetailView: View {
    @Environment(AppEnvironment.self) private var env
    let projectId: String
    let initialTitle: String

    enum SectionTab: String, CaseIterable, Identifiable {
        case boq = "BOQ"
        case spaces = "Spaces"
        case rfqs = "RFQs"
        case orders = "Orders"
        var id: String { rawValue }
    }

    @State private var detail: ProjectDetailData?
    @State private var activeSection: SectionTab = .boq
    @State private var isLoading = false
    @State private var showCreateRfqSheet = false
    @State private var showCreateSpaceSheet = false
    @State private var editingQuantityItem: ProjectBoqSku?
    @State private var editingQuantityText = ""
    @State private var activeDocumentURL: URL?
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            Picker("Section", selection: $activeSection) {
                ForEach(SectionTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, BuildoseSpacing.md)
            .padding(.vertical, 10)
            .background(BuildoseColor.cardSurface)

            if isLoading, detail == nil {
                ProgressView("Loading project…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let detail {
                List {
                    switch activeSection {
                    case .boq:
                        boqSection(detail)
                    case .spaces:
                        spacesSection(detail)
                    case .rfqs:
                        rfqsSection(detail)
                    case .orders:
                        ordersSection(detail)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(BuildoseColor.paper)
                .refreshable { await load() }
            }
        }
        .background(BuildoseColor.paper)
        .navigationTitle(detail?.summary.name ?? initialTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showCreateRfqSheet = true
                    } label: {
                        Label("New RFQ", systemImage: "plus.bubble")
                    }
                    Button {
                        showCreateSpaceSheet = true
                    } label: {
                        Label("New Space", systemImage: "square.stack.3d.up")
                    }
                } label: {
                    Label("Add", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showCreateRfqSheet) {
            CreateRfqSheet(projectId: projectId, projectName: detail?.summary.name ?? initialTitle) {
                Task { await load() }
            }
        }
        .sheet(isPresented: $showCreateSpaceSheet) {
            CreateSpaceSheet(projectId: projectId, projectName: detail?.summary.name ?? initialTitle) {
                Task { await load() }
            }
        }
        .alert("Edit Quantity", isPresented: Binding(
            get: { editingQuantityItem != nil },
            set: { if !$0 { editingQuantityItem = nil } }
        )) {
            TextField("Quantity", text: $editingQuantityText)
                .keyboardType(.decimalPad)
            Button("Save") {
                if let item = editingQuantityItem,
                   let parsed = Double(editingQuantityText.trimmingCharacters(in: .whitespacesAndNewlines)),
                   parsed > 0 {
                    Task { await updateQuantity(item: item, newValue: parsed) }
                }
                editingQuantityItem = nil
            }
            Button("Cancel", role: .cancel) { editingQuantityItem = nil }
        } message: {
            if let item = editingQuantityItem {
                Text("Enter exact quantity for \(item.productName) (\(item.unit)).")
            }
        }
        .sheet(isPresented: Binding(
            get: { activeDocumentURL != nil },
            set: { if !$0 { activeDocumentURL = nil } }
        )) {
            if let url = activeDocumentURL {
                #if canImport(SafariServices)
                SafariSheetView(url: url)
                #else
                Link("Open Drawing", destination: url)
                #endif
            }
        }
        .alert("Action Failed", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .task { await load() }
    }

    @ViewBuilder
    private func boqSection(_ detail: ProjectDetailData) -> some View {
        if detail.skus.isEmpty {
            Text("No BOQ line items yet. Add materials from the Catalog.")
                .font(.subheadline)
                .foregroundStyle(BuildoseColor.inkMuted)
        } else {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("LINE ITEMS")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(BuildoseColor.inkMuted)
                        Text("\(detail.skus.count) SKU\(detail.skus.count == 1 ? "" : "s")")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                    }
                    Spacer()
                    if let total = detail.summary.estimatedTotal {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("EST. TOTAL")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(BuildoseColor.inkMuted)
                            Text(total)
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(BuildoseColor.ink)
                        }
                    }
                }
                .padding(.vertical, 2)
            }

            Section("Materials") {
                ForEach(detail.skus) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 12) {
                            CachedAsyncImage(urlString: item.imageUrl)
                                .frame(width: 52, height: 52)
                                .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.productName)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(2)
                                Text("\(item.brandName) · \(item.skuCode)")
                                    .font(.caption)
                                    .foregroundStyle(BuildoseColor.inkMuted)
                                if let spaceName = item.spaceName, !spaceName.isEmpty {
                                    Label(spaceName, systemImage: "square.stack.3d.up")
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(BuildoseColor.blueprintTeal)
                                }
                            }
                            Spacer()
                            StatusPill(status: item.status)
                        }

                        HStack(spacing: 10) {
                            let currentQty = Double(item.quantity) ?? 1
                            Button {
                                editingQuantityText = item.quantity
                                editingQuantityItem = item
                            } label: {
                                HStack(spacing: 5) {
                                    Text("\(item.quantity) \(item.unit)")
                                        .font(.subheadline.weight(.semibold).monospacedDigit())
                                    Image(systemName: "pencil")
                                        .font(.caption2)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    BuildoseColor.surfaceLow,
                                    in: RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous)
                                )
                                .foregroundStyle(BuildoseColor.ink)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Edit quantity for \(item.productName)")

                            Spacer()

                            Stepper(
                                "",
                                onIncrement: {
                                    Task { await updateQuantity(item: item, newValue: currentQty + 1) }
                                },
                                onDecrement: {
                                    guard currentQty > 1 else { return }
                                    Task { await updateQuantity(item: item, newValue: max(1, currentQty - 1)) }
                                }
                            )
                            .labelsHidden()
                        }
                    }
                    .padding(.vertical, 4)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            Task { await removeItem(item) }
                        } label: {
                            Label("Remove", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func spacesSection(_ detail: ProjectDetailData) -> some View {
        Section {
            Button {
                showCreateSpaceSheet = true
            } label: {
                Label("Add Space", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BuildoseColor.signalOrange)
            }
        }

        if detail.spaces.isEmpty {
            Text("No spaces configured for this project.")
                .font(.subheadline)
                .foregroundStyle(BuildoseColor.inkMuted)
        } else {
            ForEach(detail.spaces) { space in
                Section(space.name) {
                    HStack {
                        Label("Floor \(space.floor)", systemImage: "square.stack.3d.up")
                        Spacer()
                        Text(space.area)
                            .monospacedDigit()
                            .foregroundStyle(BuildoseColor.inkMuted)
                    }
                    .font(.subheadline)

                    ForEach(space.documents) { doc in
                        Button {
                            if let url = URL(string: doc.url) { activeDocumentURL = url }
                        } label: {
                            Label(doc.name, systemImage: "doc.richtext")
                                .font(.subheadline)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func rfqsSection(_ detail: ProjectDetailData) -> some View {
        if detail.rfqs.isEmpty {
            Text("No RFQs raised yet. Tap + to request dealer quotes.")
                .font(.subheadline)
                .foregroundStyle(BuildoseColor.inkMuted)
        } else {
            ForEach(detail.rfqs) { rfq in
                NavigationLink {
                    RfqDetailView(rfq: rfq)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(rfq.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                            Spacer()
                            StatusPill(status: rfq.status)
                        }
                        Text("\(rfq.quotedDealers)/\(rfq.invitedDealers) quotes · Due \(rfq.closesAtLabel)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(BuildoseColor.inkMuted)
                    }
                    .padding(.vertical, 3)
                }
            }
        }
    }

    @ViewBuilder
    private func ordersSection(_ detail: ProjectDetailData) -> some View {
        if detail.orders.isEmpty {
            Text("No purchase orders yet for this project.")
                .font(.subheadline)
                .foregroundStyle(BuildoseColor.inkMuted)
        } else {
            ForEach(detail.orders) { order in
                NavigationLink {
                    OrderDetailView(orderId: order.id, initialOrder: order)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(order.orderNumber).font(.subheadline.weight(.semibold).monospacedDigit())
                            Spacer()
                            StatusPill(status: order.status)
                        }
                        HStack {
                            Text(order.dealerName).font(.caption).foregroundStyle(BuildoseColor.inkMuted)
                            Spacer()
                            Text(order.totalAmount).font(.subheadline.weight(.bold).monospacedDigit())
                        }
                    }
                    .padding(.vertical, 3)
                }
            }
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            if let fetched = try await env.projectsRepository.fetchProjectDetail(id: projectId) {
                detail = fetched
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func updateQuantity(item: ProjectBoqSku, newValue: Double) async {
        do {
            try await env.projectsRepository.updateProjectSku(id: item.id, quantity: newValue)
            BuildoseHaptics.selection()
            await load()
        } catch {
            errorMessage = error.localizedDescription
            BuildoseHaptics.notification(.error)
        }
    }

    private func removeItem(_ item: ProjectBoqSku) async {
        do {
            try await env.projectsRepository.removeProjectSku(id: item.id)
            BuildoseHaptics.impact(.light)
            await load()
        } catch {
            errorMessage = error.localizedDescription
            BuildoseHaptics.notification(.error)
        }
    }
}

struct CreateSpaceSheet: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss

    let projectId: String
    let projectName: String
    let onCreated: () -> Void

    @State private var name = ""
    @State private var floor = ""
    @State private var area = ""
    @State private var unit = "sq.ft"
    @State private var notes = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    private let units = ["sq.ft", "sq.m"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Project") {
                    Text(projectName).font(.subheadline.weight(.semibold))
                }
                Section("Space Details") {
                    TextField("Space name (e.g. Master Bath, Lobby)", text: $name)
                    TextField("Floor (e.g. Ground, 2nd)", text: $floor)
                    HStack {
                        TextField("Area", text: $area)
                            .keyboardType(.decimalPad)
                        Picker("Unit", selection: $unit) {
                            ForEach(units, id: \.self) { u in
                                Text(u).tag(u)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 120)
                    }
                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                        .lineLimit(2 ... 4)
                }
                if let errorMessage {
                    Section {
                        Text(errorMessage).font(.caption).foregroundStyle(BuildoseColor.danger)
                    }
                }
            }
            .navigationTitle("New Space")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        Task { await submit() }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSubmitting)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func submit() async {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        do {
            _ = try await env.projectsRepository.createProjectSpace(
                projectId: projectId,
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                floor: floor.trimmingCharacters(in: .whitespacesAndNewlines),
                area: area.trimmingCharacters(in: .whitespacesAndNewlines),
                unit: unit,
                description: notes.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            BuildoseHaptics.notification(.success)
            onCreated()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct CreateRfqSheet: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss

    let projectId: String
    let projectName: String
    let onCreated: () -> Void

    @State private var message = ""
    @State private var requiredBy = Date().addingTimeInterval(7 * 86400)
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Project") {
                    Text(projectName).font(.subheadline.weight(.semibold))
                }
                Section("RFQ Details") {
                    TextField("Requirement / message for dealers", text: $message, axis: .vertical)
                        .lineLimit(3 ... 6)
                    DatePicker("Required By", selection: $requiredBy, displayedComponents: .date)
                }
                if let errorMessage {
                    Section {
                        Text(errorMessage).font(.caption).foregroundStyle(BuildoseColor.danger)
                    }
                }
            }
            .navigationTitle("New RFQ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Submit") {
                        Task { await submit() }
                    }
                    .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSubmitting)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private static let isoDateFormatter: ISO8601DateFormatter = {
        // swiftlint:disable:next no_formatter_in_swiftui_body
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter
    }()

    private func submit() async {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        do {
            _ = try await env.procurementRepository.createRfq(
                projectId: projectId,
                message: message.trimmingCharacters(in: .whitespacesAndNewlines),
                requiredBy: Self.isoDateFormatter.string(from: requiredBy)
            )
            BuildoseHaptics.notification(.success)
            onCreated()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#if DEBUG
#Preview("ProjectsView") {
    ProjectsView()
        .environment(PreviewFixtures.makeEnvironment())
}

#Preview("ProjectDetailView") {
    NavigationStack {
        ProjectDetailView(projectId: "proj-1", initialTitle: "Indiranagar Residence")
    }
    .environment(PreviewFixtures.makeEnvironment())
}

#Preview("CreateRfqSheet") {
    CreateRfqSheet(projectId: "proj-1", projectName: "Indiranagar Residence", onCreated: {})
        .environment(PreviewFixtures.makeEnvironment())
}
#endif
