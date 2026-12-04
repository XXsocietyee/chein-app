import XCTest

/// G8-shots: screenshot evidence for the mini-program vs app comparison (docs/parity-g8/shots.md).
/// Runs only from `.github/workflows/parity-shots.yml`, which passes `TEST_RUNNER_PARITY_SHOTS_DIR`
/// (xcodebuild strips the prefix). Without it every method skips, so the daily UI shards stay unchanged.
/// Each screen launches an existing DEBUG `--design-fixture` (synthetic data, no network) in zh-Hans,
/// saves one PNG and attaches it to the result bundle. It never taps a write, pay, or submit control.
final class ParityShotsUITests: XCTestCase {
    private struct Shot {
        let id: String
        let fixture: String
        /// Optional best-effort step after launch (opens a sheet). A miss still saves the launch frame.
        var tap: [String] = []
        /// Optional ordered tap sequence (every listed element is tapped in order).
        var tapSequence: [String] = []
        var swipeUp = false
        /// Extra launch arguments (a fixture scenario or a feature flag) for this shot only.
        var arguments: [String] = []
    }

    /// G11-modes: the synthetic mode-2 (free explore) run of the play fixture host.
    private static let freeExploreRun = ["--uitesting-play-experience-scenario", "mode2"]
    /// The same run on the map-first home (`NativeR2Flags.freeExploreMapHome`, off by default).
    private static let freeExploreMap = freeExploreRun + ["-nativeR2.freeExploreMapHome", "YES"]

