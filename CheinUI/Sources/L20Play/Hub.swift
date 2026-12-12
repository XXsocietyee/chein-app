import CheinDesign
import SwiftUI

struct PlayHubPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        PlayScreen(largeTitle: "开始漫游", trailing: .rank) {
            switch session.state {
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
    }

    private var showActive: Bool { session.state != "no-active" }

    private var hub: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if showActive {
                Tap(action: { session.open("play-session", state: "leg", outcome: "已打开这一局") }, haptic: .selection) {
                    HStack(spacing: CheinSpace.cardGap) {
                        Circle().fill(CheinColor.success).frame(width: CheinRadius.s, height: CheinRadius.s)
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Txt("进行中 · 城市定向", weight: .semibold)
                            Txt("外滩夜行计划 · 第 3 章", style: .footnote, role: .secondary)
                        }
                        Spacer(minLength: 0)
                        Text(L20Copy.s("继续").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(L20Copy.both("继续 外滩夜行计划", "Continue Bund Night Walk").text(lang)))
            }
            ForEach(HubGames.all, id: \.mode) { game in
                gameCard(game)
            }
            Tap(action: { session.open("roam-start") }, haptic: .selection) {
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "location.north")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.success, in: CheinRadius.continuous(CheinRadius.m))
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Txt("城市漫游 · 迷雾", weight: .bold)
                        Txt("不挑主题，随便走走，走过的街会被点亮", style: .footnote, role: .secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .padding(.horizontal, CheinSpace.side)
            HStack(spacing: CheinSpace.cardGap) {
                quick("point.topleft.down.to.point.bottomright.curvepath", "漫游记录") { session.open("roam-history") }
                quick("ticket", "漫游护照") { session.open("roam-passport") }
                quick("map", "全部主题") { session.open("theme-picker") }
            }
            .padding(.horizontal, CheinSpace.side)
            HStack {
                Txt("最近", style: .title3, weight: .bold)
                Spacer(minLength: 0)
                Tap(action: { session.open("roam-history") }, haptic: .selection) {
                    HStack {
                        Txt("全部", role: .secondary)
                        Image(systemName: "chevron.right").foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            ForEach(Array(HubGames.history.enumerated()), id: \.offset) { index, item in
                Tap(action: { session.open("play-recap", state: item.mode) }, haptic: .selection) {
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        Txt(String(item.modeName.prefix(2)), weight: .bold, role: .inverse, align: .center)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(ink(item.mode), in: CheinRadius.continuous(CheinRadius.m))
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Txt(item.title, weight: .semibold)
                            Txt("\(item.modeName) · \(item.when) · \(item.km) km · \(item.mins) 分钟", en: "\(L20Copy.s(item.modeName).en) · \(L20Copy.s(item.when).en) · \(item.km) km · \(item.mins) min", style: .footnote, role: .secondary)
                            Txt(item.line, style: .footnote, role: .secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private func gameCard(_ game: HubGame) -> some View {
        let active = showActive && (game.mode == "orient")
        return ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack(spacing: CheinSpace.cardGap) {
                    Circle().fill(game.ink.color).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                    Txt(game.tag, style: .caption, weight: .bold)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
                Spacer(minLength: CheinSpace.sectionTop)
                Txt(game.title, style: .title1, weight: .bold)
                Txt(game.en, en: game.en, style: .footnote, weight: .semibold, role: .secondary)
                Txt(game.rule, style: .footnote)
                HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                    HStack(spacing: CheinRadius.xs) {
                        if active {
                            Image(systemName: "play.fill")
                                .font(.chein(.caption, weight: .bold))
                        }
                        Text(L20Copy.s(active ? "继续" : "开始").text(lang))
                            .font(.chein(.body, weight: .semibold))
                    }
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
                    if let last = lastPlayed(game.mode) {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Txt("上次 · \(last.title)", en: "Last played · \(L20Copy.s(last.title).en)", style: .caption, weight: .semibold)
                            Txt(last.line, style: .caption, role: .secondary)
                        }
                    }
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: PlayMeasure.hero, alignment: .leading)
            .background(
                LinearGradient(colors: [game.ink.color, CheinColor.ground], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(CheinRadius.l)
            )
            .contentShape(Rectangle())
            .onTapGesture { start(game) }
            Tap(action: { session.sheet = .hubRules(game.mode) }, haptic: .light) {
                Image(systemName: "info.circle")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel(Text(L20Copy.both("\(game.title)规则", "\(L20Copy.s(game.title).en) rules").text(lang)))
            .padding(CheinSpace.side)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityAction { start(game) }
    }

    private func lastPlayed(_ mode: String) -> RecapFix? {
        if mode == "orient" {
            return HubGames.history.first { $0.mode == "orient" || $0.mode == "score" }
        }
        return HubGames.history.first { $0.mode == mode }
    }

    private func start(_ game: HubGame) {
        if showActive && game.mode == "orient" {
            session.open("play-session", state: "leg", outcome: "已打开这一局")
            return
        }
        switch game.mode {
        case "orient":
            session.sheet = .orientPick
        case "explore":
            session.open("fe-play", state: "pack")
        default:
            session.open("monopoly", outcome: "已打开城市大富翁")
        }
    }

    private func quick(_ system: String, _ title: String, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .selection) {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: system).font(.chein(.title3, weight: .semibold))
                Txt(title, style: .footnote, weight: .semibold, align: .center)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.side)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
    }

    private func ink(_ mode: String) -> Color {
        switch mode {
        case "monopoly": return CheinColor.destructive
        case "orient", "score": return CheinColor.warning
        default: return CheinColor.accent
        }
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
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        SheetScaffold(title: "选择定向玩法") {
            option("老建筑年份线索", "主题路线 · 剧情定向", "跟着故事按顺序走站点，到点打卡解锁下一章") {
                session.sheet = nil
                session.open("play-session", state: "leg", outcome: "已开始主题路线")
            }
            option("徐汇梧桐区定向", "计分定向 · 检查点", "5 个检查点，60 分钟，越快越高分") {
                session.sheet = nil
                session.open("orienteering", outcome: "已开始计分定向")
            }
            option("全部主题", "换一条主题路线", "浏览全部城市主题") {
                session.sheet = nil
                session.open("topic-list")
            }
        }
    }

    private func option(_ image: String, _ title: String, _ detail: String, action: @escaping () -> Void) -> some View {
        Tap(action: action, haptic: .selection) {
            HStack(spacing: CheinSpace.cardGap) {
                CheinColor.surface
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Txt(title, weight: .bold)
                    Txt(detail, style: .footnote, role: .secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
        }
        .accessibilityLabel(Text(L20Copy.s(title).text(lang)))
    }
}

struct ReplayStage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    let title: String
    let when: String
    let km: String
    let stamps: String
    let hideEnds: Bool
    let onReplay: () -> Void
    @State private var progress: CGFloat = 0

    private let route = [
        CGPoint(x: 40, y: 250), CGPoint(x: 70, y: 214), CGPoint(x: 96, y: 196),
        CGPoint(x: 120, y: 160), CGPoint(x: 150, y: 150), CGPoint(x: 182, y: 128),
        CGPoint(x: 210, y: 132), CGPoint(x: 238, y: 104), CGPoint(x: 262, y: 96),
        CGPoint(x: 292, y: 120), CGPoint(x: 318, y: 112), CGPoint(x: 340, y: 84),
        CGPoint(x: 362, y: 60)
    ]
    private let stops: [CGFloat] = [0.12, 0.33, 0.52, 0.70, 0.88]
    private let glyphs = ["印", "游", "定", "点", "章"]

    @ViewBuilder var body: some View {
        ZStack(alignment: .bottomLeading) {
            map
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Txt("回放 · \(when)", en: "Replay · \(L20Copy.s(when).en)", style: .footnote, role: .secondary)
                Txt(title, style: .title3, weight: .bold)
            }
            .padding(CheinSpace.side)
            HStack {
                Spacer()
                PButton("重播", kind: .secondary, haptic: .selection) {
                    onReplay()
                    play()
                }
                .accessibilityLabel(Text(L20Copy.s("重新回放").text(lang)))
            }
            .padding(CheinSpace.side)
        }
        .frame(height: PlayMeasure.map)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .onAppear { play() }
    }

    private var map: some View {
        GeometryReader { geo in
            let fitted = scaled(geo.size)
            let kmValue = CGFloat(Double(km) ?? 3.2)
            let clip: CGFloat = hideEnds ? min(CGFloat(0.2), CGFloat(0.15) / kmValue) : 0
            let upto = clip + (1 - clip * 2) * progress
            ZStack {
                Canvas { context, _ in
                    context.stroke(
                        path(fitted, from: clip, to: 1 - clip),
                        with: .color(CheinColor.textTertiary),
                        style: StrokeStyle(lineWidth: CheinRadius.xs, dash: [2, 6])
                    )
                    context.stroke(
                        path(fitted, from: clip, to: upto),
                        with: .color(CheinColor.success),
                        style: StrokeStyle(lineWidth: CheinRadius.xs, lineCap: .round, lineJoin: .round)
                    )
                    if hideEnds {
                        for fraction in [clip, 1 - clip] {
                            let p = point(fitted, at: fraction)
                            let side = CheinRadius.xs * 2
                            let mark = Path(ellipseIn: CGRect(x: p.x - CheinRadius.xs, y: p.y - CheinRadius.xs, width: side, height: side))
                            context.stroke(mark, with: .color(CheinColor.textSecondary), style: StrokeStyle(lineWidth: CheinRadius.xs, dash: [2, 2]))
                        }
                    }
                }
                ForEach(Array(stops.enumerated()), id: \.offset) { index, fraction in
                    let slop = CGFloat(0.001)
                    let visible = fraction + slop >= clip && fraction <= 1 - clip + slop && fraction <= upto + slop
                    if visible {
                        Text(glyphs[index])
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryFill)
                            .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                            .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.xs))
                            .rotationEffect(.degrees(-6))
                            .position(point(fitted, at: fraction))
                            .accessibilityHidden(true)
                    }
                }
            }
            .background(CheinColor.surface)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L20Copy.both("\(title) 路线回放：\(km) 公里，\(stamps) 枚印章", "\(L20Copy.s(title).en) route replay: \(km) km, \(stamps) stamps").text(lang)))
        }
    }

    private func play() {
        progress = reduce ? 1 : 0
        guard !reduce else { return }
        withAnimation(CheinMotion.push) { progress = 1 }
    }

    private func scaled(_ size: CGSize) -> [CGPoint] {
        route.map { CGPoint(x: $0.x / 400 * size.width, y: $0.y / 300 * size.height) }
    }

    private func measures(_ pts: [CGPoint]) -> (CGFloat, [CGFloat]) {
        var acc = [CGFloat(0)]
        var total: CGFloat = 0
        for index in 1..<pts.count {
            total += hypot(pts[index].x - pts[index - 1].x, pts[index].y - pts[index - 1].y)
            acc.append(total)
        }
        return (max(total, 1), acc)
    }

    private func point(_ pts: [CGPoint], at fraction: CGFloat) -> CGPoint {
        let (total, acc) = measures(pts)
        let target = min(max(fraction, 0), 1) * total
        for index in 1..<pts.count where acc[index] >= target {
            let span = acc[index] - acc[index - 1]
            let t = span == 0 ? 0 : (target - acc[index - 1]) / span
            return CGPoint(
                x: pts[index - 1].x + (pts[index].x - pts[index - 1].x) * t,
                y: pts[index - 1].y + (pts[index].y - pts[index - 1].y) * t
            )
        }
        return pts.last ?? .zero
    }

    private func path(_ pts: [CGPoint], from start: CGFloat, to end: CGFloat) -> Path {
        var line = Path()
        let steps = 24
        guard end > start else { return line }
        for step in 0...steps {
            let fraction = start + (end - start) * CGFloat(step) / CGFloat(steps)
            let spot = point(pts, at: fraction)
            if step == 0 { line.move(to: spot) } else { line.addLine(to: spot) }
        }
        return line
    }
}

struct PlayRecapPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var cardOn = false
    @State private var replays = 0

