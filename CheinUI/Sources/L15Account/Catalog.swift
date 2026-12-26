import CheinRoute
import CheinDesign
import SwiftUI

public enum L15Account {
    /// Titles and states are the prototype registrations in proto/pages/member.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "profile-edit", title: "个人资料", states: ["normal", "editing", "empty", "loading", "error", "submitting", "success", "failed", "signed-out", "offline", "refreshing", "save-taken", "avatar-rejected", "nick-checking", "nick-error", "f-empty", "f-focused", "f-filled", "f-error", "f-loading", "live"] + ProfilePhoneLink.sampleStates),
        CheinPageSpec(id: "crop", title: "裁剪", states: ["normal", "missing-param", "loading", "error", "submitting", "failed", "queue"]),
        CheinPageSpec(id: "user-profile", title: "个人主页", states: ["normal", "self", "empty", "loading", "error", "missing-param", "blocked", "live-member"]),
        CheinPageSpec(id: "follow-list", title: "关注与粉丝", states: ["normal", "loading", "empty", "error", "signed-out"]),
        CheinPageSpec(id: "address-list", title: "参与人信息", states: ["normal", "loading", "empty", "error", "signed-out", "refreshing", "delete-failed", "live"]),
        CheinPageSpec(id: "address-edit", title: "参与人信息", states: ["normal", "edit", "invalid", "loading", "error", "submitting", "success", "failed", "missing-param", "signed-out", "offline", "bound-phone", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]),
        CheinPageSpec(id: "settings", title: "设置", states: ["normal", "widget-howto", "signed-out", "no-permission", "club", "offline", "logout-failed", "club-load-error", "privacy-error", "gov-loading", "gov-error", "gov-empty", "gov-signed-out", "en-ax5", "live"] + LoginPasswordSample.settingsStates),
        CheinPageSpec(id: "login-password", title: "登录密码", states: ["normal"] + LoginPasswordSample.pageStates),
        CheinPageSpec(id: "about", title: "关于", states: ["normal", "update"]),
        CheinPageSpec(id: "marketing", title: "营销消息与优惠券", states: ["normal", "loading", "empty", "error", "failed", "signed-out"]),
        CheinPageSpec(id: "privacy", title: "隐私保护", states: ["normal", "pending", "submitting", "error", "media-empty", "signed-out", "agree-error", "home-city-error", "presence-error", "roam-error", "media-error", "media-denied", "live"]),
        CheinPageSpec(id: "consent-record", title: "同意记录", states: ["normal", "loading", "loading-more", "end", "empty", "error", "signed-out"]),
        CheinPageSpec(id: "legal", title: "用户服务协议", states: ["normal", "deregister", "loading", "error"]),
        CheinPageSpec(id: "deregister", title: "账号注销", states: ["normal", "wechat", "submitting", "pending", "cooling-ended", "blocked", "loading", "error", "signed-out", "no-permission", "verify-unavailable", "sms-error", "apply-error", "cancel-error", "unknown"]),
        CheinPageSpec(id: "signed-in-devices", title: "登录的设备", states: ["normal", "loading", "only-this", "error", "signed-out", "rate-limited", "mp-partial", "not-found", "unavailable", "live"]),
        CheinPageSpec(id: "my-data-copy", title: "我的资料副本", states: ["normal", "ready", "loading", "error", "signed-out", "used-up", "expired", "incomplete", "too-large", "download-limit", "request-limit", "wechat", "sms-failed", "lost-answer", "unavailable", "confirm", "code-sent"]),
        // ui-1 st-update D1 (proto member/st-update.js): the 需要更新 cover as a host page. The app shows it from
        // `L15AppUpdateGate`; as a page id it renders only where samples are allowed (CheinHost, previews).
        CheinPageSpec(id: "app-update", title: "需要更新", states: ["normal"]),
        CheinPageSpec(id: "support-requests", title: "客服记录", states: ["normal", "loading", "empty", "error", "signed-out", "off", "missing", "steps"]),
        // proto member/zz-1219c-minor.js + zzzzz-forms-1219g/10-forms.js (f-* form states).
        CheinPageSpec(id: "age-gate", title: "确认年龄", states: ["normal", "adult", "minor", "unknown", "submitting", "error", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]),
        CheinPageSpec(id: "minor-mode", title: "未成年模式", states: ["normal", "minor", "minor-none", "unknown", "loading"]),
        CheinPageSpec(id: "guardian-auth", title: "监护授权", states: ["guardian", "guardian-code", "guardian-active", "child-enter", "code-invalid", "child-confirm", "child-active", "revoked", "loading", "signed-out", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"])
    ]
}

private struct AccountZoomKey: EnvironmentKey {
    static let defaultValue: Namespace.ID? = nil
}

extension EnvironmentValues {
    var accountZoom: Namespace.ID? {
        get { self[AccountZoomKey.self] }
        set { self[AccountZoomKey.self] = newValue }
    }
}

extension L15Route {
    /// Links can request a tab or the signed-in viewer, never a sample member's identity.
    var socialSessionID: String? {
        switch pageID {
        case "follow-list":
            params["tab"] == "1" ? "follow-list-followers" : "follow-list"
        case "user-profile" where state == "self" || params["self"] == "1":
            "user-profile-self"
        default:
            nil
        }
    }
}

public struct L15AccountScreen: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    private let root: L15Route
    @StateObject private var hub: AccountHub
    @Namespace private var zoom

