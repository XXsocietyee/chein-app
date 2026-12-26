import Testing
@testable import L15Account

// address-edit: a participant's phone, mainland China (bare 11 digits on the server) or the United States (+1).

@Test func aStoredUSNumberStaysAUSNumber() {
    let region = ParticipantPhone.region(of: "+14155550132")
    #expect(region == .unitedStates)
    let text = region.shown("+14155550132")
    #expect(text == "(415) 555-0132")
    #expect(region.isValid(text))
    // It was sent back as the mainland number 14155550132.
    #expect(region.stored(text) == "+14155550132")
}

@Test func aMainlandNumberIsStoredAsBefore() {
    let region = ParticipantPhone.region(of: "13800008001")
    #expect(region == .china)
    #expect(region.shown("13800008001") == "138 0000 8001")
    #expect(region.stored("138 0000 8001") == "13800008001")
    #expect(region.typed("+86 138 0000 8001") == "138 0000 8001")
}

@Test func theSaveRulesAreCheckedBeforeSending() {
    #expect(ParticipantPhone.china.isValid("138 0000 8001"))
    #expect(!ParticipantPhone.china.isValid("120 0000 8001"))
    #expect(!ParticipantPhone.china.isValid("138 0000 80"))
    #expect(!ParticipantPhone.unitedStates.isValid("(115) 555-0132"))
    #expect(!ParticipantPhone.unitedStates.isValid("(415) 155-0132"))
    #expect(!ParticipantPhone.unitedStates.isValid("(415) 555-01"))
}

@Test func aUSNumberIsGroupedWhileTyping() {
    let region = ParticipantPhone.unitedStates
    #expect(region.typed("415") == "415")
    #expect(region.typed("4155") == "(415) 5")
    #expect(region.typed("(415) 555-01320") == "(415) 555-0132")
    #expect(region.typed("+1 415 555 0132") == "(415) 555-0132")
}

@Test func onlyAUSPlayerStartsOnPlusOne() {
    #expect(ParticipantPhone.start(market: "US") == .unitedStates)
    #expect(ParticipantPhone.start(market: "CN") == .china)
    #expect(ParticipantPhone.start(market: nil) == .china)
}

@Test func theListMasksBothCountries() {
    #expect(AccountAddressList.masked("13800008001") == "138 **** 8001")
    #expect(AccountAddressList.masked("+14155550132") == "+1 415 *** 0132")
    // Already masked by the server: spaced the same way.
    #expect(AccountAddressList.masked("139****0001") == "139 **** 0001")
    #expect(AccountAddressList.masked("139****00") == "139****00")
}
