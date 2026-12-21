import Testing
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
        "tools-export",
        "passport-sets",
        "stamp-set",
        "stamp-earn",
        "set-reward"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L04Passport.pages.map(\.id) == L04PassportContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L04Passport.pages.count == L04PassportContract.ids.count)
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
    // QA-259: the 官方活动 tile is the live official event, not the checkout lane's unavailable page.
    #expect(L04Entry.resolve("official-detail", hosted: true) == .officialEvent)
    #expect(L04Entry.recordPath("server:9001") == "roam-record/server:9001")
    #expect(L04Entry.recordPath("1700000000000") == "roam-record/1700000000000")
    for id in L04PassportContract.ids {
        #expect(L04Entry.resolve(id, hosted: false) == .local)
    }
}
