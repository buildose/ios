import Foundation

struct CatalogFiltersResult: Sendable {
    let categories: [CatalogCategory]
    let brands: [BrandSummary]
    let dealers: [ProductDealerItem]
}

final class CatalogRepository: Sendable {
    private let client: GraphQLClient

    init(client: GraphQLClient) {
        self.client = client
    }

    func fetchFilters() async throws -> CatalogFiltersResult {
        let data = try await client.execute(query: GraphQLQueries.getCatalogFilters)
        let categories = data.dictArray("categories").map { raw -> CatalogCategory in
            let children = raw.dictArray("childCategories").map { child in
                CatalogCategory(
                    id: child.str("id") ?? UUID().uuidString,
                    name: child.str("name") ?? "Category",
                    slug: child.str("slug") ?? "",
                    isRoot: false,
                    imageUrl: child.str("imageUrl")
                )
            }
            return CatalogCategory(
                id: raw.str("id") ?? UUID().uuidString,
                name: raw.str("name") ?? "Category",
                slug: raw.str("slug") ?? "",
                isRoot: true,
                imageUrl: raw.str("imageUrl"),
                children: children
            )
        }
        let brands = data.dictArray("brands").map { raw in
            BrandSummary(
                id: raw.str("id") ?? UUID().uuidString,
                name: raw.str("name") ?? "Brand",
                slug: raw.str("slug") ?? "",
                tagline: raw.str("description") ?? "Verified Architectural Brand",
                isVerified: (raw.str("status") ?? "").lowercased() == "active",
                logoUrl: raw.str("logoUrl"),
                coverImageUrl: raw.str("coverImageUrl")
            )
        }
        let dealers = data.dictArray("dealers").map { raw in
            ProductDealerItem(
                id: raw.str("id") ?? UUID().uuidString,
                name: raw.str("name") ?? "Dealer",
                city: raw.str("city") ?? "",
                state: raw.str("state") ?? "",
                brandNames: raw.dictArray("brands").compactMap { $0.str("name") }
            )
        }
        return CatalogFiltersResult(categories: categories, brands: brands, dealers: dealers)
    }

    func fetchProducts(
        categoryId: String? = nil,
        brandId: String? = nil,
        search: String? = nil,
        first: Int = 30,
        after: String? = nil
    ) async throws -> PageResult<ProductItem> {
        let data = try await client.execute(
            query: GraphQLQueries.getProducts,
            variables: [
                "categoryId": categoryId,
                "brandId": brandId,
                "search": search?.isEmpty == true ? nil : search,
                "first": first,
                "after": after,
            ]
        )
        return Self.parseProductConnection(data.dict("products"))
    }

    func fetchProductsSearch(
        categoryId: String? = nil,
        brandId: String? = nil,
        search: String? = nil,
        featured: Bool? = nil,
        colorFamily: String? = nil,
        swatchColors: [String] = [],
        sortBy: ProductSortOption = .relevance,
        specFilters: [String: [String]] = [:],
        first: Int = 30,
        after: String? = nil
    ) async throws -> PageResult<ProductItem> {
        let formattedFilters: [[String: Any]]? = specFilters.isEmpty ? nil : specFilters.compactMap { key, values in
            guard !values.isEmpty else { return nil }
            return ["key": key, "values": values]
        }
        let data = try await client.execute(
            query: GraphQLQueries.getProductsSearch,
            variables: [
                "categoryId": categoryId,
                "brandId": brandId,
                "search": search?.isEmpty == true ? nil : search,
                "featured": featured,
                "colorFamily": colorFamily?.isEmpty == true ? nil : colorFamily,
                "swatchColors": swatchColors.isEmpty ? nil : swatchColors,
                "sortBy": sortBy.graphQLValue,
                "specFilters": formattedFilters,
                "first": first,
                "after": after,
            ]
        )
        return Self.parseProductConnection(data.dict("productsSearch"))
    }

