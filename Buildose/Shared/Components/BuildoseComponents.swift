import SwiftUI
#if canImport(SafariServices)
import SafariServices
#endif
#if canImport(WebKit)
import WebKit
#endif

struct StatusPill: View {
    let status: String

    private var style: (bg: Color, fg: Color) {
        switch status.lowercased() {
        case "active", "approved", "awarded", "delivered", "completed", "paid", "verified", "confirmed":
            return (BuildoseColor.successContainer, BuildoseColor.onSuccessContainer)
        case "pending", "open", "submitted", "in_review", "processing", "quoted", "planned":
            return (BuildoseColor.warningContainer, BuildoseColor.onWarningContainer)
        case "dispatched", "in_transit", "shipped", "partially_quoted":
            return (BuildoseColor.infoContainer, BuildoseColor.onInfoContainer)
        case "cancelled", "rejected", "closed", "failed", "expired":
            return (BuildoseColor.dangerContainer, BuildoseColor.onDangerContainer)
        default:
            return (BuildoseColor.stone, BuildoseColor.inkSecondary)
        }
    }

    var body: some View {
        Text(BuildoseFormatters.humanStatus(status))
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(style.bg, in: Capsule())
            .foregroundStyle(style.fg)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Status: \(BuildoseFormatters.humanStatus(status))")
    }
}

struct SwatchDotRow: View {
    let hexes: [String]
    var maxVisible: Int = 5

    var body: some View {
        if !hexes.isEmpty {
            HStack(spacing: 4) {
                ForEach(Array(hexes.prefix(maxVisible).enumerated()), id: \.offset) { _, hex in
                    if let color = Color(hexString: hex) {
                        Circle()
                            .fill(color)
                            .frame(width: 11, height: 11)
                            .overlay(Circle().strokeBorder(BuildoseColor.hairline, lineWidth: 0.75))
                    }
                }
                if hexes.count > maxVisible {
                    Text("+\(hexes.count - maxVisible)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(BuildoseColor.inkMuted)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(hexes.count) color finish\(hexes.count == 1 ? "" : "es") available")
        }
    }
}

struct MaterialCardView: View {
    let product: ProductItem
    let isSaved: Bool
    let isComparing: Bool
    let onToggleSave: () -> Void
    let onToggleCompare: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topTrailing) {
                BuildoseColor.stone
                    .frame(height: 148)
                    .frame(maxWidth: .infinity)
                    .overlay {
                        CachedAsyncImage(urlString: product.thumbnailUrls.first ?? product.imageUrls.first)
                    }
                    .clipped()
                    .accessibilityHidden(true)

                HStack(spacing: 0) {
                    Button(action: onToggleCompare) {
                        Image(systemName: isComparing ? "checkmark.circle.fill" : "square.on.square")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isComparing ? .white : BuildoseColor.ink)
                            .frame(width: 30, height: 30)
                            .background(
                                isComparing ? BuildoseColor.signalOrange : BuildoseColor.cardSurface.opacity(0.94),
                                in: Circle()
                            )
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isComparing ? "Remove \(product.name) from compare" : "Add \(product.name) to compare")

                    Button(action: onToggleSave) {
                        Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isSaved ? BuildoseColor.signalOrange : BuildoseColor.ink)
                            .frame(width: 30, height: 30)
                            .background(BuildoseColor.cardSurface.opacity(0.94), in: Circle())
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isSaved ? "Remove \(product.name) from shortlist" : "Save \(product.name) to shortlist")
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(product.brandName.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(BuildoseColor.inkMuted)
                    .lineLimit(1)

                Text(product.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BuildoseColor.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if !product.uniqueSwatches.isEmpty {
                    SwatchDotRow(hexes: product.uniqueSwatches)
                        .padding(.top, 1)
                }

                Spacer(minLength: 4)

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(product.startingPrice)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(BuildoseColor.ink)
                        .lineLimit(1)
                    if product.startingPrice != "Price on request" {
                        Text("/ \(product.unit)")
                            .font(.caption2)
                            .foregroundStyle(BuildoseColor.inkMuted)
                            .lineLimit(1)
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(BuildoseColor.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous)
                .strokeBorder(isComparing ? BuildoseColor.signalOrange : BuildoseColor.hairline, lineWidth: isComparing ? 1.5 : 0.75)
        )
        .accessibilityElement(children: .contain)
        .contextMenu {
            Button(action: onToggleSave) {
                Label(isSaved ? "Remove from Shortlist" : "Save to Shortlist", systemImage: isSaved ? "bookmark.slash" : "bookmark")
            }
            Button(action: onToggleCompare) {
                Label(isComparing ? "Remove from Compare" : "Compare Specs", systemImage: isComparing ? "minus.circle" : "square.on.square")
            }
            if let slug = product.slug, let shareURL = URL(string: "https://buildose.com/products/\(slug)") {
                ShareLink(item: shareURL) {
                    Label("Share Material", systemImage: "square.and.arrow.up")
                }
            }
        }
    }
}

struct BuildoseWordmark: View {
    @Environment(\.colorScheme) private var colorScheme
    var height: CGFloat = 24

    var body: some View {
        Image(colorScheme == .dark ? "BuildoseWordmarkDark" : "BuildoseWordmarkLight")
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .accessibilityLabel("Buildose")
    }
}

struct AuthRequiredView: View {
    let title: String
    let message: String
    let icon: String
    let onSignIn: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: icon)
        } description: {
            Text(message)
        } actions: {
            Button(action: onSignIn) {
                Text("Sign in with Buildose")
                    .fontWeight(.semibold)
                    .padding(.horizontal, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(BuildoseColor.signalOrange)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BuildoseColor.paper)
    }
}

#if canImport(SafariServices)
struct SafariSheetView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.preferredControlTintColor = UIColor(BuildoseColor.signalOrange)
        return controller
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}
#endif

