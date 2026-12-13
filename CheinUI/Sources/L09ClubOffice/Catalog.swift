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
            states: ["normal", "error"]
        ),
        CheinPageSpec(
            id: "club-checkin",
            title: "核销详情",
            states: ["normal", "pending", "contacted", "refunded", "reviewed", "refunding", "refund-failed", "refund-unknown", "loading", "no-permission", "expired", "error"]
        ),
        CheinPageSpec(
            id: "club-customers",
            title: "客户",
            states: ["normal", "loading", "empty", "no-match", "error", "offline", "no-permission", "missing-param"]
        ),
        CheinPageSpec(
            id: "club-customer-detail",
            title: "客户",
            states: ["normal", "no-amount", "no-records", "editing", "save-failed", "loading", "no-permission", "refused", "error"]
        ),
        CheinPageSpec(
            id: "club-settlement",
            title: "俱乐部结算",
            states: ["normal", "admin", "zero-balance", "empty", "clubs", "loading", "error", "offline", "missing-param"]
        ),
        CheinPageSpec(
            id: "club-payout",
            title: "个人收款",
            states: ["normal", "bound", "paused", "binding", "loading", "error", "missing-param", "no-club"]
        ),
        CheinPageSpec(
            id: "club-event-ops",
            title: "活动运营",
            states: ["normal", "hub", "editing", "cancelled", "cancel-failed", "roster-error", "series-error", "topics-error", "empty", "loading", "error", "offline", "no-permission", "missing-param"]
        ),
        CheinPageSpec(
            id: "club-governance",
            title: "成员治理",
            states: ["normal", "admin", "report", "appeal", "appeal-none", "empty", "loading", "error", "offline", "no-permission", "missing-param"]
        )
    ]

    /// Every screen is mounted inside `OfficeHost`, which supplies the
    /// `office` environment (toasts + haptics, linked-page push with
    /// swipe-back, share sheet). Without it those actions are no-ops.
    public static func screen(id: String, state: String = "normal") -> some View {
        return OfficeHost {
            page(id: id, state: state)
        }
    }

    @ViewBuilder
    static func page(id: String, state: String) -> some View {
        switch id {
        case "club-workbench":
            WorkbenchScreen(state: state)
        case "club-checkin":
            CheckinScreen(state: state)
        case "club-customers":
            CustomersScreen(state: state)
        case "club-customer-detail":
            CustomerDetailScreen(state: state)
        case "club-settlement":
            SettlementScreen(state: state)
        case "club-payout":
            PayoutScreen(state: state)
        case "club-event-ops":
            EventOpsScreen(state: state)
        case "club-governance":
            GovernanceScreen(state: state)
        default:
            CheinRoutedPage(id: id, state: state)
        }
    }
}
