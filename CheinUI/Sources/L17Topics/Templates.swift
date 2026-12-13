import SwiftUI
import CheinDesign

struct L17TemplateDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @ObservedObject private var reading = L17Reading.shared
    @State private var tab = 0
    @State private var descOpen = false
    @State private var rulesOpen = false
    @State private var capsOpen = false
    @State private var saved = false
    @State private var heartTick = 0

    private var game: L17Game { L17Data.game("g1") }
    private var detail: L17GameDetail { L17Data.detail(of: game) }
    private var mine: Bool { ["mine", "off-shelf", "rejected"].contains(session.pageState) }
    private var signedOut: Bool { session.pageState == "signed-out" }

    var body: some View {
        Group {
            switch session.pageState {
            case "loading":
                VStack { L17PlainBack(title: L17Copy("玩法", "Games")); L17Skeleton(rows: 4) }
            case "error":
                VStack {
                    L17PlainBack(title: L17Copy("玩法", "Games"))
                    L17LoadBack(
                        title: L17Copy("玩法没能打开", "Couldn’t open gameplay"),
                        detail: L17Copy("网络异常，玩法详情加载失败。", "Network error. The gameplay details failed to load."),
                        retry: { session.pageState = "normal" },
                        back: { session.report(L17Copy("已返回上一页", "Went back")) }
                    )
                }
            case "missing-param":
                VStack { L17PlainBack(title: L17Copy("玩法", "Games")); L17BrokenLink { session.report(L17Copy("已返回上一页", "Went back")) } }
            default:
                content
            }
        }
        .onChange(of: session.menuTick) { _, _ in handleMenu() }
        .onChange(of: session.dialogTick) { _, _ in handleDialog() }
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, reading.size)
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                nav
                HStack(alignment: .top, spacing: L17Metric.inset) {
                    Button(action: { session.present(.viewer(game.title.zh)) }) {
                        L17Mark(symbol: game.symbol).frame(width: L17Metric.cover, height: L17Metric.cover)
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("查看封面 \(game.title.zh) 的封面", "View cover. Cover of \(game.title.en)").text(lang)))
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(game.title, style: .title3, weight: .bold)
                        Button(action: { session.go(CheinLink.to(mine ? "me" : "template-shelf")) }) {
                            L17Text(publisher, style: .subhead, color: CheinColor.textSecondary)
                                .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(L17PressStyle())
                        if !mine {
                            L17Text(L17Copy("官方", "Official"), style: .caption, weight: .bold, color: CheinColor.primaryText)
                                .padding(.horizontal, L17Metric.tight)
                                .padding(.vertical, L17Metric.tight)
                                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                        }
                    }
                }
                .padding(.horizontal, L17Metric.inset)
                if signedOut {
                    L17Banner(symbol: "person", text: L17Copy("登录后可以应用和收藏玩法", "Log in to apply and save gameplay"), actionTitle: L17Copy("登录", "Log in")) { session.go(CheinLink.to("login")) }
                        .padding(.horizontal, L17Metric.inset)
                }
                HStack(spacing: L17Metric.stack) {
                    CheinButton(mine ? L17Copy("继续编辑", "Continue editing").text(lang) : L17Copy("应用", "Use").text(lang)) {
                        if signedOut { session.go(CheinLink.to("login")) } else { session.go(CheinLink.to("template-editor")) }
                    }
                    L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享玩法", "Share game"), haptic: .medium) {
                        session.present(.share(shareLine(game.title)))
                    }
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
                }
                .padding(.horizontal, L17Metric.inset)
                ownBanner
                L17Tabs(titles: [L17Copy("详情", "Details"), L17Copy("能力", "Capabilities")], selection: $tab)
                    .padding(.horizontal, L17Metric.inset)
                if tab == 0 { details } else { capabilities }
                notice
                if !mine {
                    Button(action: report) {
                        L17Text(L17Copy("举报", "Report"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
            .padding(.bottom, L17Metric.section)
        }
    }

    private var publisher: CheinCopy {
        mine ? L17Copy("我的作品", "My work") : L17Copy("城瘾", "Chein")
    }

    private var nav: some View {
        HStack {
            CheinBackButton {}
            Spacer()
            if mine {
                L17IconButton(name: "ellipsis", label: L17Copy("管理", "Manage")) {
                    session.present(.menu(L17Menu(id: "tpl-manage", title: game.title, items: [
                        L17MenuItem(id: "tpl-edit", title: L17Copy("继续编辑", "Continue editing")),
                        L17MenuItem(id: "tpl-copy", title: L17Copy("复制为新模板", "Copy as new template")),
                        L17MenuItem(id: session.pageState == "off-shelf" ? "tpl-relist" : "tpl-unlist", title: session.pageState == "off-shelf" ? L17Copy("重新上架", "Relist") : L17Copy("下架", "Unpublish")),
                        L17MenuItem(id: "tpl-share", title: L17Copy("分享玩法", "Share game")),
                        L17MenuItem(id: "tpl-delete", title: L17Copy("删除", "Delete"), destructive: true)
                    ])))
                }
            } else {
                Button(action: {
                    heartTick += 1
                    if signedOut { session.go(CheinLink.to("login")) }
                    else {
                        saved.toggle()
                        if saved { session.report(L17Copy("已收藏", "Saved")) }
                    }
                }) {
                    L17Icon(name: saved ? "heart.fill" : "heart", color: saved ? CheinColor.destructive : CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("收藏", "Save").text(lang)))
                .cheinHaptic(.light, trigger: heartTick)
                L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) {
                    session.present(.menu(L17Menu(id: "tpl-more", title: nil, items: [
                        L17MenuItem(id: "tpl-share", title: L17Copy("分享玩法", "Share game")),
                        L17MenuItem(id: "tpl-link", title: L17Copy("复制链接", "Copy link")),
                        L17MenuItem(id: "tpl-report", title: L17Copy("举报", "Report"), destructive: true)
                    ])))
                }
            }
        }
        .padding(.horizontal, L17Metric.tight)
    }

    @ViewBuilder
    private var ownBanner: some View {
        if session.pageState == "off-shelf" {
            HStack {
                L17Text(L17Copy("已下架", "Unlisted"), style: .caption, weight: .bold, color: CheinColor.warning)
                L17Text(L17Copy("模板广场里看不到它", "The template plaza does not show it"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                Button(action: relist) {
                    L17Text(L17Copy("重新上架", "Relist"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                        .padding(.horizontal, L17Metric.stack)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L17PressStyle())
            }
            .padding(L17Metric.inset)
        } else if session.pageState == "rejected" {
            HStack {
                L17Text(L17Copy("未通过", "Didn't pass"), style: .caption, weight: .bold, color: CheinColor.destructive)
                L17Text(L17Copy("修改后可重新提交", "Edit it, then submit again"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                Button(action: { session.go(CheinLink.to("template-editor")) }) {
                    L17Text(L17Copy("去修改", "Edit it"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                        .padding(.horizontal, L17Metric.stack)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L17PressStyle())
            }
            .padding(L17Metric.inset)
        } else if mine {
            HStack {
                L17Text(L17Copy("已上架", "Listed"), style: .caption, weight: .bold, color: CheinColor.success)
                L17Text(L17Copy("\(game.uses) 次采用 · 96 次浏览", "\(game.uses) uses · 96 views"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                Button(action: { session.go(CheinLink.to("my-projects")) }) {
                    L17Text(L17Copy("我的模板", "My templates"), style: .caption, weight: .semibold)
                        .padding(.horizontal, L17Metric.stack)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L17PressStyle())
            }
            .padding(L17Metric.inset)
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            section("book.closed", L17Copy("简介", "Intro"))
            L17Text(detail.description, style: .subhead, color: CheinColor.textSecondary)
                .lineLimit(descOpen ? nil : 4)
            if descLong {
                Button(action: { descOpen.toggle() }) {
                    L17Text(descOpen ? L17Copy("收起", "Collapse") : L17Copy("更多", "More"), style: .footnote, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(L17PressStyle())
            }
            if session.pageState == "rejected" {
                L17Banner(symbol: "exclamationmark.triangle", text: L17Copy("审核反馈：封面图包含第三方商标，请替换后重新提交", "Review note: the cover includes a third-party logo. Replace it and submit again"), tone: CheinColor.destructive)
            }
            HStack {
                stat(L17Copy("\(game.uses)", "\(game.uses)"), L17Copy("采用次数", "Times adopted"))
                stat(L17Copy(detail.rating, detail.rating), L17Copy("评分", "Rating"))
                stat(L17Copy("\(game.minutes) 分钟", "\(game.minutes) min"), L17Copy("预计时长", "Estimated duration"))
            }
            section("list.number", L17Copy("规则", "Rules"))
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                ForEach(Array(detail.rules.enumerated()), id: \.offset) { index, rule in
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        L17Text(L17Copy("\(index + 1)", "\(index + 1)"), style: .caption, weight: .semibold, alignment: .center)
                            .frame(width: L17Metric.block, height: L17Metric.block)
                            .background(CheinColor.secondaryFill, in: Circle())
                        L17Text(rule, style: .subhead, color: CheinColor.textSecondary)
                    }
                }
            }
            .padding(L17Metric.stack)
            .frame(maxHeight: rulesOpen ? nil : CheinSpace.rowHeight * 2, alignment: .top)
            .clipped()
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .mask {
                if rulesOpen {
                    Rectangle()
                } else {
                    LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom)
                }
            }
            Button(action: { rulesOpen.toggle() }) {
                L17Text(rulesOpen ? L17Copy("收起", "Collapse") : L17Copy("更多", "More"), style: .footnote, weight: .semibold)
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(L17PressStyle())
            section("magnifyingglass", L17Copy("怎么验证", "How to verify"))
            VStack(spacing: 0) {
                kv(L17Copy("核验方式", "Check"), detail.methodName)
                if let question = detail.question { kv(L17Copy("节点题面", "Prompt"), question) }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            HStack(spacing: L17Metric.tight) {
                metaChip(L17Copy("难度 \(game.difficulty.zh)", "Difficulty \(game.difficulty.en)"))
                metaChip(game.people)
            }
            section("building.2", L17Copy("分类与适用场景", "Categories and use cases"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.inset) {
                    ForEach(Array(detail.scenes.enumerated()), id: \.offset) { index, scene in
                        Button(action: { session.go(CheinLink.to("template-shelf")) }) {
                            VStack(spacing: L17Metric.tight) {
                                L17Icon(name: detail.sceneIcons[index])
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(CheinColor.surface, in: Circle())
                                L17Text(scene, style: .caption, alignment: .center)
                            }
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L17PressStyle())
                    }
                }
            }
            section("flashlight.on", L17Copy("所需物料", "Supplies needed"))
            HStack {
                ForEach(Array(detail.materials.enumerated()), id: \.offset) { _, item in
                    L17Text(item, style: .caption)
                        .padding(.horizontal, L17Metric.stack)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.surface, in: Capsule())
                }
            }
            section("photo", L17Copy("包含内容", "What's included"))
            Button(action: { session.present(.viewer(game.title.zh)) }) {
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    L17Mark(symbol: game.symbol).frame(height: L17Metric.hero).frame(maxWidth: .infinity)
                    HStack {
                        L17Text(game.title, style: .body, weight: .semibold)
                        Spacer()
                        L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
                    }
                }
                .padding(L17Metric.stack)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L17PressStyle())
            section("lightbulb", L17Copy("创作者说", "Creator's note"))
            HStack(alignment: .top, spacing: L17Metric.stack) {
                L17Mark(symbol: game.symbol).frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    L17Text(publisher, style: .subhead, weight: .semibold)
                    L17Text(detail.story, style: .footnote, color: CheinColor.textSecondary)
                }
            }
            .padding(L17Metric.stack)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            section("star", L17Copy("评价", "Reviews"))
            Button(action: { session.present(.reviews(game.id)) }) {
                HStack {
                    L17Text(L17Copy(detail.rating, detail.rating), style: .title2, weight: .bold)
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Stars(rating: Double(detail.rating) ?? 0, size: .caption)
                        L17Text(L17Copy("\(detail.comments) 条来自真实玩家", "\(detail.comments) from players who went"), style: .caption, color: CheinColor.textTertiary)
                    }
                    Spacer()
                    L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
                }
                .padding(L17Metric.stack)
                .frame(minHeight: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            }
            .buttonStyle(L17PressStyle())
        }
        .padding(.horizontal, L17Metric.inset)
    }

    private var versionChips: [CheinCopy] {
        [
            L17Copy("v1.3", "v1.3"),
            L17Copy("更新于 12月1日", "Updated Dec 1"),
            L17Copy("2 次修订", "2 revisions"),
            L17Copy("基于官方模板", "Based on an official template")
        ]
    }

    private var capabilities: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            capRow(L17Copy("方式", "Method")) {
                metaChip(detail.methodName)
                Button(action: { session.present(.preview(game.id)) }) {
                    HStack(spacing: L17Metric.tight) {
                        L17Text(L17Copy("节点预览", "Stop preview"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                        L17Icon(name: "chevron.right", style: .caption, color: CheinColor.primaryText)
                    }
                    .padding(.horizontal, L17Metric.stack)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .foregroundStyle(CheinColor.primaryText)
                }
                .buttonStyle(L17PressStyle())
            }
            capRow(L17Copy("来源", "Source")) {
                metaChip(publisher)
            }
            HStack(alignment: .top, spacing: L17Metric.stack) {
                L17Text(L17Copy("版本", "Version"), style: .footnote, color: CheinColor.textTertiary)
                    .frame(width: CheinHit.minimum, alignment: .leading)
                    .padding(.top, L17Metric.stack)
                L17Flow {
                    ForEach(Array(versionChips.enumerated()), id: \.offset) { _, chip in
                        metaChip(chip)
                    }
                }
                .frame(maxHeight: capsOpen ? nil : CheinHit.minimum, alignment: .top)
                .clipped()
                Button(action: { capsOpen.toggle() }) {
                    L17Text(capsOpen ? L17Copy("收起", "Collapse") : L17Copy("展开", "Expand"), style: .footnote, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .padding(L17Metric.inset)
    }

    private func capRow<Chips: View>(_ label: CheinCopy, @ViewBuilder chips: () -> Chips) -> some View {
        HStack(alignment: .top, spacing: L17Metric.stack) {
            L17Text(label, style: .footnote, color: CheinColor.textTertiary)
                .frame(width: CheinHit.minimum, alignment: .leading)
                .padding(.top, L17Metric.stack)
            L17Flow { chips() }
        }
    }

    private var descLong: Bool {
        detail.description.zh.count > 70 || detail.description.en.count > 70
    }

    private func metaChip(_ copy: CheinCopy) -> some View {
        L17Text(copy, style: .caption)
            .padding(.horizontal, L17Metric.stack)
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.surface, in: Capsule())
    }

    private func shareLine(_ title: CheinCopy) -> String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(title.text(lang))"
    }

    private var notice: some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(L17Copy("这是玩法模板，不能直接开团", "This is a game mode template and can't start a group directly"), style: .body, weight: .semibold)
            L17Text(mine
                    ? L17Copy("这是你的玩法模板，可以继续编辑；玩家要在活动发布后才能玩到。", "This is your game template. You can keep editing it. Players only reach it after an event is published.")
                    : L17Copy("「应用」会把这个玩法复制成你自己的玩法模板；玩家要在活动发布后才能玩到。", "Use copies this game into your own template. Players only reach it after an event is published."),
                    style: .footnote, color: CheinColor.textSecondary)
        }
        .padding(L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, L17Metric.inset)
    }

    private func section(_ symbol: String, _ title: CheinCopy) -> some View {
        HStack(spacing: L17Metric.tight) {
            L17Icon(name: symbol, style: .body)
            L17Text(title, style: .title3, weight: .bold)
        }
    }

    private func stat(_ value: CheinCopy, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(value, style: .title3, weight: .bold)
            L17Text(label, style: .caption, color: CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(L17Metric.stack)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func kv(_ key: CheinCopy, _ value: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L17Text(key, style: .subhead, color: CheinColor.textTertiary)
            Spacer()
            L17Text(value, style: .subhead, weight: .semibold, alignment: .trailing)
        }
        .padding(L17Metric.stack)
        .frame(minHeight: CheinHit.minimum)
    }

    private func report() {
        if signedOut { session.go(CheinLink.to("login")); return }
        session.ask(L17Dialog(
            title: L17Copy("举报内容", "Report this"),
            message: L17Copy("确认举报这条内容？举报后将提交平台审核。", "Report this? It goes to the platform for review."),
            confirmTitle: L17Copy("举报", "Report"),
            cancelTitle: L17Copy("取消", "Cancel"),
            destructive: true,
            confirmID: "tpl-report-go"
        ))
    }

    private func relist() {
        session.ask(L17Dialog(
            title: L17Copy("重新上架这个模板？", "Relist this template?"),
            message: L17Copy("上架后其他人可以在模板广场看到并应用它。", "Once listed, other people can see it on the template plaza and use it."),
            confirmTitle: L17Copy("上架", "List"),
            cancelTitle: L17Copy("取消", "Cancel"),
            confirmID: "tpl-relist-go"
        ))
    }

    private func handleMenu() {
        switch session.menuPick {
        case "tpl-edit": session.go(CheinLink.to("template-editor"))
        case "tpl-copy":
            session.ask(L17Dialog(
                title: L17Copy("复制为新模板？", "Copy as a new template?"),
                message: L17Copy("会生成一份新的草稿，原模板保持不变。", "This makes a new draft. The original template stays as it is."),
                confirmTitle: L17Copy("复制", "Copy"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "tpl-copy-go"
            ))
        case "tpl-relist": relist()
        case "tpl-unlist":
            session.ask(L17Dialog(
                title: L17Copy("下架这个模板？", "Unlist this template?"),
                message: L17Copy("下架后模板广场里看不到它，已经应用的副本不受影响。", "The plaza will hide it. Copies already in use stay as they are."),
                confirmTitle: L17Copy("下架", "Unpublish"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "tpl-unlist-go"
            ))
        case "tpl-share":
            let brand = lang == .en ? "Chein" : "城瘾"
            session.present(.share("\(brand) · \(game.title.text(lang))"))
        case "tpl-link": session.report(L17Copy("链接已复制", "Link copied"))
        case "tpl-report": report()
        case "tpl-delete":
            session.ask(L17Dialog(
                title: L17Copy("删除这个模板？", "Delete this template?"),
                message: L17Copy("删除后不能恢复，已经应用的副本不受影响。", "This cannot be undone. Copies already in use stay as they are."),
                confirmTitle: L17Copy("删除", "Delete"),
                cancelTitle: L17Copy("取消", "Cancel"),
                destructive: true,
                confirmID: "tpl-delete-go"
            ))
        default: break
        }
    }

    private func handleDialog() {
        switch session.dialogPick {
        case "tpl-report-go": session.present(.report)
        case "tpl-relist-go":
            session.pageState = "mine"
            session.report(L17Copy("已重新上架", "Listed again"))
        case "tpl-unlist-go":
            session.pageState = "off-shelf"
            session.report(L17Copy("已下架", "Unlisted"))
        case "tpl-copy-go": session.go(CheinLink.to("template-editor"))
        case "tpl-delete-go": session.report(L17Copy("已返回上一页", "Went back"))
        default: break
        }
    }
}

struct L17PreviewSheet: View {
    let gameID: String
    @Binding var session: L17Session
    @State private var answer = ""
    @State private var choice: String?
    @Environment(\.cheinLang) private var lang

    private var detail: L17GameDetail { L17Data.detail(of: L17Data.game(gameID)) }
    private var ready: Bool { choice != nil || !answer.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            L17SheetHeader(
                title: L17Copy("节点交互预览", "Stop interaction preview"),
                isComplete: detail.method == 0 ? nil : ready,
                missing: detail.method == 0 ? nil : L17Copy("请先作答再完成预览", "Answer before finishing the preview"),
                onConfirm: detail.method == 0 ? nil : finish
            ) { session.dismissSheet() }
            if detail.method == 0 {
                L17Text(L17Copy("该玩法验证方式为「\(detail.methodName.zh)」，请报名参与活动后体验。", "This game checks by “\(detail.methodName.en)”. Join an event to try it."), style: .body, color: CheinColor.textSecondary)
                CheinButton(L17Copy("知道了", "Got it").text(lang), kind: .secondary) { session.dismissSheet() }
            } else if detail.method == 3, let question = detail.question {
                L17Text(question, style: .title3, weight: .semibold)
                ForEach(Array(detail.options.enumerated()), id: \.offset) { index, option in
                    let key = ["A", "B", "C", "D"][index]
                    Button(action: { choice = key }) {
                        L17Text(L17Copy("\(key).\(option.zh)", "\(key).\(option.en)"), style: .body, weight: choice == key ? .bold : .regular)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, L17Metric.inset)
                            .background(choice == key ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                            .foregroundStyle(choice == key ? CheinColor.primaryText : CheinColor.textPrimary)
                    }
                    .buttonStyle(L17PressStyle())
                }
                commit
            } else {
                if let question = detail.question { L17Text(question, style: .title3, weight: .semibold) }
                CheinField(L17Copy("输入预览答案", "Preview answer").text(lang), text: $answer)
                commit
            }
        }
        .padding(L17Metric.inset)
    }

    private var commit: some View {
        L17Commit(title: L17Copy("完成预览", "Finish preview"), isComplete: ready, missing: L17Copy("请先作答再完成预览", "Answer before finishing the preview"), action: finish)
    }

    private func finish() {
        guard ready else {
            session.report(L17Copy("请先作答再完成预览", "Answer before finishing the preview"))
            return
        }
        session.dismissSheet()
        session.report(L17Copy("预览完成", "Preview complete"))
    }
}

struct L17ReportSheet: View {
    @Binding var session: L17Session
    @State private var reason: String?
    @Environment(\.cheinLang) private var lang

    private var reasons: [CheinCopy] {
        [
            L17Copy("色情低俗", "Sexual or vulgar"),
            L17Copy("违法违规", "Illegal"),
            L17Copy("侵犯版权或抄袭", "Copyright or copying"),
            L17Copy("虚假宣传", "Misleading claims"),
            L17Copy("引人不适", "Disturbing"),
            L17Copy("其他", "Something else")
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("选择举报原因", "Choose a report reason"), isComplete: reason != nil, missing: L17Copy("请选择举报原因", "Choose a report reason"), onConfirm: submit) {
                session.dismissSheet()
            }
            ForEach(reasons, id: \.zh) { item in
                Button(action: { reason = item.zh }) {
                    L17Text(item, style: .body, weight: reason == item.zh ? .bold : .regular, color: reason == item.zh ? CheinColor.primaryText : CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, L17Metric.inset)
                        .background(reason == item.zh ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L17PressStyle())
            }
            L17Commit(title: L17Copy("提交举报", "Submit report"), isComplete: reason != nil, missing: L17Copy("请选择举报原因", "Choose a report reason"), action: submit)
        }
        .padding(L17Metric.inset)
    }

    private func submit() {
        guard reason != nil else {
            session.report(L17Copy("请选择举报原因", "Choose a report reason"))
            return
        }
        session.dismissSheet()
        session.report(L17Copy("已提交举报", "Report submitted"))
    }
}

struct L17ViewerSheet: View {
    let caption: String
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy(" ", " "), onClose: { session.dismissSheet() })
            L17Mark(symbol: "photo").frame(height: L17Metric.poster).frame(maxWidth: .infinity)
            L17Text(L17Copy(caption, caption), style: .body, alignment: .center)
            CheinButton(L17Copy("保存图片", "Save image").text(lang), kind: .secondary) {
                session.report(L17Copy("已保存到相册", "Saved to Photos"))
            }
        }
        .padding(L17Metric.inset)
    }
}

struct L17ReviewsSheet: View {
    let gameID: String
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var detail: L17GameDetail { L17Data.detail(of: L17Data.game(gameID)) }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("评价 · \(detail.rating)", "Reviews · \(detail.rating)"), onClose: { session.dismissSheet() })
            HStack {
                L17Stars(rating: Double(detail.rating) ?? 0, size: .subhead)
                L17Text(L17Copy("\(detail.comments) 条来自真实玩家", "\(detail.comments) from players who went"), style: .footnote, color: CheinColor.textTertiary)
            }
            review(L17Copy("阿柚", "Ayou"), L17Copy("店员接暗号的时候自己先笑场了，整桌人都很放松。", "The staff laughed before they finished the code word, and the whole table relaxed."))
            review(L17Copy("城市漫步者", "City walker"), L17Copy("「\(L17Data.game(gameID).title.zh)」十几分钟就能玩完，适合等餐时来一局。", "“\(L17Data.game(gameID).title.en)” takes a few minutes, which is right while you wait for food."))
            review(L17Copy("小鹿", "Xiaolu"), L17Copy("规则一看就懂，下次带朋友再来。", "The rules are obvious. Next time I will bring friends."))
            CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary) { session.dismissSheet() }
        }
        .padding(L17Metric.inset)
    }

    private func review(_ name: CheinCopy, _ text: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(name, style: .body, weight: .semibold)
            L17Text(text, style: .subhead, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(L17Metric.stack)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L17TopicPreview: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @ObservedObject private var reading = L17Reading.shared
    @State private var index = 0

    private var theme: L17Theme { L17Data.previewTheme }
    private var chapters: [L17Chapter] { L17Data.slicedChapters(nodeBudget: min(theme.games, 6)) }
    private var stops: [L17Node] { chapters.flatMap(\.nodes) }

    var body: some View {
        Group {
            switch session.pageState {
            case "loading":
                L17Skeleton(rows: 3).padding(L17Metric.inset)
            case "error":
                L17EmptyState(symbol: "exclamationmark.triangle", title: L17Copy("主题模板加载失败", "Theme templates failed to load"), actionTitle: L17Copy("重试", "Try again")) { session.pageState = "normal" }
            case "missing-param":
                L17BrokenLink { session.report(L17Copy("已返回上一页", "Went back")) }
            default:
                content
            }
        }
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, reading.size)
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .top) {
                    L17Mark(symbol: theme.symbol)
                        .frame(maxWidth: .infinity)
                        .frame(height: L17Metric.poster)
                        .modifier(L17KenBurns())
                        .clipped()
                    LinearGradient(colors: [.clear, CheinColor.ground], startPoint: .center, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: L17Metric.stack) {
                        HStack { CheinBackButton {}; Spacer() }
                        L17Text(L17Copy("上海 · \(theme.kind.zh) · \(chapters.count) 章", "Shanghai · \(theme.kind.en) · \(chapters.count) chapters"), style: .caption, color: CheinColor.textSecondary)
                        L17ChapterDeck(chapters: chapters, index: $index)
                    }
                    .padding(L17Metric.inset)
                    VStack(alignment: .leading, spacing: L17Metric.stack) {
                        Spacer()
                        L17Text(L17Copy("主题模板 · 可直接套用", "Theme template · ready to use"), style: .caption, weight: .semibold)
                            .padding(.horizontal, L17Metric.stack)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                        L17Text(theme.title, style: .title1, weight: .bold)
                        L17Text(theme.subtitle, style: .body, color: CheinColor.textSecondary)
                        HStack(spacing: L17Metric.stack) {
                            CheinButton(L17Copy("查看详情", "View details").text(lang), kind: .secondary) { session.go(CheinLink.to("topic-template-detail")) }
                            CheinButton(L17Copy("用这个模板", "Use this template").text(lang)) { session.go(CheinLink.to("publish-topic")) }
                        }
                    }
                    .padding(L17Metric.inset)
                }
                .frame(minHeight: L17Metric.poster)
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    ForEach(checks, id: \.zh) { item in
                        HStack(alignment: .top, spacing: L17Metric.tight) {
                            L17Icon(name: "checkmark", color: CheinColor.success)
                            L17Text(item, style: .body)
                        }
                    }
                    L17Text(intro, style: .body, color: CheinColor.textSecondary).lineLimit(4)
                    ForEach(chapters) { chapter in
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(chapter.title, style: .body, weight: .semibold)
                            L17Text(chapter.story, style: .footnote, color: CheinColor.textSecondary).lineLimit(2)
                        }
                    }
                }
                .padding(L17Metric.inset)
                .padding(.bottom, L17Metric.section)
            }
        }
        .animation(CheinMotion.push, value: index)
    }

    private var checks: [CheinCopy] {
        let nodes = stops.count
        let durZH = L17Minutes.zh(theme.minutes)
        let durEN = L17Minutes.en(theme.minutes)
        if theme.productType == 1 {
            return [
                L17Copy("\(chapters.count) 章节 · \(nodes) 节点", "\(chapters.count) chapters · \(nodes) stops"),
                L17Copy("约 \(durZH)", "About \(durEN)"),
                L17Copy("勋章「年轮收藏家」", "Badge “Tree Ring Collector”")
            ]
        }
        if stops.count <= 1 {
            return [L17Copy("1 个玩法", "1 game"), L17Copy("约 \(durZH)", "About \(durEN)")]
        }
        let heads = chapters.map { chapter -> CheinCopy in
            let zh = chapter.title.zh.split(separator: " ").first.map(String.init) ?? chapter.title.zh
            let en = chapter.title.en.split(separator: "·").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? chapter.title.en
            return L17Copy(zh, en)
        }
        let each = max(1, theme.minutes / max(stops.count, 1))
        return [
            L17Copy(heads.map(\.zh).joined(separator: " / "), heads.map(\.en).joined(separator: " / ")),
            L17Copy("\(stops.count) 个小玩法", "\(stops.count) small games"),
            L17Copy("首局约 \(L17Minutes.zh(each))", "First round about \(L17Minutes.en(each))")
        ]
    }

    private var intro: CheinCopy {
        L17Copy(
            "\(theme.subtitle.zh)。跟着线索走完 \(chapters.count) 章，每一站都有一个小玩法等你完成；走到最后，就能拼出这座城市藏起来的答案。",
            "\(theme.subtitle.en). Follow the clues through \(chapters.count) chapters. Each stop has a small game waiting, and the last one spells out the answer the city hid."
        )
    }
}

