import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

struct HistoryPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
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
    @State private var toolTaps = 0
    /// Live: the cursor of the walks older than the ones read so far; nil once the last page was read.
    @State private var nextBefore: String?
    /// The account (`l04AccountEpoch`) the walks belong to; nil until the first read.
    @State private var readEpoch: Int?

    init(state: String) {
        self.state = state
        // Live: the first frame is the loading line, never the prototype's walks.
        let live = l04Live(L04PassportData.self) != nil
        _mode = State(initialValue: live && state == "normal" ? "loading" : state)
        _runs = State(initialValue: live ? [] : (state == "partial" ? Array(L04Data.runs.prefix(2)) : L04Data.runs))
        // R4 roam-history: only the `more` state ends on 加载更多 (more runs are waiting past the last month).
        _canLoadMore = State(initialValue: state == "more")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L04Header(title: L04Copy.history, titleSpacing: 0)
                    .padding(.bottom, 20)
                if mode == "signed-out" {
                    historyState(symbol: "lock.fill", title: L04Copy.loginToView, actionTitle: L04Copy.login) {
                        session.open(CheinLink.to("login"))
                    }
                } else if mode == "error" {
                    historyState(symbol: nil, title: L04Copy.historyFailed, detail: L04Copy.networkAgain, actionTitle: L04Copy.retry) {
                        if isLive {
                            interruptedReads = 0
                            liveTick += 1
                            return
                        }
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(900))
                            session.succeed()
                            mode = "normal"
                            runs = L04Data.runs
                            canLoadMore = false
                        }
                    }
                } else if mode == "loading" {
                    // Reference roam-history@loading: the centred reading line only.
                    Text(L04Copy.readingHistory.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                } else {
                    if mode == "partial" {
                        L04Hit(haptic: .light) {
                            mode = "normal"
                            runs = L04Data.runs
                            canLoadMore = false
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .accessibilityHidden(true)
                                Text(L04Copy.partialBanner.text(lang))
                                    .l04Wrap()
                            }
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.destructive)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
                                .frame(minHeight: CheinHit.minimum, alignment: .top)
                                .contentShape(Rectangle())
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.xs)
                    }
                    if mode == "local" {
                        localBanner
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.bottom, CheinRadius.xs)
                    }
                    if mode == "normal" || mode == "partial" || mode == "local" || mode == "more" {
                        // R4 roam-history: big stats, the three tool pills 26 pt below, then month groups.
                        VStack(alignment: .leading, spacing: 0) {
                            totals
                            tools.padding(.top, 26)
                            cards
                            if canLoadMore { more.padding(.top, 16) }
                        }
                    } else if mode == "in-progress" {
                        if summary != nil { totals.padding(.bottom, CheinSpace.side) }
                        tools.padding(.bottom, CheinSpace.side)
                        walkingState
                    } else if mode == "empty" {
                        if summary != nil { totals.padding(.bottom, CheinSpace.side) }
                        tools.padding(.bottom, CheinSpace.side)
                        emptyState
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinPaper.ground.ignoresSafeArea())
        // Also when the account changes: opened before the saved sign-in is back, the page reads once it is.
        .task(id: "\(liveTick)-\(accountEpoch)") { await loadLive() }
        // Native behaviour 7: the live walks read again on a pull; previews have nothing to read.
        .refreshable { if isLive { await refresh() } }
    }

    private var isLive: Bool { l04Live(L04PassportData.self) != nil }
    private var accountEpoch: Int { l04Live(L04PassportData.self)?.l04AccountEpoch ?? 0 }

    /// Another account may sign in from here: nothing of the last one stays.
    private func forget() {
        live = nil
        runs = []
        summary = nil
        loadedTick = nil
        interruptedReads = 0
        showMore(from: nil)
    }

    /// A pull to refresh reads again even after a finished read; a failed read keeps the rows and says so once.
    private func refresh() async {
        loadedTick = nil
        await loadLive(refreshing: true)
    }

    private func loadLive(refreshing: Bool = false) async {
        guard let data = l04Live(L04PassportData.self) else { return }
        let epoch = accountEpoch
        if readEpoch != epoch {
            forget()
            readEpoch = epoch
        }
        guard data.l04SignedIn else {
            forget()
            mode = "signed-out"
            return
        }
        guard loadedTick != liveTick || L04HistoryLive.readsAgain(live) else { return }
        if live == nil { mode = "loading" }
        let result: CheinLoad<L04LiveHistory> = await data.l04History()
        // Cancelled, or an answer for the account before.
        if Task.isCancelled || epoch != accountEpoch { return }
        let sums: CheinLoad<L04LiveSummary> = await data.l04Summary()
        guard epoch == accountEpoch else { return }
        if case .loaded(let value) = sums, !Task.isCancelled { summary = value }
        switch result {
        case .loaded, .empty:
            loadedTick = liveTick
            interruptedReads = 0
        case .failed, .loading: break
        }
        switch result {
        case .loaded(let value):
            if value.runs.isEmpty {
                live = []
                runs = []
                showMore(from: nil)
                mode = value.walkInProgress ? "in-progress" : "empty"
            } else {
                let unique = L04HistoryLive.unique(value.runs)
                live = unique
                runs = L04HistoryLive.runs(unique)
                showMore(from: value.nextBefore)
                withAnimation(CheinMotion.push) { mode = value.listState }
            }
        case .empty:
            live = []
            runs = []
            showMore(from: nil)
            mode = "empty"
        case .failed:
            // A failed read keeps what an earlier one showed (rows, 正在漫游, no walks yet); only a first read is an error.
            if live != nil {
                if refreshing { session.say(L04Copy.refreshFailed) }
                break
            }
            mode = "error"
        case .loading:
            // The read was interrupted (cancelled transport) without this task being cancelled: read again, at most twice,
            // then the error with its retry; the loading line never stays for good.
            guard live == nil else { break }
            if interruptedReads < 2 {
                interruptedReads += 1
                liveTick += 1
            } else {
                mode = "error"
            }
        }
    }

    /// Reference roam-history@empty (roam.js 239, `xcxArt`): the kit's empty drawing, 还没有漫游记录, then the primary.
    private var emptyState: some View {
        CheinEmptyArt(L04Copy.noHistory.text(lang), actionTitle: L04Copy.firstRoam.text(lang)) {
            session.open(CheinLink.to("roam-start"))
        }
    }

    /// Reference roam-history@in-progress: a clock in a 56 pt disc, 17 pt title, 13 pt line and the 52 pt primary.
    private var walkingState: some View {
        VStack(spacing: 8) {
            Image(systemName: "clock")
                .font(.chein(.title2, weight: .medium))
                .cheinBarText()
                .foregroundStyle(CheinPaper.ink)
                .frame(width: 56, height: 56)
                .background(CheinPaper.raised, in: Circle())
                .accessibilityHidden(true)
            Text(L04Copy.roamingNow.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .l04Wrap(.center)
            Text(L04Copy.collectedAfter.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
                .l04Wrap(.center)
            CheinButton(L04Copy.backToMap.text(lang)) { session.open(CheinLink.to("roam-session")) }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 48)
        .padding(.top, 72)
    }

    private func historyState(
        symbol: String?, title: CheinCopy, detail: CheinCopy? = nil,
        actionTitle: CheinCopy, action: @escaping () -> Void
    ) -> some View {
        // Reference roam-history@error: RJ.error, no glyph, no card; @signed-out: the halo box with its lock.
        L04StateBox(
            symbol: symbol ?? "exclamationmark.triangle",
            title: title,
            detail: detail,
            actionTitle: actionTitle,
            style: symbol == nil ? .plain : .halo,
            action: action
        )
    }

    /// `R4.stats([总距离 km, 次漫游, 用时], { cols: 3, cls: 'big' })`: 40 pt values. A reading the server did not
    /// send is left out rather than shown as a placeholder.
    private var totals: some View {
        let trips: String?
        let time: String?
        if let summary, settled?.isEmpty ?? true {
            trips = "\(summary.trips)"
            time = nil
        } else if let settled {
            // While older walks are unread their count and time are not known here: only the server's totals show.
            let whole = nextBefore == nil
            trips = whole || summary != nil ? "\(max(settled.count, summary?.trips ?? 0))" : nil
            time = whole ? L04HistoryLive.totalTime(settled) : nil
        } else {
            trips = "4"
            time = "5:11"
        }
        var items: [CheinPaperStat] = []
        if let km = totalKilometers {
            items.append(CheinPaperStat(L04Copy.totalDistance.text(lang), value: km, unit: "km"))
        }
        if let trips {
            items.append(CheinPaperStat(L04Copy.roamCount.text(lang), value: trips))
        }
        if let time {
            items.append(CheinPaperStat(L04Copy.timeTaken.text(lang), value: time))
        }
        return CheinPaperStats(items, size: 40, columns: 3)
    }

    /// Server distance first (all walks); confirmed device walks only when the server did not send it.
    private var totalKilometers: String? {
        if let km = summary?.kilometers { return String(format: "%.1f", km) }
        if let settled { return nextBefore == nil ? L04HistoryLive.totalKilometers(settled) : nil }
        return summary == nil ? "13.6" : nil
    }

    /// Live walks the server has confirmed; a syncing walk has no stats to add.
    private var settled: [L04LiveRun]? { live?.filter { !$0.syncing } }

    private var tools: some View {
        // `.r4-tools`: equal 40 pt capsules 10 pt apart (filter / download). 那年今日 is hidden (P30, QA-116).
        // At the accessibility sizes one under the other, so 月度回顾 keeps its whole name.
        let row = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        return row {
            tool("line.3.horizontal.decrease", L04Copy.monthly, CheinLink.to("tools-monthly-recap"))
            tool("arrow.down.to.line", L04Copy.exportShort, CheinLink.to("tools-export"))
        }
        .padding(.horizontal, CheinPaper.side)
    }

    private func tool(_ symbol: String, _ title: CheinCopy, _ page: String) -> some View {
        Button {
            toolTaps += 1
            session.open(page)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol).accessibilityHidden(true)
                Text(title.text(lang)).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(CheinPaperPillStyle())
        .cheinHaptic(.selection, trigger: toolTaps)
    }

    /// Month groups: `.r4-gh` header, then an inset `.r4-list` of tall rows (route well, title, date, km · time).
    private var groups: [(header: CheinCopy?, runs: [L04Run])] {
        var out: [(header: CheinCopy?, runs: [L04Run])] = []
        for run in runs {
            if run.month != nil || out.isEmpty {
                out.append((run.month, [run]))
            } else {
                out[out.count - 1].runs.append(run)
            }
        }
        return out
    }

    private var cards: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                if let header = group.header {
                    CheinPaperGroupTitle(header.text(lang))
                } else {
                    Color.clear.frame(height: 30).accessibilityHidden(true)
                }
                CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                    ForEach(Array(group.runs.enumerated()), id: \.element.id) { row, run in
                        runRow(run, divider: row > 0)
                    }
                }
                .l04Rise(index, step: 0.06)
            }
        }
    }

    private func runRow(_ run: L04Run, divider: Bool) -> some View {
        CheinPaperA1Row(
            lead: .well("point.topleft.down.to.point.bottomright.curvepath"),
            title: run.title.text(lang),
            sub: run.dateCard.text(lang),
            divider: divider,
            action: { session.open(CheinLink.to("roam-record"), state: "normal", params: ["ts": run.id]) }
        ) {
            Text(verbatim: run.syncing ? L04Copy.syncing.text(lang) : "\(run.km) km · \(run.time)")
                .monospacedDigit()
                // At accessibility sizes the value stands under the date and may take two lines.
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        }
        .accessibilityLabel(Text("\(run.dateCard.text(lang)) \(run.title.text(lang))"))
        .accessibilityValue(Text(run.syncing ? L04Copy.syncing.text(lang) : runSummary(run)))
    }

    private func runSummary(_ run: L04Run) -> String {
        var details = [
            "\(run.km) km",
            "\(L04Copy.timeTaken.text(lang)) \(run.time)"
        ]
        // Live rows carry 0 when the server sent no shop count: VoiceOver names only a count that is there.
        if !isLive || run.shops > 0 { details.insert("\(L04Copy.shops.text(lang)) \(run.shops)", at: 1) }
        for medal in run.medals {
            details.append("\(L04Copy.achievement.text(lang)) \(medal.text(lang))")
        }
        if run.stamps > 0 {
            details.append(L04Copy.stamps(run.stamps).text(lang))
        }
        return details.joined(separator: lang == .zh ? "，" : ", ")
    }

    /// `local`: `.banner` with the info glyph — the device's own supplementary walks could not be read, the server
    /// history still shows.
    private var localBanner: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
            Image(systemName: "info.circle")
                .font(.chein(.footnote, weight: .semibold))
                .accessibilityHidden(true)
            Text(L04HistoryCopy.localUnread.text(lang))
                .font(.chein(.footnote))
                .l04Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(CheinColor.warning)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.warning.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .combine)
    }

    /// `.r4-more` 加载更多: a centred text button (`more` state); a tap reads the next page in place.
    private var more: some View {
        Button { loadMore() } label: {
            Text((loadingMore ? L04Copy.readingHistory : L04HistoryCopy.loadMore).text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinPaper.ink2)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinPaper.side)
    }

    private var skeleton: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(CheinPaper.card)
                    .frame(height: 72)
                    .padding(.horizontal, CheinPaper.side)
            }
        }
        .l04Shimmer()
    }

    private func loadMore() {
        guard loadingMore == false else { return }
        loadingMore = true
        if isLive {
            Task { @MainActor in
                await loadMoreLive()
                loadingMore = false
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(700))
            runs.append(L04Data.extraRun)
            loadingMore = false
            canLoadMore = false
        }
    }

    private func showMore(from cursor: String?) {
        nextBefore = cursor
        canLoadMore = cursor != nil
    }

    /// The next older walks under the ones shown. A failed read keeps the button, so the next tap reads the same page.
    private func loadMoreLive() async {
        guard let data = l04Live(L04PassportData.self), let before = nextBefore else { return }
        let epoch = accountEpoch
        let result: CheinLoad<L04LiveHistory> = await data.l04MoreHistory(before: before)
        guard epoch == accountEpoch else { return }
        // A pull or a sign-out answered first: this page belongs to a list that is gone.
        guard nextBefore == before, let shown = live else { return }
        switch result {
        case .loaded(let value):
            let unique = L04HistoryLive.unique(shown + value.runs)
            live = unique
            runs = L04HistoryLive.runs(unique)
            showMore(from: value.nextBefore)
        case .empty:
            showMore(from: nil)
        case .failed, .loading:
            session.say(L04Copy.historyFailed)
        }
    }
}

