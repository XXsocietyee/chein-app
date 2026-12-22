import CheinRoute
import SwiftUI

/// B04: the mini-program finish report (`pages/roam` settle, `screen == 'arrive'`). Read-only: every number comes from
/// the settled, archived walk this controller owns (the same gate as `RoamSummaryCelebration`). Anything the settlement
/// or the archived record does not provide stays nil and renders as an em dash; nothing is invented or counted locally.
struct RoamFinishReport: Equatable {
    let timestamp: Int64
    let recordedAt: Date?
    /// Archived zone name; nil uses the mini-program fallback 这片街区.
    let zone: String?
    let shops: Int?
    let explorePct: Int?
    let stamps: Int?
    let xp: Int?
    /// Nil when this settlement did not include medal facts. A known zero stays 0.
    let medals: Int?
    /// MP `finish.resultIncomplete`: medals and the review are not a measured zero.
    let historyIncomplete: Bool
    let story: String?
    let track: [RoamHistoryPoint]
    let record: RoamHistoryRecord?
    /// Settle chip. Nil hides it. The live session passes `RoamFinishAddress` (no endpoint).
    var currentAddress: String? = nil

    @MainActor init?(controller: RoamLiveSessionController, history: RoamFinishedHistoryReader) {
        guard RoamSummaryCelebration.settledSessionID(controller) != nil,
              let reference = controller.completedHistory,
              let result = controller.settlement?.result else { return nil }
        let record = (try? history.history())?.first { $0.ts == reference.timestamp }
        timestamp = reference.timestamp
        recordedAt = record?.recordedAt ?? (reference.timestamp > 0 ? Date(timeIntervalSince1970: Double(reference.timestamp) / 1000) : nil)
        zone = record?.meaningfulZone
        shops = result.sessionShops ?? record?.shops
        explorePct = record?.explorePct
        stamps = record.map { $0.photos.count }
        xp = result.totalXp
        let complete = controller.settlement?.hasCompleteSettlement == true
        historyIncomplete = !complete
        if complete {
            let names = [result.medal, result.shopMedal?.name].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            medals = names.filter { !$0.isEmpty }.count
        } else {
            medals = nil
        }
        story = complete ? result.routeStory : nil
        track = controller.finishedRouteTrack ?? record?.track ?? []
        self.record = record
    }
}

/// cloud-1205 reward-moments: one haptic per moment. When the app celebration queue is mounted, the roam summary on top
/// of this page plays the finish haptic, so the page stays silent; without a queue (fixtures) it keeps its own success.
/// A typed modifier, not a closure condition in the page body (design-consistency rule "untyped haptic").
private struct RoamFinishReportHaptic: ViewModifier {
    let revealed: Bool
    @Environment(\.cyCelebrationCenter) private var celebrations

    func body(content: Content) -> some View {
        content.cyHaptic(.success, trigger: revealed && celebrations == nil, where: CYHapticTransition.isOn)
    }
}