    func fetchCatalogFacets(
        categoryId: String? = nil,
        brandId: String? = nil,
        search: String? = nil
    ) async throws -> [CatalogFacet] {
        let data = try await client.execute(
            query: GraphQLQueries.getCatalogFacets,
            variables: [
                "categoryId": categoryId,
                "brandId": brandId,
                "search": search?.isEmpty == true ? nil : search,
            ]
        )
        return data.dictArray("catalogFacets").compactMap { raw in
            guard let key = raw.str("key"), raw.bool("isFilterable", default: true) else { return nil }
            let values = raw.strArray("values")
            guard !values.isEmpty else { return nil }
            return CatalogFacet(
                key: key,
                label: raw.str("label") ?? raw.str("name") ?? key,
                unit: raw.str("unit"),
                isFilterable: true,
                values: values
            )
        }
    }

    func fetchBrandDetail(id: String, first: Int = 30, after: String? = nil) async throws -> BrandDetailData? {
        let data = try await client.execute(
            query: GraphQLQueries.getBrandDetail,
            variables: ["id": id, "first": first, "after": after]
        )
        guard let raw = data.dict("brand") else { return nil }
        let dealers = raw.dictArray("dealers").map { d in
            ProductDealerItem(
                id: d.str("id") ?? UUID().uuidString,
                name: d.str("name") ?? "Authorized Dealer",
                city: d.str("city") ?? "",
                state: d.str("state") ?? ""
            )
        }
        let productsPage = Self.parseProductConnection(raw.dict("products"))
        return BrandDetailData(
            id: raw.str("id") ?? id,
            name: raw.str("name") ?? "Brand",
            slug: raw.str("slug") ?? "",
            description: raw.str("description"),
            isVerified: (raw.str("status") ?? "").lowercased() == "active",
            logoUrl: raw.str("logoUrl"),
            coverImageUrl: raw.str("coverImageUrl"),
            website: raw.str("website"),
            dealers: dealers,
            products: productsPage.items,
            hasNextPage: productsPage.hasNextPage,
            endCursor: productsPage.endCursor
        )
    }

    func fetchProductsByIds(_ ids: [String]) async throws -> [ProductItem] {
        guard !ids.isEmpty else { return [] }
        let data = try await client.execute(
            query: GraphQLQueries.getProductsByIds,
            variables: ["ids": ids, "first": min(ids.count, 100)]
        )
        return Self.parseProductConnection(data.dict("productsByIds")).items
    }

    func fetchFavoriteProductIds() async throws -> Set<String> {
        let data = try await client.execute(
            query: GraphQLQueries.getFavoriteProducts,
            variables: ["first": 100]
        )
        let ids = data.dict("favoriteProducts")?.dictArray("nodes").compactMap { $0.str("id") } ?? []
        return Set(ids)
    }

    func fetchForYou(first: Int = 20, after: String? = nil) async throws -> PageResult<ProductItem> {
        let data = try await client.execute(
            query: GraphQLQueries.getForYou,
            variables: ["first": first, "after": after]
        )
        return Self.parseProductConnection(data.dict("forYou"))
    }

    func fetchProductDetail(id: String) async throws -> ProductItem? {
        let data = try await client.execute(
            query: GraphQLQueries.getProductDetail,
            variables: ["id": id]
        )
        guard let raw = data.dict("product") else { return nil }
        return Self.parseProduct(raw, detailed: true)
    }

    func fetchRelatedProducts(productId: String, mode: RelatedFilterMode = .similar) async throws -> [ProductItem] {
        let data = try await client.execute(
            query: GraphQLQueries.getRelatedProducts,
            variables: [
                "productId": productId,
                "mode": mode.rawValue,
                "first": 12,
            ]
        )
        return data.dict("relatedProducts")?.dictArray("nodes").map { Self.parseProduct($0, detailed: false) } ?? []
    }

