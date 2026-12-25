import CheinDesign
import CheinRoute
import SwiftUI

public enum L01Frame {
    /// Prototype registration order. Titles and states are copied from `proto/pages`.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "home", title: "首页", states: ["normal", "loading", "error", "signed-out", "locate", "privacy", "invite-banner", "cover-missing", "live"]),
        CheinPageSpec(id: "roam", title: "漫游", states: ["normal", "passport", "passport-loading", "passport-error", "loading", "empty", "error", "city", "fold", "locate", "denied", "no-permission", "loc-error", "recover", "signed-out", "continue", "teams-live", "card-map", "card-teams", "entry-activity", "entry-joined", "entry-team", "entry-place", "entry-sources", "tasks", "map", "paused", "hold", "pace", "pace-far", "pace-done", "pace-err", "pace-sources", "nearby", "event", "event-paused", "footprint", "prompt", "visit", "visit-ok", "multi", "shops", "shops-error", "live", "map-slow", "idle", "map-recover", "offline", "pin-count", "search", "cam", "more", "settings", "clear", "rules", "topic", "checkin", "runner", "place-card", "reward", "arrive", "arrive-err", "arrive-incomplete", "share", "live-tab", "live-signed-out"]),
        CheinPageSpec(id: "clubs", title: "俱乐部", states: ["normal", "loading", "empty", "error", "signed-out", "denied", "refreshing", "merchant", "merchant-empty", "merchant-city", "live"]),
        CheinPageSpec(id: "post-feed", title: "帖文", states: ["normal", "loading", "empty", "error", "signed-out", "refreshing", "live"]),
        CheinPageSpec(id: "template", title: "模板", states: ["normal", "loading", "empty", "error", "merchant", "merchant-locked", "merchant-error", "publish-error", "live"]),
        CheinPageSpec(id: "me", title: "主页", states: ["normal", "empty", "loading", "error", "signed-out", "live"]),
        CheinPageSpec(id: "channel", title: "频道", states: ["normal", "dm", "muted", "offline", "loading", "empty", "signed-out", "live", "live-dm"]),
        CheinPageSpec(id: "login", title: "登录", states: ["normal", "submitting", "error", "f-empty", "f-focused", "f-filled", "f-error", "f-loading", "code", "code-filled", "code-error", "code-loading", "consent"] + L01LoginFixture.passwordStates),
        CheinPageSpec(id: "onb-hero", title: "欢迎", states: ["normal"]),
        CheinPageSpec(id: "onb-location", title: "开启定位", states: ["normal", "loc-alert", "loc-allowed", "loc-reduced", "loc-precise", "loc-denied"]),
        CheinPageSpec(id: "onb-stamp", title: "第一枚印", states: ["normal", "stamp-approx", "stamp-manual", "stamp-done"]),
        CheinPageSpec(id: "onb-account", title: "延迟登录", states: ["normal", "acct-save", "acct-post", "acct-buy"]),
        CheinPageSpec(id: "invite-resume", title: "邀请", states: ["empty", "reading", "found-team", "found-event", "found-theme", "not-ours", "expired", "full", "already-joined", "error"]),
        CheinPageSpec(id: "impact-month", title: "本月足迹", states: ["normal", "first-month", "empty", "loading", "error", "signed-out"]),
        CheinPageSpec(id: "impact-memory", title: "老城记忆", states: ["normal", "mine-empty", "loading", "error"]),
        CheinPageSpec(id: "safety-share", title: "夜行安全", states: ["normal", "sharing", "no-contacts"]),
        CheinPageSpec(id: "privacy-nearby", title: "附近可见", states: ["normal", "visible", "signed-out"]),
        CheinPageSpec(id: "widgets-gallery", title: "小组件", states: ["normal", "empty", "widget-howto"])
    ]

    public static let rootIDs: Set<String> = ["home", "roam", "clubs", "post-feed", "template", "me", "channel"]
}

public enum L01LoginPresentation {
    case unavailable
    case preview
    case host(@MainActor () -> AnyView)

    var isPreview: Bool {
        if case .preview = self { return true }
        return false
    }
}

private struct LoginHostKey: EnvironmentKey {
    static let defaultValue = L01LoginPresentation.unavailable
}

public extension EnvironmentValues {
    var cheinLoginHost: L01LoginPresentation {
        get { self[LoginHostKey.self] }
        set { self[LoginHostKey.self] = newValue }
    }
}

public struct L01FrameShell: View {
    @Environment(\.cheinLoginHost) private var loginHost
    @Environment(\.cheinLanePop) private var lanePop
    @Environment(\.cheinInPlacePage) private var inPlace
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @Environment(\.cheinRootTab) private var outerRootTab
    @Environment(\.cheinPushedPage) private var pushed
    @StateObject private var session: L01Session
    private let bootPage: String
    private let bootState: String
    private let hosted: Bool

