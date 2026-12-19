import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

// v4 owner review 12-19 (`CheinFeature.v4Review1219`, Debug only): 确认年龄 (age-gate), 未成年模式 (minor-mode),
// 监护授权 (guardian-auth). Layout, states and words follow proto/pages/member/zz-1219c-minor.js 1:1.
// Pop-ups: A alerts (撤销监护授权？ / 不是你的监护人？) via the deck's system alert, B menus (发给监护人 / 发给孩子).

// MARK: - Shared pieces

private enum MinorCopy {
    static let dob = C("出生日期", "Date of birth")
    static let notNow = C("暂不填写", "Not now")
    static let browse = C("先逛逛", "Browse for now")
    static let ruleNote = C(
        "下单付款不需要监护授权；报名时才用到授权的姓名和手机号。夜间等平台规则由服务端检查，不符合时只提示一句。",
        "Checkout needs no guardian authorisation; the authorised name and phone are only used for sign-up. Night-time and other platform rules are checked by the server, with a one-line notice when they apply."
    )
    static let sample = C("Debug 审阅示例数据，Release 不显示此页", "Debug review sample. This page is hidden in Release")
    static let unavailable = C("未成年模式暂未开放", "Minor mode isn't available yet")

    static func years(_ n: Int) -> CheinCopy { C("\(n) 周岁", "\(n) years old") }

    static func ageLine(_ birth: DateComponents) -> CheinCopy {
        guard let age = L15MinorAge.years(birth) else { return C("请选择出生日期", "Choose a date of birth") }
        return age >= 18
            ? C("\(age) 周岁 · 已满 18 周岁", "\(age) years old · 18 or over")
            : C("\(age) 周岁 · 未满 18 周岁", "\(age) years old · under 18")
    }
}

private struct MinorCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s - 2) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }
}

private struct MinorCardTitle: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var systemImage: String?
    var pill: MinorPill?

    var body: some View {
        HStack(spacing: AccountMetrics.tight - 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityHidden(true)
            }
            Text(hub.text(title))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let pill { pill }
        }
    }
}

private struct MinorPill: View {
    enum Tone { case active, wait, off }
    @EnvironmentObject private var hub: AccountHub
    let text: CheinCopy
    var tone: Tone = .active

    private var color: Color {
        switch tone {
        case .active: CheinColor.success
        case .wait: CheinColor.warning
        case .off: CheinColor.textSecondary
        }
    }

    var body: some View {
        Text(hub.text(text))
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, CheinRadius.s - 2)
            .padding(.vertical, 3)
            .background(color.opacity(0.16), in: Capsule())
    }
}

private struct MinorLine: View {
    @EnvironmentObject private var hub: AccountHub
    let label: CheinCopy
    let value: CheinCopy

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: AccountMetrics.tight) {
            Text(hub.text(label))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize()
            Spacer(minLength: AccountMetrics.tight)
            Text(hub.text(value))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.chein(.subhead))
        .accessibilityElement(children: .combine)
    }
}

private struct MinorNote: View {
    @EnvironmentObject private var hub: AccountHub
    let text: CheinCopy

    var body: some View {
        Text(hub.text(text))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MinorPageNote: View {
    let text: CheinCopy

    var body: some View {
        MinorNote(text: text)
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.bottom, CheinRadius.s)
    }
}

/// What the guardian authorises: 姓名 + 手机号 for sign-up; never location, photos, chats or payment.
private struct MinorAuthList: View {
    @EnvironmentObject private var hub: AccountHub

