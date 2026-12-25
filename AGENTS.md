# Buildose iOS - Agent Instructions

## Project Overview
Native **SwiftUI** iOS and iPadOS client for **Buildose** — an architectural and construction materials discovery, specification, and procurement marketplace.

Backend is a Rails 8.1 API (`~/code/buildose`) — GraphQL endpoint at `/graphql`, OAuth 2.1/OIDC provider at `/oauth`, MCP server at `/mcp`.

## Key Commands
```bash
make generate   # Generate Buildose.xcodeproj from project.yml (XcodeGen)
make resolve    # Resolve SwiftPM dependencies (Apollo, Nuke, AppAuth)
make build      # Build Debug app and test bundle for iOS Simulator
make test       # Run unit tests on iPhone Simulator
make apollo     # Generate typed Apollo GraphQL models
make clean      # Remove build artifacts and generated .xcodeproj
```

> If `xcode-select` points to CommandLineTools, invoke `/Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild` directly.

## Architecture
- **Deployment Target**: iOS 17.0+ (iPhone & iPad)
- **UI**: SwiftUI + Observation (`@Observable`)
- **Adaptive Form Factors**:
  - **iPhone** (`.compact`): Bottom `TabView` (`Home`, `Catalog`, `Projects`, `Orders`, `Account`) and single-column `ProductDetailView`.
  - **iPad** (`.regular`): `NavigationSplitView` sidebar (includes direct `Boards` tab) and 2-column `ProductDetailView` (gallery left, details/specs/options right).
- **Networking**: `GraphQLClient` (`https://buildose.com/graphql`) + `Buildose/Core/Networking/GraphQLQueries.swift`
- **Schema**: `Buildose/Core/Networking/buildose.graphqls` (source of truth: Rails `~/code/buildose/app/graphql/types/*.rb`)
- **Images**: Nuke / NukeUI (`BuildoseImagePipeline`)
- **Auth & Security**: Doorkeeper OAuth 2.1 (Authorization Code + S256 PKCE via `AppAuth-iOS`), Keychain token store, opt-in Face ID / Touch ID workspace lock.

## Domain Constraints
- **No MOQ or Inventory Management**: Buildose does **not** manage inventory, track SKU stock quantities, or enforce Minimum Order Quantities (MOQ). Inventory, stock availability, and order minimums are **delegated entirely to dealers** and handled through the RFQ / dealer quotation workflow.
  - Do **not** add MOQ fields, stock counts, or warehouse inventory UI to models, GraphQL queries, or product/BOQ views.
  - Keep availability strictly to catalog/listing status (`isAvailable` / `active` vs `closed`) and dealer quoting.
- **Brand vs Dealer**: Brands publish catalog items and specs only; dealers quote on RFQs and fulfill orders.
- **Color & Swatch Filtering**: Use `colorFamily` and `swatchColors` arguments on `productsSearch`.
- **Related Products**: Use a wrapping `LazyVGrid` (`GridItem(.adaptive(minimum: 168, maximum: 260), spacing: 12)`), matching `CatalogView` and `BrandDetailView`.

## Key Feature Files
- `Buildose/App/BuildoseApp.swift` — Adaptive `RootTabView` (iPhone `TabView` / iPad `NavigationSplitView` sidebar)
- `Buildose/Features/Home/HomeView.swift` — Editorial discovery, location picker, categories, featured, For You
- `Buildose/Features/Catalog/CatalogView.swift` — `productsSearch`, `CatalogFilterSheet` (color swatches + all facets), `MaterialCompareSheet` (with differences-only toggle)
- `Buildose/Features/ProductDetail/ProductDetailView.swift` — Adaptive 2-col iPad / 1-col iPhone PDP, gallery viewer, swatches, specs, PDFs, Save to Board, Copy SKU, Add to BOQ
- `Buildose/Features/IdeaBoards/IdeaBoardsView.swift` — Saved shortlist, board CRUD, `IdeaBoardDetailView`, `SaveToBoardSheet`
- `Buildose/Features/Projects/ProjectsView.swift` — Projects, BOQ (direct numeric quantity input, space tags, remove SKU), Spaces (`CreateSpaceSheet`), RFQs, Orders
- `Buildose/Features/Procurement/ProcurementHubView.swift` — Orders & RFQs hub, quote comparison, approve/cancel
