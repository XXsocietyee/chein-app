import CheinDesign
import SwiftUI

struct FEPlayPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        ZStack(alignment: .top) {
            CheinColor.ground.ignoresSafeArea()
            switch session.state {
            case "signed-out":
                StateBox(system: "person", title: "登录后查看", detail: "登录后拆开主题卡包", action: "登录") { session.open("login") }
            case "loading":
                SkeletonBlock().padding(.top, CheinSpace.rowHeight)
            case "empty":
                StateBox(system: "gift", title: "这个主题还没有上架的店", detail: "商家确认后会出现在卡包里", action: "返回") { session.back() }
            default:
                board
            }
            PlayNav(title: nil, trailing: session.state == "pack" ? nil : .tools)
        }
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private var board: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(colors: [CheinColor.accent, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                        .frame(height: PlayMeasure.map)
                    if session.state != "pack" {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            Txt(ExplorePack.title, style: .title2, weight: .bold)
                            Txt(ExplorePack.sub, role: .secondary)
                            progress
                        }
                        .padding(CheinSpace.side)
                    }
                }
                if session.state == "offline" {
                    Banner(zh: "核销要联网，卡包照常可看", role: .destructive, system: "wifi.slash")
                        .padding(.horizontal, CheinSpace.side)
                }
                if session.state == "expired" {
                    Banner(zh: "这包权益已过期 · 只能翻看集章记录", role: .warning)
                        .padding(.horizontal, CheinSpace.side)
                }
                if session.state != "pack" {
                    HStack {
                        Txt("探索节点", weight: .bold)
                        Spacer()
                        Tap(action: { session.sheet = .feTools }, haptic: .selection) {
                            Image(systemName: "ellipsis")
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .accessibilityLabel(Text(L20Copy.s("游玩工具").text(lang)))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 2), spacing: CheinSpace.cardGap) {
                        ForEach(ExplorePack.nodes) { node in
                            tile(node)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if session.state == "all-done" || session.doneNodes.count == ExplorePack.nodes.count {
                        PButton("集满了 · 领主题奖励", haptic: .success) {
                            session.open("play-recap", state: "explore")
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .overlay {
            if session.state == "pack" {
                ZStack {
                    CheinColor.ground
                    Tap(action: { session.setState("dealt") }, haptic: .rigid) {
                        VStack(spacing: CheinSpace.cardGap) {
                            Txt(ExplorePack.title, style: .title2, weight: .bold, role: .inverse, align: .center)
                            Txt("打开卡包", weight: .semibold, role: .inverse, align: .center)
                        }
                        .padding(CheinSpace.sectionTop)
                        .frame(maxWidth: .infinity, minHeight: PlayMeasure.hero)
                        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                        .padding(CheinSpace.sectionTop)
                    }
                    .accessibilityLabel(Text(L20Copy.s("打开卡包").text(lang)))
                }
            }
        }
    }

    private var progress: some View {
        let done = session.doneNodes.count
        let total = ExplorePack.nodes.count
        return HStack(spacing: CheinSpace.cardGap) {
            ZStack {
                Circle().stroke(CheinColor.secondaryFill, lineWidth: CheinRadius.xs)
                Circle()
                    .trim(from: 0, to: total == 0 ? 0 : CGFloat(done) / CGFloat(total))
                    .stroke(CheinColor.accent, style: StrokeStyle(lineWidth: CheinRadius.xs, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack {
                    Txt("\(done)/\(total)", en: "\(done)/\(total)", style: .footnote, weight: .bold, align: .center)
                    Txt("已完成", style: .caption, role: .secondary, align: .center)
                }
            }
            .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Txt("今晚身份 · 城市拾荒者", weight: .semibold)
                Txt("\(total) 章 · \(total) 家商家", en: "\(total) chapters · \(total) shops", role: .secondary)
                Txt("有效期至 1 月 10 日", role: .secondary)
            }
        }
    }

    private func tile(_ node: ExploreNode) -> some View {
        let done = session.doneNodes.contains(node.id)
        return Tap(action: { session.heroID = node.id }, haptic: .light) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [CheinColor.surface, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Txt(node.chapter, style: .caption, weight: .bold)
                    if !done {
                        Txt(node.open, style: .caption, weight: .semibold, role: node.openKind == .closed ? .tertiary : node.openKind == .soon ? .warning : .success)
                    }
                    if let crowd = node.crowd, !done {
                        Txt(crowd, style: .caption, weight: .bold, role: .warning)
                    }
                    Spacer(minLength: 0)
                    Txt(node.name, weight: .bold, role: done ? .secondary : .primary)
                    Txt(node.play, style: .caption, role: .secondary)
                }
                .padding(CheinSpace.side)
                if done {
                    Txt("已体验", style: .caption, weight: .bold, role: .accent)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                        .padding(CheinSpace.side)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
            }
            .frame(height: PlayMeasure.tile)
            .clipShape(CheinRadius.continuous(CheinRadius.card))
        }
        .accessibilityLabel(Text(L20Copy.both("\(node.chapter)，\(node.name)\(done ? "，已体验" : "")", "\(L20Copy.s(node.chapter).en), \(L20Copy.s(node.name).en)\(done ? ", visited" : "")").text(lang)))
    }
}

struct FEHero: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var turned = false

    private var node: ExploreNode { ExplorePack.node(session.heroID ?? "n1") }
    private var done: Bool { session.doneNodes.contains(node.id) }

    @ViewBuilder var body: some View {
        ZStack(alignment: .top) {
            CheinColor.ground.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Tap(action: { turned.toggle() }, haptic: .light) {
                        ZStack {
                            if turned {
                                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                    Txt(node.chapter, style: .footnote, weight: .semibold, role: .accent)
                                    Txt(node.hook)
                                }
                                .padding(CheinSpace.side)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                                .background(CheinColor.surface)
                            } else {
                                LinearGradient(colors: [CheinColor.accent, CheinColor.ground], startPoint: .top, endPoint: .bottom)
                            }
                        }
                        .frame(height: PlayMeasure.hero)
                        .clipShape(CheinRadius.continuous(CheinRadius.card))
                        .rotation3DEffect(.degrees(turned ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                        .animation(CheinMotion.pop, value: turned)
                    }
                    .padding(.horizontal, CheinSpace.sectionTop)
                    .accessibilityLabel(Text(L20Copy.s("左右拖可以转动卡片").text(lang)))
                    if let crowd = node.crowd, !done {
                        Txt(crowd, style: .footnote, weight: .semibold, role: .warning)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    Txt("\(node.chapter) · \(node.distance)", en: "\(L20Copy.s(node.chapter).en) · \(node.distance)", style: .footnote, role: .secondary)
                        .padding(.horizontal, CheinSpace.side)
                    Txt(node.name, style: .title1, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                    PlayCard {
                        Txt("小瘾说", style: .caption, weight: .bold, role: .accent)
                        Txt(node.hook)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    Txt("店铺", style: .footnote, weight: .semibold, role: .secondary)
                        .padding(.horizontal, CheinSpace.side)
                    PlayCard {
                        HStack {
                            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                Txt(node.name, weight: .semibold)
                                Txt(done ? "已核销 · 今日 10:00–21:00" : "\(node.open) · 今日 10:00–21:00", en: done ? "Redeemed · today 10:00–21:00" : "\(L20Copy.s(node.open).en) · today 10:00–21:00", style: .footnote, role: .secondary)
                            }
                            Spacer()
                        }
                        Tap(action: { session.report("已在地图打开步行导航") }, haptic: .light) {
                            HStack {
                                Image(systemName: "mappin").foregroundStyle(CheinColor.textSecondary)
                                Txt("\(node.distance) · 步行可达", en: "\(node.distance) · walkable", role: .secondary)
                                Spacer()
                                Txt("导航", weight: .semibold)
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    Txt("本店权益", style: .footnote, weight: .semibold, role: .secondary)
                        .padding(.horizontal, CheinSpace.side)
                    PlayCard {
                        Txt(node.play, weight: .semibold)
                        Txt("持主题卡到店可享 · 每人一次", role: .secondary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if done {
                        HStack {
                            Txt("这一家你已体验", weight: .semibold, role: .success)
                            Spacer()
                            Txt("+1 枚章", weight: .semibold, role: .success)
                        }
                        .padding(CheinSpace.side)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
                        .padding(.horizontal, CheinSpace.side)
                        PButton("看看别的店", kind: .secondary) { session.heroID = nil }
                            .padding(.horizontal, CheinSpace.side)
                    } else {
                        Txt("店里的小任务", style: .footnote, weight: .semibold, role: .secondary)
                            .padding(.horizontal, CheinSpace.side)
                        PlayCard {
                            Txt(node.gameTitle, weight: .semibold)
                            Txt(node.gameBody, role: .secondary)
                            HStack(spacing: CheinSpace.cardGap) {
                                ForEach(node.actions, id: \.self) { action in
                                    Tap(action: { finish(action) }, haptic: .medium) {
                                        VStack(spacing: CheinSpace.cardGap) {
                                            Image(systemName: icon(action))
                                                .font(.chein(.body, weight: .semibold))
                                            Txt(action, style: .caption, weight: .semibold, align: .center)
                                        }
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                                        .padding(CheinSpace.side)
                                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        Txt("到店后出示核销码给商家扫 · 也可以直接完成上面的小任务", role: .secondary, align: .center)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, CheinSpace.side)
                        hours
                        PButton("出示核销码") { session.open("citynode-code") }
                            .padding(.horizontal, CheinSpace.side)
                        HStack(spacing: CheinSpace.cardGap) {
                            PButton("出示核销码", kind: .secondary) { session.sheet = .feCode }
                            Tap(action: { session.sheet = .poster }, haptic: .light) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(CheinColor.secondaryFill, in: Capsule())
                            }
                            .accessibilityLabel(Text(L20Copy.s("生成分享海报").text(lang)))
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
                .padding(.top, CheinSpace.rowHeight)
                .padding(.bottom, CheinSpace.sectionTop)
            }
            HStack {
                CheinBackButton { session.heroID = nil }
                    .accessibilityLabel(Text(L20Copy.s("收起，回到商家格").text(lang)))
                Spacer()
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .accessibilityAddTraits(.isModal)
    }

    private var hours: some View {
        let days = ["一", "二", "三", "四", "五", "六", "日"]
        let today = (Calendar.current.component(.weekday, from: Date()) + 5) % 7
        return PlayCard {
            Txt("营业时间 · 今天 10:00–21:00", style: .footnote, weight: .semibold, role: .secondary)
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    VStack(spacing: CheinSpace.cardGap) {
                        Txt(day, style: .caption, weight: index == today ? .bold : .regular, role: index == today ? .success : .secondary, align: .center)
                        Txt(index == 0 ? "休" : "10–21", style: .caption, role: .secondary, align: .center)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background(index == today ? CheinColor.secondaryFill : CheinColor.ground, in: CheinRadius.continuous(CheinRadius.s))
                }
            }
            Txt("现在排队", style: .footnote, weight: .semibold, role: .secondary)
            HStack {
                Txt("6", style: .title2, weight: .bold)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    ProgressView(value: 0.4).tint(CheinColor.warning)
                    Txt("约等 12 分钟 · 较忙（不是很挤）", style: .caption, role: .secondary)
                }
            }
            Txt("本站权益", style: .footnote, weight: .semibold, role: .secondary)
            perk("杯", "手冲一杯", "主题卡包持有人限 1 杯 · 不与店内其他优惠同享")
            perk("猫", "店猫陪坐", "坐满 20 分钟，店猫芋圆会过来")
            perk("印", "集章 +1", "体验后卡面盖一枚章")
            Txt("有效期至 1 月 10 日 · 每家店限用一次", style: .caption, role: .secondary)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func perk(_ mark: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.cardGap) {
            Txt(mark, weight: .bold, role: .destructive)
                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Txt(title, weight: .semibold)
                Txt(detail, style: .caption, role: .secondary)
            }
        }
    }

    private func finish(_ how: String) {
        let outcome: String
        if how.contains("扫") { outcome = "已扫码 · 确认到店" }
        else if how.contains("拍") || how.contains("相册") { outcome = "照片已上传 · 店家确认中" }
        else { outcome = "答案已提交" }
        session.report(outcome)
        session.doneNodes.insert(node.id)
        session.heroID = nil
        if session.doneNodes.count == ExplorePack.nodes.count {
            session.setState("all-done")
        }
    }

    private func icon(_ action: String) -> String {
        if action.contains("拍") || action.contains("相册") { return "camera" }
        if action.contains("扫") { return "qrcode" }
        if action.contains("写") || action.contains("编号") { return "pencil" }
        return "checkmark"
    }
}

struct FEToolsSheet: View {
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        SheetScaffold(title: "游玩工具") {
            CheinRow(L20Copy.s("我的权益").text(lang)) { session.sheet = nil; session.open("free-explore") }
            CheinRow(L20Copy.s("入场码").text(lang)) { session.sheet = nil; session.open("citynode-code") }
            CheinRow(L20Copy.s("旅程手记").text(lang)) { session.sheet = nil; session.open("journey-report") }
            CheinRow(L20Copy.s("漫游记录").text(lang)) { session.sheet = nil; session.open("roam-history") }
            CheinRow(L20Copy.s("玩法说明").text(lang)) { session.sheet = .feRules }
        }
    }

    @Environment(\.cheinLang) private var lang
}

struct FERulesSheet: View {
    @ViewBuilder var body: some View {
        SheetScaffold(title: "自由探索 · 怎么玩") {
            ForEach(HubGames.rules["explore"] ?? [], id: \.0) { row in
                KV(key: row.0, value: row.1)
            }
        }
    }
}

struct FECodeSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        SheetScaffold(title: "出示给店员扫") {
            VStack(spacing: CheinSpace.cardGap) {
                FixtureCode().accessibilityLabel(Text(L20Copy.s("核销二维码，每 30 秒刷新").text(lang)))
                Txt("482 917", en: "482 917", style: .title2, weight: .bold)
                Txt("每 30 秒刷新 · 已自动调亮屏幕", style: .caption, role: .secondary, align: .center)
                PButton("添加到 Apple 钱包", kind: .secondary, haptic: .success) { session.report("已添加到 Apple 钱包") }
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct FreeExplorePage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        PlayScreen(largeTitle: "自由探索权益") {
            switch session.state {
            case "loading":
                SkeletonBlock()
            case "missing-param":
                StateBox(system: "exclamationmark.triangle", title: "链接已失效", action: "返回") { session.back() }
            case "signed-out":
                StateBox(system: "person", title: "登录后查看", detail: "请登录后查看", action: "登录") { session.open("login") }
            case "error":
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Banner(zh: "权益加载失败，请重试", role: .destructive, system: "exclamationmark.triangle")
                    PButton("刷新", kind: .secondary, haptic: .success) { session.setState("normal") }
                }
                .padding(.horizontal, CheinSpace.side)
            case "empty":
                StateBox(system: "ticket", title: "这笔订单没有套票权益", detail: "订单号 CY20261211001", action: "查看订单") {
                    session.open("order-detail")
                }
            case "catalog":
                catalog
            default:
                ledger
            }
        } bottom: {
            refresh
        }
    }

    @ViewBuilder private var refresh: some View {
        if session.state == "normal" || session.state == "reserve" || session.state == "pending" {
            PButton("刷新", kind: .secondary, haptic: .success) { session.report("已是最新") }
        }
    }

    private var catalog: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Txt("一猫三主 · 自由探索", style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            ForEach(Array(["红砖街角", "嘉澜庭", "步高里"].enumerated()), id: \.offset) { index, chapter in
                Txt("\(chapter) · 每人1次", en: "\(L20Copy.s(chapter).en) · once each", style: .footnote, weight: .semibold, role: .secondary)
                    .padding(.horizontal, CheinSpace.side)
                PlayCard {
                    ForEach(Array(BenefitUnits.stores.enumerated()), id: \.offset) { store, name in
                        HStack {
                            Txt(name)
                            Spacer()
                            Txt((index + store) % 3 == 0 ? "暂不可用" : "可用", role: .secondary)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            PButton("购买权益包") { session.open("topic-pricing") }
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private var ledger: some View {
        VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
            if session.state == "reserve" { reserveCard }
            if session.state == "pending" { pendingCard }
            Txt("订单", style: .footnote, weight: .semibold, role: .secondary)
                .padding(.horizontal, CheinSpace.side)
            CheinRow(L20Copy.s("订单号 CY20261211001").text(lang), subtitle: L20Copy.s("支付：已支付 · 报名：报名成功").text(lang)) {
                session.open("order-detail")
            }
            Txt("权益", style: .footnote, weight: .semibold, role: .secondary)
                .padding(.horizontal, CheinSpace.side)
            ForEach(Array(BenefitUnits.rows.enumerated()), id: \.offset) { _, row in
                unit(row.0, row.1, row.2)
            }
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                Txt("预约记录", style: .footnote, weight: .semibold, role: .secondary)
                    .padding(.horizontal, CheinSpace.side)
                CheinRow(L20Copy.s("嘉澜庭花店 · 待使用").text(lang), subtitle: L20Copy.s("12月14日 14:00").text(lang)) {
                    session.sheet = .reserveActions
                }
                CheinRow(L20Copy.s("步高里书店 · 已使用").text(lang), subtitle: L20Copy.s("12月8日 16:00").text(lang)) {
                    session.sheet = .exploreReview
                }
                Txt("售后", style: .footnote, weight: .semibold, role: .secondary)
                    .padding(.horizontal, CheinSpace.side)
                CheinRow(L20Copy.s("已使用的商家").text(lang), value: L20Copy.s("1 家").text(lang)) {
                    session.sheet = .exploreReview
                }
                CheinRow(L20Copy.s("查看可退金额").text(lang)) { session.sheet = .exploreRefund }
            }
        }
    }

    private var reserveCard: some View {
        PlayCard {
            Txt("预约 第一章 · 红砖街角", style: .title3, weight: .bold)
            Flow {
                ForEach(Array(BenefitUnits.stores.enumerated()), id: \.offset) { index, name in
                    CheinChip(L20Copy.s(name).text(lang), isOn: session.reserveStore == index) {
                        session.reserveStore = index
                    }
                }
            }
            CheinRow(L20Copy.both("日期：\(session.reserveDate)", "Date: \(L20Copy.s(session.reserveDate).en)").text(lang)) {
                session.sheet = .exploreDate
            }
            CheinRow(L20Copy.both("时间：\(session.reserveTime)", "Time: \(session.reserveTime)").text(lang)) {
                session.sheet = .exploreDate
            }
            HStack(spacing: CheinSpace.cardGap) {
                PButton("取消", kind: .secondary) { session.setState("normal") }
                PButton("确认预约", haptic: .success) {
                    session.report("预约状态：待使用")
                    session.setState("normal")
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var pendingCard: some View {
        PlayCard {
            Txt("取消结果确认中", weight: .bold)
            Txt("还没查到结果，不代表没提交成功，先别重复操作", role: .secondary)
            PButton("重新确认", kind: .secondary, haptic: .success) {
                session.report("已取消预约")
                session.setState("normal")
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func unit(_ name: String, _ status: String, _ perk: String) -> some View {
        PlayCard {
            HStack {
                Txt(name, weight: .bold)
                Spacer()
                Txt(status, style: .caption, weight: .semibold, role: status == "可用" ? .success : status == "已预约" ? .warning : .secondary)
            }
            Txt("\(perk) · 有效期至 2026-12-31", en: "\(L20Copy.s(perk).en) · valid through 2026-12-31", role: .secondary)
            if status == "已预约" {
                HStack(spacing: CheinSpace.cardGap) {
                    PButton("改期", kind: .secondary) { session.setState("reserve") }
                    PButton("取消预约", kind: .secondary) { session.dialog = .cancelBooking }
                }
            } else if status != "已使用" {
                HStack(spacing: CheinSpace.cardGap) {
                    PButton("预约") { session.setState("reserve") }
                    PButton("更换商家", kind: .secondary) { session.sheet = .exploreSwap }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct ExploreDateSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        SheetScaffold(title: "选择日期和时间", complete: true, missing: "", onConfirm: {
            session.sheet = nil
            session.setState("reserve")
        }) {
            Flow {
                ForEach(BenefitUnits.dates, id: \.self) { day in
                    CheinChip(L20Copy.s(day).text(lang), isOn: session.reserveDate == day) { session.reserveDate = day }
                }
            }
            Flow {
                ForEach(BenefitUnits.times, id: \.self) { time in
                    CheinChip(time, isOn: session.reserveTime == time) { session.reserveTime = time }
                }
            }
        }
    }
}

struct ExploreSwapSheet: View {
    @EnvironmentObject private var session: L20Session
    private let names = ["老洋房茶室", "永嘉路照相馆"]

    @ViewBuilder var body: some View {
        SheetScaffold(title: "更换商家") {
            ForEach(names, id: \.self) { name in
                HStack {
                    Txt(name, weight: .semibold)
                    Spacer()
                    PButton("改选 \(name)", kind: .secondary) {
                        session.dialog = .swapShop(name)
                    }
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
        }
    }
}

struct ExploreReviewSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var score = 5.0
    @State private var text = ""

    private var ready: Bool {
        let count = text.trimmingCharacters(in: .whitespacesAndNewlines).count
        return count >= 2 && count <= 1000
    }

    @ViewBuilder var body: some View {
        SheetScaffold(title: "商家评价", complete: ready, missing: "体验说明至少 2 个字", onConfirm: {
            session.sheet = nil
            session.report("评价已提交，审核通过后公开")
        }) {
            PlayCard {
                Txt("5星 · 猫真的会来陪坐", weight: .bold)
                Txt("商家回复：谢谢，领导今天心情好。", role: .secondary)
            }
            HStack {
                Txt("评分")
                Spacer()
                Slider(value: $score, in: 1...5, step: 1).tint(CheinColor.textPrimary)
            }
            .frame(minHeight: CheinHit.minimum)
            .accessibilityLabel(Text(L20Copy.s("评分").text(lang)))
            NoteField(prompt: "填写本次体验（2～1000字）", text: $text, minHeight: CheinSpace.fieldHeight * 2)
            PButton("加载更多评价", kind: .secondary) { session.report("没有更多评价了") }
        }
    }
}

struct ExploreRefundSheet: View {
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        SheetScaffold(title: "查看可退金额") {
            Txt("¥ 26.00", en: "¥ 26.00", style: .largeTitle, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            Txt("未使用的 1 项权益可原路退回 · 尚未提交退款", role: .secondary, align: .center)
                .frame(maxWidth: .infinity)
            PButton("申请退款") { session.sheet = nil; session.open("refund") }
        }
    }
}

struct ReserveActionsSheet: View {
    @EnvironmentObject private var session: L20Session
    @ViewBuilder var body: some View {
        SheetScaffold(title: "嘉澜庭花店 · 待使用") {
            PButton("取消预约", kind: .secondary) { session.dialog = .cancelBooking }
            PButton("使用每月免费取消", kind: .secondary) { session.dialog = .waiveCancel }
            PButton("商家评价", kind: .secondary) { session.sheet = .exploreReview }
            PButton("取消", kind: .secondary, haptic: .light) { session.sheet = nil }
        }
    }
}
