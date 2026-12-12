import SwiftUI
import CheinDesign

struct PublishActivityScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var name: String
    @State private var place: String
    @State private var start: ActivityClock.Stamp?
    @State private var end: ActivityClock.Stamp?
    @State private var cats: [String]
    @State private var about: String
    @State private var cover = false
    @State private var template: String
    @State private var collabs: [String]
    @State private var tickets: [Ticket]
    @State private var realName: String
    @State private var idCard: String
    @State private var consent: Bool
    @State private var registered: Bool
    @State private var dirty = false
    @State private var errors: [String: CheinCopy] = [:]
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var sheet: Sheet?
    @State private var ask: L18Ask<Ask>?
    @State private var pendingDelete: Int?
    @State private var flow = false
    @State private var submitToken = 0
    @State private var catPick: [String] = []
    @State private var tplQuery = ""
    @State private var tplPick = ""
    @State private var collabQuery = ""
    @State private var time = TimeDraft()
    @State private var coverAsk = false

    struct Ticket: Identifiable, Equatable {
        var id = UUID()
        var name: String
        var price: String
        var stock: String
    }

    struct TimeDraft {
        var active = "start"
        var start = ActivityClock.Stamp(day: 1, hour: 19, minute: 6)
        var end: ActivityClock.Stamp?
        var unlocked = false
    }

    enum Sheet: String, Identifiable {
        case place, cats, time, templates, collab
        var id: String { rawValue }
    }

    enum Ask: Equatable { case discard, missing, deleteTicket }

    init(state: String) {
        self.state = state
        _live = State(initialValue: state)
        let seeded = Self.seed(state)
        _name = State(initialValue: seeded.name)
        _place = State(initialValue: seeded.place)
        _start = State(initialValue: seeded.start)
        _end = State(initialValue: seeded.end)
        _cats = State(initialValue: seeded.cats)
        _about = State(initialValue: seeded.about)
        _cover = State(initialValue: seeded.cover)
        _template = State(initialValue: seeded.template)
        _collabs = State(initialValue: [])
        _tickets = State(initialValue: seeded.tickets)
        _realName = State(initialValue: "")
        _idCard = State(initialValue: "")
        _consent = State(initialValue: false)
        _registered = State(initialValue: seeded.registered)
    }

    private var step: Int {
        switch live {
        case "step2": return 1
        case "step3", "submitting", "failed": return 2
        default: return 0
        }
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
                    ScrollView {
                        L18Label(copy: CheinCopy(zh: "发布活动", en: "Publish event"), style: .largeTitle, weight: .bold)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                        L18Skeleton(rows: 3)
                    }
                case "error":
                    status(
                        CheinCopy(zh: "暂时无法确认身份", en: "Can't confirm identity right now"),
                        CheinCopy(zh: "身份校验失败，请重试", en: "Identity check failed. Try again"),
                        L18Copy.retry
                    ) {
                        live = "normal"
                        report(CheinCopy(zh: "正在重新确认身份", en: "Checking identity again"))
                    }
                case "signed-out":
                    status(CheinCopy(zh: "登录后发布活动", en: "Log in to publish events"), nil, L18Copy.login) {
                        opened = CheinLink.to("login")
                        report(CheinCopy(zh: "已打开登录", en: "Opened log in"))
                    }
                case "no-permission":
                    permission
                case "success", "review":
                    result
                case "normal", "step2", "step3", "submitting", "failed":
                    wizard
                default:
                    wizard
                }
            }
            if let ask { askCard(ask) }
            if coverAsk { coverSheet }
        }
        .overlay(alignment: .bottom) { if let toast { L18Toast(copy: toast).padding(.bottom, CheinSpace.sectionTop) } }
        .l18Stage(item: $sheet) { sheetBody($0) }
        .l18SwipeBack(enabled: sheet == nil && ask == nil && !coverAsk, perform: back)
        .animation(CheinMotion.pop, value: ask)
        .animation(CheinMotion.pop, value: coverAsk)
        .onChange(of: state) { _, new in apply(new) }
        .task(id: submitToken) { await finishSubmit() }
        .accessibilityIdentifier(opened ?? "publish-activity")
    }

    private var permission: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: CheinCopy(zh: "发布活动", en: "Publish event"), style: .largeTitle, weight: .bold)
            Image(systemName: "lock")
                .font(.chein(.title2, weight: .semibold))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .foregroundStyle(CheinColor.textSecondary)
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
    }

    private var wizard: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L18Label(copy: CheinCopy(zh: "发布活动", en: "Publish event"), style: .largeTitle, weight: .bold)
                            .padding(.horizontal, CheinSpace.side)
                        stepDots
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
                .onChange(of: errors.count) { _, count in
                    guard count > 0, let id = firstErrorKey(step) else { return }
                    withAnimation(CheinMotion.sheet) { proxy.scrollTo(id, anchor: .center) }
                }
            }
            bar
        }
    }

    private var stepDots: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            stepDot(0, CheinCopy(zh: "基本信息", en: "Basics"))
            stepDot(1, CheinCopy(zh: "活动内容", en: "Event content"))
            stepDot(2, CheinCopy(zh: "票务与合作", en: "Ticketing and partnerships"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func stepDot(_ index: Int, _ title: CheinCopy) -> some View {
        Button { go(index) } label: {
            HStack(alignment: .center, spacing: 6) {
                Capsule()
                    .fill(index == step ? CheinColor.textPrimary : index < step ? CheinColor.success : CheinColor.textTertiary)
                    .frame(width: index == step ? CheinSpace.side : CheinRadius.xs, height: CheinRadius.xs)
                L18Label(
                    copy: title,
                    style: .footnote,
                    weight: index == step ? .bold : .medium,
                    color: index == step ? CheinColor.textPrimary : index < step ? CheinColor.textSecondary : CheinColor.textTertiary
                )
            }
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L18PressStyle())
        .accessibilityAddTraits(index == step ? .isSelected : [])
    }

    private var bar: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            if step == 0 {
                CheinButton(L18Copy.cancel.text(lang), kind: .secondary, action: back)
            } else {
                CheinButton(CheinCopy(zh: "上一步", en: "Previous step").text(lang), kind: .secondary, enabled: live != "submitting") {
                    errors = [:]
                    live = step == 2 ? "step2" : "normal"
                }
            }
            L18GateButton(
                title: step < 2 ? CheinCopy(zh: "下一步", en: "Next") : CheinCopy(zh: "发布", en: "Publish"),
                ready: stepErrors(step).isEmpty && live != "submitting",
                missing: CheinCopy(zh: "请先填写必填项", en: "Fill in the required fields first"),
                action: {
                    if step < 2 { go(step + 1) } else { submit() }
                },
                onMissing: { _ in
                    if step < 2 {
                        errors = stepErrors(step)
                        report(CheinCopy(zh: "请先填写必填项", en: "Fill in the required fields first"))
                    } else {
                        submit()
                    }
                }
            )
        }
        .padding(CheinSpace.side)
    }

    private var stepBasic: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            fieldBlock("name", CheinCopy(zh: "活动标题", en: "Event title"), required: true) {
                TextField(CheinCopy(zh: "活动标题", en: "Event title").text(lang), text: edited($name, limit: 30, clear: "name", showEnglish: true))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            choiceBlock("addr", CheinCopy(zh: "活动地点", en: "Event location"), value: place.isEmpty ? nil : placeCopy(place), placeholder: CheinCopy(zh: "选择活动地点", en: "Choose an event location")) {
                sheet = .place
            }
            choiceBlock("date", CheinCopy(zh: "活动日期", en: "Event date"), value: dateValue, placeholder: CheinCopy(zh: "开始日期 – 结束日期", en: "Start date – End date")) {
                openTime()
            }
            choiceBlock("cats", CheinCopy(zh: "活动类型", en: "Event type"), value: cats.isEmpty ? nil : CheinCopy(zh: cats.joined(separator: "、"), en: cats.map(ActivityData.catEN).joined(separator: ", ")), placeholder: CheinCopy(zh: "请选择活动类型", en: "Choose an event type")) {
                catPick = cats
                sheet = .cats
            }
        }
    }

    private var dateValue: CheinCopy? {
        guard start != nil || end != nil else { return nil }
        let a = start.map { ActivityClock.format($0, lang: .zh) } ?? "开始日期"
        let b = end.map { ActivityClock.format($0, lang: .zh) } ?? "结束日期"
        let ae = start.map { ActivityClock.format($0, lang: .en) } ?? "Start date"
        let be = end.map { ActivityClock.format($0, lang: .en) } ?? "End date"
        return CheinCopy(zh: "\(a) – \(b)", en: "\(ae) – \(be)")
    }

    private var stepContent: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            fieldBlock("desc", CheinCopy(zh: "活动说明", en: "About this event"), required: true) {
                TextField(CheinCopy(zh: "活动说明", en: "About this event").text(lang), text: edited($about, limit: 0, clear: "desc"), axis: .vertical)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(4...8)
                    .frame(minHeight: CheinSpace.rowHeight * 2, alignment: .topLeading)
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18Req(copy: CheinCopy(zh: "活动封面", en: "Event cover"))
                Button { coverAsk = true } label: {
                    ZStack(alignment: .topTrailing) {
                        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                            .strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
                            .background {
                                if cover { CheinColor.secondaryFill }
                            }
                            .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                            .overlay {
                                if cover {
                                    Image(systemName: "photo")
                                        .font(.chein(.title2))
                                        .foregroundStyle(CheinColor.textSecondary)
                                } else {
                                    VStack(spacing: 6) {
                                        Image(systemName: "camera")
                                            .font(.chein(.title3))
                                        L18Label(copy: CheinCopy(zh: "上传封面", en: "Upload cover"), style: .footnote, color: CheinColor.textSecondary, align: .center)
                                    }
                                    .foregroundStyle(CheinColor.textSecondary)
                                }
                            }
                        if cover {
                            Button {
                                cover = false
                                report(CheinCopy(zh: "已删除封面", en: "Cover deleted"))
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.chein(.caption, weight: .bold))
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(CheinColor.ground.opacity(0.72), in: Circle())
                            }
                            .buttonStyle(L18PressStyle())
                            .foregroundStyle(CheinColor.textPrimary)
                            .accessibilityLabel(Text(CheinCopy(zh: "删除活动封面", en: "Delete event cover").text(lang)))
                        }
                    }
                }
                .buttonStyle(L18PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: cover ? "更换活动封面" : "上传活动封面", en: cover ? "Change event cover" : "Upload event cover").text(lang)))
                if let err = errors["cover"] { L18ErrorLine(copy: err) }
            }
            .padding(.horizontal, CheinSpace.side)
            .id("cover")
            choiceBlock("tpl", CheinCopy(zh: "选择模板", en: "Choose a template"), required: false, value: template.isEmpty ? nil : ActivityData.gameTitle(template), placeholder: CheinCopy(zh: "请选择模板", en: "Choose a template")) {
                tplPick = template
                tplQuery = ""
                sheet = .templates
            }
        }
    }

    private var stepTicket: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18Label(copy: CheinCopy(zh: "合作者", en: "Collaborators"), style: .body, weight: .semibold)
                    .padding(.horizontal, CheinSpace.side)
                VStack(spacing: 0) {
                    collabRow(CheinCopy(zh: "探索者", en: "Explorer"), badge: CheinCopy(zh: "主理人", en: "Host"), removable: false)
                    ForEach(collabs, id: \.self) { id in
                        collabRow(ActivityData.personCopy(id), badge: nil, removable: true) {
                            collabs.removeAll { $0 == id }
                            dirty = true
                            report(CheinCopy(zh: "已移除合作者", en: "Collaborator removed"))
                        }
                    }
                    Button { collabQuery = ""; sheet = .collab } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                            L18Label(copy: CheinCopy(zh: "添加合作者", en: "Add collaborator"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .overlay(RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous).strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                    }
                    .buttonStyle(L18PressStyle())
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(CheinSpace.side)
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
            }
            ForEach(tickets.indices, id: \.self) { index in
                ticketCard(index)
            }
            VStack(alignment: .leading, spacing: 4) {
                L18Label(copy: CheinCopy(zh: "发布前摘要", en: "Pre-publish summary"), style: .footnote, weight: .semibold, color: CheinColor.accent)
                L18Label(copy: summary, style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.accent.opacity(0.12), in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "添加票单", en: "Add ticket").text(lang), kind: .secondary) {
                tickets.append(Ticket(name: "", price: "", stock: "20"))
                dirty = true
            }
            .padding(.horizontal, CheinSpace.side)
            L18Label(copy: CheinCopy(zh: "发布者实名", en: "Publisher's real name"), style: .body, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.sectionTop)
            if registered {
                L18Label(copy: CheinCopy(zh: "已登记。如需变更实名信息，请联系平台客服。", en: "Registered. To change your verified identity, contact platform Support."), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            } else {
                fieldBlock("realName", CheinCopy(zh: "真实姓名", en: "Real name"), required: true) {
                    TextField(CheinCopy(zh: "与身份证一致", en: "Matches your ID card").text(lang), text: edited($realName, limit: 20, clear: "realName"))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityLabel(Text(CheinCopy(zh: "真实姓名，必填", en: "Real name, required").text(lang)))
                }
                fieldBlock("idCard", CheinCopy(zh: "身份证号", en: "ID number"), required: true) {
                    TextField(CheinCopy(zh: "18 位", en: "18 digits").text(lang), text: edited($idCard, limit: 18, clear: "idCard"))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityLabel(Text(CheinCopy(zh: "身份证号，必填", en: "ID number, required").text(lang)))
                }
                Button {
                    consent.toggle()
                    dirty = true
                    errors["consent"] = nil
                } label: {
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        Image(systemName: consent ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title3))
                            .foregroundStyle(consent ? CheinColor.success : CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L18Label(copy: CheinCopy(zh: "同意向城瘾提供真实姓名与身份证号，仅用于发布人身份核验，不对外展示", en: "I agree to give Chein my real name and ID number, used only to verify the publisher's identity and never shown publicly"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(L18PressStyle())
                .padding(.horizontal, CheinSpace.side)
                .accessibilityAddTraits(consent ? .isSelected : [])
                if let err = errors["consent"] {
                    L18ErrorLine(copy: err).padding(.horizontal, CheinSpace.side).id("consent")
                }
            }
            if live == "failed" {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L18Label(copy: CheinCopy(zh: "活动尚未发布", en: "Event not published yet"), style: .body, weight: .semibold)
                    L18Label(copy: CheinCopy(zh: "发布失败，请重试", en: "Couldn't publish. Please try again."), style: .footnote, color: CheinColor.textSecondary)
                    CheinButton(L18Copy.retry.text(lang), kind: .secondary, action: submit)
                }
                .padding(CheinSpace.side)
                .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private func collabRow(_ name: CheinCopy, badge: CheinCopy?, removable: Bool, remove: (() -> Void)? = nil) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            Text(String(name.zh.prefix(1)))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.accent.opacity(0.55), in: Circle())
            L18Label(copy: name, style: .body)
            Spacer(minLength: CheinSpace.side)
            if let badge {
                L18Label(copy: badge, style: .caption, weight: .semibold, color: CheinColor.warning)
                    .padding(.horizontal, CheinSpace.cardGap)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.warning.opacity(0.16), in: Capsule())
            }
            if removable, let remove {
                Button(action: remove) {
                    Image(systemName: "xmark")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.destructive)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(L18PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "移除合作者 \(name.zh)", en: "Remove collaborator \(name.en)").text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func ticketCard(_ index: Int) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                L18Req(copy: CheinCopy(zh: "票单名称\(index + 1)", en: "Ticket name \(index + 1)"), style: .body, color: CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                if index > 0 {
                    Button { askRemove(index) } label: {
                        L18Label(copy: L18Copy.delete, style: .footnote, weight: .semibold, color: CheinColor.destructive)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L18PressStyle())
                }
            }
            TextField(CheinCopy(zh: "请输入票单名称", en: "Enter a ticket list name").text(lang), text: ticketName(index))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinHit.minimum)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            if let err = errors["tn\(index)"] { L18ErrorLine(copy: err) }
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                VStack(alignment: .leading, spacing: 6) {
                    L18Req(copy: CheinCopy(zh: "票面价格（元）", en: "Ticket price (CNY)"), style: .caption)
                    numberBox($tickets[index].price, label: CheinCopy(zh: "票面价格", en: "Face value"))
                    if let err = errors["tp\(index)"] { L18ErrorLine(copy: err) }
                }
                VStack(alignment: .leading, spacing: 6) {
                    L18Req(copy: CheinCopy(zh: "票单库存", en: "Ticket stock"), style: .caption)
                    numberBox($tickets[index].stock, label: CheinCopy(zh: "票单库存", en: "Ticket stock"))
                    if let err = errors["ts\(index)"] { L18ErrorLine(copy: err) }
                }
            }
        }
        .l18Card(bad: errors["tn\(index)"] != nil || errors["tp\(index)"] != nil || errors["ts\(index)"] != nil)
        .id("tk\(index)")
    }

    private func numberBox(_ text: Binding<String>, label: CheinCopy) -> some View {
        HStack(spacing: 0) {
            Button {
                stepNumber(text, delta: -1)
            } label: {
                Text("−").font(.chein(.title3)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(L18PressStyle())
            TextField(label.text(lang), text: Binding(
                get: { text.wrappedValue },
                set: { text.wrappedValue = $0; dirty = true }
            ))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .frame(minHeight: CheinHit.minimum)
            Button {
                stepNumber(text, delta: 1)
            } label: {
                Text("+").font(.chein(.title3)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(L18PressStyle())
        }
        .foregroundStyle(CheinColor.textPrimary)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label.text(lang))
    }

    private func stepNumber(_ text: Binding<String>, delta: Int) {
        let current = Double(text.wrappedValue) ?? 0
        let next = max(0, current + Double(delta))
        text.wrappedValue = next == floor(next) ? String(Int(next)) : String(next)
        dirty = true
    }

    private var summary: CheinCopy {
        let titleZH = name.isEmpty ? "未命名活动" : name
        let titleEN = name.isEmpty ? "Untitled event" : name
        let whenZH: String
        let whenEN: String
        if let start {
            let endZH = end.map { " 至 " + ActivityClock.format($0, lang: .zh) } ?? ""
            let endEN = end.map { " to " + ActivityClock.format($0, lang: .en) } ?? ""
            whenZH = ActivityClock.format(start, lang: .zh) + endZH
            whenEN = ActivityClock.format(start, lang: .en) + endEN
        } else {
            whenZH = "日期待定"
            whenEN = "Date TBD"
        }
        let whereZH = place.isEmpty ? "待选择" : place
        let whereEN = place.isEmpty ? "To be selected" : placeCopy(place).en
        return CheinCopy(
            zh: "\(titleZH)，\(whenZH)，地点：\(whereZH)，共 \(tickets.count) 种票单。",
            en: "\(titleEN), \(whenEN), place: \(whereEN), \(tickets.count) ticket types."
        )
    }

    private var result: some View {
        let ok = live == "success"
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: ok ? "checkmark" : "clock")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(ok ? CheinColor.success : CheinColor.warning)
                    .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
                    .background((ok ? CheinColor.success : CheinColor.warning).opacity(0.16), in: Circle())
                L18Label(copy: ok ? CheinCopy(zh: "活动已发布", en: "Event published") : CheinCopy(zh: "活动已提交审核", en: "Event submitted for review"), style: .title2, weight: .bold, align: .center)
                L18Label(copy: ok ? CheinCopy(zh: "发布成功，活动已进入项目列表。", en: "Published. The event is now in your project list.") : CheinCopy(zh: "审核通过后在活动列表展示，结果会通过消息通知你。", en: "Once approved, it appears in the event list, and you'll be notified of the result."), style: .body, color: CheinColor.textSecondary, align: .center)
            }
            .frame(maxWidth: .infinity)
            Button {
                opened = CheinLink.to("activity-detail")
                report(CheinCopy(zh: "已打开活动", en: "Opened the event"))
            } label: {
                HStack(spacing: CheinSpace.cardGap) {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .fill(CheinColor.secondaryFill)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .overlay { Image(systemName: "photo").foregroundStyle(CheinColor.textSecondary) }
                    VStack(alignment: .leading, spacing: 2) {
                        L18Label(copy: CheinCopy(zh: name.isEmpty ? "外滩夜行 · 周五场" : name, en: name.isEmpty ? "Bund Night Walk · Friday session" : L18English.of(name)), style: .body, weight: .semibold)
                        L18Label(copy: resultMeta, style: .footnote, color: CheinColor.textTertiary)
                    }
                    Spacer(minLength: CheinSpace.side)
                    Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                }
                .padding(CheinSpace.side)
                .frame(minHeight: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L18PressStyle())
            CheinButton(L18Copy.projects.text(lang)) {
                opened = CheinLink.to("my-projects")
                report(CheinCopy(zh: "已打开我的项目", en: "Opened my projects"))
            }
            CheinButton(CheinCopy(zh: "再发一场", en: "Host another").text(lang), kind: .secondary) {
                apply("normal")
                report(CheinCopy(zh: "可以再发一场", en: "Ready for another event"))
            }
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var resultMeta: CheinCopy {
        let whenZH = start.map { ActivityClock.format($0, lang: .zh) } ?? "12月18日 19:30"
        let whenEN = start.map { ActivityClock.format($0, lang: .en) } ?? "Dec 18, 19:30"
        return CheinCopy(zh: "\(whenZH) · \(tickets.count) 个票种", en: "\(whenEN) · \(tickets.count) ticket types")
    }

    private func fieldBlock<Inner: View>(_ id: String, _ title: CheinCopy, required: Bool, @ViewBuilder inner: () -> Inner) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if required { L18Req(copy: title, style: .body, color: CheinColor.textPrimary) }
            else { L18Label(copy: title, style: .body, weight: .semibold) }
            inner()
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                .overlay {
                    if errors[id] != nil {
                        CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.destructive, lineWidth: 1.5)
                    }
                }
            if let err = errors[id] { L18ErrorLine(copy: err) }
        }
        .padding(.horizontal, CheinSpace.side)
        .id(id)
    }

    private func choiceBlock(_ id: String, _ title: CheinCopy, required: Bool = true, value: CheinCopy?, placeholder: CheinCopy, go: @escaping () -> Void) -> some View {
        Button(action: go) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if required { L18Req(copy: title, style: .body, color: CheinColor.textPrimary) }
                else { L18Label(copy: title, style: .body, weight: .semibold) }
                HStack {
                    L18Label(copy: value ?? placeholder, style: .body, color: value == nil ? CheinColor.textTertiary : CheinColor.textPrimary)
                    Spacer(minLength: CheinSpace.side)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                .overlay {
                    if errors[id] != nil {
                        CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.destructive, lineWidth: 1.5)
                    }
                }
                if let err = errors[id] { L18ErrorLine(copy: err) }
            }
        }
        .buttonStyle(L18PressStyle())
        .padding(.horizontal, CheinSpace.side)
        .id(id)
    }

    @ViewBuilder
    private func sheetBody(_ kind: Sheet) -> some View {
        switch kind {
        case .place: placeSheet
        case .cats: catSheet
        case .time: timeSheet
        case .templates: templateSheet
        case .collab: collabSheet
        }
    }

    private var placeSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18SheetHeader(title: CheinCopy(zh: "选择活动地点", en: "Choose an event location"), onClose: { sheet = nil })
                ForEach(ActivityData.places, id: \.key) { poi in
                    Button {
                        place = poi.key
                        dirty = true
                        errors["addr"] = nil
                        sheet = nil
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                L18Label(copy: poi.title, style: .body, weight: .medium)
                                L18Label(copy: poi.sub, style: .footnote, color: CheinColor.textTertiary)
                            }
                            Spacer(minLength: CheinSpace.side)
                            if place == poi.key {
                                Image(systemName: "checkmark").font(.chein(.body, weight: .bold))
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .buttonStyle(L18PressStyle())
                    .foregroundStyle(CheinColor.textPrimary)
                }
            }
        }
        .l18Sheet()
    }

    private var catSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18SheetHeader(title: CheinCopy(zh: "选择活动类型", en: "Choose an event type"), complete: true, missing: L18Copy.gotIt, onClose: { sheet = nil }, onConfirm: {
                    cats = catPick
                    dirty = true
                    if !cats.isEmpty { errors["cats"] = nil }
                    sheet = nil
                })
                L18Label(copy: CheinCopy(zh: "可多选 · 已选 \(catPick.count) 个", en: "Multi-select · Selected \(catPick.count)"), style: .footnote, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
                L18Flow(spacing: CheinSpace.cardGap) {
                    ForEach(ActivityData.cats, id: \.zh) { item in
                        let on = catPick.contains(item.zh)
                        Button {
                            if on { catPick.removeAll { $0 == item.zh } } else { catPick.append(item.zh) }
                        } label: {
                            HStack(spacing: 6) {
                                L18Label(copy: item, style: .body, color: on ? CheinColor.success : CheinColor.textPrimary)
                                if on { Image(systemName: "checkmark").font(.chein(.footnote, weight: .bold)).foregroundStyle(CheinColor.success) }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(on ? CheinColor.success.opacity(0.16) : CheinColor.secondaryFill, in: Capsule())
                            .overlay(Capsule().strokeBorder(on ? CheinColor.success : CheinColor.textTertiary, lineWidth: 1))
                        }
                        .buttonStyle(L18PressStyle())
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .l18Sheet()
    }

    private var timeSheet: some View {
        let current = time.active == "start" ? time.start : (time.end ?? time.start)
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18SheetHeader(title: CheinCopy(zh: "设置活动时间", en: "Set activity time"), onClose: { sheet = nil })
                HStack(spacing: CheinRadius.xs) {
                    timeCard("start", CheinCopy(zh: "开始", en: "Start"), value: CheinCopy(zh: ActivityClock.format(time.start, lang: .zh), en: ActivityClock.format(time.start, lang: .en)), locked: false)
                    timeCard("end", time.unlocked ? CheinCopy(zh: "结束", en: "End") : CheinCopy(zh: "结束（下一步）", en: "End (next step)"), value: time.unlocked && time.end != nil ? CheinCopy(zh: ActivityClock.format(time.end!, lang: .zh), en: ActivityClock.format(time.end!, lang: .en)) : CheinCopy(zh: "下一步后自动建议", en: "Suggested after the next step"), locked: !time.unlocked)
                }
                .padding(.horizontal, CheinSpace.side)
                HStack {
                    L18Label(copy: CheinCopy(zh: "日期", en: "Date"), style: .caption, color: CheinColor.textTertiary, align: .center).frame(maxWidth: .infinity)
                    L18Label(copy: CheinCopy(zh: "时", en: "Hour"), style: .caption, color: CheinColor.textTertiary, align: .center).frame(maxWidth: .infinity)
                    L18Label(copy: CheinCopy(zh: "分", en: "Min"), style: .caption, color: CheinColor.textTertiary, align: .center).frame(maxWidth: .infinity)
                }
                .padding(.horizontal, CheinSpace.side)
                HStack(alignment: .top, spacing: 4) {
                    wheel(count: ActivityClock.dayCount, selected: current.day) { index in
                        ActivityClock.dayLabel(index, lang: lang)
                    } pick: { setWheel(\.day, $0) }
                    wheel(count: 24, selected: current.hour) { index in
                        lang == .en ? String(format: "%02d", index) : String(format: "%02d时", index)
                    } pick: { setWheel(\.hour, $0) }
                    wheel(count: 12, selected: current.minute) { index in
                        let mm = index * 5
                        return lang == .en ? String(format: "%02d", mm) : String(format: "%02d分", mm)
                    } pick: { setWheel(\.minute, $0) }
                }
                .padding(.horizontal, CheinSpace.side)
                CheinButton((time.active == "start" ? CheinCopy(zh: "下一步", en: "Next") : CheinCopy(zh: "完成", en: "Done")).text(lang)) {
                    confirmTime()
                }
                .padding(CheinSpace.side)
            }
        }
        .l18Sheet()
    }

    private func timeCard(_ key: String, _ title: CheinCopy, value: CheinCopy, locked: Bool) -> some View {
        Button {
            if key == "end", !time.unlocked {
                report(CheinCopy(zh: "请先完成开始时间", en: "Set a start time first"))
                return
            }
            time.active = key
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                L18Label(copy: title, style: .caption, color: CheinColor.textTertiary)
                L18Label(copy: value, style: .body, weight: .semibold)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .background(time.active == key ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .overlay {
                if time.active == key {
                    CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.textPrimary, lineWidth: 1.5)
                }
            }
            .opacity(locked ? 0.5 : 1)
        }
        .buttonStyle(L18PressStyle())
    }

    private func wheel(count: Int, selected: Int, label: @escaping (Int) -> String, pick: @escaping (Int) -> Void) -> some View {
        ActivityWheel(count: count, selected: selected, label: label, pick: pick)
    }

    private func setWheel(_ key: WritableKeyPath<ActivityClock.Stamp, Int>, _ value: Int) {
        if time.active == "start" {
            time.start[keyPath: key] = value
        } else if time.end != nil {
            time.end?[keyPath: key] = value
        }
    }

    private var templateSheet: some View {
        let list = ActivityData.games.filter { item in
            let q = tplQuery.trimmingCharacters(in: .whitespaces)
            return q.isEmpty || item.title.zh.contains(q) || item.title.en.localizedCaseInsensitiveContains(q)
        }
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18SheetHeader(title: CheinCopy(zh: "我的模板", en: "My templates"), onClose: { sheet = nil })
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "magnifyingglass").foregroundStyle(CheinColor.textTertiary)
                    TextField(CheinCopy(zh: "搜索关键字", en: "Search keyword").text(lang), text: $tplQuery)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.fieldHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "搜索模板", en: "Search templates").text(lang)))
                if list.isEmpty {
                    VStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: "tray").font(.chein(.title2)).foregroundStyle(CheinColor.textSecondary).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L18Label(copy: CheinCopy(zh: "还没有可用模板", en: "No templates available yet"), style: .body, weight: .semibold, align: .center)
                        CheinButton(CheinCopy(zh: "创建节点玩法", en: "Create node game").text(lang)) {
                            opened = CheinLink.to("publish-template")
                            sheet = nil
                            report(CheinCopy(zh: "已打开创建玩法", en: "Opened create game"))
                        }
                    }
                    .padding(CheinSpace.side)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinSpace.cardGap), GridItem(.flexible())], spacing: CheinSpace.cardGap) {
                        ForEach(list) { item in
                            Button {
                                if item.review {
                                    report(CheinCopy(zh: "审核通过后才能选用", en: "Available once approved"))
                                    return
                                }
                                tplPick = item.id
                            } label: {
                                VStack(alignment: .leading, spacing: 0) {
                                    ZStack(alignment: .topLeading) {
                                        item.tint.frame(maxWidth: .infinity).aspectRatio(4 / 3, contentMode: .fit)
                                        if item.review {
                                            L18Label(copy: CheinCopy(zh: "审核中", en: "Under review"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                                                .padding(.horizontal, CheinRadius.xs)
                                                .frame(minHeight: CheinHit.minimum)
                                                .background(CheinColor.warning, in: Capsule())
                                                .padding(CheinRadius.xs)
                                        }
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        L18Label(copy: item.title, style: .footnote, weight: .semibold)
                                        L18Label(copy: CheinCopy(zh: "\(item.peopleZH) · \(item.mins)分钟", en: "\(item.peopleEN) · \(item.mins) min"), style: .caption, color: CheinColor.textTertiary)
                                    }
                                    .padding(CheinSpace.cardGap)
                                }
                                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                                .overlay {
                                    if tplPick == item.id {
                                        CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textPrimary, lineWidth: 2)
                                    }
                                }
                                .opacity(item.review ? 0.6 : 1)
                            }
                            .buttonStyle(L18PressStyle())
                            .accessibilityAddTraits(tplPick == item.id ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                CheinButton(L18Copy.done.text(lang)) {
                    template = tplPick
                    dirty = true
                    sheet = nil
                }
                .padding(CheinSpace.side)
            }
        }
        .l18Sheet()
    }

    private var collabSheet: some View {
        let list = ActivityData.people.filter { person in
            let q = collabQuery.trimmingCharacters(in: .whitespaces)
            return q.isEmpty || person.name.zh.localizedCaseInsensitiveContains(q) || person.name.en.localizedCaseInsensitiveContains(q)
        }
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18SheetHeader(title: CheinCopy(zh: "选择合作者", en: "Choose a partner"), onClose: { sheet = nil })
                L18Label(copy: CheinCopy(zh: "合作者可编辑内容，不参与结算", en: "Collaborators can edit content and don't take part in settlement"), style: .footnote, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "magnifyingglass").foregroundStyle(CheinColor.textTertiary)
                    TextField(CheinCopy(zh: "搜索", en: "Search").text(lang), text: $collabQuery)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.fieldHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "搜索合作者", en: "Search collaborators").text(lang)))
                if list.isEmpty {
                    VStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: "person.2").font(.chein(.title2)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L18Label(copy: CheinCopy(zh: "暂无可邀请用户", en: "No users to invite"), style: .body, weight: .semibold, align: .center)
                        CheinButton(CheinCopy(zh: "稍后添加", en: "Add later").text(lang), kind: .secondary) { sheet = nil }
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(CheinSpace.side)
                } else {
                    ForEach(list) { person in
                        HStack(spacing: CheinSpace.cardGap) {
                            Text(String(person.name.zh.prefix(1)))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.accent.opacity(0.45), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                L18Label(copy: person.name, style: .body)
                                L18Label(copy: CheinCopy(zh: "关注：\(person.follow.zh)", en: "Following: \(person.follow.en)"), style: .footnote, color: CheinColor.textTertiary)
                            }
                            Spacer(minLength: CheinSpace.side)
                            if person.blocked {
                                CheinButton(CheinCopy(zh: "无法邀请", en: "Can't invite").text(lang), kind: .secondary, enabled: false, disabledReason: CheinCopy(zh: "该用户暂时无法邀请", en: "This user can't be invited right now").text(lang)) {}
                            } else {
                                let on = collabs.contains(person.id)
                                CheinButton((on ? CheinCopy(zh: "已邀请", en: "Invited") : CheinCopy(zh: "邀请", en: "Invite")).text(lang), kind: .secondary) {
                                    if on {
                                        collabs.removeAll { $0 == person.id }
                                        report(CheinCopy(zh: "已取消邀请", en: "Invite canceled"))
                                    } else {
                                        collabs.append(person.id)
                                        report(CheinCopy(zh: "已邀请", en: "Invited"))
                                    }
                                    dirty = true
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
            }
        }
        .l18Sheet()
    }

    private var coverSheet: some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L18ActionList(
                title: CheinCopy(zh: "活动封面", en: "Event cover"),
                items: [
                    L18MenuItem(id: "camera", title: CheinCopy(zh: "拍照", en: "Take photo")),
                    L18MenuItem(id: "album", title: CheinCopy(zh: "从相册选择", en: "Choose from Photos"))
                ],
                onPick: { _ in
                    cover = true
                    dirty = true
                    errors["cover"] = nil
                    coverAsk = false
                    report(CheinCopy(zh: "封面已上传", en: "Cover uploaded"))
                },
                onCancel: { coverAsk = false }
            )
            .l18Pop()
        }
    }

    private func status(_ title: CheinCopy, _ detail: CheinCopy?, _ button: CheinCopy, go: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: CheinCopy(zh: "发布活动", en: "Publish event"), style: .largeTitle, weight: .bold)
            Image(systemName: "person")
                .font(.chein(.title2))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            L18Label(copy: title, style: .title3, weight: .semibold)
            if let detail { L18Label(copy: detail, style: .body, color: CheinColor.textSecondary) }
            CheinButton(button.text(lang), action: go)
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func stepErrors(_ step: Int) -> [String: CheinCopy] {
        var next: [String: CheinCopy] = [:]
        if step == 0 {
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { next["name"] = CheinCopy(zh: "请填写活动标题", en: "Enter an event title") }
            if place.isEmpty { next["addr"] = CheinCopy(zh: "请填写活动地点", en: "Enter an event location") }
            if start == nil { next["date"] = CheinCopy(zh: "请选择开始日期", en: "Choose a start date") }
            else if end == nil { next["date"] = CheinCopy(zh: "请选择结束日期", en: "Choose an end date") }
            if cats.isEmpty { next["cats"] = CheinCopy(zh: "请选择至少一个活动类型", en: "Choose at least one event type") }
        } else if step == 1 {
            if about.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { next["desc"] = CheinCopy(zh: "请填写活动说明", en: "Enter an event description") }
            if !cover { next["cover"] = CheinCopy(zh: "请上传活动封面", en: "Upload an event cover") }
        } else {
            for (index, ticket) in tickets.enumerated() {
                if ticket.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { next["tn\(index)"] = CheinCopy(zh: "请填写票单名称", en: "Enter a ticket list name") }
                if Double(ticket.price) == nil || (Double(ticket.price) ?? -1) < 0 { next["tp\(index)"] = CheinCopy(zh: "请填写不小于 0 的有效票价", en: "Enter a valid ticket price of 0 or more") }
                if (Int(ticket.stock) ?? 0) <= 0 { next["ts\(index)"] = CheinCopy(zh: "请填写有效的库存数量", en: "Enter a valid stock quantity") }
            }
            if !registered {
                if realName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { next["realName"] = CheinCopy(zh: "请填写真实姓名", en: "Enter your real name") }
                if !Self.validID(idCard) { next["idCard"] = CheinCopy(zh: "请填写 18 位身份证号", en: "Enter your 18-digit ID number") }
                if !consent { next["consent"] = CheinCopy(zh: "请先同意实名核验说明", en: "Please agree to the real-name verification notice first") }
            }
        }
        return next
    }

    private func firstErrorKey(_ step: Int) -> String? {
        let order: [String]
        if step == 0 { order = ["name", "addr", "date", "cats"] }
        else if step == 1 { order = ["desc", "cover"] }
        else {
            var keys: [String] = []
            for index in tickets.indices { keys += ["tn\(index)", "tp\(index)", "ts\(index)"] }
            keys += ["realName", "idCard", "consent"]
            order = keys
        }
        return order.first { errors[$0] != nil }
    }

    private func go(_ to: Int) {
        let from = step
        if to > from {
            for index in from..<to {
                let found = stepErrors(index)
                if !found.isEmpty {
                    errors = found
                    if index != from { live = ["normal", "step2", "step3"][index] }
                    report(CheinCopy(zh: "请先填写必填项", en: "Fill in the required fields first"))
                    return
                }
            }
        }
        errors = [:]
        live = ["normal", "step2", "step3"][to]
    }

    private func back() {
        let editing = ["normal", "step2", "step3", "failed"].contains(live)
        if editing && dirty {
            ask = L18Ask(title: CheinCopy(zh: "放弃未发布的活动？", en: "Discard unpublished event?"), message: CheinCopy(zh: "已填写的内容不会保存。", en: "What you've entered won't be saved."), confirm: L18Copy.giveUp, cancel: L18Copy.keepEditing, danger: true, action: .discard)
        } else {
            report(CheinCopy(zh: "已返回", en: "Went back"))
        }
    }

    private func submit() {
        guard live != "submitting" else { return }
        let found = stepErrors(2)
        if !found.isEmpty {
            errors = found
            let message = firstMessage(found)
            ask = L18Ask(title: CheinCopy(zh: "还有必填项没填好", en: "Some required fields are still missing"), message: message, confirm: L18Copy.fillIn, cancel: nil, danger: false, action: .missing)
            return
        }
        flow = true
        live = "submitting"
        submitToken += 1
    }

    private func finishSubmit() async {
        guard flow, live == "submitting" else { return }
        try? await Task.sleep(nanoseconds: 1_300_000_000)
        guard !Task.isCancelled, flow, live == "submitting" else { return }
        flow = false
        dirty = false
        live = "success"
    }

    private func firstMessage(_ found: [String: CheinCopy]) -> CheinCopy {
        let order = (0..<tickets.count).flatMap { ["tn\($0)", "tp\($0)", "ts\($0)"] } + ["realName", "idCard", "consent"]
        return order.compactMap { found[$0] }.first ?? CheinCopy(zh: "请先填写必填项", en: "Fill in the required fields first")
    }

    private func openTime() {
        time.start = start ?? ActivityClock.Stamp(day: 1, hour: 19, minute: 6)
        time.end = end
        time.unlocked = end != nil
        time.active = "start"
        sheet = .time
    }

    private func confirmTime() {
        if time.active == "start" {
            if !time.unlocked || time.end == nil {
                time.end = ActivityClock.Stamp(day: time.start.day, hour: min(23, time.start.hour + 3), minute: time.start.minute)
            }
            time.unlocked = true
            time.active = "end"
            return
        }
        guard let endStamp = time.end else { return }
        if ActivityClock.key(endStamp) <= ActivityClock.key(time.start) {
            report(CheinCopy(zh: "结束时间要晚于开始时间", en: "End time must be after the start time"))
            return
        }
        start = time.start
        end = endStamp
        dirty = true
        errors["date"] = nil
        sheet = nil
    }

    private func askRemove(_ index: Int) {
        let ticket = tickets[index]
        pendingDelete = index
        ask = L18Ask(
            title: CheinCopy(zh: "删除票单\(index + 1)？", en: "Delete ticket list \(index + 1)?"),
            message: CheinCopy(zh: ticket.name.isEmpty ? "这个票单会被删除。" : "「\(ticket.name)」会被删除。", en: ticket.name.isEmpty ? "This ticket list will be deleted." : "“\(ticket.name)” will be deleted."),
            confirm: L18Copy.delete,
            cancel: L18Copy.cancel,
            danger: true,
            action: .deleteTicket
        )
    }

    private func askCard(_ box: L18Ask<Ask>) -> some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L18DialogCard(title: box.title, message: box.message, confirm: box.confirm, cancel: box.cancel, danger: box.danger, onConfirm: {
                if box.action == .deleteTicket, let index = pendingDelete, tickets.indices.contains(index) {
                    tickets.remove(at: index)
                    errors = [:]
                    pendingDelete = nil
                    report(CheinCopy(zh: "已删除票单", en: "Ticket list removed"))
                } else if box.action == .discard {
                    report(CheinCopy(zh: "已放弃这场活动", en: "Event discarded"))
                }
                ask = nil
            }, onCancel: {
                pendingDelete = nil
                ask = nil
            })
            .l18Pop()
        }
    }

    private func edited(_ source: Binding<String>, limit: Int, clear: String, showEnglish: Bool = false) -> Binding<String> {
        Binding(
            get: { showEnglish && lang == .en ? L18English.of(source.wrappedValue) : source.wrappedValue },
            set: { new in
                if showEnglish, lang == .en, new == L18English.of(source.wrappedValue) { return }
                source.wrappedValue = limit > 0 ? String(new.prefix(limit)) : new
                dirty = true
                errors[clear] = nil
            }
        )
    }

    private func ticketName(_ index: Int) -> Binding<String> {
        Binding(
            get: {
                guard tickets.indices.contains(index) else { return "" }
                let name = tickets[index].name
                return lang == .en ? L18English.of(name) : name
            },
            set: { new in
                guard tickets.indices.contains(index) else { return }
                if lang == .en, new == L18English.of(tickets[index].name) { return }
                tickets[index].name = new
                dirty = true
                errors["tn\(index)"] = nil
            }
        )
    }

    private func placeCopy(_ key: String) -> CheinCopy {
        ActivityData.places.first { $0.key == key }?.title ?? CheinCopy(zh: key, en: key)
    }

    private func apply(_ new: String) {
        let seeded = Self.seed(new)
        live = new
        name = seeded.name
        place = seeded.place
        start = seeded.start
        end = seeded.end
        cats = seeded.cats
        about = seeded.about
        cover = seeded.cover
        template = seeded.template
        collabs = []
        tickets = seeded.tickets
        realName = ""
        idCard = ""
        consent = false
        registered = seeded.registered
        dirty = false
        errors = [:]
        flow = false
    }

    private static func validID(_ value: String) -> Bool {
        guard value.count == 18 else { return false }
        let head = value.dropLast()
        guard let last = value.last else { return false }
        return head.allSatisfy(\.isNumber) && (last.isNumber || last == "X" || last == "x")
    }

    private struct Seed {
        var name = ""
        var place = ""
        var start: ActivityClock.Stamp?
        var end: ActivityClock.Stamp?
        var cats: [String] = []
        var about = ""
        var cover = false
        var template = ""
        var tickets = [Ticket(name: "", price: "", stock: "20")]
        var registered = false
    }

    private static func seed(_ state: String) -> Seed {
        var seed = Seed()
        let basic = ["step2", "step3", "submitting", "failed", "success", "review"].contains(state)
        let deep = ["step3", "submitting", "failed", "success", "review"].contains(state)
        if basic {
            seed.name = "外滩夜行 · 周五场"
            seed.place = "外滩源"
            seed.start = ActivityClock.Stamp(day: 7, hour: 19, minute: 6)
            seed.end = ActivityClock.Stamp(day: 7, hour: 22, minute: 0)
            seed.cats = ["夜游", "城市漫步"]
        }
        if deep {
            seed.about = "沿着外滩源走一圈老建筑，每到一处解开一条线索，最后在信号塔下集合合影。"
            seed.cover = true
            seed.template = "g1"
            seed.tickets = [Ticket(name: "早鸟票", price: "68", stock: "20"), Ticket(name: "双人票", price: "120", stock: "10")]
            seed.registered = true
        }
        return seed
    }

    private func report(_ copy: CheinCopy) { toast = copy }
}

