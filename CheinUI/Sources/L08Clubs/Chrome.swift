import SwiftUI
import CheinDesign

struct L08Route: Hashable {
    let pageID: String
    let state: String

    init(pageID: String, state: String = "normal") {
        self.pageID = CheinLink.to(pageID)
        self.state = state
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

    func open(_ pageID: String, state: String = "normal") {
        path.append(L08Route(pageID: pageID, state: state))
    }

    func back(fromForm: Bool = false) {
        if fromForm {
            toast = nil
        }
        guard !path.isEmpty else { return }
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
    private let content: Content

    init(title: CheinCopy, showsTitle: Bool = true, formLeave: Bool = false, forceBack: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.showsTitle = showsTitle
        self.formLeave = formLeave
        self.forceBack = forceBack
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if showsTitle || forceBack || !isRoot {
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        if forceBack || !isRoot {
                            CheinBackButton {
                                session.back(fromForm: formLeave)
                            }
                        }
                        if showsTitle {
                            L08Text(copy: title, style: .largeTitle, weight: .bold)
                        }
                        Spacer(minLength: CheinSpace.side)
                    }
                    .padding(.horizontal, showsTitle ? CheinSpace.side : 0)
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
                .buttonStyle(.plain)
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
        .buttonStyle(.plain)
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
            .buttonStyle(.plain)
            .disabled(!enabled)
            .cheinHaptic(.warning, trigger: taps)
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
                            session.sharePresented = false
                            session.say(item.2)
                        } label: {
                            VStack(spacing: CheinSpace.cardGap) {
                                Image(systemName: item.1)
                                    .font(.chein(.title3, weight: .semibold))
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(.ultraThinMaterial, in: Circle())
                                L08Text(copy: item.0, style: .caption, color: CheinColor.textSecondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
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

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()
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
                    CheinButton(dialog.confirmTitle.text(lang), haptic: .success) {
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
                    .buttonStyle(.plain)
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
                }
                .buttonStyle(.plain)
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }
}

public struct L08Screen: View {
    private let pageID: String
    private let state: String
    @StateObject private var session = L08Session()

    public init(pageID: String, state: String = "normal") {
        self.pageID = pageID
        self.state = state
    }

    public var body: some View {
        NavigationStack(path: $session.path) {
            L08PageBody(pageID: pageID, state: state)
                .navigationDestination(for: L08Route.self) { route in
                    L08PageBody(pageID: route.pageID, state: route.state)
                        .environment(\.l08Root, false)
                }
        }
        .environmentObject(session)
        .environment(\.l08Root, true)
        .background(CheinColor.ground)
        .overlay {
            if let dialog = session.dialog {
                L08DialogCard(dialog: dialog)
            }
        }
        .overlay(alignment: .bottom) {
            L08Banners()
        }
        .sheet(isPresented: $session.sharePresented) {
            L08ShareSheet()
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .task(id: session.undoToken) {
            let token = session.undoToken
            guard session.undo?.token == token else { return }
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            if session.undo?.token == token {
                session.undo = nil
            }
        }
    }
}

struct L08PageBody: View {
    let pageID: String
    let state: String

    var body: some View {
        switch pageID {
        case "club-detail": ClubDetailPage(state: state)
        case "club-members": ClubMembersPage(state: state)
        case "club-mine": ClubMinePage(state: state)
        case "club-badges": ClubBadgesPage(state: state)
        case "club-apply": ClubApplyPage(state: state)
        case "club-create": ClubCreatePage(state: state)
        case "club-edit": ClubEditPage(state: state)
        case "club-enroll": ClubEnrollPage(state: state)
        case "club-join-requests": ClubJoinRequestsPage(state: state)
        case "club-roles": ClubRolesPage(state: state)
        case "club-group-code": ClubGroupCodePage(state: state)
        case "club-notify": ClubNotifyPage(state: state)
        case "club-transfer": ClubTransferPage(state: state)
        case "club-ai-plan": ClubAIPlanPage(state: state)
        default: L08ExternalPage(pageID: pageID)
        }
    }
}

struct L08ExternalPage: View {
    @EnvironmentObject private var session: L08Session
    let pageID: String

    var body: some View {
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
