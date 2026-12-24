import Testing
@testable import L02Discover

// U3 (12-24, batch 28): a shop row of 搜索结果 opens the shop page only with a server id the page can read.

@MainActor struct L02SearchShopTests {
    @Test func aShopRowKeepsItsServerID() {
        let row = L02Live.result(L02LiveResult(id: "318", type: "merchant", title: "河畔咖啡"))
        #expect(row.item == "318")
        #expect(L02Live.shopID(row) == 318)
    }

    @Test func noUsableIDOpensNothing() {
        for raw in ["", " ", "0", "-4", "abc", "12a", "１２", "3.5"] {
            #expect(L02Live.shopID(type: "merchant", item: raw) == nil, "\(raw)")
        }
        #expect(L02Live.shopID(type: "merchant", item: nil) == nil)
        #expect(L02Live.shopID(type: "merchant", item: " 42 ") == 42)
    }

    @Test func onlyShopRowsAreShops() {
        for type in ["topic", "activity", "club", "post"] {
            #expect(L02Live.shopID(type: type, item: "7") == nil)
        }
    }

    @Test func withoutAProviderNoShopPage() {
        // No live provider in tests: the row would draw plain.
        #expect(L02Live.data?.l02ShopPage(id: 1) == nil)
    }
}
