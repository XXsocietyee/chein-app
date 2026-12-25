import CheinDesign
import Testing
@testable import L13Orders

/// QA-470: 去票夹 on a route page names the route; the wallet opens on its ticket, one still to play first.
@Test @MainActor func walletOpensOnTheTicketOfTheRouteItCameFrom() {
    func ticket(_ id: String, topic: String? = nil, event: String? = nil, completed: Bool = false) -> L13Ticket {
        L13Ticket(id: id, title: CheinCopy(zh: id, en: id), subtitle: CheinCopy(zh: "", en: ""), tag: nil, expiry: nil, tone: .ok,
                  team: nil, orderID: id, locked: false, completed: completed, noGame: false, eventID: event, topicID: topic)
    }
    let deck = [ticket("1", topic: "70"), ticket("2", event: "71"), ticket("3", topic: "71", completed: true),
                ticket("4", topic: "71"), ticket("5", topic: "72", completed: true)]
    #expect(L13TicketWalletView.focusIndex("topic-71", in: deck) == 3)
    #expect(L13TicketWalletView.focusIndex("topic-72", in: deck) == 4)
    #expect(L13TicketWalletView.focusIndex("activity-71", in: deck) == 1)
    #expect(L13TicketWalletView.focusIndex("topic-7", in: deck) == nil)
    #expect(L13TicketWalletView.focusIndex("4", in: deck) == 3)
}
