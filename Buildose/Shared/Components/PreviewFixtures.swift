#if DEBUG
import Foundation

/// Sample data scoped strictly to `#if DEBUG` SwiftUI Canvas previews.
enum PreviewFixtures {
    static let sampleSkus: [ProductSkuOption] = [
        ProductSkuOption(
            id: "sku-1",
            skuCode: "UNITERRA-AVOCATUS-1190X2800-SCULPTED",
            name: "Sculpted 1190×2800",
            variantLabel: "Sculpted · 1190 × 2800 mm",
            pricePerUnit: "₹450",
            unit: "Sq.M",
            isAvailable: true,
            swatchColorHex: "#3E4A36",
            variantSpecs: [
                ProductSpecItem(name: "Finish", value: "Sculpted", key: "finish"),
                ProductSpecItem(name: "Dimensions", value: "1190 × 2800 mm", key: "dimensions"),
            ]
        ),
        ProductSkuOption(
            id: "sku-2",
            skuCode: "UNITERRA-AVOCATUS-600X1190-SCULPTED",
            name: "Sculpted 600×1190",
            variantLabel: "Sculpted · 600 × 1190 mm",
            pricePerUnit: "₹380",
            unit: "Sq.M",
            isAvailable: true,
            swatchColorHex: "#3E4A36",
            variantSpecs: [
                ProductSpecItem(name: "Finish", value: "Sculpted", key: "finish"),
                ProductSpecItem(name: "Dimensions", value: "600 × 1190 mm", key: "dimensions"),
            ]
        ),
        ProductSkuOption(
            id: "sku-3",
            skuCode: "UNITERRA-AVOCATUS-1190X2400-POLISH",
            name: "Polish 1190×2400",
            variantLabel: "Polish · 1190 × 2400 mm",
            pricePerUnit: "₹420",
            unit: "Sq.M",
            isAvailable: true,
            swatchColorHex: "#55644A",
            variantSpecs: [
                ProductSpecItem(name: "Finish", value: "Polish", key: "finish"),
                ProductSpecItem(name: "Dimensions", value: "1190 × 2400 mm", key: "dimensions"),
            ]
        ),
        ProductSkuOption(
            id: "sku-4",
            skuCode: "UNITERRA-AVOCATUS-MOSAIC-300",
            name: "Mosaic 300×300",
            variantLabel: "Mosaic · 300×300mm",
            pricePerUnit: "₹520",
            unit: "Sq.M",
            isAvailable: true,
            swatchColorHex: "#303A29",
            variantSpecs: [
                ProductSpecItem(name: "Mosaic", value: "300×300mm", key: "mosaic"),
            ]
        ),
    ]

    static let sampleProduct = ProductItem(
        id: "prod-1",
        name: "UniTerra Avocatus Sintered Surface",
        brandName: "Kajaria",
        categoryId: "cat-1",
        categoryName: "Sintered Surfaces",
        shortDescription: "Bespoke colour-body sintered surface crafted with Continua+ technology. Scratch and stain resistant with near-zero water absorption.",
        startingPrice: "₹380",
        unit: "Sq.M",
        isAvailable: true,
        isFeatured: true,
        skus: sampleSkus,
        specifications: [
            ProductSpecItem(name: "Body Type", value: "Color Body", key: "body_type"),
            ProductSpecItem(name: "Finish", value: "Sculpted", key: "finish"),
            ProductSpecItem(name: "Thickness", value: "5.5", unit: "mm", key: "thickness"),
            ProductSpecItem(name: "Water Absorption", value: "< 0.1%", key: "water_absorption"),
        ],
        dealers: [
            ProductDealerItem(id: "d-1", name: "Malabar Ceramics Pvt Ltd", city: "Kozhikode", state: "Kerala"),
            ProductDealerItem(id: "d-2", name: "Buildcraft Studio", city: "Bengaluru", state: "Karnataka"),
        ],
        documents: [
            ProductAttachment(
                id: "doc-1",
                name: "Technical Datasheet.pdf",
                contentType: "application/pdf",
                byteSize: 1_240_000,
                url: "https://buildose.com"
            ),
        ],
        tagline: "Architectural colour-body sintered slab",
        slug: "uniterra-avocatus"
    )

