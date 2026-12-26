import CheinRoute
import Testing
@testable import L05Journey

// The 收集册 pages with live data, second pass (allin2-11, 12-26).

/// The live stamp finder paints no sample city photo before the player's own shot.
@MainActor @Test func theLiveFinderHasNoSamplePhoto() {
    #expect(L05AlbStampArt.picture(samples: false) == nil)
    #expect(L05AlbStampArt.picture(samples: true) != nil)
}

/// Back on a page with an answer it keeps what is shown while it reads again; a fault or the sign-in starts afresh.
@Test func anAlbumPageKeepsItsPlaceOnReturn() {
    for state in ["normal", "empty", "filtered", "filtered-empty", "gathered"] {
        #expect(L05AlbRead.keeps(state, read: true))
        #expect(L05AlbRead.keeps(state, read: false) == false)
    }
    for state in ["loading", "error", "signed-out", "partial", "no-permission"] {
        #expect(L05AlbRead.keeps(state, read: true) == false)
    }
}

/// The 3D page without a badge of the player's own wall says so; it never shows a sample badge.
@MainActor @Test func theBadgePageNeverShowsASampleBadgeLive() {
    #expect(Badge3DPage.isMissing(live: true, badges: 0))
    #expect(Badge3DPage.isMissing(live: true, badges: 3) == false)
    #expect(Badge3DPage.isMissing(live: false, badges: 0) == false)
}

/// A lit badge without a date (the server sent none) is not said to have been earned at the time 已点亮.
@MainActor @Test func aBadgeWithoutADateNamesItsState() {
    func badge(_ obtained: String?) -> L05Badge {
        L05JourneyLive.badge(L05JourneyBadgeLive(id: "1", code: "", family: .city, name: "外滩源", nameEn: "", track: 0, statement: "",
                                                condition: "", obtained: obtained, locked: false, image: ""))
    }
    #expect(BadgeSheet.hasDate(badge(nil)) == false)
    #expect(BadgeSheet.hasDate(badge("2026-12-10 09:00:00")))
}

/// 分享 on the 3D badge names the badge.
@MainActor @Test func theSharedBadgeIsNamed() throws {
    let badge = try #require(L05Badges.all.first)
    #expect(Badge3DPage.shareName(badge).zh == "\(badge.name.zh) · 城瘾")
    #expect(Badge3DPage.shareName(badge).en == "\(badge.name.en) · Chein")
}
