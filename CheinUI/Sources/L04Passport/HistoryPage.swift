import SwiftUI
import CheinDesign

struct HistoryPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var runs: [L04Run]
    @State private var loadingMore = false
    @State private var canLoadMore: Bool

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
        _runs = State(initialValue: state == "partial" ? Array(L04Data.runs.prefix(2)) : L04Data.runs)
        _canLoadMore = State(initialValue: state == "normal")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L04Header(title: L04Copy.history)
                if mode == "signed-out" {
                    L04StateBox(symbol: "person", title: L04Copy.loginToView, detail: L04Copy.loginHistory, actionTitle: L04Copy.login) {
                        session.open(CheinLink.to("login"))
                    }
                } else if mode == "error" {
                    L04StateBox(symbol: "exclamationmark.triangle", title: L04Copy.historyFailed, actionTitle: L04Copy.retry) {
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(900))
                            session.succeed()
                            mode = "normal"
                            runs = L04Data.runs
                            canLoadMore = true
                        }
                    }
                } else if mode == "loading" {
                    Text(L04Copy.readingHistory.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap()
                        .padding(.horizontal, CheinSpace.side)
                    skeleton
                } else {
                    if mode == "partial" {
                        L04Hit(haptic: .warning) {
                            mode = "normal"
                            runs = L04Data.runs
                            canLoadMore = true
                        } label: {
                            Text(L04Copy.partialBanner.text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.destructive)
                                .l04Wrap()
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                                .padding(CheinSpace.side)
                                .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    if mode == "normal" || mode == "partial" {
                        // `.§tot` 18pt above `.§tools`, then 16pt to the fog map and to the first card.
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            totals
                            tools
                            map
                            cards
                            if canLoadMore { more }
                        }
                    } else if mode == "in-progress" {
                        tools
                        L04StateBox(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: L04Copy.roamingNow, detail: L04Copy.collectedAfter, actionTitle: L04Copy.backToMap) {
                            session.open(CheinLink.to("roam-session"))
                        }
                    } else if mode == "empty" {
                        tools
                        L04StateBox(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: L04Copy.noHistory, actionTitle: L04Copy.firstRoam) {
                            session.open(CheinLink.to("roam-start"))
                        }
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.ground)
    }

    private var totals: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                // `.§big`: 900 italic 64px — the largest Dynamic Type large title (60pt).
                Text("13.6")
                    .font(L04Font(.largeTitle, weight: .black, italic: true))
                    .dynamicTypeSize(.accessibility5)
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                Text(L04Copy.kmUnit.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            HStack(alignment: .top, spacing: CheinSpace.titleToContent) {
                mini("4", L04Copy.roamCount)
                mini("10", L04Copy.shopCount)
                mini("5:11", L04Copy.timeTaken)
            }
        }
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
    }

    private func mini(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            Text(value)
                .font(L04Font(.title2, weight: .heavy, italic: true))
                .foregroundStyle(CheinColor.textPrimary)
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .l04Wrap()
        }
        .frame(minHeight: CheinHit.minimum, alignment: .leading)
    }

    private var tools: some View {
        // `.§tools`: three equal 16pt-radius tiles 10pt apart, the prototype's calendar / filter / down glyphs.
        HStack(alignment: .top, spacing: CheinRadius.xs + CheinRadius.xs / 4) {
            tool("calendar", L04Copy.anniversary, CheinLink.to("tools-anniversary"))
            tool("line.3.horizontal.decrease", L04Copy.monthly, CheinLink.to("tools-monthly-recap"))
            tool("chevron.down", L04Copy.exportShort, CheinLink.to("tools-export"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func tool(_ symbol: String, _ title: CheinCopy, _ page: String) -> some View {
        L04Hit(haptic: .selection) { session.open(page) } label: {
            VStack(spacing: CheinRadius.xs - CheinRadius.xs / 4) {
                Image(systemName: symbol)
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(height: CheinSpace.titleToContent)
                Text(title.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap(.center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .padding(.vertical, CheinRadius.s)
            .padding(.horizontal, CheinRadius.xs - CheinRadius.xs / 4)
            .background(CheinColor.textPrimary.opacity(0.06), in: CheinRadius.continuous(CheinRadius.m))
        }
    }

    private var map: some View {
        L04Hit(haptic: .light) { session.open(CheinLink.to("roam-map")) } label: {
            ZStack(alignment: .bottomLeading) {
                L04FogMap(scene: .overview, historyOverview: true)
                L04Legend()
                    .padding(CheinRadius.xs + CheinRadius.xs / 4)
            }
            .frame(maxWidth: .infinity)
            .frame(height: L04Metric.map)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .contentShape(Rectangle())
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(L04Copy.cityMap.text(lang)))
    }

    private var cards: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            ForEach(Array(runs.enumerated()), id: \.element.id) { index, run in
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    if let month = run.month {
                        // `.§month`: 13pt bold, 20pt in, 18pt above and 8pt above its first card.
                        Text(month.text(lang))
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                            .padding(.top, index == 0 ? 0 : CheinRadius.xs)
                    }
                    runCard(run)
                }
                // rjin: each card rises 0.06 s after the one above; a card read in by 加载更多 rises on its own.
                .l04Rise(run.id == L04Data.extraRun.id ? 0 : index, step: 0.06)
            }
        }
    }

    private func runCard(_ run: L04Run) -> some View {
        L04Hit(haptic: .light) {
            session.selectRun(run.id)
            session.open(CheinLink.to("roam-record"), state: "normal", params: ["ts": run.id])
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                L04FogMap(scene: .card(run.route))
                    .frame(height: L04Metric.cardMap)
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                        Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(run.title.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l04Wrap()
                        Spacer(minLength: CheinSpace.side)
                        Text(run.dateCard.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: CheinSpace.titleToContent) {
                        pair(run.km, L04Copy.kmUnit)
                        pair(L04Copy.shopsCount(run.shops).text(lang), L04Copy.shops)
                        pair(run.time, L04Copy.timeTaken)
                    }
                    if run.medals.isEmpty == false || run.stamps > 0 {
                        HStack(spacing: CheinRadius.xs) {
                            ForEach(run.medals, id: \.zh) { _ in
                                L04Mark(symbol: "star", gold: true, compact: true)
                            }
                            if run.stamps > 0 {
                                Text(L04Copy.stamps(run.stamps).text(lang))
                                    .font(.chein(.caption, weight: .medium))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .lineLimit(1)
                                    // .chip: a 26 pt pill, not a tap target (the whole card is).
                                    .padding(.horizontal, CheinRadius.xs)
                                    .padding(.vertical, CheinRadius.xs / 2)
                                    .background(CheinColor.secondaryFill, in: Capsule())
                            }
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
        }
        .accessibilityLabel(Text("\(run.dateCard.text(lang)) \(run.title.text(lang)) \(run.km) km"))
        .accessibilityValue(Text(runSummary(run)))
    }

    private func runSummary(_ run: L04Run) -> String {
        var details = [
            "\(L04Copy.shops.text(lang)) \(run.shops)",
            "\(L04Copy.timeTaken.text(lang)) \(run.time)"
        ]
        for medal in run.medals {
            details.append("\(L04Copy.achievement.text(lang)) \(medal.text(lang))")
        }
        if run.stamps > 0 {
            details.append(L04Copy.stamps(run.stamps).text(lang))
        }
        return details.joined(separator: lang == .zh ? "，" : ", ")
    }

    private func pair(_ value: String, _ label: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
            Text(value)
                .font(L04Font(.title3, weight: .heavy, italic: true))
                .foregroundStyle(CheinColor.textPrimary)
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
        }
    }

    private var more: some View {
        L04Hit(haptic: .selection) { loadMore() } label: {
            Text((loadingMore ? L04Copy.readingHistory : L04Copy.loadMoreHistory).text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap(.center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private var skeleton: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<3, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.card)
                    .fill(CheinColor.surface)
                    .frame(height: L04Metric.cardMap)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
        .l04Shimmer()
    }

    private func loadMore() {
        guard loadingMore == false else { return }
        loadingMore = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            runs.append(L04Data.extraRun)
            loadingMore = false
            canLoadMore = false
        }
    }
}