    var body: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.tight - 4) {
            item("checkmark", C("姓名 — 用于报名", "Name — for sign-up"), muted: false)
            item("checkmark", C("手机号 — 用于报名", "Phone number — for sign-up"), muted: false)
            item("xmark", C("不包括位置、照片、聊天记录和付款", "Not included: location, photos, chats or payment"), muted: true)
        }
    }

    private func item(_ glyph: String, _ text: CheinCopy, muted: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: AccountMetrics.tight - 4) {
            Image(systemName: glyph)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(muted ? CheinColor.textTertiary : CheinColor.success)
                .accessibilityHidden(true)
            Text(hub.text(text))
                .font(.chein(.subhead))
                .foregroundStyle(muted ? CheinColor.textSecondary : CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Inline wheel (proto `.mn-wheel`): year / month / day, live age underneath.
private struct MinorBirthWheel: View {
    @EnvironmentObject private var hub: AccountHub
    @Binding var birth: DateComponents

    var body: some View {
        let binding = Binding<Date>(
            get: { L15MinorAge.date(birth) },
            set: { birth = L15MinorAge.components($0) }
        )
        let lower = L15MinorAge.date(DateComponents(year: 1950, month: 1, day: 1))
        DatePicker(hub.text(MinorCopy.dob), selection: binding, in: lower...Date(), displayedComponents: .date)
            #if os(iOS)
            .datePickerStyle(.wheel)
            #endif
            .labelsHidden()
            .environment(\.locale, Locale(identifier: hub.lang == .en ? "en_US" : "zh_CN"))
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .onChange(of: birth) { _, _ in hub.pulse(.selection) }
    }
}

private struct MinorAgeLine: View {
    @EnvironmentObject private var hub: AccountHub
    let text: CheinCopy
    let minor: Bool

    var body: some View {
        Text(hub.text(text))
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(minor ? CheinColor.warning : CheinColor.textSecondary)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side - 2)
            .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Pinned dock under the scroll view (proto `.dock-legal`): white primary, then secondary / plain buttons.
private struct MinorDock<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: AccountMetrics.tight - 2) {
            content()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, AccountMetrics.tight)
        .padding(.bottom, AccountMetrics.tight)
        .background(CheinColor.ground.opacity(0.94))
    }
}

private struct MinorPlainButton: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var destructive = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(hub.text(title))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(destructive ? CheinColor.destructive : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(LanePressStyle())
    }
}

private struct MinorBusyButton: View {
    var body: some View {
        AccountSpinner(color: CheinColor.primaryText, size: CheinRadius.m + 2)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.primaryFill, in: Capsule())
            .accessibilityLabel(Text("…"))
    }
}

private struct MinorSampleFoot: View {
    var live: Bool

    var body: some View {
        if !live {
            MinorPageNote(text: MinorCopy.sample)
                .padding(.top, CheinSpace.side)
        }
    }
}

@MainActor private func minorCopy(_ text: String, hub: AccountHub) {
    #if canImport(UIKit)
    UIPasteboard.general.string = text
    #elseif canImport(AppKit)
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
    #endif
    hub.say(C("已复制", "Copied"))
}

@MainActor private func minorHome(_ rootTab: (@MainActor @Sendable (String, String?, CheinCopy?) -> Void)?, hub: AccountHub, tab: String) {
    if let rootTab { rootTab(tab, nil, nil) } else { hub.back() }
}

// MARK: - 确认年龄 (age-gate)

