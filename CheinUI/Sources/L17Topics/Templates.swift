import SwiftUI
import CheinDesign

struct L17TemplateDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0
    @State private var descOpen = false
    @State private var rulesOpen = false
    @State private var capsOpen = false
    @State private var saved = false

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
                VStack { L17PlainBack(title: L17Copy("玩法", "Games")); L17ErrorState(title: L17Copy("玩法没能打开", "Couldn’t open gameplay"), detail: L17Copy("网络异常，玩法详情加载失败。", "Network error. The gameplay details failed to load.")) { session.pageState = "normal" } }
            case "missing-param":
                VStack { L17PlainBack(title: L17Copy("玩法", "Games")); L17EmptyState(symbol: "info.circle", title: L17Copy("链接已失效", "Link has expired")) }
            default:
                content
            }
        }
        .onChange(of: session.menuTick) { _, _ in handleMenu() }
        .onChange(of: session.dialogTick) { _, _ in handleDialog() }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                nav
                HStack(alignment: .top, spacing: L17Metric.inset) {
                    Button(action: { session.show(.viewer(game.title.zh)) }) {
                        L17Mark(symbol: game.symbol).frame(width: L17Metric.cover, height: L17Metric.cover)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(L17Copy("查看封面", "View cover").text(lang)))
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(game.title, style: .title3, weight: .bold)
                        Button(action: { session.go(mine ? "me" : "template-shelf") }) {
                            L17Text(publisher, style: .subhead, color: CheinColor.textSecondary)
                                .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(.plain)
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
                    L17Banner(symbol: "person", text: L17Copy("登录后可以应用和收藏玩法", "Log in to apply and save gameplay"), actionTitle: L17Copy("登录", "Log in")) { session.go("login") }
                        .padding(.horizontal, L17Metric.inset)
                }
                HStack(spacing: L17Metric.stack) {
                    CheinButton(mine ? L17Copy("继续编辑", "Continue editing").text(lang) : L17Copy("应用", "Use").text(lang)) {
                        if signedOut { session.go("login") } else { session.go("template-editor") }
                    }
                    L17ShareButton(title: game.title, label: L17Copy("分享玩法", "Share game"))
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
                    .buttonStyle(.plain)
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
                    session.show(.menu(L17Menu(id: "tpl-manage", title: game.title, items: [
                        L17MenuItem(id: "tpl-edit", title: L17Copy("继续编辑", "Continue editing")),
                        L17MenuItem(id: "tpl-copy", title: L17Copy("复制为新模板", "Copy as new template")),
                        L17MenuItem(id: session.pageState == "off-shelf" ? "tpl-relist" : "tpl-unlist", title: session.pageState == "off-shelf" ? L17Copy("重新上架", "Relist") : L17Copy("下架", "Unpublish")),
                        L17MenuItem(id: "tpl-share", title: L17Copy("分享玩法", "Share game")),
                        L17MenuItem(id: "tpl-delete", title: L17Copy("删除", "Delete"), destructive: true)
                    ])))
                }
            } else {
                L17IconButton(name: saved ? "heart.fill" : "heart", label: L17Copy("收藏", "Save")) {
                    if signedOut { session.go("login") }
                    else {
                        saved.toggle()
                        session.report(L17Copy("已收藏", "Saved"))
                    }
                }
                L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) {
                    session.show(.menu(L17Menu(id: "tpl-more", title: nil, items: [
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
                .buttonStyle(.plain)
            }
            .padding(L17Metric.inset)
        } else if session.pageState == "rejected" {
            HStack {
                L17Text(L17Copy("未通过", "Didn't pass"), style: .caption, weight: .bold, color: CheinColor.destructive)
                L17Text(L17Copy("修改后可重新提交", "Edit it, then submit again"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                Button(action: { session.go("template-editor") }) {
                    L17Text(L17Copy("去修改", "Edit it"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                        .padding(.horizontal, L17Metric.stack)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(L17Metric.inset)
        } else if mine {
            HStack {
                L17Text(L17Copy("已上架", "Listed"), style: .caption, weight: .bold, color: CheinColor.success)
                L17Text(L17Copy("\(game.uses) 次采用 · 96 次浏览", "\(game.uses) uses · 96 views"), style: .footnote, color: CheinColor.textSecondary)
                Spacer()
                Button(action: { session.go("my-projects") }) {
                    L17Text(L17Copy("我的模板", "My templates"), style: .caption, weight: .semibold)
                        .padding(.horizontal, L17Metric.stack)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(L17Metric.inset)
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            section("book.closed", L17Copy("简介", "Intro"))
            L17Text(detail.description, style: .subhead, color: CheinColor.textSecondary)
                .lineLimit(descOpen ? nil : 4)
            Button(action: { descOpen.toggle() }) {
                L17Text(descOpen ? L17Copy("收起", "Collapse") : L17Copy("更多", "More"), style: .footnote, weight: .semibold)
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(.plain)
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
                ForEach(Array((rulesOpen ? detail.rules : Array(detail.rules.prefix(3))).enumerated()), id: \.offset) { index, rule in
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        L17Text(L17Copy("\(index + 1)", "\(index + 1)"), style: .caption, weight: .semibold, alignment: .center)
                            .frame(width: L17Metric.block, height: L17Metric.block)
                            .background(CheinColor.secondaryFill, in: Circle())
                        L17Text(rule, style: .subhead, color: CheinColor.textSecondary)
                    }
                }
            }
            .padding(L17Metric.stack)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            Button(action: { rulesOpen.toggle() }) {
                L17Text(rulesOpen ? L17Copy("收起", "Collapse") : L17Copy("更多", "More"), style: .footnote, weight: .semibold)
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(.plain)
            section("checkmark.seal", L17Copy("怎么验证", "How to verify"))
            VStack(spacing: 0) {
                kv(L17Copy("核验方式", "Check"), detail.methodName)
                if let question = detail.question { kv(L17Copy("节点题面", "Prompt"), question) }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            HStack {
                CheinChip(L17Copy("难度 \(detail.method == 0 ? game.difficulty.zh : game.difficulty.zh)", "Difficulty \(game.difficulty.en)").text(lang), isOn: false) {}
                CheinChip(game.people.text(lang), isOn: false) {}
            }
            section("square.grid.2x2", L17Copy("分类与适用场景", "Categories and use cases"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.inset) {
                    ForEach(Array(detail.scenes.enumerated()), id: \.offset) { index, scene in
                        Button(action: { session.go("template-shelf") }) {
                            VStack(spacing: L17Metric.tight) {
                                L17Icon(name: detail.sceneIcons[index])
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(CheinColor.surface, in: Circle())
                                L17Text(scene, style: .caption, alignment: .center)
                            }
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            section("shippingbox", L17Copy("所需物料", "Supplies needed"))
            HStack {
                ForEach(Array(detail.materials.enumerated()), id: \.offset) { _, item in
                    L17Text(item, style: .caption)
                        .padding(.horizontal, L17Metric.stack)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.surface, in: Capsule())
                }
            }
            section("photo", L17Copy("包含内容", "What's included"))
            Button(action: { session.show(.viewer(game.title.zh)) }) {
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
            .buttonStyle(.plain)
            section("quote.bubble", L17Copy("创作者说", "Creator's note"))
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
            Button(action: { session.show(.reviews(game.id)) }) {
                HStack {
                    L17Text(L17Copy(detail.rating, detail.rating), style: .title2, weight: .bold)
                    VStack(alignment: .leading) {
                        L17Icon(name: "star.fill", color: CheinColor.warning)
                        L17Text(L17Copy("\(detail.comments) 条来自真实玩家", "\(detail.comments) from players who went"), style: .caption, color: CheinColor.textTertiary)
                    }
                    Spacer()
                    L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
                }
                .padding(L17Metric.stack)
                .frame(minHeight: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, L17Metric.inset)
    }

    private var capabilities: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            cap(L17Copy("方式", "Method"), [detail.methodName])
            Button(action: { session.show(.preview(game.id)) }) {
                HStack {
                    L17Text(L17Copy("节点预览", "Stop preview"), style: .footnote, weight: .semibold)
                    L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textSecondary)
                }
                .padding(.horizontal, L17Metric.stack)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: Capsule())
            }
            .buttonStyle(.plain)
            cap(L17Copy("来源", "Source"), [publisher])
            cap(L17Copy("版本", "Version"), capsOpen
                ? [L17Copy("v1.3", "v1.3"), L17Copy("更新于 12月1日", "Updated Dec 1"), L17Copy("2 次修订", "2 revisions"), L17Copy("基于官方模板", "Based on an official template")]
                : [L17Copy("v1.3", "v1.3"), L17Copy("更新于 12月1日", "Updated Dec 1"), L17Copy("2 次修订", "2 revisions")])
            Button(action: { capsOpen.toggle() }) {
                L17Text(capsOpen ? L17Copy("收起", "Collapse") : L17Copy("展开", "Expand"), style: .footnote, weight: .semibold)
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(.plain)
        }
        .padding(L17Metric.inset)
    }

    private func cap(_ label: CheinCopy, _ chips: [CheinCopy]) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(label, style: .footnote, color: CheinColor.textTertiary)
            HStack {
                ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                    L17Text(chip, style: .caption)
                        .padding(.horizontal, L17Metric.stack)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.surface, in: Capsule())
                }
            }
        }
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
        if signedOut { session.go("login"); return }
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
        case "tpl-edit": session.go("template-editor")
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
            session.show(.share("\(brand) · \(game.title.text(lang))"))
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
        case "tpl-report-go": session.show(.report)
        case "tpl-relist-go":
            session.pageState = "mine"
            session.report(L17Copy("已重新上架", "Listed again"))
        case "tpl-unlist-go":
            session.pageState = "off-shelf"
            session.report(L17Copy("已下架", "Unlisted"))
        case "tpl-copy-go": session.go("template-editor")
        case "tpl-delete-go": session.report(L17Copy("模板已删除", "Template deleted"))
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
                isComplete: detail.method == 0 ? true : ready,
                missing: L17Copy("请先作答再完成预览", "Answer before finishing the preview"),
                onConfirm: finish
            ) { session.presented = nil }
            if detail.method == 0 {
                L17Text(L17Copy("该玩法验证方式为「\(detail.methodName.zh)」，请报名参与活动后体验。", "This game checks by “\(detail.methodName.en)”. Join an event to try it."), style: .body, color: CheinColor.textSecondary)
                CheinButton(L17Copy("知道了", "Got it").text(lang), kind: .secondary) { session.presented = nil }
            } else if detail.method == 3, let question = detail.question {
                L17Text(question, style: .title3, weight: .semibold)
                ForEach(Array(detail.options.enumerated()), id: \.offset) { index, option in
                    let key = ["A", "B", "C", "D"][index]
                    Button(action: { choice = key }) {
                        L17Text(L17Copy("\(key). \(option.zh)", "\(key). \(option.en)"), style: .body, weight: choice == key ? .bold : .regular)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, L17Metric.inset)
                            .background(choice == key ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                            .foregroundStyle(choice == key ? CheinColor.primaryText : CheinColor.textPrimary)
                    }
                    .buttonStyle(.plain)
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
        session.presented = nil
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
                session.presented = nil
            }
            ForEach(reasons, id: \.zh) { item in
                Button(action: { reason = item.zh }) {
                    L17Text(item, style: .body, weight: reason == item.zh ? .bold : .regular, color: reason == item.zh ? CheinColor.primaryText : CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, L17Metric.inset)
                        .background(reason == item.zh ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(.plain)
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
        session.presented = nil
        session.report(L17Copy("已提交举报", "Report submitted"))
    }
}

struct L17ViewerSheet: View {
    let caption: String
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("查看大图", "View image"), onClose: { session.presented = nil })
            L17Mark(symbol: "photo").frame(height: L17Metric.poster).frame(maxWidth: .infinity)
            L17Text(L17Copy(caption, caption), style: .body, alignment: .center)
            CheinButton(L17Copy("保存图片", "Save image").text(lang)) {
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
            L17SheetHeader(title: L17Copy("评价 · \(detail.rating)", "Reviews · \(detail.rating)"), onClose: { session.presented = nil })
            L17Text(L17Copy("\(detail.comments) 条来自真实玩家", "\(detail.comments) from players who went"), style: .footnote, color: CheinColor.textTertiary)
            review(L17Copy("阿柚", "Ayou"), L17Copy("店员接暗号的时候自己先笑场了，整桌人都很放松。", "The staff laughed before they finished the code word, and the whole table relaxed."))
            review(L17Copy("城市漫步者", "City walker"), L17Copy("十几分钟就能玩完，适合等餐时来一局。", "It takes a few minutes, which is right while you wait for food."))
            review(L17Copy("小鹿", "Xiaolu"), L17Copy("规则一看就懂，下次带朋友再来。", "The rules are obvious. Next time I will bring friends."))
            CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary) { session.presented = nil }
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
    @State private var index = 0
    @State private var flipped = false

    private var theme: L17Theme { L17Data.previewTheme }
    private var cards: [CheinCopy] {
        let nodes = L17Data.slicedChapters(nodeBudget: min(theme.games, 6)).flatMap(\.nodes)
        return [theme.title] + nodes.map(\.game)
    }

    var body: some View {
        Group {
            switch session.pageState {
            case "loading":
                L17Skeleton(rows: 3).padding(L17Metric.inset)
            case "error":
                L17EmptyState(symbol: "exclamationmark.triangle", title: L17Copy("主题模板加载失败", "Theme templates failed to load"), actionTitle: L17Copy("重试", "Try again")) { session.pageState = "normal" }
            case "missing-param":
                L17EmptyState(symbol: "info.circle", title: L17Copy("链接已失效", "Link has expired"))
            default:
                content
            }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.inset) {
                HStack { CheinBackButton {}; Spacer() }.padding(.horizontal, L17Metric.tight)
                ZStack {
                    ForEach(cards.indices, id: \.self) { cardIndex in
                        card(cardIndex)
                            .opacity(visible(cardIndex) ? 1 : 0)
                            .offset(x: offset(cardIndex))
                            .zIndex(cardIndex == index ? 1.0 : 0.0)
                    }
                }
                .frame(height: L17Metric.poster)
                .gesture(DragGesture(minimumDistance: L17Metric.section).onEnded { value in
                    if value.translation.width < 0 { step(1) } else { step(-1) }
                })
                L17Text(L17Copy("左右滑动切换 · 点最前面那张翻面", "Swipe left or right to switch · Tap the front card to flip"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                L17Text(theme.title, style: .title1, weight: .bold)
                check(L17Copy("\(theme.chapters) 章 · \(min(theme.games, 6)) 节点", "\(theme.chapters) chapters · \(min(theme.games, 6)) stops"))
                check(L17Copy("约 \(fmt(theme.minutes))", "About \(fmt(theme.minutes))"))
                check(L17Copy("勋章「年轮收藏家」", "Badge “Tree Ring Collector”"))
                L17Text(L17Copy("\(theme.subtitle.zh)。跟着线索走完每一章，每一站都有一个小玩法等你完成。", "\(theme.subtitle.en). Follow the clues through every chapter. Each stop has a small game waiting."), style: .body, color: CheinColor.textSecondary)
                HStack(spacing: L17Metric.stack) {
                    CheinButton(L17Copy("查看详情", "View details").text(lang), kind: .secondary) { session.go("topic-template-detail") }
                    CheinButton(L17Copy("用这个模板", "Use this template").text(lang)) { session.go("publish-topic") }
                }
            }
            .padding(L17Metric.inset)
        }
        .animation(CheinMotion.pop, value: index)
        .animation(CheinMotion.pop, value: flipped)
    }

    private func card(_ cardIndex: Int) -> some View {
        Button(action: {
            if cardIndex == index { flipped.toggle() } else { index = cardIndex; flipped = false }
        }) {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                if cardIndex == index && flipped {
                    L17Text(cards[cardIndex], style: .title3, weight: .bold)
                    L17Text(L17Copy("翻到背面，看这一站要做什么。", "The back of the card says what this stop asks."), style: .footnote, color: CheinColor.textSecondary)
                } else {
                    L17Mark(symbol: theme.symbol).frame(maxWidth: .infinity).frame(height: L17Metric.hero)
                    L17Text(cards[cardIndex], style: .body, weight: .semibold)
                }
            }
            .padding(L17Metric.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(cards[cardIndex].text(lang)))
    }

    private func visible(_ cardIndex: Int) -> Bool { abs(cardIndex - index) < 3 }
    private func offset(_ cardIndex: Int) -> CGFloat { CGFloat(cardIndex - index) * L17Metric.block }
    private func step(_ delta: Int) {
        let next = (index + delta + cards.count) % cards.count
        index = next
        flipped = false
    }

    private func check(_ copy: CheinCopy) -> some View {
        HStack(spacing: L17Metric.tight) {
            L17Icon(name: "checkmark", color: CheinColor.success)
            L17Text(copy, style: .body)
        }
    }

    private func fmt(_ minutes: Int) -> String {
        if minutes < 60 { return lang == .en ? "\(minutes) min" : "\(minutes) 分钟" }
        let hours = minutes / 60
        let rest = minutes % 60
        if lang == .en { return rest == 0 ? "\(hours) hr" : "\(hours) hr \(rest) min" }
        return rest == 0 ? "\(hours) 小时" : "\(hours) 小时\(rest) 分"
    }
}

struct L17TopicTemplateDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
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
                VStack { L17PlainBack(title: L17Copy("主题模板", "Theme templates")); L17ErrorState(title: L17Copy("主题模板没能打开", "Couldn't open the theme template"), detail: L17Copy("网络异常，主题模板加载失败。", "Network error. The theme template failed to load.")) { session.pageState = "normal" } }
            case "missing-param":
                VStack { L17PlainBack(title: L17Copy("主题模板", "Theme templates")); L17EmptyState(symbol: "info.circle", title: L17Copy("链接已失效", "Link has expired")) }
            default:
                content
            }
        }
        .onChange(of: session.menuTick) { _, _ in
            switch session.menuPick {
            case "td-share":
                let brand = lang == .en ? "Chein" : "城瘾"
                session.show(.share("\(brand) · \(theme.title.text(lang))"))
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
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                HStack {
                    CheinBackButton {}
                    Spacer()
                    L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) {
                        session.show(.menu(L17Menu(id: "td-more", title: nil, items: [
                            L17MenuItem(id: "td-share", title: L17Copy("分享主题模板", "Share theme template")),
                            L17MenuItem(id: "td-link", title: L17Copy("复制链接", "Copy link")),
                            L17MenuItem(id: "td-report", title: L17Copy("举报", "Report"), destructive: true)
                        ])))
                    }
                }
                HStack(alignment: .top, spacing: L17Metric.inset) {
                    Button(action: { session.show(.viewer(theme.title.zh)) }) {
                        L17Mark(symbol: theme.symbol).frame(width: L17Metric.cover, height: L17Metric.cover)
                    }
                    .buttonStyle(.plain)
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(theme.title, style: .title3, weight: .bold)
                        Button(action: { session.go("template-shelf") }) {
                            L17Text(theme.author, style: .subhead, color: CheinColor.textSecondary).frame(minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        if theme.official {
                            L17Text(L17Copy("官方", "Official"), style: .caption, weight: .bold, color: CheinColor.primaryText)
                                .padding(.horizontal, L17Metric.tight)
                                .padding(.vertical, L17Metric.tight)
                                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                        }
                    }
                }
                HStack {
                    CheinButton(L17Copy("用这个模板", "Use this template").text(lang)) { session.go("publish-topic") }
                    L17ShareButton(title: theme.title, label: L17Copy("分享主题模板", "Share theme template"))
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
            HStack { L17Icon(name: "book.closed"); L17Text(L17Copy("剧情", "Story"), style: .title3, weight: .bold) }
            L17Text(opening, style: .subhead, color: CheinColor.textSecondary).lineLimit(open ? nil : 4)
            Button(action: { open.toggle() }) {
                L17Text(open ? L17Copy("收起", "Collapse") : L17Copy("展开", "Expand"), style: .footnote, weight: .semibold)
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(.plain)
            ForEach(Array(chapters.enumerated()), id: \.offset) { index, chapter in
                HStack(alignment: .top, spacing: L17Metric.stack) {
                    L17Text(L17Copy("\(index + 1)", "\(index + 1)"), style: .caption, weight: .bold, alignment: .center)
                        .frame(width: L17Metric.block, height: L17Metric.block)
                        .background(CheinColor.secondaryFill, in: Circle())
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(chapter.title, style: .body, weight: .semibold)
                        L17Text(chapter.story, style: .footnote, color: CheinColor.textSecondary)
                    }
                }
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
                    ForEach(stops) { stop in
                        Button(action: { session.show(.viewer(stop.name.zh)) }) {
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Mark(symbol: stop.symbol).frame(width: L17Metric.hero, height: L17Metric.hero)
                                L17Text(stop.name, style: .subhead, weight: .semibold)
                                L17Text(teaser(stop), style: .caption, color: CheinColor.textTertiary)
                            }
                            .frame(width: L17Metric.hero)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Button(action: { session.go("badges") }) {
                HStack {
                    L17Icon(name: "star", color: CheinColor.warning)
                    VStack(alignment: .leading) {
                        L17Text(L17Copy("年轮收藏家", "Tree Ring Collector"), style: .body, weight: .semibold)
                        L17Text(L17Copy("走完全部节点时点亮", "Lights up when you finish every node"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer()
                }
                .padding(L17Metric.stack)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            }
            .buttonStyle(.plain)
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
                    L17Text(L17Copy("\(index + 1) \(chapter.title.zh)", "\(index + 1) \(chapter.title.en)"), style: .body, weight: .bold)
                    ForEach(chapter.nodes) { stop in
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(stop.name, style: .body, weight: .semibold)
                            Button(action: { session.go("template-detail") }) {
                                HStack {
                                    L17Icon(name: stop.symbol, style: .caption)
                                    L17Text(stop.game, style: .footnote, weight: .semibold)
                                    L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
                                }
                                .padding(.horizontal, L17Metric.stack)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            L17Text(teaser(stop), style: .footnote, color: CheinColor.textSecondary)
                            L17Text(L17Copy("约 \(stop.minutes) 分钟", "About \(stop.minutes) min"), style: .caption, color: CheinColor.textTertiary)
                        }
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

    private func teaser(_ stop: L17Node) -> CheinCopy {
        let teasers = [
            L17Copy("门牌上刻着建成的年份，先找到它", "The year is carved on the doorplate. Find it first"),
            L17Copy("向店员问出那句只说一次的话", "Ask the staff for the line they only say once"),
            L17Copy("钟声曾经传到这里，听一听", "The bell once reached here. Listen"),
            L17Copy("把散落的碎片拼成街区地图", "Piece the scraps into a block map"),
            L17Copy("对上暗号，换一张线索卡", "Match the code word and take a clue card"),
            L17Copy("在老机位复刻一张照片", "Recreate a photo from the old spot")
        ]
        let index = abs(stop.id.hashValue) % teasers.count
        return teasers[index]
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
    @State private var tab = 0

    private var topicTags: [(String, CheinCopy)] {
        [("all", L17Copy("全部", "All")), ("explore", L17Copy("城市探索", "City exploring")), ("story", L17Copy("剧情叙事", "Story")), ("scifi", L17Copy("科幻异常", "Strange science")), ("solo", L17Copy("一个人", "Solo")), ("t2h", L17Copy("两小时内", "Under two hours"))]
    }
    private var gameTags: [(String, CheinCopy)] {
        [("all", L17Copy("全部", "All")), ("shop", L17Copy("到店互动", "In the shop")), ("team", L17Copy("小队协作", "Squad")), ("city", L17Copy("城市探索", "City exploring")), ("photo", L17Copy("拍照打卡", "Photo check-in"))]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.inset) {
                HStack { CheinBackButton {}; Spacer() }
                L17Tabs(titles: [L17Copy("主题", "Themes"), L17Copy("玩法", "Games")], selection: $tab)
                    .onChange(of: tab) { _, value in session.shelfTab = value }
                Button(action: { session.go("search") }) {
                    HStack {
                        L17Icon(name: "magnifyingglass", color: CheinColor.textSecondary)
                        L17Text(L17Copy("搜索主题与玩法", "Search themes and games"), style: .body, color: CheinColor.textSecondary)
                        Spacer()
                    }
                    .padding(.horizontal, L17Metric.inset)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .background(CheinColor.surface, in: Capsule())
                }
                .buttonStyle(.plain)
                switch session.pageState {
                case "loading":
                    L17Skeleton()
                case "error":
                    L17ErrorState(title: tab == 0 ? L17Copy("主题加载失败", "Couldn't load themes") : L17Copy("玩法加载失败", "Couldn't load games"), detail: L17Copy("网络开小差了，请稍后重试", "The network blinked. Try again in a moment")) { session.pageState = "normal" }
                case "empty":
                    L17EmptyState(symbol: "sparkles", title: tab == 0 ? L17Copy("还没有主题", "No themes yet") : L17Copy("还没有玩法", "No game modes yet"), detail: L17Copy("上新后会出现在这里，也可以自己发布一个", "New ones show up here, or you can publish your own"), actionTitle: L17Copy("去发布", "Post")) { session.go("publish") }
                default:
                    if tab == 0 { topics } else { games }
                }
            }
            .padding(L17Metric.inset)
            .padding(.bottom, L17Metric.section)
        }
    }

    private var topics: some View {
        let filter = session.topicFilter
        let items = filteredThemes(filter)
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.stack) {
                    ForEach(Array(L17Data.themes.prefix(7))) { theme in
                        Button(action: { session.go("topic-preview") }) {
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Mark(symbol: theme.symbol).frame(width: L17Metric.poster, height: L17Metric.hero)
                                L17Text(theme.kind, style: .caption, color: CheinColor.textSecondary)
                                L17Text(theme.title, style: .title3, weight: .bold)
                                L17Text(L17Copy("\(theme.chapters) 章 · \(theme.games) 个玩法 · \(theme.minutes) 分钟", "\(theme.chapters) chapters · \(theme.games) games · \(theme.minutes) min"), style: .caption, color: CheinColor.textTertiary)
                            }
                            .frame(width: L17Metric.poster, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            tagRow(topicTags, selected: filter) { session.topicFilter = $0 }
            Button(action: { session.show(.allTags) }) {
                L17Text(L17Copy("全部分类", "All categories"), style: .footnote, weight: .semibold)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            if filter == "all" {
                Button(action: { session.topicFilter = "solo" }) {
                    HStack {
                        L17Text(L17Copy("全部主题", "All themes"), style: .title3, weight: .bold)
                        Spacer()
                        L17Icon(name: "chevron.right", color: CheinColor.textSecondary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
            ForEach(items) { theme in
                Button(action: { session.go("topic-preview") }) {
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        L17Mark(symbol: theme.symbol).frame(width: L17Metric.cover, height: L17Metric.cover)
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(L17Copy("\(theme.kind.zh) · \(theme.chapters) 章", "\(theme.kind.en) · \(theme.chapters) chapters"), style: .caption, color: CheinColor.textTertiary)
                            L17Text(theme.title, style: .body, weight: .bold)
                            L17Text(theme.subtitle, style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var games: some View {
        let filter = session.gameFilter
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            tagRow(gameTags, selected: filter) { session.gameFilter = $0 }
            Button(action: { session.show(.allTags) }) {
                L17Text(L17Copy("全部分类", "All categories"), style: .footnote, weight: .semibold).frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            let pool = L17Data.shelfGames.filter { filter == "all" || $0.group == filter || (filter == "photo" && $0.symbol.contains("camera")) }
            ForEach(grouped(pool), id: \.0) { group, items in
                Button(action: { session.gameFilter = group }) {
                    HStack {
                        L17Text(groupName(group), style: .title3, weight: .bold)
                        Spacer()
                        L17Icon(name: "chevron.right", color: CheinColor.textSecondary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                ForEach(items) { game in
                    Button(action: { session.go("template-detail") }) {
                        HStack(spacing: L17Metric.stack) {
                            L17Mark(symbol: game.symbol).frame(width: L17Metric.row, height: L17Metric.row)
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Text(game.title, style: .body, weight: .semibold)
                                L17Text(game.short, style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer()
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func tagRow(_ tags: [(String, CheinCopy)], selected: String, pick: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L17Metric.tight) {
                ForEach(tags, id: \.0) { tag in
                    CheinChip(tag.1.text(lang), isOn: selected == tag.0) { pick(tag.0) }
                }
            }
        }
    }

    private func filteredThemes(_ key: String) -> [L17Theme] {
        switch key {
        case "explore": return L17Data.themes.filter { $0.productType == 2 && $0.key != "高温末日逃生" }
        case "story": return L17Data.themes.filter { ["城市藏宝猎人", "异常事务局：不存在的坐标", "末日广播：最后一座中继站", "时间污染：被删除的今天"].contains($0.key) }
        case "scifi": return L17Data.themes.filter { ["异常事务局：不存在的坐标", "末日广播：最后一座中继站", "时间污染：被删除的今天"].contains($0.key) }
        case "solo": return L17Data.themes.filter { $0.key != "生活不掉线" }
        case "t2h": return L17Data.themes.filter { $0.minutes <= 120 }
        default: return L17Data.themes
        }
    }

    private func grouped(_ games: [L17Game]) -> [(String, [L17Game])] {
        let keys = ["shop", "team", "city"]
        return keys.compactMap { key in
            let items = games.filter { $0.group == key }
            return items.isEmpty ? nil : (key, items)
        }
    }

    private func groupName(_ key: String) -> CheinCopy {
        switch key {
        case "shop": return L17Copy("到店互动", "In the shop")
        case "team": return L17Copy("小队协作", "Squad")
        default: return L17Copy("城市探索", "City exploring")
        }
    }
}

struct L17AllTagsSheet: View {
    @Binding var session: L17Session

    var body: some View {
        let topics = session.shelfTab == 0
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("全部分类", "All categories"), onClose: { session.presented = nil })
            if topics {
                group(L17Copy("类型", "Type"), [("explore", L17Copy("城市探索", "City exploring")), ("story", L17Copy("剧情叙事", "Story")), ("life", L17Copy("生活实用", "Everyday"))])
                group(L17Copy("适合谁", "Who it's for"), [("solo", L17Copy("一个人", "Solo")), ("date", L17Copy("约会", "A date"))])
                group(L17Copy("时长", "Length"), [("t2h", L17Copy("两小时内", "Under two hours")), ("halfday", L17Copy("半天", "Half a day"))])
            } else {
                group(L17Copy("分区", "Section"), [("shop", L17Copy("到店互动", "In the shop")), ("team", L17Copy("小队协作", "Squad")), ("city", L17Copy("城市探索", "City exploring"))])
                group(L17Copy("玩法", "Games"), [("photo", L17Copy("拍照打卡", "Photo check-in")), ("riddle", L17Copy("解谜", "Riddles"))])
            }
            CheinButton(L17Copy("显示全部", "Show all").text(lang), kind: .secondary) {
                if topics { session.topicFilter = "all" } else { session.gameFilter = "all" }
                session.presented = nil
            }
        }
        .padding(L17Metric.inset)
    }

    @Environment(\.cheinLang) private var lang

    private func group(_ title: CheinCopy, _ tags: [(String, CheinCopy)]) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(title, style: .footnote, color: CheinColor.textTertiary)
            HStack {
                ForEach(tags, id: \.0) { tag in
                    CheinChip(tag.1.text(lang), isOn: false) {
                        if session.shelfTab == 0 { session.topicFilter = tag.0 } else { session.gameFilter = tag.0 }
                        session.presented = nil
                    }
                }
            }
        }
    }
}
