import SwiftUI

struct CatalogView: View {
    @Environment(AppEnvironment.self) private var env
    @Binding var externalCategory: CatalogCategory?
    @Binding var externalBrand: BrandSummary?

    @State private var searchText = ""
    @State private var selectedCategory: CatalogCategory?
    @State private var selectedBrand: BrandSummary?
    @State private var selectedColorFamily: String?
    @State private var sortOption: ProductSortOption = .relevance
    @State private var categories: [CatalogCategory] = []
    @State private var brands: [BrandSummary] = []
    @State private var facets: [CatalogFacet] = []
    @State private var selectedSpecFilters: [String: [String]] = [:]
    @State private var products: [ProductItem] = []
    @State private var endCursor: String?
    @State private var hasNextPage = false
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var errorMessage: String?
    @State private var showCompareSheet = false
    @State private var showFilterSheet = false
    @FocusState private var isMacSearchFocused: Bool

    private var activeFilterCount: Int {
        var count = 0
        if selectedCategory != nil { count += 1 }
        if selectedBrand != nil { count += 1 }
        if selectedColorFamily != nil { count += 1 }
        count += selectedSpecFilters.values.reduce(0) { $0 + $1.count }
        return count
    }

    private var isRunningOnMac: Bool {
        ProcessInfo.processInfo.isiOSAppOnMac
    }

    private let columns = [
        GridItem(.adaptive(minimum: 168, maximum: 260), spacing: 12),
    ]

