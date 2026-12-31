import Foundation
import SRCore
import SRSamples
import SRStory
import XCTest

/// Same synthetic inputs as checks/a6-bag.cjs, run against the original mini-program modules.
final class ToolsBagParityTests: XCTestCase {
    private func line(_ chapter: String, _ speaker: String = "a") throws -> StoryBagLine {
        try XCTUnwrap(StoryBagLine(key: "k", chapterId: chapter, chapterName: chapter, speaker: speaker,
                                  content: " X ", precedingLine: " P ", replies: ["A", "A", "B", "C", "D"]))
    }

    func testDeliveryAndReadAreDifferentEvents() throws {
        let one = try line("1"), two = try line("2"), three = try line("3", "b")
        var journal = StoryBagJournal()
        journal.receive(one, readOnly: true, carol: false)
        journal.receive(two, readOnly: false, carol: true)
        XCTAssertFalse(journal.met("a"))
        for entry in [one, one, two, three] { journal.receive(entry, readOnly: false, carol: false) }
        XCTAssertEqual(journal.conversations.count, 3)
        XCTAssertEqual(journal.chapters("a").map(\.name), ["1", "2"])
        XCTAssertEqual(journal.chapters("a").first?.items.first?.precedingLine, "P")
        XCTAssertEqual(journal.badge, 0)
        journal.land(two.id)
        XCTAssertEqual(journal.active, one)
        journal.land(one.id)
        XCTAssertEqual(journal.badge, 1)
        XCTAssertEqual(journal.active, two)
        XCTAssertEqual(journal.unread("a"), 2)
        journal.readLog("a")
        XCTAssertEqual(journal.active, three)
        XCTAssertEqual(journal.unread("b"), 1)
        XCTAssertEqual(journal.badge, 0)
        let restored = try JSONDecoder().decode(StoryBagJournal.self, from: JSONEncoder().encode(journal))
        XCTAssertNil(restored.active)
        XCTAssertEqual(restored.badge, 1)
    }

    func testOnlyFirstOutstandingLineAndOneAuthoredReply() throws {
        var journal = StoryBagJournal()
        let one = try line("1"), two = try line("2")
        for entry in [one, two] { journal.receive(entry, readOnly: false, carol: false) }
        XCTAssertEqual(journal.nextReply("a")?.replies, ["A", "B", "C"])
        XCTAssertFalse(journal.reply(to: one.id, text: "A"))
        journal.readLog("a")
        XCTAssertFalse(journal.reply(to: two.id, text: "A"))
        XCTAssertFalse(journal.reply(to: one.id, text: "D"))
        XCTAssertTrue(journal.reply(to: one.id, text: "B"))
        XCTAssertFalse(journal.reply(to: one.id, text: "A"))
        XCTAssertEqual(journal.conversations.compactMap(\.playerReply), ["B"])
        XCTAssertEqual(journal.nextReply("a")?.id, two.id)
        XCTAssertEqual(journal.conversations.count, 2)
    }

    func testUnmetRedactionAndBackground() throws {
        let person = StoryToolsPerson(id: "a", name: "A", clues: [.init(text: "x"), .init(text: "x"),
            .init(text: "y", chapterId: "1"), .init(text: "z", chapterId: "3")])
        var journal = StoryBagJournal()
        XCTAssertEqual(person.background(in: journal, reached: ["3"]), [])
        journal.receive(try line("1"), readOnly: false, carol: false)
        XCTAssertEqual(person.background(in: journal, reached: []), ["x", "y"])
        XCTAssertEqual(person.background(in: journal, reached: ["3"]), ["x", "y", "z"])
        var read = StoryToolsRead(scope: "u", topic: "最后一件失物", stops: [], people: [person])
        XCTAssertTrue(read.offers(.bag))
        let previous = read.journalScope
        read.sessionID = "r"
        XCTAssertNotEqual(read.journalScope, previous)
        let other = read.journalScope
        read.scope = "v"
        XCTAssertNotEqual(read.journalScope, other)
        read.isCarol = true
        XCTAssertTrue(read.roster.isEmpty)
        XCTAssertFalse(read.offers(.cast))
    }

    func testFirstRollAndServerRedaction() throws {
        let config = #"{"enabled":true,"cast":[{"id":"a","name":"A","identity":"R","avatarUrl":"media-asset:7","lockedCount":1,"clues":[{"text":"Z","chapterId":3}]}]}"#
        let people = StoryToolsPerson.roster(from: .string(config), resolve: { URL(string: $0) })
        let person = try XCTUnwrap(people.first)
        XCTAssertNil(person.avatarURL)
        XCTAssertEqual(person.role, "R")
        var early = StoryBagJournal(), restored = StoryBagJournal()
        early.receive(try line("1"), readOnly: false, carol: false)
        restored.adoptBeforeRoll(early)
        restored.readLog("a")
        restored.adoptBeforeRoll(early)
        XCTAssertEqual(restored.unread("a"), 0)
        XCTAssertEqual(restored.conversations.count, 1)
        XCTAssertEqual(person.background(in: restored, reached: []), ["Z"])
    }

