import Foundation
import L18Publish
import XCTest
@testable import Questify

/// publish-topic content → `ProjectEditDraft` (`L18TopicEditWire`): coordinates as MapKit gave them, template ids,
/// every story block in order with node blocks on their node, 序章 / 结局 flags, and the 集合地点. Memory-only; no server.
@MainActor final class L18TopicEditWireTests: XCTestCase {
    private static let lat = 37.81993045012345
    private static let lng = -122.47825889987654

    private func stop(_ id: String, _ name: String, picked: Bool = true, template: Int? = nil) -> L18TopicStop {
        L18TopicStop(name: name, address: name + " 1", about: "", minutes: 30, id: id,
                     latitude: picked ? Self.lat : nil, longitude: picked ? Self.lng : nil,
                     countryCode: picked ? "US" : nil, templateID: template)
    }

    func testStopsBecomeNodesWithExactCoordinatesAndTemplate() throws {
        let row = L18TopicChapter(title: "Chapter 1", story: "Fog.", stops: [stop("n1", "Bridge", template: 812), stop("n2", "Typed", picked: false)],
                                  blocks: [L18TopicStoryBlock(kind: .text, content: "Fog.")])
        let chapter = try XCTUnwrap(L18TopicEditWire.chapter(row, product: .city))
        XCTAssertEqual(chapter.nodes.count, 2)
        XCTAssertEqual(chapter.nodes[0].latitude, String(Self.lat))
        XCTAssertEqual(chapter.nodes[0].longitude, String(Self.lng))
        XCTAssertEqual(Double(chapter.nodes[0].latitude), Self.lat)
        XCTAssertTrue(chapter.nodes[0].hasUsableCoordinates)
        XCTAssertEqual(chapter.nodes[0].templateID, 812)
        XCTAssertEqual(chapter.nodes[1].latitude, "")
        XCTAssertEqual(chapter.nodes[1].longitude, "")
        XCTAssertNil(chapter.nodes[1].templateID)
        XCTAssertFalse(chapter.nodes[1].hasUsableCoordinates)
    }

    func testEveryBlockKindInOrderWithNodeBlocksOnTheirNode() throws {
        let blocks = [
            L18TopicStoryBlock(kind: .text, content: "Fog rolls in."),
            L18TopicStoryBlock(kind: .node, stopID: "n1"),
            L18TopicStoryBlock(kind: .image, url: "https://img.example/1.jpg"),
            L18TopicStoryBlock(kind: .audio, url: "https://img.example/1.m4a"),
            L18TopicStoryBlock(kind: .branch, content: "Which way?", options: [.init(text: "Stay"), .init(text: "Leave", to: "end"), .init(text: "Jump", to: "chapter:2")]),
            L18TopicStoryBlock(kind: .line, content: "Over here.", url: "https://img.example/hi.m4a", speaker: "Guide"),
            L18TopicStoryBlock(kind: .divider)
        ]
        let row = L18TopicChapter(title: "Chapter 1", story: "Fog rolls in.", stops: [stop("n1", "Bridge")], blocks: blocks)
        let chapter = try XCTUnwrap(L18TopicEditWire.chapter(row, product: .city))
        let sent = try XCTUnwrap(chapter.blocks)
        XCTAssertEqual(sent.map(\.kind), [.text, .node, .image, .audio, .branch, .line, .divider])
        XCTAssertEqual(sent[0].content, "Fog rolls in.")
        XCTAssertEqual(sent[1].nodeID, chapter.nodes[0].id)
        XCTAssertNil(sent[1].sourceFields?["locationRequired"])
        XCTAssertEqual(sent[2].url, "https://img.example/1.jpg")
        XCTAssertEqual(sent[3].url, "https://img.example/1.m4a")
        XCTAssertEqual(sent[4].content, "Which way?")
        XCTAssertEqual(sent[4].sourceFields?["options"], .array([
            .object(["text": .string("Stay"), "to": .string("continue")]),
            .object(["text": .string("Leave"), "to": .string("end")]),
            .object(["text": .string("Jump"), "to": .string("chapter:2")])
        ]))
        XCTAssertEqual(sent[5].fieldText("speaker"), "Guide")
        XCTAssertEqual(sent[5].fieldText("audioUrl"), "https://img.example/hi.m4a")
        XCTAssertEqual(chapter.story, "Fog rolls in.")

        // The editor's own materializer accepts every row (no block skipped, shapes valid).
        let rows = try ProjectEditStoryContract.materializedBlocks(chapter, ordered: chapter.nodes)
        XCTAssertEqual(rows.count, 7)
        for raw in rows {
            let row = try XCTUnwrap(raw.object)
            let kind = try XCTUnwrap(row["type"]?.text.flatMap(ProjectEditBlock.Kind.init(rawValue:)))
            XCTAssertNoThrow(try ProjectEditRichStoryContract.validateShape(row, kind: kind))
        }
    }

    func testANodeBlockForAMissingStopIsRefusedNotDropped() {
        let row = L18TopicChapter(title: "Chapter 1", story: "", stops: [stop("n1", "Bridge")],
                                  blocks: [L18TopicStoryBlock(kind: .node, stopID: "gone")])
        XCTAssertNil(L18TopicEditWire.chapter(row, product: .city))
    }

