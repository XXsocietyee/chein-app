import XCTest

/// Plan A8 screenshot harness: every fixture in `docs/fixtures/fixture-index.md` (`FixtureScreenshotCatalog`),
/// launched with `--design-fixture <name> --uitesting-reset-language`, one screenshot per language.
/// Each language is its own test method so they run separately:
/// - `testScreenshotsZhHans`: `-AppleLanguages (zh-Hans)` → `<fixture>__zh-Hans.png`
/// - `testScreenshotsEnglish`: `-AppleLanguages (en)` → `<fixture>__en.png`
/// - `testScreenshotsPseudoLong`: `(en)` + `-NSDoubleLocalizedStrings YES` → `<fixture>__en-pseudo.png`
///
/// Opt-in: the methods skip unless `FIXTURE_SHOTS=1`, so the normal UI scheme never walks ~1,000 launches.
/// `tools/export_fixture_screenshots.sh` sets it (xcodebuild hands `TEST_RUNNER_<NAME>` to the runner as `<NAME>`)
/// and exports the attachments into `artifacts/shots/<lang>/`. Optional narrowing, all via `TEST_RUNNER_`:
/// - `FIXTURE_SHOTS_ONLY=d2-home,d2-me` exact names; `FIXTURE_SHOTS_PREFIX=city-,roam-` name prefixes
/// - `FIXTURE_SHOTS_PLAYER_ONLY=1` skips merchant fixtures; `FIXTURE_SHOTS_SHARD=2/4` takes every 4th from the 2nd
/// - `FIXTURE_SHOTS_SETTLE=1.5` seconds to wait after the first hittable element (default 1.2)
///
/// The test records, without stopping, a fixture that is unknown to the registry, that shows a raw dotted key,
/// or that shows a placeholder string screenshots must never carry (示例 / （示例） / 本机 AI 暂不可用).
final class FixtureScreenshotTests: XCTestCase {
    private struct Language {
        let tag: String
        let arguments: [String]
        let chinese: Bool
    }

    private static let zhHans = Language(tag: "zh-Hans", arguments: ["-AppleLanguages", "(zh-Hans)"], chinese: true)
    private static let english = Language(tag: "en", arguments: ["-AppleLanguages", "(en)"], chinese: false)
    private static let pseudoLong = Language(
        tag: "en-pseudo",
        arguments: ["-AppleLanguages", "(en)", "-NSDoubleLocalizedStrings", "YES"],
        chinese: false
    )
    private static let forbidden = ["示例", "（示例）", "本机 AI 暂不可用"]
    private static let rawDottedKey = try! NSRegularExpression(
        pattern: #"^[A-Za-z][A-Za-z0-9]*(\.[A-Za-z][A-Za-z0-9]*)+(\.[A-Za-z0-9]+)*$"#
    )

    override func setUpWithError() throws {
        continueAfterFailure = true
        try XCTSkipUnless(
            Self.environment("FIXTURE_SHOTS") == "1",
            "Fixture screenshots are opt-in: run tools/export_fixture_screenshots.sh (sets FIXTURE_SHOTS=1)."
        )
    }

    func testScreenshotsZhHans() {
        shootAll(in: Self.zhHans)
    }

    func testScreenshotsEnglish() {
        shootAll(in: Self.english)
    }

    func testScreenshotsPseudoLong() {
        shootAll(in: Self.pseudoLong)
    }

    // MARK: - Walk

    private func shootAll(in language: Language) {
        let entries = Self.selectedEntries()
        XCTAssertFalse(entries.isEmpty, "No fixture matches the FIXTURE_SHOTS_* filters.")
        var problems: [String] = []
        for entry in entries {
            problems += shoot(entry, in: language)
        }
        let summary = XCTAttachment(string: problems.isEmpty ? "No problems." : problems.joined(separator: "\n"))
        summary.name = "summary__\(language.tag).txt"
        summary.lifetime = .keepAlways
        add(summary)
    }

    private func shoot(_ entry: FixtureScreenshotCatalog.Entry, in language: Language) -> [String] {
        let launched = language.chinese && entry.zhSuffix ? entry.name + "-zh" : entry.name
        let app = XCUIApplication()
        app.launchArguments = ["--design-fixture", launched, "--uitesting-reset-language"] + language.arguments
        // FIXTURE_SHOTS_APPEARANCE=light|dark: review a fixture in the other appearance (default: the shipping one).
        if let appearance = ProcessInfo.processInfo.environment["FIXTURE_SHOTS_APPEARANCE"], ["light", "dark"].contains(appearance) {
            app.launchArguments += ["--appearance", appearance]
        }
        app.launch()
        waitForIdle(app)

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "\(entry.name)__\(language.tag).png"
        shot.lifetime = .keepAlways
        add(shot)

        var problems: [String] = []
        let unknown = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Unknown design fixture"))
            .firstMatch
        if unknown.exists {
            problems.append("\(entry.name) [\(language.tag)]: unknown design fixture")
        }
        let labels = app.staticTexts.allElementsBoundByIndex.map(\.label)
        let raw = labels.filter(Self.isRawDottedKey)
        if !raw.isEmpty {
            problems.append("\(entry.name) [\(language.tag)]: raw keys \(raw)")
        }
        let placeholders = labels.filter { label in Self.forbidden.contains { label.contains($0) } }
        if !placeholders.isEmpty {
            problems.append("\(entry.name) [\(language.tag)]: placeholder text \(placeholders)")
        }
        for problem in problems {
            XCTFail(problem)
        }
        app.terminate()
        return problems
    }

    private func waitForIdle(_ app: XCUIApplication) {
        // `launch()` already waits for the app to go idle; a fixture's first hittable element marks the first
        // real frame, and the settle time lets `.cyPageArrival` and skeleton swaps finish.
        let hittable = app.descendants(matching: .any)
            .matching(NSPredicate(format: "isHittable == YES"))
            .firstMatch
        _ = hittable.waitForExistence(timeout: 20)
        let settle = Self.environment("FIXTURE_SHOTS_SETTLE").flatMap(Double.init) ?? 1.2
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "settle")], timeout: settle)
    }

    // MARK: - Selection

    private static func environment(_ key: String) -> String? {
        let value = ProcessInfo.processInfo.environment[key]?.trimmingCharacters(in: .whitespacesAndNewlines)
        return value?.isEmpty == false ? value : nil
    }

    private static func list(_ key: String) -> [String] {
        (environment(key) ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    private static func selectedEntries() -> [FixtureScreenshotCatalog.Entry] {
        let only = Set(list("FIXTURE_SHOTS_ONLY"))
        let prefixes = list("FIXTURE_SHOTS_PREFIX")
        let playerOnly = environment("FIXTURE_SHOTS_PLAYER_ONLY") == "1"
        var entries = FixtureScreenshotCatalog.all.filter { entry in
            (only.isEmpty || only.contains(entry.name))
                && (prefixes.isEmpty || prefixes.contains { entry.name.hasPrefix($0) })
                && (!playerOnly || entry.player)
        }
        if let shard = environment("FIXTURE_SHOTS_SHARD") {
            let parts = shard.split(separator: "/").compactMap { Int($0) }
            if parts.count == 2, parts[1] > 0, (1...parts[1]).contains(parts[0]) {
                entries = entries.enumerated().filter { $0.offset % parts[1] == parts[0] - 1 }.map(\.element)
            }
        }
        return entries
    }

    private static func isRawDottedKey(_ label: String) -> Bool {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        return rawDottedKey.firstMatch(in: trimmed, range: range) != nil
    }
}