    public init(pageID: String, state: String = "normal", params: [String: String] = [:], lang: CheinLang = .zh) {
        var shown = state
        #if DEBUG
        // Pictures for 27: `<page>@live` is the live page on scripted answers (L15HostLive), drawn as a player sees it.
        if L15HostLive.requested(pageID: pageID, state: state), MainActor.assumeIsolated({ L15HostLive.prepare() }) {
            shown = "normal"
        }
        #endif
        root = L15Route(pageID: pageID, state: shown, params: params)
        _hub = StateObject(wrappedValue: AccountHub(lang: lang))
    }

    public var body: some View {
        let route = hub.stack.last ?? root
        // Live data (L15AccountProfileData) renders follow-list and the own profile natively.
        if L15ALive.data == nil, let sessionPage, let id = route.socialSessionID, let path = CheinSessionPage.path(for: id) {
            sessionPage(path)
                .environment(\.cheinLocalBack, {
                    if hub.stack.isEmpty, let localBack { localBack() }
                    else { hub.back() }
                })
        } else {
            accountStack
        }
    }

    private var accountStack: some View {
        CheinLaneStack(path: $hub.stack) {
            AccountPageBody(route: root)
                .modifier(AccountLanePop())
        } destination: { route in
            AccountPageBody(route: route)
        } chrome: { page in
            page
                .modifier(AccountChromeModifier())
                .environmentObject(hub)
                // A pushed lane page (申诉, 举报) is its own root. Its back must pop this
                // stack, or it exits the whole settings route and lands on 主页.
                .environment(\.cheinLocalBack, {
                    if hub.stack.isEmpty, let localBack { localBack() }
                    else { hub.back() }
                })
                .environment(\.cheinLang, hub.lang)
                .environment(\.accountZoom, zoom)
        }
        .animation(CheinMotion.push, value: hub.stack)
        .preference(key: CheinInnerNavigation.self, value: !hub.stack.isEmpty)
    }
}

/// Review states drawn in English (`settings@en-ax5`): the lane's language switches once, when the page appears.
private struct AccountHostEnglish: ViewModifier {
    @EnvironmentObject private var hub: AccountHub

    func body(content: Content) -> some View {
        content.onAppear { if hub.lang != .en { hub.lang = .en } }
    }
}

private struct AccountLanePop: ViewModifier {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.cheinLanePop) private var lanePop

    func body(content: Content) -> some View {
        content.onAppear { hub.lanePop = lanePop.map { pop in { MainActor.assumeIsolated { pop() } } } }
    }
}

