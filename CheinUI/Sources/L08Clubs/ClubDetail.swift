import SwiftUI
import CheinDesign

enum L08DetailSheet: Identifiable {
    case settings
    case welcomeNote
    case applyJoin
    case welcome
    case quit
    case postMenu(String)
    case history
    case editPost(String)
    case sort
    case scan
    case openSession
    case publish
    case coop
    case poster
    case photo(save: Bool)
    case projectTools
    case sessionTools
    case eventMenu(String)
    case createTheme
    case repost(String)
    case holdPost(String)
    case holdEvent(String)
    case posterShare
    case photoMore

    var id: String {
        switch self {
        case .settings: return "settings"
        case .welcomeNote: return "welcomeNote"
        case .applyJoin: return "applyJoin"
        case .welcome: return "welcome"
        case .quit: return "quit"
        case .postMenu(let id): return "post-\(id)"
        case .history: return "history"
        case .editPost(let id): return "edit-\(id)"
        case .sort: return "sort"
        case .scan: return "scan"
        case .openSession: return "openSession"
        case .publish: return "publish"
        case .coop: return "coop"
        case .poster: return "poster"
        case .photo(let save): return save ? "photo-save" : "photo-view"
        case .projectTools: return "projectTools"
        case .sessionTools: return "sessionTools"
        case .eventMenu(let id): return "event-\(id)"
        case .createTheme: return "createTheme"
        case .repost(let id): return "repost-\(id)"
        case .holdPost(let id): return "hold-post-\(id)"
        case .holdEvent(let id): return "hold-event-\(id)"
        case .posterShare: return "posterShare"
        case .photoMore: return "photoMore"
        }
    }

    var isMenu: Bool {
        switch self {
        case .postMenu, .eventMenu, .repost, .projectTools, .sessionTools, .holdPost, .holdEvent, .posterShare, .photoMore:
            return true
        default:
            return false
        }
    }
}

