import CheinRoute
import SwiftUI
import CheinDesign
import CheinAssets

// MARK: - club-detail cross-lane pushes with the prototype's params

/// A page pushed from 俱乐部详情 that another lane owns, with the params the prototype passes
/// (`data-push="friend-profile" data-params='{"name":"阿柚"}'` …). `L08Session.open` only carries a page id
/// and a state, so club-detail pushes these through its own `navigationDestination(item:)`.
struct L08DtPush: Hashable {
    let page: String
    let state: String
    let params: [String: String]
    let token: Int
}

enum L08DtLane {
    /// Pages this lane renders itself (`pages.txt`); they go through `L08Session.open` so they keep the session.
    static let pages: Set<String> = [
        "club-detail", "club-members", "club-mine", "club-badges", "club-apply", "club-create", "club-edit",
        "club-enroll", "club-join-requests", "club-roles", "club-group-code", "club-notify", "club-transfer", "club-ai-plan",
        "meetup-album",
        "club-calendar", "meetup-checkin"
    ]

    /// zz-club3 `chanFor(clubId)`: the channel conversation bound to a club (`P.chan.convs`: c1 → 外滩夜行俱乐部,
    /// c2 → 苏州河摄影社), falling back to c1.
    static func channel(for clubID: String) -> String {
        ["c1", "c2"].contains(clubID) ? clubID : "c1"
    }
}

/// The pushed page: the owning lane's real screen via `CheinRoutedPage`; the system back and swipe pop it.
struct L08DtPushedPage: View {
    let push: L08DtPush
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang

    var body: some View {
        page
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinPaper.ground)
        .preference(key: CheinInnerNavigation.self, value: true)
        .environment(\.l08Root, false)
        .environment(\.cheinSystemBack, sessionBacked)
        // QA-111 (NATIVE-RULES R1): this page is always a `navigationDestination` push, so the bar shows the system
        // back and edge swipe. The page it hosts (member 主页, 客户, 主题详情 …) must not add its lane-root back too.
        .environment(\.cheinPushedPage, true)
    }

    @ViewBuilder private var page: some View {
        if push.page == "club-chat", let sessionPage, let id = push.params["id"] {
            sessionPage(CheinSessionPage.clubChat(id: id))
        } else if push.page == "member-profile", let sessionPage, let id = push.params["id"] {
            sessionPage(CheinSessionPage.memberProfile(id: id))
        } else {
            // `club-director` is the office lane's approved page (live through `L09DirectorData`, with the link's
            // `activityId`); it no longer bridges to the old `PlayDirectorView`.
            CheinRoutedPage(id: push.page, state: push.state, params: push.params) {
                fallback
            }
        }
    }

    /// Previews and unit tests run without the app resolver: a plain titled page.
    private var fallback: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Image(systemName: "arrow.right.circle")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinPaper.card, in: Circle())
                .padding(.horizontal, CheinSpace.side)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(CheinPaper.ground)
        .navigationTitle(L08ExternalTitle.title(push.page).text(lang))
    }

    /// An App session page (e.g. the club group chat) sits under this stack's system bar, whose back pops it.
    private var sessionBacked: Bool {
        sessionPage != nil && (push.page == "club-chat" || CheinSessionPage.pathUnlessNative(for: push.page) != nil)
    }
}

// MARK: - club post author (帖文 avatar + name)

/// QA-257: a club post's avatar and name open the same page. A live post with the author's member id opens that
/// member's 主页 (as a members-tab row does); a sample post opens the prototype profile by name.
enum L08PostAuthor {
    static func memberID(of post: L08Post, live: Bool) -> String? {
        guard live, let id = post.authorID, id > 0 else { return nil }
        return String(id)
    }

    /// The avatar's +/✓ follow badge is a sample-only local toggle. Its 44 pt hit square sat over most of the 44 pt
    /// avatar, so on a live post the avatar tap toggled the badge instead of opening the profile.
    static func showsFollowBadge(_ post: L08Post, live: Bool) -> Bool {
        !post.mine && !live
    }
}

// MARK: - 管理 tab with live data (no sample content taken for real)

struct L08ManageRoute: Equatable {
    let page: String
    let params: [String: String]
}

/// What the club page's 管理 tab and its sheets may show for a live club. Everything here that has no live reader is
/// sample content (苏州河胶片计划, sample merchants, an invite from 老码头咖啡 …): a live owner or manager must never
/// see it as theirs, so a live club gets the real value when the page reads one and nothing otherwise.
enum L08ManageLive {
    /// The owner's folds: 自由探索期次, 可对接商家, 可对接的活动, 收到的合作邀约, 我发出的邀约. All five are samples.
    static let ownerSampleFolds = ["editions", "merchants", "coop-pool", "received", "sent"]

    static func ownerFolds(owner: Bool, live: Bool) -> [String] {
        owner && !live ? ownerSampleFolds : []
    }

    /// 成员与活动概况: the sample cells. Live, the project count is the theme list and plays, completions and the rate
    /// come from `L08ClubNumbersCells` (owner only, where `L08ClubNumbersData` is live).
    static func overviewStats(live: Bool) -> [String] {
        live ? ["projects"] : ["projects", "plays", "completions", "rate"]
    }

    /// The 现在要做 card. A live owner's state is only `owner` (or the first-use `manage-empty`), which the prototype
    /// maps to 邀请商家 with a timeline and a primary that opens the sample merchants. With live data the card offers
    /// 开一场 instead; every stage that lands on a sample fold or a sample project does the same.
    static func stage(_ role: L08Role, live: Bool) -> L08OwnerStage? {
        guard let stage = role.stage else { return nil }
        guard live, role.owner else { return stage }
        switch stage {
        case .invite, .pending, .accepted, .coop, .recruit, .price, .contract: return .run
        default: return stage
        }
    }

