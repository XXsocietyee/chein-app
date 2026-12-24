import CheinDesign
import SwiftUI

public enum L14Wallet {
    /// Page order matches the lane contract. Titles and states come from each
    /// page's prototype registration. withdraw-apply uses the states zz-opt.js
    /// writes over the original bank-form registration, because that is the
    /// screen the prototype renders.
    ///
    /// Nearest tokens where CheinDesign has no exact match:
    /// - Grouped rows use spacing 0 (rows already carry rowHeight; no zero token).
    /// - Section inset uses sectionTop (30) for the prototype's 32, and
    ///   titleToContent (24) for the prototype's 22.
    /// - 12pt gaps use radius s; 8pt gaps use radius xs.
    /// - Cards use radius card (22). Prototype CSS often uses 16.
    /// - The success ring uses rowHeight (62). The prototype draws 84.
    /// - Step index circles use the 44pt hit size. The prototype draws about 26.
    /// - The balance card is surface. The prototype is a blue gradient, and
    ///   there is no gradient token. Accent is reserved and is not used here.
    /// - Page ground is CheinColor.ground. There is no blurred-gradient token.
    /// - Invoice filters are the prototype segmented pill (`ui.seg`). Words stay whole.
    ///   When an English word does not fit, the pill scrolls instead of ellipsizing.
    /// - Hairlines are omitted. There is no hairline token.
    /// - The nav row is rowHeight. The prototype nav is about 76pt.
    /// - Dimmed primary buttons use opacity 0.35, matching CheinFormConfirm.
    /// - Press feedback copies the private CheinPressStyle (opacity 0.72, scale 0.98).
    /// - Pill, banner, scrim, and result washes use opacity. There is no wash token.
    /// - States use the R2 kit (`L14StateBox` = `.r2-cuv`, `L14Skeleton` = `R2.skeleton`) with its literal metrics.
    /// - Submitting uses ProgressView. There is no busy-spinner component.
    /// - The large title collapses using hit (44) as the threshold. The prototype uses about 56.
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "invoice-list",
            title: "我的发票",
            states: ["normal", "live", "sheet-more", "loading", "empty", "filter-empty", "error", "signed-out", "unavailable", "unknown", "notfound"]
        ),
        CheinPageSpec(
            id: "invoice-apply",
            title: "申请开票",
            states: ["normal", "live", "sheet-title", "loading", "error", "signed-out", "unavailable", "no-title", "empty", "submitting", "success", "failed", "max", "unknown"]
        ),
        CheinPageSpec(
            id: "invoice-detail",
            title: "发票详情",
            states: ["normal", "live", "sheet-support", "issued", "rejected", "paused", "cancelled", "cancel-pending", "loading", "error", "signed-out", "unavailable", "missing-param"]
        ),
        CheinPageSpec(
            id: "invoice-titles",
            title: "发票抬头",
            states: ["normal", "live", "loading", "empty", "error", "signed-out", "unavailable", "unknown"]
        ),
        CheinPageSpec(
            id: "invoice-title-edit",
            title: "发票抬头",
            states: ["normal", "live", "edit", "loading", "error", "signed-out", "unavailable", "submitting", "failed", "unknown", "f-empty", "f-focused", "f-filled", "f-error", "f-loading"]
        ),
        CheinPageSpec(
            id: "points-history",
            title: "积分明细",
            states: ["normal", "live", "sheet-point", "income", "loading", "empty", "error", "signed-out", "income-empty", "expense-empty", "more", "end", "refresh-fail"]
        ),
        CheinPageSpec(
            id: "withdraw-history",
            title: "提现记录",
            states: ["normal", "live", "sheet-withdrawal", "loading", "empty", "error", "more", "more-error", "signed-out", "no-permission"]
        ),
        CheinPageSpec(
            id: "withdraw-apply",
            title: "提现",
            states: ["normal", "live", "sheet-stages", "cs", "loading", "error", "empty", "signed-out"]
        )
    ]
}

public struct L14Screen: View {
    @StateObject private var session: L14Session
    @Environment(\.cheinPushedPage) private var pushed

