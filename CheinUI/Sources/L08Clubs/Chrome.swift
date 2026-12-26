import CheinRoute
import SwiftUI
import CheinDesign
import CheinAssets

/// Finger-release springs and rubber-band tracking for this lane. Button motion stays on `CheinMotion`.
enum L08Feel {
    static func spring(response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        let omega = 2 * Double.pi / response
        let stiffness = omega * omega
        let damping = dampingFraction * 2 * omega
        return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: damping, initialVelocity: Double(velocity))
    }

    /// 1:1 inside range. Past either end, resistance. Live finger only — the settled target stays inside the legal range.
    static func resist(_ raw: CGFloat, range: ClosedRange<CGFloat>) -> CGFloat {
        if raw < range.lowerBound {
            let past = range.lowerBound - raw
            return range.lowerBound - pow(past, 0.7)
        }
        if raw > range.upperBound {
            let past = raw - range.upperBound
            return range.upperBound + pow(past, 0.7)
        }
        return raw
    }

    static func release(_ fallback: Animation, response: Double, dampingFraction: Double, velocity: CGFloat) -> Animation {
        velocity == 0 ? fallback : spring(response: response, dampingFraction: dampingFraction, velocity: velocity)
    }
}

struct L08Route: Hashable {
    let pageID: String
    let state: String
    let clubID: String?
    /// Push params for another lane's page (`L08ExternalPage` → `CheinRoutedPage(params:)`).
    let params: [String: String]

    init(pageID: String, state: String = "normal", clubID: String? = nil, params: [String: String] = [:]) {
        self.pageID = CheinLink.to(pageID)
        self.state = state
        self.clubID = clubID
        self.params = params
    }
}

struct L08UndoOffer: Identifiable {
    let token: Int
    let message: CheinCopy
    let restore: () -> Void
    var id: Int { token }
}

struct L08Dialog: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy?
    let confirmTitle: CheinCopy
    let cancelTitle: CheinCopy?
    let destructive: Bool
    let onConfirm: () -> Void
}

final class L08Session: ObservableObject {
    @Published var path: [L08Route] = []
    @Published var toast: CheinCopy?
    @Published var dialog: L08Dialog?
    @Published var sharePresented = false
    @Published var undo: L08UndoOffer?
    @Published var undoToken = 0
    /// Back from the lane root when it is shown inside another lane's page (that page pops); nil uses `exitRoute`.
    var rootBack: (() -> Void)?

    func open(_ pageID: String, state: String = "normal", clubID: String? = nil, params: [String: String] = [:]) {
        path.append(L08Route(pageID: pageID, state: state, clubID: clubID, params: params))
    }

    func back(fromForm: Bool = false) {
        if fromForm {
            toast = nil
        }
        guard !path.isEmpty else {
            if let rootBack { rootBack() } else { CheinRoute.exitRoute() }
            return
        }
        path.removeLast()
    }

    func say(_ copy: CheinCopy) {
        toast = copy
    }

    func ask(_ dialog: L08Dialog) {
        self.dialog = dialog
    }

    /// Live share text for the system share sheet (links stay hidden while the share base URL is unset).
    @Published var shareLine: CheinCopy?

    /// The live club 发给朋友 sends; set again by every `showShare`, so another page's share never offers it.
    @Published var shareFriend: CheinSendToChatRequest?

    func showShare(_ line: CheinCopy? = nil, friend: CheinSendToChatRequest? = nil) {
        shareLine = line
        shareFriend = friend
        sharePresented = true
    }

    func closeShare() {
        sharePresented = false
    }

    func offerUndo(_ message: CheinCopy, restore: @escaping () -> Void) {
        undoToken += 1
        undo = L08UndoOffer(token: undoToken, message: message, restore: restore)
    }

    func performUndo() {
        let restore = undo?.restore
        undo = nil
        restore?()
    }
}

private struct L08RootKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    var l08Root: Bool {
        get { self[L08RootKey.self] }
        set { self[L08RootKey.self] = newValue }
    }
}

struct L08Text: View {
    @Environment(\.cheinLang) private var lang
    let copy: CheinCopy
    var style: CheinTextStyle = .body
    var weight: Font.Weight?
    var color: Color = CheinPaper.ink

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Pull to refresh on a page's own scroll view, inside its sheet modifiers so no sheet inherits it. The action is
/// fixed for the page's life (live page or not), so the modifier never switches while the page is shown.
struct L08Refreshable: ViewModifier {
    let action: (() async -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.refreshable { await action() }
        } else {
            content
        }
    }
}