    private var recap: RecapFix { Recaps.forState(session.state) }

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: "本局回顾") {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                ReplayStage(
                    title: recap.title,
                    when: recap.when,
                    km: recap.km,
                    stamps: "5",
                    hideEnds: session.hideEnds,
                    onReplay: {
                        replays += 1
                        session.report("路线已重放")
                    }
                )
                HStack {
                    stat(recap.km, "公里")
                    stat(recap.mins, "分钟")
                    stat("5", "枚印章")
                    stat("12.9", "城市 %")
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                HStack {
                    Txt("隐藏起终点 · 前后 150 米不显示", role: .secondary)
                    Spacer(minLength: CheinSpace.side)
                    Tap(action: toggleEnds, haptic: .selection) {
                        Image(systemName: session.hideEnds ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title3))
                            .foregroundStyle(session.hideEnds ? CheinColor.success : CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .accessibilityLabel(Text(L20Copy.s("隐藏起终点").text(lang)))
                    .accessibilityValue(Text(session.hideEnds ? "on" : "off"))
                }
                .padding(.horizontal, CheinSpace.side)
                shareCard
                HStack(spacing: CheinSpace.cardGap) {
                    PButton("保存图片", kind: .secondary, haptic: .success) { session.report("已保存到相册") }
                    PButton("分享") { session.sheet = .share }
                }
                .padding(.horizontal, CheinSpace.side)
                Txt(recap.modeName, style: .footnote, weight: .semibold, role: .accent)
                    .padding(.horizontal, CheinSpace.side)
                Txt(recap.title, style: .title2, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                Txt("\(recap.when) · \(recap.km) km · \(recap.mins) 分钟", en: "\(L20Copy.s(recap.when).en) · \(recap.km) km · \(recap.mins) min", role: .secondary)
                    .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.cardGap) {
                    ForEach(Array(recap.stats.enumerated()), id: \.offset) { _, item in
                        VStack(spacing: CheinSpace.cardGap) {
                            Txt(item.0, style: .title2, weight: .bold, align: .center)
                            Txt(item.1, style: .caption, role: .secondary, align: .center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if let stamps = recap.stamps {
                    Flow {
                        ForEach(Array(stamps.enumerated()), id: \.offset) { index, name in
                            Txt(name, style: .caption, weight: .bold, role: index < 4 ? .primary : .secondary, align: .center)
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                .background(index < 4 ? CheinColor.secondaryFill : CheinColor.ground, in: Circle())
                                .overlay { Circle().stroke(index < 4 ? CheinColor.accent : CheinColor.textTertiary, lineWidth: CheinRadius.xs) }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                Txt(recap.line, role: .secondary)
                    .padding(.horizontal, CheinSpace.side)
            }
        } bottom: {
            bar
        }
    }

    private var shareCard: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Txt("城瘾 · CITY SEAL", style: .caption, weight: .bold, role: .inverse)
                    Txt(recap.title, style: .title3, weight: .bold, role: .inverse)
                }
                Spacer(minLength: 0)
                Text(recap.glyph)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.primaryFill)
                    .rotationEffect(.degrees(-6))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.s))
                    .accessibilityLabel(Text(recap.glyph))
            }
            CheinColor.surface.frame(height: CheinSpace.rowHeight * 2)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
            HStack {
                mini(recap.km, "公里")
                mini(recap.mins, "分钟")
                mini("5", "印章")
                mini("12.9%", "城市")
            }
            HStack {
                Txt("\(recap.when) · 上海", en: "\(L20Copy.s(recap.when).en) · Shanghai", style: .caption, role: .inverse)
                Spacer()
                Txt("chein.city", en: "chein.city", style: .caption, role: .inverse)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(L20Copy.s("分享卡片").text(lang)))
        .scaleEffect(cardOn ? 1 : 0.97)
        .onAppear { withAnimation(CheinMotion.pop) { cardOn = true } }
        .onChange(of: replays) { _, _ in
            cardOn = false
            withAnimation(CheinMotion.pop) { cardOn = true }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            Txt(value, style: .title3, weight: .bold, align: .center)
            Txt(label, style: .caption, role: .secondary, align: .center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.side)
    }

    private func mini(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Txt(value, weight: .bold, role: .inverse)
            Txt(label, style: .caption, role: .inverse)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var bar: some View {
        HStack(spacing: CheinSpace.cardGap) {
            PButton("漫游记录", kind: .secondary) { session.open("roam-history") }
            PButton("再玩一局") { session.open("play-hub") }
        }
    }

    private func toggleEnds() {
        session.hideEnds.toggle()
        session.report(session.hideEnds ? "已隐藏起终点 · 前后 150 米" : "显示完整路线")
    }
}
