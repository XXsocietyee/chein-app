import CryptoKit
import Foundation
import XCTest
@testable import QuestifyCore

final class QuestPackageTests: XCTestCase {
    private let key = Curve25519.Signing.PrivateKey()
    private var theme = Data(#"{"title":"Harbor"}"#.utf8)
    private var keys: [String: Data] { ["preview-1": key.publicKey.rawRepresentation] }

    private func asset(_ path: String = "theme.json", required: Bool = true, tier: String = "base") -> [String: Any] {
        ["path": path, "size": theme.count, "required": required, "tier": tier,
         "sha256": SHA256.hash(data: theme).map { String(format: "%02x", $0) }.joined()]
    }

    private func manifest(_ overrides: [String: Any] = [:]) throws -> Data {
        let fields: [String: Any] = [
            "id": "harbor", "semver": "2.0.0", "schemaVersion": 1, "minAppVersion": "1.9.0",
            "signer": "preview-1", "ageRating": "12+", "locales": ["zh-Hans", "en"],
            "previewPack": true, "offlineTier": "base", "capabilities": ["theme.runtime@1"], "assets": [asset()]
        ]
        return try JSONSerialization.data(withJSONObject: fields.merging(overrides) { _, new in new },
                                          options: [.sortedKeys, .prettyPrinted])
    }

    private func envelope(_ bytes: Data, signing original: Data? = nil) throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "manifest": bytes.base64EncodedString(),
            "signature": key.signature(for: original ?? bytes).base64EncodedString()
        ])
    }

    private func verify(_ wire: Data, files: [String: Data]? = nil, app: String = "1.10",
                        trusted: [String: Data]? = nil) throws -> QuestPackage {
        try QuestPackage.verify(wire, trustedKeys: trusted ?? keys, appVersion: app,
                                capabilities: ["theme.runtime@1"], assets: files ?? ["theme.json": theme])
    }

    func testStudioStationBindsReleaseRoomRevisionAndCapability() throws {
        let room = UUID(), release = UUID(), task = "game.studioquiz@1"
        theme = Data(#"""
        {"topicId":23,"contentVersion":"s4","style":"PAPER","chapters":[{"id":1,"stations":[
          {"nodeId":3,"task":"game.studioquiz@1","before":"读信","after":"抵达",
           "trigger":{"triggerMode":"manual","nonSequential":false}}]}]}
        """#.utf8)
        let source = Data(release.uuidString.lowercased().utf8)
        let binding: [String: Any] = ["path":"release.txt","size":source.count,"tier":"base","required":true,
            "sha256":SHA256.hash(data: source).map { String(format: "%02x", $0) }.joined()]
        let pack = try envelope(manifest(["id":"studio." + room.uuidString.lowercased(), "semver":"1.0.3",
            "signer":"studio.test.v1", "capabilities":["theme.runtime@1", task], "assets":[asset(), binding]]))
        func step(_ id: UUID, _ version: Int, _ scene: Int) throws -> QuestRuntime.Station {
            try QuestRuntime.studioStation(envelope: pack, theme: theme, pin: key.publicKey.rawRepresentation,
                appVersion: "2.0", room: room, release: id, revision: version, scene: scene, task: task)
        }
        XCTAssertEqual(try step(release, 3, 3).before, "读信")
        XCTAssertThrowsError(try step(UUID(), 3, 3))
        XCTAssertThrowsError(try step(release, 4, 3))
        XCTAssertThrowsError(try step(release, 3, 1))
    }

    func testStudioSiteAcceptsOnlyArchiveOrCompletePublicVisitFields() throws {
        let room = UUID(), release = UUID()
        let source = Data(release.uuidString.lowercased().utf8)
        let binding: [String: Any] = ["path":"release.txt", "size":source.count, "tier":"base", "required":true,
            "sha256":SHA256.hash(data: source).map { String(format: "%02x", $0) }.joined()]
        func verifySite(_ details: [String: Any], task: String = "game.studiofieldsite@1") throws {
            let station: [String: Any] = ["nodeId":3, "task":task, "before":"观察", "after":"继续",
                "trigger":["triggerMode":"manual", "nonSequential":false] as [String: Any]]
            var root: [String: Any] = ["topicId":23, "contentVersion":"s4", "style":"PAPER",
                "chapters":[["id":1, "stations":[station]] as [String: Any]]]
            root.merge(details) { _, new in new }
            theme = try JSONSerialization.data(withJSONObject: root)
            let pack = try envelope(manifest(["id":"studio." + room.uuidString.lowercased(), "semver":"1.0.3",
                "signer":"studio.test.v1", "capabilities":["theme.runtime@1", task], "assets":[asset(), binding]]))
            _ = try QuestRuntime.studioStation(envelope: pack, theme: theme, pin: key.publicKey.rawRepresentation,
                appVersion: "2.0", room: room, release: release, revision: 3, scene: 3, task: task)
        }
        let archive = ["siteClue":"仅查档\n查阅旧图"]
        try verifySite(archive)
        XCTAssertThrowsError(try verifySite([:]))
        XCTAssertThrowsError(try verifySite(archive, task: "game.studiofielddial@1"))
        var visit: [String: Any] = ["landmark":"拱廊", "address":"广场", "observation":"看牌", "alternative":"读图", "revision":1]
        func withVisit() throws { try verifySite(["siteClue":"拱廊\n看牌", "visit":visit]) }
        try withVisit()
        visit["openUntil"] = 1_900_000_000_000
        try withVisit()
        visit["safetyNotice"] = "请留在室内"
        XCTAssertThrowsError(try withVisit())
        visit["indoorAlternative"] = "查阅旧图"
        visit["verifiedUntil"] = 1_900_000_000_000
        XCTAssertThrowsError(try withVisit())
        visit["openUntil"] = NSNull()
        XCTAssertThrowsError(try withVisit())
        visit.removeValue(forKey: "openUntil")
        try withVisit()
        visit["reviewer"] = "不应下发"
        XCTAssertThrowsError(try withVisit())
        visit.removeValue(forKey: "reviewer")
        visit["verifiedUntil"] = NSNull()
        XCTAssertThrowsError(try withVisit())
        visit["verifiedUntil"] = true
        XCTAssertThrowsError(try withVisit())
    }

    // The app projects a visit only when its revision and expiry are positive integers (Visit.coherent,
    // StudioChannelState.site). The signed shape check must refuse anything the app would decode or hide.
    func testStudioSitePublicVisitNumbersArePositiveIntegers() throws {
        let room = UUID(), release = UUID(), task = "game.studiofieldsite@1"
        let source = Data(release.uuidString.lowercased().utf8)
        let binding: [String: Any] = ["path":"release.txt", "size":source.count, "tier":"base", "required":true,
            "sha256":SHA256.hash(data: source).map { String(format: "%02x", $0) }.joined()]
        func verify(_ visit: [String: Any]) throws {
            let station: [String: Any] = ["nodeId":3, "task":task, "before":"观察", "after":"继续",
                "trigger":["triggerMode":"manual", "nonSequential":false] as [String: Any]]
            let root: [String: Any] = ["topicId":23, "contentVersion":"s4", "style":"PAPER",
                "chapters":[["id":1, "stations":[station]] as [String: Any]], "siteClue":"拱廊\n看牌", "visit":visit]
            theme = try JSONSerialization.data(withJSONObject: root)
            let pack = try envelope(manifest(["id":"studio." + room.uuidString.lowercased(), "semver":"1.0.3",
                "signer":"studio.test.v1", "capabilities":["theme.runtime@1", task], "assets":[asset(), binding]]))
            _ = try QuestRuntime.studioStation(envelope: pack, theme: theme, pin: key.publicKey.rawRepresentation,
                appVersion: "2.0", room: room, release: release, revision: 3, scene: 3, task: task)
        }
        let base: [String: Any] = ["landmark":"拱廊", "address":"广场", "observation":"看牌", "alternative":"读图"]
        func with(_ extra: [String: Any]) -> [String: Any] { base.merging(extra) { _, new in new } }
        try verify(with(["revision":1]))
        try verify(with(["revision":20]))
        for bad: Any in [0, -1, 1.5, 1e20, "1", true] {
            XCTAssertThrowsError(try verify(with(["revision":bad])), "revision \(bad)")
        }
        try verify(with(["revision":2, "openUntil":1_900_000_000_000]))
        for bad: Any in [0, -1_900_000_000_000, 1.5, 1e30, "1900000000000"] {
            XCTAssertThrowsError(try verify(with(["revision":2, "openUntil":bad])), "openUntil \(bad)")
        }
        let survey: [String: Any] = ["revision":2, "safetyNotice":"远离车道", "indoorAlternative":"在室内读档"]
        try verify(with(survey.merging(["verifiedUntil":1_900_000_000_000]) { _, new in new }))
        for bad: Any in [0, -1, 2.5, 1e30] {
            XCTAssertThrowsError(try verify(with(survey.merging(["verifiedUntil":bad]) { _, new in new })),
                                 "verifiedUntil \(bad)")
        }
        XCTAssertThrowsError(try verify(with(survey.merging(["verifiedUntil":1, "safetyNotice":""]) { _, new in new })))
    }

    func testSignatureBindsExactBytesAndUsesExternalTrust() throws {
        let bytes = try manifest(), wire = try envelope(bytes)
        let pack = try verify(wire)
        XCTAssertEqual(pack.manifest.id, "harbor")
        XCTAssertEqual(pack.manifest.semver, "2.0.0")
        XCTAssertTrue(pack.manifest.previewPack)
        XCTAssertEqual(pack.assets["theme.json"], theme)
        XCTAssertThrowsError(try verify(wire, trusted: [:])) { XCTAssertEqual($0 as? QuestPackage.Failure, .untrustedSigner) }
        let different = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation
        XCTAssertThrowsError(try verify(wire, trusted: ["preview-1": different]))
        XCTAssertThrowsError(try verify(envelope(bytes + Data([32]), signing: bytes))) {
            XCTAssertEqual($0 as? QuestPackage.Failure, .invalidSignature)
        }
        XCTAssertThrowsError(try verify(envelope(manifest(["publicKey": key.publicKey.rawRepresentation.base64EncodedString()]))))
    }

    func testSchemaVersionCapabilitiesAndSizeLimitsFailClosed() throws {
        let wire = try envelope(manifest())
        XCTAssertThrowsError(try verify(wire, app: "1.8.99"))
        XCTAssertThrowsError(try verify(wire, app: "1..10"))
        let changes: [[String: Any]] = [
            ["schemaVersion": 2], ["semver": "2.00.0"], ["ageRating": "0+"], ["locales": ["en", "EN"]],
            ["capabilities": []], ["capabilities": ["theme.runtime@1", "game.barter@1"]],
            ["capabilities": ["theme.runtime@1", "theme.runtime@1"]], ["assets": []],
            ["assets": [asset("theme.json", required: false)]],
            ["assets": [asset(), asset("art.png", tier: "rich")]]
        ]
        for change in changes {
            XCTAssertThrowsError(try verify(envelope(manifest(change))), "\(change.keys)")
        }
        let bytes = String(decoding: try manifest(), as: UTF8.self)
        let duplicate = #"{"\u0069d":"other","# + bytes.dropFirst()
        XCTAssertThrowsError(try verify(envelope(Data(duplicate.utf8))))
        XCTAssertThrowsError(try verify(Data(repeating: 0, count: 512 * 1024 + 1)))
    }

    func testUnsafeOrAmbiguousAssetNamesAreRejectedEvenWhenOptional() throws {
        for path in ["../art.jpg", "/art.jpg", "dir//art.png", "a\\b.png", "a%2fb.png", ".hide.jpg", "script.js",
                     "data:art.jpg", "a./b.png", "a.png?b", "theme.json", "THEME.JSON", "theme.json/x.png"] {
            let wire = try envelope(manifest(["assets": [asset(), asset(path, required: false)]]))
            XCTAssertThrowsError(try verify(wire), path)
        }
        var large = asset("a.mp4", required: false)
        large["size"] = 52_428_801
        XCTAssertThrowsError(try verify(envelope(manifest(["assets": [asset(), large]]))))
        let many = (0..<6).map { i -> [String: Any] in
            var row = asset("\(i).mp4", required: false)
            row["size"] = 52_428_800
            return row
        }
        XCTAssertThrowsError(try verify(envelope(manifest(["assets": [asset()] + many]))))
    }

    func testOnlyAbsentOptionalAssetsMaySkipIntegrityChecks() throws {
        let wire = try envelope(manifest(["assets": [asset(), asset("a/notes.txt", required: false, tier: "rich")]]))
        XCTAssertNoThrow(try verify(wire))
        XCTAssertNoThrow(try verify(wire, files: ["theme.json": theme, "a/notes.txt": theme]))
        XCTAssertThrowsError(try verify(wire, files: [:])) { XCTAssertEqual($0 as? QuestPackage.Failure, .missingAsset) }
        XCTAssertThrowsError(try verify(wire, files: ["theme.json": theme, "extra.txt": theme]))
        XCTAssertThrowsError(try verify(wire, files: ["theme.json": Data()]))
        let other = Data(repeating: 0, count: theme.count)
        XCTAssertThrowsError(try verify(wire, files: ["theme.json": other]))
        XCTAssertThrowsError(try verify(wire, files: ["theme.json": theme, "a/notes.txt": other])) {
            XCTAssertEqual($0 as? QuestPackage.Failure, .corruptAsset)
        }
    }

    func testSignedV1ThemeRejectsUnknownFieldsAndUnsupportedTaskSyntax() throws {
        func load(_ source: String, task: String = "game.qa@1") throws -> QuestRuntime {
            theme = Data(source.utf8)
            let caps = ["theme.runtime@1", task]
            let signed = try envelope(manifest(["capabilities": caps]))
            let package = try QuestPackage.verify(signed, trustedKeys: keys, appVersion: "2",
                capabilities: Set(caps), assets: ["theme.json": theme])
            return try QuestRuntime(package: package, id: "harbor", version: "2.0.0", preview: true)
        }
        let valid = #"""
        {"topicId":71,"contentVersion":"p3","style":"PAPER","chapters":[{"id":1,"stations":[
          {"nodeId":7,"task":"game.qa@1","before":"读信","after":"回信",
           "trigger":{"triggerMode":"gps","nonSequential":false,
                      "geo":{"lat":31,"lng":121,"unlockRadiusM":50,"accuracyMaxM":10}}}
        ]}]}
        """#
        XCTAssertNoThrow(try load(valid))
        for key in ["topicId", "id", "nodeId", "triggerMode", "lat"] {
            let field = "\"" + key + "\":"
            let extra = valid.replacingOccurrences(of: field, with: "\"attemptLimits\":1," + field)
            XCTAssertThrowsError(try load(extra), "unexpected field next to \(key)")
        }
        let nullLimit = valid.replacingOccurrences(of: "\"nonSequential\":false",
                                                    with: "\"nonSequential\":false,\"attemptLimit\":null")
        XCTAssertThrowsError(try load(nullLimit))
        for task in ["game.qa@2", "game.QA@1", "game.extra.qa@1"] {
            XCTAssertThrowsError(try load(valid.replacingOccurrences(of: "game.qa@1", with: task), task: task))
        }
    }

    func testSignedPaperThemeUsesCurrentServerProgressAndDoesNotUnlockLocally() throws {
        theme = Data(#"""
        {"topicId":71,"contentVersion":"p3","style":"PAPER","chapters":[{"id":1,"stations":[
          {"nodeId":7,"task":"game.qa@1","before":"读信","after":"打开回信",
           "trigger":{"triggerMode":"gps","nonSequential":false,"minSpeed":0.5,"attemptLimit":2,
                      "geo":{"lat":31,"lng":121,"unlockRadiusM":50,"accuracyMaxM":10}}}
        ]}]}
        """#.utf8)
        let signed = try envelope(manifest(["capabilities":["theme.runtime@1", "game.qa@1"]]))
        let package = try QuestPackage.verify(signed, trustedKeys: keys, appVersion: "2",
            capabilities: Set(PlayClientCapabilities.tokens), assets: ["theme.json": theme])
        func runtime(_ preview: Bool = true, version: String = "2.0.0") throws -> QuestRuntime {
            try QuestRuntime(package: package, id: "harbor", version: version, preview: preview)
        }
        XCTAssertThrowsError(try runtime(false))
        XCTAssertThrowsError(try runtime(version: "2.0.1"))
        let run = try runtime()
        func state(_ version: Int = 3, done: Bool = false, locked: Bool = false, spectator: Bool = false) throws -> PlaySnapshot {
            let json = """
            {"topicId":71,"publishedConfigVersion":\(version),"look":{"style":"PAPER"},"playable":true,
             "leadSpectator":\(spectator),"nodes":[{"nodeId":7,"done":\(done),"locked":\(locked),"latitude":31,"longitude":121}]}
            """
            return try PlaySnapshot(scope: .topic(71), result: JSONDecoder().decode(PlayNodesResult.self, from: Data(json.utf8)))
        }
        XCTAssertNil(run.step(nodeID: 7, in: try state(4)))
        XCTAssertNil(run.step(nodeID: 7, in: try state(locked: true)))
        XCTAssertNil(run.step(nodeID: 7, in: try state(spectator: true)))
        let current = try state(), step = try XCTUnwrap(run.step(nodeID: 7, in: current))
        XCTAssertEqual(step.text, "读信")
        XCTAssertEqual(step.task, "game.qa@1")
        XCTAssertEqual(step.chapterID, 1)
        let rule = try XCTUnwrap(step.trigger)
        XCTAssertEqual(rule.hint(in: current, method: .gps, attempts: 0), .refused(.outOfOrder))
        XCTAssertEqual(rule.hint(in: current, method: .gps, attempts: 2, nextNodeID: 7), .refused(.attemptsExhausted))
        XCTAssertEqual(rule.hint(in: current, method: .gps, attempts: 0, nextNodeID: 7), .refused(.speedRequired))
        let now = Date(), point = try XCTUnwrap(RoamCoordinate(latitude: 31, longitude: 121))
        let fix = try RoamDeviceFix(coordinate: point, accuracyMeters: 10, measuredAt: now, datum: .gcj02)
        XCTAssertEqual(rule.hint(in: current, method: .gps, attempts: 1, nextNodeID: 7, fix: fix,
                                 deviceNow: now, speed: 1), .canAttempt(.gps))
        XCTAssertEqual(run.step(nodeID: 7, in: current)?.text, "读信")
        let completed = run.step(nodeID: 7, in: try state(done: true))
        XCTAssertEqual(completed?.text, "打开回信")
        XCTAssertNil(completed?.trigger)
        XCTAssertThrowsError(try QuestRuntime(package: verify(envelope(manifest())), id: "harbor", version: "2.0.0", preview: true))
    }
}
