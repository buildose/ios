import SwiftUI

struct HomeStyleCollectionsSection: View {
    let collections: [StyleCollectionItem]
    let onFallbackTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Style Collections")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(collections) { collection in
                        if let brandId = collection.brandId, !brandId.isEmpty {
                            NavigationLink {
                                BrandDetailView(
                                    brand: BrandSummary(
                                        id: brandId,
                                        name: collection.brandName,
                                        slug: "",
                                        tagline: "",
                                        isVerified: true
                                    )
                                )
                            } label: {
                                card(for: collection)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button(action: onFallbackTap) {
                                card(for: collection)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }

    private func card(for collection: StyleCollectionItem) -> some View {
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

struct HomeTopicsSection: View {
    let topics: [TopicItem]
    let onTapTopic: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Discover Topics")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(topics) { topic in
                        Button(action: onTapTopic) {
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
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BuildoseSpacing.md)
            }
        }
    }
}

struct HomeBrandVideosSection: View {
    let videos: [BrandVideoItem]
    let onSelectVideo: (BrandVideoItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Brand Videos")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(videos) { video in
                        Button {
                            onSelectVideo(video)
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
}

struct HomeUpcomingEventsSection: View {
    let events: [EventItem]
    let onOpenURL: (URL) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Upcoming Events")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(events) { event in
                        Button {
                            if let urlStr = event.eventUrl, let url = URL(string: urlStr) {
                                onOpenURL(url)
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
}

struct HomeCompetitionsSection: View {
    let competitions: [CompetitionItem]
    let onOpenURL: (URL) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Competitions & Awards")
                .font(.headline)
                .foregroundStyle(BuildoseColor.ink)
                .padding(.horizontal, BuildoseSpacing.md)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(competitions) { item in
                        Button {
                            if let urlStr = item.entryUrl, let url = URL(string: urlStr) {
                                onOpenURL(url)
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
}
