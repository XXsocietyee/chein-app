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

    public static func screen(id: String, state: String = "normal") -> some View {
        OfficeEntry(id: id, state: state)
    }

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

private struct OfficeEntry: View {
    let id: String
    let state: String
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.dismiss) private var dismiss

    /// `club-workbench` and `club-settlement` read live data natively once the app registered `L09ClubOfficeData`.
    /// The other office ids that the host re-selects through `club-workbench` (check-in, customers, event ops,
    /// governance) open the same live workbench, which resolves the owned club and opens its 管理 tab.
    static let livePages: Set<String> = ["club-workbench", "club-settlement"]

    @MainActor private var liveDestination: String? {
        guard sessionPage != nil, CheinData.resolve(L09ClubOfficeData.self) != nil,
              let destination = L09ClubOffice.hostedDestination(for: id),
              OfficeEntry.livePages.contains(destination) else { return nil }
        return destination
    }

    var body: some View {
        if let destination = liveDestination {
            OfficeHost {
                L09ClubOffice.page(id: destination, state: "normal")
            }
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
                L09ClubOffice.page(id: id, state: state)
            }
        }
    }
}
