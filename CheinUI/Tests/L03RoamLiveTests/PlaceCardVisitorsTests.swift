import Foundation
import Testing
@testable import L03RoamLive

// ui-1 play-modules C3 谁来过: 0 people → no module, at most five faces, only with a roam source id.

@Test func visitorsZeroPeopleIsNoModule() {
    #expect(PlaceCardVisitors(faces: [], total: 0) == nil)
    #expect(PlaceCardVisitors(faces: [], total: -3) == nil)
    #expect(PlaceCardVisitors(faces: [], total: 1)?.label.zh == "1 人来过")
}

@Test func visitorsKeepAtMostFiveWebFaces() {
    let urls = (1...7).compactMap { URL(string: "https://example.invalid/\($0).jpg") } + [URL(string: "file:///tmp/x.jpg")!, URL(string: "http://example.invalid/plain.jpg")!]
    let visitors = PlaceCardVisitors(faces: urls.reversed(), total: 12)
    #expect(visitors?.faces.count == 5)
    #expect(visitors?.faces.allSatisfy { $0.scheme == "https" } == true)
    #expect(visitors?.label.zh == "12 人来过")
}

/// HTML `.plc-fcs i`: a disc without a picture shows the first letter of the name; a picture wins when there is one.
@Test func visitorsDiscWithoutPictureShowsTheFirstLetter() throws {
    let letters = try #require(PlaceCardVisitors(faces: [], total: 12, names: ["柚子", "周", " ", "nan", "陈", "李", "王"]))
    #expect(letters.discs.count == 5)
    #expect(letters.discs.map(\.letter) == ["柚", "周", "N", "陈", "李"])
    #expect(letters.discs.allSatisfy { $0.picture == nil })
    let url = try #require(URL(string: "https://example.invalid/1.jpg"))
    let mixed = try #require(PlaceCardVisitors(faces: [url], total: 3, names: ["周", "南"]))
    #expect(mixed.discs == [.init(picture: url, letter: "周"), .init(picture: nil, letter: "南")])
    // The live read sends pictures only: one disc per picture, no letter.
    let live = try #require(PlaceCardVisitors(faces: [url], total: 3))
    #expect(live.discs == [.init(picture: url, letter: nil)])
    #if DEBUG
    #expect(PlaceCardVisitorsSamples.twelve?.discs.map(\.letter) == ["柚", "周", "南", "陈"])
    #endif
}

@Test func visitorsNeedARoamSourceID() {
    let base = ["name": "步高里牌楼", "lat": "31.2101", "lng": "121.4595"]
    #expect(PlaceCardPlace(params: base)?.roamID == nil)
    #expect(PlaceCardPlace(params: base.merging(["roam": "0"]) { $1 })?.roamID == nil)
    let place = PlaceCardPlace(params: base.merging(["roam": "88"]) { $1 })
    #expect(place?.roamID == 88)
    #expect(place?.params["roam"] == "88")
}
