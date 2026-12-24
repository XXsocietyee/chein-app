import CoreLocation
import Foundation
import Testing
import CheinRoute
@testable import L18Publish

// studio2-place · 选地点: conversion, reach slider, draft edit, highlight and address logic.

@Test func studio2PlaceConvertsShanghaiDeviceLocationToGCJ02() {
    // 人民广场, WGS-84 from the device → GCJ-02 (the map's and the server's system in mainland China).
    let wgs = CLLocationCoordinate2D(latitude: 31.2304, longitude: 121.4737)
    let gcj = Studio2PlaceGeo.gcj02(fromWGS84: wgs)
    #expect(abs(gcj.latitude - 31.2284577) < 1e-6)
    #expect(abs(gcj.longitude - 121.4782231) < 1e-6)
    // The known Shanghai offset is a few hundred metres.
    let shift = Studio2PlaceGeo.metres(wgs, gcj)
    #expect(shift > 400 && shift < 600)
}

@Test func studio2PlaceLeavesNonChinaLocationUnchanged() {
    let london = CLLocationCoordinate2D(latitude: 51.5074, longitude: -0.1278)
    let out = Studio2PlaceGeo.gcj02(fromWGS84: london)
    #expect(out.latitude == london.latitude)
    #expect(out.longitude == london.longitude)
    #expect(!Studio2PlaceGeo.isInConversionBox(london))
    let sanFrancisco = CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194)
    #expect(Studio2PlaceGeo.gcj02(fromWGS84: sanFrancisco).latitude == sanFrancisco.latitude)
}

@Test func studio2PlaceDistanceText() {
    #expect(Studio2PlaceGeo.distanceText(556, english: false) == "560 米")
    #expect(Studio2PlaceGeo.distanceText(1_890, english: false) == "1.9 公里")
    #expect(Studio2PlaceGeo.distanceText(3_700, english: true) == "3.7 km")
    #expect(Studio2PlaceGeo.distanceText(2, english: true) == "10 m")
    #expect(Studio2PlaceGeo.distanceText(12_400, english: false) == "12 公里")
}

@Test func studio2PlaceRadiusClampsAndSnaps() {
    #expect(Studio2PlaceRadius.clamped(5) == 20)
    #expect(Studio2PlaceRadius.clamped(500) == 200)
    #expect(Studio2PlaceRadius.value(atBarFraction: -0.4) == 20)
    #expect(Studio2PlaceRadius.value(atBarFraction: 1.4) == 200)
    #expect(Studio2PlaceRadius.value(atBarFraction: 0.36) == 20)
    // Halfway along the movable part of the bar: 110 m, on a 5 m step.
    #expect(Studio2PlaceRadius.value(atBarFraction: 0.68) == 110)
    #expect(Studio2PlaceRadius.value(atBarFraction: 0.5) % 5 == 0)
    #expect(abs(Studio2PlaceRadius.fill(20) - 0.36) < 1e-9)
    #expect(abs(Studio2PlaceRadius.fill(200) - 1) < 1e-9)
}

@Test func studio2PlaceRadiusStretchesOnlyPastAnEnd() {
    #expect(Studio2PlaceRadius.overshoot(atBarFraction: 0.7) == 0)
    #expect(Studio2PlaceRadius.overshoot(atBarFraction: 1.2) > 0)
    #expect(Studio2PlaceRadius.overshoot(atBarFraction: 0) < 0)
    let none = Studio2PlaceRadius.stretch(overshoot: 0)
    #expect(none.scale == 1 && none.offset == 0)
    let far = Studio2PlaceRadius.stretch(overshoot: 3)
    #expect(abs(far.scale - 1.04) < 1e-9 && far.offset == 6)
    let below = Studio2PlaceRadius.stretch(overshoot: -3)
    #expect(abs(below.scale - 1.04) < 1e-9 && below.offset == -6)
}

@Test func studio2PlaceRadiusStepsTenMetresForVoiceOver() {
    #expect(Studio2PlaceRadius.stepped(50, up: true) == 60)
    #expect(Studio2PlaceRadius.stepped(50, up: false) == 40)
    #expect(Studio2PlaceRadius.stepped(195, up: true) == 200)
    #expect(Studio2PlaceRadius.stepped(25, up: false) == 20)
    #expect(Studio2PlaceRadius.isAtEnd(20) && Studio2PlaceRadius.isAtEnd(200) && !Studio2PlaceRadius.isAtEnd(50))
}

