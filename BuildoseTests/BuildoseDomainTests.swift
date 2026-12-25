@testable import Buildose
import SwiftUI
import XCTest

final class BuildoseDomainTests: XCTestCase {
    func testPKCEPairGenerationProducesValidChallenge() {
        let first = PKCEPair.generate()
        let second = PKCEPair.generate()
        XCTAssertFalse(first.verifier.isEmpty)
        XCTAssertFalse(first.challenge.isEmpty)
        XCTAssertNotEqual(first.verifier, second.verifier)
        XCTAssertFalse(first.challenge.contains("="))
        XCTAssertFalse(first.challenge.contains("+"))
        XCTAssertFalse(first.challenge.contains("/"))
    }

    func testStoredTokensExpirationWindow() {
        let valid = StoredTokens(accessToken: "abc", refreshToken: "ref", expiresAt: Date().addingTimeInterval(120))
        let almostExpired = StoredTokens(accessToken: "abc", refreshToken: "ref", expiresAt: Date().addingTimeInterval(10))
        XCTAssertFalse(valid.isExpired)
        XCTAssertTrue(almostExpired.isExpired)
    }

    func testFormattersCurrencyAndIsoDate() {
        XCTAssertEqual(BuildoseFormatters.currencyAmount(currency: "INR", amount: "450"), "₹450")
        XCTAssertEqual(BuildoseFormatters.currencyAmount(currency: "USD", amount: "120"), "$120")
        XCTAssertEqual(BuildoseFormatters.currencyAmount(currency: "INR", amount: "  "), "Price on request")
        XCTAssertEqual(BuildoseFormatters.currencyAmount(currency: "INR", amount: "0.0"), "Price on request")
        XCTAssertEqual(BuildoseFormatters.isoDateLabel("2026-12-24T12:00:00Z"), "2026-12-24")
        XCTAssertEqual(BuildoseFormatters.isoDateLabel(nil), "Not scheduled")
        XCTAssertEqual(BuildoseFormatters.humanStatus("in_transit"), "In Transit")
    }

    func testHexColorParsing() {
        XCTAssertNotNil(Color(hexString: "#F26323"))
        XCTAssertNotNil(Color(hexString: "0F766E"))
        XCTAssertNil(Color(hexString: ""))
        XCTAssertNil(Color(hexString: "invalid"))
    }

    func testProductResolvedSpecificationsAppliesSkuOverrides() {
        let baseSpecs = [
            ProductSpecItem(name: "Finish", value: "Matte", unit: nil, key: "finish"),
            ProductSpecItem(name: "Thickness", value: "10", unit: "mm", key: "thickness"),
        ]
        let sku = ProductSkuOption(
            id: "sku-1",
            skuCode: "SKU-GLOSS",
            name: "Gloss",
            variantLabel: "Gloss White",
            pricePerUnit: "₹120",
            unit: "sq.ft",
            isAvailable: true,
            specOverrides: ["finish": "Gloss"],
            variantSpecs: [ProductSpecItem(name: "Grade", value: "Commercial")]
        )
        let product = ProductItem(
            id: "p-1",
            name: "Architectural Tile",
            brandName: "Kajaria",
            categoryName: "Tiles",
            shortDescription: "Premium tile",
            startingPrice: "₹120",
            unit: "sq.ft",
            isAvailable: true,
            isFeatured: false,
            skus: [sku],
            specifications: baseSpecs
        )

        let resolved = product.resolvedSpecifications(for: sku)
        XCTAssertEqual(resolved.first(where: { $0.name == "Finish" })?.value, "Gloss")
        XCTAssertEqual(resolved.first(where: { $0.name == "Thickness" })?.displayValue, "10 mm")
        XCTAssertEqual(resolved.first(where: { $0.name == "Grade" })?.value, "Commercial")
    }

