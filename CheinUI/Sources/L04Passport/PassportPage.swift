import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// owner-1219f R4 `roam-passport` (direction A 朱印): streak card, the seal book, four big numbers, 我的 three rows and
/// the perforated 去走走 stamp cards. Mist swaps the book for the fog % and the day's three riddles.
struct PassportPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var mode: String
    /// Server totals when the app registered `L04PassportData`; nil keeps the prototype readings.
    @State private var live: L04LiveSummary?
    @State private var liveTick = 0
    /// The account (`l04AccountEpoch`) the totals belong to; nil until the first read.
    @State private var readEpoch: Int?
    /// 去走走, live: the open events and the official routes; nil keeps the card's own line and picture.
    @State private var events: L04LiveActiveEvents?
    @State private var routes: L04LiveOfficialRoutes?
    @State private var cardsEpoch: Int?

    init(state: String) {
        // Live: the first frame is the loading state, never the prototype's numbers.
        let live = l04Live(L04PassportData.self) != nil
        _mode = State(initialValue: live && state == "normal" ? "loading" : state)
    }

    /// The page reads again on every return. A failed read keeps the passport already shown (as 漫游记录 does); only a
    /// pull (`refreshing`) says so.
    private func loadLive(refreshing: Bool = false) async {
        guard let data = l04Live(L04PassportData.self) else { return }
        let epoch = accountEpoch
        if readEpoch != epoch {
            live = nil
            readEpoch = epoch
        }
        guard data.l04SignedIn else {
            // Another account may sign in from here: nothing of the last one stays.
            live = nil
            mode = "signed-out"
            return
        }
        if live == nil { mode = "loading" }
        let result: CheinLoad<L04LiveSummary> = await data.l04Summary()
        // Cancelled, or an answer for the account before.
        if Task.isCancelled || epoch != accountEpoch { return }
        switch result {
        case .loaded(let value):
            live = value
            withAnimation(CheinMotion.push) { mode = "normal" }
        case .empty:
            live = L04LiveSummary(trips: 0, shops: 0, days: 0, kilometers: 0)
            withAnimation(CheinMotion.push) { mode = "normal" }
        case .failed:
            if live != nil && mode == "normal" {
                if refreshing { session.say(L04Copy.refreshFailed) }
            } else {
                mode = "error"
            }
        case .loading:
            break
        }
    }

    /// Silent, as in the mini-program: a failed read leaves the card as it is. Events are read on every return, the
    /// routes (several requests) once an account and on a pull.
    private func loadCards(refreshing: Bool = false) async {
        guard let data = l04Live(L04PassportData.self) else { return }
        let epoch = accountEpoch
        if cardsEpoch != epoch {
            events = nil
            routes = nil
            cardsEpoch = epoch
        }
        guard data.l04SignedIn else { return }
        let running: CheinLoad<L04LiveActiveEvents> = await data.l04ActiveEvents()
        if Task.isCancelled || epoch != accountEpoch { return }
        switch running {
        case .loaded(let value): events = value
        case .empty: events = nil
        case .failed, .loading: break
        }
        guard routes == nil || refreshing else { return }
        let listed: CheinLoad<L04LiveOfficialRoutes> = await data.l04OfficialRoutes()
        if Task.isCancelled || epoch != accountEpoch { return }
        switch listed {
        case .loaded(let value): routes = value
        case .empty: routes = nil
        case .failed, .loading: break
        }
    }

    private func retry() {
        if l04Live(L04PassportData.self) != nil {
            liveTick += 1
        } else {
            withAnimation(CheinMotion.push) { mode = "normal" }
        }
    }

    private var isLive: Bool { l04Live(L04PassportData.self) != nil }
    private var accountEpoch: Int { l04Live(L04PassportData.self)?.l04AccountEpoch ?? 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Live: the summary has no public passport link and no picture of it, and the general app link is not
                // a passport, so 分享 is not drawn. Previews keep the approved share.
                L04Header(title: L04Copy.passport, showsShare: !isLive && (mode == "normal" || mode == "mist"), titleSpacing: 0)
                switch mode {
                case "loading":
                    loading.padding(.top, 16)
                case "error":
                    // Reference roam-passport@error / @signed-out: the halo box, no card.
                    L04StateBox(
                        symbol: "exclamationmark.triangle",
                        title: L04Copy.passportFailed,
                        detail: L04Copy.networkAgain,
                        actionTitle: L04Copy.retry,
                        style: .halo
                    ) { retry() }
                case "signed-out":
                    L04StateBox(
                        symbol: "person",
                        title: L04Copy.loginPassport,
                        detail: L04Copy.loginSync,
                        actionTitle: L04Copy.login,
                        style: .halo
                    ) { session.open(CheinLink.to("login")) }
                case "mist":
                    // Pictures 27: 26 pt from the large title to the first card, as on the L16 pages (the bar ends ~10 above).
                    streak.padding(.top, 14)
                    mist.padding(.top, 24)
                default:
                    if Self.knowsGrowth(live) { streak.padding(.top, 14) }
                    if isLive == false { book.padding(.top, 24) }
                    stats.padding(.top, 26)
                    mine
                    CheinPaperSection(L04Copy.goExplore.text(lang), top: 32)
                    trips
                }
            }
            .padding(.bottom, 40)
        }
        .background(CheinAmbientGround())
        // Also when the account changes: opened before the saved sign-in is back, the page reads once it is.
        .task(id: "\(liveTick)-\(accountEpoch)") { await loadLive() }
        .task(id: accountEpoch) { await loadCards() }
        // Native behaviour 7: live totals read again on a pull; previews have nothing to read.
        .refreshable {
            if isLive {
                await loadLive(refreshing: true)
                await loadCards(refreshing: true)
            }
        }
    }

    // MARK: seal book

    /// `.r4-book`: kicker + serif title + `7 / 12`, a 6-column grid of 42 pt seals with names, then 下一枚 › row.
    private var book: some View {
        let places = L04Data.book
        let earned = L04Data.bookEarned
        let next = places[min(earned, places.count - 1)]
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L04Copy.bookKicker.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.accent)
                    Text(L04Copy.cityPassport.text(lang))
                        .font(.cheinSerif(28, relativeTo: .title))
                        .foregroundStyle(CheinPaper.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                (Text(verbatim: "\(earned)")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundColor(CheinPaper.accent)
                 + Text(verbatim: " / \(places.count)")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundColor(CheinPaper.ink2))
                    .monospacedDigit()
                    .accessibilityLabel(Text(L04Copy.bookCount(earned, places.count).text(lang)))
            }
            .padding(.bottom, 16)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 14) {
                ForEach(Array(places.enumerated()), id: \.element.id) { index, place in
                    bookSeal(place, index: index, earned: earned)
                }
            }
            Button {
                session.open(CheinLink.to("roam-start"))
            } label: {
                HStack(spacing: 12) {
                    Text(L04Copy.nextSeal(next.name).text(lang))
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinPaper.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    HStack(spacing: 4) {
                        Text(verbatim: L04Data.bookNextDistance)
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                }
                .padding(.top, 14)
                .padding(.bottom, 12)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(CheinSealPressStyle(fade: true))
            .overlay(alignment: .top) { CheinPaper.line.frame(height: 0.5).accessibilityHidden(true) }
            .padding(.top, 16)
        }
        .padding(.top, 20)
        .padding(.horizontal, 18)
        .padding(.bottom, 6)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
        .padding(.horizontal, CheinPaperMetric.side)
    }

    private func bookSeal(_ place: L04BookPlace, index: Int, earned: Int) -> some View {
        let state: L04SealState = index < earned ? .on : (index == earned ? .next : .todo)
        let word: CheinCopy = switch state {
        case .on: L04Copy.sealStamped
        case .next: L04Copy.sealNext
        default: L04Copy.sealNotYet
        }
        return Button {
            switch state {
            case .on:
                if let poi = place.poi {
                    session.selectPlace(poi)
                    session.open(CheinLink.to("poi-detail"), params: ["id": poi])
                } else {
                    session.say(L04Copy.c("\(place.name.zh) · 已盖印", "\(place.name.en) · stamped"))
                }
            case .next:
                session.open(CheinLink.to("roam-start"))
            default:
                session.say(L04Copy.c("\(place.name.zh) · 还没去过", "\(place.name.en) · not visited yet"))
            }
        } label: {
            VStack(spacing: 6) {
                L04BookSeal(glyph: place.glyph, size: 42, state: state)
                Text(place.name.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinSealPressStyle())
        .accessibilityLabel(Text(place.name.text(lang) + " · " + word.text(lang)))
    }

    // MARK: numbers, 我的, 去走走

    /// `R4.stats(…, { cols: 4, cls: 'r4-ppst' })`: 26 pt values; 公里 carries its km unit.
    private var stats: some View {
        let trips = live.map { "\($0.trips)" } ?? "4"
        let km = live == nil ? "12.6" : live?.kilometers.map { String(format: "%.1f", $0) }
        let shops = live == nil ? "7" : live?.shops.map { "\($0)" }
        let days = live == nil ? "5" : live?.days.map { "\($0)" }
        var items: [CheinPaperStat] = [
            CheinPaperStat(L04Copy.unit(L04Copy.roamTimes, one: "roam", live?.trips).text(lang), value: trips) { session.open(CheinLink.to("roam-history")) }
        ]
        // A reading the server did not send is left out (no placeholder).
        if let km {
            // The label is the unit (HTML `38.2` over 公里), so the figure has no km beside it.
            items.append(CheinPaperStat(L04Copy.km.text(lang), value: km) { session.open(CheinLink.to("roam-history")) })
        }
        if let shops {
            items.append(CheinPaperStat(L04Copy.unit(L04Copy.shopCount, one: "shop", live?.shops).text(lang), value: shops) { session.open(CheinLink.to("roam-nearby")) })
        }
        if let days {
            items.append(CheinPaperStat(L04Copy.activeDays.text(lang), value: days) { session.open(CheinLink.to("tools-monthly-recap")) })
        }
        return CheinPaperStats(items, size: 26)
    }

    /// `R4.list([漫游记录, 集邮册, 探索目标], { h: '我的', cls: 'r4-ppl' })`.
    private var mine: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperGroupTitle(L04Copy.mine.text(lang))
            L04SealList {
                L04SealRow(lead: .picture("roam-journey/passport/history.png"), title: L04Copy.historyTrips.text(lang),
                           value: L04Copy.timesCount(live?.trips ?? 4).text(lang)) {
                    session.open(CheinLink.to("roam-history"))
                }
                L04SealRow(lead: .picture("roam-journey/passport/stamp.png"), title: L04Copy.stampAlbum.text(lang),
                           value: isLive ? nil : L04Copy.sheetsCount(7).text(lang), divider: true) {
                    session.open(CheinLink.to("p3-stamp-album"))
                }
                L04SealRow(lead: .picture("roam-journey/passport/goals.png"), title: L04Copy.goals.text(lang),
                           value: isLive ? nil : "2 / 5", divider: true) {
                    session.open(CheinLink.to("tools-goals"))
                }
            }
        }
    }

    /// `.r4-pptrips`: 200 pt perforated stamp cards (150 pt picture, ±1° tilt), title 17 semibold, one 14 pt line.
    private var trips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                trip(0, L04Copy.officialEvent, eventLine, "roam-journey/passport/event.webp", CheinLink.to("official-detail"),
                     remote: events?.cover)
                trip(1, L04Copy.officialRoute, routeLine, "roam-journey/passport/routes.webp", CheinLink.to("official-routes"),
                     remote: routes?.cover)
                trip(2, L04Copy.discoverShops, L04Copy.whereNow, "roam-journey/passport/discover.webp", CheinLink.to("roam-nearby"))
            }
            .scrollTargetLayout()
            .padding(.horizontal, CheinPaperMetric.side)
            .padding(.vertical, 8)
        }
        .scrollTargetBehavior(.viewAligned)
    }

    private var eventLine: CheinCopy {
        guard let events else { return L04Copy.timedRewards }
        return L04Copy.openEvents(events.title, events.count)
    }

    /// Live, a count the server did not answer is left out (no invented 6 条路线).
    private var routeLine: CheinCopy {
        guard isLive else { return L04Copy.routes6 }
        guard let routes else { return CheinCopy(zh: "", en: "") }
        return L04Copy.routeCount(routes.count)
    }

    /// `remote`: the server's picture; `cover` stands in while it loads and when it fails.
    private func trip(_ index: Int, _ title: CheinCopy, _ sub: CheinCopy, _ cover: String, _ page: String,
                      remote: String? = nil) -> some View {
        Button { session.open(page) } label: {
            VStack(alignment: .leading, spacing: 4) {
                CheinPaperStamp(border: 7, hole: 4, pitch: 12) {
                    tripPicture(cover, remote: remote)
                        .frame(width: 200 - 14, height: 150 - 14)
                }
                .rotationEffect(.degrees(index % 2 == 0 ? -1 : 1))
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .multilineTextAlignment(.leading)
                    .padding(.top, 10)
                if !sub.zh.isEmpty {
                    Text(sub.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(width: 200, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinSealPressStyle())
        .accessibilityLabel(Text(title.text(lang) + " " + sub.text(lang)))
    }

    @ViewBuilder private func tripPicture(_ cover: String, remote: String?) -> some View {
        if let remote, let url = URL(string: remote) {
            CheinRemotePicture(url: url) { _ in CheinPicture(cover) }
        } else {
            CheinPicture(cover)
        }
    }

    private var streak: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            // At the accessibility sizes the level stands under the streak: beside it both broke inside their words.
            let head = L04Pair.layout(typeSize, alignment: .top, spacing: 0)
            head {
                if Self.knowsWeek(live) { VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    HStack(spacing: CheinRadius.xs) {
                        // `.ro-exp`: the prototype writes the flame as an emoji in the title.
                        Text(verbatim: "🔥")
                            .font(.chein(.body, weight: .bold))
                            .accessibilityHidden(true)
                        Text(streakTitle.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l04Wrap()
                    }
                    if let streakTomorrow {
                        Text(streakTomorrow.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textPrimary.opacity(0.78))
                            .l04Wrap()
                    }
                } }
                if !typeSize.isAccessibilitySize && Self.knowsWeek(live) { Spacer(minLength: 12) }
                VStack(alignment: typeSize.isAccessibilitySize || !Self.knowsWeek(live) ? .leading : .trailing, spacing: CheinRadius.xs / 2) {
                    if let levelText {
                        Text(levelText.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    if let expText {
                        Text(expText.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textPrimary.opacity(0.78))
                            .l04Wrap(typeSize.isAccessibilitySize ? .leading : .trailing)
                    }
                }
            }
            // Without a streak the level stands alone: the card keeps its width.
            .frame(maxWidth: .infinity, alignment: .leading)
            // Without a streak the walked days are not known: an unlit week would say "not walked".
            if Self.knowsWeek(live) {
                streakBar
                HStack(spacing: CheinRadius.s / 2) {
                    ForEach(0..<7, id: \.self) { index in
                        let on = dayOn(index)
                        Text(weekday(index))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinMarkTone.glyph(on ? .lit : .unlit))
                            .frame(maxWidth: .infinity, minHeight: CheinRadius.l)
                            .background(CheinMarkTone.tile(on ? .lit : .unlit), in: CheinRadius.continuous(CheinRadius.xs))
                            .overlay(CheinRadius.continuous(CheinRadius.xs).strokeBorder(CheinMarkTone.line(on ? .lit : .unlit), lineWidth: 1))
                            .accessibilityValue(Text(CheinMarkTone.label(on).text(lang)))
                    }
                }
                // Seven days share the width of the card: a larger letter than a bar's is wider than its day.
                .cheinBarText()
                .padding(.top, CheinRadius.xs / 4)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface.opacity(0.72), in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.10), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
    }

    private var streakBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Neutral palette: discBlue / discGreen became the track's grey, so the bar looked empty.
                // White fill on a dark grey track (#FFFFFF on #3A3A3C, about 11:1).
                Capsule().fill(CheinColor.strong)
                Capsule()
                    .fill(CheinColor.textPrimary)
                    .frame(width: geo.size.width * streakFraction)
            }
        }
        .frame(height: CheinRadius.xs)
        .accessibilityValue(Text("\(Int((streakFraction * 100).rounded()))"))
    }

    // Live: 连续漫游 / Lv / EXP from the growth center; a value it did not send is left out. No live next-level target
    // exists, so the bar shows this week's walked days instead of EXP progress.
    private var streakTitle: CheinCopy {
        guard let live else { return L04Copy.streakTitle }
        // A streak the server did not send is not shown as 0 days.
        guard let days = live.streakDays else { return CheinCopy(zh: "连续漫游", en: "Roam streak") }
        return CheinCopy(zh: "连续漫游 \(days) 天", en: "\(days)-day roam streak")
    }

    private var streakTomorrow: CheinCopy? {
        guard let live else { return L04Copy.streakTomorrow }
        guard let days = live.streakDays else { return nil }
        guard days > 0 else {
            return CheinCopy(zh: "今天走一走，开始连续漫游", en: "Walk today to start a streak")
        }
        return CheinCopy(zh: "明天继续漫游就是 \(days + 1) 天", en: "Roam tomorrow for \(days + 1) days")
    }

    private var levelText: CheinCopy? {
        guard let live else { return L04Copy.level }
        guard let level = live.level else { return nil }
        return CheinCopy(zh: "Lv.\(level)", en: "Lv.\(level)")
    }

    private var expText: CheinCopy? {
        guard let live else { return L04Copy.expLeft }
        guard let exp = live.experience else { return nil }
        return CheinCopy(zh: "\(exp) EXP", en: "\(exp) XP")
    }

    /// The growth center is a second read; when it fails the passport still shows, without what only it knows.
    /// nil is the prototype, which has every value.
    static func knowsWeek(_ live: L04LiveSummary?) -> Bool {
        guard let live else { return true }
        return live.streakDays != nil
    }

    static func knowsGrowth(_ live: L04LiveSummary?) -> Bool {
        guard let live else { return true }
        return live.streakDays != nil || live.level != nil || live.experience != nil
    }

    /// First day of the shown week = 0, in Asia/Shanghai like the server's day boundary.
    private var todayIndex: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return L04Week.index(ofWeekday: calendar.component(.weekday, from: Date()), lang)
    }

    private func dayOn(_ index: Int) -> Bool {
        guard let live else { return index < 6 }
        let streak = live.streakDays ?? 0
        let today = todayIndex
        return index <= today && index > today - streak
    }

    private var streakFraction: CGFloat {
        guard live != nil else { return 0.72 }
        return CGFloat((0..<7).filter(dayOn).count) / 7
    }

    private func weekday(_ index: Int) -> String {
        L04Week.marks(lang)[index]
    }

    // MARK: mist

    /// R4 mist: the 96 pt fog %, one line, 街区 rows (dot by how lit, value %), then 今天的信 · 三选一 as seal rows.
    private var mist: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L04Copy.mistKicker.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.accent)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(verbatim: "12")
                        .font(.cheinNumber(96, relativeTo: .largeTitle))
                        .monospacedDigit()
                    Text(verbatim: "%")
                        .font(.cheinNumber(40, relativeTo: .title))
                }
                .foregroundStyle(CheinPaper.ink)
                .accessibilityElement(children: .combine)
                Text(L04Copy.mistCells.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .l04Wrap()
            }
            .padding(.horizontal, CheinPaperMetric.side)
            CheinPaperGroupTitle(L04Copy.districtsTitle.text(lang))
            L04SealList {
                ForEach(Array(L04Data.districts.enumerated()), id: \.element.id) { index, district in
                    L04SealRow(
                        lead: .dot(district.fraction > 0.3 ? CheinPaper.accent : (district.fraction > 0.1 ? CheinPaper.gold : CheinPaper.ink3)),
                        title: district.name.text(lang),
                        sub: district.tier.text(lang),
                        value: "\(Int((district.fraction * 100).rounded()))%",
                        divider: index > 0
                    ) { session.open(CheinLink.to("roam-map")) }
                }
            }
            CheinPaperGroupTitle(L04Copy.letterPick.text(lang))
            L04SealList {
                ForEach(Array(L04Data.riddles.enumerated()), id: \.element.id) { index, riddle in
                    L04SealRow(
                        lead: .seal(riddle.tag.zh, riddle.done ? .on : (index == 1 ? .next : .todo)),
                        title: riddle.text.text(lang),
                        sub: (riddle.done ? L04Copy.solved : L04Copy.goFind).text(lang),
                        divider: index > 0
                    ) { tapRiddle(riddle) }
                }
            }
        }
    }

    /// `.r4-pp[aria-busy]`: one 236 pt card block (20 pt corners), 24 pt under it 漫游, 公里 and 探店 with a dash each.
    private var loading: some View {
        VStack(alignment: .leading, spacing: 24) {
            RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous)
                .fill(CheinPaper.card)
                .frame(height: 236)
                .padding(.horizontal, CheinPaperMetric.side)
                .l04Shimmer()
            CheinPaperStats([
                CheinPaperStat(L04Copy.roam.text(lang), value: "—"),
                CheinPaperStat(L04Copy.km.text(lang), value: "—"),
                CheinPaperStat(L04Copy.shopsShort.text(lang), value: "—")
            ], size: 30, columns: 3)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(L04Copy.loadingPassport.text(lang)))
    }

    private func tapRiddle(_ riddle: L04Riddle) {
        if riddle.done {
            session.say(L04Copy.riddleSolved)
        } else {
            session.open(CheinLink.to("roam-start"))
        }
    }
}
