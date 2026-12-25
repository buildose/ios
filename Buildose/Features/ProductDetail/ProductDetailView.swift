import SwiftUI

struct ProductDetailView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let initialProduct: ProductItem

    @State private var product: ProductItem
    @State private var selectedSkuIndex = 0
    @State private var currentGalleryIndex = 0
    @State private var showFullScreenGallery = false
    @State private var relatedMode: RelatedFilterMode = .similar
    @State private var relatedProducts: [ProductItem] = []
    @State private var activeDocumentURL: URL?
    @State private var showAddToBoqSheet = false
    @State private var showSaveToBoardSheet = false
    @State private var boqSuccessToast: String?

    private let relatedColumns = [
        GridItem(.adaptive(minimum: 168, maximum: 260), spacing: 12),
    ]

    init(product: ProductItem) {
        self.initialProduct = product
        self._product = State(initialValue: product)
    }

    private var selectedSku: ProductSkuOption? {
        guard !product.skus.isEmpty else { return nil }
        return product.skus[min(selectedSkuIndex, product.skus.count - 1)]
    }

    private var galleryUrls: [String] {
        if let skuImages = selectedSku?.imageUrls, !skuImages.isEmpty {
            return skuImages
        }
        return product.imageUrls.isEmpty ? product.thumbnailUrls : product.imageUrls
    }

    private var resolvedSpecs: [ProductSpecItem] {
        product.resolvedSpecifications(for: selectedSku)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: BuildoseSpacing.lg) {
                    if horizontalSizeClass == .regular {
                        HStack(alignment: .top, spacing: BuildoseSpacing.lg) {
                            galleryCarousel(height: 360)
                                .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.lg, style: .continuous))
                                .frame(maxWidth: 480)

                            VStack(alignment: .leading, spacing: BuildoseSpacing.lg) {
                                productHeaderSection
                                if product.skus.count > 1 || (selectedSku?.swatchColorHex != nil) {
                                    variantSelector
                                }
                                if !resolvedSpecs.isEmpty {
                                    specificationsSection
                                }
                                if !product.documents.isEmpty {
                                    documentsSection
                                }
                                if !product.dealers.isEmpty {
                                    dealersSection
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, BuildoseSpacing.md)
                        .padding(.top, BuildoseSpacing.md)
                    } else {
                        galleryCarousel(height: 300)
                        productHeaderSection

                        if product.skus.count > 1 || (selectedSku?.swatchColorHex != nil) {
                            variantSelector
                        }

                        if !resolvedSpecs.isEmpty {
                            specificationsSection
                        }

                        if !product.documents.isEmpty {
                            documentsSection
                        }

                        if !product.dealers.isEmpty {
                            dealersSection
                        }
                    }

                    relatedSection
                }
                .padding(.bottom, BuildoseSpacing.xl)
            }

            bottomActionBar
        }
        .background(BuildoseColor.paper)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    showSaveToBoardSheet = true
                } label: {
                    Image(systemName: "rectangle.stack.badge.plus")
                        .foregroundStyle(BuildoseColor.ink)
                }
                .accessibilityLabel("Save \(product.name) to Idea Board")

                Button {
                    Task { await env.toggleSaved(productId: product.id) }
                } label: {
                    Image(systemName: env.savedProductIds.contains(product.id) ? "bookmark.fill" : "bookmark")
                        .foregroundStyle(env.savedProductIds.contains(product.id) ? BuildoseColor.signalOrange : BuildoseColor.ink)
                }
                .accessibilityLabel(env.savedProductIds.contains(product.id) ? "Remove from shortlist" : "Save to shortlist")

                if let slug = product.slug, let shareURL = URL(string: "https://buildose.com/products/\(slug)") {
                    ShareLink(item: shareURL) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Share \(product.name)")
                }
            }
        }
        .sheet(isPresented: $showAddToBoqSheet) {
            if let sku = selectedSku {
                AddToBoqSheet(product: product, sku: sku) { message in
                    boqSuccessToast = message
                }
            }
        }
        .sheet(isPresented: $showSaveToBoardSheet) {
            SaveToBoardSheet(productId: product.id, productName: product.name)
        }
        .sheet(isPresented: Binding(
            get: { activeDocumentURL != nil },
            set: { if !$0 { activeDocumentURL = nil } }
        )) {
            if let url = activeDocumentURL {
                #if canImport(SafariServices)
                SafariSheetView(url: url)
                #else
                Link("Open Document", destination: url)
                #endif
            }
        }
        .fullScreenCover(isPresented: $showFullScreenGallery) {
            FullScreenImageViewer(
                imageUrls: galleryUrls,
                initialIndex: currentGalleryIndex,
                title: product.name
            )
        }
        .task {
            if let detailed = try? await env.catalogRepository.fetchProductDetail(id: initialProduct.id) {
                product = detailed
            }
            await loadRelated()
        }
        .overlay(alignment: .top) {
            if let toast = boqSuccessToast {
                Text(toast)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(BuildoseColor.obsidian, in: Capsule())
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task {
                        try? await Task.sleep(for: .seconds(2.5))
                        boqSuccessToast = nil
                    }
            }
        }
    }

    private var sectionHorizontalPadding: CGFloat {
        horizontalSizeClass == .regular ? 0 : BuildoseSpacing.md
    }

    private var productHeaderSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                if let brandId = product.brandId, !brandId.isEmpty {
                    NavigationLink {
                        BrandDetailView(
                            brand: BrandSummary(
                                id: brandId,
                                name: product.brandName,
                                slug: "",
                                tagline: "",
                                isVerified: true
                            )
                        )
                    } label: {
                        HStack(spacing: 4) {
                            Text(product.brandName.uppercased())
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(BuildoseColor.signalOrange)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(product.brandName.uppercased())
                        .font(.caption.weight(.bold))
                        .tracking(0.8)
                        .foregroundStyle(BuildoseColor.signalOrange)
                }
                Spacer()
                StatusPill(status: (selectedSku?.isAvailable ?? product.isAvailable) ? "active" : "closed")
            }

            Text(product.name)
                .font(.title2.weight(.bold))
                .foregroundStyle(BuildoseColor.ink)

            if let tagline = product.tagline, !tagline.isEmpty {
                Text(tagline)
                    .font(.subheadline)
                    .foregroundStyle(BuildoseColor.inkMuted)
            }

            let activePrice = selectedSku?.pricePerUnit ?? product.startingPrice
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(activePrice)
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(BuildoseColor.ink)
                if activePrice != "Price on request" {
                    Text("/ \(selectedSku?.unit ?? product.unit)")
                        .font(.subheadline)
                        .foregroundStyle(BuildoseColor.inkMuted)
                }
            }
            .padding(.top, 2)

            if !product.shortDescription.isEmpty {
                Text(product.shortDescription)
                    .font(.subheadline)
                    .foregroundStyle(BuildoseColor.inkSecondary)
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, sectionHorizontalPadding)
    }

    private func galleryCarousel(height: CGFloat = 300) -> some View {
        ZStack(alignment: .bottomTrailing) {
            TabView(selection: $currentGalleryIndex) {
                if galleryUrls.isEmpty {
                    CachedAsyncImage(urlString: nil)
                        .frame(height: height)
                        .tag(0)
                } else {
                    ForEach(Array(galleryUrls.enumerated()), id: \.offset) { idx, url in
                        CachedAsyncImage(urlString: url, contentMode: .fill)
                            .frame(height: height)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                currentGalleryIndex = idx
                                showFullScreenGallery = true
                            }
                            .tag(idx)
                    }
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            .frame(height: height)
            .background(BuildoseColor.stone)

            if !galleryUrls.isEmpty {
                Button {
                    showFullScreenGallery = true
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BuildoseColor.ink)
                        .frame(width: 36, height: 36)
                        .background(BuildoseColor.cardSurface.opacity(0.92), in: Circle())
                        .overlay(Circle().strokeBorder(BuildoseColor.hairline, lineWidth: 0.75))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 10)
                .padding(.bottom, 10)
                .accessibilityLabel("View image in full screen")
            }
        }
        .onChange(of: selectedSkuIndex) { _, _ in
            currentGalleryIndex = 0
        }
    }

    private var variantSelector: some View {
        let axes = product.variantAxes()
        let activeAxisMap = product.axisValues(for: selectedSku)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("SPECIFICATIONS & OPTIONS")
                    .font(.caption.weight(.bold))
                    .tracking(0.6)
                    .foregroundStyle(BuildoseColor.inkMuted)
                Spacer()
                if let code = selectedSku?.skuCode, !code.isEmpty {
                    Button {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = code
                        #endif
                        BuildoseHaptics.notification(.success)
                        boqSuccessToast = "Copied SKU: \(code)"
                    } label: {
                        HStack(spacing: 4) {
                            Text("SKU: \(code)")
                                .font(.caption2.monospaced())
                            Image(systemName: "doc.on.doc")
                                .font(.caption2)
                        }
                        .foregroundStyle(BuildoseColor.inkMuted)
                        .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Copy SKU \(code)")
                }
            }

            if !axes.isEmpty {
                ForEach(axes) { axis in
                    let selectedValue = activeAxisMap[axis.key]
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(axis.label.uppercased())
                                .font(.caption.weight(.semibold))
                                .tracking(0.5)
                                .foregroundStyle(BuildoseColor.inkMuted)
                            Spacer()
                            if let selectedValue {
                                Text(selectedValue)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(BuildoseColor.ink)
                            }
                        }

                        VariantFlowLayout(spacing: 8) {
                            ForEach(axis.options) { option in
                                let isSelected = selectedValue?.lowercased() == option.value.lowercased()
                                let isCompatible = product.isAxisOptionCompatible(
                                    axisKey: axis.key,
                                    value: option.value,
                                    currentSku: selectedSku
                                )
                                Button {
                                    guard let nextIndex = product.bestSkuIndex(
                                        selectingAxis: axis.key,
                                        value: option.value,
                                        currentSku: selectedSku
                                    ) else { return }
                                    if reduceMotion {
                                        selectedSkuIndex = nextIndex
                                    } else {
                                        withAnimation(.snappy(duration: 0.18)) {
                                            selectedSkuIndex = nextIndex
                                        }
                                    }
                                    BuildoseHaptics.selection()
                                } label: {
                                    variantOptionChip(
                                        title: option.value,
                                        swatchHex: option.swatchColorHex,
                                        isSelected: isSelected,
                                        isCompatible: isCompatible
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(
                                    "\(axis.label): \(option.value)" +
                                        (isSelected ? ", selected" : (isCompatible ? "" : ", switches combination"))
                                )
                            }
                        }
                    }
                }
            } else {
                // Fallback when SKUs do not carry structured variant axes.
                VariantFlowLayout(spacing: 8) {
                    ForEach(Array(product.skus.enumerated()), id: \.element.id) { idx, sku in
                        let isSelected = idx == selectedSkuIndex
                        Button {
                            if reduceMotion {
                                selectedSkuIndex = idx
                            } else {
                                withAnimation(.snappy(duration: 0.18)) {
                                    selectedSkuIndex = idx
                                }
                            }
                            BuildoseHaptics.selection()
                        } label: {
                            variantOptionChip(
                                title: sku.variantLabel,
                                swatchHex: sku.swatchColorHex,
                                isSelected: isSelected,
                                isCompatible: sku.isAvailable
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, sectionHorizontalPadding)
    }

    private func variantOptionChip(
        title: String,
        swatchHex: String?,
        isSelected: Bool,
        isCompatible: Bool
    ) -> some View {
        HStack(spacing: 7) {
            if let hex = swatchHex, let color = Color(hexString: hex) {
                Circle()
                    .fill(color)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().strokeBorder(BuildoseColor.hairline, lineWidth: 0.75))
            }
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .medium).monospacedDigit())
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 40)
        .background(
            isSelected
                ? BuildoseColor.cardSurface
                : (isCompatible ? BuildoseColor.cardSurface : BuildoseColor.surfaceLow),
            in: RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous)
        )
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous)
                    .strokeBorder(BuildoseColor.signalOrange, lineWidth: 1.75)
            } else if isCompatible {
                RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous)
                    .strokeBorder(BuildoseColor.hairline, lineWidth: 1)
            } else {
                RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous)
                    .stroke(
                        BuildoseColor.hairline,
                        style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                    )
            }
        }
        .foregroundStyle(
            isSelected
                ? BuildoseColor.ink
                : (isCompatible ? BuildoseColor.ink : BuildoseColor.inkMuted)
        )
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private var specificationsSection: some View {
        let showHighlights = resolvedSpecs.count >= 2
        let tableSpecs = showHighlights ? Array(resolvedSpecs.dropFirst(4)) : resolvedSpecs

        return VStack(alignment: .leading, spacing: 10) {
            Text("Technical Specifications")
                .font(.headline)
                .padding(.horizontal, sectionHorizontalPadding)

            if showHighlights {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10),
                    ],
                    spacing: 10
                ) {
                    ForEach(resolvedSpecs.prefix(4)) { spec in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(spec.name.uppercased())
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(BuildoseColor.inkMuted)
                                .lineLimit(1)
                            Text(spec.displayValue)
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(BuildoseColor.ink)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(BuildoseColor.surfaceLow, in: RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))
                    }
                }
                .padding(.horizontal, sectionHorizontalPadding)
            }

            if !tableSpecs.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(tableSpecs.enumerated()), id: \.element.id) { idx, spec in
                        HStack {
                            Text(spec.name)
                                .font(.subheadline)
                                .foregroundStyle(BuildoseColor.inkMuted)
                            Spacer()
                            Text(spec.displayValue)
                                .font(.subheadline.weight(.medium).monospacedDigit())
                                .foregroundStyle(BuildoseColor.ink)
                                .multilineTextAlignment(.trailing)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        if idx < tableSpecs.count - 1 {
                            Divider().overlay(BuildoseColor.hairline)
                        }
                    }
                }
                .background(BuildoseColor.cardSurface, in: RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                        .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
                )
                .padding(.horizontal, sectionHorizontalPadding)
            }
        }
    }

    private var documentsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Specification Sheets")
                .font(.headline)
                .padding(.horizontal, sectionHorizontalPadding)

            VStack(spacing: 8) {
                ForEach(product.documents) { doc in
                    Button {
                        if let url = URL(string: doc.url) {
                            activeDocumentURL = url
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "doc.text.fill")
                                .font(.title3)
                                .foregroundStyle(BuildoseColor.blueprintTeal)
                                .frame(width: 38, height: 38)
                                .background(
                                    BuildoseColor.blueprintTealSoft,
                                    in: RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous)
                                )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(doc.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(BuildoseColor.ink)
                                    .lineLimit(1)
                                Text(doc.formattedSize)
                                    .font(.caption)
                                    .foregroundStyle(BuildoseColor.inkMuted)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(BuildoseColor.inkMuted)
                        }
                        .padding(12)
                        .background(BuildoseColor.cardSurface, in: RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                                .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, sectionHorizontalPadding)
        }
    }

    private var dealersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Authorized Dealers")
                .font(.headline)
                .padding(.horizontal, sectionHorizontalPadding)

            VStack(spacing: 8) {
                ForEach(product.dealers.prefix(5)) { dealer in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(dealer.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(BuildoseColor.ink)
                            Text([dealer.city, dealer.state].filter { !$0.isEmpty }.joined(separator: ", "))
                                .font(.caption)
                                .foregroundStyle(BuildoseColor.inkMuted)
                        }
                        Spacer()
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(BuildoseColor.blueprintTeal)
                    }
                    .padding(12)
                    .background(BuildoseColor.cardSurface, in: RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                            .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
                    )
                }
            }
            .padding(.horizontal, sectionHorizontalPadding)
        }
    }

    private var relatedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Explore Related")
                .font(.headline)
                .padding(.horizontal, BuildoseSpacing.md)

            Picker("Related Mode", selection: $relatedMode) {
                ForEach(RelatedFilterMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, BuildoseSpacing.md)
            .onChange(of: relatedMode) { _, _ in
                Task { await loadRelated() }
            }

            if !relatedProducts.isEmpty {
                LazyVGrid(columns: relatedColumns, spacing: 12) {
                    ForEach(relatedProducts) { item in
                        NavigationLink {
                            ProductDetailView(product: item)
                        } label: {
                            MaterialCardView(
                                product: item,
                                isSaved: env.savedProductIds.contains(item.id),
                                isComparing: env.compareProducts.contains(where: { $0.id == item.id }),
                                onToggleSave: { Task { await env.toggleSaved(productId: item.id) } },
                                onToggleCompare: { env.toggleCompare(product: item) }
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
                .padding(.vertical, 4)
            }
        }
    }

    private var bottomActionBar: some View {
        HStack(spacing: 12) {
            Button {
                env.toggleCompare(product: product)
            } label: {
                let isComparing = env.compareProducts.contains(where: { $0.id == product.id })
                Image(systemName: isComparing ? "checkmark.circle.fill" : "square.on.square")
                    .font(.headline)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(.bordered)
            .tint(BuildoseColor.ink)
            .accessibilityLabel(
                env.compareProducts.contains(where: { $0.id == product.id })
                    ? "Remove \(product.name) from compare"
                    : "Compare \(product.name)"
            )

            Button {
                if env.auth.isAuthenticated {
                    showAddToBoqSheet = true
                } else {
                    Task { await env.auth.signIn() }
                }
            } label: {
                Label(env.auth.isAuthenticated ? "Add to Project BOQ" : "Sign in to Add to BOQ", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(BuildoseColor.signalOrange)
            .disabled(selectedSku == nil && env.auth.isAuthenticated)
        }
        .padding(.horizontal, BuildoseSpacing.md)
        .padding(.vertical, 10)
        .background(.bar)
        .overlay(alignment: .top) {
            Divider().overlay(BuildoseColor.hairline)
        }
    }

    private func loadRelated() async {
        if let items = try? await env.catalogRepository.fetchRelatedProducts(productId: product.id, mode: relatedMode) {
            relatedProducts = items
        }
    }
}

private struct VariantFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0, currentX + size.width > maxWidth {
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }
            usedWidth = max(usedWidth, currentX + size.width)
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: min(usedWidth, maxWidth), height: currentY + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX, currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += lineHeight + spacing
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: currentX, y: currentY), proposal: ProposedViewSize(size))
            currentX += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

struct AddToBoqSheet: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss

    let product: ProductItem
    let sku: ProductSkuOption
    let onSuccess: (String) -> Void

    @State private var projects: [ProjectSummary] = []
    @State private var selectedProjectId: String?
    @State private var quantity: Double = 1
    @State private var note = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Material") {
                    Text(product.name).font(.subheadline.weight(.semibold))
                    HStack {
                        Text(sku.variantLabel).foregroundStyle(BuildoseColor.inkMuted)
                        Spacer()
                        Text(sku.pricePerUnit).monospacedDigit().fontWeight(.semibold)
                    }
                    .font(.caption)
                }

                Section("Project") {
                    if projects.isEmpty {
                        ProgressView("Loading projects…")
                    } else {
                        Picker("Select Project", selection: $selectedProjectId) {
                            ForEach(projects) { project in
                                Text(project.name).tag(Optional(project.id))
                            }
                        }
                    }
                }

                Section("Quantity & Note") {
                    Stepper(value: $quantity, in: 1 ... 10000, step: 1) {
                        HStack {
                            Text("Quantity")
                            Spacer()
                            Text("\(Int(quantity)) \(sku.unit)")
                                .monospacedDigit()
                                .fontWeight(.semibold)
                        }
                    }
                    TextField("Takeoff note (optional)", text: $note)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(BuildoseColor.danger)
                    }
                }
            }
            .navigationTitle("Add to BOQ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        Task { await submit() }
                    }
                    .disabled(selectedProjectId == nil || isSubmitting)
                    .fontWeight(.semibold)
                }
            }
            .task {
                if !env.cachedProjects.isEmpty {
                    projects = env.cachedProjects
                    selectedProjectId = projects.first?.id
                }
                if let fetched = try? await env.projectsRepository.fetchProjects() {
                    projects = fetched
                    env.cachedProjects = fetched
                    if selectedProjectId == nil {
                        selectedProjectId = fetched.first?.id
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func submit() async {
        guard let projectId = selectedProjectId else { return }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }
        do {
            try await env.catalogRepository.addProjectSku(
                projectId: projectId,
                productSkuId: sku.id,
                quantity: quantity,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            BuildoseHaptics.notification(.success)
            onSuccess("Added to project BOQ")
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#if DEBUG
#Preview("ProductDetailView") {
    NavigationStack {
        ProductDetailView(product: PreviewFixtures.sampleProduct)
    }
    .environment(PreviewFixtures.makeEnvironment())
}

#Preview("AddToBoqSheet") {
    AddToBoqSheet(
        product: PreviewFixtures.sampleProduct,
        sku: PreviewFixtures.sampleSkus[0],
        onSuccess: { _ in }
    )
    .environment(PreviewFixtures.makeEnvironment())
}
#endif
