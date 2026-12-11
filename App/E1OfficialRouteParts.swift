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

/// MP `official-routes` `.orl-card`: the cover only when `previewImg` is present, then the name and the meta line.
/// vf 12-11 (official-routes/index.wxss): radius-lg 32rpx (16 pt), bg-elevated over the whole card, no border,
/// body padding space-3 / space-4 (12 / 16 pt), name card-title 600, meta label in text-secondary, gap space-1.
struct OfficialRouteCard: View {
    let route: OfficialRoute
    let chinese: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(spacing: 0) {
            // MP cover is 320rpx tall on a 686rpx-wide card (750 − 2 × page-x 32rpx). No bundled stand-in when previewImg is empty.
            if let cover = OfficialRouteHTTPS.url(route.previewImage) {
                OfficialRouteRemoteImage(url: cover, aspect: 686.0 / 320.0)
            }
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
        }
        // MP `.orl-card { background: bg-elevated; overflow: hidden }`: one fill behind cover and body, no stroke.
        .background(CYDS.Tone.card)
        .clipShape(shape)
        .contentShape(shape)
        .accessibilityElement(children: .combine)
    }
}

/// MP `official-route`: route name, `metaText` subtitle, cover only when one exists, then 节点（N） and flat stop rows.
/// vf 12-11: the name is the page's large title (MP cy-page-title, set by `OfficialRouteDetailView`); the body keeps
/// the `.pt__sub` meta line, the 360rpx cover (radius-lg), 节点（N） (body 600, text-secondary) and `.orr-node` rows
/// (padding space-3, radius-md 24rpx = 12 pt, 56rpx order ring, 112rpx thumb at radius-sm 16rpx = 8 pt).
struct OfficialRouteDetailContent: View {
    let detail: OfficialRouteDetail
    let chinese: Bool
    @Environment(\.openURL) private var openURL
    // MP `.orr-node__no` 56rpx and `.orr-node__img` 112rpx at 0.52 pt/rpx (390 pt screen).
    @ScaledMetric(relativeTo: .body) private var orderSide: CGFloat = 29
    @ScaledMetric(relativeTo: .body) private var thumbSide: CGFloat = 58
    private var route: OfficialRoute { detail.route }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                // MP `.pt__sub` under the large title: font-body, text-secondary (the name itself is the nav large title).
                let meta = OfficialRouteMeta.text(route, chinese: chinese)
                if !meta.isEmpty {
                    Text(verbatim: meta)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // MP cover is 360rpx tall on the 686rpx-wide body.
                if let cover = OfficialRouteHTTPS.url(route.previewImage) {
                    OfficialRouteRemoteImage(url: cover, aspect: 686.0 / 360.0)
                        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                }
                // MP `.orr__sec`: font-body (28rpx) 600, text-secondary.
                Text("officialRoute.detail.nodes \(detail.nodes.count)")
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityAddTraits(.isHeader)
                if detail.nodes.isEmpty {
                    // MP cy-empty kind="empty" title 这条线路还没有节点 (no sub, no action).
                    CYEmptyState(systemImage: "mappin.slash", "officialRoute.detail.noNodes")
                        .frame(maxWidth: .infinity)
                } else {
                    VStack(spacing: CYDS.Space.x3) {
                        ForEach(detail.nodes) { node in
                            nodeRow(node)
                        }
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x6)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
    }

    @ViewBuilder private func nodeRow(_ node: OfficialRouteNode) -> some View {
        let located = node.latitude != nil && node.longitude != nil
        let row = nodeBody(node)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(
                located
                    ? "officialRoute.detail.nodeLocation \(node.order) \(node.name)"
                    : "officialRoute.detail.node \(node.order) \(node.name)"
            ))
        if let lat = node.latitude, let lng = node.longitude,
           let url = OfficialRouteDetailView.mapURL(lat: lat, lng: lng, name: node.name) {
            // MP hover-class cy-pressed only on located stops: the 0.97 press + light haptic.
            Button { openURL(url) } label: { row }
                .buttonStyle(.cyPressable)
        } else {
            row
        }
    }

    private func nodeBody(_ node: OfficialRouteNode) -> some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            Text(verbatim: String(node.order))
                .cyText(.bodyCompact)
                .foregroundStyle(CYColor.brand)
                .frame(width: orderSide, height: orderSide)
                .overlay(Circle().strokeBorder(CYColor.brand, lineWidth: CYDS.Size.hairline))
            // MP `.orr-node__main` gap 4rpx.
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: node.name)
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                if !node.address.isEmpty {
                    Text(verbatim: node.address)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if node.stayMinutes > 0 {
                    Text("officialRoute.detail.stay \(OfficialRouteFormat.duration(node.stayMinutes, chinese: chinese))")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let thumb = OfficialRouteHTTPS.url(node.imageURL) {
                OfficialRouteRemoteImage(url: thumb, aspect: 1)
                    .frame(width: thumbSide, height: thumbSide)
                    // MP radius-sm 16rpx.
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Space.x2, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
        .padding(CYDS.Space.x3)
        .frame(maxWidth: .infinity, alignment: .leading)
        // MP `.orr-node`: bg-elevated, radius-md 24rpx.
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
    }
}

/// https only. Anything else is not a remote image this page can show, and it is not replaced with a bundled photo.
private enum OfficialRouteHTTPS {
    static func url(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), url.scheme?.lowercased() == "https" else { return nil }
        return url
    }
}

/// The remote photo, or the card fill while it loads or fails. No generated or bundled stand-in.
private struct OfficialRouteRemoteImage: View {
    let url: URL
    var aspect: CGFloat
    var body: some View {
        Color.clear
            .aspectRatio(aspect, contentMode: .fit)
            .overlay {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        CYDS.Tone.card
                    }
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}
