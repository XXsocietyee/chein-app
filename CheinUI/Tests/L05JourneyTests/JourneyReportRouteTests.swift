import Foundation
import Testing
import CheinDesign
@testable import L05Journey

// ui-1 run-report: route source order (saved track → walking route → stops only → no map) and the ruler maths.

private func stop(_ i: Int, _ point: JourneyReportPoint?) -> JourneyReportStop {
    JourneyReportStop(id: "s\(i)", name: CheinCopy(zh: "站\(i)", en: "Stop \(i)"), point: point)
}

private let a = JourneyReportPoint(31.2290, 121.4995)
private let b = JourneyReportPoint(31.2421, 121.4879)
private let c = JourneyReportPoint(31.2357, 121.4917)

@Test func runReportPrefersTheSavedTrack() {
    let route = JourneyReportRoute(stops: [stop(0, a), stop(1, c)], track: [a, b, c])
    let path = JourneyReportPath.build(route, walkingLegs: [[a, c]])
    #expect(path?.source == .track)
    #expect(path?.drawsLine == true)
    #expect(path?.stopDistances.first == 0)
    #expect((path?.stopDistances.last ?? 0) > (path?.length ?? 0) - 1)
}

@Test func runReportFallsBackToWalkingThenStops() {
    let route = JourneyReportRoute(stops: [stop(0, a), stop(1, b), stop(2, c)])
    let walking = JourneyReportPath.build(route, walkingLegs: [[a, b], [b, c]])
    #expect(walking?.source == .walking)
    #expect(walking?.points.count == 3)
    let failed = JourneyReportPath.build(route, walkingLegs: nil)
    #expect(failed?.source == .stopsOnly)
    #expect(failed?.drawsLine == false)
}

@Test func runReportWithoutCoordinatesHasNoMap() {
    let route = JourneyReportRoute(stops: [stop(0, nil), stop(1, nil)])
    #expect(route.hasMap == false)
    #expect(JourneyReportPath.build(route) == nil)
}

@Test func runReportStopWithoutCoordinateStaysOnThePreviousStop() {
    let route = JourneyReportRoute(stops: [stop(0, a), stop(1, nil), stop(2, c)], track: [a, b, c])
    let path = JourneyReportPath.build(route)!
    #expect(path.stopDistances[1] == path.stopDistances[0])
    #expect(path.distance(atStop: 2) == path.stopDistances[2])
    #expect(path.distance(atStop: 99) == path.stopDistances[2])
}

@Test func runReportTimesComeFromTheMemoryTimeline() {
    let route = JourneyReportRoute(stops: [stop(0, a), stop(1, b)])
        .timed(by: [(place: "站1", time: "14:26"), (place: "别处", time: "15:00")])
    #expect(route.stops[0].time == nil)
    #expect(route.stops[1].time == "14:26")
    #expect(JourneyReportScrubberCopy.stopLine(0, time: nil, lang: .zh) == "第 1 站")
    #expect(JourneyReportScrubberCopy.spoken(1, stop: route.stops[1], lang: .zh) == "第 2 站，站1，14:26")
}

/// The ruler never mixes times and numbers (20:40, 5, 6): one stop without a time → numbers for all.
@Test func runReportRulerLabelsAreAllTimesOrAllNumbers() {
    var timed = [stop(0, a), stop(1, b), stop(2, c)]
    timed[0].time = "20:40"; timed[1].time = "20:52"; timed[2].time = "21:05"
    #expect(JourneyReportScrubberCopy.rulerLabels(timed) == ["20:40", "20:52", "21:05"])
    var mixed = timed
    mixed[2].time = nil
    #expect(JourneyReportScrubberCopy.rulerLabels(mixed) == ["1", "2", "3"])
    #expect(JourneyReportScrubberCopy.rulerLabels([stop(0, a)]) == ["1"])
    #expect(JourneyReportScrubberCopy.rulerLabels([]).isEmpty)
}

@MainActor @Test func runReportRulerSettlesOnAStop() {
    let ruler = JourneyReportRulerModel()
    ruler.configure(count: 8)
    #expect(ruler.position == 7)
    ruler.dragChanged(translation: 66 * 2.4, spacing: 66)
    #expect(abs(ruler.position - 4.6) < 0.0001)
    ruler.dragEnded(velocity: 0, spacing: 66, reduceMotion: true)
    #expect(ruler.position == 5)
    ruler.dragChanged(translation: -66 * 3, spacing: 66) // one stop past the end: rubber band at 35 %
    #expect(abs(ruler.position - 7.35) < 0.0001)
    ruler.dragEnded(velocity: 0, spacing: 66, reduceMotion: true)
    #expect(ruler.position == 7)
    ruler.step(-1, reduceMotion: true)
    #expect(ruler.stop == 6)
}

@MainActor @Test func runReportRulerRecoversFromACancelledDrag() {
    let ruler = JourneyReportRulerModel()
    ruler.configure(count: 8)
    ruler.dragChanged(translation: 66 * 1.4, spacing: 66) // 5.6
    ruler.dragCancelled(reduceMotion: true)                // no onEnded: settle on the nearest stop
    #expect(ruler.position == 6)
    ruler.dragEnded(velocity: 900, spacing: 66, reduceMotion: true) // stale end after a cancel: ignored
    #expect(ruler.position == 6)
    ruler.dragChanged(translation: 66, spacing: 66)        // a new drag starts from where it is, no jump
    #expect(abs(ruler.position - 5) < 0.0001)
}

@Test func runReportWalkedLineEndsAtTheMarker() {
    let path = JourneyReportPath(source: .track, points: [a, b, c], stopPoints: [a, c])
    let half = path.cumulative[1]
    #expect(path.walked(to: 0).count == 2)
    #expect(path.walked(to: half + 1).count == 3)
    #expect(abs((path.point(at: path.length)?.latitude ?? 0) - c.latitude) < 1e-9)
    #expect(path.coordinates.count == 3)
}

