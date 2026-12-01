import SwiftUI

/// Presentation-only normalization. Keep source strings and their timezone/currency
/// semantics intact; blank optional metadata must not create empty visual rows.
enum ActivityPresentation {
    static func nonempty(_ value: String?) -> String? {
        guard let value, !value.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return nil }
        return value
    }
    static func place(_ summary: ActivitySummary) -> String? {
        nonempty(summary.addressName) ?? nonempty(summary.address)
    }
}

/// Same row rules as home: cover thumbnail, title, one date · place line, starting price. Missing values are left out.
/// A plain List row (the caller's link draws the system chevron).
struct ActivityListCard: View {
    let item: ActivitySummary
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    private var title: Text { ActivityPresentation.nonempty(item.name).map { Text(verbatim: $0) } ?? Text("activity.untitled") }
    private var metaLine: String? {
        QuestifyCardText.metaLine(date: QuestifyCardText.date(item.startDate, locale: locale, displayTimeZone: timeZone),
                                  place: ActivityPresentation.place(item))
    }
    private var symbol: String { ["figure.walk", "music.note", "camera", "leaf", "building.2", "moon.stars", "map"][abs(item.id) % 7] }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    cover(size: nil)
                    text
                }
            } else {
                HStack(alignment: .center, spacing: 12) {
                    cover(size: 64)
                    text
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func cover(size: CGFloat?) -> some View {
        if let url = QuestifyCardArtwork.safeURL(item.imageURL) {
            QuestifyCardArtwork(url: url, height: size ?? 160)
                .frame(width: size)
        } else {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: size ?? 44, height: size ?? 44)
                .accessibilityHidden(true)
        }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 2) {
            title.font(.headline).foregroundStyle(.primary).lineLimit(2)
            if let metaLine {
                Text(verbatim: metaLine).lineLimit(2)
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                if let state = E1ActivityState.of(start: item.startDate, end: item.endDate) { stateLabel(state) }
                priceLabel
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stateLabel(_ state: E1ActivityState) -> some View {
        switch state {
        case .upcoming: return Label { Text(verbatim: appLocalized("activity.list.state.upcoming", locale: locale)) } icon: { Image(systemName: "clock") }
        case .live: return Label { Text(verbatim: appLocalized("activity.list.state.live", locale: locale)) } icon: { Image(systemName: "dot.radiowaves.left.and.right") }
        case .ended: return Label { Text(verbatim: appLocalized("activity.list.state.ended", locale: locale)) } icon: { Image(systemName: "checkmark") }
        }
    }

    @ViewBuilder private var priceLabel: some View {
        if let amount = item.minimumAmount, amount >= 0 {
            if amount == 0 { Text(verbatim: appLocalized("activity.price.free", locale: locale)).foregroundStyle(CYColor.successText) }
            else { let p = LocaleDisplay.money(amount, locale: locale)  // owner decision 9: ¥12.50
                Text(verbatim: appLocalized("activity.price.from \(p)", locale: locale)).monospacedDigit() }
        }
    }
}

struct ActivityDetailHeader: View {
    let summary: ActivitySummary
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            if let url=QuestifyCardArtwork.safeURL(summary.imageURL) {
                QuestifyCardArtwork(url:url,height:dynamicTypeSize.isAccessibilitySize ? 180 : 240)
            }
            // No cover: nothing is drawn in its place.
            ActivityName(name:summary.name)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("activity.detail.name")
            ActivitySummaryMetadata(summary:summary)
            if let address=ActivityPresentation.nonempty(summary.address),
               let place=ActivityPresentation.nonempty(summary.addressName), address != place {
                QuestifyMetadataLine(label:"activity.address",value:address,systemImage:"location")
            }
        }
        // Keep the title's focus frame on its text, not the entire cover/list cell.
        // The decorative cover is hidden; a containing boundary preserves that distinction.
        .accessibilityElement(children: .contain)
    }
}

