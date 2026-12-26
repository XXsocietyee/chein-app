import Testing
import CheinDesign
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

/// All-in 12-26 (market): a server refusal keeps its Chinese sentence on the Chinese page only; English and a
/// technical or overlong answer read the lane's line.
@Test func refusalKeepsAChineseServerSentence() {
    let fallback = CheinCopy(zh: "兑换码无效或已使用", en: "Redeem code invalid or already used")
    let shown = L12Live.reason("  兑换码已过期  ", fallback: fallback)
    #expect(shown.zh == "兑换码已过期")
    #expect(shown.en == fallback.en)
}

@Test func refusalWithoutAChineseSentenceReadsTheLaneLine() {
    let fallback = CheinCopy(zh: "礼品领取码已过期", en: "Gift claim code expired")
    let long = String(repeating: "长", count: 81)
    for text in ["Gift expired", "系统error", "NullPointerException 礼物", long, "", "   "] {
        #expect(L12Live.reason(text, fallback: fallback) == fallback)
    }
    #expect(L12Live.reason(nil, fallback: fallback) == fallback)
}

/// All-in 4 (walletfaults): an unknown sample id falls back to the first sample, and with no samples (Release) to a
/// blank value that names, prices and holds nothing; never an index into an empty list.
@Test func unknownSampleIDsFallBackWithoutIndexing() {
    #expect(L12Data.product("missing").id == (L12Data.products.first?.id ?? ""))
    #expect(L12Data.record("missing").id == (L12Data.records.first?.id ?? ""))
    #expect(L12Data.blankProduct.price.isEmpty)
    #expect(L12Data.blankProduct.name.zh.isEmpty)
    #expect(L12Data.blankProduct.points == nil)
    #expect(L12Data.blankRecord.name.zh.isEmpty)
    #expect(L12Data.blankRecord.verify == nil)
}
