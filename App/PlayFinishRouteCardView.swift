import SwiftUI

/// 附近下一程 card from the mini-program finish sheet
/// (`pages/play/index.wxml` finish-route-recommendation + `finish-route-recommendation.js`).
/// Read-only; tapping opens the host-provided activity detail.
@MainActor struct PlayFinishRouteCardView: View {
    let card: PlayFinishRouteCard
    var destination: ((Int) -> AnyView)?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Cover, texts and price in a row; under each other at accessibility sizes.
    private var cardLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x3))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CYDS.Space.x3))
    }

    var body: some View {
        if let destination {
            NavigationLink { destination(card.activityID) } label: { content }
                .accessibilityIdentifier("playx.finishRoute.card")
        } else {
            content.accessibilityIdentifier("playx.finishRoute.card")
        }
    }

    private var content: some View {
        // Cover leads when the route has one; the price and 查看票价并购票 sit in the trailing column.
        cardLayout {
            if let cover = card.coverURL, !cover.isEmpty {
                PlayStationArtwork(image: PlayStationImage(source: cover, tier: .station), title: card.title ?? "",
                                   aspectRatio: 1, cornerRadius: CYRadius.md)
                    .frame(width: CYDS.Size.tabBar, height: CYDS.Size.tabBar)
                    .accessibilityHidden(true)
            }
            textColumn
            actionColumn
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x3)
        .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var textColumn: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text("playx.finishRoute.eyebrow").cyText(.caption).foregroundStyle(CYColor.textPrimary)
            if let title = card.title {
                Text(verbatim: title).cyText(.body, weight: .bold).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("playx.finishRoute.untitled").cyText(.body, weight: .bold).foregroundStyle(CYColor.textPrimary).fixedSize(horizontal: false, vertical: true)
            }
            if let meta = metaLine {
                Text(meta).cyText(.caption).foregroundStyle(CYColor.textTertiary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actionColumn: some View {
        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: CYDS.Space.x1) {
            price
            // Only a card that opens something says 查看票价并购票.
            if destination != nil {
                HStack(spacing: CYDS.Space.x1) {
                    Text("playx.finishRoute.action").cyText(.caption, weight: .semibold)
                    Image(systemName: "chevron.right").cyText(.caption, weight: .semibold).accessibilityHidden(true)
                }
            }
        }
        .frame(minHeight: CYDS.Size.touch, alignment: .trailing)
        .foregroundStyle(CYColor.textPrimary)
    }

    @ViewBuilder private var price: some View {
        switch card.price {
        case .from(let amount)?:
            // `money-format.js` decimalText + 「起」: whole yuan has no fraction.
            Text("playx.finishRoute.priceFrom \(Self.decimalText(amount))").cyText(.caption, weight: .semibold, monospacedDigit: true)
        case .free?:
            Text("playx.finishRoute.free").cyText(.caption, weight: .semibold)
        case nil:
            EmptyView()
        }
    }

    private var metaLine: LocalizedStringKey? {
        let distance = card.distanceMeters.map { meters -> String in
            let parts = PlayFinishRouteCard.distanceParts(meters)
            let zh = parts.kilometres ? appLocalized("playx.finishRoute.km \(parts.value)", locale: locale) : appLocalized("playx.finishRoute.m \(parts.value)", locale: locale)
            return LocaleDisplay.distanceArgument(meters: meters, zhText: zh, locale: locale)
        }
        switch (distance, card.address) {
        case (let d?, let address?): return "playx.finishRoute.metaDistance \(d) \(address)"
        case (let d?, nil): return "playx.finishRoute.distance \(d)"
        case (nil, let address?): return "playx.finishRoute.address \(address)"
        case (nil, nil): return nil
        }
    }

    /// `utils/money-format.js` `decimalText`: whole yuan drops the fraction, otherwise one decimal, two only when the cent is non-zero.
    private static func decimalText(_ amount: Decimal) -> String {
        var cents = Decimal()
        var scaled = amount * 100
        NSDecimalRound(&cents, &scaled, 0, .plain)
        let value = NSDecimalNumber(decimal: cents).int64Value
        let sign = value < 0 ? "-" : ""
        let magnitude = value < 0 ? -value : value
        if magnitude == 0 { return "0" }
        let whole = magnitude / 100
        let fraction = magnitude % 100
        if fraction == 0 { return sign + String(whole) }
        if fraction % 10 == 0 { return sign + "\(whole).\(fraction / 10)" }
        return sign + String(format: "%d.%02d", whole, fraction)
    }
}