    static let sampleProducts: [ProductItem] = [
        sampleProduct,
        ProductItem(
            id: "prod-2",
            name: "iluminAir Beamer BLDC Fan",
            brandName: "Philips",
            categoryId: "cat-2",
            categoryName: "Ceiling Fans",
            shortDescription: "Energy-efficient 5-star BLDC ceiling fan with Wi-Fi and voice control.",
            startingPrice: "₹7,309",
            unit: "Nos",
            isAvailable: true,
            isFeatured: false,
            skus: [
                ProductSkuOption(
                    id: "sku-fan-1",
                    skuCode: "PHIL-ILUM-1200-BR",
                    name: "Dark Coffee Brown",
                    variantLabel: "Dark Coffee Brown",
                    pricePerUnit: "₹7,309",
                    unit: "Nos",
                    isAvailable: true,
                    swatchColorHex: "#4B3621"
                ),
            ],
            specifications: [
                ProductSpecItem(name: "Motor Power", value: "35", unit: "W"),
                ProductSpecItem(name: "Air Delivery", value: "230", unit: "CMM"),
                ProductSpecItem(name: "BEE Star Rating", value: "5-Star"),
            ],
            slug: "philips-iluminair-beamer"
        ),
    ]

    static let sampleBrand = BrandSummary(
        id: "brand-1",
        name: "Kajaria",
        slug: "kajaria",
        tagline: "India's largest manufacturer of ceramic and vitrified tiles.",
        isVerified: true
    )

    static let sampleOrder = OrderSummary(
        id: "ord-1",
        orderNumber: "PO-2026-0142",
        projectId: "proj-1",
        projectName: "Indiranagar Residence",
        dealerName: "Buildcraft Studio",
        status: "pending_approval",
        paymentStatus: "unpaid",
        paymentMethod: "bank_transfer",
        totalAmount: "₹1,42,500",
        expectedDelivery: "2027-01-05",
        shippingCity: "Bengaluru",
        shippingAddressDetail: "12th Main, Indiranagar, Bengaluru 560038",
        itemCount: 2,
        items: [
            OrderItemSummary(
                id: "oi-1",
                productName: "UniTerra Avocatus",
                skuCode: "UNITERRA-AVOCATUS-1190X2800",
                quantity: "25",
                unit: "Sq.M",
                unitPrice: "₹450",
                totalPrice: "₹11,250",
                deliveryTerms: "Ex-warehouse"
            ),
        ],
        fulfillments: [
            OrderFulfillmentSummary(
                id: "f-1",
                dealerName: "Buildcraft Studio",
                status: "dispatched",
                vehicleType: "Tempo",
                trackingNumber: "TRK-998120"
            ),
        ]
    )

    static let sampleRfq = RfqSummary(
        id: "rfq-1",
        title: "Lobby & Living Sintered Slabs",
        description: "Please include freight and unloading at Indiranagar site.",
        projectId: "proj-1",
        projectName: "Indiranagar Residence",
        status: "quoted",
        lineCount: 2,
        quotedDealers: 2,
        invitedDealers: 3,
        closesAtLabel: "2027-01-02",
        bestQuoteAmount: "₹1,38,000",
        awardedDealerName: nil,
        lines: [
            RfqLineSummary(
                id: "l-1",
                productName: "UniTerra Avocatus",
                skuCode: "UNITERRA-AVOCATUS-1190X2800",
                quantity: "25",
                unit: "Sq.M"
            ),
        ],
        quotes: [
            DealerQuoteSummary(
                id: "q-1",
                dealerName: "Buildcraft Studio",
                city: "Bengaluru",
                totalAmount: "₹1,38,000",
                deliveryDays: 5,
                status: "submitted",
                validUntil: "2027-01-10"
            ),
            DealerQuoteSummary(
                id: "q-2",
                dealerName: "Malabar Ceramics",
                city: "Kozhikode",
                totalAmount: "₹1,44,200",
                deliveryDays: 7,
                status: "submitted",
                validUntil: "2027-01-12"
            ),
        ]
    )

    @MainActor
    static func makeEnvironment() -> AppEnvironment {
        AppEnvironment()
    }
}
#endif
