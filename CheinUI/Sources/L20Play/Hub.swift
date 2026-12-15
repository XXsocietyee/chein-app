import CheinDesign
import SwiftUI
import CheinRoute

/// play-hub (`proto/pages/gameplay/zz-platform.js` + `zzz-fix.js` scrim): one platform, three different games.
struct PlayHubPage: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    private var hosted: Bool { sessionPage != nil }
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @Environment(\.dynamicTypeSize) private var typeSize
    // Match the prototype’s 30ch line breaks with the native font in each language.
    @ScaledMetric(relativeTo: .footnote) private var ruleWidth: CGFloat = 225
    @ScaledMetric(relativeTo: .footnote) private var englishRuleWidth: CGFloat = 204
    @State private var cardTaps = 0
    @State private var shown = false

    @ViewBuilder var body: some View {
        PlayScreen(largeTitle: "开始漫游", trailing: .rank) {
            switch hosted ? "normal" : session.state {
            case "signed-out":
                StateBox(system: "person", title: "登录后查看", detail: "登录后开始漫游，三种玩法共用一本漫游护照", action: "登录") {
                    session.open("login")
                }
            case "loading":
                SkeletonBlock(rows: 3)
            default:
                hub
            }
        }
        .cheinHaptic(.selection, trigger: cardTaps)
    }

    /// The active run (`S.active`); 未进行 when the state is no-active or the run was finished.
    private var run: L20PlayRun? { hosted || session.state == "no-active" ? nil : session.playRun }
    private var recent: [RecapFix] { Array(session.playHistory.prefix(4)) }

    private var hub: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s + 2) {
            if let run {
                activeRow(run)
                    .modifier(FidDRise(index: 0, shown: shown))
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            ForEach(Array(HubGames.all.enumerated()), id: \.offset) { index, game in
                gameCard(game)
                    .modifier(FidDRise(index: index + 1, shown: shown))
            }
            roamRow
            HStack(spacing: CheinRadius.s - 2) {
                quick("point.topleft.down.to.point.bottomright.curvepath", "漫游记录") { session.open("roam-history") }
                quick("ticket", "漫游护照") { session.open("roam-passport") }
                quick("map", "全部主题") { session.open("theme-picker") }
            }
            if hosted {
                PButton("我的参与", en: "My activities", kind: .secondary) { session.open("participation-list") }
            } else {
                HStack {
                    Txt("最近", style: .title3, weight: .bold)
                    Spacer(minLength: 0)
                    Tap(action: { session.open("roam-history") }, haptic: .selection) {
                        HStack(spacing: CheinRadius.xs / 2) {
                            Txt("全部", role: .secondary)
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        .frame(minHeight: CheinSpace.hit)
                        .contentShape(Rectangle())
                    }
                }
                .padding(.top, CheinRadius.xs)
                VStack(spacing: 0) {
                    ForEach(Array(recent.enumerated()), id: \.offset) { index, item in
                        historyRow(item, index: index)
                        if index < recent.count - 1 {
                            CheinColor.secondaryFill.opacity(0.3).frame(height: 0.5)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.titleToContent)
        .animation(CheinMotion.push, value: run)
        .onAppear { shown = true }
    }

    // MARK: active run (.pf-active)

    private var largeText: Bool { typeSize.isAccessibilitySize }

    private func actionLayout(spacing: CGFloat) -> AnyLayout {
        largeText
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(spacing: spacing))
    }

    private func activeRow(_ run: L20PlayRun) -> some View {
        let layout = actionLayout(spacing: CheinRadius.s)
        let mode = L20PlayModes.name(run.mode)
        let status = run.paused ? "已暂停" : "进行中"
        let statusEN = run.paused ? "Paused" : "In progress"
        let detailZH = run.chapter.isEmpty ? run.title : "\(run.title) · \(run.chapter)"
        let titleEN = L20Copy.s(run.title).en
        let detailEN = run.chapter.isEmpty ? titleEN : "\(titleEN) · \(run.chapterEN)"
        return Tap(action: { session.playOpenActive() }, haptic: .selection) {
            layout {
                if !largeText { FidDLiveDot(paused: run.paused) }
                VStack(alignment: .leading, spacing: largeText ? CheinRadius.xs : CheinRadius.xs / 4) {
                    if largeText {
                        HStack(spacing: CheinRadius.s) {
                            FidDLiveDot(paused: run.paused)
                            Txt(status, en: statusEN, weight: .semibold)
                        }
                        Txt(mode, weight: .semibold)
                    } else {
                        Txt("\(status) · \(mode)", en: "\(statusEN) · \(L20Copy.s(mode).en)", weight: .semibold)
                            .lineLimit(typeSize <= .large ? 1 : nil)
                    }
                    Txt(detailZH, en: detailEN, style: .caption, role: .secondary)
                        .lineLimit(largeText ? nil : 1)
                }
                if !largeText { Spacer(minLength: 0) }
                Text(L20Copy.s("继续").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: largeText ? .infinity : nil, minHeight: CheinSpace.hit - CheinRadius.xs)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .frame(minHeight: CheinSpace.hit)
            }
            .padding(.horizontal, CheinRadius.s + 2)
            .padding(.vertical, largeText ? CheinRadius.s : CheinRadius.xs / 2)
            .frame(minHeight: CheinSpace.hit + CheinSpace.titleToContent)
            .background(CheinColor.surface.opacity(0.7), in: CheinRadius.continuous(CheinRadius.card))
            .overlay { CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.secondaryFill.opacity(0.5), lineWidth: 0.5) }
        }
        .accessibilityLabel(Text(L20Copy.both("继续 \(run.title)", "Continue \(titleEN)").text(lang)))
    }

    // MARK: game cards (.pf-game)

    private func photo(_ mode: String) -> String {
        switch mode {
        case "explore": return "ch-9914611"
        case "monopoly": return "cover-9914601"
        default: return "cover-9913601"
        }
    }

    private func gameCard(_ game: HubGame) -> some View {
        let footer = actionLayout(spacing: CheinRadius.s - 2)
        let active = run?.matches(game.mode) ?? false
        let isExplore = game.mode == "explore"
        let tint = isExplore ? Color(red: 176 / 255, green: 124 / 255, blue: 1) : game.ink.color
        let copyWidth = lang == .en && !isExplore ? englishRuleWidth : ruleWidth
        let tall = CheinSpace.rowHeight * 3 + CheinSpace.sectionTop + CheinRadius.s
        let shape = CheinRadius.continuous(CheinRadius.l)
        return ZStack(alignment: .topTrailing) {
            Button {
                cardTaps += 1
                start(game)
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: CheinRadius.xs - 2) {
                        Circle().fill(tint).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                        Txt(game.tag, style: .caption, weight: .bold)
                    }
                    .padding(.horizontal, CheinRadius.s - 2)
                    .padding(.vertical, CheinRadius.xs / 2 + 1)
                    .background(.ultraThinMaterial, in: largeText ? AnyShape(CheinRadius.continuous(CheinRadius.card)) : AnyShape(Capsule()))
                    .padding(.trailing, CheinHit.minimum)
                    Spacer(minLength: 4)
                    Txt(game.title, style: .title1, weight: .heavy)
                        .padding(.trailing, largeText ? 0 : CheinHit.minimum)
                        .padding(.bottom, CheinRadius.xs / 2)
                    if lang == .zh {
                        // English hides this line (zz-en.js): the title already reads in English.
                        Text(verbatim: game.en)
                            .font(.chein(.footnote, weight: .semibold))
                            .tracking(1.4)
                            .foregroundStyle(CheinColor.textPrimary.opacity(0.75))
                            .padding(.bottom, CheinRadius.xs)
                    }
                    Txt(game.rule, style: .footnote)
                        .lineSpacing(3)
                        .opacity(0.82)
                        .frame(maxWidth: largeText ? .infinity : copyWidth, alignment: .leading)
                        .shadow(color: CheinColor.ground.opacity(0.6), radius: CheinRadius.xs, y: 1)
                        .padding(.bottom, CheinRadius.s)
                    footer {
                        HStack(spacing: CheinRadius.xs - 2) {
                            if active {
                                Image(systemName: "play.fill")
                                    .font(.chein(.caption, weight: .bold))
                                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                                    .foregroundStyle(tint)
                            }
                            Text(hosted ? (isExplore ? L20Copy.both("查看订单", "View orders") : L20Copy.both("本地试玩", "Play locally")).text(lang) : L20Copy.s(active ? "继续" : "开始").text(lang))
                                .font(.chein(.subhead, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                        }
                        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                        .frame(maxWidth: largeText ? .infinity : nil, minHeight: CheinSpace.hit)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .fixedSize(horizontal: !largeText, vertical: true)
                        if !hosted, let last = lastPlayed(game.mode) {
                            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                                Txt("上次 · \(last.title)", en: "Last played · \(L20Copy.s(last.title).en)", style: .caption, weight: .semibold)
                                Txt(last.line, style: .caption)
                                    .opacity(0.72)
                            }
                            .frame(minWidth: 0, alignment: .leading)
                        }
                    }
                }
                .padding(.horizontal, CheinRadius.s + CheinRadius.xs - 2)
                .padding(.top, CheinRadius.s + CheinRadius.xs - 2)
                .padding(.bottom, CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: tall, alignment: .leading)
                .background {
                    ZStack {
                        FidDPhoto(name: photo(game.mode))
                        LinearGradient(
                            stops: [
                                .init(color: CheinColor.ground.opacity(0.05), location: 0),
                                .init(color: CheinColor.ground.opacity(0.25), location: 0.45),
                                .init(color: CheinColor.ground.opacity(0.8), location: 1)
                            ],
                            startPoint: .top, endPoint: .bottom
                        )
                        // zzz-fix: a second scrim keeps the body copy readable on bright photos.
                        LinearGradient(
                            stops: [
                                .init(color: CheinColor.ground.opacity(0.08), location: 0.18),
                                .init(color: CheinColor.ground.opacity(0.66), location: 0.52),
                                .init(color: CheinColor.ground.opacity(0.86), location: 1)
                            ],
                            startPoint: .top, endPoint: .bottom
                        )
                    }
                }
                .clipShape(shape)
                .overlay { shape.stroke(CheinColor.secondaryFill.opacity(0.3), lineWidth: 0.5) }
                .contentShape(shape)
            }
            .buttonStyle(FidDCardPress())
            .accessibilityLabel(Text(L20Copy.s(game.title).text(lang)))
            .accessibilityHint(Text(L20Copy.s(game.rule).text(lang)))
            Tap(action: { session.sheet = .hubRules(game.mode) }, haptic: .light) {
                Image(systemName: "info.circle")
                    .font(.chein(.body, weight: .semibold))
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel(Text(L20Copy.both("\(game.title)规则", "\(L20Copy.s(game.title).en) rules").text(lang)))
            .padding(CheinRadius.s - 2)
        }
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

    // MARK: roam, quick links, history

    private var roamRow: some View {
        Tap(action: { session.open("roam-start") }, haptic: .selection) {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: "safari")
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                    .background(CheinColor.success, in: CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Txt("城市漫游 · 迷雾", weight: .bold)
                    Txt("不挑主题，随便走走，走过的街会被点亮", style: .caption, role: .secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(CheinRadius.s + 2)
            .background(
                LinearGradient(colors: [CheinColor.success.opacity(0.22), CheinColor.surface.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: CheinRadius.continuous(CheinRadius.card)
            )
            .overlay { CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.secondaryFill.opacity(0.3), lineWidth: 0.5) }
        }
        .accessibilityLabel(Text(L20Copy.s("城市漫游 · 迷雾").text(lang)))
    }

    private func historyRow(_ item: RecapFix, index: Int) -> some View {
        Tap(action: { session.open("play-recap", state: "normal", params: ["i": "\(index)"]) }, haptic: .selection) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                Text(verbatim: String(L20Copy.s(item.modeName).text(lang).prefix(2)))
                    .font(.chein(.footnote, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.hit - 4, height: CheinSpace.hit - 4)
                    .background(ink(item.mode), in: CheinRadius.continuous(CheinRadius.s))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Txt(item.title, weight: .semibold)
                    Txt("\(item.modeName) · \(item.when) · \(item.km) km · \(item.mins) 分钟", en: "\(L20Copy.s(item.modeName).en) · \(L20Copy.s(item.when).en) · \(item.km) km · \(item.mins) min", style: .caption, role: .secondary)
                    Txt(item.line, style: .caption, role: .secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
    }

    private func quick(_ system: String, _ title: String, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .selection) {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: system).font(.chein(.title3, weight: .semibold))
                Txt(title, style: .footnote, weight: .semibold, align: .center)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.titleToContent - 2)
            .background(CheinColor.surface.opacity(0.6), in: CheinRadius.continuous(CheinRadius.m))
            .overlay { CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.secondaryFill.opacity(0.3), lineWidth: 0.5) }
        }
    }

    private func ink(_ mode: String) -> Color { FidDMode.tint(mode) }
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

/// play-recap: the shared finish screen. `zz-replay.js` replaces the cover with the route replay + share card.
struct PlayRecapPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    private var recap: RecapFix { session.playRecap(for: session.state) }

    private var record: FidDReplayRecord {
        FidDReplayRecord(
            title: recap.title,
            when: recap.when,
            km: Double(recap.km) ?? 0,
            mins: Int(recap.mins) ?? 0,
            stamps: recap.seals ?? 5,
            pct: 12.9,
            glyph: recap.glyph
        )
    }

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: "本局回顾") {
            VStack(alignment: .leading, spacing: 0) {
                FidDReplay(record: record)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, -CheinSpace.cardGap)
                    .id("\(session.state)-\(session.params["i"] ?? "")-\(recap.title)")
                VStack(alignment: .leading, spacing: 0) {
                    Text(L20Copy.s(recap.modeName).text(lang))
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(FidDMode.tint(recap.mode))
                        .padding(.top, CheinSpace.side)
                    Txt(recap.title, style: .title2, weight: .heavy)
                        .padding(.vertical, CheinRadius.xs / 4)
                    Txt("\(recap.when) · \(recap.km) km · \(recap.mins) 分钟", en: "\(L20Copy.s(recap.when).en) · \(recap.km) km · \(recap.mins) min", style: .footnote, role: .secondary)
                    HStack(spacing: CheinRadius.s - 2) {
                        ForEach(Array(recap.stats.enumerated()), id: \.offset) { _, item in
                            VStack(spacing: CheinRadius.xs / 4) {
                                Text(L20Copy.s(item.0).text(lang))
                                    .font(.chein(.title1, weight: .heavy))
                                    .monospacedDigit()
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                Txt(item.1, style: .caption, role: .secondary, align: .center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(CheinRadius.s)
                            .background(CheinColor.surface.opacity(0.7), in: CheinRadius.continuous(CheinRadius.m))
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.vertical, CheinSpace.side)
                    if let stamps = recap.stamps {
                        Flow {
                            ForEach(Array(stamps.enumerated()), id: \.offset) { index, name in
                                FidDStampDisc(name: name, on: index < (recap.seals ?? 4))
                            }
                        }
                        .padding(.top, CheinRadius.xs - 2)
                        .padding(.bottom, CheinRadius.xs / 2)
                    }
                    Txt(recap.line, style: .footnote, role: .secondary)
                        .lineSpacing(CheinRadius.xs / 2)
                }
                .padding(.horizontal, CheinSpace.side)
            }
        } bottom: {
            HStack(spacing: CheinRadius.s - 2) {
                PButton("漫游记录", kind: .secondary) { session.open("roam-history") }
                PButton("再玩一局") { session.open("play-hub") }
            }
            .padding(.bottom, -CheinSpace.side)
        }
    }
}

/// `.pf-stamps span` — collected stamps are solid and tilted, missing ones dashed.
fileprivate struct FidDStampDisc: View {
    @Environment(\.cheinLang) private var lang
    let name: String
    let on: Bool

    @ViewBuilder var body: some View {
        let side = CheinSpace.rowHeight - 4
        Text(L20Copy.s(name).text(lang))
            .font(.chein(.caption, weight: .bold))
            .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textSecondary)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.6)
            .padding(CheinRadius.xs / 2)
            .frame(width: side, height: side)
            .background(on ? CheinColor.accent.opacity(0.18) : Color.clear, in: Circle())
            .overlay {
                if on {
                    Circle().stroke(CheinColor.accent, lineWidth: 2)
                } else {
                    Circle().stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                }
            }
            .rotationEffect(.degrees(on ? -8 : 0))
            .accessibilityLabel(Text(L20Copy.both("\(name)\(on ? "，已体验" : "，未体验")", "\(L20Copy.s(name).en)\(on ? ", visited" : ", not visited")").text(lang)))
    }
}
