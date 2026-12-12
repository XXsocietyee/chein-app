import SwiftUI
import CheinDesign

struct ClubApplyPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String

    @State private var mode: String
    @State private var step: Int
    @State private var leaderName: String
    @State private var phone: String
    @State private var identity: String
    @State private var coFounders: String
    @State private var experience: String
    @State private var maxSize = ""
    @State private var avgSize = ""
    @State private var caps: Set<String>
    @State private var hasCert = false
    @State private var certs = 0
    @State private var certFailed = false
    @State private var uploading = false
    @State private var submitting = false
    @State private var submitError: CheinCopy?
    @State private var failOnce: Bool
    @State private var nameError = ""
    @State private var phoneError = ""
    @State private var expError = ""

    init(state: String) {
        self.state = state
        let filled = ["step2", "step3", "step4", "failed", "submitting", "success"].contains(state)
        let step = ["step1": 1, "step2": 2, "step3": 3, "step4": 4, "failed": 4, "submitting": 4][state] ?? 1
        _mode = State(initialValue: state == "success" ? "done" : (state == "normal" || state == "loading" || state == "error" || state == "signed-out" || state == "merchant" ? "intro" : "form"))
        _step = State(initialValue: step)
        _leaderName = State(initialValue: filled ? "阿柚" : "")
        _phone = State(initialValue: filled ? "138 0000 0000" : "")
        _identity = State(initialValue: filled ? "户外领队" : "")
        _coFounders = State(initialValue: "")
        _experience = State(initialValue: filled ? "5-20场" : "")
        _caps = State(initialValue: filled ? ["canDesignRoute", "canMerchantCoop"] : [])
        _certs = State(initialValue: filled ? 1 : 0)
        _submitting = State(initialValue: state == "submitting")
        _failOnce = State(initialValue: state == "failed")
    }

    private var canNext: Bool {
        if step == 1 { return !leaderName.trimmingCharacters(in: .whitespaces).isEmpty && !phone.trimmingCharacters(in: .whitespaces).isEmpty }
        if step == 2 { return !experience.isEmpty }
        return true
    }

    private var missing: CheinCopy {
        if step == 1 {
            if leaderName.trimmingCharacters(in: .whitespaces).isEmpty { return CheinCopy(zh: "请填写称呼", en: "Enter a form of address") }
            return CheinCopy(zh: "请填写联系方式", en: "Enter contact info")
        }
        return CheinCopy(zh: "请选择你带过多少场", en: "Choose how many sessions you've led")
    }

    var body: some View {
        Group {
            if state == "loading" {
                loading
            } else if state == "error" {
                L08StateBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "主理人资格未确认", en: "Club host qualification unconfirmed"),
                    detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."),
                    primary: CheinCopy(zh: "重新检查", en: "Recheck"),
                    onPrimary: {}
                )
            } else if state == "signed-out" {
                L08StateBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后申请成为主理人", en: "Sign in to apply to be a club host"),
                    detail: L08Strings.signInDetail,
                    primary: CheinCopy(zh: "登录", en: "Sign in"),
                    primaryPage: "login"
                )
            } else if state == "merchant" {
                L08StateBox(
                    symbol: "lock",
                    title: CheinCopy(zh: "这个账号已经是商家", en: "This account is already a merchant"),
                    detail: CheinCopy(zh: "一个账号不能同时是商家和俱乐部主理人，切换到商家端继续经营", en: "One account can't be both a merchant and a club host. Switch to the merchant side to continue."),
                    primary: CheinCopy(zh: "切换到商家端", en: "Switch to merchant view"),
                    primaryPage: "merchant-intro",
                    secondary: L08Strings.back,
                    secondaryBack: true
                )
            } else {
                wizard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .onDisappear { session.toast = nil }
    }

    private var loading: some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
            }
        }
        .padding(CheinSpace.side)
    }

    private var wizard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { goBack() }
                    Spacer()
                    if mode == "form" {
                        L08Text(copy: CheinCopy(zh: "\(step) / 4", en: "\(step) / 4"), style: .subhead, color: CheinColor.textSecondary)
                    }
                    if mode == "form" {
                        CheinFormConfirm(isComplete: canNext && !submitting, missing: missing.text(lang)) { advance() }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if mode == "intro" {
                    intro
                } else if mode == "done" {
                    done
                } else {
                    progress
                    L08Text(copy: titles[step - 1], style: .largeTitle, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                    stepBody
                    if let submitError {
                        L08InlineNote(title: CheinCopy(zh: "提交没有完成", en: "Submission didn't go through"), detail: submitError, action: L08Strings.retry) { advance() }
                    }
                    CheinButton((step == 4 ? CheinCopy(zh: "成为俱乐部主理人", en: "Become a club host") : CheinCopy(zh: "下一步", en: "Next")).text(lang), enabled: !submitting) {
                        advance()
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if submitting {
                        L08Text(copy: CheinCopy(zh: "正在提交", en: "Submitting"), style: .footnote, color: CheinColor.textSecondary)
                            .padding(.horizontal, CheinSpace.side)
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var titles: [CheinCopy] {
        [
            CheinCopy(zh: "先认识一下你", en: "Let's get to know you"),
            CheinCopy(zh: "你带过多少场？", en: "How many sessions have you led?"),
            CheinCopy(zh: "你能自己做哪些？", en: "What can you do on your own?"),
            CheinCopy(zh: "有资质就传一份", en: "Upload one if you have credentials")
        ]
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.sectionTop)
            L08Text(copy: CheinCopy(zh: "把你带的人，\n变成你的俱乐部", en: "Turn your crew\ninto a club"), style: .largeTitle, weight: .bold)
            CheinButton(CheinCopy(zh: "成为主理人", en: "Become a club host").text(lang)) {
                mode = "form"
                step = 1
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "成为主理人", en: "Become a club host"), style: .largeTitle, weight: .bold)
            L08Text(copy: CheinCopy(zh: "已生效", en: "In effect"), style: .subhead, weight: .semibold, color: CheinColor.success)
            labeled(CheinCopy(zh: "主理人", en: "Host"), CheinCopy(zh: leaderName.isEmpty ? "阿柚" : leaderName, en: leaderName.isEmpty ? "A-You" : leaderName))
            labeled(CheinCopy(zh: "可建俱乐部", en: "Can create clubs"), CheinCopy(zh: "最多 2 个", en: "Up to 2"))
            CheinButton(CheinCopy(zh: "创建我的俱乐部", en: "Create my club").text(lang)) {
                session.open("club-create", state: "step1")
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var progress: some View {
        HStack(spacing: CheinSpace.cardGap) {
            ForEach(1...4, id: \.self) { index in
                Capsule()
                    .fill(index <= step ? CheinColor.primaryFill : CheinColor.secondaryFill)
                    .frame(height: CheinSpace.cardGap)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "第\(step)步，共4步", en: "Step \(step) of 4").text(lang)))
    }

    @ViewBuilder private var stepBody: some View {
        if step == 1 {
            field(CheinCopy(zh: "实名/昵称", en: "Real name/nickname"), text: $leaderName, placeholder: CheinCopy(zh: "你的称呼", en: "What should we call you"), required: true, error: nameError)
            field(CheinCopy(zh: "联系方式", en: "Contact info"), text: $phone, placeholder: CheinCopy(zh: "手机号或微信号", en: "Phone or WeChat"), required: true, error: phoneError)
            field(CheinCopy(zh: "身份说明（选填）", en: "About you (optional)"), text: $identity, placeholder: CheinCopy(zh: "如 高校社团负责人 / 户外领队", en: "e.g. campus club lead / outdoor guide"), required: false, error: "")
            field(CheinCopy(zh: "联合创始人（选填）", en: "Co-founder (optional)"), text: $coFounders, placeholder: CheinCopy(zh: "多人用逗号分隔", en: "Separate people with commas"), required: false, error: "")
            L08Foot(copy: CheinCopy(zh: "联系方式不对外展示", en: "Contact info isn’t shown publicly"))
        } else if step == 2 {
            ForEach(experiences, id: \.zh) { item in
                option(item, on: experience == item.zh) { experience = item.zh; expError = "" }
            }
            if !expError.isEmpty {
                L08Text(copy: CheinCopy(zh: expError, en: "Choose how many sessions you've led"), style: .footnote, color: CheinColor.destructive)
                    .padding(.horizontal, CheinSpace.side)
            }
            field(CheinCopy(zh: "最大带队人数（选填）", en: "Max team leader count (optional)"), text: $maxSize, placeholder: CheinCopy(zh: "如 50", en: "e.g. 50"), required: false, error: "")
            field(CheinCopy(zh: "平均参与人数（选填）", en: "Average participants (optional)"), text: $avgSize, placeholder: CheinCopy(zh: "如 20", en: "e.g. 20"), required: false, error: "")
        } else if step == 3 {
            ForEach(capabilities, id: \.0) { item in
                option(item.1, on: caps.contains(item.0)) {
                    if caps.contains(item.0) { caps.remove(item.0) } else { caps.insert(item.0) }
                }
            }
            L08Foot(copy: CheinCopy(zh: "已选 \(caps.count) 项", en: "Selected \(caps.count)"))
        } else {
            option(CheinCopy(zh: "持导游 / 旅游资质", en: "Licensed guide / tourism qualification"), on: hasCert) { hasCert.toggle() }
            L08Text(copy: CheinCopy(zh: "资质 / 案例图", en: "Credentials / case photos"), style: .subhead, weight: .semibold)
                .padding(.horizontal, CheinSpace.side)
            HStack(spacing: CheinSpace.side) {
                ForEach(0..<certs, id: \.self) { index in
                    ZStack {
                        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        if certFailed && index == certs - 1 {
                            Button {
                                certFailed = false
                                uploading = true
                                uploading = false
                            } label: {
                                L08Text(copy: CheinCopy(zh: "上传失败 · 重试", en: "Upload failed · Retry"), style: .caption, color: CheinColor.destructive)
                            }
                            .buttonStyle(.plain)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                    }
                }
                if certs < 9 {
                    Button {
                        certs += 1
                        uploading = true
                        if certs == 3 { certFailed = true }
                        uploading = false
                    } label: {
                        Image(systemName: "plus")
                            .font(.chein(.title3, weight: .bold))
                            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityLabel(Text(CheinCopy(zh: "添加资质图", en: "Add credential image").text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            if uploading {
                L08Text(copy: CheinCopy(zh: "图片还在上传", en: "Image is still uploading"), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var experiences: [CheinCopy] {
        [
            CheinCopy(zh: "没有经验", en: "No experience"),
            CheinCopy(zh: "1-5场", en: "1–5 events"),
            CheinCopy(zh: "5-20场", en: "5–20 events"),
            CheinCopy(zh: "20场以上", en: "20+ events")
        ]
    }

    private var capabilities: [(String, CheinCopy)] {
        [
            ("canDesignRoute", CheinCopy(zh: "能设计城市路线", en: "Can design city routes")),
            ("canDesignTask", CheinCopy(zh: "能设计任务 · 解谜", en: "Can design tasks and puzzles")),
            ("canNpc", CheinCopy(zh: "能带 NPC · 角色", en: "Can lead NPCs and characters")),
            ("canMerchantCoop", CheinCopy(zh: "能与商家联动", en: "Can partner with merchants"))
        ]
    }

    private func field(_ label: CheinCopy, text: Binding<String>, placeholder: CheinCopy, required: Bool, error: String) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L08Text(copy: label, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            CheinField(placeholder.text(lang), text: text)
            if !error.isEmpty {
                L08Text(copy: CheinCopy(zh: error, en: missing.text(lang)), style: .footnote, color: CheinColor.destructive)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func option(_ title: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                L08Text(copy: title, style: .body, weight: .semibold)
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.chein(.title3))
                    .foregroundStyle(on ? CheinColor.primaryFill : CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
    }

    private func labeled(_ title: CheinCopy, _ value: CheinCopy) -> some View {
        HStack {
            L08Text(copy: title, style: .body, color: CheinColor.textSecondary)
            Spacer()
            L08Text(copy: value, style: .body, weight: .semibold)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func goBack() {
        if mode == "form" && step > 1 {
            step -= 1
            return
        }
        session.back(fromForm: true)
    }

    private func advance() {
        guard !submitting else { return }
        if !canNext {
            if step == 1 {
                nameError = leaderName.trimmingCharacters(in: .whitespaces).isEmpty ? "请填写称呼" : ""
                phoneError = phone.trimmingCharacters(in: .whitespaces).isEmpty ? "请填写联系方式" : ""
            }
            if step == 2 { expError = "请选择你带过多少场" }
            return
        }
        nameError = ""
        phoneError = ""
        expError = ""
        if uploading {
            session.say(CheinCopy(zh: "图片还在上传", en: "Image is still uploading"))
            return
        }
        if step < 4 {
            step += 1
            return
        }
        if failOnce {
            failOnce = false
            submitError = CheinCopy(zh: "网络异常，请检查连接后重试", en: "Network error. Check your connection and try again")
            return
        }
        mode = "done"
        session.say(CheinCopy(zh: "已成为俱乐部主理人", en: "Became a club host"))
    }
}

struct ClubCreatePage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String

    @State private var mode: String
    @State private var step: Int
    @State private var clubType: String
    @State private var prefs: [String]
    @State private var name: String
    @State private var about: String
    @State private var city: String
    @State private var keywords: String
    @State private var style: String
    @State private var coverOn: Bool
    @State private var logoOn: Bool
    @State private var nameError = ""
    @State private var typeError = ""
    @State private var cityError = ""
    @State private var submitError: CheinCopy?
    @State private var nameTaken: Bool
    @State private var review: Bool
    @State private var submitting = false
    @State private var sheet: String?

    init(state: String) {
        self.state = state
        let step = ["step1": 1, "step2": 2, "step3": 3, "step4": 4, "name-taken": 4][state] ?? 1
        let past1 = step > 1
        let past2 = step > 2 || state == "name-taken"
        let blocked = ["loading", "error", "signed-out", "no-permission", "limit"].contains(state)
        _mode = State(initialValue: state == "success" || state == "review" ? "done" : (state == "normal" || blocked ? "intro" : "form"))
        _step = State(initialValue: step)
        _clubType = State(initialValue: past1 ? "兴趣社群" : "")
        _prefs = State(initialValue: past1 ? ["城市定向", "解谜路线"] : [])
        _name = State(initialValue: state == "name-taken" ? "外滩夜行俱乐部" : (past2 ? "北外滩夜走团" : ""))
        _about = State(initialValue: past2 ? "周末夜里一起走一条新路线" : "")
        _city = State(initialValue: state == "name-taken" ? "上海" : "")
        _keywords = State(initialValue: "")
        _style = State(initialValue: "")
        _coverOn = State(initialValue: past2)
        _logoOn = State(initialValue: past2)
        _nameError = State(initialValue: state == "name-taken" ? "俱乐部名称已被使用，请换一个" : "")
        _nameTaken = State(initialValue: state == "name-taken")
        _review = State(initialValue: state == "review")
    }

    private var dirty: Bool {
        !clubType.isEmpty || !name.isEmpty || logoOn || coverOn || !about.isEmpty || !city.isEmpty || !keywords.isEmpty || !style.isEmpty || !prefs.isEmpty
    }

    private var canNext: Bool {
        switch step {
        case 1: return !clubType.isEmpty
        case 3: return !name.trimmingCharacters(in: .whitespaces).isEmpty && nameError.isEmpty
        case 4: return !city.trimmingCharacters(in: .whitespaces).isEmpty
        default: return true
        }
    }

    private var missing: CheinCopy {
        switch step {
        case 1: return CheinCopy(zh: "请选择俱乐部类型", en: "Choose a club type")
        case 3: return name.trimmingCharacters(in: .whitespaces).isEmpty
            ? CheinCopy(zh: "请给俱乐部起个名字", en: "Give your club a name")
            : CheinCopy(zh: "俱乐部名称已被使用，请换一个", en: "That club name is taken. Please choose another")
        default: return CheinCopy(zh: "请填写所在城市", en: "Enter your city")
        }
    }

    private var questions: [CheinCopy] {
        [
            CheinCopy(zh: "选择你的俱乐部类型", en: "Choose your club type"),
            CheinCopy(zh: "哪些最符合你的活动方向？", en: "Which best fit your event direction?"),
            CheinCopy(zh: "完善俱乐部资料", en: "Complete club profile"),
            CheinCopy(zh: "你的俱乐部在哪座城市？", en: "Which city is your club in?")
        ]
    }

    var body: some View {
        Group {
            if state == "loading" {
                L08StateBox(symbol: "hourglass", title: CheinCopy(zh: "正在确认创建资格", en: "Confirming creation eligibility"))
            } else if state == "error" {
                L08StateBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "创建资格未确认", en: "Creation eligibility not confirmed"),
                    detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."),
                    primary: CheinCopy(zh: "重新检查", en: "Recheck"),
                    secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                    secondaryBack: true
                )
            } else if state == "signed-out" {
                L08StateBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后创建俱乐部", en: "Sign in to create a club"),
                    primary: CheinCopy(zh: "登录", en: "Sign in"),
                    primaryPage: "login"
                )
            } else if state == "no-permission" {
                L08StateBox(
                    symbol: "lock",
                    title: CheinCopy(zh: "请先成为俱乐部主理人", en: "Become a club host first"),
                    detail: CheinCopy(zh: "申请通过后即可创建与管理俱乐部", en: "Once approved, you can create and manage clubs"),
                    primary: CheinCopy(zh: "前往申请", en: "Go to apply"),
                    primaryPage: "club-apply",
                    secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                    secondaryBack: true
                )
            } else if state == "limit" {
                L08StateBox(
                    symbol: "tray",
                    title: CheinCopy(zh: "已达创建上限", en: "Creation limit reached"),
                    detail: CheinCopy(zh: "每位主理人最多创建 2 个俱乐部", en: "Each club host can create up to 2 clubs"),
                    primary: CheinCopy(zh: "管理我的俱乐部", en: "Manage my clubs"),
                    primaryPage: "club-detail",
                    secondary: CheinCopy(zh: "返回上一页", en: "Back to previous page"),
                    secondaryBack: true
                )
            } else {
                wizard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .onDisappear { session.toast = nil }
        .sheet(item: Binding(get: { sheet.map { L08Pick(id: $0) } }, set: { sheet = $0?.id })) { pick in
            imageSheet(pick.id)
        }
    }

    private var wizard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { goBack() }
                    Spacer()
                    if mode == "form" {
                        L08Text(copy: CheinCopy(zh: "\(step) / 4", en: "\(step) / 4"), style: .subhead, color: CheinColor.textSecondary)
                        CheinFormConfirm(isComplete: canNext && !submitting, missing: missing.text(lang)) { advance() }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if mode == "intro" {
                    L08Text(copy: CheinCopy(zh: "召集同好，带大家去走城市主题", en: "Gather like-minded people and lead them through city themes"), style: .body, color: CheinColor.textSecondary)
                    L08Text(copy: CheinCopy(zh: "建一个俱乐部", en: "Create a club"), style: .largeTitle, weight: .bold)
                    CheinButton(CheinCopy(zh: "开始创建", en: "Start creating").text(lang)) {
                        mode = "form"
                        step = 1
                    }
                } else if mode == "done" {
                    L08StateBox(
                        symbol: "checkmark.circle",
                        title: review
                            ? CheinCopy(zh: "已重新提交，等待审核", en: "Resubmitted, awaiting review")
                            : CheinCopy(zh: "俱乐部已创建", en: "Club created"),
                        detail: CheinCopy(zh: "\(name) · \(city)", en: "\(name) · \(city)"),
                        primary: CheinCopy(zh: "进入俱乐部管理", en: "Open club management"),
                        primaryPage: "club-detail"
                    )
                } else {
                    progress
                    L08Text(copy: questions[step - 1], style: .largeTitle, weight: .bold)
                    stepBody
                    if let error = submitError {
                        L08InlineNote(
                            title: CheinCopy(zh: "创建没有完成", en: "Couldn't finish creating"),
                            detail: error,
                            action: nameTaken ? CheinCopy(zh: "去改名称", en: "Change name") : L08Strings.retry
                        ) {
                            if nameTaken {
                                step = 3
                                submitError = nil
                                nameTaken = false
                                checkName()
                            } else {
                                submit()
                            }
                        }
                    }
                    CheinButton((step < 4 ? CheinCopy(zh: "下一步", en: "Next") : CheinCopy(zh: "创建俱乐部", en: "Create club")).text(lang), enabled: !submitting) {
                        advance()
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var progress: some View {
        HStack(spacing: CheinSpace.cardGap) {
            ForEach(1...4, id: \.self) { index in
                Capsule().fill(index <= step ? CheinColor.primaryFill : CheinColor.secondaryFill).frame(height: CheinSpace.cardGap)
            }
        }
    }

    @ViewBuilder private var stepBody: some View {
        if step == 1 {
            ForEach(L08Data.clubTypes, id: \.zh) { type in
                Button {
                    clubType = clubType == type.zh ? "" : type.zh
                    typeError = ""
                } label: {
                    HStack {
                        L08Text(copy: type, style: .body, weight: .semibold)
                        Spacer()
                        Image(systemName: clubType == type.zh ? "largecircle.fill.circle" : "circle")
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(.plain)
            }
            if !typeError.isEmpty {
                L08Text(copy: CheinCopy(zh: typeError, en: "Choose a club type"), style: .footnote, color: CheinColor.destructive)
            }
        } else if step == 2 {
            chipWrap
            L08Text(copy: CheinCopy(zh: "已选 \(prefs.count) / 3", en: "Selected \(prefs.count) / 3"), style: .footnote, color: CheinColor.textSecondary)
        } else if step == 3 {
            HStack(spacing: CheinSpace.side) {
                imageButton(CheinCopy(zh: "封面 · 16:9 横图", en: "Cover · 16:9 landscape"), on: coverOn) { sheet = "cover" }
                imageButton(CheinCopy(zh: "Logo 1:1", en: "Logo 1:1"), on: logoOn) { sheet = "logo" }
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L08Text(copy: CheinCopy(zh: "俱乐部名称", en: "Club name"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                CheinField(CheinCopy(zh: "给你的俱乐部起个名字", en: "Name your club").text(lang), text: $name)
                    .onChange(of: name) { _, _ in nameError = ""; nameTaken = false }
                if !nameError.isEmpty {
                    L08Text(copy: CheinCopy(zh: nameError, en: "That club name is taken. Please choose another"), style: .footnote, color: CheinColor.destructive)
                }
                L08Text(copy: CheinCopy(zh: "一句话介绍（选填）", en: "One-line intro (optional)"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                CheinField(CheinCopy(zh: "用一句话说清你的俱乐部是做什么的", en: "Describe what your club does in one sentence").text(lang), text: $about)
                L08Text(copy: CheinCopy(zh: "\(about.count)/60", en: "\(about.count)/60"), style: .caption, color: CheinColor.textTertiary)
            }
        } else {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L08Text(copy: CheinCopy(zh: "城市", en: "City"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                CheinField(CheinCopy(zh: "如 上海", en: "e.g. Shanghai").text(lang), text: $city)
                if !cityError.isEmpty {
                    L08Text(copy: CheinCopy(zh: cityError, en: "Enter your city"), style: .footnote, color: CheinColor.destructive)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(L08Data.cities, id: \.zh) { item in
                        CheinChip(item.text(lang), isOn: city == item.zh) {
                            city = item.zh
                            cityError = ""
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L08Text(copy: CheinCopy(zh: "核心关键词（选填）", en: "Core keywords (optional)"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                CheinField(CheinCopy(zh: "逗号分隔，如 徒步，摄影", en: "Separate with commas, e.g. hiking, photography").text(lang), text: $keywords)
                L08Text(copy: CheinCopy(zh: "风格/调性（选填）", en: "Style/tone (optional)"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                CheinField(CheinCopy(zh: "如 沉浸剧情", en: "e.g. Immersive story").text(lang), text: $style)
            }
        }
    }

    private var chipWrap: some View {
        L08FlowChips(items: L08Data.directions, selected: prefs) { item in
            if let index = prefs.firstIndex(of: item.zh) {
                prefs.remove(at: index)
            } else if prefs.count >= 3 {
                session.say(CheinCopy(zh: "最多选 3 个", en: "Choose up to 3"))
            } else {
                prefs.append(item.zh)
            }
        }
    }

    private func imageButton(_ title: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack {
                Image(systemName: on ? "checkmark" : "plus")
                L08Text(copy: title, style: .caption)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight)
            .background(on ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
    }

    private func imageSheet(_ kind: String) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: kind == "cover" ? CheinCopy(zh: "选择封面", en: "Choose a cover") : CheinCopy(zh: "选择 Logo", en: "Choose Logo"), style: .title3, weight: .bold)
            ForEach(["夜色", "相机", "河岸", "寻宝", "寻味"], id: \.self) { name in
                Button {
                    if kind == "cover" { coverOn = true } else { logoOn = true }
                    sheet = nil
                } label: {
                    Text(name)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(.plain)
            }
            CheinButton(CheinCopy(zh: "拍摄", en: "Shoot").text(lang), kind: .secondary) {
                if kind == "cover" { coverOn = true } else { logoOn = true }
                sheet = nil
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }

    private func goBack() {
        if mode == "form" && step > 1 {
            step -= 1
            return
        }
        if mode != "done" && dirty {
            session.ask(L08Dialog(
                title: CheinCopy(zh: "放弃创建俱乐部？", en: "Discard club creation?"),
                message: CheinCopy(zh: "已填写的内容不会保存", en: "What you've entered won't be saved"),
                confirmTitle: CheinCopy(zh: "放弃", en: "Give up"),
                cancelTitle: CheinCopy(zh: "继续填写", en: "Keep editing"),
                destructive: true,
                onConfirm: { session.back(fromForm: true) }
            ))
            return
        }
        session.back(fromForm: true)
    }

    private func checkName() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        nameError = L08Data.takenNames.contains(trimmed) ? "俱乐部名称已被使用，请换一个" : ""
    }

    private func advance() {
        guard !submitting else { return }
        if step == 3 { checkName() }
        if !canNext {
            if step == 1 { typeError = "请选择俱乐部类型" }
            if step == 3 && name.trimmingCharacters(in: .whitespaces).isEmpty { nameError = "请给俱乐部起个名字" }
            if step == 4 { cityError = "请填写所在城市" }
            return
        }
        if step < 4 {
            step += 1
            return
        }
        submit()
    }

    private func submit() {
        if L08Data.takenNames.contains(name.trimmingCharacters(in: .whitespaces)) {
            submitError = CheinCopy(zh: "俱乐部名称已被使用，请换一个", en: "That club name is taken. Please choose another")
            nameTaken = true
            return
        }
        mode = "done"
        submitError = nil
    }
}

struct L08Pick: Identifiable {
    let id: String
}

struct L08FlowChips: View {
    @Environment(\.cheinLang) private var lang
    let items: [CheinCopy]
    let selected: [String]
    let toggle: (CheinCopy) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ForEach(Array(stride(from: 0, to: items.count, by: 2)), id: \.self) { start in
                HStack(spacing: CheinSpace.side) {
                    chip(items[start])
                    if start + 1 < items.count { chip(items[start + 1]) }
                }
            }
        }
    }

    private func chip(_ item: CheinCopy) -> some View {
        CheinChip(item.text(lang), isOn: selected.contains(item.zh)) { toggle(item) }
    }
}

struct ClubEditPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let state: String

    @State private var name: String
    @State private var city: String
    @State private var keywords: String
    @State private var style: String
    @State private var intro: String
    @State private var clubType: String
    @State private var prefs: String
    @State private var memberFirst = true
    @State private var needsReview: Bool
    @State private var quota = 4
    @State private var dirty: Bool
    @State private var showDraft: Bool
    @State private var saveError: Bool
    @State private var failOnce: Bool
    @State private var fieldError = ""
    @State private var sheet: L08EditSheet?
    @State private var handled: Set<Int> = []

    init(state: String) {
        self.state = state
        let club = L08Data.bund
        _name = State(initialValue: club.name.zh)
        _city = State(initialValue: club.city.zh)
        _keywords = State(initialValue: "城市探索、解谜")
        _style = State(initialValue: "轻松")
        _intro = State(initialValue: club.intro.zh)
        _clubType = State(initialValue: club.type.zh)
        _prefs = State(initialValue: "城市定向、解谜路线")
        _needsReview = State(initialValue: club.joinPolicy == 1)
        _dirty = State(initialValue: state == "save-failed")
        _showDraft = State(initialValue: state == "draft")
        _saveError = State(initialValue: state == "save-failed")
        _failOnce = State(initialValue: state == "save-failed")
    }

    private var complete: Bool {
        dirty && !name.trimmingCharacters(in: .whitespaces).isEmpty && !city.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var missing: String {
        if !dirty { return CheinCopy(zh: "还没有修改", en: "No changes yet").text(lang) }
        if name.trimmingCharacters(in: .whitespaces).isEmpty { return CheinCopy(zh: "请填写俱乐部名称", en: "Enter a club name").text(lang) }
        return CheinCopy(zh: "请填写所在城市", en: "Enter your city").text(lang)
    }

    var body: some View {
        Group {
            if state == "loading" {
                L08Scaffold(title: CheinCopy(zh: "编辑资料", en: "Edit profile"), formLeave: true, forceBack: true) {
                    RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous).fill(CheinColor.surface).frame(height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                }
            } else if state == "no-permission" {
                L08Scaffold(title: CheinCopy(zh: "编辑资料", en: "Edit profile"), formLeave: true, forceBack: true) {
                    L08StateBox(
                        symbol: "lock",
                        title: CheinCopy(zh: "暂无编辑权限", en: "No edit permission"),
                        detail: CheinCopy(zh: "只有主理人和管理员可以编辑俱乐部资料", en: "Only the host and admins can edit the club profile"),
                        secondary: L08Strings.back,
                        secondaryBack: true
                    )
                }
            } else if state == "error" || state == "offline" {
                L08Scaffold(title: CheinCopy(zh: "编辑资料", en: "Edit profile"), formLeave: true, forceBack: true) {
                    L08StateBox(
                        symbol: state == "offline" ? "wifi.slash" : "exclamationmark.triangle",
                        title: state == "offline"
                            ? CheinCopy(zh: "网络连接失败", en: "Network connection failed")
                            : CheinCopy(zh: "编辑资料没能打开", en: "Couldn’t open Edit profile"),
                        detail: state == "offline" ? CheinCopy(zh: "检查网络后重新读取", en: "Check the connection and load again") : nil,
                        primary: CheinCopy(zh: "重新读取", en: "Load again")
                    )
                }
            } else {
                form
            }
        }
        .background(CheinColor.ground)
        .onAppear {
            if state == "dissolve" { sheet = .dissolve }
        }
        .sheet(item: $sheet) { item in
            editSheet(item)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { goBack() }
                    L08Text(copy: CheinCopy(zh: "编辑资料", en: "Edit profile"), style: .largeTitle, weight: .bold)
                    Spacer()
                    CheinFormConfirm(isComplete: complete, missing: missing) { save() }
                }
                .padding(.horizontal, CheinSpace.side)
                if showDraft {
                    L08InlineNote(
                        title: CheinCopy(zh: "本机有一份未保存的草稿（12月10日 22:41）", en: "There's an unsaved draft on this device (Dec 10, 22:41)")
                    )
                    HStack {
                        CheinButton(CheinCopy(zh: "恢复草稿", en: "Restore draft").text(lang), kind: .secondary) {
                            showDraft = false
                            name = "外滩夜行俱乐部 · 冬季"
                            mark()
                            session.say(CheinCopy(zh: "已恢复草稿", en: "Draft restored"))
                        }
                        CheinButton(CheinCopy(zh: "放弃本机草稿，读取当前资料", en: "Discard this device's draft and load current data").text(lang), kind: .secondary) {
                            showDraft = false
                            session.say(CheinCopy(zh: "已读取当前资料", en: "Loaded the current profile"))
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                L08SectionTitle(copy: CheinCopy(zh: "俱乐部形象", en: "Club look"))
                HStack(spacing: CheinSpace.side) {
                    Button { sheet = .image("logo") } label: {
                        VStack {
                            Image(systemName: "person.crop.square").font(.chein(.title2))
                            L08Text(copy: CheinCopy(zh: "头像", en: "Avatar"), style: .caption)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.cta)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(CheinColor.textPrimary)
                    Button { sheet = .image("cover") } label: {
                        VStack {
                            Image(systemName: "photo").font(.chein(.title2))
                            L08Text(copy: CheinCopy(zh: "封面", en: "Cover"), style: .caption)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.cta)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinSpace.side)
                L08SectionTitle(copy: CheinCopy(zh: "基础信息", en: "Basics"))
                editField(CheinCopy(zh: "名称", en: "Name"), text: $name)
                editField(CheinCopy(zh: "城市", en: "City"), text: $city)
                editField(CheinCopy(zh: "关键词", en: "Keyword"), text: $keywords)
                editField(CheinCopy(zh: "风格", en: "Style"), text: $style)
                if !fieldError.isEmpty {
                    L08Text(copy: CheinCopy(zh: fieldError, en: missing), style: .footnote, color: CheinColor.destructive)
                        .padding(.horizontal, CheinSpace.side)
                }
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L08Text(copy: CheinCopy(zh: "俱乐部介绍", en: "Club intro"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                    TextEditor(text: $intro)
                        .font(.chein(.body))
                        .frame(minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                        .padding(CheinSpace.side)
                        .scrollContentBackground(.hidden)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .onChange(of: intro) { _, _ in mark() }
                    L08Text(copy: CheinCopy(zh: "\(intro.count)/200", en: "\(intro.count)/200"), style: .caption, color: CheinColor.textTertiary)
                }
                .padding(.horizontal, CheinSpace.side)
                L08SectionTitle(copy: CheinCopy(zh: "定位", en: "Location"))
                L08Group {
                    CheinRow(CheinCopy(zh: "俱乐部类型", en: "Club type").text(lang), value: clubType) { sheet = .type }
                    CheinRow(CheinCopy(zh: "活动倾向", en: "Event preferences").text(lang), value: prefs) { sheet = .prefs }
                }
                L08SectionTitle(copy: CheinCopy(zh: "会员经营配置", en: "Membership operations settings"))
                L08Group {
                    VStack(alignment: .leading) {
                        L08Text(copy: CheinCopy(zh: "当前：公开加入 · 成员保留 \(quota) 个名额", en: "Current: Open to join · \(quota) spots reserved for members"), style: .body, weight: .semibold)
                        L08Text(copy: CheinCopy(zh: "仅主理人可设置", en: "Only the club host can set this"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    Toggle(isOn: $memberFirst) { L08Text(copy: CheinCopy(zh: "成员优先报名", en: "Member priority sign-up")) }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .onChange(of: memberFirst) { _, _ in mark() }
                    Toggle(isOn: $needsReview) { L08Text(copy: CheinCopy(zh: "入会需要审批", en: "Joining requires approval")) }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .onChange(of: needsReview) { _, _ in mark() }
                    HStack {
                        L08Text(copy: CheinCopy(zh: "成员保留名额", en: "Member reserved spots"))
                        Spacer()
                        L08Text(copy: CheinCopy(zh: "\(quota) 个", en: "\(quota)"), color: CheinColor.textSecondary)
                        Button { quota = max(0, quota - 1); mark() } label: {
                            Image(systemName: "minus").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "减少", en: "Decrease").text(lang)))
                        Button { quota = min(20, quota + 1); mark() } label: {
                            Image(systemName: "plus").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "增加", en: "Increase").text(lang)))
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                }
                L08Foot(copy: CheinCopy(zh: "只有主理人能改经营配置", en: "Only the club host can change business settings"))
                L08SectionTitle(copy: CheinCopy(zh: "危险操作", en: "Dangerous action"))
                L08Group {
                    Button { askDissolve() } label: {
                        VStack(alignment: .leading) {
                            L08Text(copy: CheinCopy(zh: "解散俱乐部", en: "Disband club"), style: .body, weight: .semibold, color: CheinColor.destructive)
                            L08Text(copy: CheinCopy(zh: "成员将失去俱乐部与群聊入口，已报名不会自动退款。", en: "Members will lose access to the club and group chat; existing sign-ups won't be refunded automatically."), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .buttonStyle(.plain)
                }
                if saveError {
                    L08InlineNote(
                        title: CheinCopy(zh: "保存失败", en: "Couldn't save"),
                        detail: CheinCopy(zh: "网络异常，修改仍保留在本页，请重试", en: "Network error; your changes are kept on this page. Please retry"),
                        action: L08Strings.retry,
                        onAction: save
                    )
                }
                CheinButton(CheinCopy(zh: "保存修改", en: "Save changes").text(lang)) { save() }
                    .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(CheinColor.ground)
        .onDisappear { session.toast = nil }
    }

    private func editField(_ label: CheinCopy, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L08Text(copy: label, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            CheinField(label.text(lang), text: text)
                .onChange(of: text.wrappedValue) { _, _ in
                    mark()
                    fieldError = ""
                }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func mark() { dirty = true }

    private func goBack() {
        if dirty {
            session.ask(L08Dialog(
                title: CheinCopy(zh: "放弃本轮修改", en: "Discard this round's changes"),
                message: nil,
                confirmTitle: CheinCopy(zh: "确认放弃", en: "Confirm give up"),
                cancelTitle: CheinCopy(zh: "继续编辑", en: "Continue editing"),
                destructive: true,
                onConfirm: { session.back(fromForm: true) }
            ))
            return
        }
        session.back(fromForm: true)
    }

    private func save() {
        if !dirty {
            session.say(CheinCopy(zh: "还没有修改", en: "No changes yet"))
            return
        }
        if name.trimmingCharacters(in: .whitespaces).isEmpty {
            fieldError = "请填写俱乐部名称"
            return
        }
        if city.trimmingCharacters(in: .whitespaces).isEmpty {
            fieldError = "请填写所在城市"
            return
        }
        if failOnce {
            failOnce = false
            saveError = true
            return
        }
        saveError = false
        dirty = false
        session.say(CheinCopy(zh: "已保存", en: "Saved"))
    }

    private func askDissolve() {
        session.ask(L08Dialog(
            title: CheinCopy(zh: "解散「外滩夜行俱乐部」？", en: "Disband “Bund Night Walk Club”?"),
            message: CheinCopy(zh: "成员将失去俱乐部与群聊入口，已报名不会自动退款。解散前需要先处理完所有资金。", en: "Members will lose the club and group chat. Existing sign-ups are not refunded automatically. Finish every payment before disbanding."),
            confirmTitle: CheinCopy(zh: "检查解散条件", en: "Check disband conditions"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: { sheet = .dissolve }
        ))
    }

    @ViewBuilder private func editSheet(_ item: L08EditSheet) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                switch item {
                case .image(let kind):
                    L08Text(copy: kind == "cover" ? CheinCopy(zh: "更换封面", en: "Change cover") : CheinCopy(zh: "更换头像", en: "Change avatar"), style: .title3, weight: .bold)
                    ForEach(["夜色", "相机", "河岸"], id: \.self) { name in
                        Button {
                            mark()
                            sheet = nil
                        } label: {
                            Text(name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        }
                        .buttonStyle(.plain)
                    }
                case .type:
                    L08Text(copy: CheinCopy(zh: "俱乐部类型", en: "Club type"), style: .title3, weight: .bold)
                    ForEach(L08Data.clubTypes, id: \.zh) { type in
                        Button {
                            clubType = type.text(lang)
                            mark()
                            sheet = nil
                        } label: {
                            HStack {
                                L08Text(copy: type)
                                Spacer()
                                if clubType == type.zh || clubType == type.en { Image(systemName: "checkmark") }
                            }
                            .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(CheinColor.textPrimary)
                    }
                case .prefs:
                    L08Text(copy: CheinCopy(zh: "活动倾向", en: "Event preferences"), style: .title3, weight: .bold)
                    L08FlowChips(items: L08Data.directions, selected: prefs.split(separator: "、").map(String.init) + prefs.split(separator: ", ").map(String.init)) { item in
                        var parts = prefs.split { $0 == "、" || $0 == "," }.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        if let index = parts.firstIndex(of: item.zh) ?? parts.firstIndex(of: item.en) {
                            parts.remove(at: index)
                        } else if parts.count >= 3 {
                            session.say(CheinCopy(zh: "最多选 3 个", en: "Choose up to 3"))
                            return
                        } else {
                            parts.append(item.zh)
                        }
                        prefs = parts.joined(separator: "、")
                    }
                    CheinButton(CheinCopy(zh: "应用", en: "Apply").text(lang)) {
                        mark()
                        sheet = nil
                    }
                case .dissolve:
                    dissolveSheet
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
    }

    private var dissolveSheet: some View {
        let items: [(CheinCopy, CheinCopy, CheinCopy)] = [
            (CheinCopy(zh: "外滩夜行档案 · 12月12日场", en: "Bund Night Walk archive · Dec 12 session"), CheinCopy(zh: "6 笔报名未结束 · ¥408.00", en: "6 sign-ups still open · ¥408.00"), CheinCopy(zh: "去退款", en: "Request refund")),
            (CheinCopy(zh: "老码头咖啡 · 合作分润", en: "Old Dock Coffee · partner revenue share"), CheinCopy(zh: "待商家确认 · ¥120.00", en: "Awaiting merchant confirmation · ¥120.00"), CheinCopy(zh: "去处理", en: "Handle"))
        ]
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "解散前待处理", en: "To do before disbanding"), style: .title3, weight: .bold)
            L08Text(copy: CheinCopy(zh: "这些资金事实即使原合作或主题已隐藏也会保留。逐笔处理、系统确认终态后才能解散。", en: "These fund records are kept even if the original partnership or theme is hidden. You can only disband after each item is handled and the system confirms the final status."), style: .subhead, color: CheinColor.textSecondary)
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack {
                    VStack(alignment: .leading) {
                        L08Text(copy: item.0, style: .body, weight: .semibold)
                        L08Text(copy: item.1, style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer()
                    if handled.contains(index) {
                        L08Text(copy: CheinCopy(zh: "已处理", en: "Handled"), style: .caption, weight: .semibold, color: CheinColor.success)
                    } else {
                        Button {
                            handled.insert(index)
                        } label: {
                            Text(item.2.text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(minHeight: CheinHit.minimum)
                                .padding(.horizontal, CheinSpace.side)
                                .background(CheinColor.primaryFill, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
            L08DangerButton(
                title: CheinCopy(zh: "解散俱乐部", en: "Disband club"),
                enabled: handled.count == items.count,
                reason: CheinCopy(zh: "暂时不能解散：还有待处理的资金", en: "Can't disband yet: funds are still pending")
            ) {
                sheet = nil
                session.say(CheinCopy(zh: "俱乐部已解散", en: "Club disbanded"))
                session.open("club-mine")
            }
            CheinButton(CheinCopy(zh: "改为转让主理人", en: "Transfer the club host instead").text(lang), kind: .secondary) {
                sheet = nil
                session.open("club-transfer")
            }
        }
    }
}

enum L08EditSheet: Identifiable {
    case image(String)
    case type
    case prefs
    case dissolve
    var id: String {
        switch self {
        case .image(let kind): return "image-\(kind)"
        case .type: return "type"
        case .prefs: return "prefs"
        case .dissolve: return "dissolve"
        }
    }
}