    func testWireTypesAndReview() throws {
        let block: JSONValue = .object(["type": .string("line"), "speaker": .string("a"), "key": .string("k"),
            "content": .string("X"), "replies": .array([.string("A"), .null, .string("B"), .string("C")])])
        func decode(_ readOnly: Bool, _ carol: Bool) -> StoryBagBlock? {
            StoryBagBlock(block: block, chapterId: "1", chapterName: "1", precedingLine: "P",
                          readOnly: readOnly, carol: carol, resolve: { _ in nil }, substitute: { $0 })
        }
        XCTAssertNil(decode(true, false))
        XCTAssertNil(decode(false, true))
        guard case .line(let line) = decode(false, false) else { return XCTFail() }
        XCTAssertEqual(line.replies, ["A", "B"])
    }

    func testGridIsExplicitAndAlbumKeepsOriginalIndices() throws {
        func album(_ type: String, _ layout: JSONValue, _ paths: [String]) -> StoryAlbum? {
            let images: [JSONValue] = paths.map { .object(["url": .string($0), "line": .string("L")]) }
            return StoryAlbum(block: .object(["type": .string(type), "layout": layout, "images": .array(images)]),
                              resolve: { URL(string: $0) }, substitute: { $0 + "!" })
        }
        let paths = [" "] + (0..<11).map { "p\($0)" }
        XCTAssertNil(album("gallery", .string("9"), paths))
        XCTAssertNil(album("gallery", .number(9), []))
        let grid = try XCTUnwrap(album("gallery", .number(9), paths))
        XCTAssertEqual(grid.images.map(\.url.absoluteString), (0..<9).map { "p\($0)" })
        XCTAssertEqual(grid.slots.compactMap(grid.page), Array(0..<9))
        let strip = try XCTUnwrap(album("dream", .null, ["p", "q", "p"]))
        XCTAssertEqual(strip.slots.compactMap(strip.page), [0, 1, 2, 0])
        XCTAssertEqual(strip.images.last?.line, "L!")
        XCTAssertNil(strip.page(for: -1))
        XCTAssertNil(strip.page(for: 4))
    }

    func testBagTasksAndFreeGifts() throws {
        var run = Samples.run("背包里有东西")
        run.road = .init(now: 3, over: false, chapterId: "a")
        run.side = nil
        run.answers = [.init(stop: 1, nodeId: "1", kind: "photo", payload: .object(["imageUrl": .string("https://example.test/p")]))]
        run.items = ["mid", "end", "ask"].map { origin in
            var item = RunItem(stop: 1, id: origin, in: .bag, name: "X", stat: nil, d: 0)
            item.from = origin
            return item
        }
        let stops = (1...4).map { StoryToolsStop(id: $0, name: "X", chapterID: $0 == 4 ? "b" : "a") }
        let read = StoryToolsRead(scope: "u", topic: "最后一件失物", stops: stops, run: run)
        let bag = StoryBagView(read)
        XCTAssertEqual(bag.displayedTasks.map(\.id), [3, 2, 1])
        XCTAssertEqual(bag.scraps.compactMap(\.photo).count, 1)
        XCTAssertEqual(bag.used, 1)
        XCTAssertEqual(bag.capacity, 6)
        guard case .thing(let gift) = bag.slots[0] else { return XCTFail() }
        XCTAssertFalse(gift.canDrop)
        XCTAssertNil(StoryToolsAct.drop(gift.source).run)
    }

    func testExactItemSource() throws {
        var run = Samples.run("背包里有东西")
        run.items = ["ask", "mid", "part"].map { from in
            var item = RunItem(stop: 1, id: from, in: .wait, name: "最后一件失物", stat: nil, d: 0)
            item.from = from
            return item
        }
        let read = StoryToolsRead(scope: "u", topic: "最后一件失物", stops: [], run: run)
        for (item, raw) in zip(StoryBagView(read).waiting, run.items) {
            let take = try XCTUnwrap(StoryToolsAct.take(item.source).run)
            XCTAssertTrue(RunRules.allows(take, in: run))
            XCTAssertEqual(RunRequest.send(take, .init(topicId: "1")).form["from"], raw.from)
            if raw.from != "ask" { XCTAssertNil(StoryToolsAct.drop(item.source).run) }
        }
        run.items.removeFirst()
        XCTAssertFalse(RunRules.allows(.item(stop: 1, .take, asked: true), in: run))
    }