extension View {
    func l08Refreshable(_ action: (() async -> Void)?) -> some View {
        modifier(L08Refreshable(action: action))
    }
}

/// Pull to refresh on the club pages: one text for a failed pull, and which failures keep the page.
enum L08Refresh {
    static let failed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")

    /// A connection or server failure keeps what is shown; a refusal (signed out, no permission, gone, not open)
    /// changes the page as the first read does, through the page's own `L08LiveFail` mapping.
    static func keeps(_ message: String) -> Bool {
        ![L08LiveFail.signedOut, L08LiveFail.forbidden, L08LiveFail.gone, L08LiveFail.unavailable].contains(message)
    }
}

struct L08Scaffold<Content: View>: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l08Root) private var isRoot
    let title: CheinCopy
    var showsTitle: Bool = true
    var formLeave: Bool = false
    var forceBack: Bool = false
    var onBack: (() -> Void)?
    /// Pull to refresh on this page's own scroll view (live pages), so the page's sheets do not inherit it.
    var refresh: (() async -> Void)?
    private let content: Content

    init(title: CheinCopy, showsTitle: Bool = true, formLeave: Bool = false, forceBack: Bool = false, onBack: (() -> Void)? = nil, refresh: (() async -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.showsTitle = showsTitle
        self.formLeave = formLeave
        self.forceBack = forceBack
        self.onBack = onBack
        self.refresh = refresh
        self.content = content()
    }

    /// The title is the system bar's. A pushed page has the system back; the lane root draws one when it can leave.
    /// A page with `onBack` is a compose task: Cancel at `.cancellationAction`, which asks before dropping a draft.
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        // A field on the page (通知, 角色 search) closes its keyboard when the page is scrolled.
        .scrollDismissesKeyboard(.interactively)
        .l08Refreshable(refresh)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
        .navigationTitle(showsTitle ? title.text(lang) : "")
        .l08LargeTitle()
        .navigationBarBackButtonHidden(onBack != nil)
        .toolbar {
            if let onBack {
                ToolbarItem(placement: .cancellationAction) {
                    Button { onBack() } label: { L08Text(copy: CheinCopy(zh: "取消", en: "Cancel")) }
                }
            } else if forceBack || !isRoot || CheinRoute.hasExit {
                ToolbarItem(placement: .l08Lead) {
                    L08Back { session.back(fromForm: formLeave) }
                }
            }
        }
        .onDisappear {
            if formLeave {
                session.toast = nil
            }
        }
    }
}

struct L08StateBox: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var primary: CheinCopy?
    var primaryEnabled: Bool = true
    var primaryReason: CheinCopy?
    var primaryPage: String?
    var primaryBack: Bool = false
    var onPrimary: (() -> Void)?
    var secondary: CheinCopy?
    var secondaryBack: Bool = false
    var secondaryPage: String?

    /// c7 `.state-box` (L08StateKit): one action — the primary, else the secondary drawn as the one pill.
    var body: some View {
        if let primary {
            L08StateTile(symbol: symbol, title: title, detail: detail) {
                L08StatePill(title: primary, enabled: primaryEnabled) {
                    if let onPrimary {
                        onPrimary()
                    } else if primaryBack {
                        session.back()
                    } else if let primaryPage {
                        session.open(primaryPage)
                    }
                }
            }
        } else if let secondary {
            L08StateTile(symbol: symbol, title: title, detail: detail) {
                L08StatePill(title: secondary) {
                    if secondaryBack {
                        session.back(fromForm: false)
                    } else if let secondaryPage {
                        session.open(secondaryPage)
                    }
                }
            }
        } else {
            L08StateTile(symbol: symbol, title: title, detail: detail, primary: nil, onPrimary: nil)
        }
    }
}

struct L08InlineNote: View {
    let title: CheinCopy
    var detail: CheinCopy?
    var action: CheinCopy?
    var onAction: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: "exclamationmark.triangle")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.destructive)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L08Text(copy: title, style: .subhead, weight: .semibold, color: CheinColor.destructive)
                if let detail {
                    L08Text(copy: detail, style: .footnote, color: CheinPaper.ink2)
                }
            }
            Spacer(minLength: CheinSpace.side)
            if let action, let onAction {
                Button(action: onAction) {
                    L08Text(copy: action, style: .subhead, weight: .semibold, color: CheinPaper.ink)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
            }
        }
        .padding(CheinSpace.side)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L08SectionTitle: View {
    let copy: CheinCopy
    var body: some View {
        L08Text(copy: copy, style: .footnote, weight: .semibold, color: CheinPaper.ink2)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
    }
}