private enum ActivityClock {
    struct Stamp: Equatable {
        var day: Int
        var hour: Int
        var minute: Int
    }

    static let dayCount = 60

    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    private static let origin: Date = {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 11)) ?? Date()
    }()

    private static let weekSource = "日一二三四五六"
    private static let weekZH = [""] + weekSource.map(String.init)
    private static let weekEN = ["", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    private static let months = ["", "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    static func key(_ stamp: Stamp) -> Int { stamp.day * 10000 + stamp.hour * 100 + stamp.minute }

    static func parts(_ day: Int) -> (month: Int, day: Int, weekday: Int) {
        let date = calendar.date(byAdding: .day, value: day, to: origin) ?? origin
        return (calendar.component(.month, from: date), calendar.component(.day, from: date), calendar.component(.weekday, from: date))
    }

    static func format(_ stamp: Stamp, lang: CheinLang) -> String {
        let part = parts(stamp.day)
        let hh = String(format: "%02d", stamp.hour)
        let mm = String(format: "%02d", stamp.minute * 5)
        if lang == .en { return "\(months[part.month]) \(part.day), \(hh):\(mm)" }
        return "\(part.month)月\(part.day)日 \(hh):\(mm)"
    }

    static func dayLabel(_ day: Int, lang: CheinLang) -> String {
        let part = parts(day)
        let week = min(max(part.weekday, 1), 7)
        if lang == .en { return "\(weekEN[week]), \(months[part.month]) \(part.day)" }
        return "\(part.month)月\(part.day)日 周\(weekZH[week])"
    }
}

/// Dragging the column changes the selected index and keeps that row in the center band.
private struct ActivityWheel: View {
    var count: Int
    var selected: Int
    var label: (Int) -> String
    var pick: (Int) -> Void
    @State private var origin: Int?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Color.clear.frame(height: CheinSpace.rowHeight)
                    ForEach(0..<count, id: \.self) { index in
                        Button { pick(index) } label: {
                            Text(label(index))
                                .font(.chein(index == selected ? .body : .footnote, weight: index == selected ? .semibold : .medium))
                                .foregroundStyle(index == selected ? CheinColor.textPrimary : CheinColor.textTertiary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L18PressStyle())
                        .id(index)
                    }
                    Color.clear.frame(height: CheinSpace.rowHeight)
                }
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
            .onChange(of: selected) { _, value in
                withAnimation(CheinMotion.sheet) { proxy.scrollTo(value, anchor: .center) }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: CheinRadius.xs)
                    .onChanged { value in
                        let base = origin ?? selected
                        if origin == nil { origin = selected }
                        let delta = Int((-value.translation.height / CheinHit.minimum).rounded())
                        let next = min(max(base + delta, 0), count - 1)
                        if next != selected { pick(next) }
                    }
                    .onEnded { _ in origin = nil }
            )
        }
        .frame(maxWidth: .infinity)
        .frame(height: CheinSpace.rowHeight * 3)
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.28),
                    .init(color: .black, location: 0.72),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .overlay {
            RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                .strokeBorder(CheinColor.textTertiary.opacity(0.45), lineWidth: 1)
                .frame(height: CheinHit.minimum)
                .allowsHitTesting(false)
        }
    }
}