    /// `hosted`: QA-349, only for the route resolver (`CheinLane.frame`). The frame page is a page of the lane stack
    /// around it: no dock, no edge swipe of its own, and leaving its first page pops that page. The app's own shell
    /// passes nothing and keeps the dock, the root tabs and its edge swipe.
    public init(page: String = "home", state: String = "normal", hosted: Bool = false) {
        bootPage = page
        bootState = state
        self.hosted = hosted
        _session = StateObject(wrappedValue: L01FrameShell.l01Preboot(page: page, state: state, hosted: hosted))
    }

    /// A deep-linked page is on screen from the first frame: the stack is set before the shell
    /// renders, so home no longer flashes (and pushes in) underneath a booted page. `boot` still
    /// runs on appear for the page's own side effects (sheets, toggles), which need a live view.
    static func l01Preboot(page: String, state: String, hosted: Bool) -> L01Session {
        let session = L01Session()
        session.hosted = hosted
        session.hostsRoot = hosted && L01Frame.rootIDs.contains(page)
        session.states[page] = state
        if L01Frame.rootIDs.contains(page) {
            session.rootID = page
        } else {
            session.rootID = "home"
            session.stack = [page]
        }
        return session
    }

    public var body: some View {
        let _ = installHostedLeave()
        L01ShellBody()
            .environmentObject(session)
            // A frame hosted inside a page has its own stack: it never reads the entry of the frame around it.
            .environment(\.l01StackIndex, nil)
            .onAppear {
                session.boot(page: bootPage, state: bootState, preview: loginHost.isPreview)
                if hosted { session.syncExit() }
            }
            // QA-349: only a hosted frame; the app's own frame keeps its exit while it has pages.
            .onDisappear { if hosted { session.dropHostedExit() } }
            .modifier(L01OpenIntake(session: session))
            // QA-349 / QA-314: a lane that shows this page in place (`L20Router`) pops one of its own pages and asks the
            // page to draw its own back; the system back of the push around the lane would leave the whole lane, so
            // it is hidden here. One back control, one step.
            .modifier(L01HidesOuterBack(hidden: hosted && inPlace?.id == bootPage && !pushed))
    }

    /// The pop of the page around a hosted frame, in `L01HostedLeave.run`'s order.
    private func installHostedLeave() {
        guard hosted else { return }
        let lanePop = lanePop, localBack = localBack, dismiss = dismiss, isPresented = isPresented
        let inPlace = inPlace, bootPage = bootPage
        if let outerRootTab {
            session.hostedRootTab = { id in outerRootTab(id, nil, nil) }
        } else {
            session.hostedRootTab = nil
        }
        session.hostedLeave = { [weak session] in
            L01HostedLeave.run(page: bootPage, inPlace: inPlace, isPresented: isPresented, dismiss: { dismiss() },
                               lanePop: lanePop, localBack: localBack) {
                if let session { CheinRoute.exitRoute(skipping: session) }
            }
        }
    }
}

/// QA-349: how a hosted frame leaves the page around it, first that applies:
/// 1. the lane's in-place back (`cheinInPlacePage`), only when it names this frame's own page;
/// 2. `dismiss` when presented: it always closes exactly the page (push or sheet) that shows this frame;
/// 3. `cheinLanePop`, 4. `cheinLocalBack`, 5. the exit of the frame below.
/// `cheinLanePop` is not first: plain pushes inherit it from the hosted lane root around them, and it would close the lane.
enum L01HostedLeave {
    @MainActor
    static func run(page: String, inPlace: CheinInPlacePage?, isPresented: Bool, dismiss: () -> Void,
                    lanePop: (@MainActor @Sendable () -> Void)?, localBack: (@MainActor @Sendable () -> Void)?,
                    exitBelow: () -> Void) {
        if let inPlace, inPlace.id == page {
            inPlace.back()
        } else if isPresented {
            dismiss()
        } else if let lanePop {
            lanePop()
        } else if let localBack {
            localBack()
        } else {
            exitBelow()
        }
    }
}

private struct L01ClearSystemBar: ViewModifier {
    let clear: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
        if clear { content.toolbarBackground(.hidden, for: .navigationBar) } else { content }
        #else
        content
        #endif
    }
}

private struct L01HidesOuterBack: ViewModifier {
    let hidden: Bool

    func body(content: Content) -> some View {
        // native-ok: shown in place inside a lane; the page's own back pops that one step, the outer back would leave the whole lane (QA-349)
        if hidden { content.navigationBarBackButtonHidden(true) } else { content }
    }
}

