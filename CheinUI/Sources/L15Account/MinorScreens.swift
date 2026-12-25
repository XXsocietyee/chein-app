import CheinRoute
import CheinDesign
import SwiftUI

// MARK: - age-gate · 确认年龄

/// After sign-up, from 未成年模式, or before an external game opens (`params["for"] == "external-game"`,
/// App Store 4.7.5). Birth date through the system DatePicker; on iOS 26+ an external-game launch first asks the
/// system Declared Age Range.
struct AgeGateScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var birth: L15BirthDate?
    @State private var busy = false
    @State private var failed = false
    /// Fixture-only (proto forms-1219g age-gate f-error): 2010 / 02 / 31, only 日 in error. The live picker cannot
    /// produce an impossible date, so a live page never sets this.
    @State private var invalidDay = false
    @State private var askedSystem = false

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        let samples = L15MinorSource.data == nil && CheinData.showsSample("age-gate")
        let start: String
        switch state {
        case "adult", "minor", "unknown": start = state
        default: start = "form"
        }
        _phase = State(initialValue: start)
        let filled = ["f-filled", "f-error", "f-loading", "submitting", "error", "minor"].contains(state)
        let badDay = samples && (state == "error" || state == "f-error")
        _invalidDay = State(initialValue: badDay)
        _birth = State(initialValue: badDay ? L15MinorSample.badDay : samples && filled ? L15MinorSample.me : (samples && state == "adult" ? L15BirthDate(year: 2000, month: 5, day: 1) : nil))
        _busy = State(initialValue: state == "submitting" || state == "f-loading")
        _failed = State(initialValue: !badDay && (state == "error" || state == "f-error"))
    }

    private var externalGame: Bool { params["for"] == "external-game" }
    private var flowOpen: Bool { L15MinorSource.data?.guardianFlowOpen ?? CheinData.showsSample("guardian-auth") }
    /// Without the live birthday store (and outside samples) 确认 could save nothing: the page is closed, as
    /// minor-mode and guardian-auth are, instead of showing a result that was never stored.
    private var source: CheinSource<L15MinorData> { L15MinorSource.source("age-gate") }
    private var closed: Bool {
        if case .unavailable = source { return true }
        return false
    }

    var body: some View {
        if closed {
            AccountScreen {
                AccountNav()
                    .padding(.vertical, -(CheinSpace.rowHeight - CheinHit.minimum) / 2)
                CheinUnavailable(actionTitle: C("返回", "Back")) { hub.back() }
            }
        } else {
            formPage
        }
    }

    private var formPage: some View {
        AccountScreen {
            AccountNav(trailing: AnyView(MinorHelpButton(
                title: C("为什么要生日", "Why your birthday"),
                message: C("只用于计算年龄，不对外展示。未满 18 周岁报名时需要监护人授权。", "Only used to work out your age, never shown. Under 18, sign-up needs a guardian.")
            )))
            .padding(.vertical, -(CheinSpace.rowHeight - CheinHit.minimum) / 2)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch phase {
                    case "adult": adult
                    case "minor": minor
                    case "unknown": unknown
                    default: form
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollDismissesKeyboard(.interactively)
            .cheinFormDock { dock }
        }
        .animation(CheinMotion.push, value: phase)
        .task {
            guard externalGame, phase == "form", !askedSystem else { return }
            askedSystem = true
            switch await L15AgeRangeBridge.request() {
            case .adult: phase = "adult"; hub.pulse(.success)
            case .under18: phase = "minor"
            case .unknown: break
            }
        }
    }

    // MARK: form (normal / f-empty / f-focused / f-filled / f-error / f-loading / submitting / error)

    @ViewBuilder private var form: some View {
        MinorHeader(
            title: C("你的生日", "Your birthday"),
            subtitle: externalGame ? C("这个游戏开始前需要确认年龄", "This game needs your age before it starts") : C("决定报名是否需要监护人授权", "Decides if sign-up needs a guardian")
        )
        MinorBirthFields(
            birth: $birth,
            helper: helper,
            error: failed ? C("没保存成功，请重试", "Couldn’t save. Please try again") : invalidDay ? C("2 月没有 31 日，请检查日期", "February has no 31st. Check the date") : nil,
            dayError: invalidDay,
            autoOpen: state == "f-focused"
        )
        .padding(.horizontal, CheinSpace.side)
        .onChange(of: birth) { _, _ in
            failed = false
            invalidDay = false
        }
    }

    private var helper: CheinCopy {
        guard let birth, !invalidDay else { return C("仅用于计算年龄，不对外展示", "Only used for your age, never shown") }
        let age = birth.age()
        return age >= 18
            ? C("\(age) 周岁 · 已满 18 周岁", "\(age) years old · 18 or over")
            : C("\(age) 周岁 · 未满 18 周岁，报名需要监护人授权", "\(age) years old · under 18, sign-up needs a guardian")
    }

    // MARK: results

    @ViewBuilder private var adult: some View {
        MinorResultHead(glyph: "成", title: C("已满 18 周岁", "18 or over"), sub: externalGame ? C("可以开始游戏", "You can start the game") : C("可以直接报名、下单和组队", "Sign up, check out and join teams directly"))
        if let birth {
            MinorCard {
                MinorKV(C("出生日期", "Date of birth"), text: birth.text(hub.lang))
                MinorKV(C("年龄", "Age"), text: hub.text(C("\(birth.age()) 周岁", "\(birth.age())")), divider: true)
            }
        }
    }

    @ViewBuilder private var minor: some View {
        let age = birth?.age() ?? 0
        let band = L15AgeBand(age: age)
        let open = flowOpen && band == .guardian
        MinorResultHead(
            glyph: "少", rotation: 4,
            title: C("未满 18 周岁", "Under 18"),
            sub: band == .blocked
                ? C("未满 14 周岁暂不能报名", "Sign-up isn’t available under 14")
                : open ? C("报名前请监护人授权一次", "A guardian authorizes once before sign-up") : C("城瘾暂不面向未满 18 周岁的用户开放报名", "Sign-up isn’t open to people under 18 yet")
        )
        MinorCard {
            if birth != nil {
                MinorKV(C("年龄", "Age"), text: hub.text(C("\(age) 周岁", "\(age) years old")))
            }
            MinorKV(C("浏览、收藏、下单", "Browse, save, check out"), divider: birth != nil) { MinorDot(word: C("可以", "Allowed")) }
            MinorKV(externalGame ? C("这个游戏", "This game") : C("报名活动", "Event sign-up"), divider: true) {
                MinorDot(word: open && !externalGame ? C("需授权", "Needs authorization") : C("暂不可用", "Not available"), tone: .warn)
            }
        }
        if open && !externalGame {
            MinorAuthList(title: C("监护人会授权", "What the guardian authorises"))
            MinorSectionTitle(title: C("怎么授权", "How it works"))
            MinorCard {
                MinorLinkRow(symbol: "1.circle", tint: CheinPaper.leadWell, title: C("监护人生成邀请码", "Guardian creates a code"), sub: C("设置 → 未成年模式 → 我是监护人", "Settings → Minor mode → I’m a guardian"))
                MinorLinkRow(symbol: "2.circle", tint: CheinPaper.leadWell, title: C("你输入邀请码并确认", "You enter it and confirm"), divider: true)
                MinorLinkRow(symbol: "3.circle", tint: CheinPaper.leadWell, title: C("双方都能看到授权记录", "Both see the record"), divider: true)
            }
        }
        MinorRulesRow()
    }

    @ViewBuilder private var unknown: some View {
        MinorResultHead(glyph: "?", off: true, rotation: 0, title: C("还没确认年龄", "Age not confirmed"), sub: C("不按成年人处理", "Not treated as an adult"))
        MinorCard {
            MinorKV(C("浏览、下单", "Browse, check out")) { MinorDot(word: C("可以", "Allowed")) }
            MinorKV(C("报名活动", "Event sign-up"), divider: true) { MinorDot(word: C("先填出生日期", "Add date of birth first"), tone: .warn) }
        }
        MinorRulesRow()
    }

    // MARK: dock

    @ViewBuilder private var dock: some View {
        switch phase {
        case "adult":
            CheinCapsuleButton(hub.text(C("完成", "Done")), haptic: .success) { hub.back() }
            CheinCapsuleButton(hub.text(C("改出生日期", "Change date of birth")), kind: .secondary, haptic: .light) { phase = "form" }
        case "minor":
            let open = flowOpen && L15AgeBand(age: birth?.age() ?? 0) == .guardian && !externalGame
            if open {
                CheinCapsuleButton(hub.text(C("我已拿到邀请码", "I have an invite code"))) { hub.go("guardian-auth", state: "child-enter") }
                MinorShareCapsule(
                    title: C("请监护人授权", "Ask a guardian"),
                    message: C("请在城瘾「设置 → 未成年模式 → 我是监护人」为我生成邀请码。", "Please open Chein → Settings → Minor mode → I’m a guardian and create an invite code for me.")
                )
            }
            CheinCapsuleButton(hub.text(externalGame ? C("返回", "Back") : C("先逛逛", "Browse for now")), kind: .secondary, haptic: .light) { hub.back() }
        case "unknown":
            CheinCapsuleButton(hub.text(C("填写出生日期", "Add date of birth"))) { phase = "form" }
            CheinCapsuleButton(hub.text(C("先逛逛", "Browse for now")), kind: .secondary, haptic: .light) { hub.back() }
        default:
            CheinCapsuleButton(hub.text(C("确认", "Confirm")), isLoading: busy) { confirm() }
                .disabled(birth == nil || invalidDay)
            CheinCapsuleButton(hub.text(C("暂不填写", "Not now")), kind: .secondary, haptic: .light) { phase = "unknown" }
        }
    }

    private func confirm() {
        guard let birth, !busy else { return }
        busy = true
        Task {
            var saved = true
            if let data = L15MinorSource.data {
                saved = await data.minorSaveBirthDate(birth)
            } else {
                try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            }
            busy = false
            guard saved else {
                failed = true
                hub.pulse(.error)
                return
            }
            phase = birth.age() >= 18 ? "adult" : "minor"
            hub.pulse(birth.age() >= 18 ? .success : .warning)
        }
    }
}

