import AVFoundation
import XCTest
@testable import Questify

final class RadioEpisodeTests: XCTestCase {
    func testShippedPackageHasVideoAudioAndIsolatedDial() async throws {
        let edition = try RadioEdition.load()
        XCTAssertEqual(edition.stations.count, 9)
        let asset = AVURLAsset(url: edition.tape)
        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds, 12, accuracy: 0.05)
        for type in [AVMediaType.video, .audio] {
            let tracks = try await asset.loadTracks(withMediaType: type)
            XCTAssertFalse(tracks.isEmpty)
        }
        let root = edition.dial.deletingLastPathComponent()
        XCTAssertTrue(ExternalGameSandboxPolicy.allowsNavigation(to: edition.dial, packageRoot: root, manifest: edition.manifest))
        XCTAssertFalse(ExternalGameSandboxPolicy.allowsNavigation(to: edition.tape, packageRoot: root, manifest: edition.manifest))
        XCTAssertFalse(ExternalGameSandboxPolicy.allowsNavigation(to: try XCTUnwrap(URL(string: "https://example.org")), packageRoot: root, manifest: edition.manifest))
        XCTAssertThrowsError(try QuestRuntime.bundledStory(folder: "Radio", id: "chein.radio", version: "1.0.0", trustedKeys: [:], files: ["theme.json"]))
        XCTAssertThrowsError(try QuestRuntime.bundledStory(folder: "../Radio", id: "chein.radio", version: "1.0.0", trustedKeys: [:], files: []))
    }

    func testDialRejectsFaultsAndCannotSubmitAScore() throws {
        let edition = try RadioEdition.load()
        var count = 0
        for fields in [["passed":"true"], ["passed":"false","digest":"231"], ["passed":"true","digest":"132"],
                       ["passed":"true","digest":"231","score":"5"], ["passed":"true","digest":"231"]] {
            let data = try JSONEncoder().encode(ExternalGameBridgeRequest(action:"submitResult",payload:fields))
            _ = edition.receive(data) { count += 1 }
            XCTAssertEqual(count, fields == ["passed":"true","digest":"231"] ? 1 : 0)
        }
    }

    func testBothBranchesTwoEndingsAndRestartAtEveryStage() throws {
        for raining in [true, false] {
            for choice in [RadioRun.Ending.broadcast, .letter] {
                var run = RadioRun()
                run.raining = raining
                run.advance()
                run.solve(6)
                run.advance()
                XCTAssertEqual(run.scene, 1)
                run.solve(1)
                run.advance(with: RadioNarrator.fallback(raining: raining, minutes: 10, evidenceCount: 1))
                for scene in [raining ? 3 : 2, 4, 5, 6, 7, 8, 9] {
                    XCTAssertEqual(run.scene, scene)
                    XCTAssertNil(run.epilogue)
                    run.solve(scene, background: "风吹树叶", together: true, choice: choice)
                    let saved = try JSONEncoder().encode(run)
                    let recovered = try JSONDecoder().decode(RadioRun.self, from: saved)
                    XCTAssertEqual(run, recovered)
                    XCTAssertTrue(recovered.isValid)
                    run = recovered
                    run.advance()
                }
                XCTAssertTrue(run.paired)
                let text = try XCTUnwrap(run.epilogue)
                XCTAssertTrue(text.contains("风吹树叶"))
                XCTAssertTrue(text.contains(choice == .broadcast ? "听众来信" : "雨衣在桥这头"))
                XCTAssertTrue(text.contains(raining ? "12 伏" : "阿禾名字"))
                run.solve(9, choice: choice == .broadcast ? .letter : .broadcast)
                XCTAssertEqual(run.ending, choice)
            }
        }
    }

    func testCorruptOrCrossBranchBookmarksAreRejected() {
        var run = RadioRun()
        run.scene = 8
        XCTAssertFalse(run.isValid)
        run.cue = RadioNarrator.fallback(raining: false, minutes: 10, evidenceCount: 1)
        run.scene = 3
        XCTAssertFalse(run.isValid)
        run.scene = 5
        run.ambience = "unauthorized raw data"
        XCTAssertFalse(run.isValid)
    }
}
