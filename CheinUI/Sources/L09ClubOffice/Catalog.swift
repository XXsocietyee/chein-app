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
        ),
        // ui2-1222: `proto/pages/zz-bets-clubs/zz-invite-log.js` (商家邀请记录).
        CheinPageSpec(
            id: "invite-log",
            title: "邀请记录",
            states: InviteLogScreen.states
        ),
        // Parity 1220: `proto/pages/clubs-b/club-live-board.js` (owner round 3, 12-19).
        CheinPageSpec(
            id: "club-live-board",
            title: "队伍状态",
            states: LiveBoardScreen.states
        ),
        // ui2-1222: `proto/pages/zz-bets-clubs/zz-station-codes.js`.
        CheinPageSpec(
            id: "station-codes",
            title: "站点码",
            states: StationCodesPage.states
        ),
        // ui2-1222 round 3: `proto/pages/zz-bets-clubs/zz-lead-group.js` (带队).
        CheinPageSpec(
            id: "lead-group",
            title: "带队",
            states: LeadGroupScreen.states
        )
    ]

    public static func screen(id: String, state: String = "normal") -> some View {
        OfficeEntry(id: id, state: state, params: [:])
    }

    /// The same entry with the link's query (`clubId`, `memberId`, `registrationId`), so a live page reads the
    /// record the link names. `CheinAppRoot` can pass its `params` here instead of calling `screen(id:state:)`.
    public static func screen(id: String, state: String, params: [String: String]) -> some View {
        OfficeEntry(id: id, state: state, params: params)
    }

    /// The app root hands these on (`CheinAppRoot`): an office page reads the club, session, member or check-in its
    /// link names. Positive whole numbers only, so a prototype id (`c1`, `t1`) never reaches a live read.
    public static let readsRouteIDs = true
    static let routeKeys: Set<String> = [
        "clubId", "activityId", "sessionId", "memberId", "registrationId", "topicId", "eventId", "settleClub"
    ]

    public static func routeParams(_ params: [String: String]) -> [String: String] {
        params.filter { (entry: (key: String, value: String)) -> Bool in
            guard routeKeys.contains(entry.key), let value = Int(entry.value) else { return false }
            return value > 0
        }
    }

    /// Wave 2: every office page reads live data once the app registered `L09ClubOfficeData`, so a signed-in
    /// account never sees the old club screens from this lane.
    static let livePageIDs: Set<String> = [
        "club-workbench", "club-settlement", "club-checkin", "club-customers", "club-customer-detail",
        "station-codes",
        "club-event-ops", "club-governance", "club-payout", "club-live-board"
        , "lead-group"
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
        case "invite-log":
            InviteLogScreen(state: state, topicID: L09Params.int(params, "topicId"))
        case "club-live-board":
            LiveBoardScreen(state: state, activityID: L09Params.int(params, "activityId"))
        case "station-codes":
            StationCodesPage(state: state, params: params)
        case "lead-group":
            LeadGroupScreen(state: state, eventID: L09Params.int(params, "eventId") ?? L09Params.int(params, "activityId"))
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

    var body: some View {
        if isLive {
            OfficeHost {
                L09ClubOffice.page(id: id, state: "normal", params: params)
            }
            .environment(\.officeParams, params)
        } else if let sessionPage {
            if id == "club-director",
               let activityID = params["activityId"].flatMap(Int.init), activityID > 0,
               let desk = CheinData.resolve(CheinDirectorDesk.self) {
                desk.page(activityID: activityID)
            } else if let destination = L09ClubOffice.hostedDestination(for: id),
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