struct L17TopicTemplateDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @ObservedObject private var reading = L17Reading.shared
    @State private var tab = 0
    @State private var open = false

    private var theme: L17Theme { L17Data.previewTheme }
    private var chapters: [L17Chapter] { L17Data.slicedChapters(nodeBudget: min(theme.games, 6)) }
    private var stops: [L17Node] { chapters.flatMap(\.nodes) }

    var body: some View {
        Group {
            switch session.pageState {
            case "loading":
                VStack { L17PlainBack(title: L17Copy("主题模板", "Theme templates")); L17Skeleton(rows: 4) }
            case "error":
                VStack {
                    L17PlainBack(title: L17Copy("主题模板", "Theme templates"))
                    L17LoadBack(
                        title: L17Copy("主题模板没能打开", "Couldn't open the theme template"),
                        detail: L17Copy("网络异常，主题模板加载失败。", "Network error. The theme template failed to load."),
                        retry: { session.pageState = "normal" },
                        back: { session.report(L17Copy("已返回上一页", "Went back")) }
                    )
                }
            case "missing-param":
                VStack { L17PlainBack(title: L17Copy("主题模板", "Theme templates")); L17BrokenLink { session.report(L17Copy("已返回上一页", "Went back")) } }
            default:
                content
            }
        }
        .onChange(of: session.menuTick) { _, _ in
            switch session.menuPick {
            case "td-share":
                let brand = lang == .en ? "Chein" : "城瘾"
                session.present(.share("\(brand) · \(theme.title.text(lang))"))
            case "td-link": session.report(L17Copy("链接已复制", "Link copied"))
            case "td-report":
                session.ask(L17Dialog(
                    title: L17Copy("举报内容", "Report this"),
                    message: L17Copy("确认举报这条内容？举报后将提交平台审核。", "Report this? It goes to the platform for review."),
                    confirmTitle: L17Copy("举报", "Report"),
                    cancelTitle: L17Copy("取消", "Cancel"),
                    destructive: true,
                    confirmID: "td-reported"
                ))
            default: break
            }
        }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "td-reported" { session.report(L17Copy("已提交举报", "Report submitted")) }
        }
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, reading.size)
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                HStack {
                    CheinBackButton {}
                    Spacer()
                    L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) {
                        session.present(.menu(L17Menu(id: "td-more", title: nil, items: [
                            L17MenuItem(id: "td-share", title: L17Copy("分享主题模板", "Share theme template")),
                            L17MenuItem(id: "td-link", title: L17Copy("复制链接", "Copy link")),
                            L17MenuItem(id: "td-report", title: L17Copy("举报", "Report"), destructive: true)
                        ])))
                    }
                }
                HStack(alignment: .top, spacing: L17Metric.inset) {
                    Button(action: { session.present(.viewer(theme.title.zh)) }) {
                        L17Mark(symbol: theme.symbol).frame(width: L17Metric.cover, height: L17Metric.cover)
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("查看封面 \(theme.title.zh) 的封面", "View cover. Cover of \(theme.title.en)").text(lang)))
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(theme.title, style: .title3, weight: .bold)
                        Button(action: { session.go(CheinLink.to("template-shelf")) }) {
                            L17Text(theme.author, style: .subhead, color: CheinColor.textSecondary).frame(minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(L17PressStyle())
                        if theme.official {
                            L17Text(L17Copy("官方", "Official"), style: .caption, weight: .bold, color: CheinColor.primaryText)
                                .padding(.horizontal, L17Metric.tight)
                                .padding(.vertical, L17Metric.tight)
                                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                        }
                    }
                }
                HStack {
                    CheinButton(L17Copy("用这个模板", "Use this template").text(lang)) { session.go(CheinLink.to("publish-topic")) }
                    L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享主题模板", "Share theme template"), haptic: .medium) {
                        let brand = lang == .en ? "Chein" : "城瘾"
                        session.present(.share("\(brand) · \(theme.title.text(lang))"))
                    }
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
                }
                L17Tabs(titles: [L17Copy("详情", "Details"), L17Copy("能力", "Capabilities")], selection: $tab)
                if tab == 0 { details } else { capabilities }
            }
            .padding(L17Metric.inset)
            .padding(.bottom, L17Metric.section)
        }
    }

    private var opening: CheinCopy {
        L17Copy(
            "\(theme.subtitle.zh)。这是一份可以整包复制的主题模板：\(chapters.count) 章剧情、\(stops.count) 个节点，每个节点挂一个现成的小玩法。复制后你可以换掉任何一站的地点和玩法，剧情会跟着你的路线重新串起来。\n第一章从一扇老门开始——门牌上刻着建成的年份，那是整条线索的第一个数字。",
            "A theme template you can copy whole: \(chapters.count) chapters of story and \(stops.count) stops, each with a ready-made mini game. After copying, swap any stop's place or game, and the story re-threads itself along your route.\nChapter one starts at an old door — the year carved on its plaque is the first number of the whole trail."
        )
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack(spacing: L17Metric.tight) {
                L17Icon(name: "book.closed")
                L17Text(L17Copy("剧情", "Story"), style: .title3, weight: .bold)
            }
            L17Text(opening, style: .subhead, color: CheinColor.textSecondary).lineLimit(open ? nil : 4)
            Button(action: { open.toggle() }) {
                L17Text(open ? L17Copy("收起", "Collapse") : L17Copy("展开", "Expand"), style: .footnote, weight: .semibold)
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(L17PressStyle())
            ForEach(Array(chapters.enumerated()), id: \.offset) { index, chapter in
                HStack(alignment: .top, spacing: L17Metric.stack) {
                    L17Text(L17Copy("\(index + 1)", "\(index + 1)"), style: .caption, weight: .bold, alignment: .center)
                        .frame(width: L17Metric.block, height: L17Metric.block)
                        .background(CheinColor.secondaryFill, in: Circle())
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(chapter.title, style: .body, weight: .bold)
                        L17Text(chapter.story, style: .caption, color: CheinColor.textTertiary)
                    }
                }
                .padding(L17Metric.stack)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            }
            if theme.productType == 1 {
                HStack {
                    stat("\(chapters.count)", L17Copy("章节", "Chapters"))
                    stat("\(stops.count)", L17Copy("节点", "Stops"))
                    stat(fmt(theme.minutes), L17Copy("总时长", "Total time"))
                }
            }
            HStack { L17Icon(name: "mappin.and.ellipse"); L17Text(L17Copy("节点", "Stops"), style: .title3, weight: .bold) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.stack) {
                    ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                        Button(action: { session.present(.viewer("\(stop.name.zh) · \(stop.game.zh)")) }) {
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Mark(symbol: stop.symbol).frame(width: L17Metric.hero, height: L17Metric.hero)
                                L17Text(stop.name, style: .subhead, weight: .semibold)
                                L17Text(teaser(index), style: .caption, color: CheinColor.textTertiary)
                            }
                            .frame(width: L17Metric.hero)
                        }
                        .buttonStyle(L17PressStyle())
                        .accessibilityLabel(Text(L17Copy("查看大图", "View image").text(lang)))
                    }
                }
            }
            HStack(spacing: L17Metric.tight) {
                L17Icon(name: "star", color: CheinColor.warning)
                L17Text(L17Copy("通关勋章", "Finish badge"), style: .title3, weight: .bold)
            }
            Button(action: { session.go(CheinLink.to("badges")) }) {
                HStack(alignment: .top, spacing: L17Metric.stack) {
                    L17Icon(name: "star", color: CheinColor.warning)
                        .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(L17Copy("年轮收藏家", "Tree Ring Collector"), style: .subhead, weight: .semibold)
                        L17Text(L17Copy("走完全部节点时点亮", "Lights up when you finish every stop"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(L17Metric.stack)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            }
            .buttonStyle(L17PressStyle())
        }
    }

    private var capabilities: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: L17Metric.stack) {
                stat(theme.kind.text(lang), L17Copy("模式", "Mode"))
                if theme.productType != 1 { stat(L17Copy("可以跨天", "Can span days").text(lang), L17Copy("时间", "Time")) }
                stat("\(chapters.count)", L17Copy("章节", "Chapters"))
                stat("\(stops.count)", L17Copy("站点", "Stops"))
                stat("\(Set(stops.map(\.game.zh)).count)", L17Copy("玩法", "Games"))
                stat(fmt(theme.minutes), L17Copy("总时长", "Total time"))
            }
            ForEach(Array(chapters.enumerated()), id: \.offset) { index, chapter in
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    HStack(spacing: L17Metric.tight) {
                        L17Text(L17Copy("\(index + 1)", "\(index + 1)"), style: .caption, weight: .bold, alignment: .center)
                            .frame(width: L17Metric.block, height: L17Metric.block)
                            .background(CheinColor.secondaryFill, in: Circle())
                        L17Text(chapter.title, style: .body, weight: .bold)
                    }
                    ForEach(Array(chapter.nodes.enumerated()), id: \.element.id) { _, stop in
                        let number = (stops.firstIndex { $0.id == stop.id } ?? 0) + 1
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            HStack(alignment: .top, spacing: L17Metric.stack) {
                                L17Text(L17Copy("\(number)", "\(number)"), style: .caption, weight: .bold, color: CheinColor.primaryText, alignment: .center)
                                    .frame(width: L17Metric.block, height: L17Metric.block)
                                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                                VStack(alignment: .leading, spacing: L17Metric.tight) {
                                    L17Text(stop.name, style: .body, weight: .bold)
                                    Button(action: { session.go(CheinLink.to("template-detail")) }) {
                                        HStack(spacing: L17Metric.tight) {
                                            L17Icon(name: stop.symbol, style: .caption)
                                            L17Text(stop.game, style: .footnote, weight: .semibold)
                                            L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
                                        }
                                        .padding(.horizontal, L17Metric.stack)
                                        .frame(minHeight: CheinHit.minimum)
                                        .background(CheinColor.secondaryFill, in: Capsule())
                                    }
                                    .buttonStyle(L17PressStyle())
                                    L17Text(teaser(number - 1), style: .footnote, color: CheinColor.textTertiary)
                                    HStack(spacing: L17Metric.tight) {
                                        L17Icon(name: "clock", style: .caption, color: CheinColor.textTertiary)
                                        L17Text(L17Copy("约 \(stop.minutes) 分钟", "About \(stop.minutes) min"), style: .caption, color: CheinColor.textTertiary)
                                    }
                                }
                            }
                        }
                        .padding(L17Metric.stack)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    }
                }
            }
            L17Text(L17Copy("采用条件", "Adoption criteria"), style: .title3, weight: .bold)
            VStack(spacing: 0) {
                kv(L17Copy("地点", "Place"), L17Copy("需要到现场 · \(stops.count) 个地点", "On site · \(stops.count) places"))
                kv(L17Copy("运营资料", "Running it"), L17Copy("需预约 · 主持约 20 分钟", "Booking required · about 20 minutes to host"))
                kv(L17Copy("验证", "Check"), L17Copy("待补充", "Still to add"))
                kv(L17Copy("端侧", "Device"), L17Copy("待核实", "Still to confirm"))
                kv(L17Copy("语言", "Language"), L17Copy("简体中文", "Simplified Chinese"))
                kv(L17Copy("许可", "License"), L17Copy("许可信息未提供", "License not provided"))
                kv(L17Copy("版本", "Version"), L17Copy("第 3 版", "Edition 3"))
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        }
    }

    private func stat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(L17Copy(value, value), style: .title3, weight: .bold)
            L17Text(label, style: .caption, color: CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(L17Metric.stack)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func kv(_ key: CheinCopy, _ value: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L17Text(key, style: .subhead, color: CheinColor.textTertiary)
            Spacer(minLength: L17Metric.stack)
            L17Text(value, style: .subhead, weight: .semibold, alignment: .trailing)
        }
        .padding(L17Metric.stack)
        .frame(minHeight: CheinHit.minimum)
    }

    private func teaser(_ index: Int) -> CheinCopy {
        let teasers = [
            L17Copy("门牌上刻着建成的年份，先找到它", "The year is carved on the doorplate. Find it first"),
            L17Copy("向店员问出那句只说一次的话", "Ask the staff for the line they only say once"),
            L17Copy("钟声曾经传到这里，听一听", "The bell once reached here. Listen"),
            L17Copy("把散落的碎片拼成街区地图", "Piece the scraps into a block map"),
            L17Copy("对上暗号，换一张线索卡", "Match the code word and take a clue card"),
            L17Copy("在老机位复刻一张照片", "Recreate a photo from the old spot")
        ]
        return teasers[index % teasers.count]
    }

    private func fmt(_ minutes: Int) -> String {
        if minutes < 60 { return lang == .en ? "\(minutes) min" : "\(minutes) 分钟" }
        let hours = minutes / 60
        let rest = minutes % 60
        if lang == .en { return rest == 0 ? "\(hours) hr" : "\(hours) hr \(rest) min" }
        return rest == 0 ? "\(hours) 小时" : "\(hours) 小时\(rest) 分"
    }
}