struct L01Screen: View {
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLoginHost) private var loginHost
    @Environment(\.cheinPushedPage) private var pushed
    @Environment(\.cheinSystemBack) private var inheritedSystemBack
    let id: String
    let state: String

    /// FRAME-STACK-29: on a system push the bar already shows the system back, so the frame's own pages draw no chevron
    /// (`CheinBackButton` reads `cheinSystemBack`). Other lanes' pages (`L01LinkedPage`) keep their own rule, as when a
    /// lane opens them.
    static func systemBack(id: String, pushed: Bool) -> Bool {
        pushed && L01Frame.pages.contains { $0.id == id }
    }

    /// Picture pages keep their look on a push: the system back over a clear bar, no bar ground.
    static func picturePage(_ id: String) -> Bool {
        id == "login" || id.hasPrefix("onb-")
    }

    var body: some View {
        // Wave 2: pages whose native page reads live data (roam, clubs, post-feed, template, impact-month) skip
        // the old screen once a provider is registered. `onb-stamp` is native too (local-only stamp camera, no
        // server call). `impact-memory` is native too: with a live session it skips the old 漫游记录 screen and shows
        // `L01ImpactMemoryLivePage` (no server stores building years yet, so only the approved empty part).
        if let sessionPage, L01Frame.pages.contains(where: { $0.id == id }), let path = CheinSessionPage.pathUnlessNative(for: id) {
            sessionPage(path).id(path).cheinPageMarker(id)
        } else {
            localPage
                .environment(\.cheinSystemBack, inheritedSystemBack || Self.systemBack(id: id, pushed: pushed))
                .modifier(L01ClearSystemBar(clear: pushed && Self.picturePage(id)))
                .cheinPageMarker(id)
        }
    }

    /// `live` and `live-dm`: the page of the signed-in app with scripted answers, for the picture pairs.
    @ViewBuilder private var sampleChannel: some View {
        #if DEBUG
        if state.hasPrefix("live") { U3ChannelLiveSampleRoot(state: state) } else { ChannelRoot(state: state) }
        #else
        ChannelRoot(state: state)
        #endif
    }

    @ViewBuilder private var localPage: some View {
        #if DEBUG
        if L01LiveSampleRoot.isLiveState(page: id, state: state) {
            // Pictures for 27: the tab's real live view with scripted answers (host state `<tab>@live`; roam, whose
            // `live` is the prototype's walk state, uses `roam@live-tab`).
            L01LiveSampleRoot(page: id, guest: state == "live-signed-out")
        } else {
            pageForID
        }
        #else
        pageForID
        #endif
    }

    @ViewBuilder private var pageForID: some View {
        switch id {
        case "home": HomePage(state: state)
        case "roam": RoamPage(state: state)
        case "clubs": ClubsPage(state: state)
        case "post-feed": PostFeedPage(state: state)
        case "template": TemplateRoot(state: state)
        case "me": MeRoot(state: state)
        case "channel":
            if case .host = loginHost { U3ChannelLiveRoot() }
            else { sampleChannel }
        case "login": loginPage
        case "onb-hero": OnbHeroPage()
        case "onb-location": OnbLocationPage(state: loginHost.isPreview ? state : "loc-denied")
        case "onb-stamp": OnbStampPage(state: state)
        case "invite-resume": U3InviteResumePage(state: state)
        case "onb-account":
            if loginHost.isPreview { OnbAccountPage(state: state) }
            else { loginPage }
        case "impact-month": ImpactMonthPage(state: state)
        case "impact-memory":
            if L01ImpactMemoryLivePage.usesSamplePage(samplesAllowed: CheinData.samplesAllowed, state: state) { ImpactMemoryPage(state: state) }
            else { L01ImpactMemoryLivePage() }
        case "safety-share" where !loginHost.isPreview,
             "privacy-nearby" where !loginHost.isPreview:
            ScrollView {
                L01PushedHeader(title: L01Copy.title(id))
                L01Empty(
                    title: CheinCopy(zh: "此功能暂不可用", en: "This feature is currently unavailable"),
                    detail: id == "safety-share"
                        ? CheinCopy(zh: "此页面无法共享实时路线或发起求助。", en: "This page can’t share your live route or call for help.")
                        : CheinCopy(zh: "此页面无法读取或更改你的附近可见范围。", en: "This page can’t check or change who can see you nearby.")
                )
            }
        case "safety-share": SafetySharePage(state: state)
        case "privacy-nearby": PrivacyNearbyPage(state: state)
        // u3 12-22: previews of the widgets that ship, and 添加小组件 (U3WidgetsGallery.swift).
        case "widgets-gallery": U3WidgetsGalleryPage(state: state)
        default: L01LinkedPage(id: id)
        }
    }

    @MainActor @ViewBuilder private var loginPage: some View {
        switch loginHost {
        case .host(let host): host()
        case .preview: L01SignInForm(previewState: state)
        case .unavailable: L01UnavailableLogin()
        }
    }
}

#Preview("Frame") {
    L01FrameShell().environment(\.cheinLoginHost, .preview)
}