struct L08Group<Content: View>: View {
    @ViewBuilder var content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L08Foot: View {
    let copy: CheinCopy
    var body: some View {
        L08Text(copy: copy, style: .footnote, color: CheinPaper.ink2)
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L08IconButton: View {
    @Environment(\.cheinLang) private var lang
    let symbol: String
    let label: CheinCopy
    var haptic: CheinHaptic = .selection
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct L08DangerButton: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var enabled: Bool = true
    var reason: CheinCopy?
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Button {
                taps += 1
                action()
            } label: {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.destructive)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.destructive.opacity(0.16), in: Capsule())
            }
            .buttonStyle(L08PressStyle())
            .disabled(!enabled)
            .cheinHaptic(.light, trigger: taps)
            if !enabled, let reason {
                L08Text(copy: reason, style: .footnote, color: CheinPaper.ink2)
            }
        }
    }
}

struct L08ShareSheet: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang

    private let items: [(CheinCopy, String, CheinCopy)] = [
        (CheinCopy(zh: "微信好友", en: "WeChat friends"), "message", CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend")),
        (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles", CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments")),
        (CheinCopy(zh: "复制链接", en: "Copy link"), "link", CheinCopy(zh: "已复制链接", en: "Link copied")),
        (CheinCopy(zh: "生成海报", en: "Create poster"), "photo", CheinCopy(zh: "海报已生成，长按可保存", en: "Poster is ready. Press and hold to save")),
        (CheinCopy(zh: "保存图片", en: "Save image"), "square.and.arrow.down", CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
    ]

    var body: some View {
        // Release (and any live session) always gets the real share sheet; the toast-only targets stay in previews.
        if CheinData.resolve(L08ClubsData.self) != nil || !CheinData.samplesAllowed || session.shareFriend != nil {
            CheinShareSheet(
                name: session.shareFriend?.title ?? CheinCopy(zh: "城瘾", en: "Chein").text(lang),
                text: (session.shareLine ?? CheinCopy(zh: "在城瘾发现城市俱乐部", en: "Find city clubs in Chein")).text(lang),
                link: session.shareFriend?.link,
                friend: session.shareFriend,
                onCopied: {
                    session.closeShare()
                    session.say(CheinShareTargets.copied)
                },
                close: { session.closeShare() }
            )
        } else {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: CheinCopy(zh: "分享", en: "Share"), style: .title3, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                prototypeTargets
            }
            .padding(.vertical, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var prototypeTargets: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                ForEach(items, id: \.0.zh) { item in
                    Button {
                        session.closeShare()
                        session.say(item.2)
                    } label: {
                        VStack(spacing: CheinSpace.cardGap) {
                            Image(systemName: item.1)
                                .font(.chein(.title3, weight: .semibold))
                                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                .background(.ultraThinMaterial, in: Circle())
                                .l08GlassIn()
                            L08Text(copy: item.0, style: .caption, color: CheinPaper.ink2)
                                .multilineTextAlignment(.center)
                        }
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L08PressStyle())
                    .foregroundStyle(CheinPaper.ink)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }
}

struct L08Banners: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            if let undo = session.undo {
                HStack(spacing: CheinSpace.side) {
                    L08Text(copy: undo.message, style: .subhead, weight: .semibold)
                    Spacer(minLength: CheinSpace.side)
                    Button {
                        session.performUndo()
                    } label: {
                        Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))
                            .font(.chein(.subhead, weight: .bold))
                            .foregroundStyle(CheinPaper.onPrimary)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinPaper.primary, in: Capsule())
                    }
                    .buttonStyle(L08PressStyle())
                }
                .padding(.horizontal, CheinSpace.side)
                .background(CheinPaper.card, in: Capsule())
                .padding(.horizontal, CheinSpace.side)
            }
            if let toast = session.toast {
                Button {
                    session.toast = nil
                } label: {
                    Text(toast.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .padding(.horizontal, CheinSpace.side)
                        .background(.ultraThinMaterial, in: Capsule())
                        .l08GlassIn()
                }
                .buttonStyle(L08PressStyle())
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }
}

