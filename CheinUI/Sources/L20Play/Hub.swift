import CheinDesign
import SwiftUI
import CheinRoute
import L19Games

/// play-hub (proto/integrated-1218 `gameplay/zzzz-r4-1219f.js` `R4.rebuild('play-hub')`, ref
/// handoff/parity-ref-1220/play-hub.png): large title, the live row, three game cards (150 pt photo, mode seal, kicker,
/// serif title, one line, 开始 / 继续 capsule + 上次), then 更多 and 最近 as inset-grouped lists.
struct PlayHubPage: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    private var hosted: Bool { sessionPage != nil }
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var cardTaps = 0
    @State private var shown = false

    @ViewBuilder var body: some View {
        PlayScreen(largeTitle: "开始漫游", trailing: .rank, paper: true) {
            // QA-290 (Debug `--fixture-world`): `--open-page play-hub?state=signed-out|loading` shows that state.
            switch hosted && !L19FixtureWorld.opensNative(hosted: hosted) ? "normal" : session.state {
            case "signed-out":
                StateBox(system: "person", title: "登录后查看", detail: "登录后开始漫游，三种玩法共用一本漫游护照", action: "登录") {
                    session.open("login")
                }
                .padding(.top, CheinRadius.xs)
            case "loading":
                // `skeleton('cards')`: the three game cards' footprint.
                StateSkeleton(kind: .cards(3))
            default:
                hub
            }
        }
        .cheinHaptic(.selection, trigger: cardTaps)
    }

    /// The active run (`S.active`); 未进行 when the state is no-active or the run was finished.
    private var run: L20PlayRun? { hosted || session.state == "no-active" ? nil : session.playRun }
    private var recent: [RecapFix] { Array(session.playHistory.prefix(4)) }
    private var largeText: Bool { typeSize.isAccessibilitySize }

    private var hub: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let run {
                liveRow(run)
                    .padding(.top, 4)
                    .padding(.bottom, 12)
                    .modifier(FidDRise(index: 0, shown: shown))
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            VStack(spacing: 16) {
                ForEach(Array(HubGames.all.enumerated()), id: \.offset) { index, game in
                    gameCard(game)
                        .modifier(FidDRise(index: index + 1, shown: shown))
                }
            }
            .padding(.top, 8)
            CheinPaperGroupHeader(L20Copy.s("更多").text(lang))
            CheinPlayGroup {
                moreRow("safari", "城市漫游 · 迷雾", sub: "走过的街会被点亮", divider: false) { session.open("roam-start") }
                moreRow("ticket", "漫游护照", divider: true) { session.open("roam-passport") }
                moreRow("map", "全部主题", divider: true) { session.open("theme-picker") }
            }
            if hosted {
                PButton("我的参与", en: "My activities", kind: .secondary) { session.open("participation-list") }
                    .padding(.top, 24)
            } else if !recent.isEmpty {
                CheinPlaySection(L20Copy.s("最近").text(lang), link: L20Copy.s("全部").text(lang)) { session.open("roam-history") }
                CheinPlayGroup {
                    ForEach(Array(recent.enumerated()), id: \.offset) { index, item in
                        historyRow(item, index: index)
                    }
                }
            }
            Color.clear.frame(height: 40).accessibilityHidden(true)
        }
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.push, value: run)
        .onAppear { shown = true }
    }

    // MARK: live row (.r4-live)

    private func liveRow(_ run: L20PlayRun) -> some View {
        let mode = L20PlayModes.name(run.mode)
        let status = run.paused ? "已暂停" : "进行中"
        let statusEN = run.paused ? "Paused" : "In progress"
        let detailZH = run.chapter.isEmpty ? run.title : "\(run.title) · \(run.chapter)"
        let titleEN = L20Copy.s(run.title).en
        let detailEN = run.chapter.isEmpty ? titleEN : "\(titleEN) · \(run.chapterEN)"
        let layout = largeText ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        return Button {
            session.playOpenActive()
        } label: {
            layout {
                if !largeText { liveDot }
                VStack(alignment: .leading, spacing: 3) {
                    Text(L20Copy.both("\(status) · \(mode)", "\(statusEN) · \(L20Copy.s(mode).en)").text(lang))
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinPaper.ink)
                    Text(L20Copy.both(detailZH, detailEN).text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                }
                .frame(maxWidth: largeText ? .infinity : nil, alignment: .leading)
                if !largeText { Spacer(minLength: 0) }
                HStack(spacing: 6) {
                    Image(systemName: "play.fill").font(.chein(.caption, weight: .bold))
                    Text(L20Copy.s("继续").text(lang))
                }
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinPaper.ground)
                .padding(.horizontal, 18)
                .frame(minHeight: 36)
                .background(CheinPaper.cream, in: Capsule())
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(FidDCardPress())
        .accessibilityLabel(Text(L20Copy.both("继续 \(run.title)", "Continue \(titleEN)").text(lang)))
        .accessibilityValue(Text(L20Copy.both("\(status) · \(detailZH)", "\(statusEN) · \(detailEN)").text(lang)))
    }

    /// `.r4-livedot`: 10 pt accent dot with a 4 pt ring.
    private var liveDot: some View {
        Circle()
            .fill(CheinPaper.accent)
            .frame(width: 10, height: 10)
            .padding(4)
            .background(Circle().fill(CheinPaper.accent.opacity(0.18)))
            .accessibilityHidden(true)
    }

    // MARK: game cards (.r4-game)

    private func photo(_ mode: String) -> String {
        switch mode {
        case "explore": return "ch-9914611"
        case "monopoly": return "cover-9914601"
        default: return "cover-9913601"
        }
    }

    private func gameCard(_ game: HubGame) -> some View {
        let active = run?.matches(game.mode) ?? false
        let last = hosted ? nil : lastPlayed(game.mode)
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        let footer = largeText ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return ZStack(alignment: .topTrailing) {
            Button {
                cardTaps += 1
                start(game)
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    FidDPhoto(name: photo(game.mode))
                        .frame(maxWidth: .infinity)
                        .frame(height: 150)
                        .clipped()
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .center, spacing: 12) {
                            CheinPlaySeal(game.glyph, size: 34, state: last == nil ? .todo : .on)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L20Copy.s(game.tag).text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinPaper.accent)
                                Text(L20Copy.s(game.title).text(lang))
                                    .font(.cheinSerif(24, relativeTo: .title2))
                                    .foregroundStyle(CheinPaper.ink)
                            }
                        }
                        Text(L20Copy.both(game.line, game.lineEN).text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                            .padding(.top, 10)
                        footer {
                            HStack(spacing: 6) {
                                if active {
                                    Image(systemName: "play.fill").font(.chein(.caption, weight: .bold))
                                }
                                Text(capsuleTitle(active: active, explore: game.mode == "explore"))
                            }
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(active ? CheinPaper.ground : CheinPaper.ink)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 36)
                            .background(active ? CheinPaper.cream : CheinPaper.fill, in: Capsule())
                            .fixedSize()
                            if let last {
                                Text(L20Copy.both("上次 · \(last.title)", "Last · \(L20Copy.s(last.title).en)").text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinPaper.ink3)
                                    .lineLimit(largeText ? nil : 1)
                                    .accessibilityLabel(Text(L20Copy.both("上次 \(last.title)", "Last played \(L20Copy.s(last.title).en)").text(lang)))
                            }
                        }
                        .padding(.top, 14)
                    }
                    .padding(.top, 16)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 18)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinPaper.card)
                .clipShape(shape)
                .contentShape(shape)
            }
            .buttonStyle(FidDCardPress())
            .accessibilityLabel(Text(L20Copy.s(game.title).text(lang)))
            .accessibilityValue(Text(L20Copy.s(game.tag).text(lang)))
            .accessibilityHint(Text(L20Copy.both(game.line, game.lineEN).text(lang)))
            Tap(action: { session.sheet = .hubRules(game.mode) }, haptic: .light) {
                Image(systemName: "info.circle")
                    .font(.chein(.body, weight: .medium))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(CheinPaper.ink)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay { Circle().strokeBorder(CheinPaper.ink.opacity(0.16), lineWidth: 0.5) }
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .accessibilityLabel(Text(L20Copy.both("\(game.title)规则", "\(L20Copy.s(game.title).en) rules").text(lang)))
            .padding(6)
        }
    }

    private func capsuleTitle(active: Bool, explore: Bool) -> String {
        if hosted {
            return (explore ? L20Copy.both("查看订单", "View orders") : L20Copy.both("本地试玩", "Play locally")).text(lang)
        }
        return L20Copy.s(active ? "继续" : "开始").text(lang)
    }

    /// `P.play.lastOf`: the newest finished run of this game (计分定向 counts as 城市定向).
    private func lastPlayed(_ mode: String) -> RecapFix? {
        if mode == "orient" {
            return session.playHistory.first { $0.mode == "orient" || $0.mode == "score" }
        }
        return session.playHistory.first { $0.mode == mode }
    }

    /// The card's 开始 / 继续: the active game reopens; otherwise a new run replaces the active one.
    private func start(_ game: HubGame) {
        if let run, run.matches(game.mode) {
            session.playOpenActive()
            return
        }
        switch game.mode {
        case "orient":
            session.sheet = .orientPick
        case "explore":
            if !hosted { session.playStart("explore", title: ExplorePack.title, page: "fe-play") }
            session.open("fe-play", state: "pack")
        default:
            if !hosted { session.playStart("monopoly", title: "徐汇梧桐区", page: "monopoly") }
            session.open("monopoly", outcome: "已打开城市大富翁")
        }
    }

    // MARK: 更多 / 最近 (.r4-list)

    private func moreRow(_ symbol: String, _ title: String, sub: String? = nil, divider: Bool, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .selection) {
            CheinPaperRowLabel(lead: .icon(symbol), title: L20Copy.s(title).text(lang), subtitle: sub.map { L20Copy.s($0).text(lang) }, divider: divider)
        }
    }

    private func historyRow(_ item: RecapFix, index: Int) -> some View {
        Tap(action: { session.open("play-recap", state: "normal", params: ["i": "\(index)"]) }, haptic: .selection) {
            CheinPaperRowLabel(
                lead: .seal(item.glyph, .on),
                title: L20Copy.s(item.title).text(lang),
                subtitle: L20Copy.both("\(item.modeName) · \(item.when)", "\(L20Copy.s(item.modeName).en) · \(L20Copy.s(item.when).en)").text(lang),
                value: "\(item.km) km",
                tall: true,
                divider: index > 0
            )
        }
    }
}