private struct ActivityName: View {
    let name: String
    private var text: Text {
        if ActivityPresentation.nonempty(name) != nil { return Text(verbatim:name) }
        return Text("activity.untitled")
    }
    var body: some View {
        text.fixedSize(horizontal:false,vertical:true)
    }
}

private struct ActivitySummaryMetadata: View {
    let summary: ActivitySummary
    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            if let date=ActivityPresentation.nonempty(summary.startDate) {
                QuestifyMetadataLine(label:"activity.date",value:date,systemImage:"calendar")
            }
            if let place=ActivityPresentation.place(summary) {
                QuestifyMetadataLine(label:"activity.location",value:place,systemImage:"mappin.and.ellipse")
            }
        }
    }
}

/// The always-visible ticket head + MP ticket__meta. The MP ticket__more disclosure lives in `ActivityTicketRow`.
struct ActivityTicketCard: View {
    let ticket: ActivityTicket
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { name; Spacer(minLength: 8); price }
                VStack(alignment: .leading, spacing: 4) { name; price }
            }
            // MP ticket__meta order (index.wxml:85): 场次时间 (or 场次时间待定) · inventory · window.
            Group {
                if let session = TopicXcxFacts.sessionTime(start: ticket.startTime, end: ticket.endTime) {
                    Label { Text(verbatim: session).monospacedDigit() } icon: { Image(systemName: "clock") }
                        .accessibilityIdentifier("activity.ticket.session.\(ticket.id)")
                } else {
                    Label { Text(verbatim: appLocalized("activity.ticket.sessionTbd", locale: locale)) } icon: { Image(systemName: "clock") }
                        .accessibilityIdentifier("activity.ticket.session.\(ticket.id)")
                }
                if ticket.isSoldOut {
                    Label { Text(verbatim: appLocalized("activity.ticket.soldOut", locale: locale)) } icon: { Image(systemName: "xmark.circle").foregroundStyle(CYColor.dangerText) }
                        .accessibilityIdentifier("activity.ticket.soldOut.\(ticket.id)")
                } else if let left = ticket.remainingInventory {
                    Label { Text(verbatim: appLocalized("activity.ticket.left \(left)", locale: locale)) } icon: { Image(systemName: "ticket").foregroundStyle(left <= 10 ? CYColor.warningText : CYColor.successText) }
                } else {
                    Label { Text(verbatim: appLocalized("activity.ticket.inventoryUnknown", locale: locale)) } icon: { Image(systemName: "questionmark.circle") }
                        .accessibilityIdentifier("activity.ticket.inventoryUnknown.\(ticket.id)")
                }
                // R7-PC-C1-5 (r8, MP utils/ticket-window.js): a session that has started / ended / closed says so on its card.
                let window = TicketWindowRule.state(for: ticket)
                if window != .available {
                    Label { Text(verbatim: window.label) } icon: { Image(systemName: "clock.badge.xmark") }
                        .accessibilityIdentifier("activity.ticket.window.\(ticket.id)")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
    private var name: some View {
        Text(verbatim:ticket.name).font(.headline).foregroundStyle(.primary).fixedSize(horizontal:false,vertical:true)
    }
    /// Unknown price reads 价格待确认 / "Price unavailable" in secondary (same key as the activity list), never a bare dash.
    private var price: some View {
        let figure: String? = ticket.price == 0 ? appLocalized("activity.price.free", locale: locale) : E1Money.yuan(ticket.price, locale: locale)
        // MP normalizeTicket `_priceText`: a ticket without a price reads 价格待定.
        return Text(verbatim: figure ?? appLocalized("activity.ticket.priceTbd", locale: locale))
            .font(figure == nil ? .subheadline : .headline).monospacedDigit()
            .foregroundStyle(figure == nil ? Color.secondary : Color.primary)
            .accessibilityIdentifier("activity.ticket.price.\(ticket.id)")
    }
}
