import SwiftUI

/// MP `subpackageRoam/utils/official-route.js` metaText: city · distance (公里) · duration (分钟), skipping blanks.
enum OfficialRouteMeta {
    static func text(_ route: OfficialRoute, chinese: Bool) -> String {
        return [route.city, distance(route, chinese: chinese), OfficialRouteFormat.duration(route.totalMinutes, chinese: chinese)]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }
    /// `3 公里` / `3 km` / `1.9 mi`; empty when the route has no distance.
    static func distance(_ route: OfficialRoute, chinese: Bool) -> String {
        var distance = OfficialRouteFormat.distance(route.distanceKm)
        if chinese, distance.hasSuffix(" km") { distance = String(distance.dropLast(3)) + " 公里" }
        // en-layout r3: US English reads road distances in miles, like the play HUD (`LocaleDisplay.distance`).
        if !chinese, !distance.isEmpty, LocaleDisplay.usesMiles(Locale.current) {
            distance = LocaleDisplay.distance(kilometers: route.distanceKm, locale: Locale.current) ?? distance
        }
        return distance
    }
}

/// mp-roam r3 P47: a route page leads with its numbers. The MP subtitle `metaText` (city · distance · duration)
/// keeps the city as the meta line; distance, duration and the stop count (MP 节点（N）) read as one numerals
/// strip. Blank values drop out; the strip stacks when the columns do not fit (AX sizes, long English).
struct OfficialRouteNumbersStrip: View {
    let route: OfficialRoute
    let stops: Int
    let chinese: Bool
    @Environment(\.cyPalette) private var palette

    private struct Item: Identifiable {
        let id: String
        let label: LocalizedStringKey
        let value: String
    }

    private var items: [Item] {
        var out: [Item] = []
        let distance = OfficialRouteMeta.distance(route, chinese: chinese)
        if !distance.isEmpty { out.append(Item(id: "distance", label: "share.card.stat.distance", value: distance)) }
        let duration = OfficialRouteFormat.duration(route.totalMinutes, chinese: chinese)
        if !duration.isEmpty { out.append(Item(id: "duration", label: "share.card.stat.duration", value: duration)) }
        if stops > 0 { out.append(Item(id: "stops", label: "share.card.stat.stops", value: String(stops))) }
        return out
    }