/// Mode tints. Explore purple, orient orange, monopoly red and roam teal map to accent, warning, destructive, success.
enum FidDMode {
    static func tint(_ mode: String) -> Color {
        switch mode {
        case "monopoly": return CheinColor.destructive
        case "orient", "score": return CheinColor.warning
        case "roam": return CheinColor.success
        default: return CheinColor.accent
        }
    }
}

/// Staggered card entrance: each card rises 12 pt and fades in on the push spring, 50 ms apart.
struct FidDRise: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce
    let index: Int
    let shown: Bool

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduce ? 1 : 0)
            .offset(y: shown || reduce ? 0 : CheinRadius.s)
            .animation(reduce ? nil : CheinMotion.push.delay(Double(index) * 0.05), value: shown)
    }
}

struct HubRulesSheet: View {
    @EnvironmentObject private var session: L20Session
    let mode: String

    @ViewBuilder var body: some View {
        let game = HubGames.all.first { $0.mode == mode } ?? HubGames.all[0]
        SheetScaffold(title: "\(game.title) · 规则") {
            ForEach(HubGames.rules[mode] ?? [], id: \.0) { row in
                KV(key: row.0, value: row.1)
            }
        }
    }
}

struct OrientPickSheet: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        SheetScaffold(title: "选择定向玩法") {
            VStack(spacing: CheinRadius.s - 2) {
                option("cover-9913601", "主题路线 · 剧情定向", "跟着故事按顺序走站点，到点打卡解锁下一章", trailing: .prism) {
                    session.sheet = nil
                    if sessionPage == nil { session.playStart("orient", title: "老建筑年份线索", chapter: "第 1 章", page: "play-session") }
                    session.open("play-session", state: "leg", outcome: sessionPage == nil ? "已开始主题路线" : nil)
                }
                option("cover-9914301", "计分定向 · 检查点", "5 个检查点，60 分钟，越快越高分", trailing: .flag) {
                    session.sheet = nil
                    if sessionPage == nil { session.playStart("score", title: "徐汇梧桐区定向", page: "orienteering") }
                    session.open("orienteering", outcome: sessionPage == nil ? "已开始计分定向" : nil)
                }
                option("cover-9914001", "换一条主题路线", "浏览全部城市主题", trailing: .chevron) {
                    session.sheet = nil
                    session.open("topic-list")
                }
            }
        }
    }

    fileprivate enum Mark { case prism, flag, chevron }

    private func option(_ image: String, _ title: String, _ detail: String, trailing: Mark, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .selection) {
            HStack(spacing: CheinRadius.s) {
                FidDPhoto(name: image)
                    .frame(width: CheinSpace.rowHeight + 2, height: CheinSpace.rowHeight + 2)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Txt(title, weight: .bold)
                    Txt(detail, style: .caption, role: .secondary)
                }
                Spacer(minLength: 0)
                switch trailing {
                case .prism:
                    FidDPrism().frame(width: CheinSpace.titleToContent - 2, height: CheinSpace.titleToContent - 2)
                case .flag:
                    Image(systemName: "flag")
                        .font(.chein(.title3))
                        .foregroundStyle(CheinColor.textPrimary)
                case .chevron:
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(CheinRadius.s + 2)
            .background(CheinColor.secondaryFill.opacity(0.5), in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(L20Copy.s(title).text(lang)))
        .accessibilityHint(Text(L20Copy.s(detail).text(lang)))
    }
}