struct L17TemplateShelf: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @ObservedObject private var reading = L17Reading.shared
    @State private var feat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.inset) {
                HStack { CheinBackButton {}; Spacer() }
                HStack(spacing: L17Metric.stack) {
                    shelfTabs
                    Button(action: { session.go(CheinLink.to("search")) }) {
                        HStack(spacing: L17Metric.tight) {
                            L17Icon(name: "magnifyingglass", style: .caption, color: CheinColor.textSecondary)
                            L17Text(L17Copy("搜索主题与玩法", "Search themes and games"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .padding(.horizontal, L17Metric.stack)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(CheinColor.surface, in: Capsule())
                    }
                    .buttonStyle(L17PressStyle())
                }
                switch session.pageState {
                case "loading":
                    L17Skeleton()
                case "error":
                    L17ErrorState(
                        title: session.shelfTab == 0 ? L17Copy("主题加载失败", "Couldn't load themes") : L17Copy("玩法加载失败", "Couldn't load games"),
                        detail: L17Copy("网络开小差了，请稍后重试", "The network blinked. Try again in a moment"),
                        retry: L17Copy("重新加载", "Try again")
                    ) { session.pageState = "normal" }
                case "empty":
                    L17EmptyState(
                        symbol: "sparkles",
                        title: session.shelfTab == 0 ? L17Copy("还没有主题", "No themes yet") : L17Copy("还没有玩法", "No game modes yet"),
                        detail: L17Copy("上新后会出现在这里，也可以自己发布一个", "New ones show up here, or you can publish your own"),
                        actionTitle: L17Copy("去发布", "Post")
                    ) { session.go(CheinLink.to("publish")) }
                default:
                    if session.shelfTab == 0 { topicPane } else { gamePane }
                }
            }
            .padding(L17Metric.inset)
            .padding(.bottom, L17Metric.section)
        }
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, reading.size)
    }

    private var shelfTabs: some View {
        HStack(spacing: L17Metric.tight) {
            shelfTab(0, "map", L17Copy("主题", "Themes"))
            shelfTab(1, "gamecontroller", L17Copy("玩法", "Games"))
        }
        .padding(L17Metric.tight)
        .background(CheinColor.secondaryFill, in: Capsule())
    }

    private func shelfTab(_ value: Int, _ symbol: String, _ title: CheinCopy) -> some View {
        let on = session.shelfTab == value
        return Button(action: { session.shelfTab = value }) {
            HStack(spacing: L17Metric.tight) {
                L17Icon(name: symbol, style: .subhead, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
                L17Text(title, style: .subhead, weight: .semibold, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
            }
            .padding(.horizontal, L17Metric.stack)
            .frame(minHeight: CheinHit.minimum)
            .background(on ? CheinColor.primaryFill : CheinColor.ground.opacity(0.01), in: Capsule())
        }
        .buttonStyle(L17PressStyle())
    }

    private var featuredTopics: [L17Theme] {
        ["异常事务局：不存在的坐标", "风味巡游", "末日广播：最后一座中继站", "上海像一部旧电影", "时间污染：被删除的今天", "城市藏宝猎人", "高温末日逃生"].compactMap { key in
            L17Data.themes.first { $0.key == key }
        }
    }

    private var topicPane: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            if session.topicFilter == "all" {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: L17Metric.stack) {
                            ForEach(Array(featuredTopics.enumerated()), id: \.element.id) { index, theme in
                                Button(action: { session.go(CheinLink.to("topic-preview")) }) {
                                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                                        L17Mark(symbol: theme.symbol).frame(width: L17Metric.poster, height: L17Metric.hero)
                                        L17Text(theme.kind, style: .caption, weight: .semibold, color: kindTint(theme))
                                        L17Text(theme.title, style: .title3, weight: .bold)
                                        L17Text(topicMeta(theme), style: .caption, color: CheinColor.textTertiary)
                                    }
                                    .padding(L17Metric.stack)
                                    .frame(width: L17Metric.poster, alignment: .leading)
                                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                                }
                                .buttonStyle(L17PressStyle())
                                .id(index)
                                .background {
                                    GeometryReader { geo in
                                        Color.clear.preference(key: L17FeatOffset.self, value: [index: geo.frame(in: .named("feat")).minX])
                                    }
                                }
                            }
                        }
                    }
                    .coordinateSpace(name: "feat")
                    .onPreferenceChange(L17FeatOffset.self) { offsets in
                        guard let nearest = offsets.min(by: { abs($0.value) < abs($1.value) })?.key, nearest != feat else { return }
                        feat = nearest
                    }
                    HStack(spacing: L17Metric.tight) {
                        ForEach(featuredTopics.indices, id: \.self) { index in
                            Button(action: {
                                feat = index
                                proxy.scrollTo(index, anchor: .center)
                            }) {
                                Capsule()
                                    .fill(index == feat ? CheinColor.textPrimary : CheinColor.secondaryFill)
                                    .frame(width: index == feat ? 16 : 6, height: 6)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .buttonStyle(L17PressStyle())
                            .accessibilityLabel(Text(featuredTopics[index].title.text(lang)))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            tagRow(L17ShelfCatalog.topicRow, selected: session.topicFilter) { session.topicFilter = $0 }
            if session.topicFilter == "all" {
                topicHome
            } else {
                filteredTopics
            }
        }
    }

    private var topicHome: some View {
        VStack(alignment: .leading, spacing: L17Metric.section) {
            Button(action: { session.topicFilter = "solo" }) {
                HStack {
                    L17Text(L17Copy("全部主题", "All themes"), style: .title3, weight: .bold)
                    Spacer()
                    L17Icon(name: "chevron.right", color: CheinColor.textSecondary)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
            themeColumns(L17Data.themes)
            shelfBlock(L17Copy("两小时内玩完", "Finish within two hours"), key: "t2h", items: L17Data.themes.filter { $0.minutes <= 120 })
            shelfBlock(L17Copy("科幻异常", "Strange science"), key: "scifi", items: themes(for: "scifi"))
            shelfBlock(L17Copy("城市记忆", "City memory"), key: "nostalgia", items: themes(for: "nostalgia"))
            shelfBlock(L17Copy("一个人也能玩", "Fine on your own"), key: "solo", items: themes(for: "solo"))
        }
    }

    private var filteredTopics: some View {
        let items = themes(for: session.topicFilter)
        let tag = L17ShelfCatalog.topic(session.topicFilter)
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack(spacing: L17Metric.stack) {
                L17Icon(name: tag.symbol, style: .title3)
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    L17Text(tag.title, style: .title3, weight: .bold)
                    L17Text(L17Copy("\(items.count) 个主题", "\(items.count) themes"), style: .caption, color: CheinColor.textTertiary)
                }
            }
            ForEach(items) { theme in
                Button(action: { session.go(CheinLink.to("topic-preview")) }) {
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        L17Mark(symbol: theme.symbol).frame(width: L17Metric.row, height: L17Metric.row)
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(L17Copy("\(theme.kind.zh) · \(topicMeta(theme).zh)", "\(theme.kind.en) · \(topicMeta(theme).en)"), style: .caption, color: kindTint(theme))
                            L17Text(theme.title, style: .body, weight: .bold)
                            L17Text(theme.subtitle, style: .footnote, color: CheinColor.textSecondary)
                            L17Text(L17Copy("\(theme.subtitle.zh)。整包复制后可以替换任意一站的地点与玩法，剧情会跟着你的路线重新串起来。", "\(theme.subtitle.en). Copy it whole, then swap any stop’s place or game. The story re-threads itself along your route."), style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(L17Metric.stack)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L17PressStyle())
            }
        }
    }

    private func themeColumns(_ items: [L17Theme]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: L17Metric.stack) {
                ForEach(Array(stride(from: 0, to: items.count, by: 3)), id: \.self) { start in
                    VStack(alignment: .leading, spacing: L17Metric.stack) {
                        ForEach(items[start..<min(start + 3, items.count)]) { theme in
                            Button(action: { session.go(CheinLink.to("topic-preview")) }) {
                                HStack(spacing: L17Metric.stack) {
                                    L17Mark(symbol: theme.symbol).frame(width: L17Metric.row, height: L17Metric.row)
                                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                                        L17Text(theme.title, style: .subhead, weight: .semibold)
                                        L17Text(theme.subtitle, style: .caption, color: CheinColor.textTertiary)
                                        HStack(spacing: L17Metric.tight) {
                                            L17Text(theme.kind, style: .caption, weight: .semibold, color: kindTint(theme))
                                            L17Text(topicMeta(theme), style: .caption, color: CheinColor.textSecondary)
                                        }
                                    }
                                }
                                .frame(width: L17Metric.poster, alignment: .leading)
                                .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L17PressStyle())
                        }
                    }
                }
            }
        }
    }

    private func shelfBlock(_ title: CheinCopy, key: String, items: [L17Theme]) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            Button(action: { session.topicFilter = key }) {
                HStack {
                    L17Text(title, style: .title3, weight: .bold)
                    Spacer()
                    L17Icon(name: "chevron.right", color: CheinColor.textSecondary)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.stack) {
                    ForEach(Array(items.prefix(8))) { theme in
                        Button(action: { session.go(CheinLink.to("topic-preview")) }) {
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Mark(symbol: theme.symbol).frame(width: L17Metric.hero, height: L17Metric.cover)
                                L17Text(theme.title, style: .subhead, weight: .semibold)
                                L17Text(topicMeta(theme), style: .caption, color: CheinColor.textTertiary)
                            }
                            .frame(width: L17Metric.hero, alignment: .leading)
                        }
                        .buttonStyle(L17PressStyle())
                    }
                }
            }
        }
    }

    private var gamePane: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            if session.gameFilter == "all" {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: L17Metric.stack) {
                        ForEach(featuredGames, id: \.game.id) { item in
                            featuredGame(item)
                        }
                    }
                }
            }
            tagRow(L17ShelfCatalog.gameRow, selected: session.gameFilter) { session.gameFilter = $0 }
            if session.gameFilter == "all" {
                ForEach(L17ShelfCatalog.groups, id: \.0) { group in
                    let items = L17Data.shelfGames.filter { $0.group == group.0 }
                    gameSection(group.1, key: group.0, items: items, tint: group.2)
                }
            } else {
                let items = games(for: session.gameFilter)
                let tag = L17ShelfCatalog.game(session.gameFilter)
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    HStack(spacing: L17Metric.stack) {
                        L17Icon(name: tag.symbol, style: .title3)
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(tag.title, style: .title3, weight: .bold)
                            L17Text(L17Copy("\(items.count) 个玩法", "\(items.count) games"), style: .caption, color: CheinColor.textTertiary)
                        }
                    }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: L17Metric.stack) {
                        ForEach(items) { game in
                            Button(action: { session.go(CheinLink.to("template-detail")) }) {
                                VStack(alignment: .leading, spacing: L17Metric.tight) {
                                    L17Mark(symbol: game.symbol).frame(maxWidth: .infinity).frame(height: L17Metric.row)
                                    L17Text(game.title, style: .subhead, weight: .semibold)
                                    L17Text(game.short, style: .caption, color: CheinColor.textSecondary)
                                }
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                                .padding(L17Metric.stack)
                                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                            }
                            .buttonStyle(L17PressStyle())
                        }
                    }
                }
            }
        }
    }

    private func featuredGame(_ item: (game: L17Game, rest: CheinCopy, tint: Color)) -> some View {
        let lead = item.game.lead ?? item.game.short
        let leadText = lang == .en ? lead.en : lead.zh
        let restText = (lang == .en ? " " : "") + (lang == .en ? item.rest.en : item.rest.zh)
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17Text(groupName(item.game.group), style: .caption, weight: .semibold, color: item.tint)
            (Text(leadText).font(.chein(.title3)).foregroundStyle(CheinColor.textPrimary)
                + Text(restText).font(.chein(.title3)).foregroundStyle(CheinColor.textTertiary))
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 0) {
                Button(action: { session.go(CheinLink.to("template-detail")) }) {
                    L17Mark(symbol: item.game.symbol).frame(maxWidth: .infinity).frame(height: L17Metric.hero)
                }
                .buttonStyle(L17PressStyle())
                HStack(spacing: L17Metric.stack) {
                    L17Mark(symbol: item.game.symbol).frame(width: CheinHit.minimum, height: CheinHit.minimum).clipShape(Circle())
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(item.game.title, style: .subhead, weight: .semibold)
                        L17Text(item.game.short, style: .caption, color: CheinColor.textTertiary)
                    }
                    Spacer(minLength: 0)
                    Button(action: { session.go(CheinLink.to("template-editor")) }) {
                        L17Text(L17Copy("使用", "Use"), style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                            .padding(.horizontal, L17Metric.stack)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(L17PressStyle())
                }
                .padding(L17Metric.stack)
            }
            .frame(width: L17Metric.poster, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .frame(width: L17Metric.poster, alignment: .leading)
    }

    private func gameSection(_ title: CheinCopy, key: String, items: [L17Game], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            Button(action: { session.gameFilter = key }) {
                HStack {
                    Circle().fill(tint).frame(width: L17Metric.tight, height: L17Metric.tight)
                    L17Text(title, style: .title3, weight: .bold)
                    Spacer()
                    L17Icon(name: "chevron.right", color: CheinColor.textSecondary)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: L17Metric.stack) {
                    ForEach(Array(stride(from: 0, to: items.count, by: 3)), id: \.self) { start in
                        VStack(alignment: .leading, spacing: L17Metric.stack) {
                            ForEach(items[start..<min(start + 3, items.count)]) { game in
                                Button(action: { session.go(CheinLink.to("template-detail")) }) {
                                    HStack(spacing: L17Metric.stack) {
                                        L17Mark(symbol: game.symbol).frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight).clipShape(Circle())
                                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                                            L17Text(game.title, style: .subhead, weight: .semibold)
                                            L17Text(game.short, style: .caption, color: CheinColor.textSecondary)
                                        }
                                    }
                                    .frame(width: L17Metric.poster, alignment: .leading)
                                    .frame(minHeight: CheinHit.minimum)
                                }
                                .buttonStyle(L17PressStyle())
                            }
                        }
                    }
                }
            }
        }
    }

    private var featuredGames: [(game: L17Game, rest: CheinCopy, tint: Color)] {
        let specs: [(String, CheinCopy, Color)] = [
            ("一桌任务宾果", L17Copy("等餐时抽三张卡，同桌一起完成。", "Draw three cards while you wait, and finish them as a table."), CheinColor.surface),
            ("分支故事接力", L17Copy("2–4 人接力，故事走向由你们决定。", "Two to four people take turns. You decide where the story goes."), CheinColor.surface),
            ("招牌菜限时盲猜", L17Copy("看三条线索，抢先说出店里的招牌菜。", "Three clues. Be first to name the house dish."), CheinColor.surface),
            ("闭眼味觉师", L17Copy("从四个选项里猜出杯里是什么。", "Pick the cup from four choices."), CheinColor.surface),
            ("城市取景任务", L17Copy("按主题找画面，一张照片就过关。", "Find the frame. One photo clears it."), CheinColor.surface),
            ("小队竞速点亮", L17Copy("和队友分头出发，抢先点亮目标点。", "Split up and light the target first."), CheinColor.surface),
            ("拍下这一刻", L17Copy("一张照片，完成今天的城市任务。", "One photo finishes today’s city task."), CheinColor.surface),
            ("咖啡风味人格", L17Copy("两道选择题，抽一张专属风味卡。", "Two choices, then a flavor card that’s yours."), CheinColor.surface)
        ]
        return specs.compactMap { title, rest, _ in
            guard let game = L17Data.shelfGames.first(where: { $0.title.zh == title }) else { return nil }
            return (game, rest, groupTint(game.group))
        }
    }

    private func tagRow(_ tags: [L17ShelfTag], selected: String, pick: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L17Metric.tight) {
                shelfChip(L17Copy("全部", "All"), symbol: nil, on: selected == "all") { pick("all") }
                ForEach(tags) { tag in
                    shelfChip(tag.title, symbol: tag.symbol, on: selected == tag.key) { pick(tag.key) }
                }
                shelfChip(L17Copy("全部分类", "All categories"), symbol: nil, on: false) { session.present(.allTags) }
            }
        }
    }

    private func shelfChip(_ title: CheinCopy, symbol: String?, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: L17Metric.tight) {
                if let symbol {
                    L17Icon(name: symbol, style: .caption, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
                }
                L17Text(title, style: .footnote, weight: .semibold, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
            }
            .padding(.horizontal, L17Metric.inset)
            .frame(minHeight: CheinHit.minimum)
            .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L17PressStyle())
    }

    private func kindTint(_ theme: L17Theme) -> Color {
        theme.productType == 1 ? CheinColor.textSecondary : CheinColor.success
    }

    private func themes(for key: String) -> [L17Theme] {
        switch key {
        case "t1h": return L17Data.themes.filter { $0.minutes <= 60 }
        case "t2h": return L17Data.themes.filter { $0.minutes > 60 && $0.minutes <= 120 }
        case "halfday": return L17Data.themes.filter { $0.minutes > 120 }
        case "solo": return L17Data.themes.filter { $0.key != "生活不掉线" }
        case "multiday": return L17Data.themes.filter { L17ShelfCatalog.freeKeys.contains($0.key) }
        default:
            let names = L17ShelfCatalog.topic(key).names
            return L17Data.themes.filter { names.contains($0.key) }
        }
    }

    private func games(for key: String) -> [L17Game] {
        if key == "shop" || key == "team" || key == "city" {
            return L17Data.shelfGames.filter { $0.group == key }
        }
        let names = L17ShelfCatalog.game(key).names
        return L17Data.shelfGames.filter { names.contains($0.title.zh) }
    }

    private func topicMeta(_ theme: L17Theme) -> CheinCopy {
        var zh: [String] = []
        var en: [String] = []
        if theme.chapters > 1 {
            zh.append("\(theme.chapters) 章")
            en.append("\(theme.chapters) chapters")
        }
        zh.append("\(theme.games) 个玩法")
        en.append("\(theme.games) games")
        zh.append(L17Minutes.zh(theme.minutes))
        en.append(L17Minutes.en(theme.minutes))
        return L17Copy(zh.joined(separator: " · "), en.joined(separator: " · "))
    }

    private func groupName(_ key: String) -> CheinCopy {
        switch key {
        case "shop": return L17Copy("到店互动", "In the shop")
        case "team": return L17Copy("小队协作", "Squad")
        default: return L17Copy("城市探索", "City exploring")
        }
    }

    private func groupTint(_ key: String) -> Color {
        switch key {
        case "shop": return CheinColor.warning
        case "team": return CheinColor.accent
        default: return CheinColor.success
        }
    }
}