    private static let shots: [Shot] = [
        Shot(id: "01-home", fixture: "d2-home"),
        Shot(id: "02-route-detail", fixture: "e1-route-detail"),
        Shot(id: "03-play-map-hud", fixture: "shots-play-map"),
        Shot(id: "04-play-hud", fixture: "shots-play-hud"),
        Shot(id: "05-station-half-sheet", fixture: "shots-station"),
        Shot(id: "06-story-stardust", fixture: "shots-story-stardust"),
        Shot(id: "07-story-paper", fixture: "shots-story-paper"),
        Shot(id: "08-story-survival", fixture: "shots-story-survival"),
        Shot(id: "09-story-cyber", fixture: "shots-story-cyber"),
        Shot(id: "10-dock-clue-drawer", fixture: "shots-dock-clue"),
        Shot(id: "11-game-qa", fixture: "shots-game-qa"),
        Shot(id: "11b-game-qa-result", fixture: "shots-game-qa-result"),
        Shot(id: "12-game-sort", fixture: "shots-game-sort"),
        Shot(id: "13-game-hangman", fixture: "shots-game-hangman"),
        Shot(id: "14-game-compass", fixture: "shots-game-compass"),
        Shot(id: "15-game-photo-check", fixture: "shots-game-photo"),
        Shot(id: "16-game-scratch", fixture: "shots-game-scratch"),
        Shot(id: "17-finish-settle", fixture: "t5-settle"),
        Shot(id: "18-finish-report", fixture: "r4-report-unscored"),
        Shot(id: "19-ticket-wallet", fixture: "e4-tickets"),
        Shot(id: "20-roam-home", fixture: "d2-roam"),
        Shot(id: "21-passport", fixture: "ia-passport"),
        Shot(id: "22-badges", fixture: "d4-badges"),
        Shot(id: "23-club-detail", fixture: "d4-detail"),
        // G11-home page audit (docs/parity-g11/audit-home.md): one shot per audited page, on its existing fixture.
        // 首页 = 01-home above.
        Shot(id: "h00-topic-detail", fixture: "e1-topic-detail"),
        Shot(id: "h01-template", fixture: "template-topics"),
        Shot(id: "h02-template-detail", fixture: "template-detail"),
        Shot(id: "h03-topic-preview", fixture: "topic-preview"),
        Shot(id: "h04-search", fixture: "d2-search"),
        Shot(id: "h05-search-results", fixture: "d2-search-results"),
        Shot(id: "h06-activity-detail", fixture: "e1-activity-detail"),
        Shot(id: "h07-registration", fixture: "e1-registration"),
        Shot(id: "h08-activity-list", fixture: "rep3-activity-list"),
        Shot(id: "h09-official-detail", fixture: "t5-official-detail"),
        Shot(id: "h10-official-inbox", fixture: "t5-official-inbox"),
        Shot(id: "h11-official-mine", fixture: "t5-official-mine"),
        Shot(id: "h12-official-organizer", fixture: "t5-official-organizer"),
        Shot(id: "h13-im-list", fixture: "e3-inbox"),
        Shot(id: "h14-im-chat", fixture: "e3-chat"),
        Shot(id: "h15-square-detail", fixture: "d2-square-detail"),
        Shot(id: "h16-topic-pricing", fixture: "t5-pricing"),
        Shot(id: "h17-topic-merchantinfo", fixture: "cur8-merchant-info"),
        // G11-modes: roam live + fog, free explore (card pack, map, place card), City Monopoly.
        Shot(id: "24-roam-live", fixture: "shots-roam-live"),
        Shot(id: "25-roam-fog", fixture: "shots-roam-fog"),
        Shot(id: "26-free-explore-pack", fixture: "shots-free-explore", arguments: freeExploreRun),
        Shot(id: "27-free-explore-map", fixture: "shots-free-explore", arguments: freeExploreMap),
        Shot(id: "28-free-explore-place-card", fixture: "shots-free-explore", tap: ["playFree.store.701"], arguments: freeExploreMap),
        Shot(id: "29-monopoly-board", fixture: "shots-monopoly-board"),
        Shot(id: "30-monopoly-property", fixture: "shots-monopoly-property"),
        Shot(id: "31-monopoly-panel", fixture: "shots-monopoly-panel"),
        // V30–V32: Topic Editor (fabu list + map), Gameplay Template Editor (temp), Club List, Settings, Auth OTP, Publish Menu.
        Shot(id: "publish-fabu", fixture: "t11-fabu"),
        Shot(id: "publish-fabu-map", fixture: "t11-fabu", tap: ["地图"]),
        Shot(id: "publish-temp", fixture: "t11-template-author"),
        Shot(id: "publish-menu", fixture: "publish-menu"),
        Shot(id: "23-club-list", fixture: "shots-club_home"),
        Shot(id: "settings-home", fixture: "e4-settings"),
        Shot(id: "auth-phone-otp", fixture: "e4-auth-phone"),
        // V31–V32: Full page parity sweep — Topic/Template sub-pages, Publish, Club, Team, Coop, Me/Growth/Wallet, Roam, Square.
        Shot(id: "publish-fabu-topic-detail", fixture: "t11-fabu", tap: ["projectEdit.topicCard"]),
        Shot(id: "publish-fabu-ticket", fixture: "t11-fabu", tap: ["票务设置"]),
        Shot(id: "publish-fabu-look", fixture: "t11-fabu", tapSequence: ["projectEdit.topicCard", "故事风格与配色"]),
        Shot(id: "publish-fabu-roles", fixture: "t11-fabu", tapSequence: ["projectEdit.topicCard", "角色与阵容"]),
        Shot(id: "publish-fabu-completion", fixture: "t11-fabu", tapSequence: ["projectEdit.topicCard", "通关与规则"]),
        Shot(id: "publish-temp-rules", fixture: "t11-template-author", swipeUp: true),
        Shot(id: "publish-temp-picker", fixture: "t11-template-author", tap: ["更换"]),
        Shot(id: "publish-sheet", fixture: "publish-sheet"),
        Shot(id: "publish-quick", fixture: "publish-quick"),
        Shot(id: "publish-activity", fixture: "publish-activity"),
        Shot(id: "publish-projects", fixture: "publish-projects-rows"),
        Shot(id: "publish-template-intro", fixture: "t11-template-intro"),
        Shot(id: "club-apply", fixture: "e3-club-apply"),
        Shot(id: "club-events", fixture: "e3-club-events"),
        Shot(id: "club-overview", fixture: "e3-club-overview"),
        Shot(id: "club-members", fixture: "d4-members"),
        Shot(id: "club-gov", fixture: "d4-gov"),
        Shot(id: "club-enroll", fixture: "d4-enroll"),
        Shot(id: "club-ops", fixture: "d4-ops"),
        Shot(id: "team-detail", fixture: "t5-team-detail"),
        Shot(id: "team-join", fixture: "t5-team-join"),
        Shot(id: "coop-list", fixture: "t5-coop-list"),
        Shot(id: "me-growth", fixture: "d4-growth"),
        Shot(id: "me-leaderboard", fixture: "d4-leaderboard"),
        Shot(id: "me-stamps", fixture: "d4-stamps"),
        Shot(id: "me-profile-edit", fixture: "e4-profile-edit"),
        Shot(id: "me-favorites", fixture: "e4-favorites"),
        Shot(id: "me-invite", fixture: "e3-invite"),
        Shot(id: "me-complaint", fixture: "e4-complaint"),
        Shot(id: "me-coupons", fixture: "cur5-wp07-coupon"),
        Shot(id: "me-wallet-income", fixture: "e4-wallet-income"),
        Shot(id: "me-wallet-points", fixture: "e4-wallet-points"),
        Shot(id: "me-deregister", fixture: "e4-deregister"),
        Shot(id: "square-list", fixture: "cur2-square-posts"),
        Shot(id: "roam-history", fixture: "r3-roam-history"),
        Shot(id: "roam-poi", fixture: "r3-roam-poi"),
        Shot(id: "roam-nearby", fixture: "r3-roam-nearby"),
        // V34: Live opened interactive popups & nested sub-sheets verification.
        Shot(id: "popup-fabu-mode", fixture: "t11-fabu", tap: ["contextPublish.mode.open"]),
        Shot(id: "popup-fabu-chapter", fixture: "t11-fabu", tap: ["The first clue"]),
        Shot(id: "popup-fabu-node", fixture: "t11-fabu", tap: ["Lighthouse"]),
        Shot(id: "popup-fabu-map-full", fixture: "t11-fabu", tapSequence: ["地图", "projectEdit.map.open"]),
        Shot(id: "popup-fabu-look", fixture: "t11-fabu", tapSequence: ["projectEdit.topicCard", "画面风格"]),
        Shot(id: "popup-temp-preview", fixture: "t11-template-author", tap: ["templateAuthor.preview"]),
        Shot(id: "popup-temp-modules", fixture: "t11-template-author", swipeUp: true),
        Shot(id: "popup-topic-route", fixture: "e1-topic-detail", tap: ["路线"]),
        Shot(id: "popup-topic-story", fixture: "e1-topic-detail", tap: ["故事"]),
        Shot(id: "popup-roam-layers", fixture: "d2-roam", tap: ["roam.mapHome.mapModes"]),
    ]

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    private var outputDirectory: URL? {
        guard let raw = ProcessInfo.processInfo.environment["PARITY_SHOTS_DIR"], !raw.isEmpty else { return nil }
        return URL(fileURLWithPath: raw, isDirectory: true)
    }