/// The black chapter-gate prism (`prism('#111')`).
fileprivate struct FidDPrism: View {
    @ViewBuilder var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            var face = Path()
            face.move(to: CGPoint(x: w * 0.5, y: h * 2 / 24))
            face.addLine(to: CGPoint(x: w * 21 / 24, y: h * 19 / 24))
            face.addLine(to: CGPoint(x: w * 3 / 24, y: h * 19 / 24))
            face.closeSubpath()
            context.fill(face, with: .color(CheinColor.primaryText))
            var side = Path()
            side.move(to: CGPoint(x: w * 0.5, y: h * 2 / 24))
            side.addLine(to: CGPoint(x: w * 21 / 24, y: h * 19 / 24))
            side.addLine(to: CGPoint(x: w * 0.5, y: h * 22 / 24))
            side.closeSubpath()
            context.fill(side, with: .color(CheinColor.textPrimary.opacity(0.18)))
            var ridge = Path()
            ridge.move(to: CGPoint(x: w * 0.5, y: h * 2 / 24))
            ridge.addLine(to: CGPoint(x: w * 0.5, y: h * 22 / 24))
            context.stroke(ridge, with: .color(CheinColor.textPrimary.opacity(0.35)), lineWidth: 0.8)
        }
        .accessibilityHidden(true)
    }
}

