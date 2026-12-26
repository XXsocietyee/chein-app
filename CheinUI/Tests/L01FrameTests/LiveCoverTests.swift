import Foundation
import Testing
import CheinDesign
@testable import L01Frame

/// QA-404: a live card shows its own cover or the neutral fill, never a bundled sample photo.
@Test func liveCoverWithAGoodAddressLoadsIt() {
    let url = "https://cdn.example.com/club/42/cover.jpg"
    #expect(L01Cover.live(url: url).shown(sample: "club_apply_hero.jpg") == .remote(URL(string: url)!))
    #expect(L01Cover.live(url: "  " + url + "\n", none: L01Pictures.clubCoverDefault).shown(sample: "x.jpg") == .remote(URL(string: url)!))
}

@Test func liveCoverWithHTTPOrABrokenAddressShowsTheNeutralFill() {
    var addresses = ["http://cdn.example.com/a.jpg", "https://", "ftp://cdn.example.com/a.jpg", "/cover.jpg", "cover.png"]
    #if !DEBUG
    // Debug builds let the scripted picture pages name a bundled picture.
    addresses += ["cover.jpg", "club_apply_hero.jpg"]
    #endif
    for bad in addresses {
        #expect(L01Cover.live(url: bad).shown(sample: "club_apply_hero.jpg") == .neutral)
        #expect(L01Cover.live(url: bad, none: L01Pictures.clubCoverDefault).shown(sample: "club_apply_hero.jpg") == .neutral)
    }
}

@Test func liveCoverWithoutACoverUsesThePageDefaultOrTheNeutralFill() {
    #expect(L01Cover.live(url: nil, none: L01Pictures.clubCoverDefault).shown(sample: "club_apply_hero.jpg") == .fallback("clubs-a/club_cover_default.jpg"))
    #expect(L01Cover.live(url: " ", none: L01Pictures.clubCoverDefault).shown(sample: "club_apply_hero.jpg") == .fallback("clubs-a/club_cover_default.jpg"))
    #expect(L01Cover.live(url: nil).shown(sample: "fe-night.jpg") == .neutral)
    #expect(L01Cover.live(url: "").shown(sample: "fe-night.jpg") == .neutral)
}

@Test func sampleCoverKeepsTheBundledPicture() {
    #expect(L01Cover.sample.shown(sample: "club_apply_hero.jpg") == .sample("club_apply_hero.jpg"))
    #expect(L01Fixtures.Club(id: "c2", name: .init(zh: "", en: ""), city: .init(zh: "", en: ""), members: 0, groups: 0, free: true)
        .cover.shown(sample: L01Pictures.club("c2")) == .sample("shanghai-slice.jpg"))
}

/// Live club cards, 帖文 authors and home cards are marked live where they are mapped.
@MainActor
@Test func liveMappingsMarkTheirCoversLive() {
    let post = L01LivePost(id: "7", author: "城瘾玩家", topic: nil, createTime: "2026-12-18T22:48:00", body: "", likes: nil,
                           comments: nil, reposts: nil, verified: false, photoURLs: [], avatarURL: nil, authorID: nil,
                           mine: false, liked: false)
    #expect(PostFeedPage.card(post).avatarCover == .live(url: nil))
    let home = L01LiveHomeCard(id: "flavor-tour", isActivity: false, title: "", coverURL: nil)
    #expect(home.cover(sample: false).shown(sample: home.localCover) == .neutral)
    #expect(home.cover(sample: true).shown(sample: home.localCover) == .sample("flavor-tour.jpg"))
}

/// The "cover-missing" review state has no bundled picture to fall back on, so it shows what a live card without one shows.
@MainActor
@Test func missingCoverStateDrawsNoSamplePhoto() {
    let content = L01HomeContent.coverMissing
    #expect(content.reco.first.map { $0.cover(sample: true).shown(sample: $0.localCover) } == .neutral)
    #expect(content.nearby.allSatisfy { $0.cover(sample: true).shown(sample: $0.localCover) == .neutral })
}
