import XCTest
@testable import QuestifyCore

/// G3 content-render: Core decoding of city-route content fields that the MP renders.
final class PlayContentRenderParityTests: XCTestCase {
    private func document(_ extra: String = "", node: String = #"{"nodeId":1}"#, chapters: String = "[]") throws -> PlayExperienceDocument {
        let raw = #"{"topicId":10,"playable":true,"nodes":[\#(node)],"chapters":\#(chapters)\#(extra)}"#
        return try JSONDecoder().decode(PlayExperienceDocument.self, from: Data(raw.utf8))
    }

    // Item 8: server key is `look` (string of look_json); `look_json` stays a fallback.
    func testLookIsReadFromServerLookKey() throws {
        let doc = try document(#","look":"{\"style\":\"paper\",\"palette\":\"RED\"}""#)
        XCTAssertEqual(doc.base.themeFacts.look?.style, "PAPER")
        let legacy = try document(#","look_json":{"style":"CYBER"}"#)
        XCTAssertEqual(legacy.base.themeFacts.look?.style, "CYBER")
        let both = try document(#","look":null,"look_json":{"style":"STARDUST"}"#)
        XCTAssertEqual(both.base.themeFacts.look?.style, "STARDUST")
        XCTAssertNil(try document().base.themeFacts.look)
    }

    // Item 7: MP story-font.js handPara / handParas.
    func testHandwritingMarkerIsStrippedAndNeverShown() {
        XCTAssertEqual(StoryHandwriting.paragraph("[手写] 亲爱的你"), .init(text: "亲爱的你", handwriting: true))
        XCTAssertEqual(StoryHandwriting.paragraph("[手写]\u{3000}电报"), .init(text: "电报", handwriting: true))
        XCTAssertEqual(StoryHandwriting.paragraph("普通段落"), .init(text: "普通段落", handwriting: false))
        XCTAssertNil(StoryHandwriting.paragraph("[手写]  "))
        let paras = StoryHandwriting.paragraphs("第一段\n\n[手写]便条\n[手写]\n尾声")
        XCTAssertEqual(paras.map(\.text), ["第一段", "便条", "尾声"])
        XCTAssertEqual(paras.map(\.handwriting), [false, true, false])
        XCTAssertFalse(paras.contains { $0.text.contains("[手写]") })
    }

    // Item 3: utils/walking-sync.js parseCorridorBeats defaults and root-then-chapters[0] source.
    func testCorridorBeatsDecodeWithMPDefaults() throws {
        let beats = #"[{"id":"b1","lat":"31.2","lng":121.4,"subtitle":"左手边是老邮局","fallbackText":"这里是老邮局","speaker":"向导"},{"triggerType":"progress","progressMin":0.8,"voice":"media-asset:9"},{"triggerType":"dwell","text":""},{"triggerType":"x","line":"走"}]"#
        let doc = try document(",\"corridorBeats\":\(beats)")
        XCTAssertEqual(doc.corridorBeats.count, 3)
        let first = doc.corridorBeats[0]
        XCTAssertEqual(first.id, "b1"); XCTAssertEqual(first.trigger, .landmark)
        XCTAssertEqual(first.text, "左手边是老邮局"); XCTAssertEqual(first.fallbackText, "这里是老邮局")
        XCTAssertEqual(first.lat, 31.2); XCTAssertEqual(first.lng, 121.4)
        XCTAssertEqual(first.radiusM, 35); XCTAssertEqual(first.bearingTolerance, 55); XCTAssertEqual(first.dwellSec, 45)
        XCTAssertEqual(first.progressMin, 0.5); XCTAssertEqual(first.speaker, "向导")
        XCTAssertEqual(doc.corridorBeats[1].trigger, .progress); XCTAssertEqual(doc.corridorBeats[1].progressMin, 0.8)
        XCTAssertEqual(doc.corridorBeats[1].audioURL, "media-asset:9"); XCTAssertEqual(doc.corridorBeats[1].id, "beat_1")
        XCTAssertEqual(doc.corridorBeats[2].trigger, .landmark); XCTAssertEqual(doc.corridorBeats[2].id, "beat_3")

        let fromChapter = try document(chapters: #"[{"chapterId":7,"corridorBeats":"[{\"text\":\"转角\"}]"}]"#)
        XCTAssertEqual(fromChapter.corridorBeats.map(\.text), ["转角"])
        XCTAssertEqual(try document().corridorBeats, [])
    }

    // Items 4 / 6: station extras that were dropped.
    func testStationCooldownAndRemoteFallbackImageDecode() throws {
        let doc = try document(node: #"{"nodeId":1,"mistakeCooldownSec":"5","remoteFallbackImage":" https://img.example.test/ref.jpg "}"#)
        XCTAssertEqual(doc.extras[1]?.mistakeCooldownSec, 5)
        XCTAssertEqual(doc.extras[1]?.remoteFallbackImage, "https://img.example.test/ref.jpg")
        let empty = try document()
        XCTAssertNil(empty.extras[1]?.mistakeCooldownSec); XCTAssertNil(empty.extras[1]?.remoteFallbackImage)
    }

    func testMistakeCooldownMatchesMPRule() {
        XCTAssertEqual(PlayMistakeCooldown.seconds(explicit: 0, difficulty: "hard"), 0)
        XCTAssertEqual(PlayMistakeCooldown.seconds(explicit: 99, difficulty: nil), 30)
        XCTAssertEqual(PlayMistakeCooldown.seconds(explicit: 4.9, difficulty: nil), 4)
        XCTAssertEqual(PlayMistakeCooldown.seconds(explicit: nil, difficulty: "轻松", enabled: true), 3)
        XCTAssertEqual(PlayMistakeCooldown.seconds(explicit: nil, difficulty: "电影级"), 8)
        XCTAssertEqual(PlayMistakeCooldown.seconds(explicit: nil, difficulty: "", enabled: true), 3)
        XCTAssertEqual(PlayMistakeCooldown.seconds(explicit: nil, difficulty: ""), 0)
        XCTAssertEqual(PlayMistakeCooldown.seconds(explicit: nil, difficulty: "hard", enabled: false), 0)
    }

    func testReferenceImageFallsBackToRemoteFallbackImage() throws {
        let seg = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"remoteFallbackImage":"https://img.example.test/r.jpg"}"#.utf8))
        XCTAssertEqual(PlayKitReferenceImage.source(in: seg), "https://img.example.test/r.jpg")
        let both = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"referenceImage":"a","remoteFallbackImage":"b"}"#.utf8))
        XCTAssertEqual(PlayKitReferenceImage.source(in: both), "a")
    }
}