/// play-recap (proto/integrated-1218 `gameplay/zzzz-r4-1219f.js` `R4.rebuild('play-recap', '*')`): kicker · when,
/// serif moment title, km · minutes, the stamp card (stop / shop / checkpoint seals land one by one, or the one 店 seal
/// for 大富翁), three big NRC numbers, the 本局 row, and the docked 漫游记录 / 再玩一局 pair. Share sits in the nav.
struct PlayRecapPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L20Session
    @State private var landed = 0

    private var recap: RecapFix { session.playRecap(for: session.state) }

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: "本局回顾", trailing: .share, paper: true) {
            VStack(alignment: .leading, spacing: 0) {
                moment
                stampCard
                    .padding(.top, 22)
                stats
                    .padding(.top, 26)
                if !recap.line.isEmpty {
                    CheinPaperGroupHeader(L20Copy.s("本局").text(lang))
                    CheinPlayGroup {
                        CheinPaperRowLabel(lead: .icon("flag"), title: L20Copy.s(recap.line).text(lang), chevron: false)
                    }
                }
                // proto recaps.js entry: 看故事回顾 → game-recap (L05). Review host only until a recap-story reader exists.
                if CheinData.showsSample("game-recap") {
                    Button { session.open("game-recap") } label: {
                        Label(CheinCopy(zh: "看故事回顾", en: "Watch the story recap").text(lang), systemImage: "play.fill")
                    }
                    .buttonStyle(CheinPaperButtonStyle(prominent: false))
                    .padding(.top, 10)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .id("\(session.state)-\(session.params["i"] ?? "")-\(recap.title)")
        } bottom: {
            HStack(spacing: 12) {
                Button(L20Copy.s("漫游记录").text(lang)) { session.open("roam-history") }
                    .buttonStyle(CheinPaperButtonStyle(prominent: false))
                Button(L20Copy.s("再玩一局").text(lang)) { session.open("play-hub") }
                    .buttonStyle(CheinPaperButtonStyle(prominent: true))
            }
            .padding(.top, 14)
        }
        .cheinHaptic(.success, trigger: landed > 0)
        .task(id: recap.title) { await land() }
    }

    /// `R4.moment(title, kicker, sub)`.
    private var moment: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L20Copy.both("\(recap.modeName) · \(recap.when)", "\(L20Copy.s(recap.modeName).en) · \(L20Copy.s(recap.when).en)").text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinPaper.accent)
            Text(L20Copy.s(recap.title).text(lang))
                .font(.cheinSerif(32, relativeTo: .largeTitle))
                .foregroundStyle(CheinPaper.ink)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
            Text(L20Copy.both("\(recap.km) km · \(recap.mins) 分钟", "\(recap.km) km · \(recap.mins) min").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .padding(.top, 8)
        }
        .padding(.top, 6)
    }

    /// `.r4-card.r4-stamp`: card ground, 22 pt corners, 18 pt padding.
    @ViewBuilder private var stampCard: some View {
        Group {
            if recap.mode == "monopoly" {
                HStack(spacing: 16) {
                    CheinPlaySeal("店", size: 72, state: .on)
                        .modifier(RecapDrop(index: 0, landed: landed, reduce: reduceMotion))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L20Copy.s("新占 · 永康路 39 号").text(lang))
                            .font(.chein(.body, weight: .medium))
                            .foregroundStyle(CheinPaper.ink)
                        Text(L20Copy.s("徐汇梧桐区 · 第 7 格").text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            } else {
                let row = RecapSeals.row(for: recap)
                HStack(alignment: .top, spacing: 6) {
                    ForEach(Array(row.stops.enumerated()), id: \.offset) { index, stop in
                        VStack(spacing: 6) {
                            CheinPlaySeal(stop.0, size: recap.mode == "score" ? 40 : 38, state: index < row.done ? .on : (index == row.done ? .next : .todo))
                                .modifier(RecapDrop(index: index, landed: index < row.done ? landed : 1, reduce: reduceMotion))
                            Text(L20Copy.s(stop.1).text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinPaper.ink2)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(L20Copy.both("\(row.label) \(row.done)/\(row.stops.count)", "\(L20Copy.s(row.label).en) \(row.done)/\(row.stops.count)").text(lang)))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    /// `R4.stats(big, { cols: 3, cls: 'big' })`.
    private var stats: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(Array(RecapSeals.bigNumbers(for: recap).enumerated()), id: \.offset) { _, item in
                CheinPlayStat(item.value, unit: item.unit.map { L20Copy.s($0).text(lang) }.flatMap { $0.isEmpty ? nil : $0 }, label: L20Copy.s(item.label).text(lang), big: true)
            }
        }
    }

    /// `R4.stampIn`: seals drop 60 ms apart after 180 ms, then one success haptic. Reduce Motion: no motion, same haptic.
    private func land() async {
        landed = 0
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 120))
        landed = 1
    }
}

/// `.r4-drop`: scale 1.6 → 0.94 → 1, −8° → −2°, on the stamp spring; index × 60 ms.
private struct RecapDrop: ViewModifier {
    let index: Int
    let landed: Int
    let reduce: Bool

    func body(content: Content) -> some View {
        let on = landed > 0 || reduce
        content
            .scaleEffect(on ? 1 : 1.6)
            .rotationEffect(.degrees(on ? 0 : -6))
            .opacity(on ? 1 : 0)
            .animation(reduce ? nil : .spring(response: 0.42, dampingFraction: 0.55).delay(0.18 + Double(index) * 0.06), value: landed)
    }
}

/// The recap's seal rows and big numbers (proto `FE_NODES` / `OR_STOPS` / `SC_PTS` and the `big` table).
enum RecapSeals {
    struct Row {
        let stops: [(String, String)]
        let done: Int
        let label: String
    }

    struct Number {
        let value: String
        let unit: String?
        let label: String
    }

    static let explore: [(String, String)] = [("猫", "一只猫咖啡"), ("面", "慎成里面包房"), ("花", "嘉澜庭花店"), ("照", "永嘉路照相馆"), ("茶", "老洋房茶室"), ("书", "步高里书店")]
    static let orient: [(String, String)] = [("码", "老码头"), ("源", "外滩源"), ("门", "老门柱"), ("咖", "河畔咖啡"), ("豆", "巷口豆浆"), ("铺", "十六铺")]
    static let score: [(String, String)] = [("一", "检查点 1"), ("二", "检查点 2"), ("三", "检查点 3"), ("四", "检查点 4"), ("五", "检查点 5")]

    static func row(for recap: RecapFix) -> Row {
        switch recap.mode {
        case "explore": return Row(stops: explore, done: recap.seals ?? 4, label: "印章")
        case "score": return Row(stops: score, done: score.count, label: "检查点")
        default: return Row(stops: orient, done: orient.count, label: "站点")
        }
    }

    /// The run's own stats; 公里 reads as `2.2 km · 距离` and 第 N as `N 名 · 全场`, as the prototype sets them.
    static func bigNumbers(for recap: RecapFix) -> [Number] {
        recap.stats.map { value, label in
            if label == "公里" { return Number(value: value, unit: "km", label: "距离") }
            if value.hasPrefix("第 ") { return Number(value: String(value.dropFirst(2)), unit: "名", label: label) }
            return Number(value: value, unit: nil, label: label)
        }
    }
}

#Preview("开始漫游 · active run") {
    PlayHubPage()
        .environmentObject(L20Session(pageID: "play-hub", state: "normal"))
        .preferredColorScheme(.dark)
}

#Preview("本局回顾 · 自由探索") {
    PlayRecapPage()
        .environmentObject(L20Session(pageID: "play-recap", state: "explore"))
        .preferredColorScheme(.dark)
}

#Preview("本局回顾 · 城市大富翁") {
    PlayRecapPage()
        .environmentObject(L20Session(pageID: "play-recap", state: "monopoly"))
        .preferredColorScheme(.dark)
}
