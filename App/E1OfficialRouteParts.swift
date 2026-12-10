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
struct OfficialRouteCard: View {
    let route: OfficialRoute
    let chinese: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(spacing: 0) {
            // MP cover is 320rpx tall on a 750rpx page. No bundled stand-in when previewImg is empty.
            if let cover = OfficialRouteHTTPS.url(route.previewImage) {
                OfficialRouteRemoteImage(url: cover, aspect: 750.0 / 320.0)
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
            .background(CYDS.Tone.card)
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
        .accessibilityElement(children: .combine)
    }
}

/// MP `official-route`: route name, `metaText` subtitle, cover only when one exists, then 节点（N） and flat stop rows.
struct OfficialRouteDetailContent: View {
    let detail: OfficialRouteDetail
    let chinese: Bool
    @Environment(\.openURL) private var openURL
    @ScaledMetric(relativeTo: .body) private var orderSide: CGFloat = 28
    @ScaledMetric(relativeTo: .body) private var thumbSide: CGFloat = 56
    private var route: OfficialRoute { detail.route }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text(verbatim: route.name)
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                let meta = OfficialRouteMeta.text(route, chinese: chinese)
                if !meta.isEmpty {
                    Text(verbatim: meta)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // MP cover is 360rpx tall on a 750rpx page.
                if let cover = OfficialRouteHTTPS.url(route.previewImage) {
                    OfficialRouteRemoteImage(url: cover, aspect: 750.0 / 360.0)
                        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                }
                Text("officialRoute.detail.nodes \(detail.nodes.count)")
                    .cyText(.body, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityAddTraits(.isHeader)
                if detail.nodes.isEmpty {
                    ContentUnavailableView { Text("officialRoute.detail.noNodes") }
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
            Button { openURL(url) } label: { row }
                .buttonStyle(.plain)
        } else {
            row
        }
    }

    private func nodeBody(_ node: OfficialRouteNode) -> some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            Text(verbatim: String(node.order))
                .cyText(.body)
                .foregroundStyle(CYColor.brand)
                .frame(width: orderSide, height: orderSide)
                .overlay(Circle().strokeBorder(CYColor.brand, lineWidth: CYDS.Size.hairline))
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: node.name)
                    .cyText(.body, weight: .semibold)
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
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
        .padding(CYDS.Space.x3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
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