/// `?` glass circle top-trailing → small info sheet.
struct MinorHelpButton: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    let message: CheinCopy
    @State private var open = false

    var body: some View {
        AccountIconButton(systemImage: "questionmark.circle", label: title) { open = true }
            .cheinInfoSheet(isPresented: $open, title: hub.text(title), message: hub.text(message), button: hub.text(C("知道了", "Got it")))
    }
}

// MARK: - minor-mode · 未成年模式 (设置 → 未成年模式)

struct MinorModeScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    @State private var phase: String
    @State private var children: Int? = nil

    init(state: String) {
        self.state = state
        let live = L15MinorSource.data != nil
        _phase = State(initialValue: live ? "loading" : state)
    }

    private var source: CheinSource<L15MinorData> { L15MinorSource.source("minor-mode") }

    var body: some View {
        AccountScreen {
            AccountNav()
                .padding(.vertical, -(CheinSpace.rowHeight - CheinHit.minimum) / 2)
            ScrollView {
                // One explicit stack: left to ScrollView's implicit stack, the section titles and cards spread apart.
                VStack(alignment: .leading, spacing: 0) {
                    AccountLargeTitle(title: C("未成年模式", "Minor mode"))
                    content
                }
                .padding(.bottom, CheinSpace.sectionTop * 2)
            }
        }
        .task { await load() }
        .animation(CheinMotion.push, value: phase)
    }

    @ViewBuilder private var content: some View {
        if case .unavailable = source {
            CheinUnavailable(actionTitle: C("返回", "Back")) { hub.back() }
        } else if phase == "signed-out" {
            AccountStatus(systemImage: "person", title: C("登录后查看", "Sign in to view"), actionTitle: C("登录", "Sign in")) { hub.go("login") }
        } else if phase == "loading" {
            // proto zz-1219c-minor minor-mode@loading: ui.skeleton('list').
            AccountSkeleton(kind: .list)
        } else if phase == "error" {
            AccountStatus(systemImage: "exclamationmark.triangle", title: C("加载失败", "Couldn’t load"), actionTitle: C("重试", "Retry")) {
                phase = "loading"
                Task { await load() }
            }
        } else {
            me
            MinorSectionTitle(title: C("监护人", "Guardian"))
            MinorCard {
                MinorLinkRow(symbol: "person.2.fill", tint: CheinPaper.leadWell, title: C("我是监护人", "I’m a guardian"), sub: C("生成邀请码、查看、撤销", "Create a code, view, revoke")) {
                    hub.go("guardian-auth", state: "guardian")
                }
                MinorLinkRow(symbol: "checkmark", tint: CheinPaper.leadWell, title: C("我授权的孩子", "Children I authorized"), value: children.map(String.init), divider: true) {
                    hub.go("guardian-auth", state: "guardian-active")
                }
            }
            MinorRulesRow()
        }
    }

    @ViewBuilder private var me: some View {
        MinorSectionTitle(title: C("我", "Me"))
        MinorCard {
            switch phase {
            case "minor":
                MinorLinkRow(symbol: "person.fill", tint: CheinPaper.leadWell, title: C("授权中", "Authorized"), status: (C("生效", "Active"), .ok))
                MinorLinkRow(symbol: "person.2.fill", tint: CheinPaper.leadWell, title: C("监护人", "Guardian"), sub: L15MinorSample.guardian, divider: true) {
                    hub.go("guardian-auth", state: "child-active")
                }
            case "minor-none":
                MinorLinkRow(symbol: "person.fill", tint: CheinPaper.leadWell, title: C("未满 18 周岁", "Under 18"), status: (C("报名前需授权", "Needed to sign up"), .warn))
                MinorLinkRow(symbol: "qrcode", tint: CheinPaper.leadWell, title: C("输入邀请码", "Enter invite code"), divider: true) {
                    hub.go("guardian-auth", state: "child-enter")
                }
            case "unknown":
                MinorLinkRow(symbol: "person.fill", tint: CheinPaper.leadWell, title: C("还没确认年龄", "Age not confirmed"), status: (C("不按成年人处理", "Not treated as adult"), .off))
                MinorLinkRow(symbol: "calendar", tint: CheinPaper.leadWell, title: C("填写出生日期", "Add date of birth"), divider: true) { hub.go("age-gate") }
            default:
                MinorLinkRow(symbol: "person.fill", tint: CheinPaper.leadWell, title: C("已满 18 周岁", "18 or over"), status: (C("未开启", "Off"), .off))
                MinorLinkRow(symbol: "calendar", tint: CheinPaper.leadWell, title: C("改出生日期", "Change date of birth"), divider: true) { hub.go("age-gate") }
            }
        }
    }

    private func load() async {
        switch source {
        case .unavailable:
            return
        case .sample:
            if children == nil { children = 1 }
        case .live(let data):
            guard data.isSignedIn else { phase = "signed-out"; return }
            let status = await data.minorStatus()
            let records = await data.guardianRecords()
            switch status {
            case .loaded(let value):
                switch value {
                case .unknown: phase = "unknown"
                case .adult: phase = "normal"
                case .minor: phase = "minor-none"
                case .authorised: phase = "minor"
                }
            case .failed: phase = "error"
            case .empty: phase = "unknown"
            case .loading: phase = "loading"
            }
            if case .loaded(let list) = records { children = list.filter { $0.revokedAt == nil }.count } else { children = 0 }
        }
    }
}

