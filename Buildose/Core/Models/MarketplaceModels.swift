import Foundation

enum ProductSortOption: String, CaseIterable, Identifiable {
    case relevance = "Relevance"
    case featured = "Featured"
    case newest = "Newest"
    case priceAsc = "Price: Low to High"
    case priceDesc = "Price: High to Low"

    var id: String { rawValue }
    var label: String { rawValue }

    var graphQLValue: String {
        switch self {
        case .relevance: return "RELEVANCE"
        case .featured: return "FEATURED"
        case .newest: return "NEWEST"
        case .priceAsc: return "PRICE_ASC"
        case .priceDesc: return "PRICE_DESC"
        }
    }
}

enum RelatedFilterMode: String, CaseIterable, Identifiable {
    case similar = "SIMILAR"
    case complementary = "COMPLEMENTARY"
    case brand = "BRAND"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .similar: return "Similar"
        case .complementary: return "Pairs With"
        case .brand: return "Same Brand"
        }
    }
}

struct CatalogCategory: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let slug: String
    let isRoot: Bool
    var description: String?
    var imageUrl: String?
    var children: [CatalogCategory] = []
}

struct BrandSummary: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let slug: String
    let tagline: String
    let isVerified: Bool
    var logoUrl: String?
    var coverImageUrl: String?
}

struct BrandDetailData: Identifiable, Sendable {
    let id: String
    let name: String
    let slug: String
    var description: String?
    let isVerified: Bool
    var logoUrl: String?
    var coverImageUrl: String?
    var website: String?
    var dealers: [ProductDealerItem] = []
    var products: [ProductItem] = []
    var hasNextPage: Bool = false
    var endCursor: String?
}

struct ProductAttachment: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let contentType: String
    let byteSize: Int
    let url: String
    var previewUrl: String?

    private static let sizeFormatter: ByteCountFormatter = {
        // swiftlint:disable:next no_formatter_in_swiftui_body
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB]
        formatter.countStyle = .file
        return formatter
    }()

    var formattedSize: String {
        Self.sizeFormatter.string(fromByteCount: Int64(byteSize))
    }
}

struct ProductSpecItem: Identifiable, Hashable, Sendable {
    var id: String { key ?? "\(name):\(value)" }
    let name: String
    let value: String
    var unit: String?
    var key: String?

    var displayValue: String {
        if let unit, !unit.isEmpty {
            return "\(value) \(unit)"
        }
        return value
    }
}

struct ProductSkuOption: Identifiable, Hashable, Sendable {
    let id: String
    let skuCode: String
    let name: String
    let variantLabel: String
    let pricePerUnit: String
    let unit: String
    let isAvailable: Bool
    var swatchColorHex: String?
    var imageUrls: [String] = []
    var specOverrides: [String: String] = [:]
    var variantSpecs: [ProductSpecItem] = []
}

struct ProductDealerItem: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let city: String
    let state: String
    var brandNames: [String] = []
}

struct VariantAxisOption: Identifiable, Hashable, Sendable {
    var id: String { "\(axisKey)::\(value)" }
    let axisKey: String
    let value: String
    let swatchColorHex: String?
}

struct VariantAxisGroup: Identifiable, Hashable, Sendable {
    var id: String { key }
    let key: String
    let label: String
    let options: [VariantAxisOption]
}

