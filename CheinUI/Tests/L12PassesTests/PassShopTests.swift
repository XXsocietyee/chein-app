import CheinDesign
import CheinRoute
import Testing
@testable import L12Passes

/// The Apple part of the membership page: which state shows a price, a buy button, a notice.
@MainActor @Suite struct PassShopTests {
    @Test func everyAppleStateIsInTheCatalogAndHasASample() throws {
        let page = try #require(L12Passes.pages.first { $0.id == "market-membership" })
        for state in L12PassShop.sampleStates {
            #expect(page.states.contains(state))
            #expect(L12PassShop.sample(state) != nil)
        }
        for state in ["normal", "active", "not-open", "merchant", "loading", "error"] {
            #expect(L12PassShop.sample(state) == nil)
        }
    }

    @Test func pricesShowOnlyWhileAPurchaseIsPossible() throws {
        for state in L12PassShop.sampleStates {
            let shop = try #require(L12PassShop.sample(state))
            #expect(shop.showsPlans == (state == "apple" || state == "apple-buying"))
        }
        let empty = L12PassShop()
        empty.phase = .ready
        #expect(empty.showsPlans == false)
    }

    @Test func aPaidPassWithoutAnAnswerNeverOffersThePurchase() {
        let open = L12PassShopNotice.of(.failed(.undelivered))
        #expect(open?.action == .retry)
        #expect(open?.detail == L12PassShopCopy.paid)
        #expect(L12PassShopNotice.of(.failed(.support))?.action == .support)
        #expect(L12PassShopNotice.of(.delivering)?.action == nil)
        #expect(L12PassShopNotice.of(.waitingForApproval)?.action == nil)
    }

    @Test func textsNameNoOtherPlaceToBuy() {
        let texts = [L12PassShopCopy.pass, L12PassShopCopy.month, L12PassShopCopy.year, L12PassShopCopy.throughApple,
                     L12PassShopCopy.undelivered, L12PassShopCopy.otherAccount, L12PassShopCopy.nothingToRestore]
        for text in texts {
            #expect(text.zh.isEmpty == false && text.en.isEmpty == false)
            #expect(text.zh.contains("小程序") == false && text.zh.contains("微信") == false && text.zh.contains("官网") == false)
        }
    }
}
