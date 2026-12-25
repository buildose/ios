import SwiftUI

/// Native Apple Photos–style full-screen image gallery with swipe, pinch-to-zoom,
/// pan, double-tap zoom, share, and accessible dismiss control.
struct FullScreenImageViewer: View {
    let imageUrls: [String]
    let title: String
    @State private var currentIndex: Int
    @Environment(\.dismiss) private var dismiss

    init(imageUrls: [String], initialIndex: Int = 0, title: String = "") {
        self.imageUrls = imageUrls
        self.title = title
        let clamped = max(0, min(initialIndex, max(imageUrls.count - 1, 0)))
        self._currentIndex = State(initialValue: clamped)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            if imageUrls.isEmpty {
                ContentUnavailableView(
                    "No Images",
                    systemImage: "photo",
                    description: Text("No full-resolution images are available.")
                )
                .foregroundStyle(.white)
            } else {
                TabView(selection: $currentIndex) {
                    ForEach(Array(imageUrls.enumerated()), id: \.offset) { index, url in
                        ZoomableImagePage(urlString: url)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: imageUrls.count > 1 ? .automatic : .never))
                .ignoresSafeArea()
            }

            topBar
        }
        .statusBarHidden(true)
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial.opacity(0.85), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close full-screen image")

            VStack(alignment: .leading, spacing: 1) {
                if !title.isEmpty {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                if !imageUrls.isEmpty {
                    Text("\(currentIndex + 1) / \(imageUrls.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.8))
                }
            }

            Spacer()

            if imageUrls.indices.contains(currentIndex), let shareURL = URL(string: imageUrls[currentIndex]) {
                ShareLink(item: shareURL) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.ultraThinMaterial.opacity(0.85), in: Circle())
                }
                .accessibilityLabel("Share image")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .environment(\.colorScheme, .dark)
    }
}

private struct ZoomableImagePage: View {
    let urlString: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    private let minScale: CGFloat = 1
    private let maxScale: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            CachedAsyncImage(urlString: urlString, contentMode: .fit, placeholderColor: .black)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in
                            let next = lastScale * value.magnification
                            scale = min(max(next, minScale), maxScale)
                        }
                        .onEnded { _ in
                            if scale <= 1.05 {
                                resetZoom()
                            } else {
                                lastScale = scale
                            }
                        }
                )
                .simultaneousGesture(
                    DragGesture(minimumDistance: 10)
                        .onChanged { value in
                            guard scale > 1 else { return }
                            offset = CGSize(
                                width: lastOffset.width + value.translation.width,
                                height: lastOffset.height + value.translation.height
                            )
                        }
                        .onEnded { _ in
                            if scale <= 1 {
                                offset = .zero
                                lastOffset = .zero
                            } else {
                                lastOffset = offset
                            }
                        }
                )
                .onTapGesture(count: 2) {
                    if scale > 1 {
                        resetZoom()
                    } else {
                        let apply = {
                            scale = 2.5
                            lastScale = 2.5
                        }
                        if reduceMotion { apply() } else { withAnimation(.snappy(duration: 0.25), apply) }
                    }
                }
        }
    }

    private func resetZoom() {
        let apply = {
            scale = 1
            lastScale = 1
            offset = .zero
            lastOffset = .zero
        }
        if reduceMotion { apply() } else { withAnimation(.snappy(duration: 0.25), apply) }
    }
}

#if DEBUG
#Preview("FullScreenImageViewer") {
    FullScreenImageViewer(
        imageUrls: [
            "https://invalid.example.com/1.jpg",
            "https://invalid.example.com/2.jpg",
        ],
        initialIndex: 0,
        title: "UniTerra Avocatus"
    )
}
#endif