    func fetchHomeDiscovery() async throws -> HomeDiscoveryData {
        let data = try await client.execute(query: GraphQLQueries.getHomeDiscovery)
        let collections = data.dictArray("styleCollections").map { raw in
            let brand = raw.dict("brand")
            return StyleCollectionItem(
                id: raw.str("id") ?? UUID().uuidString,
                name: raw.str("name") ?? "Collection",
                description: raw.str("description"),
                coverImageUrl: raw.str("coverImageUrl"),
                brandName: brand?.str("name") ?? "",
                brandId: brand?.str("id")
            )
        }
        let topics = data.dictArray("topics").map { raw in
            TopicItem(
                id: raw.str("id") ?? UUID().uuidString,
                title: raw.str("title") ?? "Topic",
                slug: raw.str("slug") ?? "",
                axis: raw.str("axis") ?? "",
                coverImageUrl: raw.str("coverImageUrl")
            )
        }
        let videos = data.dictArray("brandVideos").map { raw in
            BrandVideoItem(
                id: raw.str("id") ?? UUID().uuidString,
                title: raw.str("title") ?? "Video",
                videoType: raw.str("videoType"),
                youtubeUrl: raw.str("youtubeUrl") ?? "",
                brandName: raw.dict("brand")?.str("name") ?? ""
            )
        }
        let events = data.dictArray("upcomingEvents").map { raw in
            EventItem(
                id: raw.str("id") ?? UUID().uuidString,
                title: raw.str("title") ?? "Event",
                slug: raw.str("slug") ?? "",
                description: raw.str("description"),
                location: raw.str("location"),
                eventUrl: raw.str("eventUrl"),
                coverImageUrl: raw.str("coverImageUrl"),
                startsAtLabel: BuildoseFormatters.isoDateLabel(raw.str("startsAt"))
            )
        }
        let competitions = data.dictArray("activeCompetitions").map { raw in
            CompetitionItem(
                id: raw.str("id") ?? UUID().uuidString,
                title: raw.str("title") ?? "Competition",
                slug: raw.str("slug") ?? "",
                description: raw.str("description"),
                kind: raw.str("kind") ?? "competition",
                prize: raw.str("prize"),
                entryUrl: raw.str("entryUrl"),
                coverImageUrl: raw.str("coverImageUrl"),
                closesAtLabel: BuildoseFormatters.isoDateLabel(raw.str("submissionsCloseAt"))
            )
        }
        return HomeDiscoveryData(
            styleCollections: collections,
            topics: topics,
            brandVideos: videos,
            upcomingEvents: events,
            activeCompetitions: competitions
        )
    }

    func fetchIdeaBoards(projectId: String? = nil) async throws -> [IdeaBoard] {
        let data = try await client.execute(
            query: GraphQLQueries.getIdeaBoards,
            variables: ["projectId": projectId]
        )
        return data.dictArray("ideaBoards").map(Self.parseIdeaBoard)
    }

    func fetchIdeaBoard(id: String) async throws -> IdeaBoard? {
        let data = try await client.execute(
            query: GraphQLQueries.getIdeaBoard,
            variables: ["id": id]
        )
        guard let raw = data.dict("ideaBoard") else { return nil }
        return Self.parseIdeaBoard(raw)
    }

    func createIdeaBoard(name: String, description: String? = nil, projectId: String? = nil) async throws -> IdeaBoard {
        var input: [String: Any] = ["name": name]
        if let description, !description.isEmpty { input["description"] = description }
        if let projectId, !projectId.isEmpty { input["projectId"] = projectId }
        let data = try await client.execute(
            query: GraphQLQueries.createIdeaBoard,
            variables: ["input": input]
        )
        guard let payload = data.dict("createIdeaBoard"),
              payload.bool("success", default: false),
              let rawBoard = payload.dict("ideaBoard") else {
            let errors = data.dict("createIdeaBoard")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Could not create board."] : errors)
        }
        return Self.parseIdeaBoard(rawBoard)
    }

    func renameIdeaBoard(id: String, name: String) async throws -> IdeaBoard {
        let data = try await client.execute(
            query: GraphQLQueries.renameIdeaBoard,
            variables: ["input": ["id": id, "name": name]]
        )
        guard let payload = data.dict("renameIdeaBoard"),
              payload.bool("success", default: false),
              let rawBoard = payload.dict("ideaBoard") else {
            let errors = data.dict("renameIdeaBoard")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Could not rename board."] : errors)
        }
        return Self.parseIdeaBoard(rawBoard)
    }

    func deleteIdeaBoard(id: String) async throws {
        let data = try await client.execute(
            query: GraphQLQueries.deleteIdeaBoard,
            variables: ["input": ["id": id]]
        )
        guard let payload = data.dict("deleteIdeaBoard"), payload.bool("success", default: false) else {
            let errors = data.dict("deleteIdeaBoard")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Could not delete board."] : errors)
        }
    }

