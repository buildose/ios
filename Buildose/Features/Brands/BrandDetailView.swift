import SwiftUI

struct BrandDetailView: View {
    @Environment(AppEnvironment.self) private var env
    let brand: BrandSummary

    @State private var detail: BrandDetailData?
    @State private var products: [ProductItem] = []
    @State private var endCursor: String?
    @State private var hasNextPage = false
    @State private var isLoading = false
    @State private var isLoadingMore = false
    @State private var errorMessage: String?

    private let columns = [
        GridItem(.adaptive(minimum: 168, maximum: 260), spacing: 12),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BuildoseSpacing.lg) {
                headerSection

                if let dealers = detail?.dealers, !dealers.isEmpty {
                    dealersSection(dealers)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Products")
                        .font(.headline)
                        .padding(.horizontal, BuildoseSpacing.md)

                    if isLoading && products.isEmpty {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 32)
                    } else if let errorMessage, products.isEmpty {
                        ContentUnavailableView {
                            Label("Unable to Load Brand", systemImage: "exclamationmark.triangle")
                        } description: {
                            Text(errorMessage)
                        } actions: {
                            Button("Try Again") { Task { await load() } }
                                .buttonStyle(.borderedProminent)
                                .tint(BuildoseColor.signalOrange)
                        }
                    } else if products.isEmpty {
                        ContentUnavailableView(
                            "No Products Listed",
                            systemImage: "shippingbox",
                            description: Text("No catalog items are currently available for \(brand.name).")
                        )
                    } else {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(products) { product in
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
                        .padding(.horizontal, BuildoseSpacing.md)

                        if isLoadingMore {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                    }
                }
            }
            .padding(.bottom, BuildoseSpacing.xl)
        }
        .background(BuildoseColor.paper)
        .navigationTitle(detail?.name ?? brand.name)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let cover = detail?.coverImageUrl ?? brand.coverImageUrl, !cover.isEmpty {
                CachedAsyncImage(urlString: cover)
                    .frame(height: 160)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
            }

            HStack(spacing: 12) {
                CachedAsyncImage(
                    urlString: detail?.logoUrl ?? brand.logoUrl,
                    contentMode: .fit,
                    placeholderColor: BuildoseColor.surfaceLow
                )
                .frame(width: 56, height: 56)
                .padding(6)
                .background(BuildoseColor.cardSurface, in: RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous)
                        .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(detail?.name ?? brand.name)
                            .font(.title3.weight(.bold))
                        if detail?.isVerified ?? brand.isVerified {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(BuildoseColor.blueprintTeal)
                        }
                    }
                    if let website = detail?.website, let url = URL(string: website) {
                        Link(website, destination: url)
                            .font(.caption)
                            .foregroundStyle(BuildoseColor.signalOrange)
                    }
                }
            }

            if let desc = detail?.description ?? (brand.tagline.isEmpty ? nil : brand.tagline) {
                Text(desc)
                    .font(.subheadline)
                    .foregroundStyle(BuildoseColor.inkSecondary)
            }
        }
        .padding(.horizontal, BuildoseSpacing.md)
        .padding(.top, 8)
    }

    private func dealersSection(_ dealers: [ProductDealerItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Authorized Dealers (\(dealers.count))")
                .font(.headline)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(dealers) { dealer in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(dealer.name)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(BuildoseColor.ink)
                            Text([dealer.city, dealer.state].filter { !$0.isEmpty }.joined(separator: ", "))
                                .font(.caption2)
                                .foregroundStyle(BuildoseColor.inkMuted)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(BuildoseColor.cardSurface, in: RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous)
                                .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
                        )
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            if let fetched = try await env.catalogRepository.fetchBrandDetail(id: brand.id) {
                detail = fetched
                products = fetched.products
                hasNextPage = fetched.hasNextPage
                endCursor = fetched.endCursor
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadMore() async {
        guard let endCursor, !isLoadingMore else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        if let fetched = try? await env.catalogRepository.fetchBrandDetail(id: brand.id, after: endCursor) {
            let existing = Set(products.map(\.id))
            products.append(contentsOf: fetched.products.filter { !existing.contains($0.id) })
            hasNextPage = fetched.hasNextPage
            self.endCursor = fetched.endCursor
        }
    }
}

#if DEBUG
#Preview("BrandDetailView") {
    NavigationStack {
        BrandDetailView(brand: PreviewFixtures.sampleBrand)
    }
    .environment(PreviewFixtures.makeEnvironment())
}
#endif
