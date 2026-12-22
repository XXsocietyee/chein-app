import AppIntents
import CheinRoute
import Foundation
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Design P1 L9 (P-016 / G-089) + sys-shortcuts (12-22): Siri, Spotlight and Shortcuts entries — 开始漫游, 继续故事,
/// 打开城市护照, 我的票, 我的队伍. Each intent only opens the app on a native page (`CheinRoute` page id) of the
/// shell. Opening a page starts, claims or pays nothing and sends no request of its own; the page keeps its sign-in
/// gating, so a signed-out person sees the page's own signed-out state and its 登录 returns to that page.
///
/// Before 12-22 the intents opened old mini-program paths through `MPNotificationTapRouter.open(pagePath:)`. Since the
/// old screens were retired (12-16) the native shell never installs a session on that router, so the route was only
/// parked and the app opened on whatever was on screen. They now go through `QuestAppIntentInbox` instead.
enum QuestAppIntentPage: Hashable {
    /// The 漫游 tab (was MP `pages/roam/index`); the walk itself starts from there with its consent and location prompts.
    case roam
    /// 我的参与, the stories I joined, where a story is picked up again (was MP `subpackageMember/mycanyu/mycanyu`).
    case stories
    /// 漫游护照, the city passport (was the MP stamp album `subpackageP3/pages/stamp-album/index/index`, now one row
    /// inside the passport).
    case passport
    /// 票夹, the ticket list (same page as the 我的票 control).
    case tickets
    /// 我的队伍, every team I am in.
    case teams
    /// The running session's own page, where its 队伍 button and sheet are.
    case runningTeam(PlaySessionScope)

    /// The `CheinRoute` page id the shell opens.
    var pageID: String {
        switch self {
        case .roam: return "roam"
        case .stories: return "participation-list"
        case .passport: return "roam-passport"
        case .tickets: return "ticket-wallet"
        case .teams: return "my-teams"
        case .runningTeam: return "play-session"
        }
    }

    /// Only the vetted scope of a running session (`activityId` or `topicId`), nothing else.
    var params: [String: String] {
        if case .runningTeam(let scope) = self { return scope.fields }
        return [:]
    }

    var request: CheinOpenRequest { CheinOpenRequest(page: pageID, params: params) }

    /// The page a control opens (开始漫游 → the 漫游 tab, 我的票 → the ticket list).
    init(control route: QuestControlRoute) {
        switch route {
        case .roam: self = .roam
        case .checkIn: self = .tickets
        }
    }
}

enum QuestAppIntentRoute {
    /// The scope of the play session that is running now, while its run can be managed; nil when none runs.
    /// Set by `QuestLiveActivityCenter` (see the PR's shared entries); nil means 我的队伍 opens my teams.
    @MainActor static var runningPlay: (@MainActor () -> PlaySessionScope?)?

    /// The running session's page when one runs, else my teams. Never a position, a distance or a name.
    static func teamPage(running: PlaySessionScope?) -> QuestAppIntentPage {
        guard let running, running.isValid else { return .teams }
        return .runningTeam(running)
    }

    @MainActor static func open(_ page: QuestAppIntentPage) {
        QuestAppIntentInbox.shared.post(page)
    }
}

/// Holds the page an intent or a control asked for until the shell takes it. An intent that launches the app runs
/// before the shell exists; the intake reads the page when it appears.
@MainActor final class QuestAppIntentInbox: ObservableObject {
    static let shared = QuestAppIntentInbox()
    @Published private(set) var pending: CheinOpenRequest?

    func post(_ page: QuestAppIntentPage) { pending = page.request }

    /// A page asked for outside the intents (notification taps, `MPNotificationTapRouter`), already as a request.
    func post(_ request: CheinOpenRequest) { pending = request }

    /// Moves a control's request (in the app, or parked by the widget extension) into the inbox.
    func collectControls() {
        if let route = QuestControlRouteIntent.takeRequest() {
            post(QuestAppIntentPage(control: route))
        } else if let path = QuestWidgetStore.takePendingRoute(), let route = QuestControlRoute(pagePath: path) {
            post(QuestAppIntentPage(control: route))
        }
    }

