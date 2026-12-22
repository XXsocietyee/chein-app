import XCTest
@testable import Questify

final class StudioKitWordsTests: XCTestCase {
    private func board(
        _ kind: String,
        cards: [String] = []
    ) -> StudioKitBoard {
        StudioKitBoard(
            kind: kind,
            cards: cards,
            prompt: "故事中的任务",
            number: 0,
            challengeId: UUID()
        )
    }

    private func cards(_ count: Int) -> [String] {
        (0..<count).map { "展示内容\($0 + 1)" }
    }

    func testAllNineKindsAreRecognized() {
        let cases: [(StudioKitWordsKind, [String])] = [
            (.qa, cards(3)),
            (.trueFalse, ["钟声已经响起", "钟声尚未响起"]),
            (.branch, cards(4)),
            (.predict, cards(8)),
            (.profile, cards(6)),
            (.estimate, ["米"]),
            (.typeIn, []),
            (.note, []),
            (.diyName, [])
        ]

        XCTAssertEqual(StudioKitWordsKind.allCases.count, 9)

        for (kind, contents) in cases {
            let item = board(kind.rawValue, cards: contents)
            XCTAssertEqual(StudioKitWordsKind(board: item), kind)
        }
    }

    func testChoiceCardCountBoundaries() {
        let cases: [(StudioKitWordsKind, ClosedRange<Int>)] = [
            (.qa, 2...8),
            (.trueFalse, 2...2),
            (.branch, 2...4),
            (.predict, 2...8),
            (.profile, 2...6)
        ]

        for (kind, allowed) in cases {
            for count in 0...10 {
                let item = board(kind.rawValue, cards: cards(count))

                XCTAssertEqual(
                    StudioKitWordsKind(board: item) != nil,
                    allowed.contains(count),
                    "\(kind.rawValue) 的卡片数量为 \(count)"
                )
            }
        }
    }

    func testInvalidBoardsFailClosed() {
        let invalidBoards = [
            board("unknown", cards: cards(2)),
            board("QA", cards: cards(2)),
            board("qa", cards: ["甲", ""]),
            board("qa", cards: ["甲", " \t　"]),
            board("branch", cards: ["甲", "乙\n丙"]),
            board("predict", cards: ["甲", "乙\r丙"]),
            board("profile", cards: ["甲", "乙\u{2028}丙"]),
            board("estimate"),
            board("estimate", cards: [""]),
            board("estimate", cards: ["   "]),
            board("estimate", cards: ["米", "千米"]),
            board("typeIn", cards: ["额外内容"]),
            board("note", cards: ["额外内容"]),
            board("diyName", cards: ["额外内容"])
        ]

        for item in invalidBoards {
            XCTAssertNil(StudioKitWordsKind(board: item))

            var draft = StudioKitWordsDraft()
            draft.input = "123"
            draft.select(0, on: item)
            draft.showProfile(1, on: item)
            draft.lockPrediction(on: item)
            draft.beginReview(on: item)

            XCTAssertNil(draft.selectedIndex)
            XCTAssertEqual(draft.profileIndex, 0)
            XCTAssertEqual(draft.stage, .editing)
            XCTAssertNil(draft.submission(for: item))
        }
    }

    func testNothingIsSubmittedWithoutPlayerAction() {
        let items = [
            board("qa", cards: cards(2)),
            board("trueFalse", cards: cards(2)),
            board("branch", cards: cards(2)),
            board("predict", cards: cards(2)),
            board("profile", cards: cards(2)),
            board("estimate", cards: ["步"]),
            board("typeIn"),
            board("note"),
            board("diyName")
        ]

        for item in items {
            let draft = StudioKitWordsDraft()

            XCTAssertNil(draft.selectedIndex)
            XCTAssertEqual(draft.stage, .editing)
            XCTAssertNil(draft.submission(for: item), item.kind)
        }
    }