/// roam-history copy from the R4 page (zzzz-r4-1219f.js) that the shared copy table does not carry.
enum L04HistoryCopy {
    static let localUnread = L04Copy.c("本机补充记录暂时无法读取", "Records saved on this device can't be read right now")
    static let loadMore = L04Copy.c("加载更多", "Load more")
}

/// Maps live walks onto the prototype run cards.
enum L04HistoryLive {
    private static let routeKeys: [String] = ["a", "b", "c", "d"]

    /// A finished read is not restarted on the way back (QA-109), except where a walk may have changed what it said:
    /// no walks yet, 正在漫游 (both hold no rows), or a walk still 同步中.
    static func readsAgain(_ live: [L04LiveRun]?) -> Bool {
        guard let live else { return true }
        return live.isEmpty || live.contains(where: \.syncing)
    }

    /// One row per walk, newest first. The first record of an id wins (the reader lists server walks before this
    /// device's syncing ones), so a walk read twice is neither listed twice nor counted twice in the totals, and the
    /// month groups below never split because of an out-of-order row. Equal times keep their read order.
    static func unique(_ live: [L04LiveRun]) -> [L04LiveRun] {
        var seen = Set<String>()
        let kept = live.enumerated().filter { seen.insert($0.element.id).inserted }
        return kept.sorted { a, b in
            if a.element.recordedAtMs != b.element.recordedAtMs { return a.element.recordedAtMs > b.element.recordedAtMs }
            return a.offset < b.offset
        }.map(\.element)
    }