    func addProductToBoard(boardId: String, productId: String) async throws -> IdeaBoard {
        let data = try await client.execute(
            query: GraphQLQueries.addProductToBoard,
            variables: ["input": ["boardId": boardId, "productId": productId]]
        )
        guard let payload = data.dict("addProductToBoard"),
              payload.bool("success", default: false),
              let rawBoard = payload.dict("ideaBoard") else {
            let errors = data.dict("addProductToBoard")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Could not add product to board."] : errors)
        }
        return Self.parseIdeaBoard(rawBoard)
    }

    func removeProductFromBoard(boardId: String, productId: String) async throws -> IdeaBoard {
        let data = try await client.execute(
            query: GraphQLQueries.removeProductFromBoard,
            variables: ["input": ["boardId": boardId, "productId": productId]]
        )
        guard let payload = data.dict("removeProductFromBoard"),
              payload.bool("success", default: false),
              let rawBoard = payload.dict("ideaBoard") else {
            let errors = data.dict("removeProductFromBoard")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Could not remove product from board."] : errors)
        }
        return Self.parseIdeaBoard(rawBoard)
    }

    private static func parseIdeaBoard(_ raw: [String: Any]) -> IdeaBoard {
        IdeaBoard(
            id: raw.str("id") ?? UUID().uuidString,
            name: raw.str("name") ?? "Board",
            productIds: raw.dictArray("products").compactMap { $0.str("id") },
            projectId: raw.str("projectId"),
            description: raw.str("description"),
            coverImageUrl: raw.str("coverImageUrl")
        )
    }

    func toggleFavorite(productId: String) async throws -> Bool {
        let data = try await client.execute(
            query: GraphQLQueries.toggleFavoriteProduct,
            variables: ["input": ["productId": productId]]
        )
        guard let payload = data.dict("toggleFavoriteProduct") else {
            throw GraphQLError.invalidResponse
        }
        if !payload.bool("success", default: true) {
            let errors = payload.strArray("errors")
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Could not update shortlist."] : errors)
        }
        return payload.bool("favorited")
    }

    func addProjectSku(projectId: String, productSkuId: String, quantity: Double, note: String? = nil) async throws {
        var input: [String: Any] = [
            "projectId": projectId,
            "productSkuId": productSkuId,
            "quantity": quantity,
        ]
        if let note, !note.isEmpty { input["note"] = note }
        let data = try await client.execute(
            query: GraphQLQueries.addProjectSku,
            variables: ["input": input]
        )
        guard let payload = data.dict("addProjectSku"), payload.bool("success", default: false) else {
            let errors = data.dict("addProjectSku")?.strArray("errors") ?? []
            throw GraphQLError.graphqlErrors(errors.isEmpty ? ["Could not add item to BOQ."] : errors)
        }
    }

    static func parseProductConnection(_ connection: [String: Any]?) -> PageResult<ProductItem> {
        guard let connection else { return PageResult(items: [], hasNextPage: false, endCursor: nil) }
        let pageInfo = connection.dict("pageInfo")
        let items = connection.dictArray("nodes").map { parseProduct($0, detailed: false) }
        return PageResult(
            items: items,
            hasNextPage: pageInfo?.bool("hasNextPage") ?? false,
            endCursor: pageInfo?.str("endCursor")
        )
    }

