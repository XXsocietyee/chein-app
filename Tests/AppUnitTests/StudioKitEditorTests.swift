import XCTest
#if DEBUG
import CoreImage
#endif
@testable import Questify

final class StudioKitEditorTests: XCTestCase {
    @MainActor
    func testMaterialPreviewOnlyOffersSixVisualAndTwoPlaybackGames() async throws {
        let visual: Set<StudioKitEditorKind> = [.imageGuess, .jigsaw, .scratchCard, .hiddenObject, .bingo, .hangman]
        for kind in StudioKitEditorKind.allCases {
            let value = kind.definition.example
            let session = StudioKitEditorSession(value)
            let label = kind.rawValue
            if !visual.contains(kind) && kind != .mixer && kind != .musicCorner {
                XCTAssertNil(StudioKitEditorPreview.medium(for: kind), label)
                XCTAssertThrowsError(try StudioKitEditorPreview(session: session, source: value, prompt: "听或看"), label)
                continue
            }
            let preview = try StudioKitEditorPreview(session: session, source: value, prompt: "听或看")
            XCTAssertEqual(preview.board.kind, label)
            XCTAssertTrue(StudioKitProjection.valid(preview.board, prompt: "听或看"), label)
            if visual.contains(kind) {
                XCTAssertEqual(preview.medium, .visual)
                XCTAssertNotNil(StudioKitVisualGame(board: preview.board), label)
            } else {
                XCTAssertEqual(preview.medium, .audio)
                XCTAssertEqual(StudioKitRhythmGame(preview.board), kind == .mixer ? .mixer : .musicCorner)
            }
            if kind != .mixer { XCTAssertTrue(preview.levels.isEmpty, label) }
        }
    }

    @MainActor
    func testUnappliedPreviewUsesEditedIconAndMixWithoutChangingTheSource() async throws {
        let puzzle = StudioKitEditorKind.jigsaw.definition.example
        var visual = StudioKitEditorSession(puzzle)
        visual.draft?.icon = "bell"
        let before = visual
        let first = try StudioKitEditorPreview(session: visual, source: puzzle, prompt: "")
        XCTAssertEqual(StudioKitVisualGame(board: first.board)?.kind, .jigsaw(.bell))
        XCTAssertEqual(visual, before)
        XCTAssertTrue(visual.hasChanges)
        XCTAssertThrowsError(try StudioKitEditorPreview(session: visual, source: .init("jigsaw", "key"), prompt: "拼图"))

        let mix = StudioKitEditorKind.mixer.definition.example
        var audio = StudioKitEditorSession(mix)
        audio.draft?.rows[0].detail = "0"
        let sound = try StudioKitEditorPreview(session: audio, source: mix, prompt: "听一听")
        XCTAssertEqual(sound.levels, [0, 1, 3])
        let wave = try XCTUnwrap(StudioKitRhythmScore.waveData(levels: sound.levels))
        let original = try XCTUnwrap(StudioKitRhythmScore.waveData(levels: [2, 1, 3]))
        XCTAssertNotEqual(wave, original)
        XCTAssertEqual(audio.original, mix)
        XCTAssertTrue(audio.hasChanges)
        audio.draft?.rows[1].detail = "0"
        audio.draft?.rows[2].detail = "0"
        let silent = try StudioKitEditorPreview(session: audio, source: mix, prompt: "听一听")
        XCTAssertNotEqual(sound.id, silent.id)
        XCTAssertNil(StudioKitRhythmScore.waveData(levels: silent.levels))
        audio.draft?.rows[0].detail = "4"
        XCTAssertThrowsError(try StudioKitEditorPreview(session: audio, source: mix, prompt: "听一听"))
    }

    @MainActor
    func testUnappliedKitDraftRequiresConfirmationBeforeLeaving() async throws {
        let kind = try XCTUnwrap(StudioKitEditorKind.allCases.first)
        var session = StudioKitEditorSession(StudioKitEditorValue("", "", ""))
        XCTAssertTrue(session.choose(kind, confirmed: false))

        for exit in [StudioSceneEditorState.Exit.back, .game(.fork)] {
            var editor = StudioSceneEditorState()
            editor.working = session
            XCTAssertTrue(editor.hasUnappliedChanges)
            XCTAssertFalse(editor.requestExit(.game(.kit), from: .kit))
            XCTAssertNil(editor.pendingExit)

            XCTAssertFalse(editor.requestExit(exit, from: .kit))
            XCTAssertEqual(editor.pendingExit, exit)
            editor.cancelExit()
            XCTAssertNil(editor.pendingExit)
            XCTAssertTrue(editor.working == session)

            XCTAssertFalse(editor.requestExit(exit, from: .kit))
            XCTAssertTrue(editor.requestExit(exit, from: .kit, discarding: true))
            XCTAssertNil(editor.working)
            XCTAssertNil(editor.pendingExit)
        }
    }

