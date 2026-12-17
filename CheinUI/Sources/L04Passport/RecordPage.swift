import SwiftUI
import CheinDesign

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
    @State private var askPhotos: Bool
    @State private var pinID: String?
    @State private var showDirections = false
    @State private var castTick = 0
    @State private var localScrim: CGFloat = 0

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
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L04Header(
                    title: L04Copy.thisRoam,
                    subtitle: mode == "normal" ? CheinCopy(zh: "\(run.dateFull.zh) · \(run.start)", en: "\(run.dateFull.en) · \(run.start)") : nil
                )
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.ground)
        .overlay { recordSheets }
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
            L04StateBox(symbol: "exclamationmark.triangle", title: L04Copy.cannotOpenRoam, actionTitle: L04Copy.retry) {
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
        case "gone":
            L04StateBox(symbol: "lock", title: L04Copy.footprintHidden, actionTitle: L04Copy.goRoam) {
                session.open(CheinLink.to("roam"))
            }
        case "normal", "share-drawing", "share-no-track", "share-private", "share-nolink", "share-fail", "share-unmade", "share-denied":
            replay
            facts
            section(L04Copy.rewards)
            if run.medals.isEmpty {
                Text(L04Copy.noNewReward.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
                    .padding(.horizontal, CheinSpace.side)
            } else {
                VStack(spacing: 0) {
                    ForEach(run.medals, id: \.zh) { medal in
                        rewardRow(medal)
                    }
                }
            }
            section(L04Copy.litPlaces)
            VStack(spacing: 0) {
                ForEach(shownPlaces) { place in
                    placeRow(place)
                }
            }
            CheinButton(L04Copy.shareCard.text(lang)) { showCard = true }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
        default:
            EmptyView()
        }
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

    private func section(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.title3, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .l04Wrap()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
    }

    private var replay: some View {
        // `.§replay`: header strip 14/16, a 240pt map edge to edge, then a 4pt track — all clipped to a 22pt card.
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(L04Copy.thisRoute.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l04Wrap()
                    Text(run.dateFull.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                }
                Spacer(minLength: CheinSpace.side)
                L04Hit(haptic: .light) { toggleReplay() } label: {
                    HStack(spacing: CheinRadius.xs) {
                        Text(replayTitle.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .l04Wrap()
                        if playing == false {
                            Image(systemName: "play.fill")
                                .font(.chein(.caption, weight: .bold))
                        }
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s + CheinRadius.xs / 4)
            L04FogMap(scene: .record(run.route), walked: CGFloat(progress) / 100) { id in
                pinID = id
            }
            .frame(maxWidth: .infinity)
            .frame(height: L04Metric.replay)
            .clipped()
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                track
                Text(progressLabel.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
                    .padding(.horizontal, CheinSpace.side)
            }
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinRadius.s + CheinRadius.xs / 4)
        }
        .background(CheinColor.surface)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var track: some View {
        GeometryReader { geo in
            let width = geo.size.width * CGFloat(progress) / 100
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.textPrimary.opacity(0.12))
                Capsule().fill(CheinColor.warning).frame(width: max(0, width))
            }
        }
        .frame(height: CheinRadius.xs / 2)
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.push, value: progress)
        .accessibilityValue(Text("\(progress)"))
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

    private var facts: some View {
        VStack(spacing: 0) {
            fact(L04Copy.totalDistance, "\(run.km) km")
            fact(L04Copy.duration, run.time)
            fact(L04Copy.shops, L04Copy.shopVisits(run.shops).text(lang))
            fact(L04Copy.arrivals, L04Copy.places(run.foot).text(lang))
            fact(L04Copy.exploreLevel, "\(run.pct)%")
        }
        // `.§kv`: a plain hairline list on the page ground, 20pt in from the edges — not a card.
        .padding(.horizontal, CheinSpace.side)
    }

    private func fact(_ label: CheinCopy, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
            Text(label.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.trailing)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.10))
                .frame(height: CheinRadius.xs / 16)
        }
    }

    private func rewardRow(_ medal: CheinCopy) -> some View {
        L04Hit(haptic: .light) { session.open(CheinLink.to("p3-badge-wall")) } label: {
            HStack(spacing: CheinSpace.side) {
                L04Mark(symbol: "star", gold: true)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(medal.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                    Text(L04Copy.achievement.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l04Wrap()
                }
                Spacer(minLength: CheinSpace.side)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
    }

    private func placeRow(_ place: L04Place) -> some View {
        L04Hit(haptic: .light) {
            session.selectPlace(place.id)
            session.open(CheinLink.to("poi-detail"), params: ["id": place.id])
        } label: {
            HStack(spacing: CheinSpace.side) {
                L04Mark(symbol: "mappin")
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(place.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                    Text(place.kind.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l04Wrap()
                }
                Spacer(minLength: CheinSpace.side)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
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
            GeometryReader { geo in
                CheinRadius.continuous(CheinRadius.s)
                    .fill(CheinColor.surface)
                    .frame(width: geo.size.width * 0.7, height: CheinSpace.titleToContent)
            }
            .frame(height: CheinSpace.titleToContent)
            GeometryReader { geo in
                CheinRadius.continuous(CheinRadius.s)
                    .fill(CheinColor.surface)
                    .frame(width: geo.size.width * 0.5, height: CheinSpace.side)
            }
            .frame(height: CheinSpace.side)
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

    private var recordSheets: some View {
        let shareOn = session.shareOpen
        let pinOn = pinID != nil
        return ZStack(alignment: .bottom) {
            L04SheetBackdrop(level: shareOn ? session.sheetScrim : localScrim) { closeTop() }
            L04Panel(
                isPresented: $showCard,
                covered: shareOn,
                reportsScrim: showCard && pinOn == false && showDirections == false && shareOn == false,
                onLevel: { localScrim = $0 }
            ) {
                footprintSheet
            }
            L04Panel(
                isPresented: pinPresented,
                covered: showDirections || shareOn,
                reportsScrim: pinOn && showDirections == false && shareOn == false,
                onLevel: { localScrim = $0 }
            ) {
                pinBody
            }
            L04Panel(
                isPresented: $showDirections,
                pop: true,
                reportsScrim: showDirections && shareOn == false,
                onLevel: { localScrim = $0 }
            ) {
                if let place = L04Data.places.first(where: { $0.id == pinID }) {
                    directions(place)
                }
            }
        }
        .allowsHitTesting(showCard || pinOn || showDirections || shareOn || localScrim > 0.05)
    }

    private func closeTop() {
        if session.shareOpen {
            session.shareOpen = false
        } else if showDirections {
            showDirections = false
        } else if pinID != nil {
            pinID = nil
        } else {
            showCard = false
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
                L04BusyButton(title: L04Copy.savePhotos, busyTitle: L04Copy.savedPhotos) {
                    session.dismissOverlays()
                    session.say(L04Copy.savedPhotos)
                }
                CheinButton(L04Copy.wechatShare.text(lang), kind: .secondary) {
                    session.presentShare()
                }
            }
            CheinButton(L04Copy.backToThisRoam.text(lang), kind: .secondary) { showCard = false }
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
                    L04BusyButton(title: L04Copy.savePhotos, busyTitle: L04Copy.savedPhotos) {
                        session.say(L04Copy.savedPhotos)
                    }
                    CheinButton(L04Copy.wechatShare.text(lang), kind: .secondary) {
                        session.presentShare()
                    }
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
            castButton
        }
        .padding(CheinSpace.side)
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