    /// `params` mirrors the prototype's push params: `id` for invoice-detail / invoice-title-edit, `order` for
    /// invoice-apply (opened from an order, which then starts with that order ticked).
    public init(pageID: String, state: String = "normal", lang: CheinLang = .zh, params: [String: String] = [:]) {
        _session = StateObject(wrappedValue: Self.session(pageID: pageID, state: state, lang: lang, params: params))
    }

    /// `live`, `live-empty`, `live-error` (DEBUG pictures): the live page with scripted answers (`L14LiveSample`).
    @MainActor
    static func session(pageID: String, state: String, lang: CheinLang, params: [String: String]) -> L14Session {
        #if DEBUG
        if let mode = L14LiveSample.mode(for: state) {
            var opened = params
            if pageID == "invoice-detail", opened["id"] == nil { opened["id"] = "8797" }
            return L14Session(pageID: pageID, state: "normal", lang: lang, params: opened, data: L14LiveSample(mode: mode))
        }
        if let sheet = sheetStates[state] {
            // Picture states for the page's sheets: the sample page with that sheet open.
            let session = L14Session(pageID: pageID, state: "normal", lang: lang, params: params)
            if sheet == .point { session.pickedPointID = "p1" }
            session.sheet = sheet
            return session
        }
        #endif
        return L14Session(pageID: pageID, state: state, lang: lang, params: params)
    }

    #if DEBUG
    /// `sheet-…` picture states (batch 27): a sample page with one of its sheets open.
    static let sheetStates: [String: L14Sheet] = [
        "sheet-more": .more, "sheet-support": .support, "sheet-title": .pickTitle,
        "sheet-point": .point, "sheet-withdrawal": .withdrawal, "sheet-stages": .stages
    ]
    #endif

    public var body: some View {
        Group {
            // QA-111 (NATIVE-RULES R1): pushed onto another lane's stack, whose bar has the system back, every wallet
            // page is a system push and the wallet draws no back of its own. Elsewhere (the frame's own pages) it
            // keeps its own nav row and edge swipe.
            if pushed {
                L14SystemStack(session: session, index: 0)
            } else {
                L14Host(session: session)
            }
        }
        .environment(\.cheinLang, session.lang)
    }
}

#Preview("我的发票") { L14Screen(pageID: "invoice-list") }
#Preview("申请开票") { L14Screen(pageID: "invoice-apply") }
#Preview("发票详情") { L14Screen(pageID: "invoice-detail") }
#Preview("发票抬头") { L14Screen(pageID: "invoice-titles") }
#Preview("发票抬头编辑") { L14Screen(pageID: "invoice-title-edit", state: "edit") }
#Preview("新增发票抬头") { L14Screen(pageID: "invoice-title-edit") }
#Preview("invoice-title-edit · f-empty") { L14Screen(pageID: "invoice-title-edit", state: "f-empty") }
#Preview("invoice-title-edit · f-focused") { L14Screen(pageID: "invoice-title-edit", state: "f-focused") }
#Preview("invoice-title-edit · f-filled") { L14Screen(pageID: "invoice-title-edit", state: "f-filled") }
#Preview("invoice-title-edit · f-error") { L14Screen(pageID: "invoice-title-edit", state: "f-error") }
#Preview("invoice-title-edit · f-loading") { L14Screen(pageID: "invoice-title-edit", state: "f-loading") }
#Preview("申请已提交") { L14Screen(pageID: "invoice-apply", state: "success") }
#Preview("发票已开具") { L14Screen(pageID: "invoice-detail", state: "issued") }
#Preview("申请被驳回") { L14Screen(pageID: "invoice-detail", state: "rejected") }
#Preview("没有发票") { L14Screen(pageID: "invoice-list", state: "empty") }
#Preview("Invoice titles") { L14Screen(pageID: "invoice-titles", lang: .en) }
#Preview("积分明细") { L14Screen(pageID: "points-history") }
#Preview("提现记录") { L14Screen(pageID: "withdraw-history") }
#Preview("提现") { L14Screen(pageID: "withdraw-apply") }
#Preview("Invoices") { L14Screen(pageID: "invoice-list", lang: .en) }
