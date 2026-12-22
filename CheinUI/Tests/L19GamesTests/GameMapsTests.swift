import Foundation
import Testing
@testable import L19Games

// G5: the `cheinMaps` message is checked before Apple Maps opens. The page script itself is checked on the real world
// game by Tests/GamePageScripts/g5_maps_shim.mjs.

@Test func mapsOnlyOnTheOrienteeringPages() {
    #expect(L19GameMaps.applies(pageID: "orienteering"))
    #expect(L19GameMaps.applies(pageID: "orient-world"))
    #expect(!L19GameMaps.applies(pageID: "play-session"))
    #expect(!L19GameMaps.applies(pageID: "monopoly"))
    #expect(!L19GameMaps.applies(pageID: "city-fog"))
    #expect(!L19GameMaps.applies(pageID: ""))
}

@Test func mapsAcceptsAStopInRange() {
    let body: [String: Any] = ["latitude": NSNumber(value: 31.241292), "longitude": NSNumber(value: 121.489246), "name": "半岛酒店 · 大堂传统圣诞树"]
    let stop = L19GameMaps.stop(from: body)
    #expect(stop == L19MapStop(latitude: 31.241292, longitude: 121.489246, name: "半岛酒店 · 大堂传统圣诞树"))
}

@Test func mapsPassesCoordinatesThroughUnchanged() {
    // The page already chose GCJ-02 (mainland) or WGS-84 (Hong Kong, Macau); the app never converts again.
    let stop = L19GameMaps.stop(from: ["latitude": NSNumber(value: 22.281775), "longitude": NSNumber(value: 114.160117)] as [String: Any])
    #expect(stop?.latitude == 22.281775)
    #expect(stop?.longitude == 114.160117)
    #expect(stop?.name == nil)
}

@Test func mapsAcceptsTheEdgesOfTheRange() {
    #expect(L19GameMaps.stop(from: ["latitude": NSNumber(value: 90), "longitude": NSNumber(value: -180)] as [String: Any]) != nil)
    #expect(L19GameMaps.stop(from: ["latitude": NSNumber(value: -90), "longitude": NSNumber(value: 180)] as [String: Any]) != nil)
}

@Test func mapsRejectsBadCoordinates() {
    let bad: [[String: Any]] = [
        ["latitude": NSNumber(value: 90.0001), "longitude": NSNumber(value: 0)],
        ["latitude": NSNumber(value: -91), "longitude": NSNumber(value: 0)],
        ["latitude": NSNumber(value: 0), "longitude": NSNumber(value: 180.5)],
        ["latitude": NSNumber(value: 0), "longitude": NSNumber(value: -181)],
        ["latitude": NSNumber(value: Double.nan), "longitude": NSNumber(value: 0)],
        ["latitude": NSNumber(value: Double.infinity), "longitude": NSNumber(value: 0)],
        ["latitude": NSNumber(value: 0), "longitude": NSNumber(value: -Double.infinity)],
        ["latitude": NSNumber(value: true), "longitude": NSNumber(value: 0)],
        ["latitude": "31.2", "longitude": NSNumber(value: 121.4)],
        ["latitude": NSNull(), "longitude": NSNumber(value: 121.4)],
        ["longitude": NSNumber(value: 121.4)],
        ["latitude": NSNumber(value: 31.2)],
        [:],
    ]
    for body in bad {
        #expect(L19GameMaps.stop(from: body) == nil)
    }
    #expect(L19GameMaps.stop(from: "31.2,121.4") == nil)
    #expect(L19GameMaps.stop(from: [NSNumber(value: 31.2), NSNumber(value: 121.4)]) == nil)
}

@Test func mapsNameIsTrimmedAndLimited() {
    #expect(L19GameMaps.name("  外滩源  ") == "外滩源")
    #expect(L19GameMaps.name("") == nil)
    #expect(L19GameMaps.name("   \n ") == nil)
    #expect(L19GameMaps.name(NSNumber(value: 3)) == nil)
    #expect(L19GameMaps.name(nil) == nil)
    #expect(L19GameMaps.name("外滩\u{0}源\u{7}") == "外滩源")
    let long = String(repeating: "树", count: 200)
    #expect(L19GameMaps.name(long)?.count == L19GameMaps.nameLimit)
    #expect(L19GameMaps.nameLimit == 80)
}

@Test func mapsIgnoresARepeatTap() {
    let first = Date(timeIntervalSince1970: 1_000)
    #expect(L19GameMaps.mayOpen(now: first, last: nil))
    #expect(!L19GameMaps.mayOpen(now: first.addingTimeInterval(0.4), last: first))
    #expect(L19GameMaps.mayOpen(now: first.addingTimeInterval(L19GameMaps.repeatInterval), last: first))
    // A clock that went back never blocks the button.
    #expect(L19GameMaps.mayOpen(now: first.addingTimeInterval(-5), last: first))
}

@Test func mapsShimGivesOnlyOpenLocationAndFailsSafe() {
    let shim = L19GameMaps.shim
    #expect(shim.contains("messageHandlers.cheinMaps"))
    #expect(shim.contains("if(!h)return;"))
    #expect(shim.contains("if(typeof window.wx!=='undefined')return;"))
    #expect(shim.contains("'openLocation'"))
    #expect(shim.contains("slice(0,80)"))
    #expect(!shim.contains("address"))
    #expect(shim.hasPrefix("(function(){try{"))
    #expect(shim.hasSuffix("}catch(e){}})();"))
}