public struct L08Screen: View {
    private let pageID: String
    private let state: String
    private let clubID: String?
    /// The params the lane was opened with: the root page reads them (`L08Launch`); pushed pages get their own.
    private let params: [String: String]
    @Environment(\.cheinSessionPage) private var sessionPage
    @StateObject private var session = L08Session()

    public init(pageID: String, state: String = "normal", params: [String: String] = [:]) {
        self.pageID = pageID
        #if DEBUG
        // `<page>@live`: the live view with scripted answers (L08LiveSample), on the club it opens, with the ids a
        // link would bring.
        if L08LiveSample.isLive(state) {
            L08LiveSample.install(pageID: pageID, state: state)
            let scripted: [String: String] = L08LiveSample.params(pageID: pageID, state: state, given: params)
            self.params = scripted
            self.clubID = scripted["id"] ?? scripted["clubId"] ?? L08LiveSample.clubID
            self.state = "normal"
            return
        }
        #endif
        self.params = params
        self.clubID = params["id"] ?? params["clubId"]
        self.state = state
    }

    public var body: some View {
        if let sessionPage, !L08Clubs.isLiveNative(pageID) {
            sessionPage(L08Clubs.sessionPath(for: pageID))
        } else {
            #if DEBUG
            if pageID == "club-detail", state == "share" {
                preview(state: "normal").cheinOpensForPicture {
                    session.showShare(nil, friend: .picture(.club, title: "外滩夜行俱乐部", line: "上海"))
                }
            } else {
                preview(state: state)
            }
            #else
            preview(state: state)
            #endif
        }
    }

    private func preview(state: String) -> some View {
        CheinLaneStack(path: $session.path) {
            L08PageBody(pageID: pageID, state: state, clubID: clubID, params: params, root: true)
                .l08PushIn()
                .modifier(L08RootBack())
            .environment(\.l08Root, true)
        } destination: { route in
            L08PageBody(pageID: route.pageID, state: route.state, clubID: route.clubID ?? clubID, params: route.params)
                .l08PushIn()
                .environment(\.l08Root, false)
        } chrome: { page in
            page
                .background(CheinPaper.ground)
                .l08Pop($session.dialog)
                .overlay(alignment: .bottom) {
                    L08Banners()
                }
                .environmentObject(session)
        }
        // Once, outside the stack: `chrome` is applied to every pushed page when the lane is hosted, and copies of the
        // sheet bound to the same flag would compete to present it.
        .cheinShareSheet(isPresented: $session.sharePresented) {
            L08ShareSheet()
                .environmentObject(session)
        }
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: !session.path.isEmpty) }
        .task(id: session.undoToken) {
            let token = session.undoToken
            guard session.undo?.token == token else { return }
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            if session.undo?.token == token {
                session.undo = nil
            }
        }
        // Last, so the dialog card and banners above (which read L08Session) are inside it.
        .environmentObject(session)
    }
}

struct L08PageBody: View {
    let pageID: String
    let state: String
    var clubID: String? = nil
    var params: [String: String] = [:]
    /// The lane's root page, opened from outside: its params are the link's, and it reads no hand-over of the lane
    /// (`L08OpLaunch`, `L08AdminLaunch`), which belongs to pages pushed inside it.
    var root: Bool = false
    @Environment(\.cheinSessionPage) private var sessionPage

    var body: some View {
        // A live page pushed inside this stack keeps the host's screen for every page that is not live yet.
        if let sessionPage, L08Clubs.ownsPage(pageID), !L08Clubs.isLiveNative(pageID) {
            sessionPage(L08Clubs.sessionPath(for: pageID))
        } else {
            page
        }
    }

