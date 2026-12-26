import CheinRoute
import Foundation
import Testing
@testable import L05Journey

// The 收集册 pages with live data (allin-07, 12-26).

private func stamps(_ ids: [String], more: Bool) -> CheinLoad<L05JourneyStampPageLive> {
    .loaded(L05JourneyStampPageLive(stamps: ids.map { L05JourneyStampLive(id: $0, picture: "", caption: "", date: "") }, hasMore: more))
}

private func ids(_ answer: CheinLoad<L05JourneyStampPageLive>) -> [String]? {
    if case .loaded(let page) = answer { return page.stamps.map(\.id) }
    return nil
}

/// Before the first live answer a page is loading; the samples and every other state stay as they are.
@Test func anAlbumPageIsLoadingUntilItHasRead() {
    #expect(L05AlbRead.shown("normal", live: true, read: false) == "loading")
    #expect(L05AlbRead.shown("normal", live: true, read: true) == "normal")
    #expect(L05AlbRead.shown("normal", live: false, read: false) == "normal")
    for state in ["error", "signed-out", "empty", "partial", "no-permission"] {
        #expect(L05AlbRead.shown(state, live: true, read: false) == state)
    }
}

/// A page whose stamps are all hidden is skipped while the server has more.
@MainActor @Test func hiddenStampPagesAreSkipped() async {
    var asked: [Int] = []
    let read = await L05AlbStampPages.read(from: 1) { page in
        asked.append(page)
        return page < 3 ? stamps([], more: true) : stamps(["7"], more: false)
    }
    #expect(asked == [1, 2, 3])
    #expect(read.page == 3)
    #expect(ids(read.answer) == ["7"])
}

@MainActor @Test func aStampPageWithStampsOrAFailureEndsTheRead() async {
    var asked = 0
    let full = await L05AlbStampPages.read(from: 2) { _ in
        asked += 1
        return stamps(["1"], more: true)
    }
    #expect(full.page == 2)
    #expect(asked == 1)
    let failed = await L05AlbStampPages.read(from: 1) { page in
        page == 1 ? stamps([], more: true) : .failed(message: "error")
    }
    #expect(failed.page == 2)
    #expect(ids(failed.answer) == nil)
}

/// A server that answers the same empty page again and again does not keep the album loading for ever.
@MainActor @Test func aRepeatedEmptyStampPageEnds() async {
    var asked = 0
    _ = await L05AlbStampPages.read(from: 1) { _ in
        asked += 1
        return stamps([], more: true)
    }
    #expect(asked == L05AlbStampPages.most + 1)
}

@MainActor @Test func anOpenStampWithoutADateStartsWithTheAction() {
    #expect(StampAlbumPage.veilLine(date: "").zh == "点任意处返回")
    #expect(StampAlbumPage.veilLine(date: "12.10").zh == "12.10 · 点任意处返回")
}

/// The adapter sends an empty address for a stamp without an approved picture: no sample photo may stand for it.
@Test func aLiveStampWithoutAPictureHasNone() {
    let live = L05JourneyLive.stamp(L05JourneyStampLive(id: "4", picture: "", caption: "", date: ""), index: 0)
    #expect(live.remote == nil)
}

/// The live stamp finder paints no sample city photo before the player's own shot.
@MainActor @Test func theLiveFinderHasNoSamplePhoto() {
    #expect(L05AlbStampArt.picture(samples: false) == nil)
    #expect(L05AlbStampArt.picture(samples: true) != nil)
}

/// The server sends up to 40 cards: each lies inside the pile. Up to 24 the prototype's places do not move.
@Test func everyCardLiesInsideThePile() {
    for count in 1...40 {
        let height = 520 + L05AlbPileSpots.extra(count: count, gathered: false)
        for index in 0..<count {
            let y = L05AlbPileSpots.spot(index, count: count, gathered: false).y
            #expect(y >= 0)
            #expect(y < height)
        }
    }
    #expect(L05AlbPileSpots.extra(count: 24, gathered: false) == 0)
    #expect(L05AlbPileSpots.extra(count: 40, gathered: false) == 280)
    #expect(L05AlbPileSpots.extra(count: 40, gathered: true) == 0)
    #expect(L05AlbPileSpots.spot(0, count: 7, gathered: false).y == 400)
    #expect(L05AlbPileSpots.delay(39) == L05AlbPileSpots.delay(12))
}

/// A refused permission and a missing camera are two notes; neither opens the camera.
@Test func cameraFaults() {
    #expect(L05JourneyCameraAccess.fault(.denied) == "cam-denied")
    #expect(L05JourneyCameraAccess.fault(.unavailable) == "cam-noset")
    #expect(L05JourneyCameraAccess.fault(.allowed) == nil)
    #expect(L05JourneyCameraAccess.fault(.undecided) == nil)
}

/// A city medal has no pin: its template's picture is shown, else the letter disc. An achievement goes by its code.
@Test func aCityMedalShowsItsPictureOrTheDisc() {
    func medal(_ family: L05JourneyBadgeLive.Family, code: String) -> L05JourneyBadgeLive {
        L05JourneyBadgeLive(id: code, code: code, family: family, name: "外滩源", nameEn: "", track: 0, statement: "",
                            condition: "", obtained: nil, locked: false, image: "")
    }
    #expect(L05AlbBadgeArt.pin(medal(.city, code: "")) == nil)
    #expect(CheinBadgePin.path(code: "", locked: false) == nil)
    #expect(L05AlbBadgeArt.pin(medal(.achievement, code: "ROAM_POI_12")) == CheinBadgePin.file("citylit", locked: false))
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
