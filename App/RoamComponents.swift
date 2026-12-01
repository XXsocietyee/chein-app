import SwiftUI

extension RoamMapItem {
    var symbol: String {
        switch self {
        case .place(let place): return place.type == 2 ? "storefront" : "mappin"
        case .route: return "point.topleft.down.to.point.bottomright.curvepath"
        case .event(let event): return event.kind == "topic" ? "map" : "calendar"
        case .player: return "figure.walk"
        }
    }
    var kindLabel: LocalizedStringKey {
        switch self {
        case .place(let place): return place.type == 2 ? "roam.filter.merchant" : "roam.filter.city"
        case .route: return "roam.layer.routes"
        case .event(let event): return event.kind == "topic" ? "roam.filter.topic" : "roam.filter.activity"
        case .player: return "roam.layer.players"
        }
    }
    var address: String? {
        switch self {
        case .place(let place): return place.address
        case .route(let node): return node.address
        case .event(let event): return event.addressName
        case .player: return nil
        }
    }
    var distance: Double? {
        switch self {
        case .route(let node): return node.distance
        case .event(let event): return event.distance
        default: return nil // Never compute a precise player distance.
        }
    }
}
struct RoamTitle: View {
    let value: String
    init(_ value: String) { self.value = value }
    var body: some View {
        if value.isEmpty { Text("roam.unnamed") } else { Text(verbatim: value) }
    }
}
struct RoamDistanceLabel: View {
    let meters: Double
    var body: some View {
        LabeledContent("roam.distanceFromArea") {
            Text(Measurement(value: meters, unit: UnitLength.meters), format: .measurement(width: .abbreviated, usage: .road))
                .monospacedDigit()
        }
        .cyText(.meta).foregroundStyle(.secondary)
    }
}
enum RoamScreenIssue {
    case notConfigured, unauthorized, areaRequired, notFound, failed
    init(error: Error) {
        if error as? APIError == .notConfigured { self = .notConfigured }
        else if error as? APIError == .unauthorized { self = .unauthorized }
        else if error as? RoamReadFailure == .searchAreaRequired { self = .areaRequired }
        else if error as? RoamReadFailure == .nodeNotFound { self = .notFound }
        else { self = .failed }
    }
    var title: LocalizedStringKey {
        switch self {
        case .notConfigured: return "roam.notConfigured"
        case .unauthorized: return "roam.signInRequired"
        case .areaRequired: return "roam.areaRequired"
        case .notFound: return "roam.notFound"
        case .failed: return "roam.failed"
        }
    }
    var message: LocalizedStringKey {
        switch self {
        case .notConfigured: return "roam.notConfiguredHint"
        case .unauthorized: return "roam.signInHint"
        case .areaRequired: return "roam.areaRequiredHint"
        case .notFound: return "roam.notFoundHint"
        case .failed: return "roam.failedHint"
        }
    }
}
struct RoamStatusView: View {
    let issue: RoamScreenIssue
    var retry: (() -> Void)? = nil
    /// Offered only for `.unauthorized`; hosts without a sign-in route leave it nil.
    var onSignIn: (() -> Void)? = nil
    /// mp-states r3: the page's MP failure title (POI detail: 节点无法打开). Other issues keep their shared titles.
    var failureTitle: LocalizedStringKey? = nil
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    /// k60-states F25: a host that passes no `onSignIn` still gets the root 登录 (sheet over the page, else the 我的 tab),
    /// so a signed-out roam page is never a dead end. Nil only when neither exists (no dead button).
    private var signInAction: (() -> Void)? { onSignIn ?? rootSignIn.signedOutAction(fallback: rootTabSwitch) }
    private var canRetry: Bool { if case .failed = issue, retry != nil { return true } else { return false } }
    private var title: LocalizedStringKey {
        if case .failed = issue, let failureTitle { return failureTitle }
        return issue.title
    }
    var body: some View {
        // mp-states r3: one ContentUnavailableView — title, the hint as its description, one action
        // (`.borderedProminent` 登录 when signed out, `.bordered` 重试 on a failure). Same copy and identifier as before.
        Group {
            if case .unauthorized = issue, let signIn = signInAction {
                CYEmptyState(systemImage: "map", title, detail: issue.message, actionTitle: "auth.signIn", actionIdentifier: "roam.signIn",
                             actionStyle: .primary, action: signIn)
            } else {
                CYEmptyState(systemImage: "map", title, detail: issue.message, actionTitle: canRetry ? "action.retry" : nil, action: retry)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("roam.error")
    }
}