struct L17ShelfTag: Identifiable {
    let key: String
    var title: CheinCopy
    var symbol: String
    var names: [String]
    var id: String { key }
}

enum L17ShelfCatalog {
    static let freeKeys = ["风味巡游", "不惑之年", "预制人生", "高温末日逃生", "上海像一部旧电影"]
    static let groups: [(String, CheinCopy, Color)] = [
        ("shop", L17Copy("到店互动", "In the shop"), CheinColor.warning),
        ("team", L17Copy("小队协作", "Squad"), CheinColor.accent),
        ("city", L17Copy("城市探索", "City exploring"), CheinColor.success)
    ]

    static let topicTags: [L17ShelfTag] = [
        tag("explore", "城市探索", "City exploring", "building.2", ["风味巡游", "不惑之年", "预制人生", "上海像一部旧电影"]),
        tag("story", "剧情叙事", "Story", "book.closed", ["城市藏宝猎人", "异常事务局：不存在的坐标", "末日广播：最后一座中继站", "时间污染：被删除的今天"]),
        tag("survival", "生存逃脱", "Survival", "figure.run", ["末日广播：最后一座中继站", "高温末日逃生", "异常事务局：不存在的坐标"]),
        tag("puzzle", "解谜推理", "Riddles", "puzzlepiece", ["城市藏宝猎人", "异常事务局：不存在的坐标", "时间污染：被删除的今天"]),
        tag("life", "生活实用", "Everyday", "wrench.and.screwdriver", ["生活不掉线"]),
        tag("scifi", "科幻异常", "Strange science", "antenna.radiowaves.left.and.right", ["异常事务局：不存在的坐标", "末日广播：最后一座中继站", "时间污染：被删除的今天"]),
        tag("nostalgia", "怀旧人文", "City memory", "film", ["上海像一部旧电影", "城市藏宝猎人", "时间污染：被删除的今天"]),
        tag("calm", "治愈放松", "Unwind", "cup.and.saucer", ["不惑之年", "预制人生"]),
        tag("solo", "一个人", "Solo", "figure.walk", []),
        tag("date", "约会", "A date", "heart", ["上海像一部旧电影", "风味巡游", "今天认真约会"]),
        tag("newcomer", "初来上海", "New to Shanghai", "globe", ["风味巡游", "城市藏宝猎人", "上海像一部旧电影"]),
        tag("local", "本地居民", "Locals", "house", ["生活不掉线", "预制人生"]),
        tag("t1h", "一小时内", "Under an hour", "clock", []),
        tag("t2h", "两小时内", "Under two hours", "clock", []),
        tag("halfday", "半天", "Half a day", "sun.max", []),
        tag("multiday", "可以跨天", "Can span days", "calendar", [])
    ]

