import CheinRoute
import Testing
@testable import L15Account

#if DEBUG
/// Every form state of #667 can be opened from the review host's 个人资料 page.
@Test func profilePageListsThePhoneLinkStates() throws {
    let page = try #require(L15Account.pages.first { $0.id == "profile-edit" })
    for state in CheinPhoneLinkSample.formStates + CheinPhoneLinkSample.pageStates + ["link-joining"] {
        #expect(page.states.contains(state), "\(state)")
    }
}
#endif

@Test func maskedPhoneStaysMaskedInTheRow() {
    var profile = AccountProfile.empty
    profile.phone = "138****8001"
    #expect(profile.maskedPhone == "138****8001")
}