    @ViewBuilder private var page: some View {
        switch pageID {
        case "club-detail":
            if let live = CheinData.resolve(L08ClubsData.self) {
                L08LiveClubDetail(clubID: clubID, data: live).id(clubID)
            } else {
                ClubDetailPage(state: state, clubID: clubID).id(clubID)
            }
        case "club-members": ClubMembersPage(state: state, clubID: clubID)
        case "club-mine": ClubMinePage(state: state)
        case "club-badges": ClubBadgesPage(state: state, clubID: clubID, handOver: !root)
        case "club-apply": ClubApplyPage(state: state)
        case "club-create": ClubCreatePage(state: state)
        case "club-edit":
            if let admin = CheinData.resolve(L08ClubAdminData.self) {
                L08LiveClubEdit(clubID: clubID, data: admin).id(clubID)
            } else {
                ClubEditPage(state: state)
            }
        case "club-enroll": ClubEnrollPage(state: state, clubID: clubID)
        case "club-join-requests": ClubJoinRequestsPage(state: state, clubID: clubID)
        case "club-roles": ClubRolesPage(state: state, clubID: clubID, root: root, params: params)
        case "club-group-code":
            if let admin = CheinData.resolve(L08ClubAdminData.self) {
                // A topic with no club works too: the code is issued for the theme.
                let topic: String? = L08Launch.pick("topicId", params: params, root: root, handOver: L08AdminLaunch.topicID)
                let activity: String? = L08Launch.pick("activityId", params: params, root: root,
                                                       handOver: L08AdminLaunch.activityID)
                ClubGroupCodePage(state: state, live: L08GroupCodeLive(data: admin, clubID: clubID, topicID: topic,
                                                                       activityID: activity),
                                  handOver: !root)
            } else {
                ClubGroupCodePage(state: state, handOver: !root)
            }
        case "club-notify": ClubNotifyPage(state: state, clubID: clubID, root: root, params: params)
        case "club-transfer": ClubTransferPage(state: state)
        case "club-ai-plan":
            if let admin = CheinData.resolve(L08ClubAdminData.self), admin.offersAIPlan {
                ClubAIPlanPage(state: state, live: L08AIPlanLive(data: admin, clubID: clubID))
            } else {
                L08UnavailablePage()
            }
        case "club-event": ClubEventPage(state: state, clubID: clubID, params: params, strictIDs: root)
        case "club-calendar": ClubCalendarPage(state: state, clubID: clubID)
        case "meetup-checkin": MeetupCheckinPage(state: state, clubID: clubID)
        case "meetup-album": MeetupAlbumPage(state: state, clubID: clubID, params: params)
        default: L08ExternalPage(pageID: pageID, params: params)
        }
    }
}

/// A page this version does not have, opened by a link.
struct L08UnavailablePage: View {
    var body: some View {
        L08Scaffold(title: CheinCopy(zh: "俱乐部", en: "Club"), forceBack: true) {
            L08StateBox(
                symbol: "info.circle",
                title: CheinCopy(zh: "此页面暂不可用", en: "This page isn't available"),
                secondary: CheinCopy(zh: "返回", en: "Back"),
                secondaryBack: true
            )
        }
    }
}

struct L08ExternalPage: View {
    @EnvironmentObject private var session: L08Session
    let pageID: String
    var params: [String: String] = [:]

    var body: some View {
        CheinRoutedPage(id: pageID, params: params) { laneFallback }
    }

    @ViewBuilder private var laneFallback: some View {
        L08Scaffold(title: L08ExternalTitle.title(pageID), forceBack: true) {
            L08StateBox(
                symbol: "info.circle",
                title: CheinCopy(zh: "暂时无法打开", en: "Can’t open this yet"),
                secondary: CheinCopy(zh: "返回", en: "Back"),
                secondaryBack: true
            )
        }
    }
}

enum L08ExternalTitle {
    static func title(_ pageID: String) -> CheinCopy {
        switch pageID {
        case "login": CheinCopy(zh: "登录", en: "Sign in")
        case "clubs": CheinCopy(zh: "俱乐部", en: "Club")
        case "channel": CheinCopy(zh: "频道", en: "Channels")
        case "channel-chat": CheinCopy(zh: "会话", en: "Chat")
        case "friend-profile": CheinCopy(zh: "成员主页", en: "Member profile")
        case "activity-detail": CheinCopy(zh: "活动", en: "Events")
        case "report": CheinCopy(zh: "举报", en: "Report")
        case "appeal": CheinCopy(zh: "申诉", en: "Appeal")
        case "post-detail": CheinCopy(zh: "帖文", en: "Posts")
        case "post-compose": CheinCopy(zh: "发布俱乐部动态", en: "Post a club update")
        case "city-picker": CheinCopy(zh: "切换城市", en: "Switch city")
        case "search": CheinCopy(zh: "搜索", en: "Search")
        case "market": CheinCopy(zh: "通票", en: "Combo pass")
        case "merchant-intro": CheinCopy(zh: "商家", en: "Merchant")
        case "club-event-ops": CheinCopy(zh: "现场名册与核销", en: "On-site roster and redemption")
        case "club-settlement": CheinCopy(zh: "结算与分润", en: "Settlement and revenue share")
        case "club-customers": CheinCopy(zh: "查看客户", en: "View customer")
        case "club-workbench": CheinCopy(zh: "俱乐部管理", en: "Club management")
        case "club-topic-detail": CheinCopy(zh: "项目", en: "Project")
        case "club-governance": CheinCopy(zh: "成员治理", en: "Member governance")
        case "club-checkin": CheinCopy(zh: "核销", en: "Redeem")
        case "publish-template": CheinCopy(zh: "发布玩法模板", en: "Publish game")
        case "publish-topic": CheinCopy(zh: "发布主题", en: "Publish theme")
        // No name of its own: the bar stays empty (the page brings its title, or says it can't be opened).
        default: CheinCopy(zh: "", en: "")
        }
    }
}

