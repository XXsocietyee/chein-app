import SwiftUI
import CheinDesign
import CheinRoute

struct HistoryPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var runs: [L04Run]
    @State private var loadingMore = false
    @State private var canLoadMore: Bool
    /// Live walks when the app registered `L04PassportData`; nil keeps the prototype runs.
    @State private var live: [L04LiveRun]?
    @State private var liveTick = 0
    /// QA-109: the `liveTick` whose read finished. Coming back from 月度回顾 re-runs `.task`; a finished read is not
    /// restarted (that refetch got cancelled, -999, and blanked the page), and loaded rows are never dropped.
    @State private var loadedTick: Int?
    @State private var interruptedReads = 0
    /// Server passport totals, so the summary shows even when this device holds no walks.
    @State private var summary: L04LiveSummary?

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
        _runs = State(initialValue: state == "partial" ? Array(L04Data.runs.prefix(2)) : L04Data.runs)
        _canLoadMore = State(initialValue: state == "normal")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L04Header(title: L04Copy.history, titleSpacing: 0)
                    .padding(.bottom, 20)
                if mode == "signed-out" {
                    historyState(symbol: "person.fill", title: L04Copy.loginToView, detail: L04Copy.loginHistory, actionTitle: L04Copy.login) {
                        session.open(CheinLink.to("login"))
                    }
                } else if mode == "error" {
                    historyState(symbol: "exclamationmark.triangle.fill", title: L04Copy.historyFailed, actionTitle: L04Copy.retry) {
                        if isLive {
                            liveTick += 1
                            return
                        }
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
                        L04Hit(haptic: .light) {
                            mode = "normal"
                            runs = L04Data.runs
                            canLoadMore = true
                        } label: {
                            Text(L04Copy.partialBanner.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.destructive)
                                .l04Wrap()
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
                                .frame(minHeight: CheinHit.minimum, alignment: .top)
                                .contentShape(Rectangle())
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.xs)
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
                        if summary != nil { totals.padding(.bottom, CheinSpace.side) }
                        tools.padding(.bottom, CheinSpace.side)
                        historyState(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: L04Copy.roamingNow, detail: L04Copy.collectedAfter, actionTitle: L04Copy.backToMap) {
                            session.open(CheinLink.to("roam-session"))
                        }
                    } else if mode == "empty" {
                        if summary != nil { totals.padding(.bottom, CheinSpace.side) }
                        tools.padding(.bottom, CheinSpace.side)
                        historyState(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: L04Copy.noHistory, actionTitle: L04Copy.firstRoam) {
                            session.open(CheinLink.to("roam-start"))
                        }
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinAmbientGround())
        .task(id: liveTick) { await loadLive() }
    }

    private var isLive: Bool { CheinData.resolve(L04PassportData.self) != nil }

    private func loadLive() async {
        guard let data = CheinData.resolve(L04PassportData.self) else { return }
        guard data.l04SignedIn else {
            mode = "signed-out"
            return
        }
        guard loadedTick != liveTick else { return }
        if live == nil { mode = "loading" }
        let result: CheinLoad<L04LiveHistory> = await data.l04History()
        if Task.isCancelled { return }
        if case .loaded(let value) = await data.l04Summary(), !Task.isCancelled { summary = value }
        switch result {
        case .loaded, .empty: loadedTick = liveTick
        case .failed, .loading: break
        }
        switch result {
        case .loaded(let value):
            if value.runs.isEmpty {
                live = []
                runs = []
                canLoadMore = false
                mode = value.walkInProgress ? "in-progress" : "empty"
            } else {
                live = value.runs
                runs = L04HistoryLive.runs(value.runs)
                canLoadMore = false
                withAnimation(CheinMotion.push) { mode = "normal" }
            }
        case .empty:
            live = []
            runs = []
            canLoadMore = false
            mode = "empty"
        case .failed:
            // A failed refresh keeps the rows already on screen; only a first read with nothing shown is an error.
            if live?.isEmpty == false { break }
            mode = "error"
        case .loading:
            // The read was interrupted (cancelled transport) without this task being cancelled: read again, at most twice.
            if live == nil, interruptedReads < 2 {
                interruptedReads += 1
                liveTick += 1
            }
        }
    }

    private func historyState(
        symbol: String, title: CheinCopy, detail: CheinCopy? = nil,
        actionTitle: CheinCopy, action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .frame(width: 56, height: 56)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .l04Wrap(.center)
            if let detail {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
            }
            L04Hit(haptic: .medium, action: action) {
                Text(actionTitle.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .l04Wrap(.center)
                    .padding(.horizontal, CheinRadius.card)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .padding(.top, 10)
        }
        .foregroundStyle(CheinColor.textPrimary)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinRadius.card)
        .padding(.vertical, 32)
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 28)
    }

    private var totals: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                // `.§big`: 900 italic 64px — the largest Dynamic Type large title (60pt).
                Text(totalKilometers)
                    .font(L04Font(.largeTitle, weight: .black, italic: true))
                    .dynamicTypeSize(.accessibility5)
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                Text(L04Copy.kmUnit.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            HStack(alignment: .top, spacing: CheinSpace.titleToContent) {
                if let summary, settled?.isEmpty ?? true {
                    mini("\(summary.trips)", L04Copy.roamCount)
                    mini(summary.shops.map(String.init) ?? "—", L04Copy.shopCount)
                    mini("—", L04Copy.timeTaken)
                } else if let settled {
                    mini("\(max(settled.count, summary?.trips ?? 0))", L04Copy.roamCount)
                    mini(summary?.shops.map(String.init) ?? "\(settled.reduce(0) { $0 + ($1.shops ?? 0) })", L04Copy.shopCount)
                    mini(L04HistoryLive.totalTime(settled), L04Copy.timeTaken)
                } else {
                    mini("4", L04Copy.roamCount)
                    mini("10", L04Copy.shopCount)
                    mini("5:11", L04Copy.timeTaken)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
    }

    /// Server distance first (all walks); confirmed device walks only when the server did not send it.
    private var totalKilometers: String {
        if let km = summary?.kilometers { return String(format: "%.1f", km) }
        if let settled { return L04HistoryLive.totalKilometers(settled) }
        return summary == nil ? "13.6" : "—"
    }

    /// Live walks the server has confirmed; a syncing walk has no stats to add.
    private var settled: [L04LiveRun]? { live?.filter { !$0.syncing } }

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
        // `.§tools`: equal pills 10pt apart, icon beside the label (filter / download). 那年今日 is hidden (P30).
        HStack(alignment: .top, spacing: CheinRadius.xs + CheinRadius.xs / 4) {
            tool("line.3.horizontal.decrease", L04Copy.monthly, CheinLink.to("tools-monthly-recap"))
            tool("square.and.arrow.down", L04Copy.exportShort, CheinLink.to("tools-export"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func tool(_ symbol: String, _ title: CheinCopy, _ page: String) -> some View {
        L04Hit(haptic: .selection) { session.open(page) } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityHidden(true)
                Text(title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap(.center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .padding(.vertical, CheinRadius.xs)
            .padding(.horizontal, CheinRadius.xs)
            .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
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
                    if run.syncing {
                        Label(L04Copy.syncing.text(lang), systemImage: "arrow.triangle.2.circlepath")
                            .font(.chein(.subhead, weight: .medium))
                            .foregroundStyle(CheinColor.textSecondary)
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.titleToContent) {
                            pair(run.km, L04Copy.kmUnit)
                            pair(L04Copy.shopsCount(run.shops).text(lang), L04Copy.shops)
                            pair(run.time, L04Copy.timeTaken)
                        }
                    }
                    if !run.syncing, run.medals.isEmpty == false || run.stamps > 0 {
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
        .accessibilityLabel(Text(run.syncing ? "\(run.dateCard.text(lang)) \(run.title.text(lang))" : "\(run.dateCard.text(lang)) \(run.title.text(lang)) \(run.km) km"))
        .accessibilityValue(Text(run.syncing ? L04Copy.syncing.text(lang) : runSummary(run)))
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
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<3, id: \.self) { _ in
                CheinRadius.continuous(CheinRadius.s)
                    .fill(CheinColor.textPrimary.opacity(0.06))
                    .frame(height: 180)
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

/// Maps live walks onto the prototype run cards.
enum L04HistoryLive {
    private static let routeKeys: [String] = ["a", "b", "c", "d"]

    private static var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!
        return value
    }

    static func runs(_ live: [L04LiveRun]) -> [L04Run] {
        var result: [L04Run] = []
        var lastMonth = ""
        for (index, item) in live.enumerated() {
            let date = Date(timeIntervalSince1970: Double(item.recordedAtMs) / 1000)
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let year = parts.year ?? 0
            let month = parts.month ?? 1
            let day = parts.day ?? 1
            let monthKey = "\(year)-\(month)"
            var header: CheinCopy? = nil
            if monthKey != lastMonth {
                header = CheinCopy(zh: "\(year)年\(month)月", en: "\(englishMonth(month)) \(year)")
                lastMonth = monthKey
            }
            let title: CheinCopy
            if let zone = item.zone, zone.isEmpty == false {
                title = CheinCopy(zh: zone, en: zone)
            } else {
                title = L04Copy.freeRoam
            }
            let km: String = item.kilometers.map { String(format: "%.1f", $0) } ?? "—"
            let start = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
            let run = L04Run(
                id: item.id,
                title: title,
                dateCard: CheinCopy(zh: "\(month)月\(day)日", en: "\(englishMonthShort(month)) \(day)"),
                dateFull: CheinCopy(zh: "\(year)年\(month)月\(day)日", en: "\(englishMonthShort(month)) \(day), \(year)"),
                start: start,
                km: km,
                shops: item.shops ?? 0,
                time: item.duration ?? "—",
                foot: 0,
                pct: 0,
                medals: item.medals.map { CheinCopy(zh: $0, en: $0) },
                stamps: item.stamps,
                month: header,
                route: routeKeys[index % routeKeys.count],
                syncing: item.syncing
            )
            result.append(run)
        }
        return result
    }

    static func totalKilometers(_ live: [L04LiveRun]) -> String {
        let known: [Double] = live.compactMap { $0.kilometers }
        if known.isEmpty { return "—" }
        return String(format: "%.1f", known.reduce(0, +))
    }

    static func totalTime(_ live: [L04LiveRun]) -> String {
        let known: [Int] = live.compactMap { $0.seconds }
        if known.isEmpty { return "—" }
        let total = known.reduce(0, +)
        let minutes = total / 60
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    private static func englishMonth(_ month: Int) -> String {
        let names: [String] = ["January", "February", "March", "April", "May", "June", "July",
                               "August", "September", "October", "November", "December"]
        return names[max(0, min(11, month - 1))]
    }

    private static func englishMonthShort(_ month: Int) -> String {
        let names: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return names[max(0, min(11, month - 1))]
    }
}
