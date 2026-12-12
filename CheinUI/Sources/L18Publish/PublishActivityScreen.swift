import SwiftUI
import CheinDesign

struct PublishActivityScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var name: String
    @State private var place: String
    @State private var start: String
    @State private var end: String
    @State private var cats: [String]
    @State private var about: String
    @State private var cover: Bool
    @State private var template: String
    @State private var collabs: [String]
    @State private var tickets: [Ticket]
    @State private var realName: String
    @State private var idCard: String
    @State private var consent: Bool
    @State private var registered: Bool
    @State private var dirty = false
    @State private var showErrors = false
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var sheet: Sheet?
    @State private var ask: L18Ask<Ask>?
    @State private var timePhase = 0
    @State private var catPick: [String] = []

    struct Ticket: Identifiable, Equatable {
        var id = UUID()
        var name: String
        var price: String
        var stock: String
    }

    enum Sheet: String, Identifiable {
        case place, cats, time, templates, collab, cover
        var id: String { rawValue }
    }

    enum Ask: Equatable { case discard, missing }

    private let catOptions = ["城市漫步", "解谜探案", "美食探店", "摄影外拍", "户外运动", "亲子活动", "文化讲座", "夜游", "手作体验"]
    private let catEN = ["City walk", "Mystery", "Food crawl", "Photo shoot", "Outdoor", "Family", "Talk", "Night walk", "Craft"]
    private let places = [
        ("外滩源", "The Bund Origin", "黄浦区圆明园路 169 号", "169 Yuanmingyuan Road, Huangpu"),
        ("武康大楼", "Wukang Building", "徐汇区淮海中路 1850 号", "1850 Huaihai Middle Road, Xuhui"),
        ("豫园", "Yu Garden", "黄浦区福佑路 168 号", "168 Fuyou Road, Huangpu"),
        ("思南公馆", "Sinan Mansions", "黄浦区复兴中路 505 号", "505 Fuxing Middle Road, Huangpu"),
        ("苏州河 · 四行仓库", "Suzhou Creek · Sihang Warehouse", "静安区光复路 1 号", "1 Guangfu Road, Jing'an")
    ]
    private let people = ["阿柚", "小林同学", "Momo", "城市漫步者", "陈一", "老周的相机", "外滩夜行俱乐部"]
    private let peopleBlocked = "外滩夜行俱乐部"
    private let templates = ["细节观察", "秘密问答", "暗号接头", "街头拼图", "拍照时刻", "盲品挑战", "城市接力", "分支剧情"]

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
        let filled = ["step2", "step3", "submitting", "failed", "success", "review"].contains(state)
        let deep = ["step3", "submitting", "failed", "success", "review"].contains(state)
        _name = State(initialValue: filled ? "外滩夜行 · 周五场" : "")
        _place = State(initialValue: filled ? "外滩源" : "")
        _start = State(initialValue: filled ? "12月18日 19:30" : "")
        _end = State(initialValue: filled ? "12月18日 22:00" : "")
        _cats = State(initialValue: filled ? ["夜游", "城市漫步"] : [])
        _about = State(initialValue: deep ? "沿着外滩源走一圈老建筑，每到一处解开一条线索，最后在信号塔下集合合影。" : "")
        _cover = State(initialValue: deep)
        _template = State(initialValue: deep ? "细节观察" : "")
        _collabs = State(initialValue: [])
        _tickets = State(initialValue: deep
            ? [Ticket(name: "早鸟票", price: "68", stock: "20"), Ticket(name: "双人票", price: "120", stock: "10")]
            : [Ticket(name: "", price: "", stock: "20")])
        _realName = State(initialValue: "")
        _idCard = State(initialValue: "")
        _consent = State(initialValue: false)
        _registered = State(initialValue: deep)
    }

    private var step: Int {
        switch live {
        case "step2": return 1
        case "step3", "submitting", "failed": return 2
        default: return 0
        }
    }

    private var stepMissing: CheinCopy? {
        switch step {
        case 0:
            if name.trimmingCharacters(in: .whitespaces).isEmpty { return CheinCopy(zh: "请填写活动标题", en: "Enter an event title") }
            if place.isEmpty { return CheinCopy(zh: "请填写活动地点", en: "Enter an event location") }
            if start.isEmpty { return CheinCopy(zh: "请选择开始日期", en: "Choose a start date") }
            if end.isEmpty { return CheinCopy(zh: "请选择结束日期", en: "Choose an end date") }
            if cats.isEmpty { return CheinCopy(zh: "请选择至少一个活动类型", en: "Choose at least one event type") }
        case 1:
            if about.trimmingCharacters(in: .whitespaces).isEmpty { return CheinCopy(zh: "请填写活动说明", en: "Enter an event description") }
            if !cover { return CheinCopy(zh: "请上传活动封面", en: "Upload an event cover") }
        default:
            for ticket in tickets {
                if ticket.name.trimmingCharacters(in: .whitespaces).isEmpty { return CheinCopy(zh: "请填写票单名称", en: "Enter a ticket list name") }
                if Double(ticket.price) == nil || (Double(ticket.price) ?? -1) < 0 { return CheinCopy(zh: "请填写不小于 0 的有效票价", en: "Enter a price of 0 or more") }
                if (Int(ticket.stock) ?? 0) <= 0 { return CheinCopy(zh: "请填写有效的库存数量", en: "Enter a valid stock count") }
            }
            if !registered {
                if realName.trimmingCharacters(in: .whitespaces).isEmpty { return CheinCopy(zh: "请填写真实姓名", en: "Enter your real name") }
                if idCard.count != 18 { return CheinCopy(zh: "请填写 18 位身份证号", en: "Enter your 18-digit ID number") }
                if !consent { return CheinCopy(zh: "请先同意实名核验说明", en: "Please agree to the real-name verification notice first") }
            }
        }
        return nil
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    CheinBackButton { back() }
                    Spacer(minLength: CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)
                switch live {
                case "loading":
                    ScrollView { L18Skeleton(rows: 4) }
                case "error":
                    status(CheinCopy(zh: "暂时无法确认身份", en: "Can't confirm identity right now"), CheinCopy(zh: "身份校验失败，请重试", en: "Identity check failed. Try again"), L18Copy.retry) {
                        live = "normal"
                        report(CheinCopy(zh: "正在重新确认身份", en: "Checking identity again"))
                    }
                case "signed-out":
                    status(CheinCopy(zh: "登录后发布活动", en: "Log in to publish events"), nil, L18Copy.login) {
                        opened = CheinLink.to("login")
                        report(CheinCopy(zh: "已打开登录", en: "Opened log in"))
                    }
                case "no-permission":
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L18Label(copy: CheinCopy(zh: "发布活动", en: "Publish event"), style: .largeTitle, weight: .bold)
                        L18Label(copy: CheinCopy(zh: "暂时不能发布活动", en: "Can't publish events right now"), style: .title3, weight: .semibold)
                        L18Label(copy: CheinCopy(zh: "发布单场活动需要俱乐部主理人身份。", en: "Publishing a single event requires being a club manager."), style: .body, color: CheinColor.textSecondary)
                        CheinButton(L18Copy.back.text(lang)) { report(CheinCopy(zh: "已返回", en: "Went back")) }
                        CheinButton(CheinCopy(zh: "申请成为俱乐部主理人", en: "Apply to be a club manager").text(lang), kind: .secondary) {
                            opened = CheinLink.to("club-apply")
                            report(CheinCopy(zh: "已打开主理人申请", en: "Opened the host application"))
                        }
                    }
                    .padding(CheinSpace.side)
                    .frame(maxHeight: .infinity, alignment: .top)
                case "success", "review":
                    result
                default:
                    wizard
                }
            }
            if let ask { askCard(ask) }
        }
        .overlay(alignment: .bottom) { if let toast { L18Toast(copy: toast).padding(.bottom, CheinSpace.sectionTop) } }
        .sheet(item: $sheet) { sheetBody($0) }
        .onChange(of: state) { _, _ in live = state }
        .accessibilityIdentifier(opened ?? "publish-activity")
    }

    private var wizard: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L18Label(copy: CheinCopy(zh: "发布活动", en: "Publish event"), style: .largeTitle, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                    HStack(spacing: CheinSpace.cardGap) {
                        stepChip(0, CheinCopy(zh: "基本信息", en: "Basics"))
                        stepChip(1, CheinCopy(zh: "活动内容", en: "Event content"))
                        stepChip(2, CheinCopy(zh: "票务与合作", en: "Ticketing and partnerships"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if live == "failed" {
                        L18Banner(
                            title: CheinCopy(zh: "活动尚未发布", en: "Event not published yet"),
                            message: CheinCopy(zh: "发布失败，请重试", en: "Couldn't publish. Please try again."),
                            tone: .bad
                        )
                    }
                    if live == "submitting" {
                        L18Banner(title: CheinCopy(zh: "正在提交审核…", en: "Submitting for review…"), message: CheinCopy(zh: "请稍候，内容已保留。", en: "Please wait. Your content is saved."), tone: .info)
                    }
                    Group {
                        if step == 0 { stepBasic }
                        else if step == 1 { stepContent }
                        else { stepTicket }
                    }
                    .opacity(live == "submitting" ? 0.5 : 1)
                    .allowsHitTesting(live != "submitting")
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            HStack(spacing: CheinSpace.cardGap) {
                if step == 0 {
                    CheinButton(L18Copy.cancel.text(lang), kind: .secondary, action: back)
                } else {
                    CheinButton(CheinCopy(zh: "上一步", en: "Previous step").text(lang), kind: .secondary, enabled: live != "submitting") {
                        live = step == 2 ? "step2" : "normal"
                    }
                }
                L18GateButton(
                    title: step < 2 ? CheinCopy(zh: "下一步", en: "Next") : CheinCopy(zh: "发布", en: "Publish"),
                    ready: stepMissing == nil && live != "submitting",
                    missing: stepMissing ?? CheinCopy(zh: "请先填写必填项", en: "Fill in the required fields first"),
                    action: advance,
                    onMissing: { miss in
                        showErrors = true
                        if step < 2 {
                            report(CheinCopy(zh: "请先填写必填项", en: "Fill in the required fields first"))
                        } else {
                            ask = L18Ask(title: CheinCopy(zh: "还有必填项没填好", en: "Some required fields are still missing"), message: miss, confirm: L18Copy.fillIn, cancel: nil, danger: false, action: .missing)
                        }
                    }
                )
            }
            .padding(CheinSpace.side)
        }
    }

    private func stepChip(_ index: Int, _ title: CheinCopy) -> some View {
        Button {
            if index > step, let miss = stepMissing {
                showErrors = true
                report(miss)
            } else {
                live = ["normal", "step2", "step3"][index]
                showErrors = false
            }
        } label: {
            L18Label(copy: title, style: .caption, weight: .semibold, color: step == index ? CheinColor.primaryText : CheinColor.textPrimary, align: .center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(step == index ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var stepBasic: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            labeled(CheinCopy(zh: "活动标题", en: "Event title"), error: showErrors && name.isEmpty ? CheinCopy(zh: "请填写活动标题", en: "Enter an event title") : nil) {
                CheinField(CheinCopy(zh: "活动标题", en: "Event title").text(lang), text: $name)
            }
            choiceRow(CheinCopy(zh: "活动地点", en: "Event location"), place.isEmpty ? CheinCopy(zh: "选择活动地点", en: "Choose an event location") : CheinCopy(zh: place, en: placeEN(place)), error: showErrors && place.isEmpty ? CheinCopy(zh: "请填写活动地点", en: "Enter an event location") : nil) { sheet = .place }
            choiceRow(CheinCopy(zh: "活动日期", en: "Event date"), dateValue, error: showErrors && (start.isEmpty || end.isEmpty) ? CheinCopy(zh: start.isEmpty ? "请选择开始日期" : "请选择结束日期", en: start.isEmpty ? "Choose a start date" : "Choose an end date") : nil) { sheet = .time }
            choiceRow(CheinCopy(zh: "活动类型", en: "Event type"), cats.isEmpty ? CheinCopy(zh: "请选择活动类型", en: "Choose an event type") : CheinCopy(zh: cats.joined(separator: "、"), en: cats.map(catEnglish).joined(separator: ", ")), error: showErrors && cats.isEmpty ? CheinCopy(zh: "请选择至少一个活动类型", en: "Choose at least one event type") : nil) {
                catPick = cats
                sheet = .cats
            }
        }
    }

    private var dateValue: CheinCopy {
        if start.isEmpty && end.isEmpty { return CheinCopy(zh: "开始日期 – 结束日期", en: "Start – end") }
        return CheinCopy(zh: "\(start.isEmpty ? "开始日期" : start) – \(end.isEmpty ? "结束日期" : end)", en: "\(start.isEmpty ? "Start" : start) – \(end.isEmpty ? "End" : end)")
    }

    private var stepContent: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            labeled(CheinCopy(zh: "活动说明", en: "About this event"), error: showErrors && about.isEmpty ? CheinCopy(zh: "请填写活动说明", en: "Enter an event description") : nil) {
                L18Multiline(title: CheinCopy(zh: "活动说明", en: "About this event"), text: $about)
            }
            VStack(alignment: .leading) {
                L18Label(copy: CheinCopy(zh: "活动封面", en: "Event cover"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                Button { sheet = .cover } label: {
                    ZStack {
                        CheinColor.surface
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                            .clipShape(CheinRadius.continuous(CheinRadius.card))
                        if cover {
                            L18Label(copy: CheinCopy(zh: "封面已上传", en: "Cover uploaded"), style: .body, weight: .semibold)
                        } else {
                            L18Label(copy: CheinCopy(zh: "上传封面", en: "Upload a cover"), style: .body, color: CheinColor.textSecondary)
                        }
                    }
                }
                .buttonStyle(.plain)
                if cover {
                    CheinButton(CheinCopy(zh: "删除封面", en: "Remove cover").text(lang), kind: .secondary) {
                        cover = false
                        report(CheinCopy(zh: "已删除封面", en: "Cover deleted"))
                    }
                }
                if showErrors && !cover {
                    L18Label(copy: CheinCopy(zh: "请上传活动封面", en: "Upload an event cover"), style: .footnote, color: CheinColor.destructive)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            choiceRow(CheinCopy(zh: "选择模板", en: "Choose a template"), template.isEmpty ? CheinCopy(zh: "请选择模板", en: "Choose a template") : CheinCopy(zh: template, en: template), error: nil) { sheet = .templates }
        }
    }

    private var stepTicket: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18SectionTitle(copy: CheinCopy(zh: "合作者", en: "Collaborators"))
            L18Card {
                HStack {
                    L18Label(copy: CheinCopy(zh: "城瘾官方", en: "Chein"), style: .body, weight: .semibold)
                    Spacer(minLength: CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "主理人", en: "Host"), style: .footnote, color: CheinColor.textSecondary)
                }
                .padding(.horizontal, CheinSpace.side)
                ForEach(collabs, id: \.self) { name in
                    HStack {
                        L18Label(copy: CheinCopy(zh: name, en: name), style: .body)
                        Spacer(minLength: CheinSpace.side)
                        Button {
                            collabs.removeAll { $0 == name }
                            report(CheinCopy(zh: "已移除合作者", en: "Collaborator removed"))
                        } label: {
                            Image(systemName: "xmark").font(.chein(.body, weight: .semibold)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityLabel(Text(lang == .en ? "Remove \(name)" : "移除合作者 \(name)"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                CheinButton(CheinCopy(zh: "添加合作者", en: "Add collaborator").text(lang), kind: .secondary) { sheet = .collab }
                    .padding(.horizontal, CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            ForEach(tickets.indices, id: \.self) { index in
                L18Card {
                    HStack {
                        L18Label(copy: CheinCopy(zh: "票单名称\(index + 1)", en: "Ticket \(index + 1)"), style: .body, weight: .semibold)
                        Spacer(minLength: CheinSpace.side)
                        if index > 0 {
                            Button {
                                askRemove(index)
                            } label: {
                                L18Label(copy: L18Copy.delete, style: .footnote, weight: .semibold, color: CheinColor.destructive)
                                    .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    CheinField(CheinCopy(zh: "请输入票单名称", en: "Ticket name").text(lang), text: $tickets[index].name)
                    HStack {
                        CheinField(CheinCopy(zh: "票面价格（元）", en: "Price (CNY)").text(lang), text: $tickets[index].price)
                        CheinField(CheinCopy(zh: "票单库存", en: "Ticket stock").text(lang), text: $tickets[index].stock)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
            L18Card {
                L18Label(copy: CheinCopy(zh: "发布前摘要", en: "Pre-publish summary"), style: .body, weight: .semibold)
                    .padding(.horizontal, CheinSpace.side)
                L18Label(copy: summary, style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "添加票单", en: "Add ticket").text(lang), kind: .secondary) {
                tickets.append(Ticket(name: "", price: "", stock: "20"))
                dirty = true
                report(CheinCopy(zh: "已添加一张票单", en: "Ticket added"))
            }
            .padding(.horizontal, CheinSpace.side)
            L18SectionTitle(copy: CheinCopy(zh: "发布者实名", en: "Publisher's real name"))
            if registered {
                L18Label(copy: CheinCopy(zh: "已登记。如需变更实名信息，请联系平台客服。", en: "Already on file. Contact support to change it."), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            } else {
                labeled(CheinCopy(zh: "真实姓名", en: "Real name"), error: showErrors && realName.isEmpty ? CheinCopy(zh: "请填写真实姓名", en: "Enter your real name") : nil) {
                    CheinField(CheinCopy(zh: "与身份证一致", en: "Matches your ID card").text(lang), text: $realName)
                }
                labeled(CheinCopy(zh: "身份证号", en: "ID number"), error: showErrors && idCard.count != 18 ? CheinCopy(zh: "请填写 18 位身份证号", en: "Enter your 18-digit ID number") : nil) {
                    CheinField(CheinCopy(zh: "18 位", en: "18 digits").text(lang), text: $idCard)
                }
                Toggle(isOn: $consent) {
                    L18Label(copy: CheinCopy(zh: "同意向城瘾提供真实姓名与身份证号，仅用于发布人身份核验，不对外展示", en: "I agree to give Chein my real name and ID number, used only to verify the publisher's identity and never shown publicly"), style: .footnote)
                }
                .tint(CheinColor.success)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                if showErrors && !consent {
                    L18Label(copy: CheinCopy(zh: "请先同意实名核验说明", en: "Please agree to the real-name verification notice first"), style: .footnote, color: CheinColor.destructive)
                        .padding(.horizontal, CheinSpace.side)
                }
            }
        }
        .onChange(of: name) { _, _ in dirty = true }
    }

    private var summary: CheinCopy {
        let title = name.isEmpty ? (lang == .en ? "Untitled event" : "未命名活动") : name
        let when = start.isEmpty ? (lang == .en ? "date to be set" : "日期待定") : "\(start) 至 \(end)"
        let whereText = place.isEmpty ? (lang == .en ? "place to be chosen" : "待选择") : place
        return CheinCopy(
            zh: "\(name.isEmpty ? "未命名活动" : name)，\(start.isEmpty ? "日期待定" : "\(start) 至 \(end)")，地点：\(place.isEmpty ? "待选择" : place)，共 \(tickets.count) 种票单。",
            en: "\(title), \(when), at \(whereText), \(tickets.count) ticket types."
        )
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: live == "success" ? CheinCopy(zh: "活动已发布", en: "Event published") : CheinCopy(zh: "活动已提交审核", en: "Event submitted for review"), style: .title1, weight: .bold)
            L18Label(copy: live == "success" ? CheinCopy(zh: "发布成功，活动已进入项目列表。", en: "Published. The event is now in your project list.") : CheinCopy(zh: "审核通过后在活动列表展示，结果会通过消息通知你。", en: "Once approved, it appears in the event list, and you'll be notified of the result."), style: .body, color: CheinColor.textSecondary)
            Button {
                opened = CheinLink.to("activity-detail")
                report(CheinCopy(zh: "已打开活动", en: "Opened the event"))
            } label: {
                L18Card {
                    VStack(alignment: .leading) {
                        L18Label(copy: CheinCopy(zh: name.isEmpty ? "外滩夜行 · 周五场" : name, en: name.isEmpty ? "Bund Night Walk · Friday session" : name), style: .body, weight: .semibold)
                        L18Label(copy: CheinCopy(zh: "\((start.isEmpty ? "12月18日 19:30" : start)) · \(tickets.count) 个票种", en: "\((start.isEmpty ? "18 Dec 19:30" : start)) · \(tickets.count) ticket types"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            .buttonStyle(.plain)
            CheinButton(L18Copy.projects.text(lang)) {
                opened = CheinLink.to("my-projects")
                report(CheinCopy(zh: "已打开我的项目", en: "Opened my projects"))
            }
            CheinButton(CheinCopy(zh: "再发一场", en: "Host another").text(lang), kind: .secondary) {
                live = "normal"
                name = ""
                place = ""
                start = ""
                end = ""
                cats = []
                about = ""
                cover = false
                template = ""
                tickets = [Ticket(name: "", price: "", stock: "20")]
                registered = false
                report(CheinCopy(zh: "可以再发一场", en: "Ready for another event"))
            }
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func labeled<Inner: View>(_ title: CheinCopy, error: CheinCopy?, @ViewBuilder inner: () -> Inner) -> some View {
        VStack(alignment: .leading) {
            L18Label(copy: title, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            inner()
            if let error {
                L18Label(copy: error, style: .footnote, color: CheinColor.destructive)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func choiceRow(_ title: CheinCopy, _ value: CheinCopy, error: CheinCopy?, go: @escaping () -> Void) -> some View {
        Button(action: go) {
            VStack(alignment: .leading) {
                L18Label(copy: title, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                HStack {
                    L18Label(copy: value, style: .body)
                    Spacer(minLength: CheinSpace.side)
                    Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinSpace.fieldHeight)
                if let error { L18Label(copy: error, style: .footnote, color: CheinColor.destructive) }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private func sheetBody(_ kind: Sheet) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                switch kind {
                case .place:
                    L18SheetHeader(title: CheinCopy(zh: "选择活动地点", en: "Choose an event location"), onClose: { sheet = nil })
                    ForEach(places.indices, id: \.self) { index in
                        Button {
                            place = places[index].0
                            dirty = true
                            sheet = nil
                            report(CheinCopy(zh: "活动地点：\(places[index].0)", en: "Location: \(places[index].1)"))
                        } label: {
                            VStack(alignment: .leading) {
                                L18Label(copy: CheinCopy(zh: places[index].0, en: places[index].1), style: .body, weight: .semibold)
                                L18Label(copy: CheinCopy(zh: places[index].2, en: places[index].3), style: .footnote, color: CheinColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(.plain)
                    }
                case .cats:
                    L18SheetHeader(title: CheinCopy(zh: "选择活动类型", en: "Choose an event type"), complete: true, missing: L18Copy.gotIt, onClose: { sheet = nil }, onConfirm: {
                        cats = catPick
                        dirty = true
                        sheet = nil
                        report(CheinCopy(zh: "已选 \(cats.count) 个活动类型", en: "Selected \(cats.count) event types"))
                    })
                    L18Label(copy: CheinCopy(zh: "可多选 · 已选 \(catPick.count) 个", en: "Pick any · \(catPick.count) selected"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    FlexChips(titles: zip(catOptions, catEN).map { CheinCopy(zh: $0.0, en: $0.1) }, selected: catPick) { title in
                        if catPick.contains(title) { catPick.removeAll { $0 == title } } else { catPick.append(title) }
                    }
                case .time:
                    L18SheetHeader(title: CheinCopy(zh: "设置活动时间", en: "Set activity time"), onClose: { sheet = nil })
                    HStack {
                        Button { timePhase = 0 } label: {
                            L18Label(copy: CheinCopy(zh: "开始", en: "Start"), style: .body, weight: .semibold, color: timePhase == 0 ? CheinColor.primaryText : CheinColor.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                .background(timePhase == 0 ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        Button {
                            if start.isEmpty {
                                report(CheinCopy(zh: "请先完成开始时间", en: "Finish the start time first"))
                            } else { timePhase = 1 }
                        } label: {
                            L18Label(copy: CheinCopy(zh: "结束", en: "End"), style: .body, weight: .semibold, color: timePhase == 1 ? CheinColor.primaryText : CheinColor.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                .background(timePhase == 1 ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    ForEach(["12月12日 19:30", "12月18日 19:30", "12月19日 10:00", "12月20日 14:00"], id: \.self) { slot in
                        Button {
                            if timePhase == 0 { start = slot } else { end = slot }
                            dirty = true
                        } label: {
                            L18Label(copy: CheinCopy(zh: slot, en: slot), style: .body)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                                .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(.plain)
                    }
                    CheinButton((timePhase == 0 ? CheinCopy(zh: "下一步", en: "Next") : CheinCopy(zh: "完成", en: "Done")).text(lang)) {
                        if timePhase == 0 {
                            if start.isEmpty { start = "12月18日 19:30" }
                            timePhase = 1
                        } else {
                            if end.isEmpty { end = "12月18日 22:00" }
                            if end <= start {
                                report(CheinCopy(zh: "结束时间要晚于开始时间", en: "The end has to be after the start"))
                                return
                            }
                            sheet = nil
                            report(CheinCopy(zh: "已设置活动时间", en: "Event time set"))
                        }
                    }
                    .padding(CheinSpace.side)
                case .templates:
                    L18SheetHeader(title: CheinCopy(zh: "我的模板", en: "My templates"), onClose: { sheet = nil })
                    ForEach(templates, id: \.self) { item in
                        Button {
                            if item == "分支剧情" {
                                report(CheinCopy(zh: "审核通过后才能选用", en: "You can use it after it passes review"))
                                return
                            }
                            template = item
                            dirty = true
                            sheet = nil
                            report(CheinCopy(zh: "已选用「\(item)」", en: "Using “\(item)”"))
                        } label: {
                            L18Label(copy: CheinCopy(zh: item, en: item), style: .body)
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                                .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(.plain)
                    }
                    CheinButton(CheinCopy(zh: "创建节点玩法", en: "Create node game").text(lang), kind: .secondary) {
                        opened = CheinLink.to("publish-template")
                        sheet = nil
                        report(CheinCopy(zh: "已打开创建玩法", en: "Opened create game"))
                    }
                    .padding(CheinSpace.side)
                case .collab:
                    L18SheetHeader(title: CheinCopy(zh: "选择合作者", en: "Choose a partner"), onClose: { sheet = nil })
                    L18Label(copy: CheinCopy(zh: "合作者可编辑内容，不参与结算", en: "Collaborators can edit content and don't take part in settlement"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    ForEach(people, id: \.self) { person in
                        HStack {
                            L18Label(copy: CheinCopy(zh: person, en: person), style: .body)
                            Spacer(minLength: CheinSpace.side)
                            if person == peopleBlocked {
                                CheinButton(CheinCopy(zh: "无法邀请", en: "Can't invite").text(lang), kind: .secondary, enabled: false, disabledReason: CheinCopy(zh: "该用户暂时无法邀请", en: "This user can't be invited right now").text(lang)) {}
                            } else {
                                let on = collabs.contains(person)
                                CheinButton((on ? CheinCopy(zh: "已邀请", en: "Invited") : CheinCopy(zh: "邀请", en: "Invite")).text(lang), kind: .secondary) {
                                    if on { collabs.removeAll { $0 == person }; report(CheinCopy(zh: "已取消邀请", en: "Invite removed")) }
                                    else { collabs.append(person); report(CheinCopy(zh: "已邀请 \(person)", en: "Invited \(person)")) }
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                case .cover:
                    L18MenuSheet(title: CheinCopy(zh: "活动封面", en: "Event cover"), items: [
                        L18MenuItem(id: "camera", title: CheinCopy(zh: "拍照", en: "Take photo")),
                        L18MenuItem(id: "album", title: CheinCopy(zh: "从相册选择", en: "Choose from Photos"))
                    ]) { _ in
                        cover = true
                        dirty = true
                        sheet = nil
                        report(CheinCopy(zh: "封面已上传", en: "Cover uploaded"))
                    }
                }
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationBackground(CheinColor.ground)
    }

    private func status(_ title: CheinCopy, _ detail: CheinCopy?, _ button: CheinCopy, go: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: CheinCopy(zh: "发布活动", en: "Publish event"), style: .largeTitle, weight: .bold)
            L18Label(copy: title, style: .title3, weight: .semibold)
            if let detail { L18Label(copy: detail, style: .body, color: CheinColor.textSecondary) }
            CheinButton(button.text(lang), action: go)
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func back() {
        let editing = ["normal", "step2", "step3", "failed"].contains(live)
        if editing && dirty {
            ask = L18Ask(title: CheinCopy(zh: "放弃未发布的活动？", en: "Discard unpublished event?"), message: CheinCopy(zh: "已填写的内容不会保存。", en: "What you've entered won't be saved."), confirm: L18Copy.giveUp, cancel: L18Copy.keepEditing, danger: true, action: .discard)
        } else {
            report(CheinCopy(zh: "已返回", en: "Went back"))
        }
    }

    private func advance() {
        showErrors = false
        if step == 0 { live = "step2" }
        else if step == 1 { live = "step3" }
        else {
            live = "success"
            report(CheinCopy(zh: "活动已发布", en: "Event published"))
        }
    }

    private func askRemove(_ index: Int) {
        let ticket = tickets[index]
        let title = ticket.name.isEmpty ? "这个票单会被删除。" : "「\(ticket.name)」会被删除。"
        ask = L18Ask(
            title: CheinCopy(zh: "删除票单\(index + 1)？", en: "Delete ticket \(index + 1)?"),
            message: CheinCopy(zh: title, en: ticket.name.isEmpty ? "This ticket will be removed." : "“\(ticket.name)” will be removed."),
            confirm: L18Copy.delete,
            cancel: L18Copy.cancel,
            danger: true,
            action: .discard
        )
        pendingDelete = index
    }

    @State private var pendingDelete: Int?

    private func askCard(_ box: L18Ask<Ask>) -> some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L18DialogCard(title: box.title, message: box.message, confirm: box.confirm, cancel: box.cancel, danger: box.danger, onConfirm: {
                if box.action == .discard, let index = pendingDelete, tickets.indices.contains(index), box.title.zh.hasPrefix("删除票单") {
                    tickets.remove(at: index)
                    pendingDelete = nil
                    report(CheinCopy(zh: "已删除票单", en: "Ticket removed"))
                } else if box.action == .discard {
                    report(CheinCopy(zh: "已放弃这场活动", en: "Event discarded"))
                }
                ask = nil
            }, onCancel: {
                pendingDelete = nil
                ask = nil
            })
        }
    }

    private func placeEN(_ zh: String) -> String {
        places.first { $0.0 == zh }?.1 ?? zh
    }

    private func catEnglish(_ zh: String) -> String {
        if let index = catOptions.firstIndex(of: zh) { return catEN[index] }
        return zh
    }

    private func report(_ copy: CheinCopy) { toast = copy }
}

private struct FlexChips: View {
    @Environment(\.cheinLang) private var lang
    var titles: [CheinCopy]
    var selected: [String]
    var toggle: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            ForEach(titles, id: \.zh) { title in
                CheinChip(title.text(lang), isOn: selected.contains(title.zh)) { toggle(title.zh) }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

#Preview("publish-activity") {
    PublishActivityScreen(state: "normal")
}