struct ProductItem: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let brandName: String
    var categoryId: String?
    let categoryName: String
    let shortDescription: String
    let startingPrice: String
    let unit: String
    let isAvailable: BooleanValue
    let isFeatured: Bool
    let skus: [ProductSkuOption]
    let specifications: [ProductSpecItem]
    var dealers: [ProductDealerItem] = []
    var imageUrls: [String] = []
    var thumbnailUrls: [String] = []
    var primaryAspectRatio: CGFloat?
    var documents: [ProductAttachment] = []
    var isFavorited: Bool = false
    var tagline: String?
    var brandId: String?
    var slug: String?

    var numericStartingPrice: Double? {
        let digits = startingPrice.filter { $0.isNumber || $0 == "." }
        return Double(digits)
    }

    var uniqueSwatches: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for sku in skus {
            guard let hex = sku.swatchColorHex?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !hex.isEmpty,
                  seen.insert(hex.uppercased()).inserted else { continue }
            result.append(hex)
        }
        return result
    }

    /// Merges base product specifications with SKU-specific overrides and variant specs.
    func resolvedSpecifications(for sku: ProductSkuOption?) -> [ProductSpecItem] {
        guard let sku else { return specifications }
        var items = specifications.map { spec -> ProductSpecItem in
            if let key = spec.key, let override = sku.specOverrides[key], !override.isEmpty {
                return ProductSpecItem(name: spec.name, value: override, unit: spec.unit, key: key)
            }
            if let override = sku.specOverrides[spec.name], !override.isEmpty {
                return ProductSpecItem(name: spec.name, value: override, unit: spec.unit, key: spec.key)
            }
            return spec
        }
        let existingNames = Set(items.map { $0.name.lowercased() })
        for variantSpec in sku.variantSpecs where !existingNames.contains(variantSpec.name.lowercased()) {
            items.append(variantSpec)
        }
        return items
    }

    private static func normalizedAxisInfo(for spec: ProductSpecItem) -> (key: String, label: String) {
        var label = spec.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let colon = label.firstIndex(of: ":") {
            let prefix = label[..<colon].trimmingCharacters(in: .whitespacesAndNewlines)
            if !prefix.isEmpty {
                label = prefix
            }
        }
        if label.isEmpty { label = "Option" }
        let key: String = if let explicitKey = spec.key?.trimmingCharacters(in: .whitespacesAndNewlines),
                             !explicitKey.isEmpty,
                             !explicitKey.contains(":") {
            explicitKey.lowercased()
        } else {
            label.lowercased()
        }
        return (key, label)
    }

    /// Groups SKU `variantSpecs` into ordered axes (e.g. Finish, Dimensions, Size) matching the web PDP.
    func variantAxes() -> [VariantAxisGroup] {
        var axisOrder: [String] = []
        var axisLabels: [String: String] = [:]
        var axisValues: [String: [VariantAxisOption]] = [:]
        var seenValues: [String: Set<String>] = [:]

        for sku in skus {
            for spec in sku.variantSpecs {
                let rawValue = spec.value.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !rawValue.isEmpty else { continue }
                let (axisKey, rawLabel) = Self.normalizedAxisInfo(for: spec)
                guard !axisKey.isEmpty else { continue }

                if axisLabels[axisKey] == nil {
                    axisOrder.append(axisKey)
                    axisLabels[axisKey] = rawLabel.isEmpty ? axisKey.capitalized : rawLabel
                    axisValues[axisKey] = []
                    seenValues[axisKey] = []
                }

                let normalizedValue = rawValue.lowercased()
                if seenValues[axisKey]?.insert(normalizedValue).inserted == true {
                    let swatch = (axisKey.contains("color") || axisKey.contains("colour") || axisKey.contains("shade") || axisKey
                        .contains("finish"))
                        ? sku.swatchColorHex
                        : nil
                    axisValues[axisKey]?.append(
                        VariantAxisOption(axisKey: axisKey, value: rawValue, swatchColorHex: swatch)
                    )
                }
            }
        }

        return axisOrder.compactMap { key in
            guard let label = axisLabels[key], let options = axisValues[key], !options.isEmpty else {
                return nil
            }
            return VariantAxisGroup(key: key, label: label, options: options)
        }
    }

    /// Returns the map of axisKey -> normalized value for a given SKU.
    func axisValues(for sku: ProductSkuOption?) -> [String: String] {
        guard let sku else { return [:] }
        var map: [String: String] = [:]
        for spec in sku.variantSpecs {
            let (key, _) = Self.normalizedAxisInfo(for: spec)
            let val = spec.value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !key.isEmpty, !val.isEmpty {
                map[key] = val
            }
        }
        return map
    }

    /// True when at least one SKU has `value` for `axisKey` while matching all other currently selected axes.
    func isAxisOptionCompatible(axisKey: String, value: String, currentSku: ProductSkuOption?) -> Bool {
        let currentMap = axisValues(for: currentSku)
        let targetValue = value.lowercased()
        return skus.contains { sku in
            let skuMap = axisValues(for: sku)
            guard skuMap[axisKey]?.lowercased() == targetValue else { return false }
            for (otherKey, otherVal) in currentMap where otherKey != axisKey {
                if skuMap[otherKey]?.lowercased() != otherVal.lowercased() {
                    return false
                }
            }
            return true
        }
    }

    /// Finds the best SKU index when selecting `value` for `axisKey`, maximizing overlap with the current SKU's other axes.
    func bestSkuIndex(selectingAxis axisKey: String, value: String, currentSku: ProductSkuOption?) -> Int? {
        let currentMap = axisValues(for: currentSku)
        let targetValue = value.lowercased()
        var bestIndex: Int?
        var bestScore = -1

        for (idx, sku) in skus.enumerated() {
            let skuMap = axisValues(for: sku)
            guard skuMap[axisKey]?.lowercased() == targetValue else { continue }
            var score = sku.isAvailable ? 1 : 0
            for (otherKey, otherVal) in currentMap where otherKey != axisKey {
                if skuMap[otherKey]?.lowercased() == otherVal.lowercased() {
                    score += 10
                }
            }
            if score > bestScore {
                bestScore = score
                bestIndex = idx
            }
        }
        return bestIndex
    }
}