private enum ActivityData {
    struct Place {
        var key: String
        var title: CheinCopy
        var sub: CheinCopy
    }

    struct Game: Identifiable {
        var id: String
        var title: CheinCopy
        var peopleZH: String
        var peopleEN: String
        var mins: Int
        var review: Bool
        var tint: Color
    }

    struct Person: Identifiable {
        var id: String
        var name: CheinCopy
        var follow: CheinCopy
        var blocked = false
    }

    static let places: [Place] = [
        Place(key: "外滩源", title: CheinCopy(zh: "外滩源", en: "Rockbund"), sub: CheinCopy(zh: "黄浦区圆明园路 169 号", en: "169 Yuanmingyuan Road, Huangpu District")),
        Place(key: "武康大楼", title: CheinCopy(zh: "武康大楼", en: "Wukang Mansion"), sub: CheinCopy(zh: "徐汇区淮海中路 1850 号", en: "1850 Middle Huaihai Road, Xuhui District")),
        Place(key: "豫园", title: CheinCopy(zh: "豫园", en: "Yu Garden"), sub: CheinCopy(zh: "黄浦区福佑路 168 号", en: "168 Fuyou Road, Huangpu District")),
        Place(key: "思南公馆", title: CheinCopy(zh: "思南公馆", en: "Sinan Mansions"), sub: CheinCopy(zh: "黄浦区复兴中路 505 号", en: "505 Middle Fuxing Road, Huangpu District")),
        Place(key: "苏州河 · 四行仓库", title: CheinCopy(zh: "苏州河 · 四行仓库", en: "Suzhou Creek · Sihang Warehouse"), sub: CheinCopy(zh: "静安区光复路 1 号", en: "1 Guangfu Road, Jing'an District"))
    ]