    func testFreeExploreSendsNoBlocks() throws {
        let row = L18TopicChapter(title: "Chapter 1", story: "One.\nTwo.", stops: [stop("n1", "Bridge")],
                                  blocks: [L18TopicStoryBlock(kind: .text, content: "One.")])
        let chapter = try XCTUnwrap(L18TopicEditWire.chapter(row, product: .freeExplore))
        XCTAssertNil(chapter.blocks)
        XCTAssertEqual(chapter.description, "One.\nTwo.")
    }

    func testOpeningAndEndingFlags() throws {
        let prologue = L18TopicChapter(title: "序章", story: "It begins.", stops: [stop("n1", "Letter", picked: false, template: 9)],
                                       blocks: [L18TopicStoryBlock(kind: .text, content: "It begins."),
                                                L18TopicStoryBlock(kind: .node, stopID: "n1", locationRequired: false)],
                                       opening: true)
        let opening = try XCTUnwrap(L18TopicEditWire.chapter(prologue, product: .city))
        XCTAssertEqual(opening.preserved["opening"], .bool(true))
        XCTAssertEqual(opening.blocks?[1].sourceFields?["locationRequired"], .bool(false))
        XCTAssertTrue(ProjectEditChapterAuthoring.isBookend(opening))

        let end = L18TopicChapter(title: "结局", story: "Done.", stops: [], reward: "Medal",
                                  blocks: [L18TopicStoryBlock(kind: .text, content: "Done.")], ending: true)
        let ending = try XCTUnwrap(L18TopicEditWire.chapter(end, product: .city))
        XCTAssertEqual(ending.preserved["ending"], .object(["fallback": .bool(true)]))
        XCTAssertNil(ending.preserved["rewardText"])

        let free = try XCTUnwrap(L18TopicEditWire.chapter(end, product: .freeExplore))
        XCTAssertNil(free.preserved["ending"])
    }

    func testMeetingPointOnCityTicketsOnly() throws {
        let row = L18TopicTicket(name: "标准票", price: "39", stock: "50", saleStart: "", saleEnd: "", note: "", meetingPoint: "Ferry Building")
        let city = L18TopicEditWire.ticket(row, product: .city)
        XCTAssertEqual(city.meetingPoint, "Ferry Building")
        XCTAssertEqual(ProjectTicketMeetingPoint(ticket: city).name, "Ferry Building")
        XCTAssertNoThrow(try ProjectTicketMeetingPoint.wireFields(city))
        XCTAssertEqual(city.gatherLat, "")
        XCTAssertEqual(city.gatherLng, "")
        XCTAssertEqual(L18TopicEditWire.ticket(row, product: .freeExplore).meetingPoint, "")
        var empty = row
        empty.meetingPoint = " "
        XCTAssertEqual(L18TopicEditWire.ticket(empty, product: .city).meetingPoint, "")
    }

    func testValidationFindsNoCoordinateReferenceOrMeetingIssue() throws {
        var draft = ProjectEditDraft(product: .city)
        let row = L18TopicChapter(title: "Chapter 1", story: "Fog.", stops: [stop("n1", "Bridge", template: 812)],
                                  blocks: [L18TopicStoryBlock(kind: .text, content: "Fog."), L18TopicStoryBlock(kind: .node, stopID: "n1")])
        draft.chapters = [try XCTUnwrap(L18TopicEditWire.chapter(row, product: .city))]
        draft.tickets = [L18TopicEditWire.ticket(L18TopicTicket(name: "标准票", price: "39", stock: "50", saleStart: "", saleEnd: "", note: "",
                                                               meetingPoint: "Bridge"), product: .city)]
        let ids = ProjectEditValidation.issues(draft).map(\.id)
        XCTAssertFalse(ids.contains { $0.hasPrefix("coordinate") })
        XCTAssertFalse(ids.contains { $0.hasPrefix("reference") || $0.hasPrefix("nodeIDs") })
        XCTAssertFalse(ids.contains { $0.hasPrefix("meeting") })
        XCTAssertFalse(ids.contains { $0.hasPrefix("story") })
    }

    func testPassRouteSendsNoTicketsAndThePassFields() {
        var wire = ProjectEditDraft(product: .city)
        wire.startDate = "2026-12-22 00:00"
        wire.endDate = "2027-12-22 23:59"
        wire.recruitDeadline = "2027-01-01"
        wire.tickets = [L18TopicEditWire.ticket(L18TopicTicket(name: "标准票", price: "39", stock: "50", saleStart: "", saleEnd: "", note: "",
                                                              meetingPoint: "Pier"), product: .city)]
        L18TopicEditWire.applyPass(to: &wire)
        XCTAssertTrue(wire.tickets.isEmpty)
        XCTAssertEqual(wire.recruitDeadline, "")
        XCTAssertEqual(wire.preserved["selfPlay"], .number(1))
        XCTAssertEqual(wire.preserved["selfPlayPrice"], .number(Decimal(L18TopicEditWire.passSelfPlayPrice)))
        XCTAssertEqual(L18TopicEditWire.passSelfPlayPrice, 29)
        XCTAssertNil(wire.preserved["selfPlayQuota"])
        XCTAssertEqual(wire.preserved["saleEndAt"], .string("2027-12-22 23:59:00"))
        XCTAssertTrue(ProjectEditContract.topicCarryOver.contains("saleEndAt"))
    }
}