    func testQAUsesOriginalZeroBasedIndices() {
        let item = board(
            "qa",
            cards: ["最后一站", "第一站", "中途站", "出发站"]
        )
        var draft = StudioKitWordsDraft()

        for index in item.cards.indices {
            draft.select(index, on: item)

            XCTAssertEqual(draft.selectedIndex, index)
            XCTAssertEqual(draft.submission(for: item), [String(index)])
        }

        draft.select(0, on: item)
        XCTAssertEqual(draft.submission(for: item), ["0"])
    }

    func testSelectionNeverUsesDisplayTextAsPayload() {
        let item = board("qa", cards: ["7", "0", "2", "1"])
        var draft = StudioKitWordsDraft()

        draft.select(1, on: item)
        XCTAssertEqual(draft.submission(for: item), ["1"])

        draft.select(3, on: item)
        XCTAssertEqual(draft.submission(for: item), ["3"])
    }

    func testTrueFalsePreservesAuthorOrder() {
        let item = board(
            "trueFalse",
            cards: ["门没有打开", "门已经打开"]
        )
        var draft = StudioKitWordsDraft()

        draft.select(0, on: item)
        XCTAssertEqual(draft.submission(for: item), ["0"])

        draft.select(1, on: item)
        XCTAssertEqual(draft.submission(for: item), ["1"])
    }

    func testBranchCanBeChangedBeforeConfirmation() {
        let item = board(
            "branch",
            cards: ["沿河前行", "穿过小巷", "回到广场", "留在原地"]
        )
        var draft = StudioKitWordsDraft()

        XCTAssertNil(draft.submission(for: item))

        draft.select(3, on: item)
        XCTAssertEqual(draft.submission(for: item), ["3"])

        draft.select(1, on: item)
        XCTAssertEqual(draft.submission(for: item), ["1"])
    }

    func testInvalidIndicesCannotReplaceValidSelection() {
        let item = board("qa", cards: cards(3))
        var draft = StudioKitWordsDraft()

        for index in [-1, 3, Int.min, Int.max] {
            draft.select(index, on: item)
            XCTAssertNil(draft.selectedIndex)
            XCTAssertNil(draft.submission(for: item))
        }

        draft.select(2, on: item)

        for index in [-1, 3, Int.min, Int.max] {
            draft.select(index, on: item)
            XCTAssertEqual(draft.selectedIndex, 2)
            XCTAssertEqual(draft.submission(for: item), ["2"])
        }

        let shorterBoard = board("qa", cards: cards(2))
        XCTAssertNil(draft.submission(for: shorterBoard))
    }

    func testPredictionRequiresExplicitLockAndCanBeRetried() {
        let item = board("predict", cards: cards(8))
        var draft = StudioKitWordsDraft()

        draft.lockPrediction(on: item)
        XCTAssertEqual(draft.stage, .editing)
        XCTAssertNil(draft.submission(for: item))

        draft.select(7, on: item)
        XCTAssertNil(draft.submission(for: item))

        draft.lockPrediction(on: item)
        XCTAssertEqual(draft.stage, .predictionLocked)
        XCTAssertEqual(draft.submission(for: item), ["7"])

        draft.select(2, on: item)
        XCTAssertEqual(draft.selectedIndex, 7)
        XCTAssertEqual(draft.submission(for: item), ["7"])

        draft.resumeEditing()
        XCTAssertEqual(draft.stage, .editing)
        XCTAssertNil(draft.submission(for: item))

        draft.select(2, on: item)
        XCTAssertNil(draft.submission(for: item))

        draft.lockPrediction(on: item)
        XCTAssertEqual(draft.submission(for: item), ["2"])
    }

    func testPredictionLockCannotBeAppliedToOrdinaryQuestions() {
        let item = board("qa", cards: cards(2))
        var draft = StudioKitWordsDraft()

        draft.select(1, on: item)
        draft.lockPrediction(on: item)

        XCTAssertEqual(draft.stage, .editing)
        XCTAssertEqual(draft.submission(for: item), ["1"])
    }

