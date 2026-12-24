import Foundation
import Testing
@testable import L19Games

// 站点的配图：到过才有，只收 https，故事里只有开了掷骰的才放。

private func station(_ raw: String?, done: Bool = false, arrived: Bool = false) -> L19PlayStation {
    L19PlayStation(id: 1, name: "没有签的那一件", address: "", story: "", passed: "", done: done, locked: false, lockReason: nil, arrived: arrived, picture: raw)
}

@Test func aStationPictureStaysHiddenUntilThePlayerGetsThere() {
    let raw = "https://example.com/a.jpg"
    #expect(station(raw).pictureURL == nil)
    #expect(station(raw, arrived: true).pictureURL == URL(string: raw))
    #expect(station(raw, done: true).pictureURL == URL(string: raw))
}

@Test func onlyHTTPSStationPicturesAreKept() {
    for raw in ["http://example.com/a.jpg", "media-asset:7", "", nil] as [String?] { #expect(station(raw, done: true).pictureURL == nil, "\(raw ?? "nil")") }
}

@MainActor @Test func theStoryShowsAStationPictureOnlyInADiceRunAndOnlyOnce() {
    let a = URL(string: "https://example.com/a.jpg"), one = station("https://example.com/a.jpg", done: true)
    #expect(L19StoryRunHost.picture(one, dice: true, shown: nil) == a)
    #expect(L19StoryRunHost.picture(one, dice: true, shown: URL(string: "https://example.com/b.jpg")) == a)
    #expect(L19StoryRunHost.picture(one, dice: true, shown: a) == nil)
    #expect(L19StoryRunHost.picture(one, dice: false, shown: nil) == nil)
    #expect(L19StoryRunHost.picture(station(nil, done: true), dice: true, shown: nil) == nil)
}