    private var displayedProducts: [ProductItem] {
        products
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isRunningOnMac {
                    macSearchBar
                }
                filterBar

                ScrollView {
                    if isLoading, products.isEmpty {
                        ProgressView("Loading materials…")
                            .padding(.top, 60)
                    } else if let errorMessage, products.isEmpty {
                        ContentUnavailableView {
                            Label("Could Not Load Catalog", systemImage: "exclamationmark.triangle")
                        } description: {
                            Text(errorMessage)
                        } actions: {
                            Button("Retry") { Task { await reloadProducts() } }
                                .buttonStyle(.borderedProminent)
                                .tint(BuildoseColor.signalOrange)
                        }
                        .padding(.top, 40)
                    } else if displayedProducts.isEmpty {
                        ContentUnavailableView.search(text: searchText)
                            .padding(.top, 40)
                    } else {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(displayedProducts) { product in
                                NavigationLink {
                                    ProductDetailView(product: product)
                                } label: {
                                    MaterialCardView(
                                        product: product,
                                        isSaved: env.savedProductIds.contains(product.id),
                                        isComparing: env.compareProducts.contains(where: { $0.id == product.id }),
                                        onToggleSave: { Task { await env.toggleSaved(productId: product.id) } },
                                        onToggleCompare: { env.toggleCompare(product: product) }
                                    )
                                }
                                .buttonStyle(.plain)
                                .onAppear {
                                    if product.id == products.last?.id, hasNextPage, !isLoadingMore {
                                        Task { await loadMore() }
                                    }
                                }
                            }
                        }
                        .padding(BuildoseSpacing.md)

                        if isLoadingMore {
                            ProgressView()
                                .padding(.vertical, 16)
                        }
                    }
                }
                .background(BuildoseColor.paper)
                .refreshable {
                    await reloadProducts()
                }
            }
            .navigationTitle("Catalog")
            .modifier(PlatformSearchableModifier(
                isEnabled: !isRunningOnMac,
                text: $searchText,
                prompt: "Search materials, brands, SKUs…"
            ))
            .onSubmit(of: .search) {
                Task { await reloadProducts() }
            }
            .onChange(of: searchText) { _, newValue in
                Task {
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled, newValue == searchText else { return }
                    await reloadProducts()
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Sort By", selection: $sortOption) {
                            ForEach(ProductSortOption.allCases) { option in
                                Text(option.label).tag(option)
                            }
                        }
                    } label: {
                        Label("Sort", systemImage: "arrow.up.arrow.down")
                    }
                }
            }
            .onChange(of: sortOption) { _, _ in
                Task { await reloadProducts() }
            }
            .safeAreaInset(edge: .bottom) {
                if !env.compareProducts.isEmpty {
                    compareTray
                }
            }
            .sheet(isPresented: $showCompareSheet) {
                MaterialCompareSheet(products: env.compareProducts) {
                    env.clearCompare()
                    showCompareSheet = false
                }
            }
            .sheet(isPresented: $showFilterSheet) {
                CatalogFilterSheet(
                    categories: categories,
                    brands: brands,
                    facets: facets,
                    selectedCategory: $selectedCategory,
                    selectedBrand: $selectedBrand,
                    selectedColorFamily: $selectedColorFamily,
                    selectedSpecFilters: $selectedSpecFilters,
                    onApply: {
                        Task { await reloadProducts() }
                    },
                    onReset: {
                        selectedCategory = nil
                        selectedBrand = nil
                        selectedColorFamily = nil
                        selectedSpecFilters.removeAll()
                        Task { await reloadProducts() }
                    }
                )
            }
            .task {
                if categories.isEmpty {
                    if let filters = try? await env.catalogRepository.fetchFilters() {
                        categories = filters.categories
                        brands = filters.brands
                    }
                }
                applyExternalFiltersIfNeeded()
                if products.isEmpty {
                    await reloadProducts()
                }
            }
            .onChange(of: externalCategory) { _, _ in applyExternalFiltersIfNeeded() }
            .onChange(of: externalBrand) { _, _ in applyExternalFiltersIfNeeded() }
        }
    }

    private var macSearchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(BuildoseColor.inkMuted)
                .accessibilityHidden(true)

            TextField("Search materials, brands, SKUs…", text: $searchText)
                .textFieldStyle(.plain)
                .submitLabel(.search)
                .focused($isMacSearchFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit {
                    Task { await reloadProducts() }
                }
                .accessibilityLabel("Search materials, brands, or SKUs")

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    Task { await reloadProducts() }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(BuildoseColor.inkMuted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 40)
        .background(BuildoseColor.surfaceLow, in: RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))
        .padding(.horizontal, BuildoseSpacing.md)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(BuildoseColor.cardSurface)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if activeFilterCount > 0 {
                    Button {
                        selectedCategory = nil
                        selectedBrand = nil
                        selectedColorFamily = nil
                        selectedSpecFilters.removeAll()
                        Task { await reloadProducts() }
                    } label: {
                        Label("Clear (\(activeFilterCount))", systemImage: "xmark")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(BuildoseColor.dangerContainer, in: Capsule())
                            .foregroundStyle(BuildoseColor.onDangerContainer)
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    showFilterSheet = true
                } label: {
                    filterChip(
                        title: activeFilterCount > 0 ? "Filters (\(activeFilterCount))" : "Filters",
                        isActive: activeFilterCount > 0,
                        icon: "slider.horizontal.3"
                    )
                }
                .buttonStyle(.plain)

                Menu {
                    Button("All Colors") {
                        selectedColorFamily = nil
                        Task { await reloadProducts() }
                    }
                    ForEach(ArchitecturalColorOption.palette) { option in
                        Button {
                            selectedColorFamily = (selectedColorFamily == option.id) ? nil : option.id
                            Task { await reloadProducts() }
                        } label: {
                            if selectedColorFamily == option.id {
                                Label(option.label, systemImage: "checkmark")
                            } else {
                                Text(option.label)
                            }
                        }
                    }
                } label: {
                    let colorLabel = ArchitecturalColorOption.palette.first(where: { $0.id == selectedColorFamily })?.label ?? "Color"
                    filterChip(
                        title: colorLabel,
                        isActive: selectedColorFamily != nil,
                        icon: "paintpalette"
                    )
                }

                Menu {
                    Button("All Categories") {
                        selectedCategory = nil
                        Task { await reloadProducts() }
                    }
                    ForEach(categories) { cat in
                        Button(cat.name) {
                            selectedCategory = cat
                            Task { await reloadProducts() }
                        }
                    }
                } label: {
                    filterChip(
                        title: selectedCategory?.name ?? "Category",
                        isActive: selectedCategory != nil,
                        icon: "chevron.down"
                    )
                }

                Menu {
                    Button("All Brands") {
                        selectedBrand = nil
                        Task { await reloadProducts() }
                    }
                    ForEach(brands) { brand in
                        Button(brand.name) {
                            selectedBrand = brand
                            Task { await reloadProducts() }
                        }
                    }
                } label: {
                    filterChip(
                        title: selectedBrand?.name ?? "Brand",
                        isActive: selectedBrand != nil,
                        icon: "chevron.down"
                    )
                }

                ForEach(facets.prefix(4)) { facet in
                    let activeValues = selectedSpecFilters[facet.key] ?? []
                    Menu {
                        Button("Any \(facet.label)") {
                            selectedSpecFilters.removeValue(forKey: facet.key)
                            Task { await reloadProducts() }
                        }
                        ForEach(facet.values.prefix(15), id: \.self) { value in
                            Button {
                                var current = selectedSpecFilters[facet.key] ?? []
                                if let idx = current.firstIndex(of: value) {
                                    current.remove(at: idx)
                                } else {
                                    current.append(value)
                                }
                                if current.isEmpty {
                                    selectedSpecFilters.removeValue(forKey: facet.key)
                                } else {
                                    selectedSpecFilters[facet.key] = current
                                }
                                Task { await reloadProducts() }
                            } label: {
                                if activeValues.contains(value) {
                                    Label(value, systemImage: "checkmark")
                                } else {
                                    Text(value)
                                }
                            }
                        }
                    } label: {
                        let label = activeValues.isEmpty ? facet.label : "\(facet.label) (\(activeValues.count))"
                        filterChip(title: label, isActive: !activeValues.isEmpty, icon: "chevron.down")
                    }
                }

                ForEach(categories.prefix(6)) { cat in
                    Button {
                        selectedCategory = (selectedCategory?.id == cat.id) ? nil : cat
                        Task { await reloadProducts() }
                    } label: {
                        filterChip(title: cat.name, isActive: selectedCategory?.id == cat.id, icon: nil)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, BuildoseSpacing.md)
            .padding(.vertical, 10)
        }
        .background(BuildoseColor.cardSurface)
        .overlay(alignment: .bottom) {
            Divider().overlay(BuildoseColor.hairline)
        }
    }

    private func filterChip(title: String, isActive: Bool, icon: String?) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
            if let icon {
                Image(systemName: icon)
                    .font(.caption2)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(isActive ? BuildoseColor.signalOrange : BuildoseColor.surfaceLow, in: Capsule())
        .foregroundStyle(isActive ? .white : BuildoseColor.ink)
    }

    private var compareTray: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Compare Materials (\(env.compareProducts.count)/3)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BuildoseColor.bandInk)
                Text(env.compareProducts.map(\.brandName).joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(BuildoseColor.bandMute)
                    .lineLimit(1)
            }
            Spacer()
            Button("Clear") {
                env.clearCompare()
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(BuildoseColor.bandMute)

            Button("Compare") {
                showCompareSheet = true
            }
            .font(.subheadline.weight(.semibold))
            .buttonStyle(.borderedProminent)
            .tint(BuildoseColor.terracotta)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(BuildoseColor.obsidian, in: RoundedRectangle(cornerRadius: BuildoseRadius.lg, style: .continuous))
        .padding(.horizontal, BuildoseSpacing.md)
        .padding(.bottom, 8)
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
    }

    private func applyExternalFiltersIfNeeded() {
        var changed = false
        if let cat = externalCategory {
            selectedCategory = cat
            externalCategory = nil
            changed = true
        }
        if let brand = externalBrand {
            selectedBrand = brand
            externalBrand = nil
            changed = true
        }
        if changed {
            Task { await reloadProducts() }
        }
    }

    private func reloadProducts() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let searchTask = env.catalogRepository.fetchProductsSearch(
                categoryId: selectedCategory?.id,
                brandId: selectedBrand?.id,
                search: searchText,
                colorFamily: selectedColorFamily,
                sortBy: sortOption,
                specFilters: selectedSpecFilters,
                first: 30
            )
            async let facetsTask: [CatalogFacet]? = try? await env.catalogRepository.fetchCatalogFacets(
                categoryId: selectedCategory?.id,
                brandId: selectedBrand?.id,
                search: searchText
            )
            let (page, fetchedFacets) = try await (searchTask, facetsTask)
            products = page.items
            hasNextPage = page.hasNextPage
            endCursor = page.endCursor
            if let fetchedFacets { facets = fetchedFacets }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard let endCursor, !isLoadingMore else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        if let page = try? await env.catalogRepository.fetchProductsSearch(
            categoryId: selectedCategory?.id,
            brandId: selectedBrand?.id,
            search: searchText,
            colorFamily: selectedColorFamily,
            sortBy: sortOption,
            specFilters: selectedSpecFilters,
            first: 30,
            after: endCursor
        ) {
            let existingIDs = Set(products.map(\.id))
            products.append(contentsOf: page.items.filter { !existingIDs.contains($0.id) })
            hasNextPage = page.hasNextPage
            self.endCursor = page.endCursor
        }
    }
}