    func testProfileBrowsingDoesNotSelectAnIdentity() {
        let item = board("profile", cards: cards(6))
        var draft = StudioKitWordsDraft()

        XCTAssertEqual(draft.profileIndex, 0)
        XCTAssertNil(draft.submission(for: item))

        draft.showProfile(5, on: item)
        XCTAssertEqual(draft.profileIndex, 5)
        XCTAssertNil(draft.selectedIndex)
        XCTAssertNil(draft.submission(for: item))

        draft.select(0, on: item)
        XCTAssertNil(draft.selectedIndex)

        draft.select(5, on: item)
        XCTAssertEqual(draft.submission(for: item), ["5"])

        draft.showProfile(4, on: item)
        XCTAssertEqual(draft.profileIndex, 4)
        XCTAssertNil(draft.selectedIndex)
        XCTAssertNil(draft.submission(for: item))

        draft.select(4, on: item)
        XCTAssertEqual(draft.submission(for: item), ["4"])
    }

    func testProfileNavigationDefendsAgainstInvalidIndices() {
        let item = board("profile", cards: cards(2))
        var draft = StudioKitWordsDraft()

        draft.select(0, on: item)

        for index in [-1, 0, 2, Int.min, Int.max] {
            draft.showProfile(index, on: item)

            XCTAssertEqual(draft.profileIndex, 0)
            XCTAssertEqual(draft.submission(for: item), ["0"])
        }

        draft.showProfile(1, on: item)
        XCTAssertEqual(draft.profileIndex, 1)
        XCTAssertNil(draft.submission(for: item))
    }

    func testEstimateCanonicalizesDecimalIntegers() {
        let item = board("estimate", cards: ["米"])
        let cases = [
            ("0", "0"),
            ("000000", "0"),
            ("000042", "42"),
            ("7", "7"),
            ("999999", "999999"),
            ("000999999", "999999")
        ]

        for (raw, expected) in cases {
            var draft = StudioKitWordsDraft()
            draft.input = raw

            XCTAssertEqual(
                StudioKitWordsKind.estimate.normalizedInput(raw),
                expected
            )
            XCTAssertEqual(draft.submission(for: item), [expected])
        }
    }

    func testEstimateRejectsInvalidNumbersAndOverflow() {
        let item = board("estimate", cards: ["步"])
        let invalid = [
            "",
            " ",
            " 42",
            "42 ",
            "-1",
            "+1",
            "1.0",
            "1,000",
            "1e3",
            "12\n",
            "１２",
            "42步",
            "1000000",
            "999999999999999999999999999999999999",
            String(repeating: "9", count: 1_000)
        ]

        for value in invalid {
            var draft = StudioKitWordsDraft()
            draft.input = value

            XCTAssertNil(StudioKitWordsKind.estimate.normalizedInput(value))
            XCTAssertNil(draft.submission(for: item))
        }
    }

    func testTypeInTrimsOnlyOuterWhitespaceAndPreservesContent() {
        let item = board("typeIn")
        var draft = StudioKitWordsDraft()

        draft.input = " \t　城  瘾  Questify　 "
        XCTAssertEqual(draft.submission(for: item), ["城  瘾  Questify"])

        draft.input = "  00042  "
        XCTAssertEqual(draft.submission(for: item), ["00042"])

        draft.input = "灯塔🌃"
        XCTAssertEqual(draft.submission(for: item), ["灯塔🌃"])
    }

    func testTypeInUsesNormalizedUnicodeScalarLength() {
        let item = board("typeIn")
        var draft = StudioKitWordsDraft()
        let character = "🌃"

        for invalid in ["甲|乙", "甲|\u{301}乙", "甲\t乙", "甲\u{200D}乙", "甲\u{0}乙", String(repeating: "🇨🇳", count: 41)] {
            draft.input = invalid
            XCTAssertNil(draft.submission(for: item))
        }

        draft.input = String(repeating: "e\u{301}", count: 80)
        XCTAssertEqual(draft.submission(for: item)?.first?.unicodeScalars.count, 80)
        draft.input = "甲\u{A0}乙"
        XCTAssertEqual(draft.submission(for: item), ["甲 乙"])

        let maximum = String(repeating: character, count: 80)
        draft.input = "  \(maximum)  "
        XCTAssertEqual(draft.submission(for: item), [maximum])

        draft.input = maximum + character
        XCTAssertNil(draft.submission(for: item))

        draft.input = "字"
        XCTAssertEqual(draft.submission(for: item), ["字"])
    }

