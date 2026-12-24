#if DEBUG
import CheinRoute
import Foundation

/// The live wallet pages with scripted answers: states `live`, `live-empty` and `live-error` in CheinHost and
/// previews, beside the approved pages' sample states. They draw what Release draws (the live read, its states and
/// its hidden sample-only parts). The app itself never shows them.
@MainActor
final class L14LiveSample: L14WalletData {
    enum Mode { case filled, empty, failed }

    let mode: Mode

    init(mode: Mode) {
        self.mode = mode
    }

    /// `live`, `live-empty`, `live-error`; nil for every other state.
    static func mode(for state: String) -> Mode? {
        switch state {
        case "live": return .filled
        case "live-empty": return .empty
        case "live-error": return .failed
        default: return nil
        }
    }

    var l14SignedIn: Bool { true }

    private static let company = L14WalletTitle(id: "301", company: true, name: "上海城瘾文化科技有限公司", masked: "9131********2X3X", isDefault: true)
    private static let personal = L14WalletTitle(id: "302", company: false, name: "林知夏", masked: nil, isDefault: false)

    private static let invoices: [L14WalletInvoice] = [
        L14WalletInvoice(id: "8801", status: "SUBMITTED", key: "ing", titleID: "301", title: company,
                         createdZH: "12月20日 20:14", createdEN: "Dec 20 20:14", issuer: "外滩夜行俱乐部", orderCount: 1,
                         orders: [L14WalletOrder(id: "5104", name: "外滩夜行 · 成人票", amount: 126)], total: 126,
                         invoiceNo: nil, issuedZH: nil, issuedEN: nil, reason: nil),
        L14WalletInvoice(id: "8797", status: "ISSUED", key: "issued", titleID: "301", title: company,
                         createdZH: "12月12日 18:30", createdEN: "Dec 12 18:30", issuer: "城瘾官方", orderCount: 2,
                         orders: [L14WalletOrder(id: "5090", name: "中年的一天 · 成人票", amount: 39),
                                  L14WalletOrder(id: "5091", name: "街头寻味猎人 · 单人票", amount: 39)], total: 78,
                         invoiceNo: "26312000000041183572", issuedZH: "12月13日 10:22", issuedEN: "Dec 13 10:22", reason: nil),
        L14WalletInvoice(id: "8790", status: "REJECTED", key: "rejected", titleID: "302", title: personal,
                         createdZH: "11月26日 09:12", createdEN: "Nov 26 09:12", issuer: "苏州河摄影社", orderCount: 1,
                         orders: [L14WalletOrder(id: "5062", name: "苏州河胶片计划 · 成人票", amount: 98)], total: 98,
                         invoiceNo: nil, issuedZH: nil, issuedEN: nil, reason: "抬头与订单付款人不一致")
    ]

    private static let groups: [L14WalletApplyGroup] = [
        L14WalletApplyGroup(id: "g-bund", name: "外滩夜行俱乐部", blocked: false,
                            orders: [L14WalletOrder(id: "5120", name: "外滩夜行 · 成人票", amount: 126)]),
        L14WalletApplyGroup(id: "g-chein", name: "城瘾官方", blocked: false,
                            orders: [L14WalletOrder(id: "5112", name: "城市相机 · 胶片包", amount: 25),
                                     L14WalletOrder(id: "5109", name: "寻宝猎人 · 成人票", amount: 88)]),
        L14WalletApplyGroup(id: "g-heat", name: nil, blocked: true,
                            orders: [L14WalletOrder(id: "5101", name: "高温末日逃生 · 成人票", amount: 59)])
    ]

    func l14InvoiceOverview(manual: Bool) async -> CheinLoad<L14WalletOverview> {
        switch mode {
        case .failed: return .failed(message: "loadFailed")
        case .empty: return .loaded(L14WalletOverview(titles: [], applyGroups: [], invoices: [], pending: nil, missed: false))
        case .filled:
            return .loaded(L14WalletOverview(titles: [Self.company, Self.personal], applyGroups: Self.groups,
                                             invoices: Self.invoices, pending: nil, missed: false))
        }
    }

    func l14InvoiceDetail(id: String) async -> CheinLoad<L14WalletInvoice> {
        if mode == .failed { return .failed(message: "loadFailed") }
        guard let row = Self.invoices.first(where: { $0.id == id }) else { return .empty }
        return .loaded(row)
    }

    func l14ApplyInvoice(titleID: String, orderIDs: [String]) async -> L14WalletWrite { .unknown }
    func l14SaveTitle(id: String?, company: Bool, name: String, taxNo: String?, isDefault: Bool) async -> L14WalletWrite { .unknown }
    func l14DeleteTitle(id: String) async -> L14WalletWrite { .unknown }
    func l14CancelInvoice(id: String) async -> L14WalletWrite { .unknown }

    func l14Points() async -> CheinLoad<[L14WalletPoint]> {
        switch mode {
        case .failed: return .failed(message: "loadFailed")
        case .empty: return .empty
        case .filled:
            return .loaded([
                L14WalletPoint(id: "p9", reason: "完成「外滩夜行」通关奖励", timeZH: "12月10日 21:40", timeEN: "Dec 10 21:40", month: "2026-12", delta: 120, after: 1280),
                L14WalletPoint(id: "p8", reason: "订单抵扣 · 外滩夜行", timeZH: "12月10日 19:01", timeEN: "Dec 10 19:01", month: "2026-12", delta: -1000, after: 1160),
                L14WalletPoint(id: "p7", reason: "每日探索签到", timeZH: "12月9日 08:12", timeEN: "Dec 9 08:12", month: "2026-12", delta: 5, after: 2160),
                L14WalletPoint(id: "p6", reason: "邀请好友「阿柚」注册", timeZH: "12月6日 13:30", timeEN: "Dec 6 13:30", month: "2026-12", delta: 200, after: 2155),
                L14WalletPoint(id: "p5", reason: "退款返还 · 反预制人生实验", timeZH: "11月30日 16:20", timeEN: "Nov 30 16:20", month: "2026-11", delta: 300, after: 1955),
                L14WalletPoint(id: "p4", reason: "帖文获得 10 个赞", timeZH: "11月21日 22:03", timeEN: "Nov 21 22:03", month: "2026-11", delta: 10, after: 1655)
            ])
        }
    }

    func l14Withdrawals(more: Bool) async -> CheinLoad<L14WalletWithdrawalPage> {
        switch mode {
        case .failed: return .failed(message: "loadFailed")
        case .empty: return .empty
        case .filled:
            return .loaded(L14WalletWithdrawalPage(rows: [
                L14WalletWithdrawal(id: "W20261208142201", time: "2026-12-08 14:22", amount: 320, status: 0),
                L14WalletWithdrawal(id: "W20261201091003", time: "2026-12-01 09:10", amount: 500, status: 1),
                L14WalletWithdrawal(id: "W20261120184507", time: "2026-11-20 18:45", amount: 88, status: 2),
                L14WalletWithdrawal(id: "W20261102113112", time: "2026-11-02 11:31", amount: 1200, status: 1)
            ], hasMore: false, moreFailed: false))
        }
    }
}
#endif