    static let topicRow: [L17ShelfTag] = ["explore", "story", "survival", "puzzle", "scifi", "nostalgia", "solo", "t2h"].map(topic)

    static let gameTags: [L17ShelfTag] = [
        game("promo", "营销引流", "Bring people in", "megaphone", ["今晚的暗号", "老板的秘密题", "收集这枚风味印章", "新品盲测局", "招牌菜限时盲猜", "咖啡风味人格"]),
        game("plugin", "插件玩法", "Add-on games", "puzzlepiece.extension", ["拍下这一刻", "集合点亮", "今日角色任务", "城市接力棒", "今日城市签", "午夜电台", "治愈音乐角"]),
        game("icebreak", "社交破冰", "Icebreakers", "person.2", ["一桌任务宾果", "分支故事接力", "便利店调酒师", "今日搭配任务"]),
        game("teambuild", "团建", "Team day", "person.3", ["小队能量接力", "小队竞速点亮", "一桌任务宾果", "分支故事接力"]),
        game("riddle", "解谜", "Riddles", "puzzlepiece", ["街角谜题", "今晚的暗号", "老板的秘密题", "细节观察挑战"]),
        game("quiz", "问答抢答", "Quiz", "questionmark.bubble", ["老板的秘密题", "招牌菜限时盲猜", "咖啡风味人格", "小队能量接力"]),
        game("blind", "盲猜盲测", "Blind test", "eye.slash", ["闭眼味觉师", "新品盲测局", "招牌菜限时盲猜"]),
        game("photo", "拍照打卡", "Photo check-in", "camera", ["拍下这一刻", "城市取景任务"]),
        game("relay", "接力", "Relay", "arrow.triangle.swap", ["城市接力棒", "分支故事接力", "小队能量接力"]),
        game("roleplay", "角色扮演", "Role play", "theatermasks", ["今日角色任务", "集合点亮"]),
        game("collect", "收集", "Collecting", "seal", ["收集这枚风味印章", "今日城市签"]),
        game("silent", "无声挑战", "Silent challenge", "speaker.slash", ["沉默点单"]),
        game("sport", "运动", "Movement", "figure.run", ["低碳行动", "小队竞速点亮"]),
        game("versus", "竞技对抗", "Head to head", "flag.checkered", ["小队竞速点亮", "小队能量接力", "招牌菜限时盲猜"]),
        game("taste", "味觉", "Taste", "mouth", ["闭眼味觉师", "便利店调酒师", "咖啡风味人格"]),
        game("music", "音乐", "Music", "music.note", ["治愈音乐角", "午夜电台"]),
        game("fashion", "时尚", "Style", "tshirt", ["今日搭配任务"]),
        game("cafe", "咖啡馆", "Cafés", "cup.and.saucer", ["咖啡风味人格", "闭眼味觉师", "治愈音乐角", "新品盲测局"]),
        game("dining", "餐饮", "Dining", "fork.knife", ["招牌菜限时盲猜", "一桌任务宾果", "沉默点单"]),
        game("bar", "酒吧", "Bars", "wineglass", ["闭眼味觉师", "午夜电台", "便利店调酒师"]),
        game("store", "便利店", "Corner stores", "bag", ["便利店调酒师", "沉默点单"]),
        game("street", "街头户外", "Out on the street", "figure.walk", ["街角谜题", "城市取景任务", "低碳行动", "城市接力棒", "小队竞速点亮"]),
        game("shop", "到店互动", "In the shop", "storefront", []),
        game("team", "小队协作", "Squad", "person.3", []),
        game("city", "城市探索", "City exploring", "building.2", [])
    ]

