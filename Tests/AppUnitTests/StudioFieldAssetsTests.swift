import XCTest
@testable import Questify

final class StudioFieldAssetsTests: XCTestCase {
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