    func testSingleLineInputsRejectAllNewlineForms() {
        let separators = [
            "\n",
            "\r",
            "\r\n",
            "\u{000B}",
            "\u{000C}",
            "\u{0085}",
            "\u{2028}",
            "\u{2029}"
        ]

        for kind in [StudioKitWordsKind.typeIn, .diyName] {
            let item = board(kind.rawValue)

            for separator in separators {
                for value in [
                    "甲\(separator)乙",
                    "\(separator)甲",
                    "甲\(separator)"
                ] {
                    var draft = StudioKitWordsDraft()
                    draft.input = value
                    draft.beginReview(on: item)

                    XCTAssertNil(kind.normalizedInput(value))
                    XCTAssertNil(draft.submission(for: item))
                    XCTAssertEqual(draft.stage, .editing)
                }
            }
        }
    }

    func testBlankTextCannotProduceAnySubmission() {
        for kind in [
            StudioKitWordsKind.typeIn,
            .note,
            .diyName
        ] {
            let item = board(kind.rawValue)

            for value in ["", "   ", "\t", "　", "\n \r\n", "\u{00A0}"] {
                var draft = StudioKitWordsDraft()
                draft.input = value
                draft.beginReview(on: item)

                XCTAssertNil(kind.normalizedInput(value))
                XCTAssertNil(draft.submission(for: item))
                XCTAssertEqual(draft.stage, .editing)
            }
        }
    }

    func testNoteRequiresReviewAndSubmitsOnlySealedMarker() {
        let item = board("note")
        var draft = StudioKitWordsDraft()
        let text = "  写给未来的旅人：\n请记得桥边的灯。\n  "

        draft.input = text
        XCTAssertNil(draft.submission(for: item))

        draft.beginReview(on: item)

        XCTAssertEqual(draft.stage, .reviewing)
        XCTAssertEqual(draft.input, text)
        XCTAssertEqual(
            StudioKitWordsKind.note.normalizedInput(draft.input),
            "写给未来的旅人：\n请记得桥边的灯。"
        )
        XCTAssertEqual(draft.submission(for: item), ["sealed"])
        XCTAssertFalse(draft.submission(for: item)?.contains(text) ?? true)

        draft.resumeEditing()
        XCTAssertEqual(draft.input, text)
        XCTAssertNil(draft.submission(for: item))

        draft.input = "改写后的短笺"
        draft.beginReview(on: item)
        XCTAssertEqual(draft.submission(for: item), ["sealed"])
    }

    func testNoteLengthLimitsAndEditingInvalidateReview() {
        let item = board("note")
        var draft = StudioKitWordsDraft()

        draft.input = String(repeating: "笺", count: 160)
        draft.beginReview(on: item)
        XCTAssertEqual(draft.submission(for: item), ["sealed"])

        draft.input.append("字")
        XCTAssertEqual(draft.stage, .editing)
        XCTAssertNil(draft.submission(for: item))

        draft.beginReview(on: item)
        XCTAssertEqual(draft.stage, .editing)
        XCTAssertNil(draft.submission(for: item))

        draft.input = "灯"
        draft.beginReview(on: item)
        XCTAssertEqual(draft.submission(for: item), ["sealed"])
    }