    static let gameRow: [L17ShelfTag] = ["promo", "plugin", "riddle", "sport", "versus", "icebreak", "taste", "cafe"].map { game($0) }

    static func topic(_ key: String) -> L17ShelfTag {
        topicTags.first { $0.key == key } ?? tag(key, key, key, "tag", [])
    }

    static func game(_ key: String) -> L17ShelfTag {
        gameTags.first { $0.key == key } ?? game(key, key, key, "tag", [])
    }

    private static func tag(_ key: String, _ zh: String, _ en: String, _ symbol: String, _ names: [String]) -> L17ShelfTag {
        L17ShelfTag(key: key, title: L17Copy(zh, en), symbol: symbol, names: names)
    }

    private static func game(_ key: String, _ zh: String, _ en: String, _ symbol: String, _ names: [String]) -> L17ShelfTag {
        L17ShelfTag(key: key, title: L17Copy(zh, en), symbol: symbol, names: names)
    }
}

struct L17AllTagsSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let topics = session.shelfTab == 0
        return ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17SheetHeader(title: L17Copy("全部分类", "All categories"), onClose: { session.dismissSheet() })
                if topics {
                    block(L17Copy("类型", "Type"), L17ShelfCatalog.topicTags.filter { ["explore", "story", "survival", "puzzle", "life"].contains($0.key) })
                    block(L17Copy("风格", "Style"), L17ShelfCatalog.topicTags.filter { ["scifi", "nostalgia", "calm"].contains($0.key) })
                    block(L17Copy("适合谁", "Who it's for"), L17ShelfCatalog.topicTags.filter { ["solo", "date", "newcomer", "local"].contains($0.key) })
                    block(L17Copy("时长", "Length"), L17ShelfCatalog.topicTags.filter { ["t1h", "t2h", "halfday", "multiday"].contains($0.key) })
                } else {
                    block(L17Copy("用途", "Use"), L17ShelfCatalog.gameTags.filter { ["promo", "plugin", "icebreak", "teambuild"].contains($0.key) })
                    block(L17Copy("玩法", "Games"), L17ShelfCatalog.gameTags.filter { ["riddle", "quiz", "blind", "photo", "relay", "roleplay", "collect", "silent"].contains($0.key) })
                    block(L17Copy("题材", "Subject"), L17ShelfCatalog.gameTags.filter { ["sport", "versus", "taste", "music", "fashion"].contains($0.key) })
                    block(L17Copy("适合的店", "Shops it fits"), L17ShelfCatalog.gameTags.filter { ["cafe", "dining", "bar", "store", "street"].contains($0.key) })
                    block(L17Copy("分区", "Section"), L17ShelfCatalog.gameTags.filter { ["shop", "team", "city"].contains($0.key) })
                }
                CheinButton(L17Copy("显示全部", "Show all").text(lang), kind: .secondary) {
                    if topics { session.topicFilter = "all" } else { session.gameFilter = "all" }
                    session.dismissSheet()
                }
            }
            .padding(L17Metric.inset)
        }
    }

    private func block(_ title: CheinCopy, _ tags: [L17ShelfTag]) -> some View {
        let selected = session.shelfTab == 0 ? session.topicFilter : session.gameFilter
        return VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(title, style: .footnote, color: CheinColor.textTertiary)
            L17Flow(spacing: L17Metric.tight) {
                ForEach(tags) { tag in
                    CheinChip(tag.title.text(lang), isOn: selected == tag.key) {
                        if session.shelfTab == 0 { session.topicFilter = tag.key } else { session.gameFilter = tag.key }
                        session.dismissSheet()
                    }
                }
            }
        }
    }
}