struct AgeGateScreen: View {
    @Environment(\.cheinRootTab) private var rootTab
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    let state: String
    @State private var phase: String
    @State private var birth = L15MinorSample.me
    @State private var liveNote: CheinCopy?

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var isLive: Bool { L15MinorSource.data != nil }
    private var age: Int? { L15MinorAge.years(birth) }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                AccountLargeTitle(
                    title: C("确认你的年龄", "Confirm your age"),
                    subtitle: C("城瘾按出生日期计算年龄，用来决定报名时是否需要监护人授权。", "CHEIN works out your age from your date of birth. It decides whether sign-up needs a guardian’s authorisation.")
                )
                content
                MinorSampleFoot(live: isLive)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        }
        .task { await loadLive() }
        .modifier(LaneChrome())
        .environmentObject(deck)
        .animation(CheinMotion.push, value: phase)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case "adult":
            MinorCard {
                MinorCardTitle(title: C("已满 18 周岁", "18 or over"), systemImage: "checkmark.circle")
                MinorLine(label: MinorCopy.dob, value: L15MinorAge.format((age ?? 0) >= 18 ? birth : L15MinorSample.adultMe))
                MinorNote(text: C("可以直接报名、下单和组队。", "You can sign up, check out and join teams directly."))
            }
        case "minor":
            let shown = (age ?? 18) < 18 ? birth : L15MinorSample.me
            MinorCard {
                MinorCardTitle(title: C("未满 18 周岁", "Under 18"), systemImage: "info.circle")
                MinorLine(label: C("按出生日期", "From date of birth"), value: MinorCopy.years(L15MinorAge.years(shown) ?? 0))
                MinorNote(text: C("你可以继续浏览、收藏和下单。报名活动前，需要监护人授权一次。", "You can keep browsing, saving and checking out. Before signing up for an event, a guardian needs to authorise once."))
            }
            AccountSectionTitle(title: C("监护人会授权", "What the guardian authorises"))
            MinorCard { MinorAuthList() }
            AccountSectionTitle(title: C("怎么授权", "How it works"))
            AccountGroup(rise: 1) {
                AccountRow(title: C("1 · 监护人生成邀请码", "1 · Guardian creates an invite code"), subtitle: C("在监护人自己的城瘾：设置 → 未成年模式 → 我是监护人", "In the guardian’s own CHEIN: Settings → Minor mode → I’m a guardian"), systemImage: "person.2", showsChevron: false, action: {})
                AccountRow(title: C("2 · 你输入邀请码并确认", "2 · You enter the code and confirm"), subtitle: C("确认时能看到授权了哪些信息", "You see exactly what is authorised"), systemImage: "qrcode", showsChevron: false, action: {})
                AccountRow(title: C("3 · 双方都能看到授权记录", "3 · Both of you see the record"), subtitle: C("监护人可以随时撤销", "The guardian can revoke it any time"), systemImage: "checkmark.circle", showsChevron: false, action: {})
            }
            .allowsHitTesting(false)
            .padding(.bottom, CheinRadius.s)
            MinorPageNote(text: MinorCopy.ruleNote)
        case "unknown":
            MinorCard {
                MinorCardTitle(title: C("还没确认年龄", "Age not confirmed"), systemImage: "exclamationmark.triangle")
                MinorNote(text: C("没有出生日期时，不按成年人处理：可以浏览和下单，报名前需要先填出生日期；未满 18 周岁还要监护人授权。", "Without a date of birth you are not treated as an adult: you can browse and check out, but need to add your date of birth before signing up — and a guardian’s authorisation if you are under 18."))
            }
            MinorPageNote(text: MinorCopy.ruleNote)
        default:
            if phase == "error" {
                AccountBanner(tone: .failure, text: C("没保存成功，请重试", "Couldn’t save. Please try again"), glyph: "wifi.slash")
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
            }
            AccountSectionTitle(title: MinorCopy.dob)
            MinorBirthWheel(birth: $birth)
            MinorAgeLine(text: MinorCopy.ageLine(birth), minor: (age ?? 0) < 18)
            MinorPageNote(text: C("只用来计算年龄，不展示给其他人。填错可以在 设置 → 未成年模式 里改。", "Only used to work out your age, never shown to others. Change it in Settings → Minor mode."))
            if let liveNote { MinorPageNote(text: liveNote) }
        }
    }

    @ViewBuilder private var dock: some View {
        MinorDock {
            switch phase {
            case "adult":
                CheinButton(hub.text(C("完成", "Done"))) { minorHome(rootTab, hub: hub, tab: "me") }
                MinorPlainButton(title: C("改出生日期", "Change date of birth")) { phase = "normal" }
            case "minor":
                CheinButton(hub.text(C("我已拿到邀请码", "I have an invite code"))) { hub.go("guardian-auth", state: "child-enter") }
                CheinButton(hub.text(C("请监护人授权", "Ask a guardian")), kind: .secondary, haptic: .light, action: askGuardian)
                MinorPlainButton(title: MinorCopy.browse) { minorHome(rootTab, hub: hub, tab: "home") }
            case "unknown":
                CheinButton(hub.text(C("填写出生日期", "Add date of birth"))) { phase = "normal" }
                MinorPlainButton(title: MinorCopy.browse) { minorHome(rootTab, hub: hub, tab: "home") }
            case "submitting":
                MinorBusyButton()
                MinorPlainButton(title: MinorCopy.notNow) {}
                    .disabled(true)
            default:
                CheinButton(hub.text(C("确认", "Confirm")), enabled: age != nil, action: confirm)
                MinorPlainButton(title: MinorCopy.notNow) { phase = "unknown" }
            }
        }
    }

    private func loadLive() async {
        guard let live = L15MinorSource.data, state == "normal" else { return }
        if case .loaded(let status) = await live.minorStatus() {
            if let known = status.birthDate { birth = known }
            switch status.ageBand {
            case .adult: phase = "adult"
            case .under8, .age8to15, .age16to17: phase = "minor"
            case .unknown: phase = "normal"
            }
        }
    }

    private func confirm() {
        // No endpoint writes ums_member.birthday yet (handoff/NATIVE-V4-ME.md): a live build never fakes a save.
        if isLive {
            liveNote = C("出生日期暂时不能在 App 里保存，请稍后再试", "Your date of birth can’t be saved in the app yet. Try again later")
            hub.pulse(.warning)
            return
        }
        let next = (age ?? 0) >= 18 ? "adult" : "minor"
        phase = "submitting"
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard phase == "submitting" else { return }
            hub.pulse(.success)
            phase = next
        }
    }

    private func askGuardian() {
        let text = hub.text(C("请在你的城瘾里打开：设置 → 未成年模式 → 我是监护人，为我生成邀请码。", "In your CHEIN, open Settings → Minor mode → I’m a guardian and create an invite code for me."))
        deck.menu(C("发给监护人", "Send to your guardian"), [
            LaneItem(title: C("发给微信好友", "Send to a WeChat friend")) {
                minorCopy(text, hub: hub)
                hub.say(C("说明已复制，去微信发给监护人", "Instructions copied. Send them on WeChat"))
            },
            LaneItem(title: C("复制说明", "Copy instructions")) { minorCopy(text, hub: hub) }
        ])
    }
}

