import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

struct PassportPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L04Session
    @State private var opening: PassportTile?
    @State private var zoomed = false
    @State private var openGen = 0
    @State private var mode: String
    /// Server totals when the app registered `L04PassportData`; nil keeps the prototype readings.
    @State private var live: L04LiveSummary?
    @State private var liveTick = 0

    init(state: String) {
        _mode = State(initialValue: state)
    }

    private func loadLive() async {
        guard let data = CheinData.resolve(L04PassportData.self) else { return }
        guard data.l04SignedIn else {
            mode = "signed-out"
            return
        }
        if live == nil { mode = "loading" }
        let result: CheinLoad<L04LiveSummary> = await data.l04Summary()
        if Task.isCancelled { return }
        switch result {
        case .loaded(let value):
            live = value
            withAnimation(CheinMotion.push) { mode = "normal" }
        case .empty:
            live = L04LiveSummary(trips: 0, shops: 0, days: 0, kilometers: 0)
            withAnimation(CheinMotion.push) { mode = "normal" }
        case .failed:
            mode = "error"
        case .loading:
            break
        }
    }

    private func retry() {
        if CheinData.resolve(L04PassportData.self) != nil {
            liveTick += 1
        } else {
            withAnimation(CheinMotion.push) { mode = "normal" }
        }
    }

    private func liveCount(_ value: Int?) -> String {
        guard let value else { return "—" }
        return "\(value)"
    }

    private func liveKilometers(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.1f", value)
    }

    private var guest: Bool { mode == "signed-out" }
    private var showsBody: Bool { mode == "normal" || mode == "mist" || mode == "signed-out" }

    // passport.js uses 308 rpx for a square and 615 × 398 rpx for a trip.
    private let tileSide = CheinSpace.side * 10
    private let tileGap = CheinSpace.sectionTop / 3

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L04Header(title: L04Copy.passport, showsShare: true, titleSpacing: 0)
                if mode == "normal" || mode == "mist" { streak.padding(.top, CheinSpace.titleToContent) }
                if mode == "mist" { mist.padding(.top, CheinRadius.s) }
                if mode == "loading" { loading.padding(.top, CheinSpace.side) }
                if mode == "error" { failed.padding(.top, CheinSpace.sectionTop) }
                if showsBody {
                    // `.rpp-stats` sits 17pt above the tile row; the photo row starts a section below it.
                    VStack(alignment: .leading, spacing: 17) {
                        if guest == false { stats }
                        tiles
                    }
                    .padding(.top, guest ? CheinSpace.side : CheinRadius.s + tileGap)
                    photos.padding(.top, CheinSpace.titleToContent + CheinRadius.s)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinAmbientGround())
        .task(id: liveTick) { await loadLive() }
        .overlayPreferenceValue(L04TileKey.self) { anchors in
            GeometryReader { proxy in
                if let tile = opening, let anchor = anchors[tile.key] {
                    let start = proxy[anchor]
                    let side = CheinSpace.side
                    let width = max(start.width, proxy.size.width - side * 2)
                    // Prototype: the card lands 108pt from the top, 1.25 × as tall as wide, 40pt clear of the bottom.
                    let top = CheinSpace.rowHeight + CheinSpace.titleToContent + CheinSpace.side + CheinRadius.xs / 2
                    let height = min(proxy.size.height - top - CheinSpace.titleToContent - CheinSpace.side, width * 1.25)
                    let end = CGRect(x: side, y: top, width: width, height: height)
                    let rect = zoomed ? end : start
                    ZStack {
                        CheinColor.settingsGround
                            .opacity(zoomed ? 0.55 : 0)
                            .ignoresSafeArea()
                        zoomCard(tile)
                            .frame(width: rect.width, height: rect.height)
                            .position(x: rect.midX, y: rect.midY)
                    }
                    .animation(CheinMotion.push, value: zoomed)
                }
            }
            .allowsHitTesting(false)
        }
    }

    private var stats: some View {
        HStack(alignment: .top, spacing: 0) {
            if let live {
                reading(liveCount(live.trips), L04Copy.roam)
                reading(liveCount(live.shops), L04Copy.shops)
                reading(liveCount(live.days), L04Copy.activeDays)
                reading(liveKilometers(live.kilometers), L04Copy.km)
            } else {
                reading("4", L04Copy.roam)
                reading("7", L04Copy.shops)
                reading("5", L04Copy.activeDays)
                reading("12.6", L04Copy.km)
            }
        }
        .padding(.horizontal, CheinSpace.titleToContent)
    }

    private func reading(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            Text(value)
                .font(L04Font(.title1, weight: .heavy, italic: true))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textPrimary.opacity(0.67))
                .l04Wrap()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var tiles: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: tileGap) {
                ForEach(PassportTile.deck(guest: guest, trips: live?.trips)) { tile in
                    tileButton(tile)
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, CheinSpace.side)
        }
        .scrollTargetBehavior(.viewAligned)
    }

    private func tileButton(_ tile: PassportTile) -> some View {
        L04Hit(haptic: .light) { openTile(tile) } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                // `.rpp-box`: white square, the 3D icon picture contained at 74% (探索目标 at 58% with a soft drop shadow).
                ZStack {
                    CheinPicture(tile.icon, mode: .fit)
                        .frame(width: tileSide * tile.iconScale, height: tileSide * tile.iconScale)
                        .shadow(
                            color: CheinColor.primaryText.opacity(tile.key == "goals" ? 0.22 : 0),
                            radius: CheinRadius.xs / 2,
                            y: CheinRadius.xs - 1
                        )
                }
                .frame(width: tileSide, height: tileSide)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                Text(tile.title.text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                    .frame(width: tileSide, alignment: .leading)
            }
            .accessibilityLabel(Text(tile.title.text(lang) + " " + tile.value.text(lang)))
        }
        .anchorPreference(key: L04TileKey.self, value: .bounds) { [tile.key: $0] }
    }

    private var photos: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.s) {
                photo(L04Copy.officialEvent, L04Copy.timedRewards, "roam-journey/passport/event.webp", CheinLink.to("official-detail"))
                photo(L04Copy.officialRoute, L04Copy.routes6, "roam-journey/passport/routes.webp", CheinLink.to("official-routes"))
                photo(L04Copy.discoverShops, L04Copy.whereNow, "roam-journey/passport/discover.webp", CheinLink.to("roam-nearby"))
            }
            .scrollTargetLayout()
            .padding(.horizontal, CheinSpace.side)
        }
        .scrollTargetBehavior(.viewAligned)
    }

    /// `.rpp-trip`: the cover picture, object-fit cover, under a flat 32% black shade.
    private func photo(_ title: CheinCopy, _ sub: CheinCopy, _ cover: String, _ page: String) -> some View {
        L04Hit(haptic: .light) { session.open(page) } label: {
            ZStack {
                CheinColor.surface
                CheinPicture(cover)
                CheinColor.settingsGround.opacity(0.32)
                VStack {
                    Spacer(minLength: 0)
                    Text(title.text(lang))
                        .font(.chein(.title2, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CheinSpace.side)
                VStack {
                    Spacer(minLength: 0)
                    Text(sub.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                        .l04Wrap(.center)
                        .padding(.bottom, CheinSpace.side)
                        .padding(.horizontal, CheinSpace.side)
                }
            }
            .frame(width: tileSide * 2, height: tileSide * 2 * 398 / 615)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .accessibilityLabel(Text(title.text(lang) + " " + sub.text(lang)))
        }
    }

    private var streak: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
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
                    Text(streakTomorrow.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.78))
                        .l04Wrap()
                }
                Spacer(minLength: tileGap)
                VStack(alignment: .trailing, spacing: CheinRadius.xs / 2) {
                    Text(levelText.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(expText.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.78))
                        .l04Wrap(.trailing)
                }
            }
            streakBar
            HStack(spacing: CheinRadius.s / 2) {
                ForEach(0..<7, id: \.self) { index in
                    let on = dayOn(index)
                    Text(weekday(index))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.surface : CheinColor.textPrimary.opacity(0.5))
                        .frame(maxWidth: .infinity, minHeight: CheinRadius.l)
                        .background(on ? CheinColor.warning : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.top, CheinRadius.xs / 4)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface.opacity(0.72), in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.textPrimary.opacity(0.10), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
    }

    private var streakBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule()
                    .fill(LinearGradient(colors: [CheinColor.accent, CheinColor.success], startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * streakFraction)
            }
        }
        .frame(height: CheinRadius.xs)
        .accessibilityValue(Text("\(Int((streakFraction * 100).rounded()))"))
    }

    // Live: 连续漫游 / Lv / EXP from the growth center; a value it did not send reads "—". No live next-level target
    // exists, so the bar shows this week's walked days instead of EXP progress.
    private var streakTitle: CheinCopy {
        guard let live else { return L04Copy.streakTitle }
        let days = liveCount(live.streakDays)
        return CheinCopy(zh: "连续漫游 \(days) 天", en: "Roam streak \(days) days")
    }

    private var streakTomorrow: CheinCopy {
        guard let live else { return L04Copy.streakTomorrow }
        guard let days = live.streakDays, days > 0 else {
            return CheinCopy(zh: "今天走一走，开始连续漫游", en: "Walk today to start a streak")
        }
        return CheinCopy(zh: "明天继续漫游就是 \(days + 1) 天", en: "Roam tomorrow for \(days + 1) days")
    }

    private var levelText: CheinCopy {
        guard let live else { return L04Copy.level }
        return CheinCopy(zh: "Lv.\(liveCount(live.level))", en: "Lv.\(liveCount(live.level))")
    }

    private var expText: CheinCopy {
        guard let live else { return L04Copy.expLeft }
        let exp = liveCount(live.experience)
        return CheinCopy(zh: "\(exp) EXP", en: "\(exp) XP")
    }

    /// Monday = 0, in Asia/Shanghai like the server's day boundary.
    private var todayIndex: Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return (calendar.component(.weekday, from: Date()) + 5) % 7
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
        let zh = ["一", "二", "三", "四", "五", "六", "日"]
        let en = ["M", "T", "W", "T", "F", "S", "S"]
        return lang == .en ? en[index] : zh[index]
    }

    private var mist: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                Text("12")
                    .font(L04Font(.largeTitle, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                Text("%")
                    .font(.chein(.title2, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            Text(L04Copy.mistLine.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            ForEach(L04Data.districts) { district in
                HStack(spacing: CheinSpace.side) {
                    Text(district.name.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.rowHeight + CheinSpace.side, alignment: .leading)
                        .l04Wrap()
                    L04GrowBar(fraction: district.fraction)
                    Text(district.tier.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: CheinSpace.cta, alignment: .trailing)
                        .l04Wrap(.trailing)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            letter
        }
        .padding(.horizontal, CheinSpace.titleToContent)
    }

    private var letter: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinSpace.side) {
                // `.rpp-letter .cat`: the 🐈 emoji on a dark round chip.
                Text(verbatim: "🐈")
                    .font(.chein(.title3))
                    .accessibilityHidden(true)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.surface, in: Circle())
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(L04Copy.todayLetter.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                    Text(L04Copy.anyRiddle.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap()
                }
            }
            .padding(.bottom, CheinSpace.side)
            ForEach(L04Data.riddles) { riddle in
                L04Hit(haptic: .selection) { tapRiddle(riddle) } label: {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        Group {
                            if riddle.done {
                                Image(systemName: "checkmark")
                            } else {
                                Text(riddle.tag.text(lang))
                                    .l04Wrap(.center)
                            }
                        }
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(riddle.done ? CheinColor.primaryText : CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.xs)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(riddle.done ? CheinColor.success : CheinColor.secondaryFill, in: Capsule())
                        Text(riddle.text.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(riddle.done ? CheinColor.textTertiary : CheinColor.textPrimary)
                            .strikethrough(riddle.done)
                            .l04Wrap()
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(riddle.tag.text(lang) + " " + riddle.text.text(lang)))
                .accessibilityValue(Text(
                    (riddle.done ? L04Copy.riddleSolved : CheinCopy(zh: "未解开", en: "Unsolved")).text(lang)
                ))
                .accessibilityHint(Text(
                    riddle.done ? "" : CheinCopy(zh: "打开漫游出发页", en: "Opens the Roam start page").text(lang)
                ))
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: 0) {
                ForEach([L04Copy.roam, L04Copy.shops, L04Copy.activeDays, L04Copy.km], id: \.zh) { label in
                    reading("—", label)
                }
            }
            .padding(.horizontal, CheinSpace.titleToContent)
            .accessibilityLabel(Text(L04Copy.loadingPassport.text(lang)))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: tileGap) {
                    ForEach(0..<5, id: \.self) { _ in
                        CheinRadius.continuous(CheinRadius.m)
                            .fill(CheinColor.surface)
                            .frame(width: tileSide, height: tileSide)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .l04Shimmer()
            }
        }
    }

    /// `rpp-err`: warning glyph, title, one line, and a small secondary 重试 that spins before the passport returns.
    private var failed: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(L04Copy.passportFailed.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
            Text(L04Copy.networkAgain.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap(.center)
            L04SpinButton(title: L04Copy.retry, kind: .secondary, compact: true) {
                retry()
            }
            .frame(maxWidth: L04Metric.tile)
        }
        .padding(.vertical, CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity)
        .overlay {
            CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func zoomCard(_ tile: PassportTile) -> some View {
        ZStack(alignment: .bottom) {
            CheinColor.primaryFill
            // `.rpp-open .ic`: the tile's picture, contained at 62% of the card, in the top 70%, growing from 0.7.
            GeometryReader { geo in
                CheinPicture(tile.icon, mode: .fit)
                    .frame(width: geo.size.width * 0.62, height: geo.size.height * 0.7 * 0.8)
                    .scaleEffect(zoomed ? 1 : 0.7)
                    .frame(width: geo.size.width, height: geo.size.height * 0.7)
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(tile.title.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                Text((guest ? L04Copy.ownHistory : tile.value).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary.opacity(0.78))
                    .l04Wrap()
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(zoomed ? 1 : 0)
            .background(
                LinearGradient(
                    colors: [CheinColor.settingsGround.opacity(0), CheinColor.settingsGround.opacity(0.55)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        .clipShape(CheinRadius.continuous(zoomed ? CheinRadius.l : CheinRadius.m))
        .animation(CheinMotion.push, value: zoomed)
    }

    private func openTile(_ tile: PassportTile) {
        // A second tap, or reduced motion, skips the grow and opens the page. Login is only the animated guest path.
        if opening != nil || reduceMotion {
            openGen += 1
            opening = nil
            zoomed = false
            session.open(tile.page)
            return
        }
        openGen += 1
        let gen = openGen
        opening = tile
        zoomed = false
        Task { @MainActor in
            await Task.yield()
            guard gen == openGen else { return }
            withAnimation(CheinMotion.push) { zoomed = true }
            try? await Task.sleep(for: .milliseconds(560))
            guard gen == openGen else { return }
            opening = nil
            zoomed = false
            if guest && tile.key != "seasons" {
                session.open(CheinLink.to("login"))
            } else {
                session.open(tile.page)
            }
        }
    }

    private func tapRiddle(_ riddle: L04Riddle) {
        if riddle.done {
            session.say(L04Copy.riddleSolved)
        } else {
            session.open(CheinLink.to("roam-start"))
        }
    }
}

private struct L04TileKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

struct PassportTile: Identifiable {
    var id: String { key }
    var key: String
    var title: CheinCopy
    var value: CheinCopy
    var icon: String
    var page: String

    /// `.rpp-box img.ic` is 74% of the tile; `img.ic.goals` is 58%.
    var iconScale: CGFloat { key == "goals" ? 0.58 : 0.74 }

    /// `trips` is the live server count; nil keeps the prototype's 4 journeys.
    static func deck(guest: Bool, trips: Int? = nil) -> [PassportTile] {
        let blank = CheinCopy(zh: "", en: "")
        let journeys: CheinCopy = trips.map { L04Copy.journeysDone($0) } ?? L04Copy.journeys4
        // Live: the device-stamp count is not a server number, so the tile shows no count (no sample "7").
        let stamps: CheinCopy = (guest || trips != nil) ? blank : L04Copy.deviceStamps(7)
        // Owner 12-19 review: 季节印章 is the first tile of the passport row (proto entries.js).
        let seasons: [PassportTile] = CheinFeature.v4Review1219
            ? [PassportTile(key: "seasons", title: L04SeasonCopy.title, value: blank, icon: L04PinArt.set("winter-old", started: !guest), page: "passport-sets")]
            : []
        return seasons + [
            PassportTile(key: "history", title: L04Copy.historyTrips, value: guest ? blank : journeys, icon: "roam-journey/passport/history.png", page: CheinLink.to("roam-history")),
            PassportTile(key: "stamp", title: L04Copy.stampAlbum, value: stamps, icon: "roam-journey/passport/stamp.png", page: CheinLink.to("p3-stamp-album")),
            PassportTile(key: "goals", title: L04Copy.goals, value: guest ? blank : L04Copy.setSmallGoal, icon: "roam-journey/passport/goals.png", page: CheinLink.to("tools-goals"))
        ]
    }
}