    func testVariantAxesGroupingAndCompatibilityMatching() {
        let s1 = ProductSkuOption(
            id: "s1", skuCode: "SCULPT-2800", name: "Sculpted 2800",
            variantLabel: "Sculpted · 1190 × 2800 mm", pricePerUnit: "₹450", unit: "Sq.M", isAvailable: true,
            variantSpecs: [
                ProductSpecItem(name: "Finish", value: "Sculpted", key: "finish"),
                ProductSpecItem(name: "Dimensions", value: "1190 × 2800 mm", key: "dimensions"),
            ]
        )
        let s2 = ProductSkuOption(
            id: "s2", skuCode: "SCULPT-1190", name: "Sculpted 1190",
            variantLabel: "Sculpted · 600 × 1190 mm", pricePerUnit: "₹380", unit: "Sq.M", isAvailable: true,
            variantSpecs: [
                ProductSpecItem(name: "Finish", value: "Sculpted", key: "finish"),
                ProductSpecItem(name: "Dimensions", value: "600 × 1190 mm", key: "dimensions"),
            ]
        )
        let s3 = ProductSkuOption(
            id: "s3", skuCode: "POLISH-2400", name: "Polish 2400",
            variantLabel: "Polish · 1190 × 2400 mm", pricePerUnit: "₹410", unit: "Sq.M", isAvailable: true,
            variantSpecs: [
                ProductSpecItem(name: "Finish", value: "Polish", key: "finish"),
                ProductSpecItem(name: "Dimensions", value: "1190 × 2400 mm", key: "dimensions"),
            ]
        )
        let product = ProductItem(
            id: "p-uni", name: "UniTerra Avocatus", brandName: "Kajaria", categoryName: "Tiles",
            shortDescription: "Sintered surface", startingPrice: "₹380", unit: "Sq.M",
            isAvailable: true, isFeatured: true, skus: [s1, s2, s3], specifications: []
        )

        let axes = product.variantAxes()
        XCTAssertEqual(axes.map(\.label), ["Finish", "Dimensions"])
        XCTAssertEqual(axes[0].options.map(\.value), ["Sculpted", "Polish"])
        XCTAssertEqual(axes[1].options.map(\.value), ["1190 × 2800 mm", "600 × 1190 mm", "1190 × 2400 mm"])

        // Compatible with Sculpted
        XCTAssertTrue(product.isAxisOptionCompatible(axisKey: "dimensions", value: "600 × 1190 mm", currentSku: s1))
        // Not compatible with Sculpted (only Polish has 1190 × 2400 mm)
        XCTAssertFalse(product.isAxisOptionCompatible(axisKey: "dimensions", value: "1190 × 2400 mm", currentSku: s1))
        // Clicking it switches directly to s3 (index 2)
        XCTAssertEqual(product.bestSkuIndex(selectingAxis: "dimensions", value: "1190 × 2400 mm", currentSku: s1), 2)
    }

    func testVariantAxesNormalizesColonFormattedDisplayNames() {
        let skus = [
            ProductSkuOption(
                id: "1", skuCode: "KIA-18D", name: "18D", variantLabel: "18\" D × 8\" H",
                pricePerUnit: "Price on request", unit: "Nos", isAvailable: true,
                variantSpecs: [ProductSpecItem(name: "Size: 18\" D × 8\" H", value: "18\" D × 8\" H")]
            ),
            ProductSkuOption(
                id: "2", skuCode: "KIA-20D", name: "20D", variantLabel: "20\" D × 9\" H",
                pricePerUnit: "Price on request", unit: "Nos", isAvailable: true,
                variantSpecs: [ProductSpecItem(name: "Size: 20\" D × 9\" H", value: "20\" D × 9\" H")]
            ),
            ProductSkuOption(
                id: "3", skuCode: "KIA-30D", name: "30D", variantLabel: "30\" D × 11.5\" H",
                pricePerUnit: "Price on request", unit: "Nos", isAvailable: true,
                variantSpecs: [ProductSpecItem(name: "Size: 30\" D × 11.5\" H", value: "30\" D × 11.5\" H")]
            ),
        ]
        let product = ProductItem(
            id: "p-drum", name: "Drum-Loom Woven", brandName: "Kiara Lighting", categoryName: "Lighting",
            shortDescription: "Pendant light", startingPrice: "Price on request", unit: "Nos",
            isAvailable: true, isFeatured: false, skus: skus, specifications: []
        )

        let axes = product.variantAxes()
        XCTAssertEqual(axes.count, 1)
        XCTAssertEqual(axes[0].label, "Size")
        XCTAssertEqual(axes[0].options.map(\.value), ["18\" D × 8\" H", "20\" D × 9\" H", "30\" D × 11.5\" H"])
        XCTAssertTrue(product.isAxisOptionCompatible(axisKey: "size", value: "20\" D × 9\" H", currentSku: skus[0]))
    }
}
