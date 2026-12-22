import XCTest
@testable import QuestifyCore

/// BRIEF-5 city-channel: the server switch `playTogether` is a known flag, off by default, on only for a literal JSON true.
final class PlayTogetherFlagTests: XCTestCase {
    func testPlayTogetherIsKnownAndOffByDefault() throws {
        XCTAssertTrue(LaunchFeatureFlags.knownKeys.contains("playTogether"))
        XCTAssertFalse(LaunchFeatureFlags.allOff.isOn("playTogether"))
        let missing = try LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{}}"#.utf8))
        XCTAssertFalse(missing.isOn("playTogether"))
        let on = try LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{"playTogether":true}}"#.utf8))
        XCTAssertTrue(on.isOn("playTogether"))
        let text = try LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{"playTogether":"true"}}"#.utf8))
        XCTAssertFalse(text.isOn("playTogether"), "only a literal JSON true enables a flag")
        XCTAssertFalse(LaunchFeatureFlagsMountState.failed.isEnabled("playTogether"))
    }
}
