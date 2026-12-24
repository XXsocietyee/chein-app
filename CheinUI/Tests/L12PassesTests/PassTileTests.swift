import Testing
@testable import L12Passes

/// Review 12-24 (#940): live, the market's 城瘾通行证 tile shows only for an owned pass or while the Apple pass is on
/// sale; previews keep it.
@MainActor @Test func passTileShowsForAnOwnedPass() {
    #expect(L12PassTile.shows(live: true, owned: true, shop: nil))
}

@MainActor @Test func passTileShowsWhileTheApplePassIsOnSale() {
    let shop = L12PassShop()
    shop.phase = .ready
    shop.plans = [L12PassPlan(code: "MONTH", price: "$4.99", validDays: 30)]
    #expect(L12PassTile.shows(live: true, owned: false, shop: shop))
}

@MainActor @Test func passTileIsGoneWithoutAPassOrASale() {
    #expect(!L12PassTile.shows(live: true, owned: false, shop: nil))
    let closed = L12PassShop()
    closed.plans = [L12PassPlan(code: "MONTH", price: "$4.99", validDays: 30)]
    #expect(!L12PassTile.shows(live: true, owned: false, shop: closed))
    let noPlans = L12PassShop()
    noPlans.phase = .ready
    #expect(!L12PassTile.shows(live: true, owned: false, shop: noPlans))
    #expect(L12PassTile.shows(live: false, owned: false, shop: nil))
}
