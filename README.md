# Buildose iOS

[![License: FSL-1.1-Apache-2.0](https://img.shields.io/badge/License-FSL--1.1--Apache--2.0-orange.svg)](LICENSE)

Native **SwiftUI** iOS and iPadOS client for **Buildose** — an architectural and construction materials discovery, specification, and procurement marketplace designed for **Apple Human Interface Guidelines** and generated with **[XcodeGen](https://github.com/yonaskolb/xcodegen)**.

---

## Features

- **Home & Discovery** — Editorial hero, live dealer service-city / PIN selector, trade categories, featured materials (`productsSearch`), personalized `forYou` rail, verified brands spotlight, and saved shortlist shortcut.
- **Brand Detail** — Brand hero, verified badge, website link, authorized dealers, and paginated product catalog (`GetBrandDetail`).
- **Material Catalog & Compare** — Server-side `productsSearch` with debounced search, sort (`Relevance`, `Featured`, `Newest`, `Price`), live `catalogFacets` spec filters, adaptive iPhone/iPad grid, infinite pagination, `.contextMenu` shortcuts, and side-by-side spec comparison sheet.
- **Product Detail (PDP)** — Swipeable image gallery, SKU swatch selector with per-SKU spec overrides, PDF spec sheets via `SFSafariViewController`, related products (`Similar`, `Pairs With`, `Same Brand`), `ShareLink`, persistent bookmark, and Add-to-BOQ modal sheet.
- **Projects & BOQ Workspace** — Project overview, space-scoped drawings, BOQ line-item quantity `Stepper` mutations, and direct RFQ creation.
- **Procurement Hub (Orders & RFQs)** — Segmented Orders & RFQs hub, live `GetRfqDetail` dealer quote comparison, order approval/cancellation with `confirmationDialog`, and site dispatch tracking.
- **Saved Shortlist & Idea Boards** — Server-synced `favoriteProducts` via `productsByIds` plus full Idea Board CRUD (`create`, `rename`, `delete`).
- **Security & Auth** — Doorkeeper OAuth 2.1 (Authorization Code + S256 PKCE) via **AppAuth-iOS**, hardware-backed **iOS Keychain** token storage, and opt-in **Face ID / Touch ID** workspace lock (`LocalAuthentication`).

---

## Tech Stack

| Component | Details |
|---|---|
| **Bundle ID** | `com.buildose.ios` |
| **Deployment Target** | iOS 17.0+ (iPhone & iPad) |
| **UI Framework** | SwiftUI + Observation (`@Observable`) |
| **Project Generation** | [XcodeGen](https://github.com/yonaskolb/xcodegen) (`project.yml`) |
| **GraphQL** | [Apollo iOS](https://github.com/apollographql/apollo-ios) (`https://buildose.com/graphql`) |
| **Images** | [Nuke](https://github.com/kean/Nuke) (`Nuke` + `NukeUI`) |
| **OAuth 2.1 / OIDC** | [AppAuth-iOS](https://github.com/openid/AppAuth-iOS) |
| **Security** | iOS Keychain (`Security.framework`) + Face ID / Touch ID (`LocalAuthentication`) |
| **Testing** | `XCTest` (`BuildoseTests`) |

---

## Quick Start

```bash
# Generate Buildose.xcodeproj and open in Xcode
make open

# Or run individual steps
make generate   # Generate Buildose.xcodeproj from project.yml
make resolve    # Resolve SwiftPM dependencies (Apollo, Nuke, AppAuth)
make build      # Build Debug app and test bundle for iOS Simulator
make test       # Run unit tests on iPhone 16 Simulator
make apollo     # Generate typed Apollo GraphQL models
make clean      # Remove build artifacts and generated .xcodeproj
```

> **Note for Mac (Designed for iPad):** `CatalogView` automatically swaps `.searchable` for a native inline SwiftUI search bar when running via `ProcessInfo.processInfo.isiOSAppOnMac` to avoid UIKit/AppKit's `UISearchController` focus exception on newer SDKs.

---

## Project Structure

```text
project.yml                         # XcodeGen specification & SwiftPM dependencies
apollo-codegen-config.json          # Apollo iOS typed codegen configuration
Makefile                            # Common dev & CI commands
.github/workflows/
├── ios-ci.yml                      # XcodeGen, SwiftPM cache, build & test
├── gitleaks.yml                    # Secret scanning
└── semgrep.yml                     # Static security analysis
Buildose/
├── App/                            # BuildoseApp, RootTabView, AppEnvironment
├── Core/
│   ├── Auth/                       # AppAuth-iOS OAuth 2.1 PKCE session
│   ├── Cache/                      # Nuke / NukeUI image pipeline
│   ├── Models/                     # Domain models & formatters
│   ├── Networking/                 # AppConfig, GraphQLClient, queries, buildose.graphqls
│   ├── Repositories/               # Catalog, Projects, Procurement, Account
│   ├── Security/                   # KeychainTokenStore, BiometricLockManager
│   └── Theme/                      # Adaptive Apple HIG palette, spacing, haptics
├── Features/
│   ├── Home/                       # Discovery, live cities, featured & For You
│   ├── Brands/                     # Brand detail & authorized dealers
│   ├── Catalog/                    # Search, facets, adaptive grid, Compare sheet
│   ├── ProductDetail/              # Gallery, swatches, specs, PDFs, Add to BOQ
│   ├── IdeaBoards/                 # Saved shortlist & board CRUD
│   ├── Projects/                   # Projects, BOQ steppers, spaces, Create RFQ
│   ├── Procurement/                # Orders & RFQs hub, approve/cancel order
│   └── Account/                    # Profile, biometric lock, Sign In/Out
├── Shared/Components/              # StatusPill, MaterialCardView, SafariSheetView, overlays
└── Resources/                      # Info.plist, PrivacyInfo.xcprivacy, Assets.xcassets
BuildoseTests/                      # XCTest unit tests
```

---

## OAuth Configuration

The app registers the custom URL scheme `com.buildose.ios://oauth2redirect` in `Buildose/Resources/Info.plist`. Ensure this redirect URI is whitelisted on your Doorkeeper OAuth application in `~/code/buildose` (or update `BuildoseConfig` in `Buildose/Resources/Info.plist`).

---

## License

This repository is licensed under the **Functional Source License, Version 1.1, Apache 2.0 Future License** (`FSL-1.1-Apache-2.0`). See [LICENSE](LICENSE) for full terms.