private struct L08ScrollOffset: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct ClubDetailPage: View {
    @EnvironmentObject private var session: L08Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l08Root) private var isRoot

    let state: String
    @State private var roleState: String
    @State private var tab: Int
    @State private var posts: [L08Post]
    @State private var postsFailed: Bool
    @State private var eventsHidden: Bool
    @State private var sortIndex: Int
    @State private var welcomeOverride: String?
    @State private var welcomeDraft = ""
    @State private var sheetPile: [L08DetailSheet] = []
    @State private var sheetClose = 0
    @State private var sheetPop = 0
    @State private var holdLock = false
    @State private var holdPulse = 0

    private var sheet: L08DetailSheet? {
        get { sheetPile.last }
        nonmutating set {
            if let newValue {
                guard sheetPile.last?.id != newValue.id else { return }
                let motion = newValue.isMenu ? CheinMotion.pop : CheinMotion.sheet
                withAnimation(motion) {
                    sheetPile.append(newValue)
                }
            } else if !sheetPile.isEmpty {
                sheetClose += 1
            }
        }
    }

    private func popSheet() {
        sheetPop += 1
    }

    private func holdingPost(_ id: String) -> Bool {
        sheetPile.contains { item in
            if case .holdPost(let held) = item { return held == id }
            return false
        }
    }

    private func holdingEvent(_ id: String) -> Bool {
        sheetPile.contains { item in
            if case .holdEvent(let held) = item { return held == id }
            return false
        }
    }
    @State private var applyText = ""
    @State private var editBuffer = ""
    @State private var commentDraft = ""
    @State private var openComments: Set<String> = []
    @State private var folds: Set<String> = []
    @State private var merchantQuery = ""
    @State private var publicClub = true
    @State private var merchantOpen = true
    @State private var membersPost = true
    @State private var noticeHidden = false
    @State private var followed: Set<String> = []
    @State private var expanded: Set<String> = []
    @State private var joinHidden = false
    @State private var lastScroll: CGFloat = 0
    @State private var leadApplied = false
    @State private var leadBusy = false
    @State private var themeName = ""
    @State private var themeFont = 0
    @State private var themeColor = 0
    @State private var posterStyle = 0
    @State private var sealTaps = 0
    @State private var joinPhase = 0
    @State private var reposted: Set<String> = []
    @State private var bannedMembers: Set<String> = []
    @State private var removedMembers: Set<String> = []
    @State private var highlight: String?

    init(state: String) {
        self.state = state
        let role = L08Role(state: state)
        _roleState = State(initialValue: state)
        _tab = State(initialValue: role.defaultTab)
        _posts = State(initialValue: L08Data.posts())
        _postsFailed = State(initialValue: state == "posts-error")
        _eventsHidden = State(initialValue: state == "events-empty")
        _sortIndex = State(initialValue: 0)
    }

    private var welcomeText: String { welcomeOverride ?? club.welcome.text(lang) }

    private var role: L08Role { L08Role(state: roleState) }
    private var club: L08Club { L08Data.club(for: roleState) }
    private var terminal: Bool {
        ["loading", "error", "signed-out", "gone", "dissolved"].contains(state)
    }

    var body: some View {
        Group {
            switch state {
            case "loading":
                loading
            case "error":
                L08StateBox(
                    symbol: "wifi.exclamationmark",
                    title: CheinCopy(zh: "俱乐部没能打开", en: "Couldn't open the club"),
                    detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."),
                    primary: L08Strings.back,
                    primaryBack: true
                )
            case "signed-out":
                L08StateBox(
                    symbol: "person",
                    title: CheinCopy(zh: "登录后查看俱乐部", en: "Log in to view clubs"),
                    primary: CheinCopy(zh: "登录", en: "Log in"),
                    primaryPage: CheinLink.to("login")
                )
            case "gone":
                L08StateBox(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "分享链接已失效", en: "Share link has expired"),
                    detail: CheinCopy(zh: "俱乐部已解散或分享已过期", en: "Club disbanded or share link expired"),
                    primary: L08Strings.back,
                    primaryBack: true
                )
            case "dissolved":
                dissolved
            case "normal", "guest", "guest-review", "pending", "rejected", "owner", "admin", "posts-empty", "posts-error", "events-empty", "offline":
                content
            default:
                content
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
        .cheinHaptic(.medium, trigger: holdPulse)
        .overlay {
            if !sheetPile.isEmpty {
                L08MotionCover(
                    items: sheetPile,
                    menu: { $0.isMenu },
                    requestClose: sheetClose,
                    requestPop: sheetPop,
                    pop: { closeAll in
                        if closeAll {
                            sheetPile.removeAll()
                        } else if !sheetPile.isEmpty {
                            sheetPile.removeLast()
                        }
                    }
                ) { item in
                    sheetBody(item)
                }
                .scaleEffect(session.sharePresented ? 0.92 : 1)
                .animation(CheinMotion.sheet, value: session.sharePresented)
            }
        }
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.sectionTop)
            RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight)
            RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinSpace.fieldHeight)
        }
        .padding(CheinSpace.side)
    }

    private var dissolved: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinSpace.sectionTop)
                .accessibilityLabel(Text(CheinCopy(zh: "俱乐部封面（已解散）", en: "Club cover (disbanded)").text(lang)))
                .overlay(alignment: .topLeading) {
                    if !isRoot { CheinBackButton { session.back() } }
                }
            L08StateBox(
                symbol: "info.circle",
                title: CheinCopy(zh: "外滩夜行俱乐部 已解散", en: "Bund Night Walk Club disbanded"),
                detail: CheinCopy(
                    zh: "主理人在 12 月 8 日解散了这个俱乐部。历史帖文和活动记录仍可查看，频道已变为只读。",
                    en: "The host disbanded this club on Dec 8. Past posts and event history are still viewable, and channels are now read-only."
                ),
                primary: CheinCopy(zh: "查看只读频道", en: "View read-only channel"),
                primaryPage: CheinLink.to("channel-chat"),
                secondary: CheinCopy(zh: "发现其他俱乐部", en: "Discover other clubs"),
                secondaryPage: CheinLink.to("clubs")
            )
        }
    }

    private var content: some View {
        ScrollViewReader { proxy in
        List {
            if state == "offline" {
                Section { L08InlineNote(title: L08Strings.offline) }
            }
            Section { hero }
            Section { tabs }
            if role.manage {
                Section { managerBar }
            }
            Section { pane }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .listRowSeparator(.hidden)
        .background(CheinColor.ground)
        .coordinateSpace(name: "club-detail")
        .safeAreaInset(edge: .bottom) {
            if tab == 2 && !role.joined && !joinHidden {
                joinBar
            }
        }
        .onPreferenceChange(L08ScrollOffset.self) { y in
            let scrollingDown = y < lastScroll - CheinSpace.cardGap
            if tab == 2 && !role.joined {
                if scrollingDown && y < -(CheinSpace.rowHeight + CheinSpace.fieldHeight) {
                    joinHidden = true
                } else if y > lastScroll + CheinSpace.cardGap {
                    joinHidden = false
                }
            } else {
                joinHidden = false
            }
            lastScroll = y
        }
        .onChange(of: highlight) { _, id in
            guard let id, tab == 0 else { return }
            Task { @MainActor in
                withAnimation(CheinMotion.push) {
                    proxy.scrollTo(id, anchor: .center)
                }
            }
        }
        .toolbar {
            if role.manage && !terminal {
                ToolbarItem(placement: .topBarTrailing) {
                    L08IconButton(symbol: "gearshape", label: CheinCopy(zh: "打开设置", en: "Open Settings")) {
                        sheet = .settings
                    }
                }
            }
        }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ZStack(alignment: .topLeading) {
                Button {
                    sheet = .photo(save: false)
                } label: {
                    RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.sectionTop)
                        .overlay {
                            Image(systemName: "photo")
                                .font(.chein(.title2))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(club.name.text(lang)))
                .background(
                    GeometryReader { geo in
                        CheinColor.ground.preference(
                            key: L08ScrollOffset.self,
                            value: geo.frame(in: .named("club-detail")).minY
                        )
                    }
                )
                if !isRoot {
                    CheinBackButton { session.back() }
                }
            }
            HStack(alignment: .center, spacing: CheinSpace.side) {
                Button {
                    sheet = .photo(save: false)
                } label: {
                    Image(systemName: "person.3.fill")
                        .font(.chein(.title3))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(club.name.text(lang)))
                L08Text(copy: club.name, style: .title3, weight: .bold)
                Spacer(minLength: CheinSpace.side)
                L08IconButton(symbol: "square.and.arrow.up", label: CheinCopy(zh: "分享俱乐部", en: "Share club")) {
                    session.showShare()
                }
                if role.joined && !role.owner {
                    L08IconButton(symbol: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                        sheet = .postMenu("club-more")
                    }
                }
            }
            L08Text(
                copy: CheinCopy(
                    zh: "\(club.type.zh) · \(club.members) 名成员",
                    en: "\(club.type.en) · \(club.members) members"
                ),
                style: .subhead,
                color: CheinColor.textSecondary
            )
            HStack(spacing: CheinSpace.side) {
                L08Text(copy: club.policy, style: .subhead, color: CheinColor.textSecondary)
                Button {
                    session.open(CheinLink.to("channel"))
                } label: {
                    L08Text(copy: CheinCopy(zh: "进入频道", en: "Open channel"), style: .subhead, weight: .semibold)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "进入\(club.name.zh)频道", en: "Open the \(club.name.en) channel").text(lang)))
            }
            if state == "rejected" {
                L08Text(
                    copy: CheinCopy(
                        zh: "申请未通过：本月名额已满，下月初再来吧",
                        en: "Application not approved: this month’s spots are full, try again early next month"
                    ),
                    style: .footnote,
                    color: CheinColor.warning
                )
            }
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinColor.ground)
        .padding(.horizontal, CheinSpace.side)
    }

    private var tabs: some View {
        let labels = [L08Strings.posts, L08Strings.events, L08Strings.overview] + (role.manage ? [L08Strings.manage] : [])
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.side) {
                ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                    Button {
                        tab = index
                        if index != 2 { joinHidden = false }
                    } label: {
                        VStack(spacing: CheinSpace.cardGap) {
                            Text(label.text(lang))
                                .font(.chein(.subhead, weight: tab == index ? .bold : .semibold))
                                .foregroundStyle(tab == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            Capsule()
                                .fill(tab == index ? CheinColor.textPrimary : CheinColor.ground)
                                .frame(width: CheinSpace.sectionTop, height: CheinRadius.xs)
                        }
                        .frame(minWidth: lang == .en ? CheinSpace.rowHeight + CheinSpace.side : CheinSpace.cta + CheinSpace.side)
                    }
                    .buttonStyle(L08PressStyle())
                    .accessibilityAddTraits(tab == index ? .isSelected : [])
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .frame(minHeight: CheinHit.minimum)
        .overlay(alignment: .bottom) {
            Divider()
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinColor.ground)
    }

    private var managerBar: some View {
        HStack(spacing: CheinSpace.side) {
            managerLink(CheinCopy(zh: "入会申请", en: "Join request"), symbol: "person.badge.plus", badge: "3", page: CheinLink.to("club-join-requests"))
            managerLink(CheinCopy(zh: "频道管理", en: "Channel management"), symbol: "number", badge: nil, page: CheinLink.to("channel"))
            if role.owner {
                managerLink(CheinCopy(zh: "转让", en: "Transfer"), symbol: "arrow.left.arrow.right", badge: nil, page: CheinLink.to("club-transfer"))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "管理", en: "Manage").text(lang)))
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinColor.ground)
    }

    private func managerLink(_ title: CheinCopy, symbol: String, badge: String?, page: String) -> some View {
        Button {
            session.open(CheinLink.to(page))
        } label: {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .semibold))
                L08Text(copy: title, style: .caption, weight: .semibold)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Text(badge)
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.cardGap)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinSpace.cardGap)
                        .background(CheinColor.sealInk, in: Capsule())
                }
            }
        }
        .buttonStyle(L08PressStyle())
    }

    @ViewBuilder private var pane: some View {
        switch tab {
        case 1: eventsPane
        case 2: overviewPane
        case 3: managePane
        default: postsPane
        }
    }

    @ViewBuilder private var postsPane: some View {
        if postsFailed {
            if role.joined { composerRow }
            L08StateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "帖文加载失败", en: "Couldn't load post"),
                detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."),
                primary: L08Strings.retry,
                onPrimary: { postsFailed = false }
            )
            .listRowInsets(EdgeInsets())
            .listRowBackground(CheinColor.ground)
        } else if state == "posts-empty" {
            if role.joined { composerRow }
            L08StateBox(
                symbol: "bubble.left",
                title: CheinCopy(zh: "暂无帖文", en: "No posts yet"),
                detail: role.joined ? nil : CheinCopy(zh: "入会后可发布", en: "Can publish after joining")
            )
            .listRowInsets(EdgeInsets())
            .listRowBackground(CheinColor.ground)
        } else {
            if let notice = posts.first(where: { $0.notice }), !noticeHidden {
                noticeRow(notice)
            }
            if role.joined { composerRow }
            ForEach(posts) { post in
                postCard(post)
                    .id(post.id)
                    .swipeActions {
                        if role.manage || post.mine {
                            Button(role: .destructive) {
                                swipeDelete(post)
                            } label: {
                                Text(CheinCopy(zh: "删除", en: "Delete").text(lang))
                            }
                        }
                    }
            }
        }
    }

    private var composerRow: some View {
        Button {
            session.open(CheinLink.to("post-compose"))
        } label: {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L08Text(copy: CheinCopy(zh: "探索者", en: "Explorer"), style: .subhead, weight: .semibold)
                    L08Text(copy: CheinCopy(zh: "有什么新鲜事？", en: "What's new?"), style: .footnote, color: CheinColor.textSecondary)
                    L08Text(copy: CheinCopy(zh: "有什么新鲜好玩的分享吗？", en: "Got something fun and fresh to share?"), style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "发布帖文", en: "publish your post").text(lang)))
        .accessibilityHint(Text(CheinCopy(zh: "发布俱乐部动态", en: "Post a club update").text(lang)))
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinColor.ground)
        .padding(.horizontal, CheinSpace.side)
    }

    private func noticeRow(_ notice: L08Post) -> some View {
        Button {
            tab = 0
            highlight = notice.id
        } label: {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                Image(systemName: "pin.fill")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.warning)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                L08Text(copy: notice.text, style: .subhead)
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L08PressStyle())
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinColor.ground)
        .padding(.horizontal, CheinSpace.side)
    }

    private func postCard(_ post: L08Post) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                Button { session.open(CheinLink.to("friend-profile")) } label: {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .overlay(alignment: .bottomTrailing) {
                    if !post.mine {
                        Button {
                            guard !holdLock else { return }
                            if followed.contains(post.id) {
                                followed.remove(post.id)
                                session.say(CheinCopy(zh: "已取消关注", en: "Unfollowed"))
                            } else {
                                followed.insert(post.id)
                                session.say(CheinCopy(zh: "已关注", en: "Following"))
                            }
                        } label: {
                            Image(systemName: followed.contains(post.id) ? "checkmark" : "plus")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(followed.contains(post.id) ? CheinColor.textPrimary : CheinColor.primaryText)
                                .padding(CheinRadius.xs)
                                .background(followed.contains(post.id) ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Circle())
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .bottomTrailing)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(L08PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "关注 \(post.author.zh)", en: "Follow \(post.author.en)").text(lang)))
                    }
                }
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    HStack {
                        Button {
                            guard !holdLock else { return }
                            session.open(CheinLink.to("friend-profile"))
                        } label: {
                            L08Text(copy: post.author, style: .body, weight: .semibold)
                        }
                        .buttonStyle(L08PressStyle())
                        if post.notice {
                            L08Text(copy: CheinCopy(zh: "公告", en: "Announcements"), style: .caption, weight: .semibold, color: CheinColor.warning)
                        }
                        L08Text(
                            copy: CheinCopy(
                                zh: post.when.zh + (post.edited ? " · 已编辑" : ""),
                                en: post.when.en + (post.edited ? " · Edited" : "")
                            ),
                            style: .footnote,
                            color: CheinColor.textTertiary
                        )
                        Spacer(minLength: CheinSpace.side)
                        L08IconButton(symbol: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                            guard !holdLock else { return }
                            sheet = .postMenu(post.id)
                        }
                    }
                    Button {
                        guard !holdLock else { return }
                        if expanded.contains(post.id) { expanded.remove(post.id) } else { expanded.insert(post.id) }
                    } label: {
                        Text(post.body(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(L08PressStyle())
                    if post.showsImage {
                        RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                            .fill(CheinColor.secondaryFill)
                            .frame(height: CheinSpace.rowHeight + CheinSpace.sectionTop)
                            .overlay {
                                Image(systemName: post.symbol)
                                    .font(.chein(.title2))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) { toggleLike(post) }
                            .onTapGesture(count: 1) {
                                guard !holdLock else { return }
                                sheet = .photo(save: true)
                            }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
                    }
                }
            }
            HStack(spacing: CheinSpace.side) {
                Button {
                    guard !holdLock else { return }
                    toggleLike(post)
                } label: {
                    Label("\(post.likes)", systemImage: post.liked ? "heart.fill" : "heart")
                        .font(.chein(.subhead))
                        .foregroundStyle(post.liked ? CheinColor.sealInk : CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "赞", en: "Like").text(lang)))
                Button {
                    guard !holdLock else { return }
                    if openComments.contains(post.id) { openComments.remove(post.id) } else { openComments.insert(post.id) }
                } label: {
                    Label("\(post.comments.count)", systemImage: "bubble.left")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "回复", en: "Reply").text(lang)))
                Button {
                    guard !holdLock else { return }
                    if reposted.contains(post.id) {
                        reposted.remove(post.id)
                        session.say(CheinCopy(zh: "已取消转发", en: "Repost canceled"))
                    } else {
                        reposted.insert(post.id)
                        sheet = .repost(post.id)
                    }
                } label: {
                    Label("\(post.reposts + (reposted.contains(post.id) ? 1 : 0))", systemImage: "arrow.2.squarepath")
                        .font(.chein(.subhead))
                        .foregroundStyle(reposted.contains(post.id) ? CheinColor.success : CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "转发", en: "Repost").text(lang)))
                Button {
                    guard !holdLock else { return }
                    session.showShare()
                } label: {
                    Label("\(post.shares)", systemImage: "square.and.arrow.up")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityLabel(Text(L08Strings.share.text(lang)))
                Button {
                    guard !holdLock else { return }
                    session.open(CheinLink.to("post-detail"))
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "查看详情", en: "View details").text(lang)))
            }
            if openComments.contains(post.id) {
                comments(for: post)
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .l08PushIn()
        .l08Hold(lifted: holdingPost(post.id), lock: $holdLock) {
            holdPulse += 1
            sheet = .holdPost(post.id)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinColor.ground)
    }

    private func comments(for post: L08Post) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if post.comments.isEmpty {
                L08Text(copy: CheinCopy(zh: "还没有评论，来抢沙发", en: "No comments yet. Be the first"), style: .footnote, color: CheinColor.textSecondary)
            }
            ForEach(post.comments) { comment in
                HStack(alignment: .firstTextBaseline) {
                    (
                        Text(comment.author.text(lang) + "：")
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                        + Text(comment.text.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                    )
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: CheinSpace.side)
                    if comment.mine || role.manage {
                        Button {
                            confirmDeleteComment(postID: post.id, comment: comment)
                        } label: {
                            Text(CheinCopy(zh: "删除", en: "Delete").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.destructive)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08PressStyle())
                    }
                    if !comment.mine {
                        Button {
                            session.ask(L08Dialog(
                                title: CheinCopy(zh: "举报评论", en: "Report comment"),
                                message: CheinCopy(zh: "确认举报？平台将尽快处理。", en: "Confirm report? The platform will handle it soon."),
                                confirmTitle: CheinCopy(zh: "举报", en: "Report"),
                                cancelTitle: L08Strings.cancel,
                                destructive: true,
                                onConfirm: { session.say(L08Strings.reported) }
                            ))
                        } label: {
                            Text(CheinCopy(zh: "举报", en: "Report").text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08PressStyle())
                    }
                }
            }
            if role.joined {
                HStack {
                    CheinField(CheinCopy(zh: "写评论…", en: "Write a comment…").text(lang), text: $commentDraft)
                    Button {
                        sendComment(post)
                    } label: {
                        Text(CheinCopy(zh: "发送", en: "Send").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(L08PressStyle())
                }
            } else {
                L08Text(copy: CheinCopy(zh: "加入俱乐部后可评论", en: "Join the club to comment"), style: .footnote, color: CheinColor.textTertiary)
            }
        }
    }

    @ViewBuilder private var eventsPane: some View {
        if role.owner {
            HStack {
                Spacer()
                Button {
                    sheet = .publish
                } label: {
                    L08Text(copy: CheinCopy(zh: "发布主题", en: "Publish theme"), style: .subhead, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(CheinColor.ground)
            .padding(.horizontal, CheinSpace.side)
        }
        if eventsHidden || club.topics == 0 {
            L08StateBox(
                symbol: "calendar",
                title: CheinCopy(zh: "暂时俱乐部还没有活动", en: "This club has no events yet"),
                primary: role.owner ? CheinCopy(zh: "发布主题", en: "Publish theme") : nil,
                onPrimary: role.owner ? { sheet = .publish } : nil
            )
            .listRowInsets(EdgeInsets())
            .listRowBackground(CheinColor.ground)
        } else {
            ForEach(L08Data.events) { event in
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    ZStack(alignment: .topLeading) {
                        Rectangle()
                            .fill(CheinColor.secondaryFill)
                            .frame(maxWidth: .infinity)
                            .frame(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.cta + CheinSpace.sectionTop)
                            .overlay {
                                LinearGradient(
                                    colors: [CheinColor.surface, CheinColor.ground],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                            .overlay {
                                Image(systemName: "photo")
                                    .font(.chein(.title2))
                                    .foregroundStyle(CheinColor.textPrimary)
                            }
                        HStack(spacing: CheinRadius.s) {
                            Circle()
                                .fill(event.live ? CheinColor.success : CheinColor.textTertiary)
                                .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                            Text(event.tag.text(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Capsule())
                        .l08GlassIn()
                        .padding(CheinSpace.side)
                        VStack(alignment: .leading, spacing: CheinRadius.s) {
                            Text(event.name.text(lang))
                                .font(.chein(.title3, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: CheinRadius.s) {
                                Image(systemName: "mappin")
                                    .font(.chein(.caption))
                                Text(CheinCopy(zh: "\(event.address.zh) · \(event.category.zh)", en: "\(event.address.en) · \(event.category.en)").text(lang))
                                    .font(.chein(.footnote))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .foregroundStyle(CheinColor.textSecondary)
                        }
                        .padding(CheinSpace.side)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        guard !holdLock else { return }
                        session.open(CheinLink.to("activity-detail"))
                    }
                    .overlay(alignment: .topTrailing) {
                        if role.joined && !role.owner {
                            L08IconButton(symbol: "ellipsis", label: CheinCopy(zh: "\(event.name.zh) 更多操作", en: "More actions for \(event.name.en)")) {
                                guard !holdLock else { return }
                                sheet = .eventMenu(event.id)
                            }
                        }
                    }
                    .accessibilityLabel(Text(event.name.text(lang)))
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        eventStat(event.signup, CheinCopy(zh: "已报名", en: "Signed up"))
                        if !event.stations.isEmpty {
                            eventStat(event.stations, CheinCopy(zh: "个节点", en: "nodes"))
                        }
                        if !event.km.isEmpty {
                            HStack(spacing: CheinRadius.s) {
                                Text(CheinCopy(zh: "路线", en: "Route").text(lang))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                                Text(event.km)
                                    .font(.chein(.subhead, weight: .bold))
                                    .foregroundStyle(CheinColor.textPrimary)
                            }
                        }
                        Spacer(minLength: CheinSpace.side)
                        if role.manage {
                            Button {
                                session.open(CheinLink.to("club-group-code"), state: "ready")
                            } label: {
                                Text(CheinCopy(zh: "出示团码", en: "Show group code").text(lang))
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinHit.minimum)
                                    .background(CheinColor.secondaryFill, in: Capsule())
                            }
                            .buttonStyle(L08PressStyle())
                        }
                    }
                    .padding(CheinSpace.side)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .l08PushIn()
                .l08Hold(lifted: holdingEvent(event.id), lock: $holdLock) {
                    holdPulse += 1
                    sheet = .holdEvent(event.id)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(CheinColor.ground)
            }
        }
    }

    private var overviewPane: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: club.intro.zh.isEmpty ? CheinCopy(zh: "暂无简介", en: "No bio yet") : club.intro, style: .body, color: CheinColor.textSecondary)
            HStack(spacing: CheinSpace.side) {
                fact(club.leader, CheinCopy(zh: "主理人", en: "Host")) { session.open(CheinLink.to("friend-profile")) }
                fact(club.type, CheinCopy(zh: "俱乐部类型", en: "Club type")) {
                    session.say(CheinCopy(zh: "俱乐部类型：\(club.type.zh)", en: "Club type: \(club.type.en)"))
                }
                fact(club.city, CheinCopy(zh: "所在城市", en: "City")) { session.open(CheinLink.to("city-picker")) }
            }
            if role.joined {
                Button { session.open(CheinLink.to("club-badges"), state: role.owner ? "normal" : "member") } label: {
                    HStack {
                        Image(systemName: "star")
                        L08Text(copy: CheinCopy(zh: "俱乐部勋章", en: "Club badges"), style: .body, weight: .semibold)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L08PressStyle())
                HStack {
                    L08Text(copy: CheinCopy(zh: "成员 · \(club.members)", en: "Members · \(club.members)"), style: .subhead, color: CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    if role.manage {
                        Button { session.showShare() } label: {
                            L08Text(copy: CheinCopy(zh: "邀请成员", en: "Invite members"), style: .subhead, weight: .semibold)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08PressStyle())
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CheinSpace.side) {
                        ForEach(L08Data.people.prefix(4)) { person in
                            Button { session.open(CheinLink.to("friend-profile")) } label: {
                                VStack {
                                    Image(systemName: person.symbol)
                                        .font(.chein(.title2))
                                        .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    L08Text(copy: person.name, style: .caption)
                                    if person.role == "owner" {
                                        L08Text(copy: L08Strings.host, style: .caption, color: CheinColor.textSecondary)
                                    } else if person.role == "admin" {
                                        L08Text(copy: L08Strings.admin, style: .caption, color: CheinColor.textSecondary)
                                    }
                                }
                                .frame(minWidth: CheinHit.minimum)
                            }
                            .buttonStyle(L08PressStyle())
                            .foregroundStyle(CheinColor.textPrimary)
                            .accessibilityLabel(Text(CheinCopy(zh: "打开成员主页", en: "Open member profile").text(lang)))
                        }
                        Button { session.open(CheinLink.to("club-members"), state: role.manage ? "manage" : "normal") } label: {
                            VStack {
                                Text("+\(max(club.members - 4, 0))")
                                    .font(.chein(.title3, weight: .bold))
                                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                                    .background(CheinColor.secondaryFill, in: Circle())
                            }
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L08PressStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityLabel(Text(CheinCopy(zh: "查看全部成员", en: "View all members").text(lang)))
                    }
                }
                if role.manage {
                    VStack(spacing: 0) {
                        ForEach(L08Data.people.prefix(4).filter { !removedMembers.contains($0.id) }) { person in
                            overviewMember(person)
                        }
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
            } else {
                locked(club.joinPolicy == 1
                    ? CheinCopy(zh: "通过审核后可看成员名单", en: "The member list is visible after approval")
                    : CheinCopy(zh: "加入后可看成员名单", en: "Member list visible after joining"))
            }
            HStack {
                L08Text(copy: CheinCopy(zh: "本团贡献榜 · 本周", en: "Group leaderboard · This week"), style: .subhead, color: CheinColor.textSecondary)
                Spacer()
                if role.joined {
                    Button { sheet = .sort } label: {
                        L08Text(copy: L08Data.sortKeys[sortIndex], style: .subhead, weight: .semibold)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L08PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "切换榜单排序", en: "Change leaderboard sorting").text(lang)))
                }
            }
            if role.joined {
                VStack(spacing: 0) {
                    ForEach(sortedBoard) { row in
                        if row.gap {
                            L08Text(copy: row.detail, style: .footnote, color: CheinColor.textTertiary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        } else {
                            Button { session.open(CheinLink.to("friend-profile")) } label: {
                                HStack {
                                    L08Text(copy: CheinCopy(zh: "\(row.rank)", en: "\(row.rank)"), style: .body, weight: .bold, color: row.rank <= 3 ? CheinColor.warning : CheinColor.textTertiary)
                                    VStack(alignment: .leading) {
                                        HStack {
                                            L08Text(copy: row.name, style: .body, weight: .semibold)
                                            if row.me { L08Text(copy: CheinCopy(zh: "我", en: "Me"), style: .caption) }
                                        }
                                        L08Text(copy: row.detail, style: .footnote, color: CheinColor.textSecondary)
                                    }
                                    Spacer()
                                    L08Text(copy: CheinCopy(zh: row.points, en: row.points), style: .title3, weight: .bold)
                                }
                                .frame(minHeight: CheinSpace.rowHeight)
                                .padding(.horizontal, CheinSpace.side)
                            }
                            .buttonStyle(L08PressStyle())
                        }
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            } else {
                locked(club.joinPolicy == 1
                    ? CheinCopy(zh: "通过审核后可看贡献榜", en: "Leaderboard is visible after approval")
                    : CheinCopy(zh: "加入后可看贡献榜", en: "Leaderboard is visible after joining"))
            }
            if role.manage {
                L08SectionTitle(copy: CheinCopy(zh: "治理与安全", en: "Moderation and safety"))
                L08Group {
                    CheinRow(CheinCopy(zh: "封禁申诉", en: "Ban appeal").text(lang)) { session.open(CheinLink.to("appeal")) }
                    if !role.owner {
                        CheinRow(CheinCopy(zh: "举报俱乐部", en: "Report club").text(lang)) { session.open(CheinLink.to("report")) }
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinColor.ground)
    }

    private var sortedBoard: [L08BoardRow] {
        let rows = L08Data.board.filter { !$0.gap }
        let gap = L08Data.board.filter(\.gap)
        let ordered: [L08BoardRow]
        switch sortIndex {
        case 1: ordered = rows.sorted { $0.detail.zh > $1.detail.zh }
        case 2: ordered = rows.sorted { $0.points < $1.points }
        default: ordered = rows
        }
        return Array(ordered.prefix(3)) + gap + ordered.filter(\.me)
    }

    private func eventStat(_ value: String, _ caption: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(caption.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func fact(_ title: CheinCopy, _ subtitle: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinSpace.cardGap) {
                L08Text(copy: title, style: .subhead, weight: .semibold)
                L08Text(copy: subtitle, style: .caption, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .padding(CheinSpace.cardGap)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L08PressStyle())
    }

    private func overviewMember(_ person: L08Person) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Button { session.open(CheinLink.to("friend-profile")) } label: {
                HStack(spacing: CheinSpace.side) {
                    Image(systemName: person.symbol)
                        .font(.chein(.title3))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        HStack {
                            L08Text(copy: person.name, style: .body, weight: .semibold)
                            if person.role == "owner" {
                                L08Text(copy: L08Strings.host, style: .caption, color: CheinColor.textSecondary)
                            } else if person.role == "admin" {
                                L08Text(copy: L08Strings.admin, style: .caption, color: CheinColor.textSecondary)
                            }
                        }
                        L08Text(
                            copy: CheinCopy(
                                zh: "Lv.\(person.level) · 公开资料 · \(person.joined.zh)",
                                en: "Lv.\(person.level) · Public profile · \(person.joined.en)"
                            ),
                            style: .footnote,
                            color: CheinColor.textSecondary
                        )
                    }
                }
            }
            .buttonStyle(L08PressStyle())
            .foregroundStyle(CheinColor.textPrimary)
            Spacer(minLength: CheinSpace.side)
            if person.name.zh != "探索者" {
                Button {
                    session.ask(L08Dialog(
                        title: CheinCopy(zh: "举报 \(person.name.zh)？", en: "Report \(person.name.en)?"),
                        message: CheinCopy(zh: "向平台举报该成员，平台将尽快处理。", en: "Report this member to the platform, and we'll handle it as soon as possible."),
                        confirmTitle: CheinCopy(zh: "举报", en: "Report"),
                        cancelTitle: L08Strings.cancel,
                        destructive: true,
                        onConfirm: { session.say(L08Strings.reported) }
                    ))
                } label: {
                    Text(CheinCopy(zh: "举报", en: "Report").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
            }
            if role.manage && person.role != "owner" {
                Button {
                    guard !bannedMembers.contains(person.id) else { return }
                    session.ask(L08Dialog(
                        title: CheinCopy(zh: "临时封禁 \(person.name.zh)？", en: "Temporarily ban \(person.name.en)?"),
                        message: CheinCopy(zh: "封禁 7 天：期间不能发帖、评论和报名本俱乐部活动。", en: "7-day ban: can't post, comment, or sign up for this club's events during this time."),
                        confirmTitle: CheinCopy(zh: "封禁", en: "Ban"),
                        cancelTitle: L08Strings.cancel,
                        destructive: true,
                        onConfirm: {
                            bannedMembers.insert(person.id)
                            session.say(CheinCopy(zh: "已封禁 7 天", en: "Banned for 7 days"))
                        }
                    ))
                } label: {
                    Text((bannedMembers.contains(person.id) ? CheinCopy(zh: "已封禁", en: "Banned") : CheinCopy(zh: "临时封禁", en: "Temporary ban")).text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.warning)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
                .disabled(bannedMembers.contains(person.id))
                if bannedMembers.contains(person.id) {
                    L08Text(copy: CheinCopy(zh: "已封禁 7 天", en: "Banned for 7 days"), style: .caption, color: CheinColor.textSecondary)
                }
                Button {
                    session.ask(L08Dialog(
                        title: CheinCopy(zh: "移除 \(person.name.zh)？", en: "Remove \(person.name.en)?"),
                        message: CheinCopy(zh: "移除后对方需要重新加入，已报名不会自动退款。", en: "They’ll need to rejoin after removal; existing sign-ups are not refunded automatically."),
                        confirmTitle: CheinCopy(zh: "移除", en: "Remove"),
                        cancelTitle: L08Strings.cancel,
                        destructive: true,
                        onConfirm: {
                            removedMembers.insert(person.id)
                            session.say(CheinCopy(zh: "已移除", en: "Removed"))
                        }
                    ))
                } label: {
                    Text(CheinCopy(zh: "移除", en: "Remove").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.destructive)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L08PressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func locked(_ copy: CheinCopy) -> some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "lock")
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textTertiary)
            L08Text(copy: copy, style: .subhead, color: CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var managePane: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: CheinSpace.side) {
                quick("qrcode.viewfinder", CheinCopy(zh: "扫码", en: "Scan")) { askCamera() }
                quick("qrcode", CheinCopy(zh: "出示二维码", en: "Show QR code")) { session.open(CheinLink.to("club-group-code")) }
                quick("square.and.arrow.up", CheinCopy(zh: "分享", en: "Share")) { session.showShare() }
                if role.owner {
                    quick("yensign.circle", CheinCopy(zh: "结算", en: "Checkout")) { session.open(CheinLink.to("club-settlement")) }
                }
                quick("ellipsis", L08Strings.settings, access: CheinCopy(zh: "打开俱乐部设置", en: "Open club settings")) { sheet = .settings }
            }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L08Text(copy: CheinCopy(zh: "现在要做", en: "To do now"), style: .caption, color: CheinColor.textSecondary)
                L08Text(
                    copy: role.owner
                        ? CheinCopy(zh: "邀请商家", en: "Invite merchants")
                        : CheinCopy(zh: "带好眼下这一场", en: "Get ready for this round"),
                    style: .title3,
                    weight: .bold
                )
                L08Text(
                    copy: role.owner
                        ? CheinCopy(zh: "选择一个项目，开始对接商家", en: "Pick a project to start connecting with merchants")
                        : CheinCopy(zh: "管理员：成员与现场执行", en: "Admin: members and on-site operations"),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
                if role.owner {
                    HStack(alignment: .top, spacing: 10) {
                        CheinButton(CheinCopy(zh: "邀请商家", en: "Invite merchants").text(lang)) {
                            folds = ["merchants"]
                            session.say(CheinCopy(zh: "选一家商家，进主页发起合作", en: "Pick a merchant, then open their page to propose a collaboration"))
                        }
                        CheinButton(CheinCopy(zh: "开一场", en: "Host one").text(lang), kind: .secondary) {
                            sheet = .openSession
                        }
                    }
                } else {
                    CheinButton(CheinCopy(zh: "现场名册与核销", en: "On-site roster and redemption").text(lang), kind: .secondary) {
                        session.open(CheinLink.to("club-event-ops"))
                    }
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            if role.owner {
                L08Text(copy: CheinCopy(zh: "成员与活动概况", en: "Members & events overview"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                HStack(spacing: CheinSpace.side) {
                    stat("3", CheinCopy(zh: "项目", en: "Project"), hint: CheinCopy(zh: "项目 3 个，打开俱乐部管理", en: "3 projects, open club management")) { session.open(CheinLink.to("club-workbench")) }
                    stat("128", CheinCopy(zh: "游玩人次", en: "Plays"), hint: CheinCopy(zh: "游玩人次 128，查看客户", en: "128 plays, view customers")) { session.open(CheinLink.to("club-customers")) }
                    stat("97", CheinCopy(zh: "完成人次", en: "Completions"), hint: CheinCopy(zh: "完成人次 97，查看客户", en: "97 completions, view customers")) { session.open(CheinLink.to("club-customers")) }
                    stat("75.8%", CheinCopy(zh: "完成率", en: "Completion rate"), hint: CheinCopy(zh: "完成率 75.8%，查看结算", en: "75.8% completion rate, view settlement")) { session.open(CheinLink.to("club-settlement")) }
                }
                VStack(spacing: 0) {
                    ForEach(L08Data.events) { event in
                        Button { session.open(CheinLink.to("club-topic-detail")) } label: {
                            HStack {
                                L08Text(copy: event.name, style: .body, weight: .semibold)
                                Spacer(minLength: CheinSpace.side)
                                Text(event.completion)
                                    .font(.chein(.subhead))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(L08PressStyle())
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            L08Text(copy: CheinCopy(zh: "项目", en: "Project"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            VStack(spacing: 0) {
                ForEach(L08Data.events) { event in
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        Button { session.open(CheinLink.to("club-topic-detail")) } label: {
                            HStack(alignment: .center, spacing: CheinSpace.side) {
                                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                                    .fill(CheinColor.secondaryFill)
                                    .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                                    .overlay {
                                        Image(systemName: "photo")
                                            .foregroundStyle(CheinColor.textSecondary)
                                    }
                                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                                    L08Text(copy: event.name, style: .body, weight: .semibold)
                                    L08Text(
                                        copy: CheinCopy(
                                            zh: "\(event.whenLabel.zh) · \(event.signupCount) 人报名",
                                            en: "\(event.whenLabel.en) · \(event.signupCount) signed up"
                                        ),
                                        style: .footnote,
                                        color: CheinColor.textSecondary
                                    )
                                }
                                Spacer(minLength: CheinSpace.side)
                                Image(systemName: "chevron.right")
                                    .font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(CheinColor.textTertiary)
                            }
                        }
                        .buttonStyle(L08PressStyle())
                        HStack(spacing: CheinSpace.side) {
                            if event.id == "a3" {
                                miniCapsule(CheinCopy(zh: "活动导演台", en: "Event director desk")) {
                                    session.open(CheinLink.to("club-topic-detail"))
                                }
                            }
                            miniCapsule(CheinCopy(zh: "场次工具", en: "Session tools")) {
                                sheet = .sessionTools
                            }
                        }
                    }
                    .padding(CheinSpace.side)
                }
                if role.owner {
                    CheinRow(CheinCopy(zh: "发布主题", en: "Publish theme").text(lang)) { sheet = .publish }
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            if role.owner {
                fold("editions", CheinCopy(zh: "自由探索期次", en: "Free Explore sessions")) {
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L08Text(copy: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), style: .body, weight: .bold)
                        L08Text(copy: CheinCopy(zh: "12月20日 · 执行俱乐部期次", en: "Dec 20 · run a club session"), style: .footnote, color: CheinColor.textSecondary)
                        Button { session.showShare() } label: {
                            Text(CheinCopy(zh: "带票分享", en: "Share with ticket").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(minHeight: CheinHit.minimum)
                                .padding(.horizontal, CheinSpace.side)
                                .background(CheinColor.primaryFill, in: Capsule())
                        }
                        .buttonStyle(L08PressStyle())
                    }
                }
                fold("merchants", CheinCopy(zh: "可对接商家", en: "Merchants you can connect with")) {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        CheinRow(CheinCopy(zh: "我的合作", en: "My partnerships").text(lang)) { sheet = .coop }
                        CheinField(CheinCopy(zh: "搜商家名 / 承接能力 / 地区", en: "Search merchant name / capability / region").text(lang), text: $merchantQuery)
                            .accessibilityLabel(Text(CheinCopy(zh: "搜索商家", en: "Search merchants").text(lang)))
                        ForEach(merchants.filter { merchantMatches($0) }, id: \.0.zh) { merchant in
                            Button { session.open(CheinLink.to("merchant-intro")) } label: {
                                VStack(alignment: .leading) {
                                    L08Text(copy: merchant.0, style: .body, weight: .semibold)
                                    L08Text(copy: merchant.1, style: .footnote, color: CheinColor.textSecondary)
                                }
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            }
                            .buttonStyle(L08PressStyle())
                        }
                        if merchants.filter({ merchantMatches($0) }).isEmpty {
                            L08Text(copy: CheinCopy(zh: "没有匹配的商家，换个关键词试试", en: "No matching merchants. Try another keyword"), style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                }
                fold("coop-pool", CheinCopy(zh: "可对接的活动", en: "Events you can connect with")) {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L08Text(copy: CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk"), style: .body, weight: .bold)
                        L08Text(copy: CheinCopy(zh: "开放承接", en: "Open for takers"), style: .caption, color: CheinColor.success)
                        L08Text(copy: CheinCopy(zh: "城瘾官方 发布", en: "Chein Official posted"), style: .footnote, color: CheinColor.textSecondary)
                        L08Text(copy: CheinCopy(zh: "12月18日截止", en: "Closes Dec 18"), style: .footnote, color: CheinColor.textSecondary)
                        CheinButton((leadBusy ? CheinCopy(zh: "提交中…", en: "Submitting…") : leadApplied ? CheinCopy(zh: "查看申请", en: "View request") : CheinCopy(zh: "申请带队", en: "Apply to lead")).text(lang), enabled: !leadBusy) {
                            if leadApplied {
                                sheet = .coop
                            } else if !leadBusy {
                                leadBusy = true
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(900))
                                    leadBusy = false
                                    leadApplied = true
                                    session.say(CheinCopy(zh: "已申请带队，等待发布方确认", en: "Requested to lead; waiting for the publisher to confirm"))
                                }
                            }
                        }
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L08Text(copy: CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"), style: .body, weight: .semibold, color: CheinColor.textSecondary)
                            L08Text(copy: CheinCopy(zh: "已被承接", en: "Already taken"), style: .caption, color: CheinColor.textTertiary)
                            CheinButton(CheinCopy(zh: "已截止", en: "Closed").text(lang), enabled: false, disabledReason: CheinCopy(zh: "已被承接", en: "Already taken").text(lang)) {}
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text(CheinCopy(zh: "高温末日逃生，已被承接，已截止", en: "Heatwave Escape, already taken, closed").text(lang)))
                    }
                }
                fold("received", CheinCopy(zh: "收到的合作邀约", en: "Received collaboration invites")) {
                    CheinRow(CheinCopy(zh: "待你回应", en: "Awaiting your response").text(lang), subtitle: CheinCopy(zh: "老码头咖啡", en: "Old Dock Coffee").text(lang), value: CheinCopy(zh: "12月9日", en: "Dec 9").text(lang)) {
                        sheet = .coop
                    }
                }
                fold("sent", CheinCopy(zh: "我发出的邀约", en: "Invites I sent")) {
                    CheinRow(CheinCopy(zh: "商家已接受", en: "Merchant accepted").text(lang), subtitle: CheinCopy(zh: "葱油拌面铺 · 外滩夜行档案", en: "Scallion oil noodle shop · Bund Night Walk files").text(lang), value: CheinCopy(zh: "12月6日", en: "Dec 6").text(lang)) {
                        sheet = .coop
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .listRowInsets(EdgeInsets())
        .listRowBackground(CheinColor.ground)
    }

    private func merchantMatches(_ merchant: (CheinCopy, CheinCopy)) -> Bool {
        let query = merchantQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        let blob = [merchant.0.zh, merchant.0.en, merchant.1.zh, merchant.1.en].joined(separator: " ")
        return blob.localizedCaseInsensitiveContains(query)
    }

    private func miniCapsule(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L08PressStyle())
    }

    private var merchants: [(CheinCopy, CheinCopy)] {
        [
            (CheinCopy(zh: "老码头咖啡", en: "Old Dock Coffee"), CheinCopy(zh: "外滩 · 可承接 30 人 · 营业中", en: "The Bund · Hosts up to 30 · Open")),
            (CheinCopy(zh: "葱油拌面铺", en: "Scallion oil noodle shop"), CheinCopy(zh: "北外滩 · 可承接 12 人 · 营业中", en: "North Bund · Hosts up to 12 · Open")),
            (CheinCopy(zh: "胶片冲印社", en: "Film developing lab"), CheinCopy(zh: "苏州河 · 可承接 8 人 · 休息中", en: "Suzhou Creek · hosts up to 8 · resting"))
        ]
    }

    private func quick(_ symbol: String, _ title: CheinCopy, access: CheinCopy? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: symbol)
                    .font(.chein(.title3))
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(.ultraThinMaterial, in: Circle())
                    .l08GlassIn()
                L08Text(copy: title, style: .caption)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text((access ?? title).text(lang)))
    }

    private func stat(_ value: String, _ title: CheinCopy, hint: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinSpace.cardGap) {
                Text(value).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                L08Text(copy: title, style: .caption, color: CheinColor.textTertiary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            .padding(CheinSpace.cardGap)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L08PressStyle())
        .accessibilityLabel(Text(hint.text(lang)))
    }

    private func fold<Inner: View>(_ key: String, _ title: CheinCopy, @ViewBuilder inner: () -> Inner) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Button {
                if folds.contains(key) { folds.remove(key) } else { folds = [key] }
            } label: {
                HStack {
                    L08Text(copy: title, style: .body, weight: .semibold)
                    Spacer()
                    Image(systemName: folds.contains(key) ? "chevron.down" : "chevron.right")
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L08PressStyle())
            if folds.contains(key) { inner() }
        }
    }

    private var joinBar: some View {
        let pending = role.kind == "pending"
        let title: CheinCopy = {
            if pending { return CheinCopy(zh: "等待主理人审核", en: "Awaiting club manager review") }
            if joinPhase == 2 { return CheinCopy(zh: "已加入", en: "Joined") }
            if joinPhase == 1 { return CheinCopy(zh: "加入", en: "Join") }
            if club.joinPolicy == 1 {
                return roleState == "rejected"
                    ? CheinCopy(zh: "重新申请", en: "Reapply")
                    : CheinCopy(zh: "申请加入", en: "Request to join")
            }
            return CheinCopy(zh: "加入", en: "Join")
        }()
        return CheinButton(
            title.text(lang),
            enabled: !pending && joinPhase != 1,
            disabledReason: pending
                ? CheinCopy(zh: "通过审核后才能查看成员名单和使用成员功能。", en: "You can view the member list and use member features after approval.").text(lang)
                : nil
        ) {
            guard !pending, joinPhase == 0 else { return }
            if club.joinPolicy == 1 {
                sheet = .applyJoin
            } else {
                joinPhase = 1
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(800))
                    joinPhase = 2
                    try? await Task.sleep(for: .milliseconds(900))
                    roleState = "normal"
                    joinPhase = 0
                    sheet = .welcome
                }
            }
        }
        .padding(CheinSpace.side)
    }

    @ViewBuilder private func sheetBody(_ item: L08DetailSheet) -> some View {
        let menu = VStack(alignment: .leading, spacing: CheinSpace.side) {
            switch item {
                case .settings: settingsSheet
                case .welcomeNote: welcomeNoteSheet
                case .applyJoin: applySheet
                case .welcome: welcomeSheet
                case .quit: quitSheet
                case .postMenu(let id):
                    if id == "club-more" { clubMoreSheet } else { postMenuSheet(id) }
                case .history: historySheet
                case .editPost: editSheet
                case .sort: sortSheet
                case .scan: scanSheet
                case .openSession: openSessionSheet
                case .publish: publishSheet
                case .coop: coopSheet
                case .poster: posterSheet
                case .photo(let save): photoSheet(save: save)
                case .projectTools: projectToolsSheet
                case .sessionTools: sessionToolsSheet
                case .eventMenu(let id): eventMenuSheet(id)
                case .createTheme: createThemeSheet
                case .repost(let id): repostSheet(id)
                case .holdPost(let id): holdMenu(postHoldRows(id))
                case .holdEvent(let id): holdMenu(eventHoldRows(id))
                case .posterShare: posterShareMenu
                case .photoMore: photoMoreMenu
            }
        }
        .padding(.vertical, CheinSpace.side)
        if item.isMenu {
            menu
                .fixedSize(horizontal: false, vertical: true)
                .background(sheetFill(item), in: CheinRadius.continuous(CheinRadius.sheet))
        } else {
            ScrollView { menu }
                .background(sheetFill(item))
        }
    }

    private func holdMenu(_ rows: [(CheinCopy, Bool, () -> Void)]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                Button {
                    sheet = nil
                    row.2()
                } label: {
                    L08Text(
                        copy: row.0,
                        style: .body,
                        weight: .semibold,
                        color: row.1 ? CheinColor.destructive : CheinColor.textPrimary
                    )
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(L08PressStyle())
            }
        }
    }

    private func postHoldRows(_ id: String) -> [(CheinCopy, Bool, () -> Void)] {
        [
            (CheinCopy(zh: "分享", en: "Share"), false, { session.showShare() }),
            (CheinCopy(zh: "收藏", en: "Save"), false, {
                session.say(CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it in Me → Saved"))
            }),
            (CheinCopy(zh: "复制链接", en: "Copy link"), false, { session.say(L08Strings.copied) }),
            (CheinCopy(zh: "不感兴趣", en: "Not interested"), false, {
                session.say(CheinCopy(zh: "将减少类似内容", en: "We'll show less like this"))
            }),
            (CheinCopy(zh: "举报", en: "Report"), true, { session.open(CheinLink.to("report")) })
        ]
    }

    private func eventHoldRows(_ id: String) -> [(CheinCopy, Bool, () -> Void)] {
        [
            (CheinCopy(zh: "分享", en: "Share"), false, { session.showShare() }),
            (CheinCopy(zh: "收藏", en: "Save"), false, {
                session.say(CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it in Me → Saved"))
            }),
            (CheinCopy(zh: "复制链接", en: "Copy link"), false, { session.say(L08Strings.copied) }),
            (CheinCopy(zh: "预览", en: "Preview"), false, { session.open(CheinLink.to("activity-detail")) }),
            (CheinCopy(zh: "不感兴趣", en: "Not interested"), false, {
                session.say(CheinCopy(zh: "将减少类似内容", en: "We'll show less like this"))
            })
        ]
    }

    private func sheetFill(_ item: L08DetailSheet) -> Color {
        if case .createTheme = item, themePalette.indices.contains(themeColor) {
            return themePalette[themeColor].fill
        }
        return CheinColor.ground
    }

    private var settingsSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "俱乐部设置", en: "Club settings"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L08SectionTitle(copy: CheinCopy(zh: "客户与项目", en: "Customers & projects"))
            L08Group {
                CheinRow(CheinCopy(zh: "查看客户", en: "View customer").text(lang), value: CheinCopy(zh: "41 人", en: "41 people").text(lang)) { session.open(CheinLink.to("club-customers")) }
                CheinRow(CheinCopy(zh: "报名名册", en: "Sign-up roster").text(lang), value: "\(club.topics)") { session.open(CheinLink.to("club-enroll")) }
                if role.owner {
                    CheinRow(CheinCopy(zh: "活动运营", en: "Event operations").text(lang)) { session.open(CheinLink.to("club-event-ops")) }
                }
                CheinRow(CheinCopy(zh: "项目工具", en: "Project tools").text(lang)) { sheet = .projectTools }
            }
            L08SectionTitle(copy: CheinCopy(zh: "成员与权限", en: "Members & permissions"))
            L08Group {
                CheinRow(CheinCopy(zh: "入会申请", en: "Join request").text(lang), value: club.pending > 0 ? CheinCopy(zh: "\(club.pending) 条待处理", en: "\(club.pending) pending").text(lang) : nil) {
                    session.open(CheinLink.to("club-join-requests"), state: club.pending > 0 ? "normal" : "empty")
                }
                CheinRow(CheinCopy(zh: "成员管理", en: "Member management").text(lang), value: CheinCopy(zh: "\(club.members) 人", en: "\(club.members) people").text(lang)) {
                    session.open(CheinLink.to("club-members"), state: "manage")
                }
                if role.owner {
                    CheinRow(CheinCopy(zh: "角色与权限", en: "Roles and permissions").text(lang), value: "2") { session.open(CheinLink.to("club-roles")) }
                }
                CheinRow(CheinCopy(zh: "成员治理", en: "Member governance").text(lang)) { session.open(CheinLink.to("club-governance")) }
                CheinRow(CheinCopy(zh: "通知成员", en: "Notify members").text(lang)) { session.open(CheinLink.to("club-notify")) }
                if role.owner {
                    CheinRow(CheinCopy(zh: "俱乐部勋章", en: "Club badges").text(lang)) { session.open(CheinLink.to("club-badges")) }
                }
            }
            if role.owner {
                L08SectionTitle(copy: CheinCopy(zh: "开放设置", en: "Open settings"))
                L08Group {
                    Toggle(isOn: $publicClub) { L08Text(copy: CheinCopy(zh: "俱乐部公开可见", en: "Club is publicly visible")) }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    Toggle(isOn: $merchantOpen) { L08Text(copy: CheinCopy(zh: "开放商家承接", en: "Open to merchants")) }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    Toggle(isOn: $membersPost) { L08Text(copy: CheinCopy(zh: "允许成员发帖", en: "Allow members to post")) }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    CheinRow(CheinCopy(zh: "入会欢迎语", en: "Welcome message for new members").text(lang), subtitle: welcomeText.isEmpty ? CheinCopy(zh: "未设置", en: "Not set").text(lang) : welcomeText) {
                        welcomeDraft = welcomeText
                        sheet = .welcomeNote
                    }
                }
                L08SectionTitle(copy: CheinCopy(zh: "经营", en: "Business"))
                L08Group {
                    CheinRow(CheinCopy(zh: "俱乐部分润", en: "Club revenue share").text(lang), value: "¥1,286.00") { session.open(CheinLink.to("club-settlement")) }
                }
            }
            L08SectionTitle(copy: CheinCopy(zh: "俱乐部资料", en: "Club profile"))
            L08Group {
                CheinRow(CheinCopy(zh: "编辑资料", en: "Edit profile").text(lang)) { session.open(CheinLink.to("club-edit")) }
            }
        }
    }

    private var welcomeNoteSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "入会欢迎语", en: "Welcome message for new members"), style: .title3, weight: .bold)
            ZStack(alignment: .topLeading) {
                TextEditor(text: $welcomeDraft)
                    .font(.chein(.body))
                    .frame(minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                    .padding(CheinSpace.side)
                    .scrollContentBackground(.hidden)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .onChange(of: welcomeDraft) { _, value in
                        if value.count > 120 { welcomeDraft = String(value.prefix(120)) }
                    }
                if welcomeDraft.isEmpty {
                    Text(CheinCopy(zh: "新成员加入后会先看到这句话", en: "New members see this message first when they join").text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                        .allowsHitTesting(false)
                }
            }
            HStack {
                L08Text(copy: CheinCopy(zh: "只展示给新加入的成员", en: "Shown only to new members"), style: .footnote, color: CheinColor.textSecondary)
                Spacer(minLength: CheinSpace.side)
                Text("\(welcomeDraft.count)/120")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            CheinFormConfirm(isComplete: true, missing: "") { saveWelcome() }
            CheinButton(CheinCopy(zh: "保存", en: "Save").text(lang)) { saveWelcome() }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var applySheet: some View {
        let trimmed = applyText.trimmingCharacters(in: .whitespacesAndNewlines)
        let missing = trimmed.isEmpty
            ? CheinCopy(zh: "请写一句申请说明", en: "Write a line for your request")
            : CheinCopy(zh: "最多 60 字", en: "Up to 60 characters")
        let complete = !trimmed.isEmpty && trimmed.count <= 60
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "申请加入", en: "Request to join"), style: .title3, weight: .bold)
            L08Text(
                copy: CheinCopy(
                    zh: "给主理人说一句吧，比如你是谁、想跟哪种局（必填，60 字内）。",
                    en: "Say a few words to the club manager, such as who you are and what kind of games you want to join (required, within 60 characters)."
                ),
                style: .subhead,
                color: CheinColor.textSecondary
            )
            ZStack(alignment: .topLeading) {
                TextEditor(text: $applyText)
                    .font(.chein(.body))
                    .frame(minHeight: CheinSpace.fieldHeight + CheinSpace.rowHeight)
                    .padding(CheinSpace.side)
                    .scrollContentBackground(.hidden)
                    .background(trimmed.count > 60 ? CheinColor.sealInk : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                if applyText.isEmpty {
                    Text(CheinCopy(zh: "朋友推荐来的，想跟一次夜行", en: "Recommended by a friend, wants to join a night walk").text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                        .allowsHitTesting(false)
                }
            }
            HStack {
                if trimmed.count > 60 {
                    L08Text(copy: CheinCopy(zh: "最多 60 字", en: "Up to 60 characters"), style: .footnote, color: CheinColor.sealInk)
                } else if trimmed.isEmpty {
                    L08Text(copy: CheinCopy(zh: "请写一句申请说明", en: "Write a line for your request"), style: .footnote, color: CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
                Text("\(trimmed.count)/60")
                    .font(.chein(.footnote))
                    .foregroundStyle(trimmed.count > 60 ? CheinColor.sealInk : CheinColor.textTertiary)
            }
            CheinFormConfirm(isComplete: complete, missing: missing.text(lang)) { submitApply() }
            CheinButton(CheinCopy(zh: "提交申请", en: "Submit request").text(lang)) { submitApply() }
            CheinButton(L08Strings.cancel.text(lang), kind: .secondary) { sheet = nil }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var welcomeSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "欢迎加入「\(club.name.zh)」", en: "Welcome to “\(club.name.en)”"), style: .title3, weight: .bold)
            if !welcomeText.isEmpty {
                L08Text(copy: CheinCopy(zh: "主理人说", en: "The host says"), style: .caption, color: CheinColor.textSecondary)
                L08Text(copy: CheinCopy(zh: welcomeText, en: welcomeText))
            }
            bullet(CheinCopy(zh: "发帖文和大家聊", en: "Post to chat with everyone"))
            bullet(CheinCopy(zh: "报名俱乐部的局", en: "Club events I signed up for"), CheinCopy(zh: "成员优先报名、成员价 ¥58.00", en: "Member priority sign-up, member price ¥58.00"))
            bullet(CheinCopy(zh: "认识成员、攒贡献", en: "Meet members, earn contribution"))
            CheinButton(CheinCopy(zh: "去看活动", en: "See events").text(lang)) {
                sheet = nil
                tab = 1
            }
            CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary) { sheet = nil }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var quitSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "退出「\(club.name.zh)」？", en: "Leave “\(club.name.en)”?"), style: .title3, weight: .bold)
            L08Text(
                copy: club.joinPolicy == 1
                    ? CheinCopy(zh: "重新进来时，需要重新申请并等待主理人审核。", en: "When you come back in, you'll need to apply again and wait for the host to review.")
                    : CheinCopy(zh: "重新进来时，点一下「加入」就能回来。", en: "When you come back in, tap Join and you're back."),
                style: .subhead,
                color: CheinColor.textSecondary
            )
            L08Text(copy: CheinCopy(zh: "你会被移出团群，看不到成员专属内容", en: "You'll be removed from the group and won't see member-only content"), style: .subhead)
            L08Text(copy: CheinCopy(zh: "会员专属活动的报名资格立即失效，已付款项不随退出自动退回", en: "Sign-up eligibility for member-only events ends immediately; amounts already paid aren't refunded automatically when you leave"), style: .subhead)
            L08Text(copy: CheinCopy(zh: "此操作不可撤销，当前的成员身份与加入时间不会保留", en: "This can't be undone. Your current membership and join date won't be kept"), style: .subhead)
            L08DangerButton(title: CheinCopy(zh: "退出俱乐部", en: "Leave club")) {
                sheet = nil
                roleState = club.joinPolicy == 1 ? "guest-review" : "guest"
                session.ask(L08Dialog(
                    title: CheinCopy(zh: "已退出俱乐部", en: "Left the club"),
                    message: club.joinPolicy == 1
                        ? CheinCopy(zh: "想回来的话，重新提交申请即可。", en: "To come back, submit a new request.")
                        : CheinCopy(zh: "想回来的话，在俱乐部页点「加入」。", en: "To come back, tap Join on the club page."),
                    confirmTitle: CheinCopy(zh: "知道了", en: "Got it"),
                    cancelTitle: nil,
                    destructive: false,
                    onConfirm: {}
                ))
            }
            CheinButton(CheinCopy(zh: "只关掉群聊提醒", en: "Mute group chat alerts only").text(lang), kind: .secondary) {
                sheet = nil
                session.say(CheinCopy(zh: "已关闭群聊提醒", en: "Group chat reminders turned off"))
            }
            L08Text(copy: CheinCopy(zh: "留在俱乐部，但不再收到群消息推送", en: "Stay in the club but stop receiving group message notifications"), style: .caption, color: CheinColor.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var clubMoreSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: club.name, style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "进入频道", en: "Open channel").text(lang)) { sheet = nil; session.open(CheinLink.to("channel")) }
                CheinRow(CheinCopy(zh: "生成俱乐部海报", en: "Create club poster").text(lang)) {
                    posterStyle = 0
                    sheet = .poster
                }
                CheinRow(CheinCopy(zh: "举报", en: "Report").text(lang)) { sheet = nil; session.open(CheinLink.to("report")) }
                CheinRow(CheinCopy(zh: "退出俱乐部", en: "Leave club").text(lang)) { sheet = .quit }
            }
        }
    }

    private func postMenuSheet(_ id: String) -> some View {
        let post = posts.first { $0.id == id }
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "帖文", en: "Posts"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                if let post, post.mine || (role.manage && post.notice) {
                    CheinRow(CheinCopy(zh: "编辑", en: "Edit").text(lang)) {
                        editBuffer = post.body(lang)
                        sheet = .editPost(id)
                    }
                }
                if let post, role.manage && post.notice {
                    CheinRow((post.pinned && !noticeHidden ? CheinCopy(zh: "取消置顶", en: "Unpin") : CheinCopy(zh: "置顶", en: "Pin")).text(lang)) {
                        let unpin = post.pinned && !noticeHidden
                        noticeHidden = unpin
                        sheet = nil
                        session.say(unpin
                            ? CheinCopy(zh: "已取消置顶", en: "Unpinned")
                            : CheinCopy(zh: "已置顶为公告", en: "Pinned as announcement"))
                    }
                }
                if let post, post.edited {
                    CheinRow(CheinCopy(zh: "历史", en: "History").text(lang)) { sheet = .history }
                }
                if let post, role.manage || post.mine {
                    CheinRow(CheinCopy(zh: "删除", en: "Delete").text(lang)) {
                        sheet = nil
                        confirmDeletePost(post)
                    }
                }
                if let post, !post.mine {
                    CheinRow(CheinCopy(zh: "举报", en: "Report").text(lang)) {
                        sheet = nil
                        session.ask(L08Dialog(
                            title: CheinCopy(zh: "举报动态", en: "Report post"),
                            message: CheinCopy(zh: "确认举报？平台将尽快处理。", en: "Confirm report? The platform will handle it soon."),
                            confirmTitle: CheinCopy(zh: "举报", en: "Report"),
                            cancelTitle: L08Strings.cancel,
                            destructive: true,
                            onConfirm: { session.say(L08Strings.reported) }
                        ))
                    }
                }
            }
        }
    }

    private var historySheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "编辑历史", en: "Edit history"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(
                    CheinCopy(zh: "12月9日 21:40 · 第 2 版", en: "Dec 9, 21:40 · Version 2").text(lang),
                    subtitle: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。下周五换北外滩线…", en: "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock. Next Friday we switch to the North Bund route…").text(lang)
                )
                CheinRow(
                    CheinCopy(zh: "12月9日 21:12 · 第 1 版", en: "Dec 9, 21:12 · Version 1").text(lang),
                    subtitle: CheinCopy(zh: "昨晚的外滩夜行路线太好玩了。", en: "Last night's Bund Night Walk route was so much fun.").text(lang)
                )
            }
        }
    }

    private var editSheet: some View {
        let complete = !editBuffer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "编辑动态", en: "Edit update"), style: .title3, weight: .bold)
            TextEditor(text: $editBuffer)
                .font(.chein(.body))
                .frame(minHeight: CheinSpace.rowHeight + CheinSpace.fieldHeight)
                .padding(CheinSpace.side)
                .scrollContentBackground(.hidden)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            L08Text(copy: CheinCopy(zh: "编辑记录将公开", en: "Edit history will be public"), style: .footnote, color: CheinColor.textSecondary)
            CheinFormConfirm(isComplete: complete, missing: CheinCopy(zh: "内容不能为空", en: "Content can't be empty").text(lang)) {
                saveEdit()
            }
            CheinButton(CheinCopy(zh: "保存修改", en: "Save changes").text(lang)) { saveEdit() }
            CheinButton(CheinCopy(zh: "放弃", en: "Give up").text(lang), kind: .secondary) {
                session.ask(L08Dialog(
                    title: CheinCopy(zh: "放弃本轮修改", en: "Discard this round's changes"),
                    message: nil,
                    confirmTitle: CheinCopy(zh: "确认放弃", en: "Confirm give up"),
                    cancelTitle: CheinCopy(zh: "继续编辑", en: "Continue editing"),
                    destructive: true,
                    onConfirm: { sheet = nil }
                ))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var sortSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "榜单排序", en: "Leaderboard order"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                ForEach(Array(L08Data.sortKeys.enumerated()), id: \.offset) { index, key in
                    CheinRow(key.text(lang), value: index == sortIndex ? "✓" : nil) {
                        sortIndex = index
                        sheet = nil
                    }
                }
            }
        }
    }

    private var scanSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "扫码核销", en: "Scan to redeem"), style: .title3, weight: .bold)
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinSpace.rowHeight + CheinSpace.rowHeight)
                .overlay { Image(systemName: "qrcode.viewfinder").font(.chein(.largeTitle)).foregroundStyle(CheinColor.success) }
            L08Text(copy: CheinCopy(zh: "对准玩家出示的核销码", en: "Scan the redemption code the player shows"), style: .footnote, color: CheinColor.textSecondary)
            CheinButton(CheinCopy(zh: "模拟识别成功", en: "Simulated recognition succeeded").text(lang)) {
                sheet = nil
                session.open(CheinLink.to("club-checkin"))
            }
            CheinButton(L08Strings.cancel.text(lang), kind: .secondary) { sheet = nil }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var openSessionSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "开一场", en: "Host one"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "城市定向 · 顺序探索", en: "City Orienteering · Ordered exploration").text(lang)) {
                    sheet = nil
                    session.say(CheinCopy(zh: "已开场：城市定向 · 顺序探索", en: "Started: City Orienteering · Ordered exploration"))
                }
                CheinRow(CheinCopy(zh: "自由探索 · 全点开放", en: "Free Explore · all stops open").text(lang)) {
                    sheet = nil
                    session.say(CheinCopy(zh: "已开场：自由探索 · 全点开放", en: "Started: Free Explore · all stops open"))
                }
            }
        }
    }

    private var publishSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "发布模板", en: "Publish"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "发布主题", en: "Publish theme").text(lang), subtitle: CheinCopy(zh: "用模板组织一条城市路线", en: "Organize a city route with a template").text(lang)) {
                    sheet = .createTheme
                }
                CheinRow(CheinCopy(zh: "发布玩法模板", en: "Publish game").text(lang), subtitle: CheinCopy(zh: "设计谜题、任务和奖励", en: "Design puzzles, tasks, and rewards").text(lang)) {
                    sheet = nil
                    session.open(CheinLink.to("publish-template"))
                }
            }
        }
    }

    private var coopSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "我的合作", en: "My partnerships"), style: .title3, weight: .bold).padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "待你回应", en: "Awaiting your response").text(lang), subtitle: CheinCopy(zh: "老码头咖啡 · 外滩夜行档案", en: "Old Dock Coffee · Bund Night Walk files").text(lang), value: CheinCopy(zh: "12月9日", en: "Dec 9").text(lang)) {
                    sheet = nil
                    session.open(CheinLink.to("channel-chat"))
                }
                CheinRow(CheinCopy(zh: "商家已接受", en: "Merchant accepted").text(lang), subtitle: CheinCopy(zh: "葱油拌面铺 · 外滩夜行档案", en: "Scallion oil noodle shop · Bund Night Walk files").text(lang)) {
                    sheet = nil
                    session.open(CheinLink.to("channel-chat"))
                }
                CheinRow(CheinCopy(zh: "等待发布方确认", en: "Awaiting publisher confirmation").text(lang), subtitle: CheinCopy(zh: "城瘾官方 · 圣诞颂歌 · 城市夜游", en: "Chein Official · Christmas Carol · City night walk").text(lang)) {
                    sheet = nil
                    session.open(CheinLink.to("channel-chat"))
                }
            }
            L08Foot(copy: CheinCopy(zh: "接受 / 拒绝在与商家的会话里处理", en: "Accept or decline in your chat with the merchant"))
        }
    }

    private var posterSheet: some View {
        let styles = [
            CheinCopy(zh: "纸本", en: "On paper"),
            CheinCopy(zh: "夜色", en: "Dusk"),
            CheinCopy(zh: "印章", en: "Stamps")
        ]
        let stats = [
            ("26", CheinCopy(zh: "成员", en: "Members")),
            ("4", CheinCopy(zh: "近期活动", en: "Recent events")),
            ("3", CheinCopy(zh: "条路线", en: "routes"))
        ]
        let night = posterStyle == 1
        let ink = night ? CheinColor.textPrimary : CheinColor.primaryText
        let ground = night ? CheinColor.ground : CheinColor.primaryFill
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "分享海报", en: "Share poster"), style: .title3, weight: .bold)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(posterStyle == 1 ? CheinColor.ground : CheinColor.secondaryFill)
                    .frame(height: CheinSpace.rowHeight + CheinSpace.sectionTop)
                    .overlay {
                        Image(systemName: "photo")
                            .font(.chein(.title2))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                HStack {
                    Text(CheinCopy(zh: "俱乐部", en: "Club").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(ground)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinSpace.cardGap)
                        .background(ink, in: Capsule())
                    Spacer()
                    Text(CheinCopy(zh: "城瘾 · CITY SEAL", en: "Chein · CITY SEAL").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                L08Text(copy: club.name, style: .title2, weight: .bold, color: ink)
                L08Text(
                    copy: CheinCopy(zh: "\(club.type.zh) · \(club.members) 名成员", en: "\(club.type.en) · \(club.members) members"),
                    style: .subhead,
                    color: ink
                )
                HStack(spacing: CheinSpace.side) {
                    ForEach(Array(stats.enumerated()), id: \.offset) { _, stat in
                        VStack(alignment: .center, spacing: CheinSpace.cardGap) {
                            Text(stat.0)
                                .font(.chein(.title3, weight: .bold))
                                .foregroundStyle(ink)
                            L08Text(copy: stat.1, style: .caption, color: ink)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Image(systemName: "qrcode")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
                        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Text("CY-BUND")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(ink)
                        L08Text(copy: CheinCopy(zh: "扫码加入俱乐部", en: "Scan to join the club"), style: .caption, color: ink)
                        L08Text(copy: CheinCopy(zh: "探索者 邀请你 · 新人首单立减 10 元", en: "Explorer invites you · ¥10 off a new user's first order"), style: .caption, color: ink)
                    }
                    Text("印")
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.primaryFill)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.sealInk, in: Circle())
                        .cheinHaptic(.heavy, trigger: sealTaps)
                }
            }
            .foregroundStyle(ink)
            .padding(CheinSpace.side)
            .background(ground, in: CheinRadius.continuous(CheinRadius.card))
            .padding(posterStyle == 2 ? CheinRadius.xs : CheinSpace.side)
            .background(posterStyle == 2 ? CheinColor.sealInk : ground, in: CheinRadius.continuous(CheinRadius.card))
            HStack(spacing: CheinSpace.side) {
                ForEach(Array(styles.enumerated()), id: \.offset) { index, style in
                    CheinChip(style.text(lang), isOn: posterStyle == index) {
                        posterStyle = index
                        if index == 2 { sealTaps += 1 }
                    }
                }
            }
            CheinButton(CheinCopy(zh: "保存到相册", en: "Save to Photos").text(lang), kind: .secondary) {
                session.say(L08Strings.savedPhotos)
            }
            CheinButton(CheinCopy(zh: "分享到…", en: "Share to…").text(lang), kind: .secondary) {
                sheet = .posterShare
            }
            CheinButton(CheinCopy(zh: "发到帖文", en: "Post to Posts").text(lang), kind: .secondary) {
                sheet = nil
                session.open(CheinLink.to("post-compose"))
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var posterShareMenu: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "分享到", en: "Share to"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L08Group {
                posterDestination(CheinCopy(zh: "微信好友", en: "WeChat friends"), CheinCopy(zh: "已打开微信好友", en: "Opened WeChat friends"))
                posterDestination(CheinCopy(zh: "朋友圈", en: "Moments"), CheinCopy(zh: "已打开朋友圈", en: "Opened Moments"))
                posterDestination(CheinCopy(zh: "小红书", en: "Xiaohongshu"), CheinCopy(zh: "已打开小红书", en: "Opened Xiaohongshu"))
                posterDestination(CheinCopy(zh: "复制链接", en: "Copy link"), L08Strings.copied)
            }
            CheinButton(L08Strings.cancel.text(lang), kind: .secondary) { popSheet() }
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private func posterDestination(_ title: CheinCopy, _ outcome: CheinCopy) -> some View {
        CheinRow(title.text(lang)) {
            popSheet()
            session.say(outcome)
        }
    }

    private var photoMoreMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            L08Text(copy: CheinCopy(zh: "更多", en: "More"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            Button {
                popSheet()
                session.say(L08Strings.savedPhotos)
            } label: {
                L08Text(copy: CheinCopy(zh: "保存图片", en: "Save image"), style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(L08PressStyle())
            Button {
                popSheet()
                session.say(CheinCopy(zh: "未识别到二维码", en: "No QR code detected"))
            } label: {
                L08Text(copy: CheinCopy(zh: "识别图中二维码", en: "Scan QR code in image"), style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(L08PressStyle())
            Button {
                sheet = nil
                session.open(CheinLink.to("report"))
            } label: {
                L08Text(copy: CheinCopy(zh: "举报", en: "Report"), style: .body, weight: .semibold, color: CheinColor.destructive)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(L08PressStyle())
        }
    }

    private func photoSheet(save: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if save {
                HStack {
                    L08Text(copy: CheinCopy(zh: "查看大图", en: "View full-size image"), style: .title3, weight: .bold)
                    Spacer(minLength: CheinSpace.side)
                    Text("1 / 1")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    L08IconButton(symbol: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) {
                        sheet = .photoMore
                    }
                }
            }
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                .fill(CheinColor.surface)
                .frame(height: CheinSpace.rowHeight + CheinSpace.rowHeight)
                .overlay {
                    Image(systemName: "photo")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .accessibilityLabel(Text(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang)))
            if save {
                CheinButton(CheinCopy(zh: "保存图片", en: "Save image").text(lang), kind: .secondary) {
                    session.say(L08Strings.savedPhotos)
                }
                CheinButton(CheinCopy(zh: "转发", en: "Repost").text(lang), kind: .secondary) {
                    session.showShare()
                }
            }
            CheinButton(CheinCopy(zh: "关闭", en: "Close").text(lang), kind: .secondary) { sheet = nil }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var projectToolsSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "项目工具", en: "Project tools"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L08Group {
                if role.owner {
                    CheinRow(CheinCopy(zh: "发布主题", en: "Publish theme").text(lang)) { sheet = .publish }
                    CheinRow(CheinCopy(zh: "开一场", en: "Host one").text(lang)) {
                        sheet = nil
                        session.say(CheinCopy(zh: "已为「外滩夜行档案」新开一场", en: "A new session was opened for “Bund Night Walk File”"))
                    }
                }
                CheinRow(CheinCopy(zh: "AI 策划", en: "AI planned").text(lang)) {
                    sheet = nil
                    session.open(CheinLink.to("club-ai-plan"))
                }
            }
        }
    }

    private var sessionToolsSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "场次工具", en: "Session tools"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "现场名册与核销", en: "On-site roster and redemption").text(lang)) {
                    sheet = nil
                    session.open(CheinLink.to("club-event-ops"))
                }
                CheinRow(CheinCopy(zh: "分配领队与核销员", en: "Assign leads and verifiers").text(lang)) {
                    sheet = nil
                    session.open(CheinLink.to("club-roles"), state: "event-scope")
                }
                CheinRow(CheinCopy(zh: "通知本场成员", en: "Notify members of this session").text(lang)) {
                    sheet = nil
                    session.open(CheinLink.to("club-notify"))
                }
            }
        }
    }

    private func eventMenuSheet(_ id: String) -> some View {
        let event = L08Data.events.first { $0.id == id }
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: event?.name ?? CheinCopy(zh: "活动", en: "Events"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "举报活动", en: "Report event").text(lang)) {
                    sheet = nil
                    session.open(CheinLink.to("report"))
                }
            }
        }
    }

    private var createThemeSheet: some View {
        let trimmed = themeName.trimmingCharacters(in: .whitespacesAndNewlines)
        let fonts = [
            CheinCopy(zh: "经典", en: "Classic"),
            CheinCopy(zh: "优雅", en: "Elegant"),
            CheinCopy(zh: "趣味", en: "Fun"),
            CheinCopy(zh: "打字机", en: "Typewriter"),
            CheinCopy(zh: "窄体", en: "Condensed")
        ]
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                Text(CheinCopy(zh: "新建主题", en: "New theme").text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(themeInk)
                Spacer(minLength: CheinSpace.side)
                CheinFormConfirm(isComplete: !trimmed.isEmpty, missing: CheinCopy(zh: "先给主题起个名字", en: "Name your theme first").text(lang)) {
                    finishTheme(trimmed)
                }
            }
            Text((trimmed.isEmpty ? CheinCopy(zh: "主题名称", en: "Theme name") : CheinCopy(zh: trimmed, en: trimmed)).text(lang))
                .font(.chein(themeTextStyle, weight: .bold))
                .foregroundStyle(trimmed.isEmpty ? CheinColor.textTertiary : themeInk)
                .fixedSize(horizontal: false, vertical: true)
            CheinField(CheinCopy(zh: "主题名称", en: "Theme name").text(lang), text: $themeName)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(Array(fonts.enumerated()), id: \.offset) { index, font in
                        CheinChip(font.text(lang), isOn: themeFont == index) { themeFont = index }
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(Array(themePalette.enumerated()), id: \.offset) { index, swatch in
                        Button {
                            themeColor = index
                        } label: {
                            Circle()
                                .fill(swatch.fill)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .padding(CheinRadius.xs)
                                .background(themeColor == index ? themeInk : swatch.fill, in: Circle())
                        }
                        .buttonStyle(L08PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "颜色 \(index + 1)", en: "Color \(index + 1)").text(lang)))
                    }
                }
            }
            CheinButton(CheinCopy(zh: "创建", en: "Create").text(lang), enabled: !trimmed.isEmpty, disabledReason: CheinCopy(zh: "先给主题起个名字", en: "Name your theme first").text(lang)) {
                finishTheme(trimmed)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private struct L08ThemeSwatch {
        let fill: Color
        let ink: Color
    }

    private var themePalette: [L08ThemeSwatch] {
        [
            L08ThemeSwatch(fill: CheinColor.success, ink: CheinColor.primaryText),
            L08ThemeSwatch(fill: CheinColor.accent, ink: CheinColor.primaryFill),
            L08ThemeSwatch(fill: CheinColor.textSecondary, ink: CheinColor.primaryText),
            L08ThemeSwatch(fill: CheinColor.primaryFill, ink: CheinColor.primaryText),
            L08ThemeSwatch(fill: CheinColor.warning, ink: CheinColor.primaryText),
            L08ThemeSwatch(fill: CheinColor.secondaryFill, ink: CheinColor.textPrimary),
            L08ThemeSwatch(fill: CheinColor.destructive, ink: CheinColor.primaryFill),
            L08ThemeSwatch(fill: CheinColor.sealInk, ink: CheinColor.primaryFill),
            L08ThemeSwatch(fill: CheinColor.surface, ink: CheinColor.textPrimary),
            L08ThemeSwatch(fill: CheinColor.ground, ink: CheinColor.textPrimary)
        ]
    }

    private var themeInk: Color {
        themePalette.indices.contains(themeColor) ? themePalette[themeColor].ink : CheinColor.primaryText
    }

    private var themeTextStyle: CheinTextStyle {
        switch themeFont {
        case 1: .title1
        case 2: .title2
        case 3: .title3
        case 4: .body
        default: .largeTitle
        }
    }

    private func finishTheme(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(CheinCopy(zh: "先给主题起个名字", en: "Name your theme first"))
            return
        }
        sheet = nil
        session.open(CheinLink.to("publish-topic"))
        session.say(CheinCopy(zh: "已创建「\(trimmed)」", en: "Created “\(trimmed)”"))
    }

    private func repostSheet(_ id: String) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L08Text(copy: CheinCopy(zh: "转发到我的主页？", en: "Repost to my profile?"), style: .title3, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L08Text(copy: CheinCopy(zh: "转发后会出现在你的主页和粉丝的动态里", en: "After reposting, it appears on your profile and in your followers' feeds"), style: .subhead, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            L08Group {
                CheinRow(CheinCopy(zh: "转发", en: "Repost").text(lang)) {
                    sheet = nil
                    if !id.isEmpty { reposted.insert(id) }
                    session.say(CheinCopy(zh: "已转发", en: "Reposted"))
                }
                CheinRow(CheinCopy(zh: "引用", en: "Quote").text(lang)) {
                    sheet = nil
                    session.open(CheinLink.to("post-compose"))
                }
            }
            CheinButton(L08Strings.cancel.text(lang), kind: .secondary) {
                sheet = nil
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func bullet(_ title: CheinCopy, _ detail: CheinCopy? = nil) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L08Text(copy: title, style: .body, weight: .semibold)
            if let detail { L08Text(copy: detail, style: .footnote, color: CheinColor.textSecondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func saveWelcome() {
        welcomeOverride = String(welcomeDraft.prefix(120))
        sheet = nil
        session.say(CheinCopy(zh: "欢迎语已保存", en: "Welcome message saved"))
    }

    private func submitApply() {
        let trimmed = applyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 60 else { return }
        sheet = nil
        roleState = "pending"
        session.ask(L08Dialog(
            title: CheinCopy(zh: "申请已提交", en: "Application submitted"),
            message: CheinCopy(zh: "等待审核。通过后才能查看成员名单和使用成员功能。", en: "Awaiting review. Once approved you can view the member list and use member features."),
            confirmTitle: CheinCopy(zh: "好的", en: "OK"),
            cancelTitle: nil,
            destructive: false,
            onConfirm: {}
        ))
    }

    private func saveEdit() {
        let trimmed = editBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(CheinCopy(zh: "内容不能为空", en: "Content can't be empty"))
            return
        }
        if case .editPost(let id) = sheet, let index = posts.firstIndex(where: { $0.id == id }) {
            posts[index].bodyOverride = trimmed
            posts[index].edited = true
        }
        sheet = nil
        session.say(CheinCopy(zh: "已保存", en: "Saved"))
    }

    private func toggleLike(_ post: L08Post) {
        guard let index = posts.firstIndex(where: { $0.id == post.id }) else { return }
        posts[index].liked.toggle()
        posts[index].likes += posts[index].liked ? 1 : -1
    }

    private func sendComment(_ post: L08Post) {
        let trimmed = commentDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(CheinCopy(zh: "先写点什么", en: "Write something first"))
            return
        }
        guard let index = posts.firstIndex(where: { $0.id == post.id }) else { return }
        posts[index].comments.append(L08Comment(id: UUID().uuidString, author: CheinCopy(zh: "探索者", en: "Explorer"), text: CheinCopy(zh: trimmed, en: trimmed), mine: true))
        commentDraft = ""
    }

    private func swipeDelete(_ post: L08Post) {
        guard let index = posts.firstIndex(where: { $0.id == post.id }) else { return }
        let snapshot = posts.remove(at: index)
        session.offerUndo(L08Strings.deleted) {
            posts.insert(snapshot, at: min(index, posts.count))
        }
    }

    private func confirmDeletePost(_ post: L08Post) {
        session.ask(L08Dialog(
            title: CheinCopy(zh: "删除这条动态？", en: "Delete this update?"),
            message: CheinCopy(zh: "删除后成员将看不到它，评论也会一并删除。", en: "Once deleted, members can no longer see it, and its comments are deleted too."),
            confirmTitle: CheinCopy(zh: "删除", en: "Delete"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                posts.removeAll { $0.id == post.id }
                session.say(L08Strings.deleted)
            }
        ))
    }

    private func confirmDeleteComment(postID: String, comment: L08Comment) {
        session.ask(L08Dialog(
            title: CheinCopy(zh: "删除这条评论？", en: "Delete this comment?"),
            message: CheinCopy(zh: "删除后无法恢复", en: "Can't be recovered after deletion"),
            confirmTitle: CheinCopy(zh: "删除", en: "Delete"),
            cancelTitle: L08Strings.cancel,
            destructive: true,
            onConfirm: {
                guard let index = posts.firstIndex(where: { $0.id == postID }) else { return }
                posts[index].comments.removeAll { $0.id == comment.id }
                session.say(L08Strings.deleted)
            }
        ))
    }

    private func askCamera() {
        session.ask(L08Dialog(
            title: CheinCopy(zh: "允许城瘾使用相机？", en: "Allow Chein to use the camera?"),
            message: CheinCopy(zh: "用于扫描玩家的核销码", en: "Used to scan players’ redemption codes"),
            confirmTitle: CheinCopy(zh: "允许", en: "Allow"),
            cancelTitle: L08Strings.cancel,
            destructive: false,
            onConfirm: { sheet = .scan }
        ))
    }
}

#Preview("club-detail") {
    L08Screen(pageID: "club-detail", state: "owner")
}