private func studio2PlaceDraft() -> Studio2Draft {
    Studio2Draft(id: "d1", title: "雨夜的来信", chapters: [
        Studio2Chapter(id: "c1", title: "外滩源", place: Studio2Place(name: "外滩源 33 号", latitude: 31.2428, longitude: 121.4905)),
        Studio2Chapter(id: "c2", title: "钟楼下", blocks: [.placeGate, .text(Studio2Paragraph(runs: [Studio2Run("钟声")]))]),
        Studio2Chapter(id: "c3", title: "靠窗的位子", place: Studio2Place(name: "圆明园路", latitude: 31.2419, longitude: 121.4882, radius: 30)),
    ])
}

@Test func studio2PlaceChangesOnlyThatChaptersPlace() throws {
    let draft = studio2PlaceDraft()
    let place = Studio2PlaceDraftEdit.place(name: "  海关大楼 ", address: "中山东一路 13 号",
                                            at: CLLocationCoordinate2D(latitude: 31.2386, longitude: 121.4907), radius: 80)
    let next = try Studio2PlaceDraftEdit.applying(place, chapterID: "c2", to: draft)
    #expect(next.chapters[1].place == Studio2Place(name: "海关大楼", address: "中山东一路 13 号", latitude: 31.2386, longitude: 121.4907, radius: 80))
    #expect(next.chapters[1].blocks == draft.chapters[1].blocks)
    #expect(next.chapters[1].title == draft.chapters[1].title)
    #expect(next.chapters[0] == draft.chapters[0])
    #expect(next.chapters[2] == draft.chapters[2])
    #expect(next.title == draft.title && next.id == draft.id)
}

@Test func studio2PlaceRefusesAMissingChapter() {
    let place = Studio2Place(name: "x", latitude: 31, longitude: 121)
    #expect(throws: Studio2PlaceDraftEdit.Failure.chapterMissing) {
        try Studio2PlaceDraftEdit.applying(place, chapterID: "nope", to: studio2PlaceDraft())
    }
}

@Test func studio2PlaceListsOtherChaptersWithTheirNumbers() {
    let others = Studio2PlaceDraftEdit.others(in: studio2PlaceDraft(), excluding: "c1")
    #expect(others.map(\.number) == [3])
    #expect(others.first?.place.name == "圆明园路")
}

@Test func studio2PlaceSavesThroughTheDraftStore() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("studio2-place-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let store = try Studio2DraftStore(accountID: "42", root: root)
    try store.save(studio2PlaceDraft())
    let loaded = try #require(try store.load("d1"))
    let place = Studio2Place(name: "海关大楼", latitude: 31.2386, longitude: 121.4907, radius: 120)
    try store.save(try Studio2PlaceDraftEdit.applying(place, chapterID: "c2", to: loaded))
    let again = try #require(try store.load("d1"))
    #expect(again.chapters[1].place == place)
    #expect(again.chapters[0] == loaded.chapters[0])
}

@Test func studio2PlaceHighlightsMatchedCharacters() {
    let runs = Studio2PlaceHighlight.runs("和平饭店", ranges: [NSRange(location: 0, length: 2)])
    #expect(runs == [.init(text: "和平", matched: true), .init(text: "饭店", matched: false)])
    let middle = Studio2PlaceHighlight.runs("老和平影都", ranges: [NSRange(location: 1, length: 2)])
    #expect(middle.map(\.matched) == [false, true, false])
    // Out-of-range or empty ranges are ignored.
    #expect(Studio2PlaceHighlight.runs("外滩", ranges: [NSRange(location: 5, length: 2)]) == [.init(text: "外滩", matched: false)])
}

@Test func studio2PlaceNamesTheCardFromALookup() {
    #expect(Studio2PlaceAddress.name(areaOfInterest: "外滩源", name: "33 号", thoroughfare: nil, subThoroughfare: nil) == "外滩源")
    #expect(Studio2PlaceAddress.name(areaOfInterest: nil, name: "海关大楼", thoroughfare: "中山东一路", subThoroughfare: "13号") == "海关大楼")
    #expect(Studio2PlaceAddress.name(areaOfInterest: " ", name: nil, thoroughfare: "福州路", subThoroughfare: "88号") == "福州路 88号")
    #expect(Studio2PlaceAddress.address(thoroughfare: "中山东一路", subThoroughfare: "33号", subLocality: "黄浦区", locality: "上海市") == "中山东一路 33号")
    #expect(Studio2PlaceAddress.address(thoroughfare: nil, subThoroughfare: nil, subLocality: "黄浦区", locality: "上海市") == "上海市 黄浦区")
}

// Review #662: a fly keeps only its own landing; 放在这里 waits; a typed name stays; 回到这一章的地点 restores exactly.