typealias BooleanValue = Bool

struct CatalogFacet: Identifiable, Hashable, Sendable {
    var id: String { key }
    let key: String
    let label: String
    var unit: String?
    var isFilterable: Bool = true
    var values: [String] = []
}

struct IdeaBoard: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    var productIds: [String] = []
    var projectId: String?
    var description: String?
    var coverImageUrl: String?
}

struct ProjectSummary: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    var description: String?
    let status: String
    var projectType: String?
    var coverImageUrl: String?
    var organizationName: String?
    var city: String?
    var state: String?
    var postalCode: String?
    var spaceCount: Int = 0
    var skuCount: Int = 0
    var rfqCount: Int = 0
    var estimatedTotal: String?
    var thumbnailUrls: [String] = []
}

struct ProjectSpaceItem: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let floor: String
    let area: String
    var documents: [ProductAttachment] = []
}

struct ProjectBoqSku: Identifiable, Hashable, Sendable {
    let id: String
    let productName: String
    let skuCode: String
    let brandName: String
    let quantity: String
    let unit: String
    let status: String
    var productSkuId: String = ""
    var unitPrice: Double?
    var currency: String = "INR"
    var imageUrl: String?
    var notes: String?
    var spaceId: String?
    var spaceName: String?
}

struct ArchitecturalColorOption: Identifiable, Hashable, Sendable {
    let id: String
    let label: String
    let hex: String

    static let palette: [ArchitecturalColorOption] = [
        .init(id: "white", label: "White", hex: "#F7F5F2"),
        .init(id: "beige", label: "Beige", hex: "#DFD3BE"),
        .init(id: "gray", label: "Gray", hex: "#8E8F8B"),
        .init(id: "black", label: "Black", hex: "#1F2120"),
        .init(id: "brown", label: "Brown", hex: "#6F4E37"),
        .init(id: "terracotta", label: "Terracotta", hex: "#C2613A"),
        .init(id: "blue", label: "Blue", hex: "#3B627E"),
        .init(id: "green", label: "Green", hex: "#4D6D58"),
        .init(id: "gold", label: "Brass", hex: "#C49A45"),
    ]
}

struct RfqLineSummary: Identifiable, Hashable, Sendable {
    let id: String
    let productName: String
    let skuCode: String
    let quantity: String
    let unit: String
    var notes: String?
}

struct DealerQuoteSummary: Identifiable, Hashable, Sendable {
    let id: String
    let dealerName: String
    let city: String
    let totalAmount: String
    var deliveryDays: Int?
    var freightType: String?
    var paymentTerms: String?
    var deliveryTerms: String?
    let status: String
    let validUntil: String
}

struct RfqSummary: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    var description: String?
    let projectId: String
    let projectName: String
    let status: String
    let lineCount: Int
    let quotedDealers: Int
    let invitedDealers: Int
    let closesAtLabel: String
    var bestQuoteAmount: String?
    var awardedDealerName: String?
    var lines: [RfqLineSummary] = []
    var quotes: [DealerQuoteSummary] = []
    var thumbnailUrls: [String] = []
}

