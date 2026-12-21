import XCTest
@testable import Questify

final class StudioFieldAssetsTests: XCTestCase {
    func testApprovedClipNeedsATranscriptAndCannotTurnIntoPublicCluesOnGameChange() throws {
        let ref = "video:12:0:" + String(repeating: "f", count: 64)
        var scene = StudioStory.Scene(game: .field, prompt: "请听", items: "clip", payoff: "收到",
                                      clueA: ref, clueB: "门响了两下")
        XCTAssertNil(scene.issue)
        let story = StudioStory(title: "藏在门后", style: .paper, scenes: [scene])
        XCTAssertEqual(try StudioStory.decodeDocument(story.encodedFile()), story)
        for next in [scene.replacingInteraction(with: .partners), scene.replacingInteraction(with: .field, field: "director")] {
            XCTAssertTrue(next.clueA.isEmpty && next.clueB.isEmpty)
        }
        scene.clueB = " "
        XCTAssertNotNil(scene.issue)
        scene.clueB = String(repeating: "a", count: 4094)
        XCTAssertNotNil(scene.issue)
        scene.clueB = "再听一声"
        scene.clueA = "https://invalid.invalid/other.mp4"
        XCTAssertNotNil(scene.issue)
    }

    func testStudioClipCanonicalKeysRoundTripWithoutNumericAliases() throws {
        let receipt = String(repeating: "0a", count: 32)
        for key in ["audio:1:0:\(receipt)", "video:\(Int64.max):\(Int64.max):\(receipt)"] {
            let clip = try XCTUnwrap(StudioClipReference(key: key))
            XCTAssertEqual(clip.key, key)
            let data = try JSONSerialization.data(withJSONObject: [
                "type": clip.type, "id": clip.id, "version": clip.version, "receipt": receipt
            ])
            XCTAssertEqual(try JSONDecoder().decode(StudioClipReference.self, from: data), clip)
        }
        for prefix in ["audio:0:1", "audio:-1:0", "audio:01:0", "video:1:-1", "video:1:00",
                       "video:+1:0", "video:1:+1", "video:1:", "VIDEO:1:0", "image:1:0",
                       "video:9223372036854775808:1", "audio:1:9223372036854775808"] {
            XCTAssertNil(StudioClipReference(key: "\(prefix):\(receipt)"))
        }
        for value in [receipt.uppercased(), String(receipt.dropFirst()), receipt + "0", receipt + ":",
                      String(repeating: "g", count: 64)] {
            XCTAssertNil(StudioClipReference(key: "video:1:0:\(value)"))
        }
    }

    func testStudioClipWireRejectsInvalidOrUnrequestedValues() throws {
        let row: [String: Any] = ["type": "AUDIO", "id": 12, "version": 0, "receipt": String(repeating: "f", count: 64)]
        let invalid: [(String, Any)] = [("type", "audio"), ("id", 0), ("id", true), ("id", "12"),
                                         ("version", -1), ("version", 1.5), ("receipt", NSNull()),
                                         ("receipt", String(repeating: "A", count: 64)), ("url", "external")]
        for (field, value) in invalid {
            var changed = row
            changed[field] = value
            let data = try JSONSerialization.data(withJSONObject: changed)
            XCTAssertThrowsError(try JSONDecoder().decode(StudioClipReference.self, from: data))
        }
    }

    private func theme(_ records: [StudioFieldAsset.Metadata]) throws -> Data {
        try JSONEncoder().encode(["fieldAssets": records])
    }

    func testCatalogContainsOnlyRequestedAssetsInCanonicalOrder() throws {
        let dial = StudioFieldAsset.dial.metadata
        let tape = StudioFieldAsset.tape.metadata
        let fields: Set<String> = ["tape", "beacon", "dial"]
        XCTAssertEqual(StudioFieldAsset.catalog(for: fields), [dial, tape])
        XCTAssertEqual(dial.size, 1983)
        XCTAssertEqual(dial.language, "zh-Hans")
        XCTAssertEqual(dial.durationMs, 0)
        XCTAssertEqual(tape.size, 15543)
        XCTAssertEqual(tape.language, "zxx")
        XCTAssertEqual(tape.durationMs, 5000)
        XCTAssertTrue(StudioFieldAsset.validate([dial, tape], fields: fields))
        XCTAssertTrue(StudioFieldAsset.validate(theme: try theme([dial, tape]), fields: fields))
        XCTAssertTrue(StudioFieldAsset.validate(theme: try theme([]), fields: ["site", "filter"]))
        for invalid in [[tape, dial], [dial, dial], [dial], [tape], []] {
            XCTAssertFalse(StudioFieldAsset.validate(theme: try theme(invalid), fields: fields))
        }
        XCTAssertFalse(StudioFieldAsset.validate(theme: try theme([dial]), fields: ["walk"]))
    }

    func testSignedThemeRequiresEveryMetadataValueAndRejectsAdditionalKeys() throws {
        let source = try JSONEncoder().encode(StudioFieldAsset.tape.metadata)
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: source) as? [String: Any])
        let changes: [String: Any] = [
            "id": "dial", "sha256": String(repeating: "0", count: 64), "size": 1,
            "durationMs": 5001, "language": "zh-Hans", "source": "unknown",
            "mediaType": "text/html", "accessibility": "", "url": "file:///outside"
        ]
        for (key, value) in changes {
            var modified = record
            modified[key] = value
            let altered = try JSONSerialization.data(withJSONObject: ["fieldAssets": [modified]])
            XCTAssertFalse(StudioFieldAsset.validate(theme: altered, fields: ["tape"]), key)
        }
        let invalid = ["{}", "[]", "{\"fieldAssets\":null}", "{\"fieldAssets\":[],\"fieldAssets\":[]}"]
        for raw in invalid {
            XCTAssertFalse(StudioFieldAsset.validate(theme: Data(raw.utf8), fields: []))
        }
    }

    func testActualBundleDecodesSilentVideoAndAllowsOnlyReviewedDial() async {
        for asset in StudioFieldAsset.allCases {
            let loaded = await asset.load()
            XCTAssertNotNil(loaded, asset.rawValue)
            XCTAssertEqual(loaded, asset.verifiedURL())
            XCTAssertFalse(asset.metadata.accessibility.isEmpty)
            XCTAssertEqual(asset.metadata.source, "chein-original-bundled-v1")
        }
    }

    func testOnlyRequestedFileIsReadAndForgedOrTruncatedBytesFailClosed() async throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? files.removeItem(at: root) }
        let asset = StudioFieldAsset.dial
        let file = root.appendingPathComponent(asset.path)
        try files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let missing = await StudioFieldAsset.tape.load(in: root)
        XCTAssertNil(missing)
        var data = try Data(contentsOf: XCTUnwrap(asset.verifiedURL()))
        try data.write(to: file)
        let valid = await asset.load(in: root)
        XCTAssertNotNil(valid)
        data[0] ^= 1
        try data.write(to: file)
        let changed = await asset.load(in: root)
        XCTAssertNil(changed)
        try data.dropLast().write(to: file)
        let truncated = await asset.load(in: root)
        XCTAssertNil(truncated)
    }
}
