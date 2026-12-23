import Foundation
import Testing
import CheinDesign
@testable import L15Account

@MainActor struct AboutScreenTests {
    @Test func reviewLinkNeedsARealAppStoreID() {
        #expect(AboutScreen.storeReviewURL(appStoreID: "1234567890")?.absoluteString
            == "itms-apps://apps.apple.com/app/id1234567890?action=write-review")
        #expect(AboutScreen.storeReviewURL(appStoreID: nil) == nil)
        #expect(AboutScreen.storeReviewURL(appStoreID: "") == nil)
        #expect(AboutScreen.storeReviewURL(appStoreID: "$(QUESTIFY_APP_STORE_ID)") == nil)
    }

    /// QA-414: the e-mail row opens a bare mailto link; nothing is prefilled.
    @Test func supportMailLinkCarriesOnlyTheAddress() {
        #expect(CheinSupportMail.url(" support@example.com ")?.absoluteString == "mailto:support@example.com")
        #expect(CheinSupportMail.url("") == nil)
        #expect(CheinSupportMail.url("  ") == nil)
    }

    /// Callers that do not pass an e-mail keep their old value: no e-mail row.
    @Test func aboutFactsHaveNoEmailUnlessOneIsPassed() {
        let plain = L15SettingsAbout(version: "1", build: "1", filingNumber: nil, contactPhone: nil)
        #expect(plain.contactEmail == nil)
        let us = L15SettingsAbout(version: "1", build: "1", filingNumber: nil, contactPhone: nil, contactEmail: "support@example.com")
        #expect(us.contactEmail == "support@example.com")
        #expect(us.contactPhone == nil)
    }
}
