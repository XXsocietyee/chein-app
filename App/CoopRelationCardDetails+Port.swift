import SwiftUI

/// Port-2: merchant venue facts that Core already projects (relation/index.wxml cy-merchant-card):
/// business hours, free/paid + capacity tags, suitable activity types.
struct CoopRelationCardDetails: View {
    let row: CoopRelationDiscoveryRow
    private func title(_ tag: CoopRelationVenueTag) -> Text {
        switch tag {
        case .freeVenue: return Text("cooprelation.venue.free")
        case .paidVenue: return Text("cooprelation.venue.paid")
        case .capacity(let value): return Text("cooprelation.venue.capacity \(value)")
        }
    }
    /// G6-a11y: the openable row is one button labelled by name / category / address, which hid these facts from
    /// VoiceOver. This is the same hours, venue tags and suitability as one spoken value (nil when there are none).
    static func accessibilitySummary(_ row: CoopRelationDiscoveryRow) -> Text? {
        var parts: [Text] = []
        if let hours = row.hours { parts.append(Text(verbatim: hours)) }
        parts += row.venueTags.map { CoopRelationCardDetails(row: row).title($0) }
        if let suit = row.suitText { parts.append(Text(verbatim: suit)) }
        guard let first = parts.first else { return nil }
        return parts.dropFirst().reduce(first) { $0 + Text(verbatim: ", ") + $1 }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let hours = row.hours {
                Label { Text(verbatim: hours) } icon: { Image(systemName: "clock") }
                    .font(.footnote).accessibilityIdentifier("cooprelation.hours")
            }
            if !row.venueTags.isEmpty {
                // a11y-dt: tags wrap onto new lines (long English, accessibility sizes) instead of running off the card.
                TemplateChipFlow(spacing: 8) {
                    ForEach(Array(row.venueTags.enumerated()), id: \.offset) { item in
                        title(item.element).cyText(.meta)
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(.quaternary, in: Capsule())
                    }
                }.accessibilityIdentifier("cooprelation.venueTags")
            }
            if let suit = row.suitText {
                Label { Text(verbatim: suit) } icon: { Image(systemName: "figure.2") }
                    .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("cooprelation.suit")
            }
        }
    }
}