struct L17ChapterDeck: View {
    let chapters: [L17Chapter]
    @Binding var index: Int
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            ZStack {
                ForEach(Array(chapters.enumerated()), id: \.element.id) { offset, chapter in
                    let depth = (offset - index + max(chapters.count, 1)) % max(chapters.count, 1)
                    if depth < 3 {
                        deckCard(chapter)
                            .scaleEffect(depth == 0 ? 1 : (depth == 1 ? 0.92 : 0.84))
                            .offset(y: CGFloat(depth) * -14)
                            .opacity(depth == 0 ? 1 : 0.72)
                            .zIndex(Double(4 - depth))
                    }
                }
            }
            .frame(height: L17Metric.hero)
            .contentShape(Rectangle())
            .onTapGesture {
                guard !chapters.isEmpty else { return }
                index = (index + 1) % chapters.count
            }
            .accessibilityLabel(Text(L17Copy("章节卡，点按切换", "Chapter cards, tap to switch").text(lang)))
            .accessibilityAddTraits(.isButton)
            HStack(spacing: L17Metric.tight) {
                ForEach(chapters.indices, id: \.self) { dot in
                    Button(action: { index = dot }) {
                        Capsule()
                            .fill(dot == index ? CheinColor.textPrimary : CheinColor.secondaryFill)
                            .frame(width: dot == index ? 20 : 7, height: 7)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(split(chapters[dot].title).0.text(lang)))
                }
            }
        }
        .animation(CheinMotion.push, value: index)
    }

    private func deckCard(_ chapter: L17Chapter) -> some View {
        let parts = split(chapter.title)
        let mins = chapter.nodes.reduce(0) { $0 + $1.minutes }
        return VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(parts.0, style: .caption, weight: .semibold)
            L17Text(parts.1, style: .title3, weight: .bold)
            Spacer(minLength: L17Metric.stack)
            HStack {
                L17Text(L17Copy("约 \(mins) 分钟 · \(chapter.nodes.count) 个节点", "About \(mins) min · \(chapter.nodes.count) stops"), style: .caption, color: CheinColor.textSecondary)
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", style: .caption)
            }
        }
        .padding(L17Metric.inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .allowsHitTesting(false)
    }

    private func split(_ title: CheinCopy) -> (CheinCopy, CheinCopy) {
        func pair(_ text: String) -> (String, String) {
            let bits = text.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
            if bits.count >= 2 { return (bits[0], bits[1]) }
            return (text, text)
        }
        let zh = pair(title.zh)
        let en = pair(title.en)
        return (L17Copy(zh.0, en.0), L17Copy(zh.1, en.1))
    }
}