    var body: some View {
        let items = self.items
        if !items.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            Divider()
                                .frame(height: 28)
                                .overlay(CYDS.Tone.hairline)
                        }
                        metricCell(item)
                            .frame(maxWidth: .infinity)
                    }
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    ForEach(items) { item in
                        metricCell(item, alignment: .leading)
                    }
                }
            }
            .padding(.vertical, CYDS.Space.x3)
            .padding(.horizontal, CYDS.Space.x2)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
            )
            .accessibilityIdentifier("officialRoute.detail.numbers")
        }
    }

    private func metricCell(_ item: Item, alignment: HorizontalAlignment = .center) -> some View {
        VStack(alignment: alignment, spacing: CYDS.Space.x1) {
            Text(verbatim: item.value)
                .cyText(.numericTitle, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(item.label)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// MP `official-routes` `.orl-card`: cover art with bundled fallback when `previewImg` is absent,
/// then the name and the meta line.
struct OfficialRouteCard: View {
    let route: OfficialRoute
    let chinese: Bool

    private var remoteCoverURL: String? {
        let trimmed = route.previewImage.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(spacing: 0) {
            Color.clear.aspectRatio(16.0 / 10.0, contentMode: .fit)
                .overlay {
                    E1CoverArt(
                        seed: route.name,
                        symbol: "point.topleft.down.to.point.bottomright.curvepath",
                        imageURL: remoteCoverURL,
                        debugLabel: false,
                        fallbackImage: MPAsset.BannerCover.routeCityCover,
                        fallbackFills: true
                    )
                    .scaledToFill()
                }
                .clipped()
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: route.name)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                let meta = OfficialRouteMeta.text(route, chinese: chinese)
                if !meta.isEmpty {
                    Text(verbatim: meta)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CYDS.Tone.card)
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
        .accessibilityElement(children: .combine)
    }
}

/// Visual-first official route detail: full-bleed `CYFullBleedHero`, compact 3-column metrics strip,
/// and photo-led `CYExpandableNodeCard` stops (tap a located stop → Apple Maps).
struct OfficialRouteDetailContent: View {
    let detail: OfficialRouteDetail
    let chinese: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Stops whose `imgUrl` failed to load fall back to bundled photography.
    @State private var failedNodeImages: Set<String> = []
    private var route: OfficialRoute { detail.route }

    private var remoteCoverURL: String? {
        let trimmed = route.previewImage.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                heroSection
                VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                    OfficialRouteNumbersStrip(route: route, stops: detail.nodes.count, chinese: chinese)
                    stops
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.bottom, CYDS.Space.x8)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(CYDS.Tone.bg.ignoresSafeArea())
    }

    private var heroSection: some View {
        let heroHeight: CGFloat = dynamicTypeSize.isAccessibilitySize ? 280 : 320
        return CYFullBleedHero(height: heroHeight, blurStart: 0.42) {
            E1CoverArt(
                seed: route.name,
                symbol: "point.topleft.down.to.point.bottomright.curvepath",
                imageURL: remoteCoverURL,
                debugLabel: false,
                fallbackImage: MPAsset.BannerCover.routeCityCover,
                fallbackFills: true
            )
            .scaledToFill()
        } caption: {
            if !route.city.isEmpty {
                Label {
                    Text(verbatim: route.city)
                } icon: {
                    Image(systemName: "mappin.and.ellipse").accessibilityHidden(true)
                }
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(Color.white)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x1)
                .cyGlass(in: Capsule())
            }
            Text(verbatim: route.name)
                .cyText(.pageTitle)
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var stops: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("officialRoute.detail.nodes \(detail.nodes.count)")
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            if detail.nodes.isEmpty {
                // MP cy-empty kind="empty" 这条线路还没有节点.
                ContentUnavailableView("officialRoute.detail.noNodes", systemImage: "mappin.slash")
                    .padding(.vertical, CYDS.Space.x6)
                    .frame(maxWidth: .infinity)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            } else {
                VStack(spacing: CYDS.Space.x3) {
                    ForEach(detail.nodes) { node in
                        nodeCard(node)
                    }
                }
            }
        }
    }

    private func nodeCard(_ node: OfficialRouteNode) -> some View {
        let stayText = node.stayMinutes > 0
            ? OfficialRouteFormat.duration(node.stayMinutes, chinese: chinese)
            : nil
        let subtitle = !node.address.isEmpty ? node.address : stayText
        let badge = (!node.address.isEmpty && stayText != nil) ? stayText : nil
        return CYExpandableNodeCard(
            index: node.order,
            title: node.name,
            subtitle: subtitle,
            badge: badge,
            initiallyExpanded: false
        ) {
            nodeThumbnail(node)
        } expandedContent: {
            nodeExpandedBody(node)
        }
        .accessibilityLabel(Text(
            node.latitude != nil
                ? "officialRoute.detail.nodeLocation \(node.order) \(node.name)"
                : "officialRoute.detail.node \(node.order) \(node.name)"
        ))
    }

    @ViewBuilder
    private func nodeThumbnail(_ node: OfficialRouteNode) -> some View {
        let fallback = Self.stopFallbackPhoto(order: node.order)
        if !failedNodeImages.contains(node.id), let thumbURL = OfficialRouteNodeThumb.url(from: node.imageURL) {
            PlayerFeedRemoteImage(url: thumbURL, maxPixel: 168, placeholder: {
                fallback.resizable().scaledToFill()
            }, failure: {
                fallback.resizable().scaledToFill()
                    .onAppear { failedNodeImages.insert(node.id) }
            })
        } else {
            fallback.resizable().scaledToFill()
        }
    }

    @ViewBuilder
    private func nodeExpandedBody(_ node: OfficialRouteNode) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if !node.address.isEmpty {
                Label {
                    Text(verbatim: node.address)
                } icon: {
                    Image(systemName: "mappin.and.ellipse").accessibilityHidden(true)
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
            }
            if node.stayMinutes > 0 {
                Label {
                    Text("officialRoute.detail.stay \(OfficialRouteFormat.duration(node.stayMinutes, chinese: chinese))")
                } icon: {
                    Image(systemName: "clock").accessibilityHidden(true)
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            }
            if let lat = node.latitude, let lng = node.longitude,
               let url = OfficialRouteDetailView.mapURL(lat: lat, lng: lng, name: node.name) {
                Link(destination: url) {
                    Label {
                        Text(verbatim: node.name)
                    } icon: {
                        Image(systemName: "arrow.up.right.circle.fill").accessibilityHidden(true)
                    }
                    .cyText(.label, weight: .medium)
                    .foregroundStyle(CYDS.Tone.link)
                }
                .accessibilityLabel(Text("officialRoute.detail.nodeLocation \(node.order) \(node.name)"))
            }
        }
    }

    private static let stopFallbackGallery: [Image] = [
        MPAsset.BannerCover.routeCityCover,
        MPAsset.BannerCover.feCoffee,
        MPAsset.BannerCover.feStyle,
        MPAsset.BannerCover.feNight,
        MPAsset.BannerCover.feTea,
        MPAsset.BannerCover.feCraft
    ]

    private static func stopFallbackPhoto(order: Int) -> Image {
        stopFallbackGallery[abs(max(0, order - 1)) % stopFallbackGallery.count]
    }
}

private enum OfficialRouteNodeThumb {
    /// Same https gate as `E1CoverArt`: anything else is not a remote image this page can show.
    static func url(from imageURL: String) -> URL? {
        let raw = imageURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: raw), url.scheme?.lowercased() == "https" else { return nil }
        return url
    }
}