extension CheinCopy {
    func line(_ lang: CheinLang) -> String { text(lang) }
}

struct L08PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

private struct L08GlassInModifier: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.92)
            .onAppear {
                withAnimation(CheinMotion.glass) { shown = true }
            }
    }
}

private struct L08PushInModifier: ViewModifier {
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.96)
            .onAppear {
                withAnimation(CheinMotion.push) { shown = true }
            }
    }
}

struct L08HoldModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let lifted: Bool
    @Binding var lock: Bool
    let onHold: () -> Void
    @GestureState private var pressing = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(reduceMotion ? 1 : (lifted ? 1.02 : (pressing ? 0.98 : 1)))
            .animation(reduceMotion ? nil : CheinMotion.press, value: pressing)
            .animation(reduceMotion ? nil : CheinMotion.pop, value: lifted)
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.48, maximumDistance: 8)
                    .updating($pressing) { _, state, _ in
                        state = true
                    }
                    .onEnded { _ in
                        lock = true
                        onHold()
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(400))
                            lock = false
                        }
                    }
            )
    }
}

extension View {
    func l08GlassIn() -> some View { modifier(L08GlassInModifier()) }
    func l08PushIn() -> some View { modifier(L08PushInModifier()) }
    func l08Hold(lifted: Bool, lock: Binding<Bool>, perform: @escaping () -> Void) -> some View {
        modifier(L08HoldModifier(lifted: lifted, lock: lock, onHold: perform))
    }
}

private struct L08RootBack: ViewModifier {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLocalBack) private var localBack

    func body(content: Content) -> some View {
        content.onAppear { session.rootBack = localBack.map { back in { MainActor.assumeIsolated { back() } } } }
    }
}

/// The lane's back for a page with no system back (a stack root that can leave the lane); pushed pages use the system one.
struct L08Back: View {
    let action: () -> Void
    @Environment(\.cheinPushedPage) private var pushed

    init(_ action: @escaping () -> Void) { self.action = action }

    var body: some View {
        if !pushed { CheinBackButton(action: action) }
    }
}


extension View {
    /// MP pages/club/governance promptAndSubmitCase: the member report carries a written reason (required).
    func l08ReportReason(_ person: Binding<L08Person?>, lang: CheinLang, onSubmit: @escaping (L08Person, String) -> Void) -> some View {
        l08ReportReason(person, title: { CheinCopy(zh: "举报 \($0.name.zh)", en: "Report \($0.name.en)") }, lang: lang, onSubmit: onSubmit)
    }

    /// The same required reason for a club, post or event report.
    func l08ReportReason<Item>(_ item: Binding<Item?>, title: @escaping (Item) -> CheinCopy, lang: CheinLang,
                               onSubmit: @escaping (Item, String) -> Void) -> some View {
        modifier(L08ReportReason(item: item, title: title, lang: lang, onSubmit: onSubmit))
    }
}

/// A club-page report waiting for its written reason.
struct L08ReportAsk {
    let title: CheinCopy
    let target: CheinReportTarget?
}

private struct L08ReportReason<Item>: ViewModifier {
    @Binding var item: Item?
    let title: (Item) -> CheinCopy
    let lang: CheinLang
    let onSubmit: (Item, String) -> Void
    @State private var reason = ""

    func body(content: Content) -> some View {
        let shown = Binding(get: { item != nil }, set: { if !$0 { item = nil } })
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        content.alert(
            item.map(title)?.text(lang) ?? "",
            isPresented: shown,
            presenting: item
        ) { target in
            TextField(CheinCopy(zh: "说明事实（必填）", en: "What happened (required)").text(lang), text: $reason, axis: .vertical)
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) { reason = "" }
            Button(CheinCopy(zh: "提交平台", en: "Submit").text(lang)) {
                let text = trimmed
                reason = ""
                onSubmit(target, text)
            }
            .disabled(trimmed.isEmpty)
        }
    }
}