struct YouTubeEmbedSheet: View {
    let video: BrandVideoItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let videoId = video.youtubeVideoId {
                    YouTubePlayerWebView(videoId: videoId)
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                        .background(Color.black)
                } else {
                    ContentUnavailableView(
                        "Video Unavailable",
                        systemImage: "video.slash",
                        description: Text("Could not load embedded player for this video.")
                    )
                    .frame(height: 220)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(video.title)
                        .font(.headline)
                        .foregroundStyle(BuildoseColor.ink)
                    if !video.brandName.isEmpty {
                        Text(video.brandName)
                            .font(.subheadline)
                            .foregroundStyle(BuildoseColor.inkMuted)
                    }
                    if let url = URL(string: video.youtubeUrl) {
                        Link(destination: url) {
                            Label("Open on YouTube", systemImage: "arrow.up.right.square")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(BuildoseColor.signalOrange)
                        }
                        .padding(.top, 6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(BuildoseSpacing.md)

                Spacer(minLength: 0)
            }
            .background(BuildoseColor.paper)
            .navigationTitle("Brand Video")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#if canImport(WebKit)
private struct YouTubePlayerWebView: UIViewRepresentable {
    let videoId: String

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.scrollView.isScrollEnabled = false
        webView.isOpaque = false
        webView.backgroundColor = .black
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        let embedURLString = "https://www.youtube-nocookie.com/embed/\(videoId)?playsinline=1&rel=0&modestbranding=1&autoplay=1"
        guard let url = URL(string: embedURLString), webView.url != url else { return }
        webView.load(URLRequest(url: url))
    }
}
#endif

struct BiometricLockOverlay: View {
    let biometricName: String
    let onUnlock: () -> Void

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                Image("BuildoseMark")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(spacing: 6) {
                    Text("Buildose is Locked")
                        .font(.title3.weight(.semibold))
                    Text("Authenticate to access your projects, BOQs, and order approvals.")
                        .font(.subheadline)
                        .foregroundStyle(BuildoseColor.inkMuted)
                        .multilineTextAlignment(.center)
                }

                Button(action: onUnlock) {
                    Label("Unlock with \(biometricName)", systemImage: "faceid")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(BuildoseColor.signalOrange)
            }
            .padding(28)
            .frame(maxWidth: 340)
            .background(BuildoseColor.cardSurface, in: RoundedRectangle(cornerRadius: BuildoseRadius.xl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: BuildoseRadius.xl, style: .continuous)
                    .strokeBorder(BuildoseColor.hairline, lineWidth: 1)
            )
            .padding()
        }
    }
}

#if DEBUG
#Preview("Status Pills & Swatches") {
    VStack(spacing: 16) {
        HStack {
            StatusPill(status: "active")
            StatusPill(status: "pending")
            StatusPill(status: "dispatched")
            StatusPill(status: "cancelled")
        }
        SwatchDotRow(hexes: ["#3E4A36", "#55644A", "#F26323", "#0F766E", "#141416", "#D4D4D8"])
        BuildoseWordmark(height: 28)
    }
    .padding()
    .background(BuildoseColor.paper)
}

#Preview("Material Card") {
    MaterialCardView(
        product: PreviewFixtures.sampleProduct,
        isSaved: true,
        isComparing: false,
        onToggleSave: {},
        onToggleCompare: {}
    )
    .frame(width: 184)
    .padding()
    .background(BuildoseColor.paper)
}

#Preview("Auth Required") {
    AuthRequiredView(
        title: "Your Projects & BOQs",
        message: "Sign in to manage Bills of Quantities, drawings, and RFQs.",
        icon: "folder.badge.person.crop",
        onSignIn: {}
    )
}

#Preview("Biometric Lock") {
    BiometricLockOverlay(biometricName: "Face ID", onUnlock: {})
}
#endif