    @MainActor
    func testUnchangedKitDraftAllowsLeavingWithoutConfirmation() async {
        var editor = StudioSceneEditorState()
        editor.working = StudioKitEditorSession(StudioKitEditorValue("", "", ""))
        XCTAssertFalse(editor.hasUnappliedChanges)
        XCTAssertTrue(editor.requestExit(.back, from: .kit))
        XCTAssertTrue(editor.requestExit(.game(.fork), from: .kit))
        XCTAssertNil(editor.pendingExit)
    }

    #if DEBUG
    @MainActor
    func testScanQRCodePNGContainsOnlySpecifiedCode() throws {
        let value = StudioKitEditorKind.scan.definition.example
        let qr = try XCTUnwrap(StudioKitScanQRCode(value))
        let image = try XCTUnwrap(CIImage(data: qr.png))
        let detector = try XCTUnwrap(CIDetector(
            ofType: CIDetectorTypeQRCode,
            context: nil,
            options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]
        ))
        let messages = detector.features(in: image).compactMap {
            ($0 as? CIQRCodeFeature)?.messageString
        }
        XCTAssertEqual(messages, ["CHEIN-RIVER7"])
    }

    @MainActor
    func testScanQRCodeRejectsInvalidConfigurations() {
        let cards = "蓝色标记\n绿色标记"
        for code in ["RIVER7", "CHEIN-AB", "CHEIN-abc", "CHEIN-" + String(repeating: "A", count: 25)] {
            let value = StudioKitEditorValue("scan", cards, "\(code)|蓝色标记")
            XCTAssertNil(StudioKitScanQRCode(value))
        }
        XCTAssertNil(StudioKitScanQRCode(StudioKitEditorValue(
            "scan", cards, "CHEIN-RIVER7|红色标记"
        )))
        XCTAssertNil(StudioKitScanQRCode(StudioKitEditorKind.photoCheck.definition.example))
    }
    #endif

    private func example(
        _ kind: StudioKitEditorKind,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> StudioKitEditorDraft {
        try XCTUnwrap(
            StudioKitEditorDraft(reading: kind.definition.example),
            "样例无法还原，玩法 \(kind.rawValue)",
            file: file,
            line: line
        )
    }

    private func assertRejected(
        _ draft: StudioKitEditorDraft,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(
            try draft.encoded(),
            "应拒绝不合法配置，玩法 \(draft.kind.rawValue)",
            file: file,
            line: line
        ) { error in
            XCTAssertTrue(
                error is StudioKitEditorFailure,
                "应返回可展示的填写错误",
                file: file,
                line: line
            )
        }
    }

    private func assertSecret(
        _ draft: StudioKitEditorDraft,
        equals expected: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let encoded = try draft.encoded()
        XCTAssertTrue(
            encoded.b == expected,
            "保密配置合成不正确，玩法 \(draft.kind.rawValue)",
            file: file,
            line: line
        )
    }

    @MainActor
    func testCatalogExactlyMatchesSupportedKinds() async {
        let all = StudioKitEditorKind.allCases
        let grouped = StudioKitEditorGroup.allCases.flatMap(\.kinds)
        let supported = StudioKitRules.kinds

        XCTAssertEqual(all.count, 42)
        XCTAssertEqual(grouped.count, 42)
        XCTAssertEqual(Set(grouped).count, 42)
        XCTAssertEqual(Set(supported).count, 42)
        XCTAssertEqual(Set(all.map(\.rawValue)), Set(supported))
        XCTAssertEqual(Set(grouped), Set(all))
        XCTAssertEqual(Set(all.map { $0.definition.title }).count, 42)

        for kind in all {
            let spec = kind.definition
            XCTAssertFalse(spec.title.isEmpty, kind.rawValue)
            XCTAssertFalse(spec.guidance.isEmpty, kind.rawValue)
            XCTAssertEqual(spec.example.kind, kind.rawValue)
            XCTAssertTrue(spec.limits.contains(StudioKitEditorDraft(kind: kind).rows.count))
            XCTAssertTrue(spec.limits.upperBound <= 16)
        }
    }

    @MainActor
    func testEveryExamplePassesExistingRulesAndRoundTrips() async throws {
        for kind in StudioKitEditorKind.allCases {
            let original = kind.definition.example
            XCTAssertTrue(
                StudioKitRules.issue(original.kind, original.a, original.b) == nil,
                "样例未通过现有规则，玩法 \(kind.rawValue)"
            )

            let draft = try example(kind)
            let encoded = try draft.validated()
            XCTAssertTrue(
                encoded == original,
                "样例往返后发生变化，玩法 \(kind.rawValue)"
            )

            let decoded = try XCTUnwrap(
                StudioKitEditorDraft(reading: encoded),
                "无法重新读取玩法 \(kind.rawValue)"
            )
            XCTAssertTrue(
                try decoded.encoded() == original,
                "重复编解码不稳定，玩法 \(kind.rawValue)"
            )
        }
    }

    @MainActor
    func testEmptyConfigurationsForMaterialFreeKinds() async throws {
        let kinds: [StudioKitEditorKind] = [.note, .diyName, .shout, .dailySign]

        for kind in kinds {
            let draft = StudioKitEditorDraft(kind: kind)
            let result = try draft.validated()
            XCTAssertTrue(result.a.isEmpty)
            XCTAssertTrue(result.b.isEmpty)
            XCTAssertFalse(kind.definition.hasExample)
            XCTAssertTrue(draft.rows.isEmpty)
            XCTAssertNil(StudioKitEditorDraft(
                reading: StudioKitEditorValue(kind.rawValue, "旧材料", "")
            ))
            XCTAssertNil(StudioKitEditorDraft(
                reading: StudioKitEditorValue(kind.rawValue, "", "旧配置")
            ))
        }
    }

    func testBlankDraftDoesNotAutomaticallyChooseAnswers() {
        for kind in StudioKitEditorKind.allCases {
            let draft = StudioKitEditorDraft(kind: kind)
            XCTAssertFalse(draft.rows.contains(where: \.selected), kind.rawValue)
            XCTAssertFalse(draft.rows.contains(where: \.alternateSelected), kind.rawValue)
            XCTAssertTrue(draft.target.isEmpty)
            XCTAssertTrue(draft.answer.isEmpty)
            XCTAssertTrue(draft.icon.isEmpty)

            if kind.definition.layout != .empty {
                assertRejected(draft)
            }
        }
    }

    func testRowLimitsAndIdentityStayStable() {
        for kind in StudioKitEditorKind.allCases {
            var draft = StudioKitEditorDraft(kind: kind)
            let range = kind.definition.limits

            for _ in 0..<20 {
                draft.addRow()
            }
            XCTAssertEqual(draft.rows.count, range.upperBound, kind.rawValue)
            XCTAssertFalse(draft.canAdd)
            XCTAssertEqual(Set(draft.rows.map(\.id)).count, draft.rows.count)

            for _ in 0..<20 {
                if let id = draft.rows.first?.id {
                    draft.removeRow(id: id)
                }
            }

            XCTAssertEqual(draft.rows.count, range.lowerBound, kind.rawValue)
            XCTAssertFalse(draft.canRemove)

            let remainingIDs = Set(draft.rows.map(\.id))
            draft.addRow()
            if range.lowerBound < range.upperBound {
                XCTAssertEqual(draft.rows.count, range.lowerBound + 1)
                XCTAssertFalse(remainingIDs.contains(draft.rows.last?.id ?? -1))
            }
        }
    }

    func testSingleChoiceTracksEditedTextAndDeletion() throws {
        let kinds: [StudioKitEditorKind] = [
            .qa, .predict, .blindTaste, .musicCorner, .trueFalse, .hiddenObject
        ]

        for kind in kinds {
            var draft = try example(kind)
            let index = draft.rows.count - 1
            let id = draft.rows[index].id
            draft.select(id: id)
            draft.rows[index].text = "修改后的选项"
            try assertSecret(draft, equals: "修改后的选项")
            XCTAssertEqual(draft.rows.filter(\.selected).count, 1)

            if draft.canRemove {
                draft.removeRow(id: id)
                XCTAssertFalse(draft.rows.contains(where: \.selected))
                assertRejected(draft)
                draft.select(id: draft.rows[0].id)
                XCTAssertNoThrow(try draft.encoded())
            }
        }
    }

    func testSelectionNormalizationAndEmptyPublicLines() throws {
        let source = StudioKitEditorValue(
            "qa",
            "  选项甲 \r\n\r\n  选项乙  \n",
            "  选项乙 "
        )
        let draft = try XCTUnwrap(StudioKitEditorDraft(reading: source))
        XCTAssertEqual(draft.rows.count, 2)
        let value = try draft.encoded()
        XCTAssertEqual(value.a, "选项甲\n选项乙")
        XCTAssertTrue(value.b == "选项乙")
    }

    func testNFCNormalizationAndDuplicateDetection() throws {
        var draft = StudioKitEditorDraft(kind: .qa)
        draft.rows[0].text = "  e\u{301}  "
        draft.rows[1].text = "其他"
        draft.select(id: draft.rows[0].id)

        let value = try draft.encoded()
        XCTAssertTrue(Array(value.b.unicodeScalars).map(\.value) == [0xE9])
        XCTAssertTrue(value.a.hasPrefix("é\n"))

        draft.rows[1].text = "é"
        assertRejected(draft)
    }

    func testPublicScalarLengthAndUnsafeCharacters() throws {
        var draft = try example(.qa)
        draft.rows[0].text = String(repeating: "城", count: 80)
        XCTAssertNoThrow(try draft.encoded())

        let invalid = [
            "",
            "  ",
            String(repeating: "城", count: 81),
            "第一行\n第二行",
            "甲|乙",
            "甲\u{0000}乙",
            "甲\t乙",
            "甲\u{2028}乙"
        ]

        for text in invalid {
            draft.rows[0].text = text
            assertRejected(draft)
        }
    }

    func testBranchAndProfileKeepIndependentConsequences() throws {
        for kind in [StudioKitEditorKind.branch, .profile] {
            var draft = try example(kind)
            draft.rows[0].detail = "新的独立反馈"
            let result = try draft.encoded()

            XCTAssertFalse(result.a.contains("新的独立反馈"))
            XCTAssertTrue(result.b.split(separator: "\n").count == draft.rows.count)
            XCTAssertTrue(result.b.hasPrefix("新的独立反馈\n"))

            draft.rows[0].detail = String(repeating: "字", count: 300)
            XCTAssertNoThrow(try draft.encoded())

            for invalid in [
                "",
                "第一条\n第二条",
                "错误|分隔",
                String(repeating: "字", count: 301)
            ] {
                draft.rows[0].detail = invalid
                assertRejected(draft)
            }
        }
    }

    func testOutcomeCountMismatchIsNotSilentlyDiscarded() {
        let inputs = [
            StudioKitEditorValue("branch", "甲\n乙", "只有一条"),
            StudioKitEditorValue("profile", "甲\n乙", "一\n二\n三")
        ]
        for input in inputs {
            let session = StudioKitEditorSession(input)
            XCTAssertNil(session.draft)
            XCTAssertTrue(session.hasUnreadableOriginal)
            XCTAssertTrue(session.original == input)
        }
    }

    func testEstimateBoundsAndCanonicalDecimalFormat() throws {
        var draft = try example(.estimate)
        draft.target = "0"
        draft.tolerance = "999999"
        try assertSecret(draft, equals: "0|999999")

        draft.target = "999999"
        draft.tolerance = "0"
        try assertSecret(draft, equals: "999999|0")

        for invalid in [
            "", "-1", "+1", "01", "000", "1.0", "1e2",
            "１２", "1000000", "9999999999999999999999999999", "2|3"
        ] {
            draft.target = invalid
            draft.tolerance = "0"
            assertRejected(draft)

            draft.target = "1"
            draft.tolerance = invalid
            assertRejected(draft)
        }
    }

    func testShortAnswerIsSingleLineAndPrivate() throws {
        var draft = try example(.typeIn)
        draft.answer = "  一段短答  "
        let encoded = try draft.encoded()
        XCTAssertTrue(encoded.a.isEmpty)
        XCTAssertTrue(encoded.b == "一段短答")

        for invalid in ["", "双\n行", "甲|乙", String(repeating: "字", count: 81)] {
            draft.answer = invalid
            assertRejected(draft)
        }
    }

    func testCorrectOrderCanBeEditedWithoutSecretConfiguration() throws {
        for kind in [StudioKitEditorKind.sort, .silentOrder] {
            var draft = try example(kind)
            let firstID = draft.rows[0].id
            let firstText = draft.rows[0].text
            let secondText = draft.rows[1].text

            draft.moveRow(id: firstID, by: -1)
            XCTAssertEqual(draft.rows[0].id, firstID)

            draft.moveRow(id: firstID, by: 1)
            XCTAssertEqual(draft.rows[1].id, firstID)
            let result = try draft.encoded()
            XCTAssertTrue(result.a.hasPrefix("\(secondText)\n\(firstText)\n"))
            XCTAssertTrue(result.b.isEmpty)

            draft.moveRow(id: firstID, by: 2)
            XCTAssertEqual(draft.rows[1].id, firstID)
        }
    }

    func testMatchingCompositionAndCrossColumnUniqueness() throws {
        var draft = StudioKitEditorDraft(kind: .match)
        draft.rows[0].text = "甲"
        draft.rows[0].detail = "一"
        draft.rows[1].text = "乙"
        draft.rows[1].detail = "二"

        let result = try draft.encoded()
        XCTAssertTrue(result.a == "甲|一\n乙|二")
        XCTAssertTrue(result.b.isEmpty)

        draft.rows[1].detail = "甲"
        assertRejected(draft)
        draft.rows[1].detail = "一"
        assertRejected(draft)
        draft.rows[1].detail = "二|三"
        assertRejected(draft)
    }

    func testClassificationRequiresBothGroupsAndEveryChoice() throws {
        var draft = StudioKitEditorDraft(kind: .classify)
        draft.rows[0].text = "物件一"
        draft.rows[1].text = "物件二"

        assertRejected(draft)
        draft.rows[0].detail = "甲"
        draft.rows[1].detail = "甲"
        assertRejected(draft)

        draft.rows[1].detail = "丙"
        assertRejected(draft)

        draft.rows[1].detail = "乙"
        let value = try draft.encoded()
        XCTAssertTrue(value.a == "物件一|甲\n物件二|乙")
        XCTAssertTrue(value.b.isEmpty)
    }

    func testPairSelectionHasExactlyTwoInPublicOrder() throws {
        for kind in [StudioKitEditorKind.compare, .pricePair] {
            var draft = StudioKitEditorDraft(kind: kind)
            draft.addRow()
            draft.rows[0].text = "甲"
            draft.rows[1].text = "乙"
            draft.rows[2].text = "丙"

            draft.select(id: draft.rows[2].id)
            assertRejected(draft)

            draft.select(id: draft.rows[0].id)
            try assertSecret(draft, equals: "甲|丙")

            draft.select(id: draft.rows[1].id)
            XCTAssertEqual(draft.rows.filter(\.selected).count, 2)
            try assertSecret(draft, equals: "甲|丙")

            draft.select(id: draft.rows[0].id)
            assertRejected(draft)

            draft.select(id: draft.rows[1].id)
            try assertSecret(draft, equals: "乙|丙")
        }
    }

    func testTradeKeepsHalvesAndAllowsCrossRowSelection() throws {
        var draft = StudioKitEditorDraft(kind: .barter)
        draft.rows[0].text = "持有甲"
        draft.rows[1].text = "持有乙"
        draft.rows[0].detail = "换取甲"
        draft.rows[1].detail = "换取乙"

        draft.select(id: draft.rows[1].id)
        assertRejected(draft)
        draft.select(id: draft.rows[0].id, alternate: true)

        let result = try draft.encoded()
        XCTAssertEqual(result.a, "持有甲\n持有乙\n换取甲\n换取乙")
        XCTAssertTrue(result.b == "持有乙|换取甲")

        draft.addRow()
        draft.rows[2].text = "持有丙"
        draft.rows[2].detail = "换取丙"
        let expanded = try draft.encoded()
        XCTAssertEqual(expanded.a, "持有甲\n持有乙\n持有丙\n换取甲\n换取乙\n换取丙")
        XCTAssertTrue(expanded.b == result.b)

        draft.removeRow(id: draft.rows[0].id)
        assertRejected(draft)
        draft.select(id: draft.rows[1].id, alternate: true)
        XCTAssertNoThrow(try draft.encoded())

        draft.rows[1].detail = draft.rows[0].text
        assertRejected(draft)
    }

    func testMalformedTradeCannotMoveAnswersAcrossHalves() {
        let malformed = [
            StudioKitEditorValue("barter", "甲\n乙\n丙", "甲|丙"),
            StudioKitEditorValue("barter", "甲\n乙\n丙\n丁", "丙|甲"),
            StudioKitEditorValue("barter", "甲\n乙\n丙\n丁", "甲|乙")
        ]

        for value in malformed {
            XCTAssertNil(StudioKitEditorDraft(reading: value))
        }
    }

    func testFixedAndVariablePublicOnlyCounts() throws {
        let cases: [(StudioKitEditorKind, Int, Int)] = [
            (.coinFlip, 2, 2),
            (.diceRoll, 6, 6),
            (.random, 2, 8),
            (.scratchCard, 1, 1),
            (.bingo, 9, 9),
            (.sort, 2, 8),
            (.silentOrder, 2, 8)
        ]

        for (kind, minimum, maximum) in cases {
            var draft = StudioKitEditorDraft(kind: kind)
            XCTAssertEqual(draft.rows.count, minimum)
            for index in draft.rows.indices {
                draft.rows[index].text = "内容\(index)"
            }
            XCTAssertTrue(try draft.encoded().b.isEmpty)

            while draft.canAdd {
                draft.addRow()
                let index = draft.rows.count - 1
                draft.rows[index].text = "内容\(index)"
            }

            XCTAssertEqual(draft.rows.count, maximum)
            XCTAssertTrue(try draft.encoded().b.isEmpty)
            draft.rows.removeAll()
            assertRejected(draft)
        }
    }

    func testAllNumericTargetsRespectTheirSpecificBounds() throws {
        let cases: [(StudioKitEditorKind, Int, Int)] = [
            (.reaction, 300, 10000),
            (.ballShake, 3, 24),
            (.quietHold, 2, 15),
            (.countdown, 3, 30),
            (.stopwatch, 2, 30),
            (.slowTask, 2, 30),
            (.steps, 5, 300),
            (.walk, 10, 300),
            (.compass, 0, 359)
        ]

        for (kind, minimum, maximum) in cases {
            var draft = try example(kind)
            for valid in [minimum, maximum] {
                draft.target = String(valid)
                XCTAssertNoThrow(try draft.encoded(), kind.rawValue)
            }

            for invalid in [
                String(minimum - 1),
                String(maximum + 1),
                "+\(minimum)",
                "0\(minimum)",
                "1.5",
                "9999999999999999999999999999999",
                ""
            ] {
                draft.target = invalid
                assertRejected(draft)
            }
        }
    }

    func testImageOptionsNeverSelectIcon() throws {
        var draft = StudioKitEditorDraft(kind: .imageGuess)
        draft.rows[0].text = "第一项"
        draft.rows[1].text = "第二项"
        draft.select(id: draft.rows[1].id)
        assertRejected(draft)

        for icon in StudioKitEditorIcon.allCases {
            draft.icon = icon.rawValue
            let result = try draft.encoded()
            XCTAssertTrue(result.a.hasPrefix(icon.rawValue + "\n"))
            XCTAssertTrue(result.b == "第二项")
            XCTAssertTrue(result.b != icon.rawValue)
        }

        draft.icon = "Moon"
        assertRejected(draft)

        XCTAssertNil(StudioKitEditorDraft(
            reading: StudioKitEditorValue("imageGuess", "moon\n选项一\n选项二", "moon")
        ))
    }

    func testJigsawAllowsExactlyTenBuiltInIcons() throws {
        XCTAssertEqual(StudioKitEditorIcon.allCases.count, 10)
        var draft = StudioKitEditorDraft(kind: .jigsaw)

        for icon in StudioKitEditorIcon.allCases {
            draft.icon = icon.rawValue
            let result = try draft.encoded()
            XCTAssertEqual(result.a, icon.rawValue)
            XCTAssertTrue(result.b.isEmpty)
        }

        draft.icon = "custom"
        assertRejected(draft)

        XCTAssertNil(StudioKitEditorDraft(
            reading: StudioKitEditorValue("jigsaw", "moon\nsun", "")
        ))
    }

    func testWordBuilderSupportsRepeatedCharactersAndScalarCounting() throws {
        var draft = StudioKitEditorDraft(kind: .hangman)
        let characters = ["春", "风", "雨", "花", "🌙"]
        for index in draft.rows.indices {
            draft.rows[index].text = characters[index]
        }

        let id = draft.rows[0].id
        draft.appendCharacter(id: id)
        assertRejected(draft)
        draft.appendCharacter(id: id)
        try assertSecret(draft, equals: "春春")

        draft.appendCharacter(id: draft.rows[4].id)
        try assertSecret(draft, equals: "春春🌙")
        draft.removeLastCharacter()
        try assertSecret(draft, equals: "春春")

        draft.answer = "春海"
        assertRejected(draft)
        draft.answer = "春风"
        draft.rows[4].text = "春风"
        assertRejected(draft)
        draft.rows[4].text = "🇨🇳"
        assertRejected(draft)
        draft.rows[4].text = "春"
        assertRejected(draft)
    }

    func testWordBuilderStopsAtEightAndRejectsLongManualAnswer() throws {
        var draft = try example(.hangman)
        draft.answer = ""
        let id = draft.rows[0].id
        for _ in 0..<12 {
            draft.appendCharacter(id: id)
        }
        XCTAssertEqual(draft.answer.unicodeScalars.count, 8)
        XCTAssertNoThrow(try draft.encoded())

        draft.answer += draft.rows[0].text
        assertRejected(draft)

        draft.answer = ""
        draft.removeLastCharacter()
        XCTAssertTrue(draft.answer.isEmpty)
    }

    func testMixerMatchesTrackCountAndLevels() throws {
        var draft = StudioKitEditorDraft(kind: .mixer)
        draft.rows[0].text = "轨道甲"
        draft.rows[1].text = "轨道乙"
        draft.rows[0].detail = "0"
        draft.rows[1].detail = "3"

        try assertSecret(draft, equals: "0|3")

        for invalid in ["", "4", "-1", "01", "1|2"] {
            draft.rows[1].detail = invalid
            assertRejected(draft)
        }

        XCTAssertNil(StudioKitEditorDraft(
            reading: StudioKitEditorValue("mixer", "甲\n乙", "1|2|3")
        ))
        XCTAssertNil(StudioKitEditorDraft(
            reading: StudioKitEditorValue("mixer", "甲\n乙", "1|4")
        ))
    }

    func testTimeWindowStrictFormatAndOvernightSupport() throws {
        var draft = try example(.timeWindow)
        draft.opening = "22:00"
        draft.closing = "06:00"
        let result = try draft.encoded()
        XCTAssertTrue(result.a.hasPrefix("22:00\n06:00\n"))
        XCTAssertEqual(result.a.split(separator: "\n").count, 4)
        XCTAssertTrue(result.b == draft.rows[0].text)

        draft.opening = "00:00"
        draft.closing = "23:59"
        XCTAssertNoThrow(try draft.encoded())

        draft.closing = "00:00"
        assertRejected(draft)

        for invalid in [
            "9:00", "09:0", "24:00", "23:60", "12：30",
            "12:30:00", "-1:00", "十点", "", "０９:００"
        ] {
            draft.opening = invalid
            draft.closing = "18:00"
            assertRejected(draft)
        }
    }

    func testArchiveAnswersAlwaysReferToOneOfTwoCards() throws {
        let kinds: [StudioKitEditorKind] = [
            .steps, .walk, .photoCheck, .scan, .compass
        ]

        for kind in kinds {
            var draft = try example(kind)
            XCTAssertEqual(draft.rows.count, 2)
            XCTAssertFalse(draft.canAdd)
            XCTAssertFalse(draft.canRemove)

            draft.select(id: draft.rows[1].id)
            draft.rows[1].text = "新的档案选项"
            let result = try draft.encoded()
            XCTAssertTrue(result.b.hasSuffix("|新的档案选项"))
            XCTAssertEqual(result.a.split(separator: "\n").count, 2)

            draft.rows[0].text = draft.rows[1].text
            assertRejected(draft)
        }
    }

    func testPhotoCheckOnlyAcceptsThreeCategories() throws {
        var draft = try example(.photoCheck)
        for valid in ["0", "1", "2"] {
            draft.target = valid
            let result = try draft.encoded()
            XCTAssertTrue(result.b.hasPrefix(valid + "|"))
        }

        for invalid in ["", "3", "-1", "01", "矩形"] {
            draft.target = invalid
            assertRejected(draft)
        }
    }

    func testScanCodePrefixLengthAndAlphabet() throws {
        var draft = try example(.scan)

        for valid in ["ABC", "A09", String(repeating: "Z", count: 24)] {
            draft.target = valid
            let result = try draft.encoded()
            XCTAssertTrue(result.b.hasPrefix("CHEIN-" + valid + "|"))
            XCTAssertFalse(result.a.contains("CHEIN-" + valid))
            let decoded = try XCTUnwrap(StudioKitEditorDraft(reading: result))
            XCTAssertTrue(decoded.target == valid)
        }

        for invalid in [
            "", "AB", "abc", "A_0", "A-0", "ABC|DEF",
            "CHEIN-ABC", "中文码", "ＡＢＣ", String(repeating: "A", count: 25)
        ] {
            draft.target = invalid
            assertRejected(draft)
        }

        draft.target = "ABC"
        draft.rows[0].text = "档案 CHEIN-ABC"
        assertRejected(draft)
    }

    func testMalformedLegacyContentIsPreservedUntilExplicitReplacement() {
        let originals = [
            StudioKitEditorValue("futureKind", "旧内容", "旧配置"),
            StudioKitEditorValue("qa", "甲\n乙", "不存在"),
            StudioKitEditorValue("match", "甲|乙|丙\n丁|戊", ""),
            StudioKitEditorValue("classify", "甲|未知\n乙|甲", ""),
            StudioKitEditorValue("estimate", "件", "1|2|3"),
            StudioKitEditorValue("imageGuess", "unknown\n甲\n乙", "甲"),
            StudioKitEditorValue("scan", "甲\n乙", "BAD-CODE|甲"),
            StudioKitEditorValue("trueFalse", "甲\n乙\n丙", "甲"),
            StudioKitEditorValue("note", "", "需要保留的旧字段")
        ]

        for original in originals {
            var session = StudioKitEditorSession(original)
            XCTAssertNil(session.draft, original.kind)
            XCTAssertTrue(session.hasUnreadableOriginal)
            XCTAssertFalse(session.hasChanges)
            XCTAssertFalse(session.choose(.qa, confirmed: false))
            XCTAssertTrue(session.original == original)
            XCTAssertNil(session.draft)

            XCTAssertTrue(session.choose(.qa, confirmed: true))
            XCTAssertTrue(session.original == original)
            XCTAssertTrue(session.hasChanges)
            XCTAssertTrue(session.draft?.kind == .qa)
        }
    }

    func testFirstSelectionDoesNotRequireDiscardButSubsequentSwitchDoes() {
        var session = StudioKitEditorSession(StudioKitEditorValue(""))
        XCTAssertTrue(session.choose(.qa, confirmed: false))
        session.draft?.rows[0].text = "编辑中的选项"

        let before = session
        XCTAssertFalse(session.choose(.sort, confirmed: false))
        XCTAssertTrue(session == before)

        XCTAssertTrue(session.choose(.sort, confirmed: true))
        XCTAssertTrue(session.draft?.kind == .sort)
        XCTAssertTrue(session.draft?.rows.allSatisfy { $0.text.isEmpty } == true)
        XCTAssertTrue(session.original == StudioKitEditorValue(""))
    }

    func testSwitchingBackRestoresOriginalWithoutMutatingSource() throws {
        let original = StudioKitEditorKind.branch.definition.example
        var session = StudioKitEditorSession(original)
        let originalDraft = try XCTUnwrap(session.draft)

        session.draft?.rows[0].detail = "尚未应用的新反馈"
        let pending = session

        XCTAssertFalse(session.choose(.estimate, confirmed: false))
        XCTAssertTrue(session == pending)
        XCTAssertTrue(session.choose(.estimate, confirmed: true))
        XCTAssertTrue(session.original == original)

        XCTAssertTrue(session.choose(.branch, confirmed: true))
        XCTAssertTrue(session.draft == originalDraft)
        XCTAssertFalse(session.hasChanges)
    }

    @MainActor
    func testExamplesRequireConfirmationAndOnlyChangeDraft() async throws {
        let original = StudioKitEditorValue("qa", "甲\n乙", "乙")
        var session = StudioKitEditorSession(original)
        let before = session

        XCTAssertThrowsError(try session.useExample(confirmed: false))
        XCTAssertTrue(session == before)

        try session.useExample(confirmed: true)
        XCTAssertTrue(session.hasChanges)
        XCTAssertTrue(session.original == original)

        let result = try session.prepared(for: original)
        XCTAssertTrue(result == StudioKitEditorKind.qa.definition.example)
        XCTAssertTrue(session.original == original)
    }

    @MainActor
    func testAllAvailableExamplesCanBeLoadedThroughSession() async throws {
        for kind in StudioKitEditorKind.allCases {
            let initial = StudioKitEditorValue(kind.rawValue)
            var session = StudioKitEditorSession(initial)

            if kind.definition.hasExample {
                try session.useExample(confirmed: true)
                let result = try session.prepared(for: initial)
                XCTAssertTrue(result == kind.definition.example, kind.rawValue)
            } else {
                let before = session
                XCTAssertThrowsError(try session.useExample(confirmed: true))
                XCTAssertTrue(session == before)
            }

            XCTAssertTrue(session.original == initial)
        }
    }

    @MainActor
    func testValidationFailureKeepsDraftAndCanRetry() async throws {
        let original = StudioKitEditorKind.qa.definition.example
        var session = StudioKitEditorSession(original)
        session.draft?.rows[0].text = ""

        let invalid = session
        XCTAssertThrowsError(try session.prepared(for: original))
        XCTAssertTrue(session == invalid)
        XCTAssertTrue(session.original == original)

        session.draft?.rows[0].text = "修正后的内容"
        let fixed = try session.prepared(for: original)
        XCTAssertTrue(fixed.a.hasPrefix("修正后的内容\n"))
        XCTAssertTrue(
            StudioKitRules.issue(fixed.kind, fixed.a, fixed.b) == nil
        )
    }

    @MainActor
    func testExternalModificationBlocksStaleDraft() async throws {
        let original = StudioKitEditorKind.qa.definition.example
        var session = StudioKitEditorSession(original)
        session.draft?.rows[0].text = "本地编辑"
        let before = session

        let changedValues = [
            StudioKitEditorValue("sort", original.a, original.b),
            StudioKitEditorValue(original.kind, original.a + "\n新选项", original.b),
            StudioKitEditorValue(original.kind, original.a, "南")
        ]

        for changed in changedValues {
            XCTAssertThrowsError(try session.prepared(for: changed))
            XCTAssertTrue(session == before)
        }

        let result = try session.prepared(for: original)
        XCTAssertTrue(result.a.hasPrefix("本地编辑\n"))
    }

    func testUnknownKindAndCaseMismatchAreNotReinterpreted() {
        for kind in ["QA", "TrueFalse", "imageguess", "musiccorner", "unknown"] {
            let original = StudioKitEditorValue(kind, "甲\n乙", "甲")
            let session = StudioKitEditorSession(original)
            XCTAssertNil(session.draft)
            XCTAssertTrue(session.hasUnreadableOriginal)
            XCTAssertTrue(session.original == original)
        }
    }

    func testRemovingUnknownRowAndSelectingUnknownIDHaveNoEffect() throws {
        var draft = try example(.qa)
        let original = draft
        draft.removeRow(id: -100)
        draft.select(id: -100)
        draft.moveRow(id: -100, by: 1)
        XCTAssertTrue(draft == original)
    }
}
