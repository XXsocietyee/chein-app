import CheinDesign
import Foundation

/// O8 trading-safety rules for the player's order lane, matching ticketing-b/zzz-r2-1219f.js
/// ("orders are read-only in the app plus 申请退款 under the 24-hour rule").
enum L13ReadOnlyRules {
    /// What the ticket (entry code) ⋯ menu may offer. The ticket wallet only reads: the prototype's ticket
    /// screen links to its 订单 and nothing else, so a refund is asked for from the order (申请退款), never
    /// from the wallet. Every item here only navigates or opens help.
    enum TicketMenuItem: Equatable, CaseIterable {
        case viewOrder
        case contactSupport

        /// No ticket menu item changes an order, a ticket or money.
        var mutates: Bool { false }
    }

    static let ticketMenu: [TicketMenuItem] = [.viewOrder, .contactSupport]

    /// A ticket that was already scanned (ticketing-a zzz-r2-1219f.js l.221 已签到 / Checked in).
    static let alreadyCheckedIn = CheinCopy(zh: "已签到", en: "Checked in")

    /// The value for a 有效期 / Valid until fact whose label already says 有效期: `有效期至 12月31日` → `12月31日`,
    /// `Valid until Dec 31` → `Dec 31`, so the row never reads "有效期 | 有效期至 12月31日". Other lines pass through.
    static func validityValue(_ date: CheinCopy) -> CheinCopy {
        CheinCopy(zh: strip(date.zh, prefix: "有效期至"), en: strip(date.en, prefix: "Valid until"))
    }

    private static func strip(_ text: String, prefix: String) -> String {
        guard text.hasPrefix(prefix) else { return text }
        let value = text.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
        return value.isEmpty ? text : value
    }
}
