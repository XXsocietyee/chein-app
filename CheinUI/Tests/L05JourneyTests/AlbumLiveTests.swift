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
    #expect(L05AlbPileSpots.extra(count: 200, gathered: false) == 3080)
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

/// allin2-01: a refused stamp shows the server's sentence, and without one never claims a network fault.
@MainActor @Test func aRefusedStampSaysWhy() {
    #expect(StampCameraPage.refusalLine(" 今天已经存过了 ").zh == "今天已经存过了")
    #expect(StampCameraPage.refusalLine("今天已经存过了").en == "Not accepted. Your photo is kept.")
    #expect(StampCameraPage.refusalLine(nil).zh == "未通过，照片已保留")
    #expect(StampCameraPage.refusalLine("").en == "Not accepted. Your photo is kept.")
}

/// allin3-02: a refused rename keeps the server's sentence on the Chinese page; the English page never shows Chinese.
@MainActor @Test func aRefusedRenameSpeaksThePagesLanguage() {
    #expect(RenameSheet.refusalLine(" 名称含有违规内容 ").zh == "名称含有违规内容")
    #expect(RenameSheet.refusalLine("名称含有违规内容").en == "Couldn't rename. Please try again later.")
    #expect(RenameSheet.refusalLine("Too long").en == "Too long")
    #expect(RenameSheet.refusalLine(nil).zh == "改名失败，请稍后重试")
}

/// allin2-01: the album counts all its stamps, not the pages read so far; without a count, the stamps shown.
@Test func theAlbumCountIsTheServersTotal() {
    #expect(L05AlbStampPages.count(read: 50, total: 132) == 132)
    #expect(L05AlbStampPages.count(read: 51, total: 50) == 51)
    #expect(L05AlbStampPages.count(read: 3, total: nil) == 3)
}
