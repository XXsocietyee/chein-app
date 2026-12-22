#if DEBUG
import CheinAssets
import Testing
@testable import L02Discover

/// QA-404: the bundled sample pictures belong to sample pages only.
@MainActor struct L02LivePictureTests {
    @Test func aLivePageNeverShowsASample() {
        for state in [CheinPictureState.loading, .failed, .noAddress] {
            for title in ["", "外滩夜行档案"] {
                #expect(!L02LivePicture.showsSample(state, live: true, title: title))
            }
        }
    }

    @Test func aSamplePageKeepsItsPicture() {
        #expect(L02LivePicture.showsSample(.noAddress, live: false, title: ""))
        #expect(L02LivePicture.showsSample(.noAddress, live: false, title: "外滩夜行档案"))
        #expect(L02LivePicture.showsSample(.failed, live: false, title: ""))
        #expect(!L02LivePicture.showsSample(.failed, live: false, title: "外滩夜行档案"))
        #expect(!L02LivePicture.showsSample(.loading, live: false, title: ""))
    }

    @Test func plainHttpLinksAreReadOverHttps() {
        #expect(L02LivePicture.link("http://img.example.com/a.jpg")?.absoluteString == "https://img.example.com/a.jpg")
        #expect(L02LivePicture.link("//img.example.com/a.jpg")?.absoluteString == "https://img.example.com/a.jpg")
        #expect(L02LivePicture.link("a.jpg") == nil)
        #expect(L02LivePicture.link(nil) == nil)
    }
}
#endif
