import SwiftUI

/// pages/roam/index passport tab (`_loadIntroPassport`): four readings 漫游 / 探店 / 活跃日 / 公里.
/// Hub links below stay the history and album routes. Anniversary, monthly recap, exploration
/// goals, capsule, and export are their own screens and are not drawn here.
@MainActor struct RoamPassportOverviewView: View {
    let phase: RoamPassportOverviewState.Phase
    let retry: () -> Void
    /// BL-41 official-events card destination (single event detail, or the official task list).
    var officialEventDestination: ((Int?) -> AnyView)? = nil
    @Environment(\.roamPassportHistoryReader) private var serverReader
    @Environment(\.locale) private var locale

    var body: some View {
        // Server completed facts are the passport stats when the owner read exists.
        if let serverReader, serverReader.isConfigured {
            RoamPassportServerSummarySection(reader: serverReader)
            Section { OfficialRoamActiveCardView(destination: officialEventDestination) }
        } else {
            localOverview
        }
    }

    @ViewBuilder private func readings(_ summary: RoamPassportSummary) -> some View {
        stat("parityB.passport.trips") {
            Text(summary.trips, format: .number)
        }.accessibilityIdentifier("roam.passport.trips")
        stat("parityB.passport.shops") {
            if let shops = summary.knownShopVisits { Text(shops, format: .number) }
            else { unknown }
        }.accessibilityIdentifier("roam.passport.shops")
        stat("parityB.passport.days") {
            if let days = summary.activeDays { Text(days, format: .number) }
            else { unknown }
        }.accessibilityIdentifier("roam.passport.days")
        stat(LocalizedStringKey(LocaleDisplay.usesMiles(locale) ? "parityB.passport.mi" : "parityB.passport.km")) {
            if let distance = summary.knownKilometers {
                Text(LocaleDisplay.roadNumber(kilometers: distance, locale: locale), format: .number.precision(.fractionLength(1)))
            } else { unknown }
        }.accessibilityIdentifier("roam.passport.distance")
    }

    /// R-02 first read: the same four readings, each value an em dash, not a spinner.
    /// Loaded identifiers stay off this row so a placeholder is not a finished read.
    @ViewBuilder private var loadingReadings: some View {
        stat("parityB.passport.trips") { loadingValue }
        stat("parityB.passport.shops") { loadingValue }
        stat("parityB.passport.days") { loadingValue }
        stat(LocalizedStringKey(LocaleDisplay.usesMiles(locale) ? "parityB.passport.mi" : "parityB.passport.km")) { loadingValue }
    }

    private var unknown: some View {
        Text("roam.passport.unknown").accessibilityLabel(Text("roam.passport.unknown.a11y"))
    }

    private var loadingValue: some View {
        Text(verbatim: RoamPassportSummary.unknownText).accessibilityLabel(Text("roam.loading"))
    }

    private func stat<Value: View>(_ label: LocalizedStringKey, @ViewBuilder value: () -> Value) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(label)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
            value()
                .cyText(.numericBody, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func readingRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: CYDS.Space.x3) { content() }
            VStack(alignment: .leading, spacing: CYDS.Space.x2) { content() }
        }
    }

    private var localOverview: some View {
        Section("roam.passport.title") {
            switch phase {
            case .unloaded:
                readingRow { loadingReadings }
                    .accessibilityIdentifier("roam.passport.loading")
            case .failed(let error):
                RoamExperienceIssue(error: error, failureTitle: "roam.w208.passport.failed", retry: retry)
                    .accessibilityIdentifier("roam.passport.error")
            case .loaded(let summary):
                readingRow { readings(summary) }
                OfficialRoamActiveCardView(destination: officialEventDestination)
                if summary.trips == 0 {
                    CYEmptyState(systemImage: "figure.walk", "roam.experience.historyEmpty")
                        .accessibilityIdentifier("roam.passport.empty")
                } else if summary.hasPartialMetrics {
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        Text("roam.passport.partial")
                        LabeledContent("roam.passport.distanceCoverage", value: "\(summary.tripsWithDistance)/\(summary.trips)")
                        LabeledContent("roam.passport.shopsCoverage", value: "\(summary.tripsWithShops)/\(summary.trips)")
                        LabeledContent("roam.passport.dateCoverage", value: "\(summary.tripsWithDate)/\(summary.trips)")
                    }.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("roam.passport.partial")
                }
                Text("roam.passport.localOnly").cyText(.meta).foregroundStyle(CYDS.Tone.text3)
                    .fixedSize(horizontal: false, vertical: true)
                Text("roam.passport.counting").cyText(.meta).foregroundStyle(CYDS.Tone.text3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }.accessibilityIdentifier("roam.passport.overview")
    }
}
