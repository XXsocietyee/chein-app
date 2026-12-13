import SwiftUI
import CheinDesign

struct PassportPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L04Session
    @State private var opening: PassportTile?
    @State private var zoomed = false
    @State private var openGen = 0
    @State private var mode: String

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var guest: Bool { mode == "signed-out" }
    private var showsBody: Bool { mode == "normal" || mode == "mist" || mode == "signed-out" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L04Header(title: L04Copy.passport, showsShare: true)
                if mode == "normal" || mode == "mist" { streak }
                if mode == "mist" { mist }
                if mode == "loading" { loading }
                if mode == "error" { failed }
                if showsBody {
                    if guest == false { stats }
                    tiles
                    photos
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.settingsGround)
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
        .overlay {
            if session.path.isEmpty {
                L04SheetBackdrop(level: session.sheetScrim) { session.shareOpen = false }
            }
        }
    }

    private var stats: some View {
        HStack(alignment: .top, spacing: 0) {
            reading("4", L04Copy.roam)
            reading("7", L04Copy.shops)
            reading("5", L04Copy.activeDays)
            reading("12.6", L04Copy.km)
        }
        .padding(.horizontal, CheinSpace.titleToContent)
    }

    private func reading(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(value)
                .font(L04Font(.title1, weight: .heavy, italic: true))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .l04Wrap()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var tiles: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                ForEach(PassportTile.deck(guest: guest)) { tile in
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
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                ZStack {
                    Image(systemName: tile.symbol)
                        .font(L04Font(.largeTitle, weight: .bold))
                        .foregroundStyle(tile.tint)
                }
                .frame(width: L04Metric.tile, height: L04Metric.tile)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.m))
                Text(tile.title.text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap()
                    .frame(width: L04Metric.tile, alignment: .leading)
            }
            .accessibilityLabel(Text(tile.title.text(lang) + " " + tile.value.text(lang)))
        }
        .anchorPreference(key: L04TileKey.self, value: .bounds) { [tile.key: $0] }
    }

    private var photos: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap) {
                photo(L04Copy.officialEvent, L04Copy.timedRewards, 0, CheinLink.to("official-detail"))
                photo(L04Copy.officialRoute, L04Copy.routes6, 1, CheinLink.to("official-routes"))
                photo(L04Copy.discoverShops, L04Copy.whereNow, 2, CheinLink.to("roam-nearby"))
            }
            .scrollTargetLayout()
            .padding(.horizontal, CheinSpace.side)
        }
        .scrollTargetBehavior(.viewAligned)
    }

    private func photo(_ title: CheinCopy, _ sub: CheinCopy, _ wash: Int, _ page: String) -> some View {
        L04Hit(haptic: .light) { session.open(page) } label: {
            ZStack {
                LinearGradient(colors: photoColors(wash), startPoint: .topLeading, endPoint: .bottom)
                CheinColor.settingsGround.opacity(0.32)
                VStack {
                    Spacer(minLength: 0)
                    Text(title.text(lang))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap(.center)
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
            .frame(width: L04Metric.photoWidth, height: L04Metric.photoHeight)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            .accessibilityLabel(Text(title.text(lang) + " " + sub.text(lang)))
        }
    }

    private func photoColors(_ wash: Int) -> [Color] {
        switch wash {
        case 0: return [CheinColor.accent, CheinColor.surface]
        case 1: return [CheinColor.success, CheinColor.surface]
        default: return [CheinColor.warning, CheinColor.surface]
        }
    }

    private var streak: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack(spacing: CheinRadius.xs) {
                        Image(systemName: "flame")
                            .foregroundStyle(CheinColor.warning)
                        Text(L04Copy.streakTitle.text(lang))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l04Wrap()
                    }
                    Text(L04Copy.streakTomorrow.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap()
                }
                Spacer(minLength: CheinSpace.side)
                VStack(alignment: .trailing, spacing: CheinRadius.xs) {
                    Text(L04Copy.level.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(L04Copy.expLeft.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap(.trailing)
                }
            }
            streakBar
            HStack(spacing: CheinRadius.xs) {
                ForEach(0..<7, id: \.self) { index in
                    Text(weekday(index))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(index < 6 ? CheinColor.surface : CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.titleToContent)
                        .background(index < 6 ? CheinColor.warning : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private var streakBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CheinColor.secondaryFill)
                Capsule()
                    .fill(LinearGradient(colors: [CheinColor.accent, CheinColor.success], startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * 0.72)
            }
        }
        .frame(height: CheinRadius.xs)
        .accessibilityValue(Text("72"))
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
                Image(systemName: "pawprint")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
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
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                ForEach([L04Copy.roam, L04Copy.shops, L04Copy.activeDays, L04Copy.km], id: \.zh) { label in
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text("—")
                            .font(L04Font(.title1, weight: .heavy, italic: true))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(label.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .l04Wrap()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, CheinSpace.titleToContent)
            .accessibilityLabel(Text(L04Copy.loadingPassport.text(lang)))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(0..<5, id: \.self) { _ in
                        CheinRadius.continuous(CheinRadius.m)
                            .fill(CheinColor.surface)
                            .frame(width: L04Metric.tile, height: L04Metric.tile)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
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
                withAnimation(CheinMotion.push) { mode = "normal" }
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
            Image(systemName: tile.symbol)
                .font(L04Font(.largeTitle, weight: .heavy))
                .foregroundStyle(tile.tint)
                .scaleEffect(zoomed ? 1 : 0.7)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, CheinSpace.rowHeight)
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
            if guest {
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
    var symbol: String
    var tint: Color
    var page: String

    static func deck(guest: Bool) -> [PassportTile] {
        let blank = CheinCopy(zh: "", en: "")
        return [
            PassportTile(key: "history", title: L04Copy.historyTrips, value: guest ? blank : L04Copy.journeys4, symbol: "map", tint: CheinColor.success, page: CheinLink.to("roam-history")),
            PassportTile(key: "stamp", title: L04Copy.stampAlbum, value: guest ? blank : L04Copy.deviceStamps(7), symbol: "seal", tint: CheinColor.sealInk, page: CheinLink.to("p3-stamp-album")),
            PassportTile(key: "goals", title: L04Copy.goals, value: guest ? blank : L04Copy.setSmallGoal, symbol: "flag", tint: CheinColor.warning, page: CheinLink.to("tools-goals"))
        ]
    }
}