    func take() -> CheinOpenRequest? {
        defer { pending = nil }
        return pending
    }
}

/// Applied on the native shell next to `NativeSessionLinkIntake` (see the PR's shared entries): opens the page an
/// intent or a control asked for through the shell's own open request, the same way a link opens a page.
@MainActor struct QuestAppIntentIntake: ViewModifier {
    @ObservedObject private var inbox = QuestAppIntentInbox.shared
    @Binding private var open: CheinOpenRequest?
    @Environment(\.scenePhase) private var phase

    init(open: Binding<CheinOpenRequest?>) {
        _open = open
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: inbox.pending?.id, initial: true) { _, _ in deliver() }
            .onReceive(NotificationCenter.default.publisher(for: QuestControlRouteIntent.requested)) { _ in deliver() }
            .onChange(of: phase, initial: true) { _, next in
                if next == .active { deliver() }
            }
    }

    private func deliver() {
        inbox.collectControls()
        if let request = inbox.take() { open = request }
    }
}

struct StartRoamIntent: AppIntent {
    static let title: LocalizedStringResource = "appIntent.roam.title"
    static let description: IntentDescription? = IntentDescription("appIntent.roam.description")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuestAppIntentRoute.open(.roam)
        return .result()
    }
}

struct ContinueStoryIntent: AppIntent {
    static let title: LocalizedStringResource = "appIntent.story.title"
    static let description: IntentDescription? = IntentDescription("appIntent.story.description")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuestAppIntentRoute.open(.stories)
        return .result()
    }
}

struct OpenPassportIntent: AppIntent {
    static let title: LocalizedStringResource = "appIntent.passport.title"
    static let description: IntentDescription? = IntentDescription("appIntent.passport.description")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuestAppIntentRoute.open(.passport)
        return .result()
    }
}

/// 我的票: the ticket list (票夹), the same page as the 我的票 control.
struct OpenMyTicketsIntent: AppIntent {
    static let title: LocalizedStringResource = "appIntent.tickets.title"
    static let description: IntentDescription? = IntentDescription("appIntent.tickets.description")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuestAppIntentRoute.open(.tickets)
        return .result()
    }
}

/// 我的队伍: the running session's page (its 队伍 sheet) when one runs, else my teams. It only opens the app: Siri never
/// says, shows or returns a position, a distance or a teammate's name, so the result carries no value and no dialog.
struct WhereIsMyTeamIntent: AppIntent {
    static let title: LocalizedStringResource = "appIntent.team.title"
    static let description: IntentDescription? = IntentDescription("appIntent.team.description")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuestAppIntentRoute.open(QuestAppIntentRoute.teamPage(running: QuestAppIntentRoute.runningPlay?()))
        return .result()
    }
}

/// App Shortcuts (no setup needed). Phrases are translated in `Resources/AppShortcuts.xcstrings`. Nothing here buys.
struct QuestAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartRoamIntent(),
                    phrases: ["Start a roam in \(.applicationName)", "\(.applicationName) start roaming"],
                    shortTitle: "appIntent.roam.short", systemImageName: "figure.walk")
        AppShortcut(intent: ContinueStoryIntent(),
                    phrases: ["Continue my story in \(.applicationName)", "\(.applicationName) continue story"],
                    shortTitle: "appIntent.story.short", systemImageName: "book")
        AppShortcut(intent: OpenPassportIntent(),
                    phrases: ["Open my passport in \(.applicationName)", "\(.applicationName) open passport"],
                    shortTitle: "appIntent.passport.short", systemImageName: "book.closed")
        AppShortcut(intent: OpenMyTicketsIntent(),
                    phrases: ["Show my tickets in \(.applicationName)", "Open my \(.applicationName) tickets",
                              "\(.applicationName) my tickets"],
                    shortTitle: "appIntent.tickets.short", systemImageName: "ticket")
        AppShortcut(intent: WhereIsMyTeamIntent(),
                    phrases: ["Where is my team in \(.applicationName)", "Open my team in \(.applicationName)",
                              "\(.applicationName) my team"],
                    shortTitle: "appIntent.team.short", systemImageName: "person.3")
    }
}
