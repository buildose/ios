import SwiftUI

struct HomeView: View {
    @Environment(AppEnvironment.self) private var env
    let onSelectCategory: (CatalogCategory) -> Void
    let onSelectBrand: (BrandSummary) -> Void
    let onExploreCatalog: () -> Void

    @State private var categories: [CatalogCategory] = []
    @State private var brands: [BrandSummary] = []
    @State private var dealers: [ProductDealerItem] = []
    @State private var featuredProducts: [ProductItem] = []
    @State private var newProducts: [ProductItem] = []
    @State private var forYouProducts: [ProductItem] = []
    @State private var discovery = HomeDiscoveryData()
    @State private var activeWebURL: URL?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showLocationSheet = false
    @State private var customPin = ""

    private var serviceCities: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for dealer in dealers {
            let label = [dealer.city, dealer.state]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: ", ")
            guard !label.isEmpty, seen.insert(label.lowercased()).inserted else { continue }
            result.append(label)
        }
        return result.sorted()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BuildoseSpacing.lg) {
                    locationBar
                    searchPromptBar
                    heroBanner

                    if let errorMessage, categories.isEmpty, featuredProducts.isEmpty {
                        ContentUnavailableView {
                            Label("Unable to Load", systemImage: "wifi.exclamationmark")
                        } description: {
                            Text(errorMessage)
                        } actions: {
                            Button("Try Again") { Task { await load() } }
                                .buttonStyle(.borderedProminent)
                                .tint(BuildoseColor.signalOrange)
                        }
                        .padding(.top, 24)
                    } else {
                        if !categories.isEmpty {
                            categoriesSection
                        }
                        if !featuredProducts.isEmpty {
                            featuredSection
                        }
                        if !newProducts.isEmpty {
                            newArrivalsSection
                        }
                        if !discovery.styleCollections.isEmpty {
                            styleCollectionsSection
                        }
                        if !discovery.topics.isEmpty {
                            topicsSection
                        }
                        if !forYouProducts.isEmpty {
                            forYouSection
                        }
                        if !discovery.brandVideos.isEmpty {
                            brandVideosSection
                        }
                        if !brands.isEmpty {
                            brandsSection
                        }
                        if !discovery.upcomingEvents.isEmpty {
                            upcomingEventsSection
                        }
                        if !discovery.activeCompetitions.isEmpty {
                            competitionsSection
                        }
                        if !dealers.isEmpty {
                            dealersSection
                        }
                    }

                    shortlistCard
                }
                .padding(.bottom, BuildoseSpacing.xl)
            }
            .background(BuildoseColor.paper)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    BuildoseWordmark(height: 22)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        IdeaBoardsView()
                    } label: {
                        Image(systemName: "bookmark.circle")
                            .font(.title3)
                            .foregroundStyle(BuildoseColor.ink)
                    }
                    .accessibilityLabel("Saved Boards")
                }
            }
            .refreshable {
                await load()
            }
            .task {
                if categories.isEmpty {
                    await load()
                }
            }
            .sheet(isPresented: $showLocationSheet) {
                locationPickerSheet
            }
            .sheet(isPresented: Binding(
                get: { activeWebURL != nil },
                set: { if !$0 { activeWebURL = nil } }
            )) {
                if let url = activeWebURL {
                    #if canImport(SafariServices)
                    SafariSheetView(url: url)
                    #else
                    Link("Open Link", destination: url)
                    #endif
                }
            }
        }
    }

    private var locationBar: some View {
        Button {
            showLocationSheet = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BuildoseColor.signalOrange)
                Text("Delivering to")
                    .font(.caption)
                    .foregroundStyle(BuildoseColor.inkMuted)
                Text(env.selectedLocation)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BuildoseColor.ink)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(BuildoseColor.inkMuted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(BuildoseColor.cardSurface, in: RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                    .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, BuildoseSpacing.md)
        .padding(.top, 4)
    }

    private var searchPromptBar: some View {
        Button(action: onExploreCatalog) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.subheadline)
                    .foregroundStyle(BuildoseColor.inkMuted)
                Text("Search materials, brands, SKUs…")
                    .font(.subheadline)
                    .foregroundStyle(BuildoseColor.inkMuted)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(BuildoseColor.cardSurface, in: RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                    .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, BuildoseSpacing.md)
        .accessibilityLabel("Search catalog materials, brands, or SKUs")
    }

    private var heroBanner: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("ARCHITECTURAL SPECIFICATION")
                .font(.caption2.weight(.bold))
                .tracking(1.1)
                .foregroundStyle(BuildoseColor.terracotta)

            Text("Source building materials with spec-grade precision.")
                .font(.title2.weight(.bold))
                .foregroundStyle(BuildoseColor.bandInk)
                .fixedSize(horizontal: false, vertical: true)

            Text("Explore verified brands, compare technical finishes, pin SKUs to BOQs, and request dealer quotes in one workspace.")
                .font(.subheadline)
                .foregroundStyle(BuildoseColor.bandMute)

            HStack(spacing: 10) {
                Button(action: onExploreCatalog) {
                    Label("Explore Catalog", systemImage: "arrow.right")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(BuildoseColor.terracotta)

                if !env.auth.isAuthenticated {
                    Button {
                        Task { await env.auth.signIn() }
                    } label: {
                        Text("Sign In")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(BuildoseColor.bandInk)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [BuildoseColor.obsidian, BuildoseColor.bandSurface],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: BuildoseRadius.lg, style: .continuous)
        )
        .padding(.horizontal, BuildoseSpacing.md)
    }

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Trade Categories")
                    .font(.headline)
                    .foregroundStyle(BuildoseColor.ink)
                Spacer()
                Button("See All", action: onExploreCatalog)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(BuildoseColor.signalOrange)
            }
            .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(categories) { category in
                        Button {
                            onSelectCategory(category)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                CachedAsyncImage(urlString: category.imageUrl)
                                    .frame(width: 112, height: 84)
                                    .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))
                                Text(category.name)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(BuildoseColor.ink)
                                    .lineLimit(1)
                                    .frame(width: 112, alignment: .leading)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var featuredSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Featured Materials")
                    .font(.headline)
                    .foregroundStyle(BuildoseColor.ink)
                Spacer()
                if isLoading {
                    ProgressView().scaleEffect(0.8)
                }
            }
            .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(featuredProducts) { product in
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
                            .frame(width: 184)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var newArrivalsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("New Arrivals")
                    .font(.headline)
                    .foregroundStyle(BuildoseColor.ink)
                Spacer()
                Button("See All", action: onExploreCatalog)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(BuildoseColor.signalOrange)
            }
            .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(newProducts) { product in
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
                            .frame(width: 184)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var dealersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Authorized Supply Dealers")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(dealers.prefix(12)) { dealer in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Text(dealer.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(BuildoseColor.ink)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.caption)
                                    .foregroundStyle(BuildoseColor.blueprintTeal)
                            }
                            let location = [dealer.city, dealer.state]
                                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                                .filter { !$0.isEmpty }
                                .joined(separator: ", ")
                            if !location.isEmpty {
                                Label(location, systemImage: "mappin.and.ellipse")
                                    .font(.caption)
                                    .foregroundStyle(BuildoseColor.inkMuted)
                                    .lineLimit(1)
                            }
                        }
                        .padding(12)
                        .frame(width: 210, alignment: .leading)
                        .background(BuildoseColor.cardSurface, in: RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                                .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
                        )
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var styleCollectionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Style Collections")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(discovery.styleCollections) { collection in
                        VStack(alignment: .leading, spacing: 8) {
                            CachedAsyncImage(urlString: collection.coverImageUrl)
                                .frame(width: 210, height: 126)
                                .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(collection.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(BuildoseColor.ink)
                                    .lineLimit(1)
                                if !collection.brandName.isEmpty {
                                    Text(collection.brandName)
                                        .font(.caption)
                                        .foregroundStyle(BuildoseColor.inkMuted)
                                        .lineLimit(1)
                                }
                            }
                            .frame(width: 210, alignment: .leading)
                        }
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var topicsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Discover Topics")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(discovery.topics) { topic in
                        VStack(alignment: .leading, spacing: 8) {
                            CachedAsyncImage(urlString: topic.coverImageUrl)
                                .frame(width: 176, height: 112)
                                .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(topic.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(BuildoseColor.ink)
                                    .lineLimit(1)
                                Text(topic.axis.capitalized)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(BuildoseColor.signalOrange)
                                    .lineLimit(1)
                            }
                            .frame(width: 176, alignment: .leading)
                        }
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var brandVideosSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Brand Videos")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(discovery.brandVideos) { video in
                        Button {
                            if let url = URL(string: video.youtubeUrl) {
                                activeWebURL = url
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                ZStack {
                                    CachedAsyncImage(urlString: video.thumbnailUrl)
                                        .frame(width: 232, height: 130)
                                        .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: 40))
                                        .foregroundStyle(.white.opacity(0.95))
                                        .shadow(color: .black.opacity(0.35), radius: 6)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(video.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(BuildoseColor.ink)
                                        .lineLimit(1)
                                    Text(video.brandName)
                                        .font(.caption)
                                        .foregroundStyle(BuildoseColor.inkMuted)
                                        .lineLimit(1)
                                }
                                .frame(width: 232, alignment: .leading)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var upcomingEventsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Upcoming Events")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(discovery.upcomingEvents) { event in
                        Button {
                            if let urlStr = event.eventUrl, let url = URL(string: urlStr) {
                                activeWebURL = url
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(event.startsAtLabel)
                                    .font(.caption2.weight(.bold).monospacedDigit())
                                    .foregroundStyle(BuildoseColor.signalOrange)
                                Text(event.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(BuildoseColor.ink)
                                    .lineLimit(2)
                                if let location = event.location, !location.isEmpty {
                                    Label(location, systemImage: "mappin.and.ellipse")
                                        .font(.caption)
                                        .foregroundStyle(BuildoseColor.inkMuted)
                                        .lineLimit(1)
                                }
                            }
                            .padding(14)
                            .frame(width: 236, alignment: .leading)
                            .background(
                                BuildoseColor.cardSurface,
                                in: RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                                    .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var competitionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Competitions & Awards")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(discovery.activeCompetitions) { item in
                        Button {
                            if let urlStr = item.entryUrl, let url = URL(string: urlStr) {
                                activeWebURL = url
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(item.kind.uppercased())
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(BuildoseColor.blueprintTeal)
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(BuildoseColor.ink)
                                    .lineLimit(2)
                                HStack {
                                    Text("Closes \(item.closesAtLabel)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(BuildoseColor.inkMuted)
                                    if let prize = item.prize, !prize.isEmpty {
                                        Spacer()
                                        Text(prize)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(BuildoseColor.ink)
                                            .lineLimit(1)
                                    }
                                }
                            }
                            .padding(14)
                            .frame(width: 248, alignment: .leading)
                            .background(
                                BuildoseColor.cardSurface,
                                in: RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                                    .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var brandsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Verified Brands")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(brands.prefix(12)) { brand in
                        NavigationLink {
                            BrandDetailView(brand: brand)
                        } label: {
                            VStack(spacing: 8) {
                                CachedAsyncImage(
                                    urlString: brand.logoUrl ?? brand.coverImageUrl,
                                    contentMode: .fit,
                                    placeholderColor: BuildoseColor.surfaceLow
                                )
                                .frame(width: 96, height: 52)
                                .padding(8)
                                .background(
                                    BuildoseColor.cardSurface,
                                    in: RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous)
                                        .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
                                )

                                HStack(spacing: 3) {
                                    Text(brand.name)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(BuildoseColor.ink)
                                        .lineLimit(1)
                                    if brand.isVerified {
                                        Image(systemName: "checkmark.seal.fill")
                                            .font(.caption2)
                                            .foregroundStyle(BuildoseColor.blueprintTeal)
                                    }
                                }
                                .frame(width: 112)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var forYouSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recommended For You")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(forYouProducts) { product in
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
                            .frame(width: 184)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private var shortlistCard: some View {
        NavigationLink {
            IdeaBoardsView()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "bookmark.fill")
                    .font(.title3)
                    .foregroundStyle(BuildoseColor.signalOrange)
                    .frame(width: 44, height: 44)
                    .background(BuildoseColor.accentSoft, in: RoundedRectangle(cornerRadius: BuildoseRadius.sm, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Saved Shortlist & Boards")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BuildoseColor.ink)
                    Text("\(env.savedProductIds.count) saved material\(env.savedProductIds.count == 1 ? "" : "s") ready for specification")
                        .font(.caption)
                        .foregroundStyle(BuildoseColor.inkMuted)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BuildoseColor.inkMuted)
            }
            .padding(14)
            .background(BuildoseColor.cardSurface, in: RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                    .strokeBorder(BuildoseColor.hairline, lineWidth: 0.75)
            )
            .padding(.horizontal, BuildoseSpacing.md)
        }
        .buttonStyle(.plain)
    }

    private var locationPickerSheet: some View {
        NavigationStack {
            List {
                Section("Enter Site PIN Code") {
                    HStack {
                        TextField("e.g. 560001", text: $customPin)
                            .keyboardType(.numberPad)
                        Button("Apply") {
                            let trimmed = customPin.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !trimmed.isEmpty {
                                env.selectedLocation = "PIN · \(trimmed)"
                                showLocationSheet = false
                            }
                        }
                        .fontWeight(.semibold)
                        .foregroundStyle(BuildoseColor.signalOrange)
                    }
                }
                Section("Dealer Service Cities") {
                    if serviceCities.isEmpty {
                        Text("Enter your site PIN code above to check local dealer coverage.")
                            .font(.caption)
                            .foregroundStyle(BuildoseColor.inkMuted)
                    } else {
                        ForEach(serviceCities, id: \.self) { city in
                            Button {
                                env.selectedLocation = city
                                showLocationSheet = false
                            } label: {
                                HStack {
                                    Text(city)
                                        .foregroundStyle(BuildoseColor.ink)
                                    Spacer()
                                    if env.selectedLocation == city {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(BuildoseColor.signalOrange)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Delivery Location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { showLocationSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            async let filtersTask = env.catalogRepository.fetchFilters()
            async let productsTask = env.catalogRepository.fetchProductsSearch(featured: true, sortBy: .featured, first: 16)
            async let newestTask: PageResult<ProductItem>? = try? await env.catalogRepository.fetchProductsSearch(
                sortBy: .newest,
                first: 12
            )
            async let forYouTask: PageResult<ProductItem>? = try? await env.catalogRepository.fetchForYou(first: 12)
            async let discoveryTask: HomeDiscoveryData? = try? await env.catalogRepository.fetchHomeDiscovery()
            let (filters, productsPage, newestPage, forYouPage, fetchedDiscovery) =
                try await (filtersTask, productsTask, newestTask, forYouTask, discoveryTask)
            categories = filters.categories
            brands = filters.brands
            dealers = filters.dealers
            featuredProducts = productsPage.items
            newProducts = newestPage?.items ?? []
            forYouProducts = forYouPage?.items ?? []
            if let fetchedDiscovery { discovery = fetchedDiscovery }
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }
}

#if DEBUG
#Preview("HomeView") {
    HomeView(
        onSelectCategory: { _ in },
        onSelectBrand: { _ in },
        onExploreCatalog: {}
    )
    .environment(PreviewFixtures.makeEnvironment())
}
#endif
