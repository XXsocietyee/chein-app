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
    // G8 map_hud: utils/walking-sync.js update(): one beat per fix, each once; LANDMARK / PROGRESS / DWELL; direction wording.
    func testWalkingSyncFiresEachBeatOnceWithMPRules() {
        func beat(_ id: String, _ trigger: PlayCorridorBeat.Trigger, text: String = "", fallback: String = "", lat: Double? = nil, lng: Double? = nil,
                  bearing: Double? = nil, dwell: Double = 45, progressMin: Double = 0.5) -> PlayCorridorBeat {
            PlayCorridorBeat(id: id, trigger: trigger, text: text, fallbackText: fallback, audioURL: "", speaker: "向导", bgmCue: "",
                             lat: lat, lng: lng, radiusM: 35, bearing: bearing, bearingTolerance: 55, dwellSec: dwell, progressMin: progressMin)
        }
        var sync = PlayWalkingSync(beats: [
            beat("post", .landmark, text: "左手边是老邮局", lat: 31.2, lng: 121.4, bearing: 0),
            beat("half", .progress, text: "走了一半", progressMin: 0.5),
            beat("rest", .dwell, text: "歇一会儿", dwell: 30),
        ])
        XCTAssertNil(sync.update(latitude: 31.0, longitude: 121.0, progress: 0.2, now: 0))
        XCTAssertEqual(sync.update(latitude: 31.0, longitude: 121.0, progress: 0.5, now: 5)?.text, "走了一半")
        XCTAssertNil(sync.update(latitude: 31.0, longitude: 121.0, progress: 0.9, now: 10), "a beat fires once")
        // Walking north-east (~60°, from the last fix) into a landmark authored facing north: off by more than 55°,
        // no fallback, so the left/right phrase is dropped.
        let hit = sync.update(latitude: 31.2001, longitude: 121.4, progress: 0.9, now: 12)
        XCTAssertEqual(hit?.id, "post"); XCTAssertEqual(hit?.text, "是老邮局"); XCTAssertEqual(hit?.aligned, false)
        XCTAssertEqual(hit?.speaker, "向导")
        XCTAssertNil(sync.update(latitude: 31.2000, longitude: 121.4, progress: 0.9, now: 14), "11 m keeps the dwell anchor")
        XCTAssertEqual(sync.update(latitude: 31.2000, longitude: 121.4, progress: 0.9, now: 50)?.id, "rest")
        XCTAssertEqual(sync.fired, ["post", "half", "rest"])
        var facing = PlayWalkingSync(beats: [beat("post", .landmark, text: "左手边是老邮局", fallback: "这里是老邮局", lat: 31.2, lng: 121.4, bearing: 90)])
        XCTAssertEqual(facing.update(latitude: 31.2, longitude: 121.4, heading: 100, progress: nil, now: 0)?.text, "左手边是老邮局")
        var away = PlayWalkingSync(beats: [beat("post", .landmark, text: "左手边是老邮局", fallback: "这里是老邮局", lat: 31.2, lng: 121.4, bearing: 90)])
        XCTAssertEqual(away.update(latitude: 31.2, longitude: 121.4, heading: 270, progress: nil, now: 0)?.text, "这里是老邮局")
    }
}