enum L17Minutes {
    static func zh(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) 分钟" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours) 小时" : "\(hours) 小时\(rest) 分"
    }

    static func en(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) min" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours) hr" : "\(hours) hr \(rest) min"
    }
}

@MainActor
final class L17Reading: ObservableObject {
    static let shared = L17Reading()
    @Published var step = 0

    var size: DynamicTypeSize {
        switch step {
        case 1: return .xLarge
        case 2: return .xxxLarge
        default: return .large
        }
    }
}

struct L17Stars: View {
    var rating: Double
    var size: CheinTextStyle = .caption

    var body: some View {
        let filled = Int(rating.rounded())
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { index in
                L17Icon(
                    name: index < filled ? "star.fill" : "star",
                    style: size,
                    color: index < filled ? CheinColor.warning : CheinColor.textTertiary
                )
            }
        }
        .accessibilityHidden(true)
    }
}

struct L17FeatOffset: PreferenceKey {
    static var defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

struct L17BrokenLink: View {
    let back: () -> Void

    var body: some View {
        L17EmptyState(
            symbol: "info.circle",
            title: L17Copy("链接已失效", "Link has expired"),
            detail: L17Copy("这条链接里没有模板编号，可能是转发时被截断了", "This link has no template number. It may have been cut off when it was forwarded."),
            actionTitle: L17Copy("返回", "Back"),
            primary: false,
            action: back
        )
    }
}

struct L17LoadBack: View {
    let title: CheinCopy
    let detail: CheinCopy
    let retry: () -> Void
    let back: () -> Void

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            L17ErrorState(title: title, detail: detail, action: retry)
            Button(action: back) {
                L17Text(L17Copy("返回", "Back"), style: .footnote, color: CheinColor.textSecondary)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
        }
    }
}

struct L17Flow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let rows = rows(width: width, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = rows(width: bounds.width, subviews: subviews)
        var y = bounds.minY
        var cursor = 0
        for row in rows {
            var x = bounds.minX
            for _ in 0..<row.count {
                let subview = subviews[cursor]
                let size = subview.sizeThatFits(.unspecified)
                subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
                x += size.width + spacing
                cursor += 1
            }
            y += row.height + spacing
        }
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [(count: Int, height: CGFloat)] {
        var rows: [(count: Int, height: CGFloat)] = []
        var count = 0
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let next = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
            if count > 0, next > width {
                rows.append((count, rowHeight))
                count = 1
                rowWidth = size.width
                rowHeight = size.height
            } else {
                count += 1
                rowWidth = next
                rowHeight = max(rowHeight, size.height)
            }
        }
        if count > 0 { rows.append((count, rowHeight)) }
        return rows
    }
}