// MARK: - guardian-auth · 监护授权 (guardian side + child side)

struct GuardianAuthScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    @State private var phase: String
    @State private var name: String
    @State private var birth: L15BirthDate?
    @State private var relation: String
    @State private var choosingRelation = false
    @State private var code: String
    @State private var issued: String?
    @State private var invite: L15GuardianInvite? = nil
    @State private var record: L15GuardianRecord? = nil
    @State private var busy = false
    @State private var error: CheinCopy?
    @State private var confirmRevoke = false
    @State private var confirmNotMine = false
    @State private var wrongCodeInfo = false

    init(state: String) {
        self.state = state
        let sample = L15MinorSource.data == nil && CheinData.showsSample("guardian-auth")
        var start = state
        switch state {
        case "f-empty", "f-focused", "f-filled", "f-error", "f-loading": start = "guardian"
        default: break
        }
        _phase = State(initialValue: start)
        let filled = sample && ["guardian", "f-filled", "f-error", "f-loading"].contains(state)
        _name = State(initialValue: filled ? (state == "f-error" ? "  " : L15MinorSample.childName.zh) : "")
        _birth = State(initialValue: filled ? L15MinorSample.child : nil)
        _relation = State(initialValue: filled ? "父母" : "")
        _code = State(initialValue: sample && state == "code-invalid" ? "305110" : "")
        _issued = State(initialValue: sample && state == "guardian-code" ? L15MinorSample.code : nil)
        _busy = State(initialValue: state == "f-loading")
        _error = State(initialValue: state == "code-invalid" ? C("邀请码不对或已过期", "Invalid or expired code") : (state == "f-error" ? C("称呼不能只有空格", "The name can’t be only spaces") : nil))
        // Sample-only (showsSample is false in Release), so the masked sample guardian line stays out of Release.
        #if DEBUG
        if sample {
            _invite = State(initialValue: L15GuardianInvite(code: L15MinorSample.code, guardianName: "王**", guardianLine: "父母 · 138****0000", childBirth: L15MinorSample.child))
            _record = State(initialValue: L15GuardianRecord(
                id: "sample", childName: L15MinorSample.childName.zh, childBirth: L15MinorSample.child,
                guardian: L15MinorSample.guardian.zh, since: L15MinorSample.since.zh,
                revokedAt: state == "revoked" ? L15MinorSample.revoked.zh : nil
            ))
        }
        #endif
    }

    private var source: CheinSource<L15MinorData> { L15MinorSource.source("guardian-auth") }
    private var sample: Bool { if case .sample = source { return true } else { return false } }
    private var flowOpen: Bool { L15MinorSource.data?.guardianFlowOpen ?? sample }
    private var liveSignedOut: Bool {
        guard let data = L15MinorSource.data else { return false }
        return !data.isSignedIn
    }

    var body: some View {
        AccountScreen {
            AccountNav(trailing: helpButton)
                .padding(.vertical, -(CheinSpace.rowHeight - CheinHit.minimum) / 2)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { content }
                    .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollDismissesKeyboard(.interactively)
            .cheinFormDock { dock }
        }
        .animation(CheinMotion.push, value: phase)
        .task { await loadRecord() }
        .alert(hub.text(C("撤销监护授权？", "Revoke the authorization?")), isPresented: $confirmRevoke) {
            Button(hub.text(C("撤销", "Revoke")), role: .destructive) { revoke() }
            Button(hub.text(C("取消", "Cancel")), role: .cancel) {}
        } message: {
            Text(hub.text(C("孩子报名需要重新授权；已报名的活动和订单不受影响。", "Your child will need a new authorization to sign up. Existing sign-ups and orders are not affected.")))
        }
        .alert(hub.text(C("不是你的监护人？", "Not your guardian?")), isPresented: $confirmNotMine) {
            Button(hub.text(C("不确认", "Don’t confirm")), role: .destructive) { code = ""; phase = "child-enter" }
            Button(hub.text(C("取消", "Cancel")), role: .cancel) {}
        } message: {
            Text(hub.text(C("这个邀请码不会生效。请让监护人重新生成。", "This code won’t be used. Ask your guardian for a new one.")))
        }
        .cheinInfoSheet(
            isPresented: $wrongCodeInfo,
            title: hub.text(C("邀请码不对？", "Wrong code?")),
            message: hub.text(C("请让监护人在「监护授权」里重新生成；每个码 24 小时内有效，只能用一次。", "Ask your guardian to create a new one. Each code works once, for 24 hours.")),
            button: hub.text(C("知道了", "Got it"))
        )
    }

    private var helpButton: AnyView? {
        guard ["guardian", "child-enter", "code-invalid"].contains(phase) else { return nil }
        return AnyView(MinorHelpButton(
            title: C("监护授权", "Guardian authorization"),
            message: C("授权后孩子可以报名需要监护人同意的活动；你可以随时在「未成年模式」里撤销。", "Once authorized, your child can sign up for events that need a guardian. You can revoke it any time in Minor mode.")
        ))
    }

    private func relationText(_ zh: String) -> String {
        switch zh {
        case "父母": hub.text(C("父母", "Parent"))
        case "祖父母": hub.text(C("祖父母", "Grandparent"))
        default: hub.text(C("其他法定监护人", "Other legal guardian"))
        }
    }

    // MARK: content

    @ViewBuilder private var content: some View {
        if case .unavailable = source {
            CheinUnavailable(actionTitle: C("返回", "Back")) { hub.back() }
        } else if phase == "signed-out" || liveSignedOut {
            MinorHeader(title: C("监护授权", "Guardian authorization"))
            AccountStatus(systemImage: "person", title: C("登录后查看", "Sign in to view"), detail: C("登录后生成或输入邀请码", "Sign in to create or enter a code"), actionTitle: C("登录", "Sign in")) { hub.go("login") }
        } else if phase == "loading" {
            MinorHeader(title: C("监护授权", "Guardian authorization"))
            // proto zz-1219c-minor guardian-auth@loading: ui.skeleton('detail').
            AccountSkeleton(kind: .detail)
        } else if !flowOpen {
            MinorHeader(title: C("监护授权", "Guardian authorization"))
            AccountStatus(systemImage: "lock", title: C("暂未开放", "Not available yet"), detail: C("城瘾暂不面向未满 18 周岁的用户开放报名", "Sign-up isn’t open to people under 18 yet"))
        } else {
            switch phase {
            case "guardian-code": guardianCode
            case "guardian-active": recordView(guardianSide: true)
            case "child-enter", "code-invalid": childEnter
            case "child-confirm": childConfirm
            case "child-active": recordView(guardianSide: false)
            case "revoked": revoked
            default: guardianForm
            }
        }
    }

    @ViewBuilder private var guardianForm: some View {
        let age = birth?.age()
        MinorHeader(title: C("为孩子授权", "Authorize your child"), subtitle: C("孩子输入并确认后生效", "Takes effect once your child confirms"))
        VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
            CheinTextField(
                hub.text(C("孩子的称呼", "Child’s name")), text: $name,
                helper: hub.text(C("只有你和孩子能看到", "Only you and your child see it")),
                limit: 10,
                error: error.map(hub.text)
            )
            CheinFormGroupTitle(hub.text(C("孩子的出生日期", "Child’s date of birth")))
            MinorBirthFields(
                birth: $birth,
                helper: age.map { $0 < 18 ? C("\($0) 周岁 · 未满 18 周岁", "\($0) years old · under 18") : C("\($0) 周岁 · 不需要授权", "\($0) years old · no authorization needed") },
                autoOpen: false
            )
            CheinPickerField(hub.text(C("你与孩子的关系", "Your relationship")), value: relation.isEmpty ? nil : relationText(relation)) {
                choosingRelation = true
            }
            .confirmationDialog(hub.text(C("你与孩子的关系", "Your relationship")), isPresented: $choosingRelation, titleVisibility: .visible) {
                ForEach(["父母", "祖父母", "其他法定监护人"], id: \.self) { item in
                    Button(relationText(item)) { relation = item; hub.pulse(.selection) }
                }
                Button(hub.text(C("取消", "Cancel")), role: .cancel) {}
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .onChange(of: name) { _, _ in error = nil }
        MinorAuthList(title: C("孩子确认后，你授权", "Once confirmed, you authorize"))
        MinorRulesRow()
    }

    private var formReady: Bool {
        guard let age = birth?.age(), age < 18, L15AgeBand(age: age) == .guardian else { return false }
        return !name.trimmingCharacters(in: .whitespaces).isEmpty && !relation.isEmpty
    }

    @ViewBuilder private var guardianCode: some View {
        MinorHeader(title: C("邀请码", "Invite code"), subtitle: C("孩子在未成年模式里输入", "Your child enters it in Minor mode"))
        VStack(spacing: 12) {
            HStack(spacing: CheinFormMetrics.codeGap) {
                ForEach(Array((issued ?? "").enumerated()), id: \.offset) { _, char in
                    Text(String(char))
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinFormMetrics.codeBox)
                        .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.codeBox))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(hub.text(C("邀请码", "Invite code"))))
            .accessibilityValue(Text(issued ?? ""))
            Text(hub.text(C("24 小时内有效 · 只能用一次", "Valid 24 hours · single use")))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 22)
        .background(CheinColor.surface, in: CheinRadius.continuous(MinorMetric.cardRadius))
        .padding(.horizontal, CheinSpace.side)
        MinorCard {
            MinorKV(C("孩子", "Child"), text: "\(name.isEmpty ? hub.text(L15MinorSample.childName) : name) · \(birth?.text(hub.lang) ?? "")")
            MinorKV(C("状态", "Status"), divider: true) { MinorDot(word: C("等待孩子确认", "Waiting for your child"), tone: .warn) }
        }
        .padding(.top, CheinSpace.titleToContent)
        MinorCard {
            MinorLinkRow(symbol: "arrow.clockwise", tint: CheinPaper.leadWell, title: C("重新生成", "Create a new code"), sub: C("旧码会失效", "The old code stops working")) { issue() }
            MinorLinkRow(symbol: "checkmark", tint: CheinPaper.leadWell, title: C("孩子已确认", "Child confirmed"), divider: true) {
                Task { await loadRecord(); phase = "guardian-active" }
            }
        }
        .padding(.top, CheinSpace.titleToContent)
    }

    @ViewBuilder private func recordView(guardianSide: Bool) -> some View {
        if let record {
            MinorHeader(title: C("授权记录", "Authorization record"))
            MinorResultHead(glyph: "护", rotation: -4, title: C(record.childName, record.childName), status: (C("授权中", "Active"), .ok))
            MinorSectionTitle(title: C("授权记录", "Record"))
            MinorCard {
                MinorKV(C("年龄", "Age"), text: hub.text(C("\(record.childBirth.age()) 周岁", "\(record.childBirth.age()) years old")))
                MinorKV(C("出生日期", "Date of birth"), text: record.childBirth.text(hub.lang), divider: true)
                MinorKV(C("监护人", "Guardian"), text: guardianSide ? hub.text(C("你 · \(relationText(relation.isEmpty ? "父母" : relation))", "You · \(relationText(relation.isEmpty ? "父母" : relation))")) : record.guardian, divider: true)
                MinorKV(C("生效", "Since"), text: record.since, divider: true)
                MinorKV(C("自动结束", "Ends"), text: record.childBirth.eighteenth.text(hub.lang), divider: true)
            }
            MinorAuthList(title: C("授权内容", "What is authorized"))
            MinorRulesRow()
        } else {
            MinorHeader(title: C("授权记录", "Authorization record"))
            AccountStatus(systemImage: "person.2", title: guardianSide ? C("还没有授权的孩子", "No authorized children yet") : C("还没有授权记录", "No authorization yet"))
        }
    }

    @ViewBuilder private var childEnter: some View {
        MinorHeader(title: C("输入邀请码", "Enter invite code"), subtitle: C("监护人发给你的 6 位码", "The 6-digit code from your guardian"))
        VStack(alignment: .leading, spacing: 8) {
            CheinOneTimeCode(code: $code, error: error.map(hub.text)) { _ in readCode() }
            if error == nil {
                Text(hub.text(C("24 小时内有效", "Valid for 24 hours")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .onChange(of: code) { _, _ in if code.count < 6 { error = nil } }
    }

    @ViewBuilder private var childConfirm: some View {
        if let invite {
            VStack(spacing: 8) {
                Text(String(invite.guardianName.prefix(1)))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: MinorMetric.avatar, height: MinorMetric.avatar)
                    .background(CheinColor.strong, in: Circle())
                    .accessibilityHidden(true)
                Text(hub.text(C("\(invite.guardianName) 想为你授权", "\(invite.guardianName) wants to authorize you")))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(invite.guardianLine)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
            .padding(.bottom, CheinSpace.titleToContent)
            MinorCard {
                MinorKV(C("你的出生日期", "Your date of birth"), text: invite.childBirth.text(hub.lang))
                MinorKV(C("年龄", "Age"), text: hub.text(C("\(invite.childBirth.age()) 周岁", "\(invite.childBirth.age())")), divider: true)
            }
            MinorAuthList(title: C("授权内容", "What is authorized"))
            MinorRulesRow()
        }
    }

    @ViewBuilder private var revoked: some View {
        MinorResultHead(glyph: "护", off: true, rotation: 0, title: C("授权已撤销", "Authorization revoked"), status: (C("已撤销", "Revoked"), .off))
        MinorCard {
            MinorKV(C("未成年人", "Minor"), text: record?.childName ?? "")
            MinorKV(C("撤销时间", "Revoked"), text: record?.revokedAt ?? "", divider: true)
            MinorKV(C("已报名的活动和订单", "Existing sign-ups and orders"), divider: true) { MinorDot(word: C("不受影响", "Not affected")) }
        }
    }

    // MARK: dock

    @ViewBuilder private var dock: some View {
        if flowOpen, source.isAvailable {
            switch phase {
            case "guardian":
                CheinCapsuleButton(hub.text(C("生成邀请码", "Create invite code")), isLoading: busy) { issue() }
                    .disabled(!formReady)
            case "guardian-code":
                MinorShareCapsule(title: C("发给孩子", "Send to your child"), message: C("城瘾监护授权邀请码：\(issued ?? "")，24 小时内有效。", "Chein guardian invite code: \(issued ?? ""), valid for 24 hours."))
            case "guardian-active":
                if record != nil {
                    CheinCapsuleButton(hub.text(C("撤销授权", "Revoke")), kind: .destructive, haptic: .warning) { confirmRevoke = true }
                }
            case "child-enter", "code-invalid":
                CheinCapsuleButton(hub.text(C("下一步", "Next")), isLoading: busy) { readCode() }
                    .disabled(code.count < 6)
                CheinCapsuleButton(hub.text(C("邀请码不对", "Wrong code")), kind: .secondary, haptic: .light) { wrongCodeInfo = true }
            case "child-confirm":
                CheinCapsuleButton(hub.text(C("确认授权", "Confirm")), isLoading: busy, haptic: .success) { confirmChild() }
                CheinCapsuleButton(hub.text(C("不是我的监护人", "Not my guardian")), kind: .secondary, haptic: .light) { confirmNotMine = true }
            case "child-active":
                CheinCapsuleButton(hub.text(C("去逛逛活动", "Browse events"))) { hub.go("activity-list") }
            case "revoked":
                CheinCapsuleButton(hub.text(C("重新生成邀请码", "Create a new code"))) { issued = nil; phase = "guardian" }
            default:
                EmptyView()
            }
        }
    }

    // MARK: actions

    private func issue() {
        guard let birth, !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            if let data = L15MinorSource.data {
                switch await data.guardianCreateCode(childName: name.trimmingCharacters(in: .whitespaces), birth: birth, relation: relation) {
                case .loaded(let value): issued = value
                default:
                    hub.say(C("没生成成功，请重试", "Couldn’t create a code. Please try again"), haptic: .error)
                    return
                }
            } else {
                try? await Task.sleep(for: .seconds(AccountMetrics.busy))
                issued = L15MinorSample.code
            }
            phase = "guardian-code"
            hub.pulse(.success)
        }
    }

    private func readCode() {
        guard code.count == 6, !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            if let data = L15MinorSource.data {
                if case .loaded(let value) = await data.childReadCode(code) {
                    invite = value
                } else {
                    error = C("邀请码不对或已过期", "Invalid or expired code")
                    phase = "code-invalid"
                    hub.pulse(.error)
                    return
                }
            } else {
                try? await Task.sleep(for: .seconds(AccountMetrics.busy))
                guard code == L15MinorSample.code else {
                    error = C("邀请码不对或已过期", "Invalid or expired code")
                    phase = "code-invalid"
                    hub.pulse(.error)
                    return
                }
            }
            phase = "child-confirm"
            hub.pulse(.selection)
        }
    }

    private func confirmChild() {
        guard let invite, !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            if let data = L15MinorSource.data {
                guard await data.childConfirm(code: invite.code) else {
                    hub.say(C("没确认成功，请重试", "Couldn’t confirm. Please try again"), haptic: .error)
                    return
                }
                await loadRecord()
            } else {
                try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            }
            phase = "child-active"
            hub.pulse(.success)
        }
    }

    private func revoke() {
        guard let current = record else { return }
        Task {
            if let data = L15MinorSource.data {
                guard await data.guardianRevoke(id: current.id) else {
                    hub.say(C("没撤销成功，请重试", "Couldn’t revoke. Please try again"), haptic: .error)
                    return
                }
            }
            var next = current
            next.revokedAt = hub.text(C("刚刚", "Just now"))
            record = next
            phase = "revoked"
            hub.pulse(.warning)
        }
    }

    private func loadRecord() async {
        guard let data = L15MinorSource.data, data.isSignedIn else { return }
        guard ["guardian-active", "child-active", "revoked", "loading"].contains(phase) else { return }
        if case .loaded(let list) = await data.guardianRecords() {
            record = list.first { $0.revokedAt == nil } ?? list.first
        } else {
            record = nil
        }
        if phase == "loading" { phase = record == nil ? "guardian" : "guardian-active" }
    }
}

extension CheinSource {
    var isAvailable: Bool {
        if case .unavailable = self { return false }
        return true
    }
}