    /// The month a walk is grouped under: its start in the phone's zone (`CheinZone` rule 1: a walk happened to the
    /// player), never UTC, so a walk at 00:10 on the 1st belongs to the new month. A phone in China is on Beijing time.
    static func monthKey(atMilliseconds ms: Int64, zone: TimeZone = CheinZone.player) -> String {
        let parts = CheinZone.calendar(zone).dateComponents([.year, .month], from: Date(timeIntervalSince1970: Double(ms) / 1000))
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 1)
    }

    static func runs(_ live: [L04LiveRun], zone: TimeZone = CheinZone.player) -> [L04Run] {
        let calendar = CheinZone.calendar(zone)
        var result: [L04Run] = []
        var lastMonth = ""
        for (index, item) in unique(live).enumerated() {
            let date = Date(timeIntervalSince1970: Double(item.recordedAtMs) / 1000)
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: date)
            let weekday = max(0, min(6, (parts.weekday ?? 1) - 1))
            let year = parts.year ?? 0
            let month = parts.month ?? 1
            let day = parts.day ?? 1
            let monthKey = Self.monthKey(atMilliseconds: item.recordedAtMs, zone: zone)
            var header: CheinCopy? = nil
            if monthKey != lastMonth {
                header = CheinCopy(zh: "\(year)年\(month)月", en: "\(englishMonth(month)) \(year)")
                lastMonth = monthKey
            }
            let title: CheinCopy
            if let zone = item.zone, zone.isEmpty == false {
                title = CheinCopy(zh: zone, en: zone)
            } else {
                title = L04Copy.cityRoam
            }
            let km: String = item.kilometers.map { String(format: "%.1f", $0) } ?? "—"
            let start = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
            let run = L04Run(
                id: item.id,
                title: title,
                dateCard: CheinCopy(zh: "\(month)月\(day)日 \(zhWeekdays[weekday])", en: "\(enWeekdays[weekday]), \(englishMonthShort(month)) \(day)"),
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

    static func totalKilometers(_ live: [L04LiveRun]) -> String? {
        let known: [Double] = live.compactMap { $0.kilometers }
        if known.isEmpty { return nil }
        return String(format: "%.1f", known.reduce(0, +))
    }

    static func totalTime(_ live: [L04LiveRun]) -> String? {
        let known: [Int] = live.compactMap { $0.seconds }
        if known.isEmpty { return nil }
        let total = known.reduce(0, +)
        let minutes = total / 60
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    /// `R4` roam-history row date: `10月29日 周四` (Sunday first, as `Calendar.weekday`).
    private static let zhWeekdays: [String] = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
    private static let enWeekdays: [String] = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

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
