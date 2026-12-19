import CheinRoute
import CheinDesign
import SwiftUI

public enum L09ClubOffice {
    /// Page ids, titles, and states match the prototype registrations in
    /// `proto/pages/clubs-b/club-ops.js` and `club-ops2.js`. Do not invent ids.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "club-workbench",
            title: "俱乐部管理",
            states: ["normal", "error", "signed-out", "no-permission", "pick-club", "offline", "gone", "admin-removed"]
        ),
        CheinPageSpec(
            id: "club-checkin",
            title: "核销详情",
            states: ["normal", "pending", "contacted", "refunded", "reviewed", "refunding", "refund-failed", "refund-unknown", "loading", "no-permission", "expired", "error", "signed-out"]
        ),
        CheinPageSpec(
            id: "club-customers",
            title: "客户",
            states: ["normal", "loading", "empty", "no-match", "error", "offline", "no-permission", "missing-param", "signed-out"]
        ),
        CheinPageSpec(
            id: "club-customer-detail",
            title: "客户",
            states: ["normal", "no-amount", "no-records", "editing", "save-failed", "loading", "no-permission", "refused", "error", "save-unconfirmed", "signed-out"]
        ),
        CheinPageSpec(
            id: "club-settlement",
            title: "俱乐部结算",
            states: ["normal", "admin", "zero-balance", "empty", "clubs", "loading", "error", "offline", "missing-param", "signed-out", "export-failed"]
        ),
        CheinPageSpec(
            id: "club-payout",
            title: "个人收款",
            states: ["normal", "bound", "paused", "binding", "loading", "error", "missing-param", "no-club", "bind-failed", "unbind-failed"]
        ),
        CheinPageSpec(
            id: "club-event-ops",
            title: "活动运营",
            states: ["normal", "hub", "editing", "cancelled", "cancel-failed", "roster-error", "series-error", "topics-error", "empty", "loading", "error", "offline", "no-permission", "missing-param", "cancel-readback"]
        ),
        CheinPageSpec(
            id: "club-governance",
            title: "成员治理",
            states: ["normal", "admin", "report", "appeal", "appeal-none", "empty", "loading", "error", "offline", "no-permission", "missing-param"]
        ),
        // N2 (12-17): the host console from `proto/pages/clubs-b/club-director.js` (owner review pending).
        CheinPageSpec(
            id: "club-director",
            title: "活动导演台",
            states: DirectorScreen.states
        )
    ] + (CheinFeature.v4Review1219 ? [
        // v4 (owner 12-19): 队伍与答题 for the director / leader (proto/pages/clubs-b/club-live-board.js).
        CheinPageSpec(id: "club-live-board", title: "队伍与答题", states: LiveBoardScreen.states)
    ] : [])

    public static func screen(id: String, state: String = "normal") -> some View {
        OfficeEntry(id: id, state: state, params: [:])
    }

    /// The same entry with the link's query (`clubId`, `memberId`, `registrationId`), so a live page reads the
    /// record the link names. `CheinAppRoot` can pass its `params` here instead of calling `screen(id:state:)`.
    public static func screen(id: String, state: String, params: [String: String]) -> some View {
        OfficeEntry(id: id, state: state, params: params)
    }

    /// Wave 2: every office page reads live data once the app registered `L09ClubOfficeData`, so a signed-in
    /// account never sees the old club screens from this lane.
    static let livePageIDs: Set<String> = [
        "club-workbench", "club-settlement", "club-checkin", "club-customers", "club-customer-detail",
        "club-event-ops", "club-governance", "club-payout"
    ]

    /// Re-select real records in the host. Only the host may decide whether settlement is available.
    static func hostedDestination(for id: String) -> String? {
        switch id {
        case "club-workbench", "club-checkin", "club-customers", "club-customer-detail",
             "club-event-ops", "club-governance":
            "club-workbench"
        case "club-settlement":
            "club-settlement"
        default:
            nil
        }
    }

    @ViewBuilder
    static func page(id: String, state: String) -> some View {
        page(id: id, state: state, params: [:])
    }

    @ViewBuilder
    static func page(id: String, state: String, params: [String: String]) -> some View {
        switch id {
        case "club-workbench":
            WorkbenchScreen(state: state)
        case "club-checkin":
            CheckinScreen(state: state)
        case "club-customers":
            CustomersScreen(state: state)
        case "club-customer-detail":
            CustomerDetailScreen(state: state, memberId: L09Params.int(params, "memberId") ?? 41)
        case "club-settlement":
            SettlementScreen(state: state)
        case "club-payout":
            PayoutScreen(state: state)
        case "club-event-ops":
            EventOpsScreen(state: state)
        case "club-governance":
            GovernanceScreen(state: state)
        case "club-director":
            DirectorScreen(state: state)
        case "club-live-board" where CheinFeature.v4Review1219:
            LiveBoardScreen(state: state)
        default:
            CheinRoutedPage(id: id, state: state, params: params)
        }
    }
}

private struct OfficeEntry: View {
    let id: String
    let state: String
    let params: [String: String]
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.dismiss) private var dismiss

    /// Signed in with `L09ClubOfficeData` registered: the page itself, reading live data (wave 2 — no office id
    /// bridges to an old screen any more). The page's own state follows the live read, so it starts at `normal`.
    @MainActor private var isLive: Bool {
        sessionPage != nil && CheinData.resolve(L09ClubOfficeData.self) != nil && L09ClubOffice.livePageIDs.contains(id)
    }

    /// v4 review (Debug only): the director console and its live board open as the review sample in the signed-in app.
    private var v4Review: Bool {
        CheinFeature.v4Review1219 && ["club-director", "club-live-board"].contains(id)
    }

    var body: some View {
        if isLive || (sessionPage != nil && v4Review) {
            OfficeHost {
                L09ClubOffice.page(id: id, state: v4Review ? state : "normal", params: params)
            }
            .environment(\.officeParams, params)
        } else if let sessionPage {
            if let destination = L09ClubOffice.hostedDestination(for: id),
               let path = CheinSessionPage.path(for: destination) {
                sessionPage(path)
            } else {
                OfficePage(
                    title: id == "club-payout"
                        ? CheinCopy(zh: "个人收款", en: "Personal payments")
                        : CheinCopy(zh: "俱乐部管理", en: "Club management"),
                    onBack: {
                        if let localBack { localBack() }
                        else if !CheinRoute.exitRoute() { dismiss() }
                    }
                ) {
                    OfficeStatus(symbol: "exclamationmark.triangle",
                                 title: CheinCopy(zh: "此功能暂不可用", en: "This feature is currently unavailable"))
                }
            }
        } else {
            OfficeHost {
                L09ClubOffice.page(id: id, state: state, params: params)
            }
            .environment(\.officeParams, params)
        }
    }
}
