import CheinRoute
import CheinDesign
import SwiftUI

public enum L15Account {
    /// Titles and states are the prototype registrations in proto/pages/member.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "profile-edit", title: "个人资料", states: ["normal", "editing", "empty", "loading", "error", "submitting", "success", "failed", "signed-out", "offline", "refreshing", "save-taken", "avatar-rejected", "nick-checking", "nick-error"]),
        CheinPageSpec(id: "crop", title: "裁剪", states: ["normal", "missing-param", "loading", "error", "submitting", "failed", "queue"]),
        CheinPageSpec(id: "user-profile", title: "个人主页", states: ["normal", "self", "empty", "loading", "error", "missing-param", "blocked"]),
        CheinPageSpec(id: "follow-list", title: "关注与粉丝", states: ["normal", "loading", "empty", "error", "signed-out"]),
        CheinPageSpec(id: "address-list", title: "参与人信息", states: ["normal", "loading", "empty", "error", "signed-out", "refreshing", "delete-failed"]),
        CheinPageSpec(id: "address-edit", title: "参与人信息", states: ["normal", "edit", "invalid", "loading", "error", "submitting", "success", "failed", "missing-param", "signed-out", "offline", "bound-phone"]),
        CheinPageSpec(id: "settings", title: "设置", states: ["normal", "signed-out", "no-permission", "club", "offline", "logout-failed", "club-load-error", "privacy-error", "gov-loading", "gov-error", "gov-empty", "gov-signed-out"]),
        CheinPageSpec(id: "about", title: "关于", states: ["normal", "update"]),
        CheinPageSpec(id: "marketing", title: "营销消息与优惠券", states: ["normal", "loading", "empty", "error", "failed", "signed-out"]),
        CheinPageSpec(id: "privacy", title: "隐私保护", states: ["normal", "pending", "submitting", "error", "media-empty", "signed-out", "agree-error", "home-city-error", "presence-error", "roam-error", "media-error", "media-denied"]),
        CheinPageSpec(id: "legal", title: "用户服务协议", states: ["normal", "deregister", "loading", "error"]),
        CheinPageSpec(id: "deregister", title: "账号注销", states: ["normal", "wechat", "submitting", "pending", "cooling-ended", "blocked", "loading", "error", "signed-out", "no-permission", "verify-unavailable", "sms-error", "apply-error", "cancel-error", "unknown"])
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
        root = L15Route(pageID: pageID, state: state, params: params)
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

    /// Settings opened from 我的 is the lane root, so it is pushed here to keep the system back button.
    private var settingsNeedsSystemBack: Bool {
        root.pageID == "settings" && (CheinRoute.hasExit || localBack != nil)
    }

    private var accountStack: some View {
        CheinLaneStack(path: $hub.stack) {
            if settingsNeedsSystemBack {
                Color.clear
                    .onAppear {
                        guard hub.stack.isEmpty else { return }
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { hub.stack = [root] }
                    }
            } else {
                AccountPageBody(route: root)
                    .modifier(AccountLanePop())
            }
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
        .onChange(of: hub.stack.isEmpty) { wasEmpty, isEmpty in
            guard settingsNeedsSystemBack, isEmpty, !wasEmpty else { return }
            if let localBack { localBack() }
            else { CheinRoute.exitRoute() }
        }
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
    let route: L15Route

    var body: some View {
        switch route.pageID {
        case "profile-edit":
            ProfileEditScreen(state: route.state)
        case "crop":
            CropScreen(state: route.state, params: route.params)
        case "user-profile":
            if L15ALive.data != nil, route.socialSessionID == "user-profile-self" {
                UserProfileScreen(state: "self", params: ["self": "1"])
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
        case "settings":
            NativeSettingsScreen(state: route.state)
        case "about":
            AboutScreen(state: route.state)
        case "marketing":
            MarketingScreen(state: route.state)
        case "privacy":
            PrivacyScreen(state: route.state)
        case "legal":
            LegalScreen(state: route.state, params: route.params)
        case "deregister":
            DeregisterScreen(state: route.state)
        default:
            ExternalPage(pageID: route.pageID, state: route.state, params: route.params)
        }
    }
}

#if os(iOS) || os(macOS)
#Preview("profile-edit") { L15AccountScreen(pageID: "profile-edit") }
#Preview("crop") { L15AccountScreen(pageID: "crop") }
#Preview("user-profile") { L15AccountScreen(pageID: "user-profile") }
#Preview("follow-list") { L15AccountScreen(pageID: "follow-list") }
#Preview("address-list") { L15AccountScreen(pageID: "address-list") }
#Preview("address-edit") { L15AccountScreen(pageID: "address-edit") }
#Preview("settings") { L15AccountScreen(pageID: "settings") }
#Preview("about") { L15AccountScreen(pageID: "about") }
#Preview("marketing") { L15AccountScreen(pageID: "marketing") }
#Preview("privacy") { L15AccountScreen(pageID: "privacy") }
#Preview("legal") { L15AccountScreen(pageID: "legal") }
#Preview("deregister") { L15AccountScreen(pageID: "deregister") }
#endif
