import Testing
import CheinRoute
@testable import L04Passport

enum L04PassportContract {
    static let ids = [
        "roam-passport",
        "roam-history",
        "roam-record",
        "city-stamp",
        "citynode-code",
        "tools-monthly-recap",
        "tools-goals",
        "tools-anniversary",
        "tools-export"
    ]
    /// Owner 12-19 review (季节印章), only while `CheinFeature.v4Review1219` is on (Debug).
    static let seasonIDs = ["passport-sets", "stamp-set", "stamp-earn", "set-reward"]
    static var all: [String] { ids + (CheinFeature.v4Review1219 ? seasonIDs : []) }
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L04Passport.pages.map(\.id) == L04PassportContract.all)
}

@Test func everyPageDeclaresStates() {
    #expect(L04Passport.pages.count == L04PassportContract.all.count)
    for page in L04Passport.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@MainActor @Test func hostedCityCodeRejectsRouteParametersAsVoucherAuthority() {
    for state in ["normal", "loading", "error", "missing-param", "signed-out"] {
        for params in [[:], ["poiId": "p1"], ["poiId": "123"], ["poiId": "0"]] {
            let hosted = CityCodePage(state: state, params: params, hosted: true)
            #expect(hosted.state == "missing-param")
            #expect(hosted.params.isEmpty)
            let preview = CityCodePage(state: state, params: params, hosted: false)
            #expect(preview.state == state)
            #expect(preview.params == params)
        }
    }
}

@Test func l04Host() {
    for id in ["roam-passport", "roam-history"] {
        #expect(L04Entry.resolve(id, hosted: true) == .local)
    }
    #expect(L04Entry.resolve("roam-record", hosted: true) == .missingRecord)
    for id in L04PassportContract.ids {
        #expect(L04Entry.resolve(id, hosted: false) == .local)
    }
}

@MainActor @Test func seasonSampleMatchesPrototype() {
    let book = L04SeasonSample.book
    #expect(book.total == 12)
    #expect(book.got == 9)
    #expect(book.next?.number == 10)
    #expect(L04SeasonSample.book(state: "complete").complete)
    #expect(L04SeasonSample.book(state: "complete").hiddenFound == false)
    #expect(L04SeasonSample.book(state: "complete-hidden").hiddenFound)
    #expect(L04SeasonSample.book(state: "ended").kind == .ended)
    #expect(L04SeasonSample.shelf.recent.count == 5)
    #expect(L04SeasonSample.shelf.recent.first?.number == 9)
}

@Test func seasonPinsUseBundledBadgeArt() {
    #expect(L04PinArt.path(.base, number: 1, setID: "", hasMerchant: false) == "badges/stamp-1.webp")
    #expect(L04PinArt.path(.merchant, number: 1, setID: "", hasMerchant: true) == "badges/stamp-1-m.webp")
    #expect(L04PinArt.path(.merchant, number: 3, setID: "", hasMerchant: false) == "badges/stamp-3.webp")
    #expect(L04PinArt.path(.empty, number: 10, setID: "", hasMerchant: false) == "badges/stamp-10-l.webp")
    #expect(L04PinArt.path(.hidden, number: 1, setID: "", hasMerchant: false) == "badges/hidden-l.webp")
    #expect(L04PinArt.path(.set(started: false), number: 1, setID: "wukang", hasMerchant: false) == "badges/set-wukang-l.webp")
    #expect(L04PinArt.path(.reward(gold: true), number: 1, setID: "", hasMerchant: false) == "badges/reward-gold.webp")
}
