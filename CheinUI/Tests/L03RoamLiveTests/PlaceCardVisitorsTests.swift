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

@Test func visitorsNeedARoamSourceID() {
    let base = ["name": "步高里牌楼", "lat": "31.2101", "lng": "121.4595"]
    #expect(PlaceCardPlace(params: base)?.roamID == nil)
    #expect(PlaceCardPlace(params: base.merging(["roam": "0"]) { $1 })?.roamID == nil)
    let place = PlaceCardPlace(params: base.merging(["roam": "88"]) { $1 })
    #expect(place?.roamID == 88)
    #expect(place?.params["roam"] == "88")
}
