#if DEBUG
import Testing
@testable import L13Orders

/// QA-404: a live order without a cover shows the placeholder, a sample order its prototype picture.
@MainActor struct L13CoverPictureTests {
    @Test func onlyASampleOrderShowsTheBundledPicture() {
        #expect(L13CoverPicture.showsSample(url: nil, live: false))
        #expect(!L13CoverPicture.showsSample(url: nil, live: true))
        #expect(!L13CoverPicture.showsSample(url: "https://img.example.com/a.jpg", live: true))
        #expect(!L13CoverPicture.showsSample(url: "https://img.example.com/a.jpg", live: false))
    }
}
#endif
