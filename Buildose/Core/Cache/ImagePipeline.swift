import Nuke
import NukeUI
import SwiftUI

/// Configures Nuke's shared image pipeline with tuned memory & disk caching for snappy catalog scrolling.
enum BuildoseImagePipeline {
    static func configure() {
        var config = ImagePipeline.Configuration()
        config.dataCache = try? DataCache(name: "com.buildose.ios.images")
        config.imageCache = ImageCache.shared
        ImageCache.shared.costLimit = 100 * 1024 * 1024 // 100 MB in-memory decoded images
        ImageCache.shared.countLimit = 250
        config.isProgressiveDecodingEnabled = true
        ImagePipeline.shared = ImagePipeline(configuration: config)
    }
}

/// Drop-in SwiftUI image component powered by NukeUI's `LazyImage`.
struct CachedAsyncImage: View {
    let urlString: String?
    var contentMode: ContentMode = .fill
    var placeholderColor: Color = BuildoseColor.stone

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var url: URL? {
        guard let urlString, !urlString.isEmpty else { return nil }
        return URL(string: urlString)
    }

    var body: some View {
        placeholderColor
            .overlay {
                if let url {
                    LazyImage(url: url) { state in
                        if let image = state.image {
                            image
                                .resizable()
                                .aspectRatio(contentMode: contentMode)
                                .transition(reduceMotion ? .identity : .opacity.animation(.easeOut(duration: 0.18)))
                        } else if state.error != nil {
                            Image(systemName: "photo")
                                .font(.title3)
                                .foregroundStyle(BuildoseColor.inkMuted.opacity(0.6))
                                .accessibilityHidden(true)
                        }
                    }
                    .pipeline(.shared)
                } else {
                    Image(systemName: "photo")
                        .font(.title3)
                        .foregroundStyle(BuildoseColor.inkMuted.opacity(0.6))
                        .accessibilityHidden(true)
                }
            }
            .clipped()
    }
}

#if DEBUG
#Preview("CachedAsyncImage Placeholder") {
    HStack(spacing: 12) {
        CachedAsyncImage(urlString: nil)
            .frame(width: 120, height: 120)
            .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
        CachedAsyncImage(urlString: "https://invalid.example.com/missing.jpg")
            .frame(width: 120, height: 120)
            .clipShape(RoundedRectangle(cornerRadius: BuildoseRadius.md, style: .continuous))
    }
    .padding()
}
#endif