private let studio2PlaceSaved = Studio2Place(name: "海关大楼", address: "中山东一路 13 号", latitude: 31.2386, longitude: 121.4907, radius: 50)
private func studio2PlaceAt(_ lat: Double, _ lng: Double) -> CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lng) }

@Test func studio2PlaceOpeningAndLandingOnTheSavedPointKeepsIt() {
    let target = studio2PlaceAt(31.2386, 121.4907)
    let pending = Studio2PlaceLanding.Pending(requested: target, target: studio2PlaceSaved)
    // MapKit reports the camera a hair off and the pin exactly on the point: keep, no lookup.
    #expect(Studio2PlaceLanding.decide(cameraCentre: studio2PlaceAt(31.23860001, 121.4907), underPin: target, pending: pending) == .keep)
    // No pin measurement yet: still keep.
    #expect(Studio2PlaceLanding.decide(cameraCentre: target, underPin: nil, pending: pending) == .keep)
}

@Test func studio2PlaceAnyOtherLandingIsLookedUp() {
    let target = studio2PlaceAt(31.2386, 121.4907)
    let pending = Studio2PlaceLanding.Pending(requested: target, target: studio2PlaceSaved)
    // A pick where the map already was leaves the pending place; the author's next drag lands 200 m away.
    #expect(Studio2PlaceLanding.decide(cameraCentre: studio2PlaceAt(31.2404, 121.4907), underPin: studio2PlaceAt(31.2404, 121.4907), pending: pending) == .lookUp)
    // A drag during the fly ends 20 m short of the target.
    #expect(Studio2PlaceLanding.decide(cameraCentre: studio2PlaceAt(31.23878, 121.4907), underPin: nil, pending: pending) == .lookUp)
    // The first camera event of an automatic camera (far away) never keeps the place.
    #expect(Studio2PlaceLanding.decide(cameraCentre: studio2PlaceAt(0.1, 0.1), underPin: nil, pending: pending) == .lookUp)
    // No fly at all.
    #expect(Studio2PlaceLanding.decide(cameraCentre: target, underPin: target, pending: nil) == .lookUp)
}

@Test func studio2PlaceMovesTheCameraOnceSoThePlaceSitsUnderThePin() {
    let target = studio2PlaceAt(31.2386, 121.4907)
    let pending = Studio2PlaceLanding.Pending(requested: target, target: studio2PlaceSaved)
    // The pin sits 60 m south of the camera centre: correct once…
    let pin = studio2PlaceAt(31.23806, 121.4907)
    #expect(Studio2PlaceLanding.decide(cameraCentre: target, underPin: pin, pending: pending) == .correct)
    let camera = Studio2PlaceLanding.cameraCentre(for: target, cameraCentre: target, underPin: pin)
    #expect(abs(camera.latitude - 31.23914) < 1e-9)
    // …then the target is under the pin and the place is kept, even if a few centimetres remain.
    let corrected = Studio2PlaceLanding.Pending(requested: camera, target: studio2PlaceSaved, corrected: true)
    #expect(Studio2PlaceLanding.decide(cameraCentre: camera, underPin: studio2PlaceAt(31.2386000001, 121.4907), pending: corrected) == .keep)
    #expect(Studio2PlaceLanding.decide(cameraCentre: camera, underPin: pin, pending: corrected) == .keep)
}

@Test func studio2PlaceReturningToTheSavedPlaceCarriesItsNameAndAddress() {
    // 回到这一章的地点 flies with the saved place as the pending target; landing keeps it, no lookup.
    let pending = Studio2PlaceLanding.Pending(requested: studio2PlaceAt(31.2386, 121.4907), target: studio2PlaceSaved)
    #expect(pending.target.name == "海关大楼")
    #expect(pending.target.address == "中山东一路 13 号")
    #expect(Studio2PlaceLanding.decide(cameraCentre: pending.requested, underPin: pending.targetCoordinate, pending: pending) == .keep)
}

@Test func studio2PlaceSaveIsOffWhileTheMapMoves() {
    #expect(Studio2PlaceSaveGate.canSave(ready: true, hasCentre: true, mapMoving: false, saving: false))
    #expect(!Studio2PlaceSaveGate.canSave(ready: true, hasCentre: true, mapMoving: true, saving: false))
    #expect(!Studio2PlaceSaveGate.canSave(ready: true, hasCentre: false, mapMoving: false, saving: false))
    #expect(!Studio2PlaceSaveGate.canSave(ready: true, hasCentre: true, mapMoving: false, saving: true))
    #expect(!Studio2PlaceSaveGate.canSave(ready: false, hasCentre: true, mapMoving: false, saving: false))
}