struct AccountPageBody: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang
    let route: L15Route

    var body: some View {
        switch route.pageID {
        case "profile-edit":
            // proto forms-1219g: the f-* kit states (and the older states mapped onto them) draw the 编辑资料 form.
            if let kit = ProfileKitForm.kitState(route.state) {
                ProfileKitForm(state: kit, params: route.params)
            } else {
                ProfileEditScreen(state: route.state)
            }
        case "crop":
            CropScreen(state: route.state, params: route.params)
        case "user-profile":
            if let scripted = L15AMemberHostSource.source(state: route.state) {
                // CheinHost `user-profile@live-member` (DEBUG): the live view of another player, scripted answers.
                UserProfileScreen(state: "loading", params: ["id": "81"], memberSource: scripted)
            } else if L15ALive.data != nil, route.socialSessionID == "user-profile-self" {
                UserProfileScreen(state: "self", params: ["self": "1"])
            } else if L15ALive.data != nil, let member = L15AMember.data {
                // Live: a digits id is that player (`member-profile/<id>` opens this), the viewer's own id or no person
                // is the own profile, anything else (a sample id, a name) names nobody the server knows.
                let tab: [String: String] = route.params.filter { $0.key == "tab" }
                switch L15AMember.subject(params: route.params, viewerID: member.viewerID) {
                case .own:
                    UserProfileScreen(state: "self", params: tab.merging(["self": "1"]) { _, own in own })
                case .member(let id):
                    UserProfileScreen(state: "loading", params: tab.merging(["id": String(id)]) { _, own in own })
                        .id("user-profile-\(id)")
                case .invalid:
                    UserProfileScreen(state: "missing-param", params: [:])
                }
            } else if sessionPage != nil || L15ALive.data != nil {
                UserProfileScreen(state: "missing-param", params: [:])
            } else {
                UserProfileScreen(state: route.state, params: route.params)
            }
        case "follow-list":
            if L15ALive.data != nil {
                FollowListScreen(state: "normal", params: route.params.filter { $0.key == "tab" })
            } else if sessionPage != nil {
                AccountScreen {
                    AccountNav(title: C("关注与粉丝", "Following and followers"))
                    AccountStatus(systemImage: "person.2", title: C("关注与粉丝暂不可用", "Following and followers are unavailable"))
                }
            } else {
                FollowListScreen(state: route.state, params: route.params)
            }
        case "address-list":
            AddressListScreen(state: route.state, params: route.params)
        case "address-edit":
            AddressEditScreen(state: route.state, params: route.params)
        case "settings" where route.state == "en-ax5" && CheinData.samplesAllowed:
            // QA-387 review picture: 设置 in English at the largest accessibility size (CheinHost, previews).
            SettingsScreen(state: "normal")
                .dynamicTypeSize(.accessibility5)
                .modifier(AccountHostEnglish())
        case "settings":
            SettingsScreen(state: route.state)
        case "login-password":
            LoginPasswordScreen(state: route.state)
        case "about":
            AboutScreen(state: route.state)
        case "marketing":
            MarketingScreen(state: route.state)
        case "privacy":
            PrivacyScreen(state: route.state)
        case "consent-record":
            ConsentRecordScreen(state: route.state)
        case "legal":
            LegalScreen(state: route.state, params: route.params)
        case "deregister":
            DeregisterScreen(state: route.state)
        case "signed-in-devices":
            SignedInDevicesScreen(state: route.state)
        case "my-data-copy":
            MyDataCopyScreen(state: route.state)
        case "support-requests":
            SupportRequestsScreen(state: route.state, params: route.params)
        case "app-update" where CheinData.samplesAllowed:
            L15AppUpdateCover(lang: lang) {}
        case "app-update":
            ExternalPage(pageID: route.pageID, state: route.state, params: route.params)
        case "age-gate":
            AgeGateScreen(state: route.state, params: route.params)
        case "minor-mode":
            MinorModeScreen(state: route.state)
        case "guardian-auth":
            GuardianAuthScreen(state: route.state)
        default:
            ExternalPage(pageID: route.pageID, state: route.state, params: route.params)
        }
    }
}

