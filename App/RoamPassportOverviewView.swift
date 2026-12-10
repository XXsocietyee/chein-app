import SwiftUI

/// Same-page P005 passport header. Existing Hub links below remain the only history/album routes.
@MainActor struct RoamPassportOverviewView: View {
    let phase: RoamPassportOverviewState.Phase
    let retry: () -> Void
    /// BL-41 official-events card destination (single event detail, or the official task list).
    var officialEventDestination: ((Int?) -> AnyView)? = nil
    @Environment(\.roamPassportHistoryReader) private var serverReader
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingOpeningIntro = false

    var body: some View {
        // pages/roam _loadIntroPassport: server completed facts are the passport stats when the owner read exists.
        Group {
            if let serverReader, serverReader.isConfigured {
                RoamPassportServerSummarySection(reader: serverReader)
                Section {
                    OfficialRoamActiveCardView(destination: officialEventDestination)
                    replayIntroButton
                }
            } else {
                localOverview
            }
        }
        .cyTransparentEdgeNav()
        .fullScreenCover(isPresented: $showingOpeningIntro) {
            CYRoamOpeningIntroOverlay {
                showingOpeningIntro = false
            }
        }
    }

    private var replayIntroButton: some View {
        Button {
            CYHaptics.selection.play()
            showingOpeningIntro = true
        } label: {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: "sparkles")
                Text("roam.passport.replayIntro")
            }
        }
        .buttonStyle(.cy(.text, fullWidth: false))
        .accessibilityIdentifier("roam.passport.replayIntro")
    }

    @ViewBuilder private func secondaryStats(_ summary: RoamPassportSummary) -> some View {
        statTile("roam.passport.shopVisits") {
            if let shops = summary.knownShopVisits { Text(shops, format: .number) }
            else { Text("roam.passport.unknown").accessibilityLabel(Text("roam.passport.unknown.a11y")) }
        }.accessibilityIdentifier("roam.passport.shops")
        statTile("roam.passport.activeDays") {
            if let days = summary.activeDays { Text(days, format: .number) }
            else { Text("roam.passport.unknown").accessibilityLabel(Text("roam.passport.unknown.a11y")) }
        }.accessibilityIdentifier("roam.passport.days")
        statTile("roam.experience.knownDistance") {
            if let distance = summary.knownKilometers {
                Text(distance, format: .number.precision(.fractionLength(1))) + Text(verbatim: " km")
            } else { Text("roam.passport.unknown").accessibilityLabel(Text("roam.passport.unknown.a11y")) }
        }.accessibilityIdentifier("roam.passport.distance")
    }

    private func statTile<Value: View>(_ label: LocalizedStringKey, @ViewBuilder value: () -> Value) -> some View {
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
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, CYDS.Space.x2)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func passportLuxuryCard(_ summary: RoamPassportSummary) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        let foilBorder = LinearGradient(
            colors: [
                CYNight.foilA.opacity(0.65),
                CYNight.lanternHot.opacity(0.45),
                CYNight.foilC.opacity(0.30),
                CYDS.Tone.hairline
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        return VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                Image(systemName: "globe.asia.australia.fill")
                    .foregroundStyle(CYNight.lantern)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("roam.passport.title")
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                    Text("roam.passport.subtitle")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                Spacer(minLength: CYDS.Space.x2)
                replayIntroButton
            }

            // Design pass roam (P1 one glance, one number): walks taken is the hero; shops, days and
            // distance sit in a quiet row under it (stacked when English runs long, P12).
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("roam.experience.trips")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                CYLiveCounter(summary.trips, label: "roam.experience.trips", style: .data2XL)
            }
            .accessibilityIdentifier("roam.passport.trips")

            Divider()

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: CYDS.Space.x2) { secondaryStats(summary) }
                VStack(alignment: .leading, spacing: CYDS.Space.x2) { secondaryStats(summary) }
            }

            districtStampProgress(summary)
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: cardShape)
        .overlay(cardShape.strokeBorder(foilBorder, lineWidth: 1))
    }

    private func districtStampProgress(_ summary: RoamPassportSummary) -> some View {
        let collected = max(summary.knownShopVisits ?? 0, summary.trips)
        let step = 12
        let target = collected == 0 ? step : ((collected / step) + 1) * step
        let progress = min(1, max(0, Double(collected) / Double(target)))
        let barShape = RoundedRectangle(cornerRadius: CYDS.Radius.pill, style: .continuous)
        let fillGradient = LinearGradient(
            colors: [CYNight.foilA, CYNight.lanternHot],
            startPoint: .leading,
            endPoint: .trailing
        )
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack {
                Text("roam.passport.zoneProgress")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer()
                Text(verbatim: "\(collected)/\(target)")
                    .cyText(.caption, monospacedDigit: true)
                    .foregroundStyle(CYNight.lantern)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    barShape.fill(CYDS.Tone.raised)
                    barShape
                        .fill(fillGradient)
                        .frame(width: max(progress > 0 ? CYDS.Space.x2 : 0, geo.size.width * progress))
                        .animation(CYMotion.Token.smooth.resolved(reduceMotion: reduceMotion), value: progress)
                }
            }
            .frame(height: CYDS.Space.x2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roam.passport.districtProgress")
    }

    private var localOverview: some View {
        Section("roam.passport.title") {
            switch phase {
            case .unloaded:
                CYSkeleton(label: "roam.loading").accessibilityIdentifier("roam.passport.loading")
            case .failed(let error):
                RoamExperienceIssue(error: error, retry: retry)
                    .accessibilityIdentifier("roam.passport.error")
            case .loaded(let summary):
                passportLuxuryCard(summary)
                    .listRowInsets(EdgeInsets(top: CYDS.Space.x2, leading: CYDS.Space.pageX, bottom: CYDS.Space.x2, trailing: CYDS.Space.pageX))
                    .listRowBackground(Color.clear)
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
