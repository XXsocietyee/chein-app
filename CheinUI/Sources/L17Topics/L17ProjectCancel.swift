import Foundation
import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - 我的项目 · 取消主题并退款
//
// Mini-program `subpackageA/pages/myproject` cancelTopic / onConfirmCancelTopic: the server counts the paid players
// first, the confirmation names that count, the epoch and count are kept on the device before the cancel is sent, and
// only a DONE answer for the same epoch removes them. A kept intent is used again (never a new round).

/// The app's theme cancellation. A provider without it draws no 取消主题并退款 on a live card.
@MainActor public protocol L17ProjectCancelData: AnyObject {
    /// The cancel may be sent: signed in, China, reviewed host, host-cancel refund switch on.
    var l17TopicCancelOpen: Bool { get }
    /// Reads the refund count and epoch (`api/topic/cancel_preview`), or the intent kept for this theme.
    func l17TopicCancelAsk(topicID: Int) async -> L17TopicCancelAsk
    /// Keeps the intent, then sends one cancel (`api/topic/cancel`) for its epoch.
    func l17TopicCancel(topicID: Int) async -> L17TopicCancelResult
}

/// What the page may do after 取消主题并退款 was tapped.
public enum L17TopicCancelAsk: Sendable, Equatable {
    /// Open the confirmation for `count` paid players. `resumed`: a kept intent is looked up, no new round starts.
    case confirm(count: Int, resumed: Bool)
    /// The server refused; its own sentence when it sent one.
    case refused(message: String?)
    /// No count or no epoch came back.
    case noCount
    case network
    /// Something is kept for this theme that can't be read: no new round.
    case kept
    case unavailable
    /// The answer was for another account: nothing is shown.
    case dropped
}

/// The answer of a confirmed cancel.
public enum L17TopicCancelResult: Sendable, Equatable {
    case done(refunded: Int, manual: Int, closedPending: Int)
    case refused(message: String?)
    /// Sent without a confirmed answer; the intent stays for a look-up.
    case unconfirmed
    /// The intent could not be kept: nothing was sent.
    case notSaved
    case busy
    case unavailable
    case dropped
}

enum L17ProjCancel {
    /// 取消主题并退款 on a card (`live-topic-cancel-<lane id>`).
    static let ask: String = "live-topic-cancel-"
    /// The red confirmation's button.
    static let confirm: String = "confirm-topic-cancel-"
    /// 查回结果 after an unconfirmed answer: the kept intent is sent again.
    static let lookUp: String = "lookup-topic-cancel-"

    @MainActor static var data: L17ProjectCancelData? { L17Live.provider as? L17ProjectCancelData }
    @MainActor static var open: Bool { data?.l17TopicCancelOpen ?? false }

    enum Step: Equatable { case ask, send }

    /// The step and lane id of a dialog pick; nil for any other pick.
    static func step(_ dialogID: String) -> (step: Step, laneID: String)? {
        if dialogID.hasPrefix(ask) { return (.ask, String(dialogID.dropFirst(ask.count))) }
        if dialogID.hasPrefix(confirm) { return (.send, String(dialogID.dropFirst(confirm.count))) }
        if dialogID.hasPrefix(lookUp) { return (.send, String(dialogID.dropFirst(lookUp.count))) }
        return nil
    }
}

enum L17ProjCancelWords {
    static let refusalLimit: Int = 80
    static let unsupported: CheinCopy = L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later")

    /// A refusal: the server's short Chinese sentence on the Chinese page (at most 80 characters, never a code or an
    /// error text), our own line on the English page.
    static func refusal(_ message: String?, ours: CheinCopy) -> CheinCopy {
        let text: String = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let low: String = text.lowercased()
        guard !text.isEmpty, text.count <= refusalLimit, L17Reason.hasChinese(text),
              !low.contains("exception"), !low.contains("error") else { return ours }
        return CheinCopy(zh: text, en: ours.en)
    }

    static func confirmation(title: CheinCopy, count: Int, resumed: Bool, laneID: String) -> L17Dialog {
        let base: CheinCopy = L17Copy(
            "将给 \(count) 位已付款玩家全额退款，不可撤销。主题同时停售，名下场次一并取消。",
            "\(count) paid players will be fully refunded. This can't be undone. The theme goes off sale and its sessions are canceled."
        )
        let message: CheinCopy = resumed
            ? L17Copy("将查回上次取消结果，不取消新一轮。" + base.zh, "The earlier cancellation will be looked up; no new one starts. " + base.en)
            : base
        return L17Dialog(
            title: L17Copy("取消「\(title.zh)」并退款？", "Cancel “\(title.en)” and refund?"),
            message: message,
            confirmTitle: L17Copy("取消并退款", "Cancel and refund"),
            cancelTitle: L17Copy("暂不取消", "Keep theme"),
            destructive: true,
            confirmID: L17ProjCancel.confirm + laneID
        )
    }

    /// A lost or unclear answer: the result is not confirmed; 查回结果 sends the kept intent again.
    static func unconfirmed(laneID: String) -> L17Dialog {
        L17Dialog(
            title: L17Copy("取消结果未确认", "Result not confirmed"),
            message: L17Copy("查回结果不会取消新一轮。", "Looking it up starts no new cancellation."),
            confirmTitle: L17Copy("查回结果", "Look up result"),
            cancelTitle: L17Copy("稍后", "Later"),
            confirmID: L17ProjCancel.lookUp + laneID
        )
    }

    /// The line after a tap that opens no confirmation; nil for `.confirm` and `.dropped`.
    static func ask(_ answer: L17TopicCancelAsk) -> CheinCopy? {
        switch answer {
        case .confirm, .dropped: return nil
        case .refused(let message): return refusal(message, ours: L17Copy("暂时无法取消这个主题", "This theme can't be canceled right now"))
        case .noCount: return L17Copy("暂时算不出退款人数，请稍后重试", "The refund count isn't available yet. Try again")
        case .network: return L17Copy("网络异常，请重试", "Network error. Please try again")
        case .kept: return L17Copy("原取消请求无法确认，不能另建请求", "The earlier cancellation can't be read, so no new one starts")
        case .unavailable: return unsupported
        }
    }

    /// The line after a confirmed cancel; nil for `.unconfirmed` (a dialog) and `.dropped`.
    static func result(_ answer: L17TopicCancelResult) -> CheinCopy? {
        switch answer {
        case .done(let refunded, let manual, _):
            if manual > 0 {
                return L17Copy("主题已取消，已退款 \(refunded) 笔，\(manual) 笔需人工退款",
                               "Theme canceled. \(refunded) orders refunded, \(manual) need a manual refund")
            }
            return L17Copy("主题已取消，已退款 \(refunded) 笔", "Theme canceled. \(refunded) orders refunded")
        case .refused(let message): return refusal(message, ours: L17Copy("主题未取消", "The theme wasn't canceled"))
        case .notSaved: return L17Copy("取消请求未保存，未发送", "The cancellation couldn't be saved, so nothing was sent")
        case .busy: return L17Copy("取消请求处理中", "The cancellation is still in progress")
        case .unavailable: return unsupported
        case .unconfirmed, .dropped: return nil
        }
    }
}