#if os(iOS) || os(macOS)
#Preview("profile-edit") { L15AccountScreen(pageID: "profile-edit") }
#Preview("crop") { L15AccountScreen(pageID: "crop") }
#Preview("profile-edit · f-empty") { L15AccountScreen(pageID: "profile-edit", state: "f-empty") }
#Preview("profile-edit · f-focused") { L15AccountScreen(pageID: "profile-edit", state: "f-focused") }
#Preview("profile-edit · f-filled") { L15AccountScreen(pageID: "profile-edit", state: "f-filled") }
#Preview("profile-edit · f-error") { L15AccountScreen(pageID: "profile-edit", state: "f-error") }
#Preview("profile-edit · f-loading") { L15AccountScreen(pageID: "profile-edit", state: "f-loading") }
#Preview("address-edit · f-empty") { L15AccountScreen(pageID: "address-edit", state: "f-empty") }
#Preview("address-edit · f-focused") { L15AccountScreen(pageID: "address-edit", state: "f-focused") }
#Preview("address-edit · f-filled") { L15AccountScreen(pageID: "address-edit", state: "f-filled") }
#Preview("address-edit · f-error") { L15AccountScreen(pageID: "address-edit", state: "f-error") }
#Preview("address-edit · f-loading") { L15AccountScreen(pageID: "address-edit", state: "f-loading") }
#Preview("user-profile") { L15AccountScreen(pageID: "user-profile") }
#Preview("follow-list") { L15AccountScreen(pageID: "follow-list") }
#Preview("address-list") { L15AccountScreen(pageID: "address-list") }
#Preview("address-edit") { L15AccountScreen(pageID: "address-edit") }
#Preview("settings") { L15AccountScreen(pageID: "settings") }
#Preview("login-password") { L15AccountScreen(pageID: "login-password") }
#Preview("login-password · code-error") { L15AccountScreen(pageID: "login-password", state: "code-error") }
#Preview("about") { L15AccountScreen(pageID: "about") }
#Preview("marketing") { L15AccountScreen(pageID: "marketing") }
#Preview("privacy") { L15AccountScreen(pageID: "privacy") }
#Preview("legal") { L15AccountScreen(pageID: "legal") }
#Preview("deregister") { L15AccountScreen(pageID: "deregister") }
#Preview("age-gate · normal") { L15AccountScreen(pageID: "age-gate", state: "normal") }
#Preview("age-gate · adult") { L15AccountScreen(pageID: "age-gate", state: "adult") }
#Preview("age-gate · minor") { L15AccountScreen(pageID: "age-gate", state: "minor") }
#Preview("age-gate · unknown") { L15AccountScreen(pageID: "age-gate", state: "unknown") }
#Preview("age-gate · submitting") { L15AccountScreen(pageID: "age-gate", state: "submitting") }
#Preview("age-gate · error") { L15AccountScreen(pageID: "age-gate", state: "error") }
#Preview("age-gate · f-empty") { L15AccountScreen(pageID: "age-gate", state: "f-empty") }
#Preview("age-gate · f-focused") { L15AccountScreen(pageID: "age-gate", state: "f-focused") }
#Preview("age-gate · f-filled") { L15AccountScreen(pageID: "age-gate", state: "f-filled") }
#Preview("age-gate · f-error") { L15AccountScreen(pageID: "age-gate", state: "f-error") }
#Preview("age-gate · f-loading") { L15AccountScreen(pageID: "age-gate", state: "f-loading") }
#Preview("minor-mode · normal") { L15AccountScreen(pageID: "minor-mode", state: "normal") }
#Preview("minor-mode · minor") { L15AccountScreen(pageID: "minor-mode", state: "minor") }
#Preview("minor-mode · minor-none") { L15AccountScreen(pageID: "minor-mode", state: "minor-none") }
#Preview("minor-mode · unknown") { L15AccountScreen(pageID: "minor-mode", state: "unknown") }
#Preview("minor-mode · loading") { L15AccountScreen(pageID: "minor-mode", state: "loading") }
#Preview("guardian-auth · guardian") { L15AccountScreen(pageID: "guardian-auth", state: "guardian") }
#Preview("guardian-auth · guardian-code") { L15AccountScreen(pageID: "guardian-auth", state: "guardian-code") }
#Preview("guardian-auth · guardian-active") { L15AccountScreen(pageID: "guardian-auth", state: "guardian-active") }
#Preview("guardian-auth · child-enter") { L15AccountScreen(pageID: "guardian-auth", state: "child-enter") }
#Preview("guardian-auth · code-invalid") { L15AccountScreen(pageID: "guardian-auth", state: "code-invalid") }
#Preview("guardian-auth · child-confirm") { L15AccountScreen(pageID: "guardian-auth", state: "child-confirm") }
#Preview("guardian-auth · child-active") { L15AccountScreen(pageID: "guardian-auth", state: "child-active") }
#Preview("guardian-auth · revoked") { L15AccountScreen(pageID: "guardian-auth", state: "revoked") }
#Preview("guardian-auth · loading") { L15AccountScreen(pageID: "guardian-auth", state: "loading") }
#Preview("guardian-auth · signed-out") { L15AccountScreen(pageID: "guardian-auth", state: "signed-out") }
#Preview("guardian-auth · f-empty") { L15AccountScreen(pageID: "guardian-auth", state: "f-empty") }
#Preview("guardian-auth · f-focused") { L15AccountScreen(pageID: "guardian-auth", state: "f-focused") }
#Preview("guardian-auth · f-filled") { L15AccountScreen(pageID: "guardian-auth", state: "f-filled") }
#Preview("guardian-auth · f-error") { L15AccountScreen(pageID: "guardian-auth", state: "f-error") }
#Preview("guardian-auth · f-loading") { L15AccountScreen(pageID: "guardian-auth", state: "f-loading") }
#endif
