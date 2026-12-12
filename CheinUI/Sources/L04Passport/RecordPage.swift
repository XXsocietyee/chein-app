import SwiftUI
import CheinDesign

struct RecordPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var playing = false
    @State private var progress: Int = 100
    @State private var finished = true
    @State private var showCard = false

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var run: L04Run { L04Data.runs[0] }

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
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case "loading":
            Text(L04Copy.readingThis.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
                .padding(.horizontal, CheinSpace.side)
            skeleton
        case "shared-loading":
            Text(L04Copy.openingShared.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
                .padding(.horizontal, CheinSpace.side)
            skeleton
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
                session.open("roam")
            }
        default:
            replay
            facts
            L04SectionTitle(text: L04Copy.rewards.text(lang))
            if run.medals.isEmpty {
                Text(L04Copy.noNewReward.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
                    .padding(.horizontal, CheinSpace.side)
            } else {
                ForEach(run.medals, id: \.zh) { medal in
                    L04IconRow(symbol: "star.fill", title: medal.text(lang), subtitle: L04Copy.achievement.text(lang)) {
                        session.open("p3-badge-wall")
                    }
                }
            }
            L04SectionTitle(text: L04Copy.litPlaces.text(lang))
            let count = max(1, min(3, run.shops))
            ForEach(L04Data.places.prefix(count)) { place in
                L04IconRow(symbol: "mappin", title: place.name.text(lang), subtitle: place.kind.text(lang), tint: CheinColor.textPrimary) {
                    session.open("poi-detail")
                }
            }
            CheinButton(L04Copy.shareCard.text(lang)) { showCard = true }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
        }
    }

    private var replay: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(L04Copy.thisRoute.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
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
                        Image(systemName: playing ? "forward.fill" : "play.fill")
                            .font(.chein(.caption, weight: .bold))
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
                .overlay(alignment: .bottom) {
                    L04Bar(fraction: CGFloat(progress) / 100)
                        .padding(CheinSpace.side)
                }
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

    private var replayTitle: CheinCopy {
        if playing { return L04Copy.skip }
        if finished { return L04Copy.replayAgain }
        return L04Copy.replay
    }

    private var progressLabel: CheinCopy {
        if playing { return L04Copy.following(progress) }
        return L04Copy.replayDone
    }

    private var facts: some View {
        VStack(spacing: 0) {
            CheinRow(L04Copy.totalDistance.text(lang), value: "\(run.km) km")
            CheinRow(L04Copy.duration.text(lang), value: run.time)
            CheinRow(L04Copy.shops.text(lang), value: "\(run.shops)")
            CheinRow(L04Copy.arrivals.text(lang), value: L04Copy.places(run.foot).text(lang))
            CheinRow(L04Copy.exploreLevel.text(lang), value: "\(run.pct)%")
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var skeleton: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<3, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.m)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var footprintSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L04Copy.shareCard.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L04FogMap(litCount: 8, showsRoute: true)
                    .frame(height: L04Metric.cardMap)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                Text(run.title.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                Text(run.dateFull.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                HStack(spacing: CheinSpace.titleToContent) {
                    Text(run.km).font(L04Font(.title3, weight: .bold, italic: true))
                    Text("\(run.pct)%").font(L04Font(.title3, weight: .bold, italic: true))
                    Text("\(run.foot)").font(L04Font(.title3, weight: .bold, italic: true))
                }
                .foregroundStyle(CheinColor.textPrimary)
                Text(L04Copy.brand.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            L04BusyButton(title: L04Copy.savePhotos, busyTitle: L04Copy.savedPhotos) {
                session.say(L04Copy.savedPhotos)
            }
            CheinButton(L04Copy.wechatShare.text(lang), kind: .secondary) {
                showCard = false
                session.presentShare()
            }
            CheinButton(L04Copy.backToThisRoam.text(lang), kind: .secondary) { showCard = false }
        }
        .padding(CheinSpace.side)
        .l04Fill(CheinColor.ground)
    }

    private func toggleReplay() {
        if playing {
            playing = false
            finished = true
            progress = 100
            return
        }
        playing = true
        finished = false
        progress = 0
        Task { @MainActor in
            while playing && progress < 100 {
                try? await Task.sleep(for: .milliseconds(160))
                if playing == false { return }
                progress = min(100, progress + 5)
            }
            if playing {
                playing = false
                finished = true
                progress = 100
            }
        }
    }
}