@MainActor struct RoamFinishReportView: View {
    let report: RoamFinishReport
    let history: RoamFinishedHistoryReader
    /// MP `retryEventReport`. Nil, or an unknown report, shows no retry.
    var onRetryEventReport: (() -> Void)? = nil
    @ObservedObject private var eventHandoff = RoamOfficialEventHandoff.shared
    /// 迷雾 Mist v2 (`NativeR2Flags.mistV2`): the walk's Mist settlement replaces the report body. nil: unchanged.
    var mistResult: MistWalkResult? = nil
    var mistModel: MistSessionModel? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var showShare = false
    @State private var showStampPrinter = false
    @State private var trackedRouteStory = false
    /// Design pass roam (P8): a medal earned on this walk opens its share card.
    @State private var selectedMedal: RoamMedalShareSelection?
    /// Design pass roam (P2/P7): the hero number rolls up from 0 once when the report appears.
    @State private var revealed = false
    /// G11 §6.10: triggers the screen-edge glow once when the finish report appears.
    @State private var finishGlowTrigger = 0
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.analyticsEventClient) private var analytics

    var body: some View {
        if let mistResult, let mistModel {
            MistSettleView(result: mistResult, mist: mistModel, canShare: report.record != nil,
                           onShare: { showShare = true }, onDone: { dismiss() })
                .cyCardSheet(isPresented: $showShare, expandable: true) { shareCard }
                .cyDomainScreen(.player)
        } else {
            reportBody
        }
    }

    /// The walk's share poster in a floating card (nil record: nothing to share, the card stays empty and closes).
    @ViewBuilder private var shareCard: some View {
        if let record = report.record {
            CYFloatingCard {
                NavigationStack { RoamHistoryShareView(record: record, reader: history) }
            } footer: {
                EmptyView()
            }
        }
    }

    private var reportBody: some View {
        // cloud-1205 reward-moments (Hevy / Runna result card): date line → zone → the route card (the walked line with
        // three stats on it: distance · time · places reached, 查看漫游数据 on the card) → the other four cells →
        // 这段足迹 → stamp strip → (native P8 medals) → reached places → bottom CTA. The numbers and their sources are
        // the same as the mp-roam r3 order (pages/roam/index.wxml:893-948); only where they sit changed.
        // P30: the result is a moment, then a door — Share (bordered capsule) beside the primary Done in the bottom bar,
        // a success haptic once on appear, 漫游记录 as the minor exit under them.
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                head
                routeCard.padding(.top, CYSpacing.lg)
                grid.padding(.top, CYSpacing.xl)
                if report.historyIncomplete {
                    Text("roam.finish.resultIncomplete")
                        .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CYSpacing.lg)
                        .accessibilityIdentifier("roam.finishReport.incomplete")
                }
                eventProgress
                if let story = report.story {
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        Text("u10.roamFinish.story").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                        Text(verbatim: story).cyText(.body).foregroundStyle(CYColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, CYSpacing.xl)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("roam.finishReport.story")
                }
                RoamFinishStampStrip(photos: report.record?.photos ?? [])
                stampPrinterAction
                if !report.historyIncomplete { medalsStrip }
                reachedPlaces
            }
            .padding(.horizontal, CYSpacing.lg)
            .padding(.bottom, CYSpacing.xl)
        }
        // Liquid Dark (v3 §11): black canvas + the warm ambient glow; `cyPlainPlayer()` below keeps the scheme dark.
        .cyLiquidCanvas()
        .safeAreaInset(edge: .bottom) { bottomBar }
        // OWNER RULE 2: inline nav bar, system back kept; the actions live in the bottom bar (P30).
        .toolbar(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .modifier(RoamFinishReportHaptic(revealed: revealed))
        // G11: the finish report and its share sheets are plain player black.
        .cyPlainPlayer()
        // G11 §6.10: the screen edge glow marks the finish moment (refs-1201/edgeglow.jpg).
        .cyEdgeGlow(trigger: finishGlowTrigger, color: CYDS.Tone.success)
        // v3 §10.1: the share pages switch poster styles with a segmented control, so they open as floating cards
        // that grow into a page.
        .cyCardSheet(isPresented: $showShare, expandable: true) { shareCard }
        .cyCardSheet(isPresented: Binding(get: { selectedMedal != nil }, set: { if !$0 { selectedMedal = nil } }), expandable: true) {
            if let medal = selectedMedal {
                CYFloatingCard {
                    NavigationStack { RoamMedalShareView(selection: medal, reader: history) }
                } footer: {
                    EmptyView()
                }
            }
        }
        .cySheet(isPresented: $showStampPrinter) {
            RoamFinishStampPrinterSheet(
                photos: report.record?.photos ?? [],
                zone: report.zone,
                recordedAt: report.recordedAt
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .themeDomain(.player)
        }
        .accessibilityIdentifier("roam.finishReport")
        .task {
            guard !revealed else { return }
            if reduceMotion { revealed = true } else { withAnimation(CYMotion.reveal) { revealed = true } }
        }
        .onAppear {
            if finishGlowTrigger == 0 { finishGlowTrigger = 1 }
            guard !trackedRouteStory, report.story?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else { return }
            trackedRouteStory = true
            MiniProgramAnalytics.track(analytics, "roam_route_story_shown", bizType: "roam", pagePath: "/pages/roam/index")
        }
        .cyDomainScreen(.player)
    }

    /// P30 bottom bar: Share (bordered capsule, MP 分享 CTA) beside the one primary Done (MP ✕), then the MP minor
    /// exits. Identifiers kept.
    private var bottomBar: some View {
        // k60 #305: side by side while both labels fit whole; otherwise (large / AX sizes, long en) they stack full-width.
        VStack(spacing: CYSpacing.xs) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CYSpacing.sm) {
                    shareButton
                    doneButton
                }
                VStack(spacing: CYSpacing.sm) {
                    shareButton
                    doneButton
                }
            }
            actions
        }
        .padding(.horizontal, CYSpacing.lg).padding(.top, CYSpacing.md).padding(.bottom, CYSpacing.xs)
        // G11 §6.3: the page primary floats; no bar or background behind it.
    }
    private var shareButton: some View {
        Button { showShare = true } label: {
            Label("u10.roamFinish.share", systemImage: "square.and.arrow.up")
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.cy(.secondary, .l, fullWidth: false))
        .disabled(report.record == nil)
        .accessibilityLabel(Text("u10.roamFinish.shareLabel"))
        .accessibilityIdentifier("roam.finishReport.share")
    }
    private var doneButton: some View {
        Button { dismiss() } label: {
            Text("action.done").fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, minHeight: 44)
        }
            .buttonStyle(.cy(.primary, .l, fullWidth: false))
            .accessibilityHint(Text("u10.roamFinish.close"))
            .accessibilityIdentifier("roam.finishReport.close")
    }
    private var head: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            // MP settle__meta first: date · place. Place is the settle chip address when the live session passed one.
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.xs) {
                dateLine
                if let address = report.currentAddress {
                    Text(verbatim: "·").accessibilityHidden(true)
                    Text(verbatim: address).lineLimit(2)
                }
            }
            .cyText(.bodyCompact).foregroundStyle(CYColor.textTertiary)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roam.finishReport.dateLine")
            titleText
                .cyText(.pageTitle).foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.top, CYSpacing.lg)
    }
    private var titleText: Text {
        if let zone = report.zone { return Text("u10.roamFinish.title \(zone)") }
        return Text("u10.roamFinish.title \(appLocalized("u10.roamFinish.zoneFallback", locale: locale))")
    }
    @ViewBuilder private var dateLine: some View {
        if let date = report.recordedAt {
            // CheinZone rule 1 (replaces QA-261): the walk on the phone's clock, as the record and the share card print it.
            if CheinZone.calendar(CheinZone.player).isDateInToday(date) {
                Text("u10.roamFinish.today \(LocaleDisplay.time(date, locale: locale, timeZone: CheinZone.fixed(CheinZone.player)))")
            } else {
                Text(verbatim: CheinZone.formatted(date, .dateTime.month().day().hour().minute().locale(locale)))
            }
        } else {
            Text(verbatim: "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil))
        }
    }
    /// MP `finish.eventErr`. Unknown copy has no number and no retry. A failed report can be sent again.
    @ViewBuilder private var eventProgress: some View {
        switch eventHandoff.eventReport {
        case .unknown:
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text("roam.finish.eventUnknown.title").cyText(.bodyMedium)
                Text("roam.finish.eventUnknown.body").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roam.finishReport.eventUnknown")
            .padding(.top, CYSpacing.lg)
        case .failed:
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text("roam.finish.eventFailed.title").cyText(.bodyMedium)
                Text("roam.finish.eventFailed.body").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                if let onRetryEventReport {
                    Button("roam.finish.eventFailed.retry", action: onRetryEventReport)
                        .accessibilityIdentifier("roam.finishReport.eventRetry")
                }
            }
            .accessibilityIdentifier("roam.finishReport.eventFailed")
            .padding(.top, CYSpacing.lg)
        case .idle, .confirmed:
            EmptyView()
        }
    }
    /// MP settle__big: 处到达 (`finish.footprints`, pages/roam/index.wxml:900-901), the archived record's unique reached
    /// places (`RoamHistoryRecord.footprintCount`). On the route card it rolls up from 0 once (P2); an unarchived record
    /// shows an em dash.
    private var footprints: Int? { report.record?.footprintCount }
    private var grid: some View {
        // MP settle__grid (pages/roam/index.wxml:903-910): 公里 and 用时 sit on the route card above; the other four
        // cells stay here, 探索度 · 邮票 · 探索值 · 勋章. One row of four; values shrink before they truncate (P12).
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CYSpacing.sm, alignment: .topLeading), count: dynamicTypeSize.isAccessibilitySize ? 2 : 4),
                  alignment: .leading, spacing: CYSpacing.lg) {
            cell(report.explorePct.map { "\($0)%" }, "u10.roamFinish.explore", id: "explore")
            cell(report.stamps.map(String.init), "u10.roamFinish.stamps", id: "stamps")
            cell(report.xp.map { $0 > 0 ? "+\($0)" : "0" }, "u10.roamFinish.xp", id: "xp")
            cell(report.medals.map(String.init), "u10.roamFinish.medals", id: "medals")
        }
    }
    /// Design pass roam (P8 rewards are objects you keep): each medal of this walk is a tile with its name; a tap
    /// opens its share card (`RoamMedalShareView`), and 漫游记录 below keeps the collection one tap away.
    @ViewBuilder private var medalsStrip: some View {
        let medals = report.record.map { RoamMedalShareSelection.selections(for: $0) } ?? []
        if !medals.isEmpty {
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                Text("roam.experience.rewards").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    .accessibilityAddTraits(.isHeader)
                ForEach(medals) { medal in
                    Button { selectedMedal = medal } label: {
                        HStack(spacing: CYSpacing.md) {
                            Image(systemName: medal.card.kind == .shop ? "storefront.circle.fill" : "medal.fill")
                                .font(.title)
                                .foregroundStyle(CYColor.medalGold)
                                .symbolEffect(.bounce, value: revealed && !reduceMotion)
                                .frame(width: 44, height: 44)
                                .accessibilityHidden(true)
                            Text(verbatim: medal.card.name).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: CYSpacing.sm)
                            Image(systemName: "square.and.arrow.up").foregroundStyle(CYColor.textSecondary)
                                .accessibilityHidden(true)
                        }
                        .padding(CYSpacing.md)
                        .background(.background.secondary, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("roam.medalShare.open") + Text(verbatim: ": " + medal.card.name))
                    .accessibilityIdentifier("roam.finishReport.medal." + medal.card.kind.rawValue)
                }
            }
            .padding(.top, CYSpacing.xl)
        }
    }
    /// MP `settle__places` (wxml:932, index.js:4861): the reached places of this walk (done, not demo), names only,
    /// in walk order, before the route map. Unnamed or repeated places are skipped.
    @ViewBuilder private var reachedPlaces: some View {
        let names = reachedPlaceNames
        if !names.isEmpty {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                ForEach(names, id: \.self) { name in
                    Text(verbatim: name).cyText(.body).foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, CYSpacing.xl)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roam.finishReport.places")
        }
    }
    private var reachedPlaceNames: [String] {
        var seen = Set<String>()
        var names: [String] = []
        for place in report.record?.pois ?? [] where !place.isDemoEntry {
            let name = place.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty, seen.insert(name).inserted { names.append(name) }
        }
        return names
    }
    private func cell(_ value: String?, _ label: LocalizedStringKey, id: String) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text(verbatim: value ?? "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: value)).cyText(.dataXL).italic().foregroundStyle(CYColor.textPrimary)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).cyText(.bodyCompact).foregroundStyle(CYColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roam.finishReport.\(id)")
    }
    /// The share-card top: the walked line (the archived track, never an invented loop) with three stats on it.
    /// No track: the same card says so and still carries the stats; an unknown stat is an em dash.
    private var routeCard: some View {
        let shape = RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous)
        return ZStack(alignment: .bottom) {
            Group {
                if report.track.count > 1, let record = report.record {
                    RoamRouteSketchView(record: record)
                } else {
                    ZStack {
                        shape.fill(.background.secondary)
                        Label("u10.roamFinish.noTrack", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                            .cyText(.bodyCompact).foregroundStyle(CYColor.textPrimary)
                            .padding(.horizontal, CYSpacing.lg).padding(.vertical, CYSpacing.sm)
                            .accessibilityIdentifier("roam.finishReport.noTrack")
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 300)
            HStack(alignment: .top, spacing: CYSpacing.md) {
                // i18n r1 locale: miles in the US, km in CN.
                cardStat(report.record?.distance.map { LocaleDisplay.roadNumber(kilometers: $0, locale: locale).formatted(.number.precision(.fractionLength(1)).locale(locale)) },
                         LocaleDisplay.usesMiles(locale) ? "unit.mile.abbr" : "design.roam.km", id: "distance")
                cardStat(report.record?.durationText, "roam.live.stat.time", id: "time")
                cardStat(footprints.map { String(revealed ? $0 : 0) }, "design.roam.footprints", id: "footprints",
                         spoken: footprints.map(String.init))
                    .contentTransition(reduceMotion ? .opacity : .numericText(value: footprints.map { Double(revealed ? $0 : 0) } ?? 0))
            }
            .padding(CYSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            // The stats read on any route: a scrim of the night-map ground under them, nothing drawn over the line itself.
            .background(LinearGradient(colors: [CYNight.ink0.opacity(0), CYNight.ink0.opacity(0.88)], startPoint: .top, endPoint: .bottom))
        }
        .clipShape(shape)
        .overlay(alignment: .topTrailing) {
            if history.identity != nil {
                NavigationLink {
                    RoamHistoryDetailView(reader: history, timestamp: report.timestamp)
                } label: {
                    Label("u10.roamFinish.data", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                        .cyText(.label).foregroundStyle(CYColor.textPrimary)
                        .padding(.horizontal, CYSpacing.lg).frame(minHeight: 44)
                        .cyGlass(in: Capsule()) // map control on glass, reads on any map style
                }
                .buttonStyle(.plain)
                .padding(CYSpacing.md)
                .accessibilityIdentifier("roam.finishedHistory.record.open")
            }
        }
    }
    /// One stat on the route card: large value, quiet label, white on the night ground.
    private func cardStat(_ value: String?, _ label: LocalizedStringKey, id: String, spoken: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text(verbatim: value ?? "—").cyText(.dataXL).italic().monospacedDigit().foregroundStyle(CYDS.Tone.onMedia)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.onMedia.opacity(0.72))
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(PageTemplateVoiceOver.spoken(optional: spoken ?? value))
        .accessibilityIdentifier("roam.finishReport.\(id)")
    }
    /// Minor exits under Share / Done: 漫游记录 (MP settle__minor) and, when medals were earned, the badge wall
    /// (P8: a kept medal has a share and a collection exit).
    private var actions: some View {
        VStack(spacing: CYSpacing.sm) {
            if history.identity != nil {
                if (report.medals ?? 0) > 0 {
                    NavigationLink { RoamBadgeWallDestination(roamReader: history).cyPushedChrome() } label: {
                        Label("design.roam.medals.collection", systemImage: "square.grid.2x2")
                            .cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.cy(.text, .l))
                    .accessibilityIdentifier("roam.finishReport.collection")
                }
                NavigationLink { RoamHistoryView(reader: history) } label: {
                    Text("u10.roamFinish.history").cyText(.bodyMedium).foregroundStyle(CYColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("roam.finishedHistory.history.open")
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var stampPrinterAction: some View {
        let photos = report.record?.photos ?? []
        if !photos.isEmpty {
            Button {
                showStampPrinter = true
            } label: {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "printer.fill")
                        .cyText(.cardTitle)
                        .accessibilityHidden(true)
                    Text(verbatim: ChannelCopy.text("打印印章明信片", "Print stamp postcard", locale: locale))
                        .cyText(.label)
                }
                .foregroundStyle(CYDS.Tone.text)
                .frame(maxWidth: .infinity, minHeight: CYDS.Size.button)
                .cyGlass(in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, CYDS.Space.x3)
            .accessibilityLabel(Text(verbatim: ChannelCopy.text("打印印章明信片", "Print stamp postcard", locale: locale)))
            .accessibilityIdentifier("roam.finishReport.printPostcard")
        }
    }
}

@MainActor private struct RoamFinishStampPrinterSheet: View {
    let photos: [String]
    let zone: String?
    let recordedAt: Date?
    @State private var isTorn = false
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                Text(verbatim: ChannelCopy.text("打印印章明信片", "Print stamp postcard", locale: locale))
                    .cyText(.sheetTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: 0) {
                    RoamStampPrinterView(torn: isTorn)
                    postcardBody
                        .offset(y: isTorn ? CYDS.Space.x3 : -CYDS.Space.x2)
                }

                Button {
                    withAnimation(CYMotion.token(.snappy, reduceMotion: reduceMotion)) {
                        isTorn.toggle()
                    }
                } label: {
                    Text(verbatim: isTorn
                         ? ChannelCopy.text("重新装纸打印", "Print another copy", locale: locale)
                         : ChannelCopy.text("撕下印章明信片", "Tear off postcard", locale: locale))
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.button)
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("roam.finishReport.printer.tearButton")
            }
            .padding(CYDS.Space.x4)
        }
        .background(CYDS.Tone.bg)
        .cyPlainPlayer()
        .sensoryFeedback(.impact(weight: .medium), trigger: isTorn)
        .accessibilityIdentifier("roam.finishReport.printer.sheet")
    }

    private var postcardBody: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack {
                Text(verbatim: zone ?? ChannelCopy.text("这片街区", "City roam", locale: locale))
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: CYDS.Space.x2)
                Text(verbatim: ChannelCopy.text("\(photos.count) 枚印章", "\(photos.count) stamps", locale: locale))
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text2)
            }

            if let firstPhoto = photos.first {
                RoamStampPhotoView(path: firstPhoto)
                    .frame(maxWidth: .infinity, minHeight: 160, maxHeight: 220)
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }

            if let recordedAt {
                Text(verbatim: CheinZone.formatted(recordedAt, .dateTime.month().day().hour().minute().locale(locale)))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }
}
