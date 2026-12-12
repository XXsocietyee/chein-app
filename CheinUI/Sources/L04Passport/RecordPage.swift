import SwiftUI
import CheinDesign

struct RecordPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var playing = false
    @State private var progress: Int = 100
    @State private var hasPlayed = false
    @State private var showCard = false
    @State private var pinID: String?
    @State private var showDirections = false
    @State private var castTick = 0

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var run: L04Run { L04Data.run(session.runID) }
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
        .sheet(isPresented: $showCard) { footprintSheet }
        .sheet(isPresented: pinPresented) { pinSheet }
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
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(900))
                    session.succeed()
                    mode = "normal"
                }
            }
        case "missing-param":
            L04StateBox(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: L04Copy.missingRoam, actionTitle: L04Copy.backToHistory) {
                session.pop()
            }
        case "gone":
            L04StateBox(symbol: "lock", title: L04Copy.footprintHidden, actionTitle: L04Copy.goRoam) {
                session.open(CheinLink.to("roam"))
            }
        case "normal":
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
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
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
                            Image(systemName: "play")
                                .font(.chein(.caption, weight: .bold))
                        }
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
            .padding(.horizontal, CheinSpace.side)
            L04FogMap(litCount: 8, showsRoute: true)
                .frame(height: L04Metric.replay)
                .overlay(alignment: .bottomLeading) { pin(L04Data.places[0]).padding(CheinSpace.side) }
                .overlay(alignment: .center) { pin(L04Data.places[1]) }
                .overlay(alignment: .topTrailing) { pin(L04Data.places[2]).padding(CheinSpace.side) }
            track
            Text(progressLabel.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
                .padding(.horizontal, CheinSpace.side)
        }
        .padding(.vertical, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func pin(_ place: L04Place) -> some View {
        L04Hit(haptic: .light) { pinID = place.id } label: {
            ZStack {
                Circle()
                    .fill(place.tint)
                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                Circle()
                    .stroke(CheinColor.textPrimary, lineWidth: CheinRadius.xs / 4)
                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                Circle()
                    .fill(CheinColor.textPrimary)
                    .frame(width: CheinRadius.xs, height: CheinRadius.xs)
            }
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .accessibilityLabel(Text(place.name.text(lang)))
    }

    private var track: some View {
        GeometryReader { geo in
            let width = geo.size.width * CGFloat(progress) / 100
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule().fill(CheinColor.warning).frame(width: max(0, width))
            }
        }
        .frame(height: CheinRadius.xs)
        .padding(.horizontal, CheinSpace.side)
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
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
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
        .padding(.horizontal, CheinSpace.side)
        .overlay(alignment: .bottom) {
            Divider()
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
        L04Hit(haptic: .light) { session.open(CheinLink.to("poi-detail")) } label: {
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
        .accessibilityHidden(true)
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
        .accessibilityHidden(true)
    }

    private var footprintSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(L04Copy.shareCard.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap(.center)
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L04FogMap(litCount: 8, showsRoute: true)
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
                        session.say(L04Copy.savedPhotos)
                    }
                    CheinButton(L04Copy.wechatShare.text(lang), kind: .secondary) {
                        showCard = false
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(420))
                            session.presentShare()
                        }
                    }
                }
                CheinButton(L04Copy.backToThisRoam.text(lang), kind: .secondary) { showCard = false }
            }
            .padding(CheinSpace.side)
        }
        .l04Fill(CheinColor.ground)
        .l04Toast()
        .presentationDetents([.large])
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

    @ViewBuilder private var pinSheet: some View {
        if let place = L04Data.places.first(where: { $0.id == pinID }) {
            ScrollView {
                if showDirections {
                    directions(place)
                } else {
                    placeCard(place)
                }
            }
            .l04Fill(CheinColor.ground)
            .l04Toast()
            .presentationDetents([.large])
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
                    pinID = nil
                    session.open(CheinLink.to("poi-detail"))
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
        .buttonStyle(.plain)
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
                progress = min(100, progress + 5)
            }
            if playing {
                playing = false
                hasPlayed = true
                progress = 100
            }
        }
    }
}
