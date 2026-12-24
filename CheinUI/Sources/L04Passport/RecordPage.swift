import SwiftUI
import CheinDesign
import CheinRoute

struct RecordPage: View {
    let state: String
    /// The prototype's `data-params` — `ts` names the run (`RJ.sessions.find(x => x.ts === params.ts)`).
    var params: [String: String] = [:]
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var playing = false
    @State private var progress: Int = 100
    @State private var hasPlayed = false
    @State private var showCard: Bool
    /// ui-1 walk-share: 分享这次漫游 (`RecordShareSheet`); its 存成图片 opens the card above.
    @State private var showWalkShare = false
    /// `walk-share` (CheinHost) opens 分享这次漫游 once, after the record is on screen (as `map-display` on the map).
    @State private var walkShareSeeded = false
    @State private var askPhotos: Bool
    @State private var pinID: String?
    @State private var showDirections = false
    @State private var castTick = 0

    init(state: String, params: [String: String] = [:]) {
        self.state = state
        self.params = params
        _mode = State(initialValue: state)
        _showCard = State(initialValue: Self.opensShare(state))
        _askPhotos = State(initialValue: state == "share-denied")
    }

    /// The share-card sheet opens over the record. The open-error replaces the page; the denial is a dialog.
    private static func opensShare(_ state: String) -> Bool {
        switch state {
        case "share-drawing", "share-no-track", "share-private", "share-nolink", "share-fail", "share-unmade":
            return true
        default:
            return false
        }
    }