private struct PlatformSearchableModifier: ViewModifier {
    let isEnabled: Bool
    @Binding var text: String
    let prompt: String

    func body(content: Content) -> some View {
        if isEnabled {
            content.searchable(text: $text, prompt: prompt)
        } else {
            content
        }
    }
}

struct MaterialCompareSheet: View {
    let products: [ProductItem]
    let onClear: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var showDifferencesOnly = false

    private var allSpecKeys: [String] {
        var ordered: [String] = []
        var seen = Set<String>()
        for product in products {
            for spec in product.specifications where seen.insert(spec.name).inserted {
                ordered.append(spec.name)
            }
        }
        return ordered
    }

    private var visibleSpecKeys: [String] {
        guard showDifferencesOnly, products.count > 1 else { return allSpecKeys }
        return allSpecKeys.filter { specName in
            let values = Set(products.map { product in
                product.specifications.first(where: { $0.name == specName })?.displayValue ?? "—"
            })
            return values.count > 1
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if products.count > 1 {
                    Toggle("Show differences only", isOn: $showDifferencesOnly)
                        .font(.subheadline.weight(.medium))
                        .tint(BuildoseColor.signalOrange)
                        .padding(.horizontal)
                        .padding(.vertical, 10)
                        .background(BuildoseColor.cardSurface)
                    Divider().overlay(BuildoseColor.hairline)
                }

                ScrollView([.vertical, .horizontal]) {
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 14) {
                        GridRow {
                            Text("Material")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BuildoseColor.inkMuted)
                                .frame(width: 104, alignment: .leading)
                            ForEach(products) { product in
                                VStack(alignment: .leading, spacing: 6) {
                                    CachedAsyncImage(urlString: product.thumbnailUrls.first)
                                        .frame(width: 140, height: 100)
                                        .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))
                                    Text(product.brandName.uppercased())
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(BuildoseColor.inkMuted)
                                    Text(product.name)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(2)
                                        .frame(width: 140, alignment: .leading)
                                }
                            }
                        }