    static func parseProduct(_ raw: [String: Any], detailed: Bool) -> ProductItem {
        let brand = raw.dict("brand")
        let categories = raw.dictArray("categories")
        let firstCategory = categories.first

        let images = raw.dictArray("images")
        let fullUrls = images.compactMap { $0.str("url") ?? $0.str("thumbnailUrl") }
        let thumbUrls = images.compactMap { $0.str("thumbnailUrl") ?? $0.str("url") }
        let aspectRatio = images.first?.double("aspectRatio").map { CGFloat($0) }

        let specs = raw.dictArray("specifications").map { spec -> ProductSpecItem in
            let attr = spec.dict("specAttribute")
            let name = attr?.str("label") ?? attr?.str("name") ?? "Spec"
            return ProductSpecItem(
                name: name,
                value: spec.str("value") ?? "",
                unit: spec.str("unit"),
                key: attr?.str("key")
            )
        }

        let skus = raw.dictArray("skus").map { sku -> ProductSkuOption in
            let currency = sku.str("currency") ?? "INR"
            let rawPrice = sku.str("effectivePrice") ?? sku.str("salePrice") ?? sku.str("basePrice") ?? ""
            let formattedPrice = rawPrice.isEmpty ? "Price on request" : BuildoseFormatters.currencyAmount(
                currency: currency,
                amount: rawPrice
            )
            let variants = sku.dictArray("variants")
            let variantLabel = variants
                .compactMap { $0.str("displayValue") ?? $0.str("variantValue") ?? $0.str("specValue") }
                .joined(separator: " · ")

            let variantSpecs = variants.map { v -> ProductSpecItem in
                let attr = v.dict("specAttribute")
                var rawName = attr?.str("label")
                    ?? v.str("variantType")
                    ?? v.str("displayName")
                    ?? "Variant"
                rawName = rawName.replacingOccurrences(of: "_", with: " ")
                if attr == nil, let colon = rawName.firstIndex(of: ":") {
                    let prefix = rawName[..<colon].trimmingCharacters(in: .whitespacesAndNewlines)
                    if !prefix.isEmpty { rawName = prefix }
                }
                let rawKey = attr?.str("key")
                    ?? rawName.lowercased().replacingOccurrences(of: " ", with: "_")
                return ProductSpecItem(
                    name: rawName.trimmingCharacters(in: .whitespacesAndNewlines),
                    value: v.str("displayValue") ?? v.str("variantValue") ?? v.str("specValue") ?? "",
                    key: rawKey
                )
            }

            var overrides: [String: String] = [:]
            if let rawOverrides = sku.str("specOverrides"),
               let data = rawOverrides.data(using: .utf8),
               let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                for (key, value) in dict {
                    overrides[key] = "\(value)"
                }
            }

            let skuImages = sku.dictArray("images").compactMap { $0.str("url") ?? $0.str("thumbnailUrl") }
            return ProductSkuOption(
                id: sku.str("id") ?? UUID().uuidString,
                skuCode: sku.str("skuCode") ?? "",
                name: sku.str("skuCode") ?? "Standard",
                variantLabel: variantLabel.isEmpty ? (sku.str("skuCode") ?? "Standard") : variantLabel,
                pricePerUnit: formattedPrice,
                unit: sku.str("unitOfMeasure") ?? "unit",
                isAvailable: sku.bool("available", default: true),
                swatchColorHex: sku.str("swatchColorHex"),
                imageUrls: skuImages,
                specOverrides: overrides,
                variantSpecs: variantSpecs
            )
        }

        let docs = raw.dictArray("documents").map { doc in
            ProductAttachment(
                id: doc.str("id") ?? UUID().uuidString,
                name: doc.str("name") ?? "Specification Sheet",
                contentType: doc.str("contentType") ?? "application/pdf",
                byteSize: doc.int("byteSize") ?? 0,
                url: doc.str("url") ?? "",
                previewUrl: doc.str("thumbnailUrl")
            )
        }

        let dealers = brand?.dictArray("dealers").map { d in
            ProductDealerItem(
                id: d.str("id") ?? UUID().uuidString,
                name: d.str("name") ?? "Authorized Dealer",
                city: d.str("city") ?? "",
                state: d.str("state") ?? ""
            )
        } ?? []

        let firstSku = skus.first
        return ProductItem(
            id: raw.str("id") ?? UUID().uuidString,
            name: raw.str("name") ?? "Material",
            brandName: brand?.str("name") ?? "Buildose",
            categoryId: firstCategory?.str("id"),
            categoryName: firstCategory?.str("name") ?? "Materials",
            shortDescription: (detailed ? raw.str("description") : nil) ?? raw.str("shortDescription") ?? raw.str("description") ?? "",
            startingPrice: firstSku?.pricePerUnit ?? "Price on request",
            unit: firstSku?.unit ?? "unit",
            isAvailable: raw.bool("isAvailable", default: true),
            isFeatured: false,
            skus: skus,
            specifications: specs,
            dealers: dealers,
            imageUrls: fullUrls,
            thumbnailUrls: thumbUrls,
            primaryAspectRatio: aspectRatio,
            documents: docs,
            isFavorited: raw.bool("isFavorited"),
            tagline: raw.str("tagline"),
            brandId: brand?.str("id"),
            slug: raw.str("slug")
        )
    }
}