    /// 扫码 / 扫码核销 opens a simulated scan (模拟识别成功 → a sample registration): samples only.
    static func scanShown(_ allowed: Bool, live: Bool) -> Bool { allowed && !live }

    /// 编辑历史 with its two sample versions: samples only (a live post reads its own through `L08PostManageData`).
    static func historyShown(edited: Bool, live: Bool) -> Bool { edited && !live }

    /// 场次工具 · 通知本场成员 sends the sample session `a1`; a live 项目 row is a theme with no session id.
    static func sessionNotifyShown(live: Bool) -> Bool { !live }

    /// 场次工具 · 分配领队与核销员 has no session id in live (the 项目 row is a theme), so it would open the club-wide
    /// roles under a session label: samples only.
    static func sessionRolesShown(live: Bool) -> Bool { !live }

    /// Where a 活动 card (and, with live data, a 管理 · 项目 row) goes. A live row is a club theme (QA-372): the theme
    /// page. Samples open the prototype's activity page.
    static func themeRoute(id: String, clubID: String, live: Bool) -> L08ManageRoute {
        live
            ? L08ManageRoute(page: "topic-detail", params: ["id": id, "via": "session", "clubId": clubID])
            : L08ManageRoute(page: "activity-detail", params: ["id": id, "clubId": clubID])
    }

    /// A 管理 · 项目 row: the project console for samples; the theme page with live data (the console has no live page).
    static func projectRoute(id: String, clubID: String, live: Bool) -> L08ManageRoute {
        live
            ? themeRoute(id: id, clubID: clubID, live: true)
            : L08ManageRoute(page: "club-topic-detail", params: ["topicId": id, "clubId": clubID])
    }

    /// A live manager's 项目 row: the theme console with the club it belongs to. L10 opens the console where its live
    /// reader is available and the theme page otherwise (players never get this route).
    static func consoleRoute(id: String, clubID: String) -> L08ManageRoute {
        L08ManageRoute(page: "club-topic-detail", params: ["topicId": id, "clubId": clubID])
    }

    /// A 项目 row's picture: the live cover when there is one, otherwise the shared stand-in (never a blank card).
    static func remoteCover(_ path: String) -> URL? {
        guard let url = URL(string: path), url.scheme == "https" || url.scheme == "http" else { return nil }
        return url
    }
}

// MARK: - busy pill (A.busy: the label gives way to a spinner for 700–900 ms, then the action runs)

struct L08DtBusyPill: View {
    let title: String
    var primary: Bool = true
    var destructive: Bool = false
    var busy: Bool = false
    var haptic: CheinHaptic = .light
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(ink)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L08PressStyle())
        .cheinHaptic(haptic, trigger: taps)
        .accessibilityAddTraits(busy ? .updatesFrequently : [])
    }

    private var ink: Color {
        if destructive { return CheinColor.destructive }
        return primary ? CheinPaper.onPrimary : CheinPaper.ink
    }

    private var fill: Color {
        if destructive { return CheinColor.destructive.opacity(0.16) }
        return primary ? CheinPaper.primary : CheinColor.secondaryFill
    }
}

/// `.cyt-fill` tab bar of the club page: equal-width 44 pt tabs, a 36 pt × 3 pt bar under the selected label that
/// springs across (left .42s cubic-bezier(.3,1.35,.5,1)), and a hairline under the whole bar.
struct L08DtFillTabs: View {
    let labels: [CheinCopy]
    let selected: Int
    let select: (Int) -> Void
    @Environment(\.cheinLang) private var lang
    @Namespace private var bar

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                Button {
                    select(index)
                } label: {
                    Text(label.text(lang))
                        .font(.chein(.subhead, weight: selected == index ? .bold : .semibold))
                        .foregroundStyle(selected == index ? CheinPaper.ink : CheinPaper.ink3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if selected == index {
                                Capsule()
                                    .fill(CheinPaper.ink)
                                    .frame(width: 36, height: 3)
                                    .matchedGeometryEffect(id: "l08dt-tab-bar", in: bar)
                                    .offset(y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L08PressStyle())
                .accessibilityAddTraits(selected == index ? .isSelected : [])
            }
        }
        .frame(minHeight: CheinHit.minimum)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinPaper.ink.opacity(0.08))
                .frame(height: 1)
        }
        .animation(CheinMotion.pop, value: selected)
        .accessibilityElement(children: .contain)
    }
}

/// `.clubs-a-now .k i`: a 7 pt green dot that breathes (clubs-a-pulse 1.6 s, opacity 1 → .3).
struct L08DtPulseDot: View {
    @State private var dim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .fill(CheinColor.success)
            .frame(width: 7, height: 7)
            .opacity(dim ? 0.3 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.sheet.speed(0.25).repeatForever(autoreverses: true)) { dim = true }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - centred state tile (c7 `.state-box`: icon tile on soft rings, title, one line, one action)

/// club-detail's empty / error / gone tile: a 64 pt card tile (20 pt corners, hairline, soft shadow) on two faint
/// rings (+20 / +42 pt), a 20 pt bold title, one 15 pt ink3 line and one intrinsic-width 44 pt primary capsule.
/// Lane-private until the kit has it (kit request: `CheinStateTile`).
struct L08DtStateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var primary: CheinCopy? = nil
    var onPrimary: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L08StateTile(symbol: symbol, title: title, detail: detail, primary: primary, onPrimary: onPrimary)
    }
}