                        Divider()

                        GridRow {
                            Text("Starting Price")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(BuildoseColor.inkMuted)
                            ForEach(products) { product in
                                Text("\(product.startingPrice) / \(product.unit)")
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                                    .frame(width: 140, alignment: .leading)
                            }
                        }

                        GridRow {
                            Text("Availability")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(BuildoseColor.inkMuted)
                            ForEach(products) { product in
                                StatusPill(status: product.isAvailable ? "active" : "closed")
                            }
                        }

                        ForEach(visibleSpecKeys, id: \.self) { specName in
                            GridRow {
                                Text(specName)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(BuildoseColor.inkMuted)
                                    .frame(width: 104, alignment: .leading)
                                ForEach(products) { product in
                                    let value = product.specifications.first(where: { $0.name == specName })?.displayValue ?? "—"
                                    Text(value)
                                        .font(.caption.monospacedDigit())
                                        .frame(width: 140, alignment: .leading)
                                }
                            }
                        }
                    }
                    .padding()
                }
            }
            .background(BuildoseColor.paper)
            .navigationTitle("Compare Specs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .destructiveAction) {
                    Button("Clear", role: .destructive, action: onClear)
                }
            }
        }
    }
}

struct CatalogFilterSheet: View {
    let categories: [CatalogCategory]
    let brands: [BrandSummary]
    let facets: [CatalogFacet]
    @Binding var selectedCategory: CatalogCategory?
    @Binding var selectedBrand: BrandSummary?
    @Binding var selectedColorFamily: String?
    @Binding var selectedSpecFilters: [String: [String]]
    let onApply: () -> Void
    let onReset: () -> Void
    @Environment(\.dismiss) private var dismiss