    static let cats: [CheinCopy] = [
        CheinCopy(zh: "城市漫步", en: "City stroll"),
        CheinCopy(zh: "解谜探案", en: "Mystery investigation"),
        CheinCopy(zh: "美食探店", en: "Food shop hunting"),
        CheinCopy(zh: "摄影外拍", en: "Photo outing"),
        CheinCopy(zh: "户外运动", en: "Outdoor sports"),
        CheinCopy(zh: "亲子活动", en: "Family events"),
        CheinCopy(zh: "文化讲座", en: "Cultural talks"),
        CheinCopy(zh: "夜游", en: "Night tours"),
        CheinCopy(zh: "手作体验", en: "Hands-on craft")
    ]

    static func catEN(_ zh: String) -> String { cats.first { $0.zh == zh }?.en ?? zh }

    static let games: [Game] = [
        Game(id: "g1", title: CheinCopy(zh: "细节观察", en: "Detail spotting"), peopleZH: "1-4 人", peopleEN: "1–4 people", mins: 20, review: false, tint: CheinColor.accent.opacity(0.45)),
        Game(id: "g2", title: CheinCopy(zh: "秘密问答", en: "Secret Q&A"), peopleZH: "1-6 人", peopleEN: "1–6 people", mins: 15, review: false, tint: CheinColor.success.opacity(0.4)),
        Game(id: "g3", title: CheinCopy(zh: "暗号接头", en: "Secret code meetup"), peopleZH: "2-6 人", peopleEN: "2–6 people", mins: 10, review: false, tint: CheinColor.warning.opacity(0.4)),
        Game(id: "g4", title: CheinCopy(zh: "街头拼图", en: "Street puzzle"), peopleZH: "1-4 人", peopleEN: "1–4 people", mins: 30, review: false, tint: CheinColor.sealInk.opacity(0.4)),
        Game(id: "g5", title: CheinCopy(zh: "拍照时刻", en: "Photo moment"), peopleZH: "1-8 人", peopleEN: "1–8 people", mins: 15, review: false, tint: CheinColor.secondaryFill),
        Game(id: "g6", title: CheinCopy(zh: "盲品挑战", en: "Blind tasting challenge"), peopleZH: "2-6 人", peopleEN: "2–6 people", mins: 20, review: false, tint: CheinColor.accent.opacity(0.3)),
        Game(id: "g7", title: CheinCopy(zh: "城市接力", en: "City relay"), peopleZH: "4-12 人", peopleEN: "4–12 people", mins: 40, review: false, tint: CheinColor.success.opacity(0.25)),
        Game(id: "g8", title: CheinCopy(zh: "分支剧情", en: "Branching story"), peopleZH: "1-4 人", peopleEN: "1–4 people", mins: 35, review: true, tint: CheinColor.warning.opacity(0.3))
    ]