    private var appearance: String {
        ProcessInfo.processInfo.environment["PARITY_SHOTS_APPEARANCE"] == "dark" ? "dark" : "light"
    }

    func testCaptureParityShots() throws {
        guard let root = outputDirectory else {
            throw XCTSkip("Parity shots run only from the parity-shots workflow (PARITY_SHOTS_DIR unset)")
        }
        let folder = root.appendingPathComponent(appearance, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let only = Set((ProcessInfo.processInfo.environment["PARITY_SHOTS_ONLY"] ?? "")
            .split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
        var manifest: [[String: String]] = []
        for shot in Self.shots where only.isEmpty || only.contains(shot.id) {
            let row = XCTContext.runActivity(named: "shot \(shot.id)") { _ in capture(shot, into: folder) }
            manifest.append(row)
        }
        let data = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: folder.appendingPathComponent("manifest.json"))
    }

    private func capture(_ shot: Shot, into folder: URL) -> [String: String] {
        let app = XCUIApplication()
        var arguments = [
            "-AppleLanguages", "(zh-Hans)",
            "-AppleLocale", "zh_Hans",
            "--appstore-screenshot-language", "zh-Hans",
            "--design-fixture", shot.fixture,
        ]
        arguments.append(appearance == "dark" ? "--uitesting-dark" : "--uitesting-light")
        arguments.append(contentsOf: shot.arguments)
        app.launchArguments = arguments
        app.launch()
        defer { app.terminate() }

        var step = "launch"
        _ = app.wait(for: .runningForeground, timeout: 20)
        // Fixtures read their synthetic transport on the first task; give the first frame time to settle.
        _ = app.otherElements.firstMatch.waitForExistence(timeout: 10)
        Thread.sleep(forTimeInterval: 3)
        for identifier in shot.tap {
            let element = app.descendants(matching: .any)[identifier].firstMatch
            if element.waitForExistence(timeout: 4), element.isHittable {
                element.tap()
                step = "tap:" + identifier
                Thread.sleep(forTimeInterval: 2)
                break
            }
        }
        for identifier in shot.tapSequence {
            let element = app.descendants(matching: .any)[identifier].firstMatch
            if element.waitForExistence(timeout: 4), element.isHittable {
                element.tap()
                step += "+tap:" + identifier
                Thread.sleep(forTimeInterval: 2)
            }
        }
        if shot.swipeUp {
            app.swipeUp()
            step += "+swipeUp"
            Thread.sleep(forTimeInterval: 2)
        }
        let unknown = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Unknown design fixture")).firstMatch.exists

        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(appearance)-\(shot.id)"
        attachment.lifetime = .keepAlways
        add(attachment)

        let file = folder.appendingPathComponent("\(shot.id).png")
        var saved = "yes"
        do { try screenshot.pngRepresentation.write(to: file) } catch { saved = "no: \(error.localizedDescription)" }
        XCTAssertFalse(unknown, "Fixture \(shot.fixture) is not registered")
        return ["id": shot.id, "fixture": shot.fixture, "appearance": appearance, "step": step,
                "saved": saved, "unknownFixture": unknown ? "yes" : "no"]
    }
}