    private var run: L04Run { L04Data.run(params["ts"]) }
    private var shownPlaces: [L04Place] {
        let count = max(1, min(L04Data.places.count, run.shops))
        return Array(L04Data.places.prefix(count))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L04Header(title: L04Copy.thisRoam, showsShare: showsRecord && mode != "server-fact", onShare: { showWalkShare = true })
                // Reference roam-record: the date / status line sits 16 pt under the large title (was 30).
                VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                    content
                }
                .padding(.top, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.ground)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // `.r4-cta`: the one primary capsule, sticky over a fade into the page ground.
            if showsRecord && mode != "server-fact" {
                CheinButton(RecordShareText.title.text(lang)) { showWalkShare = true }
                    .padding(.horizontal, CheinPaperMetric.side)
                    .padding(.top, 14)
                    .padding(.bottom, 10)
                    .cheinBottomFade(overlapping: 14)
            }
        }
        .overlay { recordSheets }
        .recordShareSheet(isPresented: $showWalkShare, runID: params["ts"] ?? run.id) { showCard = true }
        .overlay {
            if askPhotos {
                L04Confirm(
                    title: L04Copy.needPhotos,
                    message: L04Copy.photosRetrySave,
                    confirm: L04Copy.goSettings,
                    cancel: L04Copy.cancel,
                    onConfirm: {
                        askPhotos = false
                        session.say(L04Copy.goSettings)
                    },
                    onCancel: { askPhotos = false }
                )
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: askPhotos)
        .onAppear { checkFound() }
        .task {
            // `walk-share` (CheinHost): 分享这次漫游 up over the record (reference roam-record-share). A sheet bound to
            // true before the page is on screen never shows, so it opens here, once (as `map-display` in RoamMapView).
            guard state == "walk-share", !walkShareSeeded else { return }
            walkShareSeeded = true
            showWalkShare = true
        }
        .onChange(of: session.overlayTick) { _, _ in
            showCard = false
            pinID = nil
            showDirections = false
        }
    }

    private var pinPresented: Binding<Bool> {
        Binding(
            get: { pinID != nil },
            set: { if $0 == false { pinID = nil; showDirections = false } }
        )
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case "loading":
            status(L04Copy.readingThis)
            skeletonBars
        case "shared-loading":
            status(L04Copy.openingShared)
            detailSkeleton
        case "error":
            L04StateBox(symbol: "exclamationmark.triangle", title: L04Copy.cannotOpenRoam, detail: L04Copy.networkAgain, actionTitle: L04Copy.retry, style: .plain) {
                recover()
            }
        case "share-open-error":
            L04StateBox(symbol: "exclamationmark.triangle", title: L04Copy.trailWontOpen, actionTitle: L04Copy.retry) {
                recover()
            }
        case "missing-param":
            L04StateBox(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: L04Copy.missingRoam, actionTitle: L04Copy.backToHistory) {
                session.pop()
            }
        case "notfound":
            // roam.js `notfound`: ui.empty with the info glyph, 找不到这次漫游, 返回漫游历史 (back).
            L04StateBox(symbol: "info.circle", title: L04Copy.missingRoam, actionTitle: L04Copy.backToHistory, style: .halo) {
                session.pop()
            }
        case "gone":
            L04StateBox(symbol: "lock", title: L04Copy.footprintHidden, actionTitle: L04Copy.goRoam) {
                session.open(CheinLink.to("roam"))
            }
        case "normal", "no-track", "server-fact", "no-places", "no-rewards", "share-drawing", "share-no-track", "share-private", "share-nolink", "share-fail", "share-unmade", "share-denied", "walk-share":
            // owner-1219f R4 roam-record: moment title, map card with 回放, 3 × 2 numbers, 点亮的地点, 解锁奖励.
            VStack(alignment: .leading, spacing: 0) {
                L04Moment(title: run.title.text(lang), kicker: L04Copy.setOut(run.dateFull, run.start).text(lang))
                Group {
                    if mode == "no-track" || mode == "server-fact" { noMap } else { replay }
                }
                .padding(.top, 18)
                CheinPaperStats([
                    CheinPaperStat(L04Copy.distanceShort.text(lang), value: run.km, unit: "km"),
                    CheinPaperStat(L04Copy.timeTaken.text(lang), value: run.time),
                    CheinPaperStat(L04Copy.explored.text(lang), value: "\(run.pct)%"),
                    CheinPaperStat(L04Copy.shopsShort.text(lang), value: "\(run.shops)"),
                    CheinPaperStat(L04Copy.arrivedShort.text(lang), value: "\(run.foot)"),
                    CheinPaperStat(L04Copy.sealsShort.text(lang), value: "\(run.stamps)")
                ], size: 30, columns: 3)
                .padding(.top, 24)
                CheinPaperGroupTitle(L04Copy.placesLit.text(lang))
                L04SealList {
                    if litPlaces.isEmpty {
                        L04SealRow(lead: .none, title: L04Copy.noNewPlaces.text(lang))
                    }
                    ForEach(Array(litPlaces.enumerated()), id: \.element.id) { index, place in
                        placeRow(place, divider: index > 0)
                    }
                }
                CheinPaperGroupTitle(L04Copy.rewardsUnlocked.text(lang))
                L04SealList {
                    if medals.isEmpty {
                        L04SealRow(lead: .none, title: L04Copy.noNewRewards.text(lang))
                    }
                    ForEach(Array(medals.enumerated()), id: \.element.zh) { index, medal in
                        rewardRow(medal, divider: index > 0)
                    }
                }
            }
        default:
            EmptyView()
        }
    }

    /// Live data registered but this page is not hosted by the app's run detail: a `ts` that names none of the runs
    /// this page can draw is a record the read did not find, so the page shows `notfound` instead of a sample run.
    private func checkFound() {
        guard mode == "normal", l04Live(L04PassportData.self) != nil else { return }
        guard let ts = params["ts"], ts.isEmpty == false else { return }
        let known: Bool = L04Data.runs.contains { $0.id == ts } || L04Data.extraRun.id == ts
        if known == false { mode = "notfound" }
    }

    private func recover() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            session.succeed()
            mode = "normal"
        }
    }

    private func status(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.subhead))
            .foregroundStyle(CheinColor.textSecondary)
            .l04Wrap()
            .padding(.horizontal, CheinSpace.side)
            .accessibilityAddTraits(.updatesFrequently)
    }

    /// `.r4-map`: a 220 pt map card (22 pt corners) with the glass 回放 chip bottom-right; the track stays hidden.
    private var replay: some View {
        L04FogMap(scene: .record(run.route), walked: CGFloat(progress) / 100) { id in
            pinID = id
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(alignment: .bottomTrailing) {
            Button { toggleReplay() } label: {
                HStack(spacing: 6) {
                    Image(systemName: playing ? "forward.end.fill" : "play.fill")
                        .font(.chein(.caption, weight: .bold))
                        .accessibilityHidden(true)
                    Text(replayTitle.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(CheinPaper.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(CheinPaper.ink.opacity(0.16), lineWidth: 0.5))
                .contentShape(Capsule())
            }
            .buttonStyle(CheinSealPressStyle())
            .cheinHaptic(.light, trigger: playing)
            .accessibilityValue(Text(progressLabel.text(lang)))
            .padding(10)
        }
        .animation(CheinMotion.push, value: progress)
        .padding(.horizontal, CheinPaperMetric.side)
    }

    private var litPlaces: [L04Place] { mode == "no-places" ? [] : shownPlaces }
    private var medals: [CheinCopy] { mode == "no-rewards" ? [] : run.medals }

    /// `.r4-nomap`: no continuous track (or a platform-only record) — a card with the route glyph and one line.
    private var noMap: some View {
        VStack(spacing: 8) {
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                .font(.chein(.title2))
                .accessibilityHidden(true)
            Text((mode == "server-fact" ? L04Copy.platformOnly : L04Copy.noTrack).text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .l04Wrap(.center)
        }
        .foregroundStyle(CheinPaper.ink2)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .padding(.horizontal, 16)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal, CheinPaperMetric.side)
    }

    private var replayTitle: CheinCopy {
        if playing { return L04Copy.skip }
        if hasPlayed { return L04Copy.replayAgain }
        return L04Copy.replay
    }

    private var progressLabel: CheinCopy {
        if playing && progress < 100 { return L04Copy.following(progress) }
        return L04Copy.replayDone
    }

    private var showsRecord: Bool {
        switch mode {
        case "normal", "no-track", "server-fact", "no-places", "no-rewards", "share-drawing", "share-no-track", "share-private", "share-nolink", "share-fail", "share-unmade", "share-denied", "walk-share":
            return true
        default:
            return false
        }
    }

    private func rewardRow(_ medal: CheinCopy, divider: Bool) -> some View {
        L04SealRow(lead: .seal("行", .gold), title: medal.text(lang), sub: L04Copy.medalLine.text(lang), divider: divider) {
            session.open(CheinLink.to("p3-badge-wall"))
        }
    }

    private func placeRow(_ place: L04Place, divider: Bool) -> some View {
        L04SealRow(
            lead: .seal(L04Data.placeGlyph(place.id, name: place.name.zh), .on),
            title: place.name.text(lang),
            sub: place.kind.text(lang) + " · " + L04Copy.litSuffix.text(lang),
            divider: divider
        ) {
            session.selectPlace(place.id)
            session.open(CheinLink.to("poi-detail"), params: ["id": place.id])
        }
    }

    private var skeletonBars: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<3, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.m)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.titleToContent + CheinSpace.side + CheinRadius.xs)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .l04Shimmer()
    }

    private var detailSkeleton: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.side)
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(width: 240, height: CheinSpace.titleToContent)
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(width: 170, height: CheinSpace.side)
            CheinRadius.continuous(CheinRadius.m)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
            CheinRadius.continuous(CheinRadius.m)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
        }
        .padding(.horizontal, CheinSpace.side)
        .l04Shimmer()
    }

    /// The card and pin sheets (C); directions opens from the pin sheet.
    private var recordSheets: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .l04Sheet(isPresented: $showCard) { footprintSheet }
            .background {
                Color.clear.l04Sheet(isPresented: pinPresented) {
                    pinBody.l04Sheet(isPresented: $showDirections) {
                        if let place = L04Data.places.first(where: { $0.id == pinID }) {
                            directions(place)
                        }
                    }
                }
            }
    }

    private var footprintSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L04Copy.shareCard.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
                .frame(maxWidth: .infinity)
            ScrollView {
                if shareVariant {
                    shareStateBody
                } else {
                    happyShareBody
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
        .padding(.top, CheinSpace.side)
        .frame(maxHeight: L04Metric.photoWidth + L04Metric.replay + L04Metric.tile)
    }

    private var shareVariant: Bool { Self.opensShare(mode) }

    private var happyShareBody: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L04FogMap(scene: .share)
                    .frame(height: L04Metric.cardMap)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                Text(L04Copy.miniLoop.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                Text(L04Copy.cardWhen.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
                HStack(alignment: .top, spacing: CheinSpace.titleToContent) {
                    cardStat(L04Data.cardKm, L04Copy.kmUnit)
                    cardStat(L04Data.cardExplore, L04Copy.exploreLevel)
                    cardStat(L04Data.cardReached, L04Copy.placesReached)
                }
                Text(L04Copy.cityFog.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap()
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            HStack(alignment: .top, spacing: CheinSpace.side) {
                // Nothing is written to Photos here, so the save stays in previews only.
                if CheinData.samplesAllowed {
                    L04BusyButton(title: L04Copy.savePhotos, busyTitle: L04Copy.savedPhotos) {
                        session.dismissOverlays()
                        session.say(L04Copy.savedPhotos)
                    }
                }
                wechatShare
            }
            CheinButton(L04Copy.backToThisRoam.text(lang), kind: .secondary) { showCard = false }
        }
    }

    /// 分享 of the record: live, `L04ShareSheet` would hold only 分享到… and 复制链接, so the system share sheet opens at once.
    @ViewBuilder private var wechatShare: some View {
        if CheinData.samplesAllowed {
            CheinButton(L04Copy.wechatShare.text(lang), kind: .secondary) {
                session.presentShare()
            }
        } else {
            CheinButton.share(L04Copy.wechatShare.text(lang), kind: .secondary, shareTitle: L04Copy.cityFog.text(lang),
                              text: L04Copy.cityFog.text(lang), link: CheinShareLink.link())
        }
    }

    private var shareStateBody: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if mode == "share-drawing" {
                drawingCard
            } else if mode != "share-unmade" {
                trailTicket
            }
            if let problem = shareProblem {
                L04Banner(text: problem.text, actionTitle: problem.action, busy: true, flush: true) {
                    session.say(problem.toast)
                }
            }
            if let limit = shareLimit {
                shareLimitRow(limit)
            }
            if mode != "share-drawing" && mode != "share-unmade" {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    // Nothing is written to Photos here, so the save stays in previews only.
                    if CheinData.samplesAllowed {
                        L04BusyButton(title: L04Copy.savePhotos, busyTitle: L04Copy.savedPhotos) {
                            session.say(L04Copy.savedPhotos)
                        }
                    }
                    wechatShare
                }
            }
            CheinButton(L04Copy.backToThisRoam.text(lang), kind: .secondary) { showCard = false }
        }
    }

    private var drawingCard: some View {
        VStack(spacing: CheinSpace.side) {
            ProgressView()
                .tint(CheinColor.textPrimary)
            Text(L04Copy.makingCard.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.sectionTop)
    }

    private var trailTicket: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                CheinColor.ground
                if mode == "share-no-track" {
                    Text(L04Copy.noPath.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap(.center)
                        .padding(.horizontal, CheinSpace.side)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: CheinCityStamp.photoHeight)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(L04Copy.miniLoop.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                Text(L04Copy.trailDate.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
                Text(L04Copy.cityFog.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap()
                    .padding(.top, CheinRadius.xs)
            }
            .padding(CheinCityStamp.inset)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5)
        }
    }

    private var shareProblem: (text: CheinCopy, action: CheinCopy, toast: CheinCopy)? {
        switch mode {
        case "share-fail":
            return (L04Copy.saveFailedRetry, L04Copy.retrySaving, L04Copy.retryingSave)
        case "share-unmade":
            return (L04Copy.cardNotReady, L04Copy.regenerate, L04Copy.generatingAgain)
        default:
            return nil
        }
    }

    private var shareLimit: CheinCopy? {
        switch mode {
        case "share-private": return L04Copy.sharePrivate
        case "share-nolink": return L04Copy.shareNoLink
        default: return nil
        }
    }

    private func shareLimitRow(_ copy: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
            Text(copy.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
            if mode == "share-nolink" {
                L04TextBusy(title: L04Copy.retry, label: L04Copy.regenerateLink, outcome: L04Copy.regeneratingLink)
            }
        }
    }

    private func cardStat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(value)
                .font(L04Font(.title3, weight: .bold, italic: true))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .l04Wrap()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var pinBody: some View {
        if let place = L04Data.places.first(where: { $0.id == pinID }) {
            placeCard(place)
        }
    }

    private func placeCard(_ place: L04Place) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(place.name.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
            HStack(alignment: .top, spacing: CheinSpace.side) {
                Text(place.kind.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                Text(place.note.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
            }
            HStack(alignment: .top, spacing: CheinSpace.side) {
                CheinButton(L04Copy.stronghold.text(lang), kind: .secondary) {
                    let poi = pinID ?? session.placeID
                    session.selectPlace(poi)
                    pinID = nil
                    session.open(CheinLink.to("poi-detail"), params: ["id": poi])
                }
                CheinButton(L04Copy.directions.text(lang)) { showDirections = true }
            }
            if CheinCityStampGate.isOpen { castButton }
        }
        .padding(CheinSpace.side)
        .cheinSheetBody()
    }

    private var castButton: some View {
        Button {
            castTick += 1
            pinID = nil
            session.open(CheinLink.to("city-stamp"))
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "camera")
                Text(L04Copy.castHere.text(lang))
                    .l04Wrap(.center)
            }
            .font(.chein(.body, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L04Press())
        .cheinHaptic(.medium, trigger: castTick)
    }

    private func directions(_ place: L04Place) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L04Copy.navigateTo(place.name).text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
            mapChoice(L04Copy.appleMaps, L04Copy.openedApple)
            mapChoice(L04Copy.amap, L04Copy.openedAmap)
            mapChoice(L04Copy.tencentMaps, L04Copy.openedTencent)
            CheinButton(L04Copy.cancel.text(lang), kind: .secondary) { showDirections = false }
        }
        .padding(CheinSpace.side)
        .cheinSheetBody()
    }

    private func mapChoice(_ title: CheinCopy, _ outcome: CheinCopy) -> some View {
        CheinButton(title.text(lang), kind: .secondary) {
            pinID = nil
            showDirections = false
            session.say(outcome)
        }
    }

    private func toggleReplay() {
        if playing {
            playing = false
            hasPlayed = true
            progress = 100
            return
        }
        playing = true
        hasPlayed = true
        progress = 0
        Task { @MainActor in
            while playing && progress < 100 {
                try? await Task.sleep(for: .milliseconds(160))
                if playing == false { return }
                withAnimation(CheinMotion.push) { progress = min(100, progress + 5) }
            }
            if playing {
                playing = false
                hasPlayed = true
                progress = 100
            }
        }
    }
}

/// A text link that waits, then toasts. Used for the missing trail-link retry.
private struct L04TextBusy: View {
    let title: CheinCopy
    let label: CheinCopy
    let outcome: CheinCopy
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var busy = false

    var body: some View {
        Button {
            guard busy == false else { return }
            busy = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(900))
                session.succeed()
                busy = false
                session.say(outcome)
            }
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Text(title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .l04Wrap()
                if busy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(CheinColor.accent)
                }
            }
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L04Press())
        .disabled(busy)
        .accessibilityLabel(Text(label.text(lang)))
    }
}
