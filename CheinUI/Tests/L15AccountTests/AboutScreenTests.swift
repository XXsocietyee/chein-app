import Foundation
import Testing
@testable import L15Account

@MainActor struct AboutScreenTests {
    @Test func reviewLinkNeedsARealAppStoreID() {
        #expect(AboutScreen.storeReviewURL(appStoreID: "1234567890")?.absoluteString
            == "itms-apps://apps.apple.com/app/id1234567890?action=write-review")
        #expect(AboutScreen.storeReviewURL(appStoreID: nil) == nil)
        #expect(AboutScreen.storeReviewURL(appStoreID: "") == nil)
        #expect(AboutScreen.storeReviewURL(appStoreID: "$(QUESTIFY_APP_STORE_ID)") == nil)
    }
}
