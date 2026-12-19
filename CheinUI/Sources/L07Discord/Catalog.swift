import CheinRoute
import SwiftUI
import CheinAssets
import CheinDesign

public enum L07Discord {
    /// Titles and states are the prototype registrations, in contract order.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(id: "dc-events", title: "活动", states: ["normal", "calendar", "empty", "loading"]),
        CheinPageSpec(id: "dc-event", title: "活动详情", states: ["normal", "interested", "past"]),
        CheinPageSpec(id: "dc-calendar", title: "日历", states: ["normal", "empty"]),
        CheinPageSpec(id: "dc-event-create", title: "创建活动", states: ["normal", "saving", "error"]),
        CheinPageSpec(id: "dc-channel-create", title: "创建频道", states: ["normal", "private", "saving", "error"]),
        CheinPageSpec(id: "dc-category-create", title: "创建分类", states: ["normal", "saving"]),
        CheinPageSpec(id: "dc-channel-settings", title: "频道设置", states: ["normal", "saving", "delete-confirm"]),
        CheinPageSpec(id: "dc-server-create", title: "创建服务器", states: ["normal", "step2", "saving", "step3"]),
        CheinPageSpec(id: "dc-join", title: "加入服务器", states: ["normal", "invalid", "joining"]),
        CheinPageSpec(id: "dc-search", title: "搜索", states: ["normal", "no-results", "loading"]),
        CheinPageSpec(id: "dc-notify", title: "通知", states: ["normal", "mentions", "empty"]),
        CheinPageSpec(id: "dc-roles", title: "频道和身份组", states: ["normal"]),
        CheinPageSpec(id: "dc-role-edit", title: "身份组", states: ["normal", "new", "saving", "owner-locked"]),
        CheinPageSpec(id: "dc-server-profile", title: "服务器个人资料", states: ["normal", "saving"])
    ]

    // Only the standalone gallery has no session host. No server identity or grant
    // is supplied by a page ID, a demo state or the host's generic destination closure.
    static func unavailableTitle(sessionPage: (@MainActor (String) -> AnyView)?) -> CheinCopy? {
        guard sessionPage != nil else { return nil }
        return CheinCopy(zh: "频道功能暂不可用", en: "Channel features are currently unavailable")
    }

    public static func screen(id: String, state: String) -> some View {
        L07DiscordRoot(pageID: id, state: state)
    }
}

public struct L07DiscordRoot: View {
    private let pageID: String
    private let state: String
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.dismiss) private var dismiss

    public init(pageID: String, state: String) {
        self.pageID = pageID
        self.state = state
    }

    public var body: some View {
        if let title = L07Discord.unavailableTitle(sessionPage: sessionPage) {
            VStack(alignment: .leading, spacing: 0) {
                CheinBackButton {
                    if let localBack { localBack() }
                    else if !CheinRoute.exitRoute() { dismiss() }
                }
                ScrollView {
                    DiscordEmpty(symbol: "exclamationmark.triangle", title: title)
                        .accessibilityIdentifier("discord.unavailable")
                }
            }
            .background(CheinColor.ground.ignoresSafeArea())
        } else {
            DiscordPreviewRoot(pageID: pageID, state: state)
        }
    }
}

private struct DiscordPreviewRoot: View {
    private let pageID: String
    private let state: String
    @StateObject private var session: DiscordSession

    init(pageID: String, state: String) {
        self.pageID = pageID
        self.state = state
        _session = StateObject(wrappedValue: DiscordSession(pageID: pageID, state: state))
    }

    private var systemSheet: Binding<DiscordSheet?> {
        Binding(
            get: {
                switch session.sheet {
                case .invite, .setup:
                    return session.sheet
                default:
                    return nil
                }
            },
            set: { newValue in
                if newValue == nil {
                    switch session.sheet {
                    case .invite, .setup:
                        session.sheet = nil
                    default:
                        break
                    }
                } else {
                    session.sheet = newValue
                }
            }
        )
    }

    private var shareOpen: Bool { session.sheet == .share }

    var body: some View {
        CheinLaneStack(path: session.binding(\.path)) {
            DiscordRouter(pageID: pageID, state: state, showsBack: false)
        } destination: { link in
            let target = DiscordLink.decode(link)
            DiscordRouter(pageID: target.id, state: target.state, params: target.params, showsBack: true)
        } chrome: { page in
            page
                .overlay {
                    if shareOpen {
                        DiscordFingerSheet(
                            present: CheinMotion.sheet,
                            settle: CheinMotion.sheet,
                            behind: session.sheetBehind,
                            identity: session.sheet?.id ?? "",
                            onDismiss: { session.sheet = nil }
                        ) {
                            DiscordShareSheet()
                        }
                    }
                }
                .overlay { DiscordDecisionOverlay() }
                .overlay { DiscordDialogCard() }
                .overlay(alignment: .bottom) {
                    VStack(spacing: CheinRadius.s) {
                        DiscordUndoBar()
                        DiscordToastBar()
                    }
                    .padding(.bottom, CheinSpace.side)
                    .allowsHitTesting(session.toast != nil || session.undo != nil)
                }
                .environmentObject(session)
        }
        .tint(CheinColor.accent)
        .preferredColorScheme(.dark)
        .sheet(item: systemSheet) { kind in
            DiscordSheetHost(kind: kind)
                .cheinOwnsNavigation()
        }
        .animation(CheinMotion.sheet, value: session.toastToken)
        .animation(CheinMotion.sheet, value: session.undoToken)
        .animation(CheinMotion.pop, value: session.dialog?.id)
        .animation(CheinMotion.sheet, value: systemSheet.wrappedValue?.id)
        .animation(CheinMotion.push, value: session.path)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: !session.path.isEmpty) }
        .cheinHaptic(.success, trigger: session.busyDone)
        .cheinHaptic(.warning, trigger: session.refusal)
        .task(id: session.toastToken) {
            guard session.toast != nil else { return }
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            session.toast = nil
        }
        .task(id: session.undoToken) {
            guard session.undo != nil else { return }
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            if session.undo?.token == session.undoToken {
                session.expireUndoIfNeeded()
            }
        }
        // Last, so the system sheet and finger sheet above can read the session too.
        .environmentObject(session)
    }
}

