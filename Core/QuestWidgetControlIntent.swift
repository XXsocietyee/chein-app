#if canImport(AppIntents) && os(iOS)
import AppIntents
import Foundation

/// Components r1 (C2): the action behind the iOS 18 Control Center / Lock Screen controls (开始漫游, 我的票).
/// Compiled into the app and the widget extension so the system can run it in the app (`openAppWhenRun`).
/// sys-shortcuts (12-22): run in the app, the control hands its native page id (`pageID`, a `CheinRoute` page) to the
/// app's intent intake (`QuestAppIntentIntake`), which opens it on the shell. Run in the widget extension it parks the
/// old page path in the App Group (`QuestWidgetStore.pendingRouteKey`) and the intake opens it when the app becomes
/// active. Opening a page starts, claims or pays nothing; the page keeps its own sign-in and consent gating.
public enum QuestControlRoute: String, AppEnum, CaseIterable {
    case roam
    /// Raw value `checkIn` is kept: a control the person already placed stores it. The control is now 我的票.
    case checkIn

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "widget.control.route"
    public static let caseDisplayRepresentations: [QuestControlRoute: DisplayRepresentation] = [
        .roam: "widget.control.roam",
        .checkIn: "widget.control.tickets",
    ]

    /// MP page: roam home (`pages/roam/index`) and 票夹 (`subpackageMember/signup/index`), the activities I joined with
    /// their 入场码 (same target as `QuestWidgetBoard.myActivities`). Kept as the parked value for the extension path.
    public var pagePath: String {
        switch self {
        case .roam: return "pages/roam/index"
        case .checkIn: return "subpackageMember/signup/index"
        }
    }

    /// The native page the control opens (`CheinRoute` page id): the 漫游 tab, or the ticket list (票夹).
    public var pageID: String {
        switch self {
        case .roam: return "roam"
        case .checkIn: return "ticket-wallet"
        }
    }

    /// The route a parked page path came from; nil for any other path.
    public init?(pagePath: String) {
        guard let route = Self.allCases.first(where: { $0.pagePath == pagePath }) else { return nil }
        self = route
    }
}

public struct QuestControlRouteIntent: AppIntent {
    public static let title: LocalizedStringResource = "widget.control.open"
    public static let openAppWhenRun = true
    public static let isDiscoverable = false

    /// Set by the app at launch (`QuestWidgetBoardPublisher.installControlRoute`); nil inside the widget extension.
    /// sys-shortcuts: no longer called. It routed through `MPNotificationTapRouter`, which the native shell never
    /// installs since 12-16, so a tap only parked the page. Kept so that assignment still compiles.
    @MainActor public static var handler: (@MainActor (String) -> Void)?

    /// Posted in the app when a control asks for a page; the intake then calls `takeRequest()`.
    public static let requested = Notification.Name("chein.control.routeRequested")

    /// The last route a control asked for in the app process, until the intake takes it.
    @MainActor private static var pending: QuestControlRoute?

    /// Returns and clears the route a control asked for in the app process.
    @MainActor public static func takeRequest() -> QuestControlRoute? {
        defer { pending = nil }
        return pending
    }

    @Parameter(title: "widget.control.route")
    public var route: QuestControlRoute

    public init() {}

    public init(route: QuestControlRoute) {
        self.route = route
    }

    /// True inside an app extension (the widget extension); the app itself is a `.app` bundle.
    static var runsInExtension: Bool { Bundle.main.bundleURL.pathExtension == "appex" }

    @MainActor
    public func perform() async throws -> some IntentResult {
        if Self.runsInExtension {
            QuestWidgetStore.setPendingRoute(route.pagePath)
        } else {
            Self.pending = route
            NotificationCenter.default.post(name: Self.requested, object: nil)
        }
        return .result()
    }
}
#endif