struct OrderItemSummary: Identifiable, Hashable, Sendable {
    let id: String
    let productName: String
    let skuCode: String
    let quantity: String
    let unit: String
    let unitPrice: String
    let totalPrice: String
    let deliveryTerms: String
}

struct OrderFulfillmentSummary: Identifiable, Hashable, Sendable {
    let id: String
    let dealerName: String
    let status: String
    var vehicleType: String?
    var vehicleNumber: String?
    var driverName: String?
    var trackingNumber: String?
    var notes: String?
}

struct OrderSummary: Identifiable, Hashable, Sendable {
    let id: String
    let orderNumber: String
    let projectId: String
    let projectName: String
    let dealerName: String
    let status: String
    let paymentStatus: String
    let paymentMethod: String
    let totalAmount: String
    let expectedDelivery: String
    let shippingCity: String
    var shippingAddressDetail: String?
    var itemCount: Int = 0
    var items: [OrderItemSummary] = []
    var fulfillments: [OrderFulfillmentSummary] = []
    var thumbnailUrls: [String] = []
}

struct ProjectDetailData: Sendable {
    let summary: ProjectSummary
    let spaces: [ProjectSpaceItem]
    let skus: [ProjectBoqSku]
    let rfqs: [RfqSummary]
    let orders: [OrderSummary]
}

struct AccountProfile: Identifiable, Sendable {
    let id: String
    let displayName: String
    let email: String
    var phone: String?
    let roles: [String]
    var companyName: String?
    var designation: String?
    var location: String?
    var verificationStatus: String?
}

struct PageResult<T: Sendable>: Sendable {
    let items: [T]
    let hasNextPage: Bool
    let endCursor: String?
}

enum BuildoseFormatters {
    static func currencyAmount(currency: String, amount: String) -> String {
        let trimmed = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Price on request" }
        let numericClean = trimmed.replacingOccurrences(of: ",", with: "")
        if let value = Double(numericClean), value <= 0 {
            return "Price on request"
        }
        let symbol = switch currency.uppercased() {
        case "INR": "₹"
        case "USD": "$"
        case "EUR": "€"
        default: "\(currency) "
        }
        return "\(symbol)\(trimmed)"
    }

    static func isoDateLabel(_ iso: String?) -> String {
        guard let iso, !iso.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "Not scheduled"
        }
        return String(iso.split(separator: "T", maxSplits: 1).first ?? Substring(iso))
    }

    static func humanStatus(_ raw: String) -> String {
        raw.replacingOccurrences(of: "_", with: " ")
            .capitalized
    }
}

struct StyleCollectionItem: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    var description: String?
    var coverImageUrl: String?
    let brandName: String
    var brandId: String?
}

struct TopicItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let slug: String
    let axis: String
    var coverImageUrl: String?
}

struct BrandVideoItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    var videoType: String?
    let youtubeUrl: String
    let brandName: String

    var youtubeVideoId: String? {
        guard let url = URL(string: youtubeUrl) else { return nil }
        let host = (url.host ?? "").lowercased()
        if host.contains("youtu.be") {
            let id = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return id.isEmpty ? nil : id
        }
        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let v = components.queryItems?.first(where: { $0.name == "v" })?.value,
           !v.isEmpty {
            return v
        }
        let parts = url.pathComponents
        if let idx = parts.firstIndex(where: { $0 == "embed" || $0 == "shorts" }), idx + 1 < parts.count {
            return parts[idx + 1]
        }
        return nil
    }

    var thumbnailUrl: String? {
        guard let id = youtubeVideoId else { return nil }
        return "https://img.youtube.com/vi/\(id)/hqdefault.jpg"
    }
}

struct EventItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let slug: String
    var description: String?
    var location: String?
    var eventUrl: String?
    var coverImageUrl: String?
    let startsAtLabel: String
}

struct CompetitionItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let slug: String
    var description: String?
    let kind: String
    var prize: String?
    var entryUrl: String?
    var coverImageUrl: String?
    let closesAtLabel: String
}

struct HomeDiscoveryData: Sendable {
    var styleCollections: [StyleCollectionItem] = []
    var topics: [TopicItem] = []
    var brandVideos: [BrandVideoItem] = []
    var upcomingEvents: [EventItem] = []
    var activeCompetitions: [CompetitionItem] = []
}
