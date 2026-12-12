import SwiftUI
import CheinDesign

struct TemplateEditorScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var title: String
    @State private var blurb: String
    @State private var cats: [String]
    @State private var rules: [String]
    @State private var game: String
    @State private var join = "gps"
    @State private var present = "inline"
    @State private var question: String
    @State private var answer: String
    @State private var shot: String
    @State private var options: [Option]
    @State private var passOn: Bool
    @State private var passText: String
    @State private var failOn = false
    @State private var failText = ""
    @State private var couponOn: Bool
    @State private var coupon = ""
    @State private var medalOn: Bool
    @State private var medal = ""
    @State private var advanced = false
    @State private var materials: String
    @State private var modules: [String]
    @State private var beats: [String]
    @State private var cover = false
    @State private var hint = false
    @State private var tools: [String] = []
    @State private var collabs: [String] = []
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var sheet: Sheet?
    @State private var ask: L18Ask<Ask>?
    @State private var share: CheinCopy?
    @State private var gameTab = 0
    @State private var gamePick = ""
    @State private var catPick: [String] = []
    @State private var choice: Choice?
    @State private var errors: [String: CheinCopy] = [:]

    struct Option: Identifiable, Equatable {
        var id = UUID()
        var text: String
        var correct: Bool
    }

    enum Sheet: String, Identifiable {
        case more, game, cats, tools, modules, choice, collab, preview, cover
        var id: String { rawValue }
    }

    enum Ask: Equatable { case needName, missing, discard, removeFinish, removeStory }

    struct Choice: Identifiable, Equatable {
        var id: String
        var title: CheinCopy
        var options: [CheinCopy]
        var current: String
    }

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
        let sample = ["draft", "rejected", "failed", "submitting", "review"].contains(state)
        _title = State(initialValue: sample ? "门牌年份观察" : "")
        _blurb = State(initialValue: sample ? "在建筑上找到指定细节并拍照" : "")
        _cats = State(initialValue: sample ? ["摄影打卡", "城市探索"] : [])
        _rules = State(initialValue: sample ? ["到达节点后，先找到建筑正门的门牌", "按题目提示完成「门牌年份观察」", "提交答案，拿到下一站的线索"] : [""])
        _game = State(initialValue: sample ? "qaShot" : "")
        _question = State(initialValue: sample ? "这座建筑的门牌上写着哪一年？" : "")
        _answer = State(initialValue: sample ? "1926、一九二六" : "")
        _shot = State(initialValue: sample ? "在门牌前拍一张，门牌数字要清楚" : "")
        _options = State(initialValue: [
            Option(text: sample ? "1926 年" : "", correct: sample),
            Option(text: sample ? "1937 年" : "", correct: false),
            Option(text: sample ? "1949 年" : "", correct: false)
        ])
        _passOn = State(initialValue: sample)
        _passText = State(initialValue: sample ? "答对了！门牌上的年份就是第一条线索。" : "")
        _couponOn = State(initialValue: false)
        _medalOn = State(initialValue: sample)
        _medal = State(initialValue: sample ? "老城探秘者" : "")
        _materials = State(initialValue: sample ? "手机" : "")
        _modules = State(initialValue: ["finish", "reward"])
        _beats = State(initialValue: [""])
        _cover = State(initialValue: sample)
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                nav
                switch live {
                case "loading": ScrollView { L18Skeleton(rows: 4) }
                case "error":
                    status(CheinCopy(zh: "玩法详情加载失败", en: "Couldn’t load gameplay details"), CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), CheinCopy(zh: "重新加载", en: "Reload")) {
                        live = "normal"
                        report(CheinCopy(zh: "正在重新加载玩法", en: "The game is loading again"))
                    }
                case "signed-out":
                    status(CheinCopy(zh: "登录后编辑玩法模板", en: "Log in to edit gameplay templates"), CheinCopy(zh: "登录后可以保存草稿、发布到你的模板库", en: "Log in to save drafts and publish to your template library"), L18Copy.login) {
                        opened = CheinLink.to("login")
                        report(CheinCopy(zh: "已打开登录", en: "Opened log in"))
                    }
                case "review": review
                default: editor
                }
            }
            if let ask { dialog(ask) }
        }
        .overlay(alignment: .bottom) { if let toast { L18Toast(copy: toast).padding(.bottom, CheinSpace.sectionTop) } }
        .sheet(item: $sheet) { sheetBody($0) }
        .sheet(item: $share) { L18ShareSheet(message: $0) }
        .accessibilityIdentifier(opened ?? "template-editor")
    }

    private var nav: some View {
        HStack {
            CheinBackButton { back() }
            Spacer(minLength: CheinSpace.side)
            if live != "review" {
                L18Label(copy: CheinCopy(zh: "编辑玩法模板", en: "Edit gameplay template"), style: .body, weight: .semibold)
            }
            Spacer(minLength: CheinSpace.side)
            if ["normal", "draft", "rejected", "failed"].contains(live) {
                if live == "draft" {
                    L18Label(copy: CheinCopy(zh: "草稿", en: "Draft"), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                }
                L18IconButton(system: "ellipsis", label: L18Copy.more) { sheet = .more }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var editor: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Group {
                        if live == "draft" {
                            L18Banner(title: CheinCopy(zh: "草稿已保存", en: "Draft saved"), message: CheinCopy(zh: "可以随时回到模板库继续编辑。", en: "You can return to the template library to keep editing anytime."), tone: .info)
                        }
                        if live == "rejected" {
                            L18Banner(title: CheinCopy(zh: "未通过审核", en: "Didn't pass review"), message: CheinCopy(zh: "封面图包含第三方商标，请替换后重新提交", en: "The cover image contains a third-party trademark. Please replace it and resubmit"), tone: .bad)
                        }
                        if live == "submitting" {
                            L18Banner(title: CheinCopy(zh: "正在提交审核…", en: "Submitting for review…"), message: CheinCopy(zh: "请稍候，内容已保留。", en: "Please wait. Your content is saved."), tone: .info)
                        }
                    }
                    if modules.contains("finish") { finishBlock }
                    if modules.contains("story") { storyBlock }
                    rulesBlock
                    hero
                    infoBlock
                    advancedBlock
                    if !modules.contains("story") || !modules.contains("reward") {
                        CheinButton(CheinCopy(zh: "添加模块", en: "Add module").text(lang), kind: .secondary) { sheet = .modules }
                            .padding(.horizontal, CheinSpace.side)
                    }
                    if live == "failed" {
                        L18Banner(title: CheinCopy(zh: "玩法没有发布成功", en: "Gameplay wasn’t published"), message: CheinCopy(zh: "网络暂时不可用，内容已保留，请重试", en: "The network is down. Your content is still here. Try again."), tone: .bad)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(CheinCopy(zh: "保存草稿", en: "Save draft").text(lang), kind: .secondary, enabled: live != "submitting", action: saveDraft)
                CheinButton(CheinCopy(zh: "查看预览", en: "View preview").text(lang), kind: .secondary, enabled: live != "submitting") { sheet = .preview }
                CheinButton((live == "rejected" ? CheinCopy(zh: "重新提交", en: "Resubmit") : CheinCopy(zh: "发布玩法", en: "Publish game")).text(lang), enabled: live != "submitting", action: publish)
            }
            .padding(CheinSpace.side)
        }
    }

    private var finishBlock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            section(CheinCopy(zh: "玩法", en: "Games"), remove: CheinCopy(zh: "移除", en: "Remove")) {
                ask = L18Ask(title: CheinCopy(zh: "移除玩法？", en: "Remove gameplay?"), message: CheinCopy(zh: "已选的玩法和它的设置会一起清空。", en: "The chosen game and its settings will be cleared."), confirm: CheinCopy(zh: "移除", en: "Remove"), cancel: L18Copy.cancel, danger: true, action: .removeFinish)
            }
            L18Card {
                Button { gamePick = game; sheet = .game } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            L18Label(copy: game.isEmpty ? CheinCopy(zh: "选择玩法", en: "Choose a game mode") : gameTitle(game), style: .body, weight: .semibold)
                            L18Label(copy: game.isEmpty ? CheinCopy(zh: "问答、推理、互动、挑战四类", en: "Q&A, deduction, social, and challenge") : gameSub(game), style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: CheinSpace.side)
                        L18Label(copy: game.isEmpty ? CheinCopy(zh: "选择", en: "Choose") : CheinCopy(zh: "更换", en: "Change"), style: .footnote, weight: .semibold)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                    .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(.plain)
                if let err = errors["finish"] {
                    L18Label(copy: err, style: .footnote, color: CheinColor.destructive).padding(.horizontal, CheinSpace.side)
                }
                Button { openChoice("present") } label: { valueRow(CheinCopy(zh: "呈现方式", en: "Display style"), present == "inline" ? CheinCopy(zh: "内嵌故事流", en: "Embedded story feed") : CheinCopy(zh: "整屏", en: "Full screen")) }
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, CheinSpace.side)
            section(CheinCopy(zh: "参与方式", en: "How to participate"), remove: nil, action: nil)
            L18Card {
                Button { openChoice("join") } label: {
                    valueRow(joinCopy.title, joinCopy.sub)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, CheinSpace.side)
            if !game.isEmpty {
                section(CheinCopy(zh: "玩法设置", en: "Gameplay settings"), remove: nil, action: nil)
                L18Card {
                    gameSettings
                }
                .padding(.horizontal, CheinSpace.side)
                section(CheinCopy(zh: "结果反馈", en: "Result feedback"), remove: nil, action: nil)
                L18Card {
                    L18Label(copy: CheinCopy(zh: "1 玩家完成这一关", en: "1 The player finishes this stop"), style: .footnote, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "2 达成就是成功，没达成就是失败", en: "2 Done means success, otherwise it fails"), style: .footnote, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
                    L18ToggleRow(title: CheinCopy(zh: "成功反馈", en: "Success feedback"), isOn: $passOn)
                    if passOn {
                        L18Multiline(title: CheinCopy(zh: "成功反馈的文字", en: "Words for a success"), text: $passText).padding(.horizontal, CheinSpace.side)
                    }
                    L18ToggleRow(title: CheinCopy(zh: "失败反馈", en: "Failure feedback"), isOn: $failOn)
                    if failOn {
                        L18Multiline(title: CheinCopy(zh: "失败反馈的文字", en: "Words for a failure"), text: $failText).padding(.horizontal, CheinSpace.side)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    @ViewBuilder
    private var gameSettings: some View {
        if game == "qaText" || game == "qaPick" {
            L18Multiline(title: CheinCopy(zh: "问题", en: "Question"), text: $question).padding(.horizontal, CheinSpace.side)
        }
        if game == "qaText" {
            L18Multiline(title: CheinCopy(zh: "正确答案，可填多个，用、分隔", en: "Right answers, separated by commas"), text: $answer).padding(.horizontal, CheinSpace.side)
        } else if game == "qaPick" {
            ForEach(options.indices, id: \.self) { index in
                HStack {
                    Button {
                        for i in options.indices { options[i].correct = i == index }
                    } label: {
                        Image(systemName: options[index].correct ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title3))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityLabel(Text(lang == .en ? "Mark option \(index + 1) correct" : "设为正确答案"))
                    TextField(lang == .en ? "Option" : "选项", text: $options[index].text)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinSpace.side)
            }
        } else if game == "qaShot" || game == "photoCheck" || game == "objectCard" {
            L18Multiline(title: CheinCopy(zh: "告诉玩家要拍什么", en: "Tell the player what to photograph"), text: $shot).padding(.horizontal, CheinSpace.side)
        } else {
            L18Multiline(title: CheinCopy(zh: "告诉玩家这一关要做什么", en: "Tell the player what this stop asks"), text: $question).padding(.horizontal, CheinSpace.side)
            L18Label(copy: CheinCopy(zh: "其余设置按默认配置即可试玩，点「查看预览」看看玩家看到的样子。", en: "The rest can stay on the defaults. Open the preview to see what players see."), style: .footnote, color: CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private var storyBlock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            section(CheinCopy(zh: "剧情故事", en: "Story"), remove: CheinCopy(zh: "移除", en: "Remove")) {
                ask = L18Ask(title: CheinCopy(zh: "移除剧情故事？", en: "Remove the story?"), message: CheinCopy(zh: "「剧情故事」里已填的内容会一起清空。", en: "What you wrote in Story will be cleared."), confirm: CheinCopy(zh: "移除", en: "Remove"), cancel: L18Copy.cancel, danger: true, action: .removeStory)
            }
            ForEach(beats.indices, id: \.self) { index in
                L18Multiline(title: CheinCopy(zh: "这一刻发生了什么？", en: "What happens at this moment?"), text: $beats[index])
            }
            .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "添加时间节点 · 延长时间线", en: "Add time stop · extend the timeline").text(lang), kind: .secondary) {
                beats.append("")
                report(CheinCopy(zh: "已添加时间节点", en: "Moment added"))
            }
            .padding(.horizontal, CheinSpace.side)
            L18Label(copy: CheinCopy(zh: "长按时间节点可拖动排序，拖到底部删除", en: "Long-press a moment to reorder · drag to the bottom to delete"), style: .footnote, color: CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private var rulesBlock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            section(CheinCopy(zh: "玩法规则", en: "Gameplay rules"), remove: nil, action: nil)
            ForEach(rules.indices, id: \.self) { index in
                L18Multiline(title: CheinCopy(zh: "第 \(index + 1) 步要玩家做什么", en: "What step \(index + 1) asks the player to do"), text: $rules[index])
            }
            .padding(.horizontal, CheinSpace.side)
            if let err = errors["rules"] {
                L18Label(copy: err, style: .footnote, color: CheinColor.destructive).padding(.horizontal, CheinSpace.side)
            }
            CheinButton(CheinCopy(zh: "添加一步", en: "Add a step").text(lang), kind: .secondary) {
                guard rules.count < 10 else {
                    report(CheinCopy(zh: "最多 10 步", en: "10 steps at most"))
                    return
                }
                rules.append("")
                report(CheinCopy(zh: "已添加一步", en: "Step added"))
            }
            .padding(.horizontal, CheinSpace.side)
            if rules.count > 1 {
                L18Label(copy: CheinCopy(zh: "长按步骤可拖动排序，拖到底部删除", en: "Long-press a step to reorder · drag to the bottom to delete"), style: .footnote, color: CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Button { sheet = .cover } label: {
                ZStack {
                    CheinColor.surface.frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight).clipShape(CheinRadius.continuous(CheinRadius.card))
                    L18Label(copy: cover ? CheinCopy(zh: "更换封面", en: "Change cover") : CheinCopy(zh: "上传玩法封面", en: "Upload game cover"), style: .body, weight: .semibold)
                }
            }
            .buttonStyle(.plain)
            L18Multiline(title: CheinCopy(zh: "给这个玩法起个名字", en: "Name this gameplay"), text: $title)
            if let err = errors["title"] {
                L18Label(copy: err, style: .footnote, color: CheinColor.destructive)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var infoBlock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            section(CheinCopy(zh: "模板信息", en: "Template info"), remove: nil, action: nil)
            L18Multiline(title: CheinCopy(zh: "一句话介绍这个玩法的看点", en: "One line on what makes this game worth playing"), text: $blurb)
                .padding(.horizontal, CheinSpace.side)
            L18Label(copy: CheinCopy(zh: "\(blurb.count)/30", en: "\(blurb.count)/30"), style: .caption, color: CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)
            if let err = errors["desc"] {
                L18Label(copy: err, style: .footnote, color: CheinColor.destructive).padding(.horizontal, CheinSpace.side)
            }
            Button { catPick = cats; sheet = .cats } label: {
                L18Label(copy: cats.isEmpty ? CheinCopy(zh: "添加类别", en: "Add category") : CheinCopy(zh: cats.joined(separator: "、"), en: cats.joined(separator: ", ")), style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, CheinSpace.side)
            if let err = errors["cats"] {
                L18Label(copy: err, style: .footnote, color: CheinColor.destructive).padding(.horizontal, CheinSpace.side)
            }
            L18Label(copy: CheinCopy(zh: "先保存为我的玩法", en: "Saved to My Games first"), style: .body, weight: .semibold)
                .padding(.horizontal, CheinSpace.side)
            L18Label(copy: CheinCopy(zh: "发布后进入你的模板库，发布主题时可以直接选用", en: "Once published it goes into your template library, ready to use when you publish a theme"), style: .footnote, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private var advancedBlock: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Button { advanced.toggle() } label: {
                HStack {
                    L18Label(copy: CheinCopy(zh: "高级设置", en: "Advanced settings"), style: .body, weight: .semibold)
                    Spacer(minLength: CheinSpace.side)
                    Image(systemName: advanced ? "chevron.down" : "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinHit.minimum)
                .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(.plain)
            if advanced {
                if modules.contains("reward") { rewardBlock }
                Button { sheet = .tools } label: {
                    valueRow(CheinCopy(zh: "互动工具", en: "Interactive tools"), CheinCopy(zh: tools.isEmpty ? "添加互动工具" : tools.joined(separator: "、"), en: tools.isEmpty ? "Add a tool" : tools.joined(separator: ", ")))
                }
                .buttonStyle(.plain)
                L18Multiline(title: CheinCopy(zh: "所需材料，如：手机、笔", en: "Materials needed, such as a phone or a pen"), text: $materials)
                    .padding(.horizontal, CheinSpace.side)
                L18ToggleRow(title: CheinCopy(zh: "提示", en: "Hint"), subtitle: CheinCopy(zh: "玩家卡住时可以看", en: "Players can open this when they are stuck"), isOn: $hint)
                Button { sheet = .collab } label: {
                    valueRow(CheinCopy(zh: "合作者", en: "Collaborators"), CheinCopy(zh: collabs.isEmpty ? "选择合作者" : collabs.joined(separator: "、"), en: collabs.isEmpty ? "Choose a partner" : collabs.joined(separator: ", ")))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var rewardBlock: some View {
        VStack(alignment: .leading) {
            section(CheinCopy(zh: "完成奖励", en: "Completion reward"), remove: nil, action: nil)
            L18ToggleRow(title: CheinCopy(zh: "优惠券", en: "Coupon"), isOn: $couponOn)
            if couponOn {
                Button { openChoice("coupon") } label: {
                    valueRow(CheinCopy(zh: "选择优惠券", en: "Choose a coupon"), coupon.isEmpty ? CheinCopy(zh: "从我已发布的券里选", en: "Pick one you already published") : CheinCopy(zh: coupon, en: coupon))
                }
                .buttonStyle(.plain)
            }
            L18ToggleRow(title: CheinCopy(zh: "勋章", en: "Badges"), isOn: $medalOn)
            if medalOn {
                L18Multiline(title: CheinCopy(zh: "勋章名称，如 老城探秘者", en: "Badge name, such as Old Town Seeker"), text: $medal)
                    .padding(.horizontal, CheinSpace.side)
            }
            if let err = errors["reward"] {
                L18Label(copy: err, style: .footnote, color: CheinColor.destructive).padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: CheinCopy(zh: "已提交审核", en: "Submitted for review"), style: .title1, weight: .bold)
            L18Label(copy: CheinCopy(zh: "审核通过后进入你的模板库，可以用于新的城市路线。", en: "Once approved, it joins your template library and can be used for new city routes."), style: .body, color: CheinColor.textSecondary)
            Button { sheet = .preview } label: {
                L18Card {
                    VStack(alignment: .leading) {
                        L18Label(copy: CheinCopy(zh: title.isEmpty ? "未命名玩法" : title, en: title.isEmpty ? "Untitled game" : title), style: .body, weight: .semibold)
                        L18Label(copy: game.isEmpty ? CheinCopy(zh: "未选玩法", en: "No game yet") : gameTitle(game), style: .footnote, color: CheinColor.textSecondary)
                        L18Label(copy: CheinCopy(zh: "审核中", en: "Under review"), style: .caption, weight: .semibold, color: CheinColor.warning)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            .buttonStyle(.plain)
            CheinButton(L18Copy.projects.text(lang)) {
                opened = CheinLink.to("my-projects")
                report(CheinCopy(zh: "已打开我的项目", en: "Opened my projects"))
            }
            CheinButton(L18Copy.keepEditing.text(lang), kind: .secondary) {
                live = "normal"
                report(CheinCopy(zh: "可以继续编辑", en: "You can keep editing"))
            }
            CheinButton(CheinCopy(zh: "返回模板库", en: "Back to template library").text(lang), kind: .secondary) {
                opened = CheinLink.to("template")
                report(CheinCopy(zh: "已回到模板库", en: "Back to the template library"))
            }
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func section(_ title: CheinCopy, remove: CheinCopy?, action: (() -> Void)?) -> some View {
        HStack {
            L18Label(copy: title, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            if let remove, let action {
                Button(action: action) {
                    L18Label(copy: remove, style: .footnote, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func valueRow(_ title: CheinCopy, _ value: CheinCopy) -> some View {
        HStack {
            L18Label(copy: title, style: .body)
            Spacer(minLength: CheinSpace.side)
            L18Label(copy: value, style: .footnote, color: CheinColor.textSecondary)
            Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
    }

    private var joinCopy: (title: CheinCopy, sub: CheinCopy) {
        switch join {
        case "direct": (CheinCopy(zh: "直接参与", en: "Join directly"), CheinCopy(zh: "直接开始", en: "Start right away"))
        case "scan": (CheinCopy(zh: "扫码参与", en: "Scan to join"), CheinCopy(zh: "扫现场码后开始", en: "Start after scanning the code on site"))
        default: (CheinCopy(zh: "定位到达", en: "Arrive by location"), CheinCopy(zh: "到达节点后开始", en: "Start after you reach the stop"))
        }
    }

    @ViewBuilder
    private func sheetBody(_ kind: Sheet) -> some View {
        switch kind {
        case .more:
            L18MenuSheet(items: [
                L18MenuItem(id: "preview", title: CheinCopy(zh: "查看预览", en: "View preview")),
                L18MenuItem(id: "draft", title: CheinCopy(zh: "保存草稿", en: "Save draft")),
                L18MenuItem(id: "share", title: CheinCopy(zh: "分享给合作者", en: "Share with collaborators")),
                L18MenuItem(id: "discard", title: CheinCopy(zh: "放弃编辑", en: "Discard edits"), destructive: true)
            ]) { item in
                switch item.id {
                case "preview": sheet = .preview
                case "draft": saveDraft()
                case "share": share = CheinCopy(zh: title.isEmpty ? "未命名玩法" : title, en: title.isEmpty ? "Untitled game" : title)
                default:
                    ask = L18Ask(title: CheinCopy(zh: "放弃未保存的玩法？", en: "Discard unsaved game?"), message: CheinCopy(zh: "本次修改尚未保存为草稿。", en: "These changes haven't been saved as a draft."), confirm: L18Copy.giveUp, cancel: L18Copy.keepEditing, danger: true, action: .discard)
                }
            }
        case .game:
            gameSheet
        case .cats:
            catSheet
        case .tools:
            toolSheet
        case .modules:
            moduleSheet
        case .choice:
            choiceSheet
        case .collab:
            L18SheetHeader(title: CheinCopy(zh: "选择合作者", en: "Choose a partner"), onClose: { sheet = nil })
            L18Label(copy: CheinCopy(zh: "合作者可编辑内容，不参与结算", en: "Collaborators can edit content and don't take part in settlement"), style: .footnote, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            ForEach(Self.people, id: \.name) { person in
                HStack {
                    VStack(alignment: .leading) {
                        L18Label(copy: CheinCopy(zh: person.name, en: person.name), style: .body, weight: .semibold)
                        L18Label(copy: CheinCopy(zh: "关注：\(person.follow)", en: "Follow: \(person.follow)"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: CheinSpace.side)
                    if person.blocked {
                        CheinButton(CheinCopy(zh: "无法邀请", en: "Can't invite").text(lang), kind: .secondary, enabled: false, disabledReason: CheinCopy(zh: "该用户暂时无法邀请", en: "This user can't be invited right now").text(lang)) {}
                    } else {
                        let on = collabs.contains(person.name)
                        CheinButton((on ? CheinCopy(zh: "已邀请", en: "Invited") : CheinCopy(zh: "邀请", en: "Invite")).text(lang), kind: .secondary) {
                            if on {
                                collabs.removeAll { $0 == person.name }
                                report(CheinCopy(zh: "已取消邀请", en: "Invite removed"))
                            } else {
                                collabs.append(person.name)
                                report(CheinCopy(zh: "已邀请 \(person.name)", en: "Invited \(person.name)"))
                            }
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        case .preview:
            previewSheet
        case .cover:
            L18MenuSheet(title: CheinCopy(zh: "玩法封面", en: "Gameplay cover"), items: [
                L18MenuItem(id: "camera", title: CheinCopy(zh: "拍照", en: "Take photo")),
                L18MenuItem(id: "album", title: CheinCopy(zh: "从相册选择", en: "Choose from Photos")),
                L18MenuItem(id: "sample", title: CheinCopy(zh: "使用示例封面", en: "Use sample cover"))
            ]) { _ in
                cover = true
                sheet = nil
                report(CheinCopy(zh: "封面已上传", en: "Cover uploaded"))
            }
        }
    }

    private var gameSheet: some View {
        let tabs = [
            CheinCopy(zh: "全部", en: "All"),
            CheinCopy(zh: "问答", en: "Q&A"),
            CheinCopy(zh: "推理", en: "Deduction"),
            CheinCopy(zh: "互动", en: "Social"),
            CheinCopy(zh: "挑战", en: "Challenge")
        ]
        let list = GameCatalog.all.filter { gameTab == 0 || $0.cat == gameTab }
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18SheetHeader(title: CheinCopy(zh: "选择玩法", en: "Choose a game mode"), complete: !gamePick.isEmpty, missing: CheinCopy(zh: "选一个玩法", en: "Pick a game mode"), onClose: { sheet = nil }, onConfirm: {
                    if gamePick.isEmpty {
                        report(CheinCopy(zh: "选一个玩法", en: "Pick a game mode"))
                        return
                    }
                    game = gamePick
                    if !modules.contains("finish") { modules.insert("finish", at: 0) }
                    errors["finish"] = nil
                    sheet = nil
                    report(CheinCopy(zh: "已选择「\(gameTitle(game).zh)」", en: "Selected “\(gameTitle(game).en)”"))
                })
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach(tabs.indices, id: \.self) { index in
                            CheinChip(tabs[index].text(lang), isOn: gameTab == index) { gameTab = index }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                ForEach(list) { item in
                    Button {
                        gamePick = item.key
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                L18Label(copy: CheinCopy(zh: item.zh, en: item.en), style: .body, weight: .semibold)
                                L18Label(copy: CheinCopy(zh: item.subZH, en: item.subEN), style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer(minLength: CheinSpace.side)
                            if gamePick == item.key {
                                Image(systemName: "checkmark").font(.chein(.body, weight: .bold))
                            }
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(CheinColor.textPrimary)
                }
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationBackground(CheinColor.ground)
    }

    private var catSheet: some View {
        let all = ["城市探索", "人文历史", "美食烹饪", "咖啡茶饮", "摄影打卡", "艺术手作", "运动健身", "休闲娱乐", "亲子家庭", "萌宠", "演出剧场", "旅行", "科技数码", "穿搭", "商业", "城市漫游", "手工修复", "其他"]
        return ScrollView {
            VStack(alignment: .leading) {
                L18SheetHeader(title: CheinCopy(zh: "选择玩法类别", en: "Choose a game category"), complete: true, missing: L18Copy.gotIt, onClose: { sheet = nil }, onConfirm: {
                    cats = catPick
                    if !cats.isEmpty { errors["cats"] = nil }
                    sheet = nil
                    report(CheinCopy(zh: "已选 \(cats.count) 个类别", en: "Selected \(cats.count) categories"))
                })
                L18Label(copy: CheinCopy(zh: "可多选 · 已选 \(catPick.count) 个", en: "Pick any · \(catPick.count) selected"), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                ForEach(all, id: \.self) { name in
                    CheinChip(name, isOn: catPick.contains(name)) {
                        if catPick.contains(name) { catPick.removeAll { $0 == name } } else { catPick.append(name) }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationBackground(CheinColor.ground)
    }

    private var toolSheet: some View {
        let all = [
            CheinCopy(zh: "费用", en: "Fee"), CheinCopy(zh: "奖励", en: "Reward"), CheinCopy(zh: "线索", en: "Clues"),
            CheinCopy(zh: "成功使用次数", en: "Successful uses"), CheinCopy(zh: "投票与投入", en: "Votes & stakes"),
            CheinCopy(zh: "语音讲解", en: "Audio narration"), CheinCopy(zh: "背景音乐", en: "Background music")
        ]
        return ScrollView {
            VStack(alignment: .leading) {
                L18SheetHeader(title: CheinCopy(zh: "互动工具", en: "Interactive tools"), onClose: { sheet = nil })
                ForEach(all, id: \.zh) { item in
                    CheinChip(item.text(lang), isOn: tools.contains(item.zh)) {
                        if game.isEmpty && item.zh != "语音讲解" && item.zh != "背景音乐" {
                            report(CheinCopy(zh: "请先选择主玩法", en: "Choose a main game mode first"))
                            return
                        }
                        if tools.contains(item.zh) { tools.removeAll { $0 == item.zh } } else { tools.append(item.zh) }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationBackground(CheinColor.ground)
    }

    private var moduleSheet: some View {
        ScrollView {
            VStack(alignment: .leading) {
                L18SheetHeader(title: CheinCopy(zh: "添加模块", en: "Add module"), onClose: { sheet = nil })
                moduleRow("story", CheinCopy(zh: "剧情故事", en: "Story"), CheinCopy(zh: "到达后的剧情", en: "The story after you arrive"))
                moduleRow("reward", CheinCopy(zh: "完成奖励", en: "Completion reward"), CheinCopy(zh: "优惠券 / 勋章", en: "Coupon / badge"))
                moduleRow("voice", CheinCopy(zh: "语音讲解", en: "Audio narration"), CheinCopy(zh: "上传一段音频导览", en: "Upload an audio guide"))
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationBackground(CheinColor.ground)
    }

    private func moduleRow(_ key: String, _ title: CheinCopy, _ sub: CheinCopy) -> some View {
        Button {
            guard !modules.contains(key) else { return }
            modules.append(key)
            if key == "reward" || key == "voice" { advanced = true }
            sheet = nil
            report(CheinCopy(zh: "已添加「\(title.zh)」", en: "Added “\(title.en)”"))
        } label: {
            HStack {
                VStack(alignment: .leading) {
                    L18Label(copy: title, style: .body, weight: .semibold)
                    L18Label(copy: sub, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
                if !modules.contains(key) {
                    Image(systemName: "plus").font(.chein(.body, weight: .semibold)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(.plain)
        .foregroundStyle(CheinColor.textPrimary)
    }

    private var choiceSheet: some View {
        ScrollView {
            VStack(alignment: .leading) {
                L18SheetHeader(title: choice?.title ?? L18Copy.gotIt, onClose: { sheet = nil })
                if let choice {
                    ForEach(choice.options, id: \.zh) { option in
                        Button {
                            applyChoice(choice.id, option.zh)
                            sheet = nil
                        } label: {
                            HStack {
                                L18Label(copy: option, style: .body)
                                Spacer(minLength: CheinSpace.side)
                                if choice.current == option.zh {
                                    Image(systemName: "checkmark").font(.chein(.body, weight: .bold))
                                }
                            }
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(CheinColor.textPrimary)
                    }
                }
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationBackground(CheinColor.ground)
    }

    private var previewSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18SheetHeader(title: CheinCopy(zh: "玩家视角预览", en: "Player view preview"), onClose: { sheet = nil })
                L18Label(copy: CheinCopy(zh: "你已抵达", en: "You've arrived"), style: .caption, weight: .semibold, color: CheinColor.success)
                    .padding(.horizontal, CheinSpace.side)
                L18Label(copy: CheinCopy(zh: title.isEmpty ? "未命名玩法" : title, en: title.isEmpty ? "Untitled game" : title), style: .title2, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                L18Label(copy: game.isEmpty ? CheinCopy(zh: "未选玩法", en: "No game yet") : gameTitle(game), style: .body, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                if !blurb.isEmpty {
                    L18Label(copy: CheinCopy(zh: blurb, en: blurb), style: .body).padding(.horizontal, CheinSpace.side)
                }
                ForEach(rules.filter { !$0.isEmpty }.indices, id: \.self) { index in
                    L18Label(copy: CheinCopy(zh: "\(index + 1) \(rules.filter { !$0.isEmpty }[index])", en: "\(index + 1) \(rules.filter { !$0.isEmpty }[index])"), style: .body)
                        .padding(.horizontal, CheinSpace.side)
                }
                CheinButton(CheinCopy(zh: "开始任务", en: "Start task").text(lang)) {
                    sheet = nil
                    report(CheinCopy(zh: "预览结束", en: "Preview ended"))
                }
                .padding(CheinSpace.side)
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationBackground(CheinColor.ground)
    }

    private func openChoice(_ id: String) {
        switch id {
        case "present":
            choice = Choice(id: id, title: CheinCopy(zh: "呈现方式", en: "Display style"), options: [CheinCopy(zh: "内嵌故事流", en: "Embedded story feed"), CheinCopy(zh: "整屏", en: "Full screen")], current: present == "inline" ? "内嵌故事流" : "整屏")
        case "join":
            choice = Choice(id: id, title: CheinCopy(zh: "参与方式", en: "How to participate"), options: [CheinCopy(zh: "直接参与", en: "Join directly"), CheinCopy(zh: "定位到达", en: "Arrive by location"), CheinCopy(zh: "扫码参与", en: "Scan to join")], current: joinCopy.title.zh)
        default:
            choice = Choice(id: id, title: CheinCopy(zh: "选择优惠券", en: "Choose a coupon"), options: [CheinCopy(zh: "满 50 减 10", en: "Spend 50, get 10 off"), CheinCopy(zh: "饮品第二杯半价", en: "Second drink half price"), CheinCopy(zh: "全场 9 折券", en: "10% off coupon for the whole session")], current: coupon)
        }
        sheet = .choice
    }

    private func applyChoice(_ id: String, _ value: String) {
        switch id {
        case "present": present = value == "整屏" ? "fullscreen" : "inline"
        case "join":
            join = value == "直接参与" ? "direct" : value == "扫码参与" ? "scan" : "gps"
        default:
            coupon = value
            report(CheinCopy(zh: "已选择优惠券", en: "Coupon selected"))
        }
    }

    private func saveDraft() {
        if title.trimmingCharacters(in: .whitespaces).isEmpty {
            ask = L18Ask(title: CheinCopy(zh: "先给玩法起个名字", en: "Name the game first"), message: CheinCopy(zh: "保存草稿至少需要玩法标题。", en: "Saving a draft requires at least a game title."), confirm: L18Copy.fillIn, cancel: nil, danger: false, action: .needName)
            return
        }
        live = "draft"
        report(CheinCopy(zh: "模板草稿已保存", en: "Template draft saved"))
    }

    private func publish() {
        var next: [String: CheinCopy] = [:]
        if title.trimmingCharacters(in: .whitespaces).isEmpty { next["title"] = CheinCopy(zh: "请填写玩法标题", en: "Enter a game mode title") }
        if blurb.trimmingCharacters(in: .whitespaces).isEmpty { next["desc"] = CheinCopy(zh: "请填写玩法看点", en: "Enter the gameplay highlight") }
        if cats.isEmpty { next["cats"] = CheinCopy(zh: "请选择至少一个玩法类别", en: "Choose at least one category") }
        if !rules.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) { next["rules"] = CheinCopy(zh: "请至少写一步玩法规则", en: "Write at least one rule") }
        if !modules.contains("finish") || game.isEmpty { next["finish"] = CheinCopy(zh: "请添加「玩法」并选一个玩法，这是节点体验的核心", en: "Add a game and pick one. It is the heart of the stop.") }
        if modules.contains("reward") && !couponOn && !medalOn { next["reward"] = CheinCopy(zh: "请至少配置一种奖励", en: "Set at least one reward") }
        errors = next
        let keys = ["title", "finish", "story", "rules", "desc", "cats", "reward"].filter { next[$0] != nil }
        if let first = keys.first, let message = next[first] {
            let names = keys.map { errName($0).zh }.joined(separator: "、")
            ask = L18Ask(title: CheinCopy(zh: "还有 \(keys.count) 项没填好", en: "\(keys.count) items still need filling in"), message: CheinCopy(zh: "\(names)。\(message.zh)", en: message.en), confirm: L18Copy.fillIn, cancel: nil, danger: false, action: .missing)
            return
        }
        live = "review"
        report(CheinCopy(zh: "已提交审核", en: "Submitted for review"))
    }

    private func errName(_ key: String) -> CheinCopy {
        switch key {
        case "title": CheinCopy(zh: "玩法标题", en: "Title")
        case "finish": CheinCopy(zh: "玩法", en: "Game")
        case "rules": CheinCopy(zh: "玩法规则", en: "Rules")
        case "desc": CheinCopy(zh: "玩法看点", en: "Highlight")
        case "cats": CheinCopy(zh: "玩法类别", en: "Category")
        case "reward": CheinCopy(zh: "完成奖励", en: "Reward")
        default: CheinCopy(zh: "剧情故事", en: "Story")
        }
    }

    private func back() {
        if ["review", "signed-out", "loading", "error"].contains(live) {
            report(CheinCopy(zh: "已返回", en: "Went back"))
            return
        }
        ask = L18Ask(title: CheinCopy(zh: "放弃未保存的玩法？", en: "Discard unsaved game?"), message: CheinCopy(zh: "本次修改尚未保存为草稿。", en: "These changes haven't been saved as a draft."), confirm: L18Copy.giveUp, cancel: L18Copy.keepEditing, danger: true, action: .discard)
    }

    private func dialog(_ box: L18Ask<Ask>) -> some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L18DialogCard(title: box.title, message: box.message, confirm: box.confirm, cancel: box.cancel, danger: box.danger, onConfirm: {
                switch box.action {
                case .removeFinish:
                    modules.removeAll { $0 == "finish" }
                    game = ""
                    report(CheinCopy(zh: "移除成功", en: "Removed"))
                case .removeStory:
                    modules.removeAll { $0 == "story" }
                    beats = [""]
                    report(CheinCopy(zh: "移除成功", en: "Removed"))
                case .discard:
                    report(CheinCopy(zh: "已放弃编辑", en: "Edits discarded"))
                case .needName, .missing:
                    break
                }
                ask = nil
            }, onCancel: { ask = nil })
        }
    }

    private func status(_ title: CheinCopy, _ detail: CheinCopy, _ button: CheinCopy, go: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: title, style: .title3, weight: .semibold)
            L18Label(copy: detail, style: .body, color: CheinColor.textSecondary)
            CheinButton(button.text(lang), action: go)
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    struct Person {
        var name: String
        var follow: String
        var blocked = false
    }

    static let people: [Person] = [
        Person(name: "阿柚", follow: "互相关注"),
        Person(name: "小林同学", follow: "已关注"),
        Person(name: "Momo", follow: "互相关注"),
        Person(name: "城市漫步者", follow: "已关注"),
        Person(name: "陈一", follow: "粉丝"),
        Person(name: "老周的相机", follow: "互相关注"),
        Person(name: "外滩夜行俱乐部", follow: "已关注", blocked: true)
    ]

    private func gameTitle(_ key: String) -> CheinCopy {
        if let item = GameCatalog.all.first(where: { $0.key == key }) {
            return CheinCopy(zh: item.zh, en: item.en)
        }
        return CheinCopy(zh: "未选玩法", en: "No game yet")
    }

    private func gameSub(_ key: String) -> CheinCopy {
        if let item = GameCatalog.all.first(where: { $0.key == key }) {
            return CheinCopy(zh: item.subZH, en: item.subEN)
        }
        return CheinCopy(zh: "", en: "")
    }

    private func report(_ copy: CheinCopy) { toast = copy }
}

enum GameCatalog {
    struct Item: Identifiable {
        var key: String
        var cat: Int
        var zh: String
        var en: String
        var subZH: String
        var subEN: String
        var id: String { key }
    }

    static let all: [Item] = [
        Item(key: "qaPick", cat: 1, zh: "选项问答", en: "Multiple-choice quiz", subZH: "2-4 个选项里选一个", subEN: "Pick one of 2–4 options"),
        Item(key: "pricePair", cat: 1, zh: "图片选项", en: "Image options", subZH: "几张图里挑出正确的那张", subEN: "Pick the right picture"),
        Item(key: "blindTaste", cat: 1, zh: "闭眼盲品", en: "Blind tasting", subZH: "闭眼尝一口，从几个选项里猜是什么", subEN: "Taste blind and guess"),
        Item(key: "predict", cat: 1, zh: "到期揭晓", en: "Revealed at expiry", subZH: "今天选一个，到期商家给答案", subEN: "Choose today, the shop reveals it later"),
        Item(key: "qaText", cat: 1, zh: "文字问答", en: "Text Q&A", subZH: "出一道题，玩家打字作答", subEN: "Ask a question, the player types"),
        Item(key: "qaShot", cat: 1, zh: "拍照打卡", en: "Photo check-in", subZH: "给一句提示词，玩家拍一张交上来", subEN: "A prompt, then a photo"),
        Item(key: "photoCheck", cat: 1, zh: "拍照审核", en: "Photo review", subZH: "拍一张，写清要拍到什么", subEN: "A photo, with what must be in it"),
        Item(key: "objectCard", cat: 1, zh: "拍物成卡", en: "Turn objects into cards", subZH: "拍下一件东西，生成一张藏品卡", subEN: "Photograph an object into a card"),
        Item(key: "sort", cat: 2, zh: "排序", en: "Sort", subZH: "把几条按正确顺序排好", subEN: "Put the lines in order"),
        Item(key: "match", cat: 2, zh: "连线", en: "Connect", subZH: "两列里一一配对", subEN: "Pair the two columns"),
        Item(key: "classify", cat: 2, zh: "分类", en: "Category", subZH: "每条归到对的那一类", subEN: "File each line in the right group"),
        Item(key: "barter", cat: 2, zh: "以物换物", en: "Barter", subZH: "用手上的东西一步步换到目标", subEN: "Trade your way to the goal"),
        Item(key: "coin", cat: 3, zh: "抛硬币", en: "Coin flip", subZH: "正反面各配一句，抛完照做", subEN: "A line for each side"),
        Item(key: "dice", cat: 3, zh: "掷骰子", en: "Roll the dice", subZH: "掷到几就做第几件事", subEN: "The number picks the task"),
        Item(key: "random", cat: 3, zh: "翻卡", en: "Flip card", subZH: "一副卡池抽一张", subEN: "Draw one card from the deck"),
        Item(key: "estimate", cat: 3, zh: "猜数字", en: "Number guess", subZH: "猜一个数，按接近程度分档给分", subEN: "Guess a number, scored by how close"),
        Item(key: "hidden", cat: 3, zh: "找东西", en: "Find things", subZH: "在你上传的图上点中藏起来的目标", subEN: "Tap the hidden target in your picture"),
        Item(key: "profile", cat: 3, zh: "角色建档", en: "Create role file", subZH: "设置问题，填写角色资料", subEN: "Questions that build a character"),
        Item(key: "mixer", cat: 3, zh: "调音台", en: "Mixing console", subZH: "听出被静音的那一轨", subEN: "Hear which track is muted"),
        Item(key: "note", cat: 3, zh: "一句留言", en: "A short message", subZH: "写一句话，留给下一个来这里的人", subEN: "Leave one line for the next person"),
        Item(key: "dailySign", cat: 3, zh: "今日城市签", en: "Today's city fortune", subZH: "每天领一支签，领到就算完成", subEN: "Draw today's slip to finish"),
        Item(key: "album", cat: 3, zh: "相册", en: "Photo library", subZH: "上传照片，翻阅一段回忆", subEN: "Upload photos and leaf through a memory"),
        Item(key: "check", cat: 4, zh: "D20 三档难度", en: "D20 three difficulty levels", subZH: "选简单、中等或困难", subEN: "Easy, medium, or hard"),
        Item(key: "d20", cat: 4, zh: "D20 自定难度", en: "D20 custom difficulty", subZH: "自己定难度 DC 和加值", subEN: "Set the DC and the bonus"),
        Item(key: "steps", cat: 4, zh: "计步挑战", en: "Step challenge", subZH: "以微信运动同步的步数为准", subEN: "Steps synced from WeChat"),
        Item(key: "react", cat: 4, zh: "变色就点", en: "Tap when it changes color", subZH: "屏幕一变色就点，比谁快", subEN: "Tap the instant the screen changes"),
        Item(key: "shake", cat: 4, zh: "弹球", en: "Pinball", subZH: "倾斜手机，让球撞够边缘", subEN: "Tilt until the ball hits the edge enough"),
        Item(key: "quiet", cat: 4, zh: "安静挑战", en: "Quiet challenge", subZH: "一直安静到时间到", subEN: "Stay quiet until the time is up"),
        Item(key: "compass", cat: 4, zh: "罗盘指向", en: "Compass points", subZH: "把手机转向目标方位", subEN: "Turn the phone to the bearing"),
        Item(key: "shout", cat: 4, zh: "喊一嗓子", en: "Give a shout", subZH: "让这儿的声音够大", subEN: "Make this place loud enough"),
        Item(key: "countdown", cat: 4, zh: "倒计时", en: "Countdown", subZH: "一钟油，时间走它就退", subEN: "One clock of oil, it falls as time passes"),
        Item(key: "stopwatch", cat: 4, zh: "精准停表", en: "Precision stopwatch", subZH: "盲停在目标秒数上", subEN: "Stop blind on the target second"),
        Item(key: "typeIn", cat: 4, zh: "输入挑战", en: "Enter a challenge", subZH: "照着一行字打，超时或打错不算", subEN: "Type the line before time runs out")
    ]
}

#Preview("template-editor") {
    TemplateEditorScreen(state: "normal")
}