struct DiscordRouter: View {
    let pageID: String
    let state: String
    var params: [String: String] = [:]
    let showsBack: Bool

    var body: some View {
        switch pageID {
        case "dc-events":
            DiscordEventsPage(state: state, showsBack: showsBack)
        case "dc-event":
            DiscordEventPage(state: state, showsBack: showsBack)
        case "dc-calendar":
            DiscordCalendarPage(state: state, showsBack: showsBack)
        case "dc-event-create":
            DiscordEventCreatePage(state: state, showsBack: showsBack)
        case "dc-channel-create":
            DiscordChannelCreatePage(state: state, showsBack: showsBack)
        case "dc-category-create":
            DiscordCategoryCreatePage(state: state, showsBack: showsBack)
        case "dc-channel-settings":
            DiscordChannelSettingsPage(state: state, showsBack: showsBack)
        case "dc-server-create":
            DiscordServerCreatePage(state: state, showsBack: showsBack)
        case "dc-join":
            DiscordJoinPage(state: state, showsBack: showsBack)
        case "dc-search":
            DiscordSearchPage(state: state, showsBack: showsBack)
        case "dc-notify":
            DiscordNotifyPage(state: state, showsBack: showsBack)
        case "dc-roles":
            DiscordRolesPage(showsBack: showsBack)
        case "dc-role-edit":
            DiscordRoleEditPage(state: state, showsBack: showsBack)
        case "dc-server-profile":
            DiscordServerProfilePage(state: state, showsBack: showsBack)
        default:
            DiscordLinkLanding(pageID: pageID, state: state, params: params, showsBack: showsBack)
        }
    }
}

struct DiscordLinkLanding: View {
    let pageID: String
    var state: String = "normal"
    var params: [String: String] = [:]
    let showsBack: Bool

    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinRoutedPage(id: pageID, state: state, params: params) { laneFallback }
    }

    @ViewBuilder private var laneFallback: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            DiscordText(copy: CheinCopy(zh: "已打开", en: "Opened"), style: .title2, weight: .bold)
            DiscordText(copy: CheinCopy(zh: pageID, en: pageID), style: .body, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(CheinSpace.side)
        .discordChrome(title: pageID, large: false, showsBack: showsBack)
    }
}

struct DiscordSheetHost: View {
    let kind: DiscordSheet

    var body: some View {
        switch kind {
        case .share:
            DiscordShareSheet()
        case .eventMenu, .repeats:
            EmptyView()
        case .invite:
            DiscordInviteSheet()
        case .setup:
            DiscordSetupSheet()
        }
    }
}

#Preview("活动") {
    L07DiscordRoot(pageID: "dc-events", state: "normal")
}

#Preview("活动详情") {
    L07DiscordRoot(pageID: "dc-event", state: "normal")
}

#Preview("日历") {
    L07DiscordRoot(pageID: "dc-calendar", state: "normal")
}

#Preview("创建活动") {
    L07DiscordRoot(pageID: "dc-event-create", state: "normal")
}

#Preview("创建频道") {
    L07DiscordRoot(pageID: "dc-channel-create", state: "normal")
}

#Preview("创建分类") {
    L07DiscordRoot(pageID: "dc-category-create", state: "normal")
}

#Preview("身份组编辑") {
    L07DiscordRoot(pageID: "dc-role-edit", state: "normal")
}

#Preview("频道设置") {
    L07DiscordRoot(pageID: "dc-channel-settings", state: "normal")
}

#Preview("创建服务器") {
    L07DiscordRoot(pageID: "dc-server-create", state: "normal")
}

#Preview("加入服务器") {
    L07DiscordRoot(pageID: "dc-join", state: "normal")
}

#Preview("搜索") {
    L07DiscordRoot(pageID: "dc-search", state: "normal")
}

#Preview("通知") {
    L07DiscordRoot(pageID: "dc-notify", state: "normal")
}

#Preview("身份组") {
    L07DiscordRoot(pageID: "dc-roles", state: "normal")
}

#Preview("服务器个人资料") {
    L07DiscordRoot(pageID: "dc-server-profile", state: "normal")
}