    private let colorColumns = [
        GridItem(.adaptive(minimum: 72, maximum: 110), spacing: 10),
    ]

    var body: some View {
        NavigationStack {
            List {
                Section("Color Palette") {
                    LazyVGrid(columns: colorColumns, spacing: 10) {
                        ForEach(ArchitecturalColorOption.palette) { option in
                            let isSelected = selectedColorFamily == option.id
                            Button {
                                selectedColorFamily = isSelected ? nil : option.id
                                BuildoseHaptics.selection()
                            } label: {
                                VStack(spacing: 6) {
                                    ZStack {
                                        Circle()
                                            .fill(Color(hexString: option.hex) ?? BuildoseColor.stone)
                                            .frame(width: 34, height: 34)
                                            .overlay(
                                                Circle()
                                                    .strokeBorder(
                                                        isSelected ? BuildoseColor.signalOrange : BuildoseColor.hairline,
                                                        lineWidth: isSelected ? 2.5 : 1
                                                    )
                                            )
                                        if isSelected {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(option.id == "white" || option.id == "beige" ? BuildoseColor.ink : .white)
                                        }
                                    }
                                    Text(option.label)
                                        .font(.caption2.weight(isSelected ? .bold : .medium))
                                        .foregroundStyle(isSelected ? BuildoseColor.signalOrange : BuildoseColor.ink)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Category") {
                    Picker("Category", selection: $selectedCategory) {
                        Text("All Categories").tag(CatalogCategory?.none)
                        ForEach(categories) { category in
                            Text(category.name).tag(Optional(category))
                        }
                    }
                    .pickerStyle(.navigationLink)
                }

                Section("Brand") {
                    Picker("Brand", selection: $selectedBrand) {
                        Text("All Brands").tag(BrandSummary?.none)
                        ForEach(brands) { brand in
                            Text(brand.name).tag(Optional(brand))
                        }
                    }
                    .pickerStyle(.navigationLink)
                }

                if !facets.isEmpty {
                    ForEach(facets) { facet in
                        Section(facet.label) {
                            let active = selectedSpecFilters[facet.key] ?? []
                            ForEach(facet.values, id: \.self) { value in
                                let isSelected = active.contains(value)
                                Button {
                                    var updated = selectedSpecFilters[facet.key] ?? []
                                    if let idx = updated.firstIndex(of: value) {
                                        updated.remove(at: idx)
                                    } else {
                                        updated.append(value)
                                    }
                                    if updated.isEmpty {
                                        selectedSpecFilters.removeValue(forKey: facet.key)
                                    } else {
                                        selectedSpecFilters[facet.key] = updated
                                    }
                                    BuildoseHaptics.selection()
                                } label: {
                                    HStack {
                                        Text(value)
                                            .foregroundStyle(BuildoseColor.ink)
                                        Spacer()
                                        if isSelected {
                                            Image(systemName: "checkmark")
                                                .foregroundStyle(BuildoseColor.signalOrange)
                                                .fontWeight(.semibold)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Reset", role: .destructive) {
                        onReset()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        onApply()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

#if DEBUG
#Preview("CatalogView") {
    CatalogView(
        externalCategory: .constant(nil),
        externalBrand: .constant(nil)
    )
    .environment(PreviewFixtures.makeEnvironment())
}

#Preview("MaterialCompareSheet") {
    MaterialCompareSheet(products: PreviewFixtures.sampleProducts, onClear: {})
}
#endif