// MARK: - 未成年模式 (minor-mode)

struct MinorModeScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    let state: String
    @State private var phase: String
    @State private var childCount = 1
    @State private var off = false

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var isLive: Bool { L15MinorSource.data != nil }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                AccountLargeTitle(title: C("未成年模式", "Minor mode"))
                if case .unavailable = L15MinorSource.source {
                    AccountStatus(systemImage: "person.2", title: MinorCopy.unavailable)
                } else if off {
                    AccountStatus(systemImage: "person.2", title: MinorCopy.unavailable)
                } else if phase == "loading" {
                    AccountSkeleton(rows: 4)
                } else {
                    content
                }
                MinorSampleFoot(live: isLive)
            }
        }
        .task { await loadLive() }
        .modifier(LaneChrome())
        .environmentObject(deck)
        .animation(CheinMotion.push, value: phase)
    }

    @ViewBuilder private var content: some View {
        AccountSectionTitle(title: C("我", "Me"))
        switch phase {
        case "minor":
            MinorCard {
                MinorCardTitle(title: C("授权中", "Authorised"), pill: MinorPill(text: C("生效", "Active")))
                MinorLine(label: C("你的年龄", "Your age"), value: MinorCopy.years(L15MinorAge.years(L15MinorSample.child) ?? 0))
                MinorLine(label: C("监护人", "Guardian"), value: L15MinorSample.guardianMasked)
                CheinButton(hub.text(C("查看授权记录", "See the record")), kind: .secondary, haptic: .light) { hub.go("guardian-auth", state: "child-active") }
            }
        case "minor-none":
            MinorCard {
                MinorCardTitle(title: C("未满 18 周岁 · 还没有授权", "Under 18 · not authorised yet"), pill: MinorPill(text: C("报名前需要", "Needed to sign up"), tone: .wait))
                MinorNote(text: C("请监护人生成邀请码，你输入后确认即可。", "Ask a guardian to create an invite code, then enter and confirm it."))
                CheinButton(hub.text(C("输入邀请码", "Enter invite code")), kind: .secondary, haptic: .light) { hub.go("guardian-auth", state: "child-enter") }
            }
        case "unknown":
            MinorCard {
                MinorCardTitle(title: C("还没确认年龄", "Age not confirmed"), pill: MinorPill(text: C("不按成年人处理", "Not treated as adult"), tone: .off))
                CheinButton(hub.text(C("填写出生日期", "Add date of birth")), kind: .secondary, haptic: .light) { hub.go("age-gate") }
            }
        default:
            MinorCard {
                MinorCardTitle(title: C("已满 18 周岁", "18 or over"), pill: MinorPill(text: C("未开启", "Off"), tone: .off))
                MinorNote(text: C("你不需要未成年模式。如果你是监护人，可以在下面为孩子授权。", "You don’t need minor mode. If you are a guardian, authorise your child below."))
                Button { hub.go("age-gate") } label: {
                    Text(hub.text(C("改出生日期", "Change date of birth")))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
        AccountSectionTitle(title: C("监护人", "Guardian"))
        AccountGroup(rise: 1) {
            AccountRow(title: C("我是监护人", "I’m a guardian"), subtitle: C("为孩子生成邀请码、查看和撤销授权", "Create a code for your child, see or revoke the authorisation"), systemImage: "person.2") {
                hub.go("guardian-auth", state: "guardian")
            }
            AccountRow(title: C("我授权的孩子", "Children I authorised"), value: C("\(childCount)", "\(childCount)"), systemImage: "checkmark.circle") {
                hub.go("guardian-auth", state: childCount > 0 ? "guardian-active" : "guardian")
            }
        }
        AccountSectionTitle(title: C("规则", "Rules"))
        MinorCard {
            VStack(alignment: .leading, spacing: AccountMetrics.tight - 4) {
                rule(C("年龄按出生日期计算；没有出生日期时不按成年人处理。", "Age comes from the date of birth; without one you are not treated as an adult."))
                rule(C("未满 18 周岁报名活动，需要监护人授权一次（姓名 + 手机号，用于报名）。", "Under 18, signing up needs a guardian’s authorisation once (name + phone, for sign-up)."))
                rule(C("下单付款不需要监护授权。", "Checkout needs no guardian authorisation."))
                rule(C("年满 18 周岁当天，授权自动结束。", "The authorisation ends on the 18th birthday."))
            }
        }
    }

    private func rule(_ text: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: AccountMetrics.tight - 4) {
            Image(systemName: "checkmark")
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.success)
                .accessibilityHidden(true)
            Text(hub.text(text))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func loadLive() async {
        guard let live = L15MinorSource.data else { return }
        phase = "loading"
        let status = await live.minorStatus()
        let list = await live.guardianList()
        let records: [L15GuardianRecord] = {
            if case .loaded(let rows) = list { return rows }
            return []
        }()
        childCount = records.filter { $0.role == .guardian && $0.status == .active }.count
        switch status {
        case .loaded(let value):
            switch value.ageBand {
            case .adult: phase = "normal"
            case .unknown: phase = "unknown"
            case .under8, .age8to15, .age16to17:
                phase = records.contains { $0.role == .ward && $0.status == .active } ? "minor" : "minor-none"
            }
        case .off:
            off = true
        case .signedOut:
            hub.go("login")
        case .failed:
            phase = "normal"
            hub.say(C("加载失败，请稍后重试", "Couldn’t load. Try again later"), haptic: .warning)
        }
    }
}

// MARK: - 监护授权 (guardian-auth)

struct GuardianAuthScreen: View {
    @Environment(\.cheinRootTab) private var rootTab
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    let state: String
    @State private var phase: String
    @State private var childName = ""
    @State private var childBirth = L15MinorSample.child
    @State private var relation = "PARENT"
    @State private var code = ""
    @State private var issued: L15GuardianInvite?
    @State private var record: L15GuardianRecord?
    @State private var busy = false
    @State private var failure: CheinCopy?

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var isLive: Bool { L15MinorSource.data != nil }
    private var childAge: Int? { L15MinorAge.years(childBirth) }
    private var childIsMinor: Bool { (childAge ?? 18) < 18 }
    private var shownName: CheinCopy {
        let typed = childName.trimmingCharacters(in: .whitespacesAndNewlines)
        return typed.isEmpty ? L15MinorSample.childName : C(typed, typed)
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                header
                if case .unavailable = L15MinorSource.source {
                    AccountStatus(systemImage: "person.2", title: MinorCopy.unavailable)
                } else {
                    content
                }
                if let failure {
                    AccountBanner(tone: .failure, text: failure)
                        .padding(.horizontal, CheinSpace.side)
                }
                MinorSampleFoot(live: isLive)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        }
        .onAppear {
            if childName.isEmpty { childName = hub.text(L15MinorSample.childName) }
            if phase == "code-invalid" { code = L15MinorSample.badCode }
        }
        .modifier(LaneChrome())
        .environmentObject(deck)
        .animation(CheinMotion.push, value: phase)
    }

    @ViewBuilder private var header: some View {
        switch phase {
        case "guardian":
            AccountLargeTitle(title: C("为孩子授权", "Authorise your child"), subtitle: C("生成一个邀请码，孩子在自己的城瘾里输入并确认后生效。", "Create an invite code. It takes effect once your child enters and confirms it in their own CHEIN."))
        case "guardian-code":
            AccountLargeTitle(title: C("邀请码", "Invite code"), subtitle: C("把邀请码发给孩子，在孩子的城瘾：未成年模式 → 输入邀请码。", "Send the code to your child. On their CHEIN: Minor mode → Enter invite code."))
        case "guardian-active", "child-active":
            AccountLargeTitle(title: C("授权记录", "Authorisation record"))
        case "child-enter", "code-invalid":
            AccountLargeTitle(title: C("输入邀请码", "Enter invite code"), subtitle: C("监护人在自己的城瘾里生成邀请码后发给你。", "Your guardian creates the code in their own CHEIN and sends it to you."))
        case "child-confirm":
            AccountLargeTitle(title: C("确认监护授权", "Confirm the authorisation"), subtitle: C("确认后，这位监护人为你报名活动授权。", "Once you confirm, this guardian authorises your event sign-ups."))
        case "revoked":
            AccountLargeTitle(title: C("授权已撤销", "Authorisation revoked"))
        default:
            AccountLargeTitle(title: C("监护授权", "Guardian authorisation"))
        }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case "loading":
            AccountSkeleton(rows: 4)
        case "signed-out":
            AccountStatus(
                systemImage: "person",
                title: C("登录后查看", "Sign in to view"),
                detail: C("登录后生成或输入邀请码", "Sign in to create or enter an invite code"),
                actionTitle: C("登录", "Sign in")
            ) { hub.go("login") }
        case "guardian":
            guardianForm
        case "guardian-code":
            MinorCard {
                Text(issued?.code ?? L15MinorSample.code)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .tracking(8)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity)
                    .textSelection(.enabled)
                    .accessibilityLabel(Text(hub.text(C("邀请码", "Invite code")) + " " + (issued?.code ?? L15MinorSample.code)))
                Text(hub.text(expiryLine))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
                MinorLine(label: C("孩子", "Child"), value: C("\(shownName.zh) · \(L15MinorAge.format(childBirth).zh)", "\(shownName.en) · \(L15MinorAge.format(childBirth).en)"))
                HStack {
                    Text(hub.text(C("状态", "Status")))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer()
                    MinorPill(text: C("等待孩子确认", "Waiting for your child"), tone: .wait)
                }
            }
            AccountGroup(rise: 1) {
                AccountRow(title: C("发给孩子", "Send to your child"), systemImage: "square.and.arrow.up", action: sendCode)
                AccountRow(title: C("重新生成", "Create a new code"), subtitle: C("旧的邀请码会失效", "The old code stops working"), systemImage: "clock.arrow.circlepath", action: regenerate)
                if !isLive {
                    AccountRow(title: C("孩子已确认（演示）", "Child confirmed (demo)"), systemImage: "checkmark.circle") { phase = "guardian-active" }
                }
            }
        case "guardian-active":
            recordCards(guardianSide: true)
        case "child-enter", "code-invalid":
            codeField
        case "child-confirm":
            MinorCard {
                if isLive {
                    MinorLine(label: C("邀请码", "Invite code"), value: C(code, code))
                } else {
                    MinorLine(label: C("监护人", "Guardian"), value: L15MinorSample.guardianMasked)
                    MinorLine(label: C("监护人手机", "Guardian phone"), value: C(L15MinorSample.guardianPhone, L15MinorSample.guardianPhone))
                    MinorLine(label: C("你的出生日期", "Your date of birth"), value: C("\(L15MinorAge.format(L15MinorSample.child).zh) · \(L15MinorAge.years(L15MinorSample.child) ?? 0) 周岁", "\(L15MinorAge.format(L15MinorSample.child).en) · \(L15MinorAge.years(L15MinorSample.child) ?? 0)"))
                }
            }
            AccountSectionTitle(title: C("授权了这些", "This is authorised"))
            MinorCard { MinorAuthList() }
            MinorPageNote(text: MinorCopy.ruleNote)
        case "child-active":
            recordCards(guardianSide: false)
            MinorPageNote(text: C("授权由监护人管理，监护人可以随时撤销；年满 18 周岁当天自动结束。", "Your guardian manages this and can revoke it at any time. It ends automatically on your 18th birthday."))
        default:
            // revoked
            MinorCard {
                MinorCardTitle(title: C("监护授权", "Guardian authorisation"), pill: MinorPill(text: C("已撤销", "Revoked"), tone: .off))
                MinorLine(label: C("未成年人", "Minor"), value: shownName)
                MinorLine(label: C("撤销时间", "Revoked"), value: L15MinorSample.revokedAt)
                MinorNote(text: C("孩子再报名活动需要重新授权；已报名的活动和订单不受影响。", "Your child needs a new authorisation to sign up. Existing sign-ups and orders are not affected."))
            }
        }
    }

    private var expiryLine: CheinCopy {
        if let until = issued?.expiresAt {
            return C("有效期至 \(until) · 只能用一次", "Valid until \(until) · single use")
        }
        return C("24 小时内有效 · 只能用一次", "Valid 24 hours · single use")
    }

    @ViewBuilder private var guardianForm: some View {
        AccountField(title: C("孩子的称呼", "Child’s name"), text: $childName, hint: C("只在你和孩子的授权记录里显示", "Only shown on your and your child’s record"), limit: 12)
            .padding(.horizontal, CheinSpace.side)
        AccountSectionTitle(title: C("孩子的出生日期（必填）", "Child’s date of birth (required)"))
        MinorBirthWheel(birth: $childBirth)
        MinorAgeLine(
            text: childIsMinor ? MinorCopy.ageLine(childBirth) : C("\(childAge ?? 0) 周岁 · 已满 18 周岁，不需要监护授权", "\(childAge ?? 0) · 18 or over, no authorisation needed"),
            minor: childIsMinor
        )
        AccountSectionTitle(title: C("你和孩子的关系", "Your relationship"))
        HStack(spacing: AccountMetrics.tight - 4) {
            chip(C("父母", "Parent"), value: "PARENT")
            chip(C("其他监护人", "Other guardian"), value: "GUARDIAN")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side - 2)
        AccountSectionTitle(title: C("孩子确认后，你授权", "Once confirmed, you authorise"))
        MinorCard { MinorAuthList() }
        MinorPageNote(text: MinorCopy.ruleNote)
    }

    private func chip(_ title: CheinCopy, value: String) -> some View {
        let on = relation == value
        return Button {
            relation = value
            hub.pulse(.selection)
        } label: {
            Text(hub.text(title))
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side - 2)
                .frame(minHeight: CheinHit.minimum)
                .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(LanePressStyle())
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    @ViewBuilder private var codeField: some View {
        let bad = phase == "code-invalid"
        AccountField(
            title: C("邀请码", "Invite code"),
            text: Binding(
                get: { code },
                set: { typed in
                    let kept = typed.uppercased().filter { ch in ch.isASCII && (ch.isLetter || ch.isNumber) }
                    code = String(kept.prefix(12))
                }
            ),
            hint: bad ? C("邀请码无效或已过期，请让监护人重新生成", "This code is invalid or expired. Ask your guardian for a new one") : C("24 小时内有效", "Valid for 24 hours"),
            error: bad
        )
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder private func recordCards(guardianSide: Bool) -> some View {
        MinorCard {
            MinorCardTitle(title: C("监护授权", "Guardian authorisation"), pill: MinorPill(text: C("授权中", "Active")))
            if let record {
                MinorLine(label: C("关系", "Relationship"), value: record.relation == "PARENT" ? C("父母", "Parent") : C("其他监护人", "Other guardian"))
                if let other = record.counterpart {
                    MinorLine(label: guardianSide ? C("未成年人", "Minor") : C("监护人", "Guardian"), value: C(other, other))
                }
                if let from = record.validFrom { MinorLine(label: C("生效时间", "Since"), value: C(from, from)) }
                if let until = record.validUntil { MinorLine(label: C("自动结束", "Ends"), value: C(until, until)) }
            } else {
                MinorLine(label: C("未成年人", "Minor"), value: C("\(shownName.zh) · \(L15MinorAge.years(childBirth) ?? 0) 周岁", "\(shownName.en) · \(L15MinorAge.years(childBirth) ?? 0) years old"))
                MinorLine(label: MinorCopy.dob, value: L15MinorAge.format(childBirth))
                MinorLine(label: C("监护人", "Guardian"), value: guardianSide ? C("你 · 父母", "You · parent") : C("\(L15MinorSample.guardianMasked.zh) · \(L15MinorSample.guardianPhone)", "\(L15MinorSample.guardianMasked.en) · \(L15MinorSample.guardianPhone)"))
                MinorLine(label: C("生效时间", "Since"), value: L15MinorSample.since)
                let end = L15MinorAge.format(L15MinorAge.eighteenth(childBirth))
                MinorLine(label: C("自动结束", "Ends"), value: C("\(end.zh)（年满 18 周岁）", "\(end.en) (18th birthday)"))
            }
        }
        AccountSectionTitle(title: C("授权内容", "What is authorised"))
        MinorCard { MinorAuthList() }
        MinorPageNote(text: MinorCopy.ruleNote)
    }

    @ViewBuilder private var dock: some View {
        switch phase {
        case "guardian":
            MinorDock {
                if busy { MinorBusyButton() } else {
                    CheinButton(
                        hub.text(C("生成邀请码", "Create invite code")),
                        enabled: childIsMinor,
                        disabledReason: hub.text(C("已满 18 周岁，不需要监护授权", "18 or over, no authorisation needed")),
                        action: createInvite
                    )
                }
            }
        case "guardian-active":
            MinorDock {
                MinorPlainButton(title: C("撤销授权", "Revoke"), destructive: true, action: askRevoke)
            }
        case "child-enter", "code-invalid":
            MinorDock {
                if busy { MinorBusyButton() } else {
                    CheinButton(hub.text(C("下一步", "Next")), enabled: code.count >= 6) {
                        failure = nil
                        phase = "child-confirm"
                    }
                }
                if !isLive {
                    MinorPlainButton(title: C("（演示）邀请码不对", "(Demo) wrong code")) {
                        code = L15MinorSample.badCode
                        phase = "code-invalid"
                    }
                }
            }
        case "child-confirm":
            MinorDock {
                if busy { MinorBusyButton() } else {
                    CheinButton(hub.text(C("确认授权", "Confirm")), action: accept)
                }
                MinorPlainButton(title: C("不是我的监护人", "Not my guardian"), action: askNotMine)
            }
        case "child-active":
            MinorDock {
                CheinButton(hub.text(C("去逛逛活动", "Browse events"))) { minorHome(rootTab, hub: hub, tab: "home") }
            }
        case "revoked":
            MinorDock {
                CheinButton(hub.text(C("重新生成邀请码", "Create a new code"))) {
                    issued = nil
                    phase = "guardian"
                }
            }
        default:
            EmptyView()
        }
    }

    // MARK: Actions

    private func createInvite() {
        guard childIsMinor, !busy else { return }
        busy = true
        failure = nil
        Task { @MainActor in
            defer { busy = false }
            guard let live = L15MinorSource.data else {
                try? await Task.sleep(for: .seconds(AccountMetrics.busy))
                hub.pulse(.success)
                phase = "guardian-code"
                return
            }
            // The server binds the child when they accept; name and birth date stay on this screen (not sent).
            switch await live.guardianInvite(relation: relation, requestID: UUID().uuidString) {
            case .done(let invite):
                issued = invite
                hub.pulse(.success)
                phase = "guardian-code"
            case .signedOut:
                phase = "signed-out"
            case .refused(let message, _):
                failure = C(message, message)
                hub.pulse(.warning)
            case .unknown:
                failure = C("结果未确认，确认前请勿重复提交", "Result not confirmed. Don’t submit again before confirming")
                hub.pulse(.warning)
            }
        }
    }

    private func regenerate() {
        guard isLive else {
            hub.say(C("已重新生成", "New code created"))
            return
        }
        phase = "guardian"
        createInvite()
    }

    private func sendCode() {
        let value = issued?.code ?? L15MinorSample.code
        let text = hub.text(C("城瘾监护授权邀请码：\(value)（打开城瘾：设置 → 未成年模式 → 输入邀请码）", "CHEIN guardian invite code: \(value) (open CHEIN: Settings → Minor mode → Enter invite code)"))
        deck.menu(C("发给孩子", "Send to your child"), [
            LaneItem(title: C("发给微信好友", "Send to a WeChat friend")) {
                minorCopy(text, hub: hub)
                hub.say(C("邀请码已复制，去微信发给孩子", "Code copied. Send it on WeChat"))
            },
            LaneItem(title: C("复制邀请码", "Copy code")) { minorCopy(value, hub: hub) }
        ])
    }

    private func askRevoke() {
        deck.dialog(
            C("撤销监护授权？", "Revoke the authorisation?"),
            message: C("撤销后孩子报名活动需要重新授权；已报名的活动和订单不受影响。", "Your child will need a new authorisation to sign up. Existing sign-ups and orders are not affected."),
            confirm: C("撤销", "Revoke"),
            destructive: true
        ) {
            revoke()
        }
    }

    private func revoke() {
        Task { @MainActor in
            guard let live = L15MinorSource.data, let id = record?.id else {
                hub.pulse(.success)
                phase = "revoked"
                return
            }
            switch await live.guardianRevoke(id: id) {
            case .done:
                hub.pulse(.success)
                phase = "revoked"
            case .signedOut:
                phase = "signed-out"
            case .refused(let message, _):
                failure = C(message, message)
                hub.pulse(.warning)
            case .unknown:
                failure = C("撤销结果未确认，请稍后刷新", "Revoke not confirmed. Refresh later")
                hub.pulse(.warning)
            }
        }
    }

    private func askNotMine() {
        deck.dialog(
            C("不是你的监护人？", "Not your guardian?"),
            message: C("这个邀请码不会生效。请让你的监护人重新生成。", "This code won’t be used. Ask your guardian for a new one."),
            confirm: C("不确认", "Don’t confirm"),
            destructive: true
        ) {
            code = ""
            phase = "child-enter"
        }
    }

    private func accept() {
        guard !busy else { return }
        busy = true
        failure = nil
        Task { @MainActor in
            defer { busy = false }
            guard let live = L15MinorSource.data else {
                try? await Task.sleep(for: .seconds(AccountMetrics.busy))
                hub.pulse(.success)
                phase = "child-active"
                return
            }
            switch await live.guardianAccept(code: code) {
            case .done(let row):
                record = row
                hub.pulse(.success)
                phase = "child-active"
            case .signedOut:
                phase = "signed-out"
            case .refused(let message, let errorCode):
                if errorCode == "INVITE_INVALID" {
                    phase = "code-invalid"
                } else {
                    failure = C(message, message)
                }
                hub.pulse(.warning)
            case .unknown:
                failure = C("结果未确认，确认前请勿重复提交", "Result not confirmed. Don’t submit again before confirming")
                hub.pulse(.warning)
            }
        }
    }
}
