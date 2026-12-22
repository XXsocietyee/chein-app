import XCTest
@testable import QuestifyCore

/// U04-01..04 (cloud-h3): compatibility verdict, declaration, added story blocks, locked stop, reading resume.
final class PlayFullStoryH3Tests: XCTestCase {
    func testUndeclaredAndMalformedAreUnconfirmedNeverSupportedOrUnsupported() throws {
        let undeclared = try XCTUnwrap(PlayContentCompatibility(raw: wire(#"{"requiredCapabilities":[{"key":"chapter.blocks","minVersion":1}],"declared":false,"platform":null,"clientVersion":null,"missingCapabilities":[],"supported":null,"source":"UNDECLARED"}"#)))
        XCTAssertEqual(undeclared.verdict, .unconfirmed(source: "UNDECLARED"))
        let malformed = try XCTUnwrap(PlayContentCompatibility(raw: wire(#"{"requiredCapabilities":[],"declared":false,"missingCapabilities":[],"supported":null,"source":"MALFORMED"}"#)))
        XCTAssertEqual(malformed.verdict, .unconfirmed(source: "MALFORMED"))
        let damaged = try XCTUnwrap(PlayContentCompatibility(raw: wire(#"{"requiredCapabilities":[],"declared":true,"missingCapabilities":[],"supported":true,"source":"DECLARED_MALFORMED"}"#)))
        XCTAssertEqual(damaged.verdict, .unconfirmed(source: "DECLARED_MALFORMED"))
        XCTAssertNil(PlayContentCompatibility(raw: .null))
        XCTAssertNil(PlayContentCompatibility(raw: try wire(#"{"declared":true,"supported":"yes","source":"DECLARED"}"#)))
    }
    func testDeclaredMissingKeepsNullDeclaredVersion() throws {
        let value = try XCTUnwrap(PlayContentCompatibility(raw: wire(#"{"requiredCapabilities":[{"key":"chapter.blocks.branch","minVersion":1}],"declared":true,"platform":"ios-native","clientVersion":"1.0","missingCapabilities":[{"key":"chapter.blocks.branch","minVersion":1,"declaredVersion":null}],"supported":false,"source":"DECLARED"}"#)))
        XCTAssertEqual(value.verdict, .unsupported([.init(key: "chapter.blocks.branch", minVersion: 1, declaredVersion: nil)]))
    }
    func testDocumentCarriesCompatibilityAndContentIdentity() throws {
        let document: PlayExperienceDocument = try wire(#"{"topicId":9,"playable":true,"nodes":[],"publishedConfigVersion":4,"contentSnapshotVersion":2,"compatibility":{"requiredCapabilities":[],"declared":true,"missingCapabilities":[],"supported":true,"source":"DECLARED"}}"#).decoded()
        XCTAssertEqual(document.contentVersion, "s2"); XCTAssertEqual(document.compatibility?.verdict, .supported)
        let old: PlayExperienceDocument = try wire(#"{"topicId":9,"playable":true,"nodes":[]}"#).decoded()
        XCTAssertNil(old.contentVersion); XCTAssertNil(old.compatibility)
        XCTAssertEqual(document.base.contentVersion, "s2")
        XCTAssertNil(old.base.contentVersion)
        let published: PlayExperienceDocument = try wire(#"{"topicId":9,"nodes":[],"publishedConfigVersion":"2","contentSnapshotVersion":0}"#).decoded()
        XCTAssertEqual(published.base.contentVersion, "p2")
        XCTAssertEqual(published.contentVersion, published.base.contentVersion)
        XCTAssertNotEqual(published.base.contentVersion, document.base.contentVersion)
    }
    func testDeclarationIsServerFormatAndOmitsUnrenderedBranch() {
        let query = PlayClientCapabilities.nodesQuery(clientVersion: "1.2.3")
        XCTAssertEqual(query["clientPlatform"], "ios-native"); XCTAssertEqual(query["clientVersion"], "1.2.3")
        let tokens = Set((query["capabilities"] ?? "").split(separator: ",").map(String.init))
        XCTAssertTrue(tokens.contains("chapter.blocks.gallery@1")); XCTAssertTrue(tokens.contains("game.coinflip@1"))
        XCTAssertTrue(tokens.contains("chapter.blocks.branch@1")) // CAP-r11-1: MP client-capabilities.js:20
        XCTAssertTrue(tokens.contains("answer.estimate@1"))
        XCTAssertTrue(tokens.contains("hangman.pool@1"))
        XCTAssertTrue(tokens.contains("qa.letterPool@1"))
        XCTAssertEqual(UGCompatibility.evaluate(required: [.init(key: "chapter.blocks", minVersion: 1)], supportedCapabilities: query["capabilities"] ?? "").supported, true)
        XCTAssertNil(PlayClientCapabilities.nodesQuery(clientVersion: "bad version!")["clientVersion"])
    }
    func testUnsupportedRejectionIsRecognisedOnlyFromServerText() {
        XCTAssertTrue(PlayContentCompatibility.isUnsupportedRejection(.rejected(500, "当前客户端缺少本局所需能力，请升级客户端")))
        XCTAssertTrue(PlayContentCompatibility.isUnsupportedRejection(.rejected(409, "CONTENT_CAPABILITY_UNSUPPORTED")))
        XCTAssertFalse(PlayContentCompatibility.isUnsupportedRejection(.rejected(409, nil)))
        XCTAssertFalse(PlayContentCompatibility.isUnsupportedRejection(.unknownResult))
    }
    func testAddedBlocksKeepAuthorOrderAltTextAndPlaceholderForUnrendered() throws {
        let chapter = try ChapterStoryDocument(raw: wire(#"{"chapterId":8,"blocks":[{"type":"cap","cap":"open","content":"Opening"},{"type":"text","who":"Ada","content":"Hi","level":2},{"type":"divider"},{"type":"gallery","altText":"Square","images":[{"url":"https://story.test/a"},{"url":"https://story.test/b","altText":"Gate"}]},{"type":"audio","url":"https://story.test/c","altText":"Words"},{"type":"branch","question":"SECRET"},{"type":"cap","cap":"end","content":"Closing"}]}"#))
        let rows = ChapterStoryProjection.segments(chapter: chapter, snapshot: try snapshot(nodes: "[]"), variables: [:])
        // MP index.js:4282/4385 (content-render item 1): open caps lead the flow, end caps close a fully read flow.
        XCTAssertEqual(rows.map(\.content), [.text("Opening"), .line(.init(speaker: .named("Ada"), text: "Hi")), .divider, .image("https://story.test/a"), .image("https://story.test/b"), .audio("https://story.test/c"), .text("Closing")])
        XCTAssertEqual(rows[1].odd, 2); XCTAssertEqual(rows[2].odd, 0)
        XCTAssertEqual(rows.compactMap(\.alt), ["Square", "Gate", "Words"])
        XCTAssertEqual(chapter.openingLine, "Opening"); XCTAssertEqual(chapter.closingLine, "Closing")
    }
    /// MP story-font.js `handPara` and content-render item 1: 「[手写]」 never shows; a truncated flow drops end caps;
    /// a 台词 line is not cut at 300 characters.
    func testHandMarkerEndCapTruncationAndLongLine() throws {
        XCTAssertNil(ChapterStoryHand.paragraph("[手写]"))
        XCTAssertEqual(ChapterStoryHand.paragraph("[手写]　亲爱的")?.text, "亲爱的")
        XCTAssertEqual(ChapterStoryHand.paragraph("[手写]亲爱的")?.hand, true)
        XCTAssertEqual(ChapterStoryHand.paragraph("平常")?.hand, false)
        let chapter = try ChapterStoryDocument(raw: wire(#"{"chapterId":8,"blocks":[{"type":"cap","cap":"open","content":"[手写]开场","voice":"https://v.test/o.m4a","key":"c1"},{"type":"text","content":"一\n[手写]\n[手写] 信"},{"type":"node","nodeId":1},{"type":"cap","cap":"end","content":"收尾"}]}"#))
        let rows = ChapterStoryProjection.segments(chapter: chapter, snapshot: try snapshot(nodes: #"[{"nodeId":1,"chapterId":8,"done":false}]"#), variables: [:])
        XCTAssertEqual(rows.map(\.content), [.text("开场"), .text("一"), .text("信"), .game(nodeID: 1)])
        XCTAssertEqual(rows.map(\.hand), [true, false, true, false])
        XCTAssertEqual(rows[0].voice?.key, "8|c1")
        let long = String(repeating: "长", count: 400)
        let lineChapter = try ChapterStoryDocument(raw: wire(#"{"chapterId":8,"blocks":[{"type":"line","speaker":"x","content":"LONG"}]}"#.replacingOccurrences(of: "LONG", with: long)))
        let lineRows = ChapterStoryProjection.segments(chapter: lineChapter, snapshot: try snapshot(nodes: "[]"), variables: [:])
        XCTAssertEqual(lineRows.first?.content, .line(.init(speaker: nil, text: long)))
    }
    func testLockedStopOnlyWhenTheFlowEndsAtALockedNode() throws {
        let chapter = try ChapterStoryDocument(raw: wire(#"{"chapterId":8,"blocks":[{"type":"node","nodeId":1},{"type":"node","nodeId":2}]}"#))
        XCTAssertEqual(ChapterStoryProjection.lockedStop(chapter: chapter, snapshot: try snapshot(nodes: #"[{"nodeId":1,"chapterId":8,"done":true},{"nodeId":2,"chapterId":8,"done":false,"locked":true}]"#))?.id, 2)
        XCTAssertNil(ChapterStoryProjection.lockedStop(chapter: chapter, snapshot: try snapshot(nodes: #"[{"nodeId":1,"chapterId":8,"done":false},{"nodeId":2,"chapterId":8,"done":false,"locked":true}]"#)))
    }
    func testReadingPositionNeedsIdentityAndOnlyResumesARenderedLaterSegment() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PlayFullStoryH3Tests"))
        defaults.removePersistentDomain(forName: "PlayFullStoryH3Tests")
        let store = ChapterReadingPositionStore(defaults: defaults)
        XCTAssertNil(ChapterReadingPositionStore.key(runIdentity: "run", contentVersion: nil, chapterID: 8))
        let key = ChapterReadingPositionStore.key(runIdentity: "run", contentVersion: "s2", chapterID: 8)
        store.save("block.3", key: key)
        XCTAssertEqual(store.read(key), "block.3")
        XCTAssertNil(store.read(ChapterReadingPositionStore.key(runIdentity: "run", contentVersion: "s3", chapterID: 8)))
        XCTAssertEqual(ChapterReadingPositionStore.resumeTarget(saved: "block.3", rendered: ["cover", "block.3"]), "block.3")
        XCTAssertNil(ChapterReadingPositionStore.resumeTarget(saved: "block.3", rendered: ["block.3"]))
        XCTAssertNil(ChapterReadingPositionStore.resumeTarget(saved: "block.9", rendered: ["cover", "block.3"]))
        // MP story-resume.js `gates`: the opening gate is remembered per run and content version.
        XCTAssertFalse(store.gateSeen(key))
        store.markGateSeen(key)
        XCTAssertTrue(store.gateSeen(key))
        XCTAssertFalse(store.gateSeen(ChapterReadingPositionStore.key(runIdentity: "run2", contentVersion: "s2", chapterID: 8)))
        XCTAssertFalse(store.gateSeen(nil))
        // MP index.js:4645-4651 / 4858: 初始状态 and the boot sweep once per run; an unknown run never shows them.
        XCTAssertTrue(store.runOnceSeen(runIdentity: nil, flag: "stats"))
        XCTAssertFalse(store.runOnceSeen(runIdentity: "run", flag: "stats"))
        store.markRunOnceSeen(runIdentity: "run", flag: "stats")
        XCTAssertTrue(store.runOnceSeen(runIdentity: "run", flag: "stats"))
        XCTAssertFalse(store.runOnceSeen(runIdentity: "run", flag: "boot"))
        XCTAssertFalse(store.runOnceSeen(runIdentity: "run2", flag: "stats"))
    }
    private func wire(_ source: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(source.utf8)) }
    private func snapshot(nodes: String) throws -> PlaySnapshot {
        let data = "{\"topicId\":9,\"mode\":1,\"playable\":true,\"registered\":true,\"nodes\":\(nodes),\"chapters\":[{\"chapterId\":8,\"name\":\"Chapter\"}]}"
        return try PlaySnapshot(scope: .topic(9), result: wire(data).decoded())
    }
}

/// MP pages/play/utils/story-narration.js and sound-prefs.js.
@MainActor final class PlayStoryNarrationTests: XCTestCase {
    private func voice(_ key: String) -> ChapterStoryVoice { ChapterStoryVoice(key: key, url: "https://media.example/\(key).m4a") }
    func testEachLineOnceInOrderNewBatchPreemptsAndDuckFlipsOnlyOnChange() {
        var started: [String] = [], halts = 0, ducks: [Bool] = []
        let queue = PlayStoryNarrationQueue(on: true, start: { started.append($0.key) }, halt: { halts += 1 }, duck: { ducks.append($0) })
        XCTAssertTrue(queue.reveal([voice("a"), voice("b")]))
        XCTAssertEqual(started, ["a"]); XCTAssertEqual(ducks, [true])
        queue.finished()
        XCTAssertEqual(started, ["a", "b"]); XCTAssertEqual(ducks, [true])
        XCTAssertFalse(queue.reveal([voice("a")]))           // read once
        queue.reveal([voice("c"), voice("d")])              // preempts b
        XCTAssertEqual(halts, 1); XCTAssertEqual(started.last, "c")
        queue.stop()
        XCTAssertNil(queue.current); XCTAssertEqual(ducks, [true, false])
        queue.finished()                                      // late end after stop: nothing
        XCTAssertEqual(started.count, 3)
    }
    /// MP wave2 (8234bf29): background pause keeps the line and queue; resume continues them; a new reveal clears it.
    func testPauseKeepsQueueAndResumeContinues() {
        var started: [String] = [], paused = 0, resumed: [String] = [], ducks: [Bool] = []
        let queue = PlayStoryNarrationQueue(on: true, start: { started.append($0.key) }, halt: {}, duck: { ducks.append($0) },
                                            pausePlayer: { paused += 1 }, resumePlayer: { resumed.append($0.key); return true })
        queue.reveal([voice("a"), voice("b")])
        queue.pause()
        XCTAssertEqual(paused, 1); XCTAssertNil(queue.current); XCTAssertEqual(queue.pausedItem?.key, "a"); XCTAssertEqual(ducks, [true, false])
        XCTAssertTrue(queue.resume())
        XCTAssertEqual(resumed, ["a"]); XCTAssertEqual(queue.current?.key, "a")
        queue.finished()
        XCTAssertEqual(started, ["a", "b"])
        queue.pause(); queue.reveal([voice("c")])
        XCTAssertNil(queue.pausedItem); XCTAssertFalse(queue.resume())
        queue.setOn(false); XCTAssertFalse(queue.resume())
    }
    func testOffStillMarksReadSoOnStartsFromTheNextLine() {
        var started: [String] = []
        let queue = PlayStoryNarrationQueue(on: false, start: { started.append($0.key) }, halt: {}, duck: { _ in })
        XCTAssertFalse(queue.reveal([voice("a")]))
        queue.setOn(true)
        XCTAssertFalse(queue.reveal([voice("a")]))
        XCTAssertTrue(queue.reveal([voice("b")]))
        XCTAssertEqual(started, ["b"])
        XCTAssertFalse(queue.reveal([ChapterStoryVoice(key: "x", url: "http://insecure/x.m4a")]))
    }
    func testSoundPreferencesPerAccountWithLegacyMusicSeed() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PlayStoryNarrationTests"))
        defaults.removePersistentDomain(forName: "PlayStoryNarrationTests")
        defaults.set(false, forKey: PlatformBGMPreference.storageKey)
        let first = PlaySoundPreferences.read(member: "cn:7", defaults: defaults)
        XCTAssertTrue(first.voiceOn); XCTAssertFalse(first.musicOn)
        XCTAssertEqual(defaults.object(forKey: "play.musicOn.cn:7") as? Bool, false)
        PlaySoundPreferences.write(member: "cn:7", music: false, on: false, defaults: defaults)
        XCTAssertFalse(PlaySoundPreferences.read(member: "cn:7", defaults: defaults).voiceOn)
        XCTAssertTrue(PlaySoundPreferences.read(member: "cn:8", defaults: defaults).voiceOn)
    }
    func testTextBlockVoiceHangsOnItsFirstParagraphWithChapterKey() throws {
        let block = try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"type":"text","key":"k1","content":"一\n二","voice":"https://m.example/v.m4a"}"#.utf8))
        let voice = try XCTUnwrap(ChapterStoryVoice(block: block, chapterID: 8))
        XCTAssertEqual(voice.key, "8|k1")
        XCTAssertNil(ChapterStoryVoice(block: try JSONDecoder().decode(PlayWireValue.self, from: Data(#"{"type":"text","voice":"ftp://x"}"#.utf8)), chapterID: 8))
    }
}

/// MP pages/play/utils/story-scene.js.
final class PlayStorySceneTests: XCTestCase {
    func testSceneForAtmosphereAndDreamAndBlend() {
        XCTAssertEqual(PlayStoryScene.scene(for: nil, inDream: false), .city)
        XCTAssertEqual(PlayStoryScene.scene(for: .blue, inDream: false), .hush)
        XCTAssertEqual(PlayStoryScene.scene(for: .yellow, inDream: false), .afternoon)
        XCTAssertEqual(PlayStoryScene.scene(for: .white, inDream: true), .awake)
        XCTAssertEqual(PlayStoryScene.blend(PlayStoryScene.city.params, PlayStoryScene.office.params, 1), PlayStoryScene.office.params)
        XCTAssertEqual(PlayStoryScene.blend(PlayStoryScene.city.params, PlayStoryScene.office.params, 0), PlayStoryScene.city.params)
        XCTAssertEqual(PlayStoryScene.afternoon.params.density, 0.95)
    }
}

/// MP pages/play/utils/npc-figure.js.
final class PlayNPCFigureTests: XCTestCase {
    func testFigureProjectsCullsAndSortsWithinBounds() {
        let front = PlayNPCFigure.faces(degrees: 0, width: 200, height: 260)
        XCTAssertFalse(front.isEmpty)
        XCTAssertLessThan(front.count, PlayNPCFigure.model.faces.count)       // back faces culled
        XCTAssertTrue(front.allSatisfy { (0.26...1).contains($0.shade) })
        XCTAssertTrue(front.allSatisfy { $0.points.allSatisfy { (0...200).contains($0.x) && (0...260).contains($0.y) } })
        XCTAssertNotEqual(front.map(\.shade), PlayNPCFigure.faces(degrees: 38, width: 200, height: 260).map(\.shade))
    }
}

/// MP pages/play/utils/theme-look.js `resolveTransition`.
final class PlayThemeTransitionTests: XCTestCase {
    func testAutoFollowsStyleAndUnknownFallsBack() {
        XCTAssertEqual(PlayThemeLookTokens(style: "PAPER", palette: nil, neon: nil)?.transition, "PAGE")
        XCTAssertEqual(PlayThemeLookTokens(style: "CYBER", palette: nil, neon: nil, transition: "AUTO")?.transition, "SURGE")
        XCTAssertEqual(PlayThemeLookTokens(style: "SURVIVAL", palette: nil, neon: nil, transition: "curtain")?.transition, "CURTAIN")
        XCTAssertEqual(PlayThemeLookTokens(style: "STARDUST", palette: nil, neon: nil, transition: "BOGUS")?.transition, "IRIS")
        // theme-look.js:101 / :45-47: an unknown style is STARDUST; storyFont defaults to HAND.
        XCTAssertEqual(PlayThemeLookTokens(style: "NEON", palette: nil, neon: nil)?.style, "STARDUST")
        XCTAssertNil(PlayThemeLookTokens(style: nil, palette: nil, neon: nil))
        XCTAssertEqual(PlayThemeLookTokens(style: "PAPER", palette: nil, neon: nil)?.storyFont, "HAND")
        XCTAssertEqual(PlayThemeLookTokens(style: "PAPER", palette: nil, neon: nil, storyFont: "kai")?.storyFont, "KAI")
    }

    private struct Holder: Decodable {
        let look: PlayThemeLookTokens?
        enum Key: String, CodingKey { case look }
        init(from decoder: Decoder) throws {
            look = PlayThemeLookTokens.read(try decoder.container(keyedBy: Key.self), .look)
        }
    }
    private func decode(_ json: String) throws -> PlayThemeLookTokens? {
        try JSONDecoder().decode(Holder.self, from: Data(json.utf8)).look
    }

    /// theme-look.js:99-101: a look without `style` is STARDUST; play-look.js:55-57: no palette stays unset.
    func testLookWithoutStyleIsStardustAndPaletteStaysUnset() throws {
        let red = try XCTUnwrap(decode(#"{"look":{"palette":"RED"}}"#))
        XCTAssertEqual(red.style, "STARDUST")
        XCTAssertEqual(red.palette, "RED")
        let paper = try XCTUnwrap(decode(#"{"look":"{\"style\":\"PAPER\"}"}"#))
        XCTAssertEqual(paper.style, "PAPER")
        XCTAssertNil(paper.palette)
        XCTAssertNil(PlayThemeLookTokens(style: "PAPER", palette: "PURPLE", neon: nil)?.palette)
        XCTAssertNil(try decode(#"{}"#))
        XCTAssertNil(try decode(#"{"look":""}"#))
    }
}
