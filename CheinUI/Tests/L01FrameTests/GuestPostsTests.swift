import CheinRoute
import Testing
@testable import L01Frame

// QA-406: a guest reads 帖文; the sign-in message stands only for a server that refuses guests.

@MainActor @Suite struct GuestPostsTests {
    @Test func onlyARefusalAsksToSignIn() {
        #expect(PostFeedPage.isRefused(.failed(message: L01LiveFail.signedOut)))
        #expect(!PostFeedPage.isRefused(.failed(message: "")))
        #expect(!PostFeedPage.isRefused(.loading))
        #expect(!PostFeedPage.isRefused(.empty))
        #expect(!PostFeedPage.isRefused(.loaded([])))
    }

    @Test func nobodyIsAGuestWithoutLiveContent() {
        // Previews and CheinHost have no provider: their sample posts stay usable.
        #expect(L01Live.provider != nil || !L01Live.isGuest)
    }
}
