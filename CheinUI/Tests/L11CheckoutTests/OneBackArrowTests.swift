import CheinDesign
import Foundation
import Testing
@testable import L11Checkout

// QA-416: 我发布的 / 邀约 pushed from another lane must show only the system back.

@Test func l11OpsOwnBackOnlyWithoutSystemBack() {
    // Opened as its own route with an exit: the lane back.
    #expect(L11OpsBack.draws(isRoot: true, pushed: false, hasExit: true))
    #expect(!L11OpsBack.draws(isRoot: true, pushed: false, hasExit: false))
    // A page this lane pushed, or the root another lane pushed: the system back only.
    #expect(!L11OpsBack.draws(isRoot: false, pushed: false, hasExit: true))
    #expect(!L11OpsBack.draws(isRoot: true, pushed: true, hasExit: true))
}

@Test func l11OpsNavAsksForCheinPushedPage() throws {
    let file = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // L11CheckoutTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // CheinUI
        .appendingPathComponent("Sources/L11Checkout/L11OfficialOps.swift")
    let text = try String(contentsOf: file, encoding: .utf8)
    let nav = try #require(text.range(of: "private struct L11OpsNav: ViewModifier"))
    let rest = text[nav.upperBound...]
    #expect(rest.contains("@Environment(\\.cheinPushedPage) private var pushed"))
    #expect(rest.contains("L11OpsBack.draws(isRoot: isRoot, pushed: pushed, hasExit: CheinRoute.hasExit)"))
    #expect(!text.contains("if isRoot && CheinRoute.hasExit {"))
}

// ui-3 allin5 officialhost: the live 官方活动邀约. What was sent, what came back, what the card offers next.

private func liveInvite(_ id: Int, status: L11OpsInvite.Status, actions: [L11OpsResponse],
                        role: L11OpsInvite.Role = .coOrganizer, transfer: Bool = false) -> L11OpsInvite {
    L11OpsInvite(id: id, eventTitle: nil, city: nil, role: role, status: status, scope: .node,
                 window: L11LiveCopy(zh: "未限定服务时段", en: "No service window"), capacity: nil, summary: nil,
                 paused: false, actions: actions, transferNotice: transfer)
}

@Test func liveInboxReplyOutcomes() {
    // Applied: no card line, the inbox is read again.
    #expect(L11OpsReplyRule.state(after: .done, action: .accept) == nil)
    // Refused with the server's sentence: the sentence stays for the card.
    #expect(L11OpsReplyRule.state(after: .refused("邀约已失效"), action: .decline) == .refused("邀约已失效"))
    // A read before the send failed: nothing was sent, 重试 sends the same reply.
    #expect(L11OpsReplyRule.state(after: .notSent, action: .withdraw) == .failed(.withdraw))
    // Sent without a proving answer: not confirmed, never failed and never done.
    #expect(L11OpsReplyRule.state(after: .unconfirmed, action: .accept) == .unconfirmed)
}

@Test func liveInboxReadBackMustShowTheReply() {
    let accepted = [liveInvite(7, status: .accepted, actions: [.withdraw])]
    let invited = [liveInvite(7, status: .invited, actions: [.decline, .accept])]
    #expect(L11OpsReplyRule.settled(accepted, id: 7, action: .accept))
    #expect(!L11OpsReplyRule.settled(invited, id: 7, action: .accept))
    // Declined or withdrawn rows leave the inbox (it lists INVITED / ACCEPTED / ACTIVE only).
    #expect(L11OpsReplyRule.settled([], id: 7, action: .decline))
    #expect(!L11OpsReplyRule.settled(accepted, id: 7, action: .withdraw))
}

@Test func liveInboxCardOffersOnlyTheServersReplies() {
    let invited = L11Duty(live: liveInvite(1, status: .invited, actions: [.decline, .accept]))
    #expect(invited.offers(.accept) && invited.offers(.decline) && !invited.offers(.withdraw))
    let organizer = L11Duty(live: liveInvite(2, status: .active, actions: [], role: .organizer, transfer: true))
    #expect(!organizer.offers(.withdraw) && organizer.transferNotice)
    let unknown = L11Duty(live: liveInvite(3, status: .unknown, actions: [], role: .unknown))
    #expect(!unknown.offers(.accept) && !unknown.offers(.withdraw) && unknown.roleLabel == nil)
    // 未命名官方活动 and 全国 when the server sends no title or city (MP official-inbox `fetch`).
    #expect(unknown.title.zh == "未命名官方活动" && unknown.city.zh == "全国")
}
