import Foundation
import Testing
import CheinRoute
@testable import L05Journey

// PICTURES-27D point 5: journey-report@live drew no route line and no stop photo. The live sample sent no saved
// track (walking directions need the network, which the picture host lacks) and only https photos pass the mapping.

#if DEBUG
@MainActor @Test func liveReportSampleDrawsARouteLineAndOneStopPhoto() async throws {
    CheinData.reset()
    defer { CheinData.reset() }
    #expect(L05LiveSample.start(pageID: "journey-report", state: "live") == "normal")
    let data = try #require(CheinData.resolve(JourneyReportData.self))
    let ask = JourneyReportAsk(activityID: L05LiveSample.reportParams["activityId"], runID: L05LiveSample.reportParams["runId"])
    guard case .loaded(let report) = await data.journeyReport(ask) else { Issue.record("no report"); return }
    guard case .loaded(let play) = await data.journeyReportPlay(ask, runID: ask.runID) else { Issue.record("no play"); return }
    let route = try #require(JourneyReportLiveMapping.route(report: report, play: play, memory: nil))
    // At least three stops with coordinates, and a line without walking directions.
    #expect(route.stops.filter { $0.point != nil }.count >= 3)
    let path = try #require(JourneyReportRoute.build(route))
    #expect(path.source == .track)
    #expect(path.drawsLine)
    // One stop carries a bundled picture.
    let photos = route.stops.compactMap(\.photo)
    #expect(photos == ["shanghai-slice.jpg"])
}
#endif

// The sample marker is DEBUG only; in every build an https photo passes and anything else is dropped.
@Test func stopPhotoMappingKeepsHttpsOnlyForServerValues() {
    #expect(JourneyReportLiveMapping.photo("https://img.example/a.jpg") == "https://img.example/a.jpg")
    #expect(JourneyReportLiveMapping.photo("http://img.example/b.jpg") == nil)
    #expect(JourneyReportLiveMapping.photo("shanghai-slice.jpg") == nil)
    #expect(JourneyReportLiveMapping.photo(nil) == nil)
}