    func testDiyNameRequiresNameplateAndNeverSendsTheName() {
        let item = board("diyName")
        var draft = StudioKitWordsDraft()
        let name = "  雾港巡夜人  "

        draft.input = name
        XCTAssertNil(draft.submission(for: item))

        draft.beginReview(on: item)

        XCTAssertEqual(draft.stage, .reviewing)
        XCTAssertEqual(
            StudioKitWordsKind.diyName.normalizedInput(draft.input),
            "雾港巡夜人"
        )
        XCTAssertEqual(draft.submission(for: item), ["named"])

        draft.resumeEditing()
        XCTAssertNil(draft.submission(for: item))
        XCTAssertEqual(draft.input, name)

        draft.input = "纸船"
        draft.beginReview(on: item)
        XCTAssertEqual(draft.submission(for: item), ["named"])

        draft.input = "星轨"
        XCTAssertEqual(draft.stage, .editing)
        XCTAssertNil(draft.submission(for: item))
    }

    func testDiyNameLengthBoundaries() {
        let item = board("diyName")
        var draft = StudioKitWordsDraft()

        for count in [1, 12] {
            draft.input = String(repeating: "灯", count: count)
            draft.beginReview(on: item)

            XCTAssertEqual(draft.stage, .reviewing)
            XCTAssertEqual(draft.submission(for: item), ["named"])

            draft.resumeEditing()
        }

        draft.input = String(repeating: "灯", count: 13)
        draft.beginReview(on: item)

        XCTAssertEqual(draft.stage, .editing)
        XCTAssertNil(draft.submission(for: item))
    }

    func testReviewCannotBypassRequiredInputOrSelection() {
        let items = [
            board("qa", cards: cards(2)),
            board("trueFalse", cards: cards(2)),
            board("branch", cards: cards(2)),
            board("predict", cards: cards(2)),
            board("profile", cards: cards(2))
        ]

        for item in items {
            var draft = StudioKitWordsDraft()
            draft.input = "任意文字"
            draft.beginReview(on: item)

            XCTAssertEqual(draft.stage, .editing)
            XCTAssertNil(draft.submission(for: item))
        }

        let estimate = board("estimate", cards: ["米"])
        var draft = StudioKitWordsDraft()

        draft.select(0, on: estimate)
        XCTAssertNil(draft.selectedIndex)
        XCTAssertNil(draft.submission(for: estimate))
    }

    func testClearRemovesPrivateContentAndAllInteractionState() {
        let note = board("note")
        let name = board("diyName")
        let answer = board("typeIn")

        for item in [note, name, answer] {
            var draft = StudioKitWordsDraft()
            draft.input = "故事里的秘密"
            draft.beginReview(on: item)

            XCTAssertNotNil(draft.submission(for: item))

            draft.clear()

            XCTAssertTrue(draft.input.isEmpty)
            XCTAssertNil(draft.selectedIndex)
            XCTAssertEqual(draft.profileIndex, 0)
            XCTAssertEqual(draft.stage, .editing)
            XCTAssertNil(draft.submission(for: item))
        }

        let prediction = board("predict", cards: cards(3))
        var draft = StudioKitWordsDraft()

        draft.select(2, on: prediction)
        draft.lockPrediction(on: prediction)
        draft.clear()

        XCTAssertEqual(draft.stage, .editing)
        XCTAssertNil(draft.selectedIndex)
        XCTAssertNil(draft.submission(for: prediction))

        let profile = board("profile", cards: cards(4))
        draft.showProfile(3, on: profile)
        draft.select(3, on: profile)
        draft.clear()

        XCTAssertEqual(draft.profileIndex, 0)
        XCTAssertNil(draft.submission(for: profile))
    }

    func testSubmissionDoesNotConsumeDraftAndAllowsRetry() {
        let item = board("typeIn")
        var draft = StudioKitWordsDraft()

        draft.input = "第一次作答"

        XCTAssertEqual(draft.submission(for: item), ["第一次作答"])
        XCTAssertEqual(draft.submission(for: item), ["第一次作答"])

        draft.input = "重新作答"
        XCTAssertEqual(draft.submission(for: item), ["重新作答"])

        let note = board("note")
        draft.clear()
        draft.input = "重新封存的故事"
        draft.beginReview(on: note)

        XCTAssertEqual(draft.submission(for: note), ["sealed"])
        XCTAssertEqual(draft.submission(for: note), ["sealed"])
        XCTAssertEqual(draft.stage, .reviewing)
    }
}
