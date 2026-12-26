import CoreLocation
import SwiftUI

/// MP `pages/play/utils/play-stage-pops.js` `sheetFacts`: the place card's three numbers, each only when known —
/// 距离 (from a fresh fix), 分钟步行 (80 m a minute, at most an hour) and 开放 (a plain `H–H` time range from
/// `businessTime`; all-day 00:00–23:59 and descriptive notes are left out).
struct PlayPlaceFacts: Equatable {
    static let walkMetersPerMinute = 80.0
    static let walkMaxMinutes = 60
    var distance: String?
    var walkMinutes: Int?
    var hours: String?
    var isEmpty: Bool { distance == nil && hours == nil }

    static func make(node: PlayNode, distanceMeters: Double?, locale: Locale) -> PlayPlaceFacts {
        var facts = PlayPlaceFacts()
        if let meters = distanceMeters, meters.isFinite, meters >= 0 {
            // Chinese reads the MP text (350m / 1.2km); other languages get the locale's road unit.
            facts.distance = LocaleDisplay.distanceArgument(meters: meters, zhText: PlayHUDGeometry.distanceText(meters, chinese: true), locale: locale)
            if meters > 0 {
                let minutes = max(1, Int((meters / walkMetersPerMinute).rounded(.up)))
                if minutes <= walkMaxMinutes { facts.walkMinutes = minutes }
            }
        }
        facts.hours = hours(node.businessTime)
        return facts
    }

    static func hours(_ raw: String?) -> String? {
        let text = raw ?? ""
        guard !text.isEmpty, text.range(of: #"^\s*00:00\s*[-–~\u81F3]\s*23:59\s*$"#, options: .regularExpression) == nil else { return nil }
        var shown = text.replacingOccurrences(of: ":00", with: "")
        if let range = shown.range(of: #"\s*[-~\u81F3]\s*"#, options: .regularExpression) { shown.replaceSubrange(range, with: "–") }
        let trimmed = shown.trimmingCharacters(in: .whitespaces)
        guard trimmed.range(of: #"^\d{1,2}(:\d{2})?–\d{1,2}(:\d{2})?$"#, options: .regularExpression) != nil else { return nil }
        return trimmed
    }
}

/// MP `.sheet-dist`: up to three large numbers with their small labels, city orientation only.
struct PlayPlaceFactsRow: View {
    let facts: PlayPlaceFacts
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Side by side; under each other at accessibility sizes.
    private var factLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.md))
            : AnyLayout(HStackLayout(alignment: .top, spacing: CYSpacing.xl))
    }
    var body: some View {
        factLayout {
            if let distance = facts.distance { cell(Text(verbatim: distance), "playPlace.distance") }
            if let minutes = facts.walkMinutes { cell(Text(verbatim: String(minutes)), "playPlace.walk") }
            if let hours = facts.hours { cell(Text(verbatim: hours), "playPlace.hours") }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("playPlace.facts")
    }
    private func cell(_ value: Text, _ label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xxs) {
            value.cyText(.numericTitle).monospacedDigit()
            Text(label).cyText(.meta).foregroundStyle(CYColor.textSecondary)
        }
    }
}