    func testPickupAfterReadAndAfterReceipt() {
        var run = Samples.run("背包里有东西")
        run.sessionId = "a"
        run.items = [RunItem(stop: 1, id: "1", in: .wait, name: "最后一件失物", stat: nil, d: 0)]
        var read = StoryToolsRead(scope: "u", topic: "最后一件失物", stops: [], run: run)
        var gains = StoryItemGains()
        let marker: Set<String> = ["1"]
        gains.takeConfirmed(read, marked: marker, visible: marker)
        XCTAssertNil(gains.showing)
        read.run?.items[0].in = .bag
        gains.takeConfirmed(read, marked: marker)
        XCTAssertEqual(gains.showing?.name, "最后一件失物")
        gains.next()
        gains.takeConfirmed(read, marked: marker, visible: marker)
        XCTAssertNil(gains.showing)
        var restored = StoryItemGains()
        restored.takeConfirmed(read, marked: marker, visible: marker, restored: gains.picked)
        XCTAssertNil(restored.showing)
        read.run?.sessionId = "b"
        gains.takeConfirmed(read, marked: marker)
        XCTAssertNil(gains.showing)
        gains.takeConfirmed(read, marked: marker, visible: marker)
        XCTAssertNotNil(gains.showing)
        read.run?.items = []
        gains.takeConfirmed(read, marked: marker)
        XCTAssertNil(gains.showing)
        for key in ["mid", "end"] {
            var reserved = StoryItemGains()
            read.run = run
            read.run?.items[0].in = .bag
            read.run?.items[0].from = key
            reserved.takeConfirmed(read, marked: marker, visible: marker)
            XCTAssertNil(reserved.showing)
        }
    }

    func testRoadPickupIsLocalAndSessionScoped() throws {
        let item = try XCTUnwrap(StoryRoadPickup.Item(id: " 1 ", name: "最后一件失物"))
        var road = StoryRoadPickup()
        road.dig(item, excluding: ["1"])
        XCTAssertNil(road.carrying)
        road.dig(item, excluding: [])
        XCTAssertNil(road.tap("2", source: item, excluding: []))
        XCTAssertNil(road.tap("1", source: item, excluding: ["1"]))
        XCTAssertTrue(road.finds.isEmpty)
        road.dig(item, excluding: [])
        XCTAssertEqual(road.tap("1", source: item, excluding: []), item)
        road.dig(item, excluding: [])
        XCTAssertNil(road.carrying)
        XCTAssertEqual(road.finds, [item])
        XCTAssertFalse(StoryItemGains.readPast(offset: 4, height: 844, rowBottom: 364, atEnd: false))
        XCTAssertTrue(StoryItemGains.readPast(offset: 5, height: 844, rowBottom: 365, atEnd: false))
        XCTAssertFalse(StoryItemGains.readPast(offset: 5, height: 844, rowBottom: 366, atEnd: false))
        XCTAssertTrue(StoryItemGains.readPast(offset: 0, height: 844, rowBottom: 700, atEnd: true))
    }

    func testTakePartRequiresCurrentLegAndServerReceipt() throws {
        var run = Samples.run("背包里有东西")
        run.road = .init(now: 1, over: false, nodeId: "1")
        run.phase = .play
        run.deeds = []
        run.leg = .at(try JSONDecoder().decode(RunLeg.self, from: Data(#"{"stop":1,"part":"key"}"#.utf8)))
        let act = RunAct.takePart(stop: 1, part: "key")
        XCTAssertTrue(RunRules.allows(act, in: run))
        XCTAssertFalse(RunRules.allows(.takePart(stop: 2, part: "key"), in: run))
        XCTAssertFalse(RunRules.allows(.takePart(stop: 1, part: "coin"), in: run))
        run.deeds = [1]
        XCTAssertFalse(RunRules.allows(act, in: run))
        run.deeds = []
        var item = RunItem(stop: 1, id: "key", in: .bag, name: "最后一件失物", stat: nil, d: 0)
        item.from = "part"
        run.items = [item]
        XCTAssertFalse(RunRules.allows(act, in: run))
    }

    func testWalkingVoice() throws {
        let url = try XCTUnwrap(URL(string: "https://example.test/v"))
        let clip = StoryWalkingVoice(occurrence: "1", text: "X", speaker: "X", castId: "a", approvedURL: url)
        XCTAssertEqual(clip.duration, 4)
        XCTAssertEqual(StoryWalkingVoice(occurrence: "2", text: String(repeating: "X", count: 100)).duration, 15)
        XCTAssertEqual(clip.name(in: [.init(id: "a", name: "A")]), "A")
        XCTAssertEqual(clip.name(in: []), "X")
        XCTAssertNil(clip.playback(audioOn: false, foreground: true))
        XCTAssertNil(clip.playback(audioOn: true, foreground: false))
        XCTAssertEqual(clip.playback(audioOn: true, foreground: true), url)
    }
}