    static func gameTitle(_ id: String) -> CheinCopy {
        games.first { $0.id == id }?.title ?? CheinCopy(zh: id, en: id)
    }

    static let people: [Person] = [
        Person(id: "u1", name: CheinCopy(zh: "阿柚", en: "Ayou"), follow: CheinCopy(zh: "互相关注", en: "Mutual follows")),
        Person(id: "u2", name: CheinCopy(zh: "小林同学", en: "Classmate Xiao Lin"), follow: CheinCopy(zh: "已关注", en: "Following")),
        Person(id: "u3", name: CheinCopy(zh: "Momo", en: "Momo"), follow: CheinCopy(zh: "互相关注", en: "Mutual follows")),
        Person(id: "u4", name: CheinCopy(zh: "城市漫步者", en: "City stroller"), follow: CheinCopy(zh: "已关注", en: "Following")),
        Person(id: "u5", name: CheinCopy(zh: "陈一", en: "Chen Yi"), follow: CheinCopy(zh: "粉丝", en: "Followers")),
        Person(id: "u6", name: CheinCopy(zh: "老周的相机", en: "Lao Zhou’s camera"), follow: CheinCopy(zh: "互相关注", en: "Mutual follows")),
        Person(id: "u7", name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk Club"), follow: CheinCopy(zh: "已关注", en: "Following"), blocked: true)
    ]

    static func personCopy(_ id: String) -> CheinCopy {
        people.first { $0.id == id }?.name ?? CheinCopy(zh: id, en: id)
    }
}

#Preview("publish-activity") {
    PublishActivityScreen(state: "normal")
}
