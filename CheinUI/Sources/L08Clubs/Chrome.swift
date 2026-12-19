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
    @Published var shareClose = 0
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

    func showShare() {
        sharePresented = true
    }

    func closeShare() {
        shareClose += 1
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
    var color: Color = CheinColor.textPrimary

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L08Scaffold<Content: View>: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.l08Root) private var isRoot
    let title: CheinCopy
    var showsTitle: Bool = true
    var formLeave: Bool = false
    var forceBack: Bool = false
    var onBack: (() -> Void)?
    private let content: Content

    init(title: CheinCopy, showsTitle: Bool = true, formLeave: Bool = false, forceBack: Bool = false, onBack: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.showsTitle = showsTitle
        self.formLeave = formLeave
        self.forceBack = forceBack
        self.onBack = onBack
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                // Prototype nav: bare chevron on its own row, large title on the next row (A.pageTitle).
                if forceBack || !isRoot || CheinRoute.hasExit {
                    HStack(spacing: 0) {
                        CheinBackButton {
                            if let onBack {
                                onBack()
                            } else {
                                session.back(fromForm: formLeave)
                            }
                        }
                        Spacer(minLength: CheinSpace.side)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .padding(.horizontal, CheinRadius.xs)
                }
                if showsTitle {
                    L08Text(copy: title, style: .largeTitle, weight: .bold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                }
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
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

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.surface, in: Circle())
            L08Text(copy: title, style: .title2, weight: .bold)
            if let detail {
                L08Text(copy: detail, style: .body, color: CheinColor.textSecondary)
            }
            if let primary {
                CheinButton(
                    primary.text(lang),
                    enabled: primaryEnabled,
                    disabledReason: primaryReason?.text(lang)
                ) {
                    if let onPrimary {
                        onPrimary()
                    } else if primaryBack {
                        session.back()
                    } else if let primaryPage {
                        session.open(primaryPage)
                    }
                }
            }
            if let secondary {
                CheinButton(secondary.text(lang), kind: .secondary) {
                    if secondaryBack {
                        session.back(fromForm: false)
                    } else if let secondaryPage {
                        session.open(secondaryPage)
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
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
                    L08Text(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                }
            }
            Spacer(minLength: CheinSpace.side)
            if let action, let onAction {
                Button(action: onAction) {
                    L08Text(copy: action, style: .subhead, weight: .semibold, color: CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L08SectionTitle: View {
    let copy: CheinCopy
    var body: some View {
        L08Text(copy: copy, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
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
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L08Foot: View {
    let copy: CheinCopy
    var body: some View {
        L08Text(copy: copy, style: .footnote, color: CheinColor.textSecondary)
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
                .foregroundStyle(CheinColor.textPrimary)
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
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.destructive, in: Capsule())
            }
            .buttonStyle(L08PressStyle())
            .disabled(!enabled)
            .cheinHaptic(.light, trigger: taps)
            if !enabled, let reason {
                L08Text(copy: reason, style: .footnote, color: CheinColor.textSecondary)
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
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "分享", en: "Share"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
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
                                L08Text(copy: item.0, style: .caption, color: CheinColor.textSecondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08PressStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.vertical, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground)
    }
}

struct L08DialogCard: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    let dialog: L08Dialog
    @State private var shown = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
                .opacity(shown ? 1 : 0)
                .onTapGesture { session.dialog = nil }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L08Text(copy: dialog.title, style: .title3, weight: .bold)
                if let message = dialog.message {
                    L08Text(copy: message, style: .body, color: CheinColor.textSecondary)
                }
                if dialog.destructive {
                    L08DangerButton(title: dialog.confirmTitle) {
                        session.dialog = nil
                        dialog.onConfirm()
                    }
                } else {
                    CheinButton(dialog.confirmTitle.text(lang), haptic: .light) {
                        session.dialog = nil
                        dialog.onConfirm()
                    }
                }
                if let cancel = dialog.cancelTitle {
                    CheinButton(cancel.text(lang), kind: .secondary) {
                        session.dialog = nil
                    }
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
            .scaleEffect(shown ? 1 : 0.86)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(CheinMotion.pop) { shown = true }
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
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(L08PressStyle())
                }
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.surface, in: Capsule())
                .padding(.horizontal, CheinSpace.side)
            }
            if let toast = session.toast {
                Button {
                    session.toast = nil
                } label: {
                    Text(toast.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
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
    @Environment(\.cheinSessionPage) private var sessionPage
    @StateObject private var session = L08Session()

    public init(pageID: String, state: String = "normal", params: [String: String] = [:]) {
        self.pageID = pageID
        self.clubID = params["id"] ?? params["clubId"]
        self.state = state
    }

    public var body: some View {
        if let sessionPage, !L08Clubs.isLiveNative(pageID) {
            sessionPage(L08Clubs.sessionPath(for: pageID))
        } else {
            preview
        }
    }

    private var preview: some View {
        CheinLaneStack(path: $session.path) {
            L08SwipeBack {
                L08PageBody(pageID: pageID, state: state, clubID: clubID)
            }
            .modifier(L08RootBack())
            .environment(\.l08Root, true)
        } destination: { route in
            L08SwipeBack {
                L08PageBody(pageID: route.pageID, state: route.state, clubID: route.clubID ?? clubID, params: route.params)
            }
            .environment(\.l08Root, false)
        } chrome: { page in
            page
                .background(CheinColor.ground)
                .overlay {
                    if let dialog = session.dialog {
                        L08DialogCard(dialog: dialog)
                            .transition(.opacity)
                    }
                }
                .animation(CheinMotion.pop, value: session.dialog?.id)
                .overlay(alignment: .bottom) {
                    L08Banners()
                }
                .overlay {
                    if session.sharePresented {
                        L08ShareCover()
                    }
                }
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
        case "club-badges": ClubBadgesPage(state: state, clubID: clubID)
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
        case "club-roles": ClubRolesPage(state: state, clubID: clubID)
        case "club-group-code":
            if let admin = CheinData.resolve(L08ClubAdminData.self) {
                ClubGroupCodePage(state: state, live: L08GroupCodeLive(data: admin, clubID: clubID,
                                                                         topicID: L08AdminLaunch.topicID, activityID: L08AdminLaunch.activityID))
            } else {
                ClubGroupCodePage(state: state)
            }
        case "club-notify": ClubNotifyPage(state: state, clubID: clubID)
        case "club-transfer": ClubTransferPage(state: state)
        case "club-ai-plan":
            if let admin = CheinData.resolve(L08ClubAdminData.self) {
                ClubAIPlanPage(state: state, live: L08AIPlanLive(data: admin, clubID: clubID))
            } else {
                ClubAIPlanPage(state: state)
            }
        default: L08ExternalPage(pageID: pageID, params: params)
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
                symbol: "arrow.right.circle",
                title: L08ExternalTitle.title(pageID),
                detail: CheinCopy(zh: "从俱乐部打开了这一页。", en: "Opened from a club."),
                secondary: CheinCopy(zh: "返回", en: "Back"),
                secondaryBack: true
            )
        }
    }
}

enum L08ExternalTitle {
    static func title(_ pageID: String) -> CheinCopy {
        switch pageID {
        case "login": CheinCopy(zh: "登录", en: "Log in")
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
        default: CheinCopy(zh: "已打开", en: "Opened")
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

struct L08SwipeBack<Content: View>: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.l08Root) private var isRoot
    /// Pushed onto a real stack: the system edge swipe pops this page, so the drag below must not pop it again.
    @Environment(\.isPresented) private var systemPops
    @ViewBuilder var content: () -> Content
    @State private var drag: CGFloat = 0
    @State private var width: CGFloat = 1
    @State private var armed = false
    @State private var childHandlesBack = false
    @State private var snapArmed = false
    @State private var snapTick = 0
    @State private var popToken = 0

    var body: some View {
        content()
            .offset(x: drag)
            .cheinHaptic(.selection, trigger: snapTick)
            .background {
                GeometryReader { geo in
                    CheinColor.ground.opacity(0)
                        .onAppear { width = geo.size.width }
                        .onChange(of: geo.size.width) { _, new in width = new }
                }
            }
            .onPreferenceChange(CheinInnerNavigation.self) { childHandlesBack = $0 }
            .simultaneousGesture(edge, including: childHandlesBack || systemPops ? .subviews : .all)
            .l08PushIn()
    }

    private var edge: some Gesture {
        DragGesture(minimumDistance: CheinRadius.s, coordinateSpace: .local)
            .onChanged { value in
                let fromEdge = value.startLocation.x <= CheinSpace.side + CheinRadius.xs
                let horizontal = abs(value.translation.width) > abs(value.translation.height)
                let canPop = !(isRoot && session.path.isEmpty)
                if !armed {
                    guard fromEdge, horizontal, canPop, value.translation.width > 0 else { return }
                    armed = true
                    popToken += 1
                }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = L08Feel.resist(value.translation.width, range: 0...CGFloat.greatestFiniteMagnitude)
                }
                let inZone = value.translation.width > width * 0.5
                if inZone, snapArmed == false {
                    snapArmed = true
                    snapTick += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                let wasArmed = armed
                armed = false
                guard wasArmed else { return }
                let projected = value.predictedEndTranslation.width
                if projected > width * 0.5 {
                    if snapArmed == false { snapTick += 1 }
                    snapArmed = false
                    popToken += 1
                    let token = popToken
                    withAnimation(L08Feel.release(CheinMotion.swipeBackFinish, response: 0.32, dampingFraction: 1, velocity: value.velocity.width)) {
                        drag = width
                    } completion: {
                        guard token == popToken else { return }
                        drag = 0
                        guard !childHandlesBack else { return }
                        session.back()
                    }
                } else {
                    snapArmed = false
                    withAnimation(L08Feel.release(CheinMotion.swipeBackCancel, response: 0.36, dampingFraction: 0.84, velocity: value.velocity.width)) {
                        drag = 0
                    }
                }
            }
    }
}

private struct L08ShareCover: View {
    @EnvironmentObject private var session: L08Session

    var body: some View {
        L08MotionLayer(menu: false, top: true, covered: false, requestClose: session.shareClose, onPop: { _ in
            session.sharePresented = false
        }) {
            L08ShareSheet()
        }
    }
}

struct L08MotionCover<Item: Identifiable, Content: View>: View {
    let items: [Item]
    let menu: (Item) -> Bool
    var fits: (Item) -> Bool = { _ in false }
    let requestClose: Int
    var requestPop: Int = 0
    let pop: (Bool) -> Void
    @ViewBuilder var content: (Item) -> Content

    var body: some View {
        ZStack {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                L08MotionLayer(
                    menu: menu(item),
                    fits: fits(item),
                    top: index == items.count - 1,
                    covered: index < items.count - 1,
                    requestClose: requestClose,
                    requestPop: requestPop,
                    onPop: pop
                ) {
                    content(item)
                }
                .zIndex(Double(index))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct L08MenuDrag<G: Gesture>: ViewModifier {
    let enabled: Bool
    let gesture: G

    @ViewBuilder func body(content: Content) -> some View {
        if enabled {
            content.simultaneousGesture(gesture)
        } else {
            content
        }
    }
}

struct L08MotionLayer<Content: View>: View {
    let menu: Bool
    var fits = false
    let top: Bool
    let covered: Bool
    let requestClose: Int
    var requestPop: Int = 0
    let onPop: (Bool) -> Void
    @ViewBuilder var content: () -> Content

    @State private var revealed = false
    @State private var drag: CGFloat = 0
    @State private var scrim: Double = 0
    @State private var sent = false
    @State private var snapArmed = false
    @State private var snapTick = 0
    @State private var finishToken = 0

    var body: some View {
        GeometryReader { geo in
            let height = max(geo.size.height, 1)
            ZStack(alignment: .bottom) {
                if top {
                    CheinColor.settingsGround
                        .opacity(0.45 * scrim)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { finish(height, closeAll: false) }
                }
                panel(height)
                    .scaleEffect(scale, anchor: .bottom)
                    .animation(CheinMotion.sheet, value: covered)
                    .offset(y: menu ? drag : (revealed ? drag : height))
                    .opacity(menu && !revealed ? 0 : 1)
            }
            .onAppear {
                withAnimation(menu ? CheinMotion.pop : CheinMotion.sheet) {
                    revealed = true
                    scrim = 1
                }
            }
            .onChange(of: covered) { _, isCovered in
                withAnimation(CheinMotion.sheet) {
                    if !isCovered { drag = 0 }
                }
            }
            .onChange(of: requestClose) { _, _ in
                guard top else { return }
                finish(height, closeAll: true)
            }
            .onChange(of: requestPop) { _, _ in
                guard top else { return }
                finish(height, closeAll: false)
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .cheinHaptic(.selection, trigger: snapTick)
    }

    private var scale: CGFloat {
        if covered { return 0.92 }
        if menu && !revealed { return 0.86 }
        return 1
    }

    private func panel(_ height: CGFloat) -> some View {
        VStack(spacing: 0) {
            if !menu {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: CheinSpace.sectionTop, height: CheinRadius.xs)
                    .padding(.top, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                    .gesture(finger(height))
            }
            content()
                .overlay(alignment: .top) {
                    if !menu {
                        CheinColor.ground.opacity(0)
                            .frame(height: CheinSpace.rowHeight)
                            .contentShape(Rectangle())
                            .gesture(finger(height))
                    }
                }
        }
        .frame(maxWidth: .infinity, maxHeight: menu || fits ? nil : height * 0.92, alignment: .top)
        .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.sheet))
        .padding(.horizontal, menu ? CheinSpace.side : 0)
        .padding(.bottom, menu ? CheinSpace.sectionTop : 0)
        .modifier(L08MenuDrag(enabled: menu, gesture: finger(height)))
    }

    private func finger(_ height: CGFloat) -> some Gesture {
        // The grabber moves with the panel. Measure travel in screen coordinates.
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .global)
            .onChanged { value in
                guard top else { return }
                if sent {
                    finishToken += 1
                    sent = false
                }
                let raw = value.translation.height
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = L08Feel.resist(raw, range: 0...CGFloat.greatestFiniteMagnitude)
                    if !menu {
                        let sheetHeight = height * 0.92
                        scrim = max(0, 1 - Double(max(drag, 0) / sheetHeight))
                    }
                }
                let sheetHeight = menu ? height : height * 0.92
                let inZone = raw > sheetHeight * (menu ? 0.5 : 0.45)
                if inZone, snapArmed == false {
                    snapArmed = true
                    snapTick += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                guard top else { return }
                let projected = value.predictedEndTranslation.height
                let sheetHeight = menu ? height : height * 0.92
                let limit = sheetHeight * (menu ? 0.5 : 0.45)
                if projected > limit {
                    if snapArmed == false { snapTick += 1 }
                    snapArmed = false
                    finish(height, closeAll: false, velocity: value.velocity.height)
                } else {
                    snapArmed = false
                    let fallback = menu ? CheinMotion.pop : CheinMotion.sheet
                    let response = menu ? 0.36 : 0.33
                    let damping = menu ? 0.78 : 1.0
                    withAnimation(L08Feel.release(fallback, response: response, dampingFraction: damping, velocity: value.velocity.height)) {
                        drag = 0
                        scrim = 1
                    }
                }
            }
    }

    private func finish(_ height: CGFloat, closeAll: Bool, velocity: CGFloat = 0) {
        guard top else { return }
        finishToken += 1
        let token = finishToken
        sent = true
        let fallback = menu ? CheinMotion.pop : CheinMotion.sheet
        let response = menu ? 0.36 : 0.33
        let damping = menu ? 0.78 : 1.0
        withAnimation(L08Feel.release(fallback, response: response, dampingFraction: damping, velocity: velocity)) {
            revealed = false
            scrim = 0
            if !menu { drag = height }
        } completion: {
            guard token == finishToken else { return }
            onPop(closeAll)
        }
    }
}
