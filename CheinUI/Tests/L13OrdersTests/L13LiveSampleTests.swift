#if DEBUG
import CheinDesign
import CheinRoute
import Testing
@testable import L13Orders

/// `<page>@live` pictures draw the live pages with scripted answers.
@MainActor @Test func reachablePagesListTheirLivePicture() {
    for page in L13Orders.pages where page.id != "published-coupons" {
        #expect(page.states.contains("live"), "\(page.id)")
    }
}

@MainActor @Test func livePicturesOpenARecord() async {
    #expect(L13LiveSample.params(for: "order-detail", [:])["id"] == "o1")
    #expect(L13LiveSample.params(for: "ticket-detail", [:])["id"] == "w1")
    #expect(L13LiveSample.params(for: "coupon-detail", ["id": "q2"])["id"] == "q2")
    let sample = L13LiveSample()
    let session = L13Session(data: sample)
    #expect(await session.l13LoadOrders(sample) == "normal")
    #expect(await session.l13LoadTickets(sample) == "normal")
    guard case .code = await sample.entryCode(ticketID: "w1") else { Issue.record("no code"); return }
    #expect(sample.couponCode(id: "q1")?.snapshot.phase == .ready)
}
#endif