@Test func studio2PlaceKeepsATypedNameWhenTheLookupAnswers() {
    #expect(Studio2PlaceNaming.afterLookup(found: "海关大楼", current: "钟楼下的门", typed: true) == "钟楼下的门")
    #expect(Studio2PlaceNaming.afterLookup(found: nil, current: "钟楼下的门", typed: true) == "钟楼下的门")
    #expect(Studio2PlaceNaming.afterLookup(found: "海关大楼", current: "外滩源 33 号", typed: false) == "海关大楼")
    #expect(Studio2PlaceNaming.afterLookup(found: nil, current: "外滩源 33 号", typed: false) == "")
}

// Second review: an unmoved landing (keyboard, zoom about the same point) keeps everything once its lookup answered.

@Test func studio2PlaceAnUnmovedLandingStaysWhenItsLookupHasAnswered() {
    let centre = studio2PlaceAt(31.2386, 121.4907)
    // The keyboard opened: the camera centre shifted but the point under the pin is 1 m away.
    let underPin = studio2PlaceAt(31.23861, 121.4907)
    #expect(Studio2PlaceLanding.decide(cameraCentre: studio2PlaceAt(31.2391, 121.4907), underPin: underPin, pending: nil,
                                       centre: centre, centreLookedUp: true) == .stay)
    // A zoom about the same point.
    #expect(Studio2PlaceLanding.decide(cameraCentre: centre, underPin: centre, pending: nil, centre: centre, centreLookedUp: true) == .stay)
    #expect(!Studio2PlaceLanding.hasMoved(from: centre, to: underPin))
}

@Test func studio2PlaceAnUnmovedLandingIsLookedUpWhileItsLookupIsUnfinished() {
    let centre = studio2PlaceAt(31.2386, 121.4907)
    #expect(Studio2PlaceLanding.decide(cameraCentre: centre, underPin: centre, pending: nil, centre: centre, centreLookedUp: false) == .lookUp)
    // A real move (20 m) is always looked up, answered or not.
    let moved = studio2PlaceAt(31.23878, 121.4907)
    #expect(Studio2PlaceLanding.decide(cameraCentre: moved, underPin: moved, pending: nil, centre: centre, centreLookedUp: true) == .lookUp)
    #expect(Studio2PlaceLanding.hasMoved(from: centre, to: moved))
    // No centre yet (a new place): look it up.
    #expect(Studio2PlaceLanding.decide(cameraCentre: centre, underPin: centre, pending: nil, centre: nil, centreLookedUp: true) == .lookUp)
}

@MainActor @Test func studio2PlaceSaveWaitsAtMostFiveSecondsForALookup() {
    #expect(Studio2PlaceModel.saveLookupWait == 5_000_000_000)
}

@MainActor
private final class Studio2PlaceTimeoutBox {
    var fired = false
    /// What happened, in order: "lookup" when the lookup ran to its end, "timeout" when the limit fired.
    var events: [String] = []
}

// The order of events, not the wall clock, shows which side ended the wait (a slow Mac took 2.65 s for 0.2 s).
@MainActor @Test func studio2PlaceLookupWaitEndsAtTheLimitWithASlowLookup() async {
    // A lookup that would take 60 s (it stops when cancelled, as the geocoder lookup does) and a 0.2 s limit. The
    // 60 s are never waited for. With 4 s, a busy Intel Mac let the lookup end too, after the limit (12-24, 8.3 s).
    let box = Studio2PlaceTimeoutBox()
    let slow = Task { @MainActor in
        guard (try? await Task.sleep(nanoseconds: 60_000_000_000)) != nil else { return }
        box.events.append("lookup")
    }
    let answered = await Studio2PlaceLookupWait.wait(for: slow, limit: 200_000_000) {
        box.fired = true
        box.events.append("timeout")
    }
    #expect(!answered)
    #expect(box.fired)
    #expect(slow.isCancelled)
    // the limit ended the wait: the lookup was cut off and never ran its 60 s
    #expect(box.events == ["timeout"])
}

@MainActor @Test func studio2PlaceLookupWaitReturnsWhenTheLookupAnswersFirst() async {
    let box = Studio2PlaceTimeoutBox()
    let quick = Task { @MainActor in
        guard (try? await Task.sleep(nanoseconds: 50_000_000)) != nil else { return }
        box.events.append("lookup")
    }
    let answered = await Studio2PlaceLookupWait.wait(for: quick, limit: 3_000_000_000) {
        box.fired = true
        box.events.append("timeout")
    }
    #expect(answered)
    #expect(!box.fired)
    #expect(!quick.isCancelled)
    // the lookup answered and the wait ended without the 3 s limit firing
    #expect(box.events == ["lookup"])
}
