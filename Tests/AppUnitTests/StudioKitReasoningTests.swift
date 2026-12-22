import XCTest
@testable import Questify

final class StudioKitReasoningTests: XCTestCase {
    private typealias Round = StudioKitReasoningRound

    private func makeBoard(
        _ kind: String,
        cards: [String]
    ) -> StudioKitBoard {
        StudioKitBoard(
            kind: kind,
            cards: cards,
            prompt: "请按题面要求操作",
            number: 0,
            challengeId: UUID()
        )
    }

    private func makeBoard(
        _ kind: String,
        count: Int
    ) -> StudioKitBoard {
        makeBoard(
            kind,
            cards: (0..<count).map { "卡片\($0)" }
        )
    }

    private func makeRound(
        _ kind: Round.Kind,
        count: Int = 4,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> Round {
        try XCTUnwrap(
            Round(board: makeBoard(kind.rawValue, count: count)),
            file: file,
            line: line
        )
    }

    // MARK: - 输入防御

    func testSupportedKindsAndCardCounts() {
        XCTAssertEqual(
            Set(Round.Kind.allCases.map(\.rawValue)),
            Set([
                "sort", "silentOrder", "match", "classify",
                "compare", "pricePair", "barter"
            ])
        )

        for kind in Round.Kind.allCases {
            for count in 0...9 {
                let round = Round(
                    board: makeBoard(kind.rawValue, count: count)
                )

                let valid: Bool
                switch kind {
                case .match, .barter:
                    valid = [4, 6, 8].contains(count)
                default:
                    valid = (2...8).contains(count)
                }

                XCTAssertEqual(
                    round != nil,
                    valid,
                    "玩法 \(kind.rawValue)，卡片数量 \(count)"
                )
            }
        }
    }

    func testRejectsUnknownKindsWithoutFallback() {
        for kind in ["", "Sort", "silentorder", "MATCH", "sort ", "unknown"] {
            XCTAssertNil(Round(board: makeBoard(kind, count: 4)))
        }
    }

    func testRejectsEmptyWhitespaceAndMultilineCards() {
        for invalid in ["", "   ", "\t", "\n", "甲\n乙", "甲\r乙", "\u{3000}"] {
            for kind in Round.Kind.allCases {
                let board = makeBoard(
                    kind.rawValue,
                    cards: ["第一张", invalid, "第三张", "第四张"]
                )
                XCTAssertNil(Round(board: board))
            }
        }
    }

    func testPreservesLiteralCardTextAndOriginalPositions() throws {
        let cards = ["# 城市", "🚲", "  街角  ", "A+B"]
        let board = makeBoard("sort", cards: cards)
        var round = try XCTUnwrap(Round(board: board))

        XCTAssertEqual(round.cards, cards)

        for index in [2, 0, 3, 1] {
            round.apply(.select(index))
        }

        XCTAssertEqual(round.submission, ["2", "0", "3", "1"])
        XCTAssertEqual(round.cards, cards)
        XCTAssertEqual(round.board, board)
    }

    func testInitialStateNeverProvidesSubmissionOrReview() throws {
        for kind in Round.Kind.allCases {
            var round = try makeRound(kind)

            XCTAssertNil(round.submission)
            XCTAssertNil(round.review)
            XCTAssertFalse(round.canReview)
            XCTAssertFalse(round.canUndo)
            XCTAssertFalse(round.canReset)

            let original = round
            round.apply(.review)
            round.apply(.undo)
            round.apply(.edit)
            round.apply(.reset)

            XCTAssertEqual(round, original)
        }
    }

    func testOutOfRangeActionsHaveNoEffect() throws {
        for kind in Round.Kind.allCases {
            var round = try makeRound(kind)
            let initial = round

            for index in [Int.min, -1, 4, 8, Int.max] {
                XCTAssertFalse(round.canSelect(index))
                round.apply(.select(index))
                round.apply(.moveUp(index))
                round.apply(.moveDown(index))
                round.apply(.assign(index, .a))
                round.apply(.assign(index, .b))
            }

            XCTAssertEqual(round, initial)
            XCTAssertNil(round.submission)
        }
    }

    func testActionsFromOtherModesAreIgnored() throws {
        for kind in Round.Kind.allCases {
            var round = try makeRound(kind)

            if kind != .classify {
                let initial = round
                round.apply(.assign(0, .a))
                XCTAssertEqual(round, initial)
            }

            if kind != .sort {
                round.apply(.select(0))
                round.apply(.select(1))
                let beforeMove = round

                round.apply(.moveUp(1))
                round.apply(.moveDown(0))

                XCTAssertEqual(round, beforeMove)
            }
        }
    }

    // MARK: - 排序

    func testSortRequiresFullPermutationAndRejectsRepeatedSelection() throws {
        var round = try makeRound(.sort)

        round.apply(.select(3))
        round.apply(.select(1))

        let partial = round
        round.apply(.select(3))

        XCTAssertEqual(round, partial)
        XCTAssertEqual(round.selection.items, [3, 1])
        XCTAssertEqual(round.remaining, [0, 2])
        XCTAssertFalse(round.canSelect(3))
        XCTAssertTrue(round.canSelect(2))
        XCTAssertNil(round.submission)

        round.apply(.select(0))
        XCTAssertNil(round.submission)

        round.apply(.select(2))
        XCTAssertEqual(round.submission, ["3", "1", "0", "2"])
        XCTAssertTrue(round.remaining.isEmpty)
        XCTAssertFalse(round.requiresReview)

        round.apply(.undo)
        XCTAssertEqual(round.selection.items, [3, 1, 0])
        XCTAssertEqual(round.remaining, [2])
        XCTAssertNil(round.submission)

        round.apply(.select(2))
        XCTAssertEqual(round.submission, ["3", "1", "0", "2"])
    }

    func testSortAdjacentMovesAndUndoPreserveOriginalIndices() throws {
        var round = try makeRound(.sort)

        for index in [2, 0, 3, 1] {
            round.apply(.select(index))
        }

        round.apply(.moveUp(3))
        XCTAssertEqual(round.submission, ["2", "3", "0", "1"])

        round.apply(.moveDown(2))
        XCTAssertEqual(round.submission, ["3", "2", "0", "1"])

        round.apply(.undo)
        XCTAssertEqual(round.submission, ["2", "3", "0", "1"])

        round.apply(.undo)
        XCTAssertEqual(round.submission, ["2", "0", "3", "1"])

        let unchanged = round
        round.apply(.moveUp(2))
        round.apply(.moveDown(1))
        round.apply(.moveUp(-1))
        round.apply(.moveDown(Int.max))
        XCTAssertEqual(round, unchanged)
    }

    func testSortAllSupportedSizesRequireEveryCard() throws {
        for count in 2...8 {
            var round = try makeRound(.sort, count: count)
            let order = Array((0..<count).reversed())

            for index in order {
                XCTAssertNil(round.submission)
                round.apply(.select(index))
            }

            XCTAssertEqual(
                round.submission,
                order.map { String($0) }
            )

            round.apply(.reset)
            XCTAssertEqual(round.remaining, Array(0..<count))
            XCTAssertNil(round.submission)
            XCTAssertFalse(round.canUndo)
        }
    }

    func testSortHistoryRemainsUsableAfterManyMoves() throws {
        var round = try makeRound(.sort, count: 2)
        round.apply(.select(0))
        round.apply(.select(1))

        for _ in 0..<100 {
            round.apply(.moveUp(1))
            round.apply(.moveDown(1))
        }

        XCTAssertEqual(round.submission, ["0", "1"])

        round.apply(.undo)
        XCTAssertEqual(round.submission, ["1", "0"])

        round.apply(.reset)
        XCTAssertNil(round.submission)
        XCTAssertFalse(round.canUndo)
        XCTAssertFalse(round.canReset)
    }

    // MARK: - 静默拼句

    func testSilentOrderRequiresExplicitReview() throws {
        let board = makeBoard(
            "silentOrder",
            cards: ["街角", "在", "相遇", "我们"]
        )
        var round = try XCTUnwrap(Round(board: board))

        round.apply(.select(3))
        round.apply(.select(1))
        round.apply(.select(0))
        round.apply(.review)

        XCTAssertNil(round.review)
        XCTAssertNil(round.submission)
        XCTAssertFalse(round.canReview)

        round.apply(.select(2))

        XCTAssertTrue(round.canReview)
        XCTAssertNil(round.submission)
        XCTAssertEqual(round.selection.items, [3, 1, 0, 2])

        round.apply(.review)

        XCTAssertEqual(round.review, .sentence("我们 在 街角 相遇"))
        XCTAssertEqual(round.submission, ["3", "1", "0", "2"])
        XCTAssertFalse(round.canReview)
        XCTAssertFalse(round.canUndo)
    }

    func testSilentOrderCanReturnAndRebuildLastSlots() throws {
        var round = try makeRound(.silentOrder)

        for index in [0, 2, 1, 3] {
            round.apply(.select(index))
        }

        round.apply(.review)
        round.apply(.edit)

        XCTAssertNil(round.review)
        XCTAssertNil(round.submission)
        XCTAssertTrue(round.canReview)

        round.apply(.undo)
        round.apply(.undo)

        XCTAssertEqual(round.selection.items, [0, 2])
        XCTAssertEqual(round.remaining, [1, 3])
        XCTAssertFalse(round.canReview)

        round.apply(.select(3))
        round.apply(.select(1))
        round.apply(.review)

        XCTAssertEqual(round.submission, ["0", "2", "3", "1"])
        XCTAssertEqual(
            round.review,
            .sentence("卡片0 卡片2 卡片3 卡片1")
        )
    }

    func testSilentOrderDoesNotAllowDuplicateSlotsOrSortingMoves() throws {
        var round = try makeRound(.silentOrder, count: 2)

        round.apply(.select(1))
        round.apply(.select(1))
        round.apply(.moveUp(1))

        XCTAssertEqual(round.selection.items, [1])
        XCTAssertFalse(round.canReview)

        round.apply(.select(0))
        round.apply(.moveDown(1))
        round.apply(.review)

        XCTAssertEqual(round.submission, ["1", "0"])
    }

    // MARK: - 配对

    func testMatchUsesOriginalRightIndicesInLeftOrder() throws {
        var round = try makeRound(.match)

        XCTAssertEqual(Array(round.leftIndices), [0, 1])
        XCTAssertEqual(Array(round.rightIndices), [2, 3])
        XCTAssertFalse(round.canSelect(2))

        round.apply(.select(2))
        XCTAssertTrue(round.selection.pairs.isEmpty)
        XCTAssertNil(round.pendingLeft)

        round.apply(.select(1))
        XCTAssertEqual(round.pendingLeft, 1)
        XCTAssertTrue(round.canSelect(2))

        round.apply(.select(2))
        XCTAssertEqual(round.selection.pairs, [1: 2])
        XCTAssertNil(round.pendingLeft)
        XCTAssertNil(round.submission)

        round.apply(.select(0))
        round.apply(.select(3))

        XCTAssertEqual(round.submission, ["3", "2"])
        XCTAssertTrue(round.unmatchedLeft.isEmpty)
        XCTAssertTrue(round.unmatchedRight.isEmpty)
    }

    func testMatchPendingSelectionCanChangeCancelAndUndo() throws {
        var round = try makeRound(.match, count: 6)

        round.apply(.select(0))
        round.apply(.select(2))
        XCTAssertEqual(round.pendingLeft, 2)

        round.apply(.select(2))
        XCTAssertNil(round.pendingLeft)
        XCTAssertFalse(round.canUndo)

        round.apply(.select(1))
        round.apply(.select(5))
        XCTAssertEqual(round.selection.pairs, [1: 5])

        round.apply(.select(0))
        round.apply(.undo)

        XCTAssertNil(round.pendingLeft)
        XCTAssertEqual(round.selection.pairs, [1: 5])

        round.apply(.undo)
        XCTAssertTrue(round.selection.pairs.isEmpty)
        XCTAssertNil(round.pendingLeft)
        XCTAssertEqual(round.unmatchedLeft, [0, 1, 2])
        XCTAssertEqual(round.unmatchedRight, [3, 4, 5])
        XCTAssertFalse(round.canUndo)
    }

    func testMatchCannotReuseEitherSide() throws {
        var round = try makeRound(.match, count: 6)

        round.apply(.select(1))
        round.apply(.select(4))

        XCTAssertFalse(round.canSelect(1))
        round.apply(.select(1))
        XCTAssertNil(round.pendingLeft)

        round.apply(.select(0))
        XCTAssertFalse(round.canSelect(4))

        let beforeInvalidSelection = round
        round.apply(.select(4))
        round.apply(.select(6))
        round.apply(.select(-1))

        XCTAssertEqual(round, beforeInvalidSelection)
        XCTAssertEqual(round.pendingLeft, 0)

        round.apply(.select(5))
        round.apply(.select(2))
        round.apply(.select(3))

        XCTAssertEqual(round.submission, ["5", "4", "3"])

        round.apply(.undo)
        XCTAssertNil(round.submission)
        XCTAssertEqual(round.unmatchedLeft, [2])
        XCTAssertEqual(round.unmatchedRight, [3])
    }

    func testMatchAllSupportedSizesAndReverseInteractionOrder() throws {
        for count in [4, 6, 8] {
            var round = try makeRound(.match, count: count)
            let half = count / 2

            for left in (0..<half).reversed() {
                XCTAssertNil(round.submission)
                round.apply(.select(left))
                round.apply(.select(count - 1 - left))
            }

            XCTAssertEqual(
                round.submission,
                (0..<half).map { String(count - 1 - $0) }
            )
        }
    }

    // MARK: - 分类

    func testClassifyRequiresAllAssignmentsAndBothBins() throws {
        var round = try makeRound(.classify, count: 3)

        round.apply(.assign(2, .a))
        round.apply(.assign(0, .a))

        XCTAssertNil(round.submission)
        XCTAssertEqual(round.count(in: .a), 2)
        XCTAssertEqual(round.count(in: .b), 0)

        round.apply(.assign(1, .a))
        XCTAssertNil(round.submission)

        round.apply(.assign(1, .b))

        XCTAssertEqual(round.submission, ["0", "1", "0"])
        XCTAssertEqual(round.count(in: .a), 2)
        XCTAssertEqual(round.count(in: .b), 1)

        round.apply(.assign(0, .b))
        XCTAssertEqual(round.submission, ["1", "1", "0"])

        round.apply(.assign(2, .b))
        XCTAssertNil(round.submission)

        round.apply(.undo)
        XCTAssertEqual(round.submission, ["1", "1", "0"])
    }

    func testClassifySameAssignmentDoesNotCreateUndoStep() throws {
        var round = try makeRound(.classify, count: 2)

        round.apply(.assign(0, .a))
        let assigned = round

        round.apply(.assign(0, .a))
        round.apply(.select(1))

        XCTAssertEqual(round, assigned)
        XCTAssertFalse(round.canSelect(1))

        round.apply(.undo)
        XCTAssertTrue(round.selection.bins.isEmpty)
        XCTAssertFalse(round.canUndo)
    }

    func testClassifyUsesOriginalOrderForEverySupportedSize() throws {
        for count in 2...8 {
            var round = try makeRound(.classify, count: count)

            for index in (0..<count).reversed() {
                let bin: Round.Bin = index.isMultiple(of: 2) ? .a : .b
                round.apply(.assign(index, bin))
            }

            XCTAssertEqual(
                round.submission,
                (0..<count).map { $0.isMultiple(of: 2) ? "0" : "1" }
            )
        }
    }

    // MARK: - 对照

    func testCompareRequiresTwoDistinctCardsAndExplicitReview() throws {
        var round = try makeRound(.compare, count: 8)

        round.apply(.select(7))
        round.apply(.review)

        XCTAssertNil(round.review)
        XCTAssertNil(round.submission)

        round.apply(.select(7))
        XCTAssertTrue(round.selection.items.isEmpty)

        round.apply(.select(7))
        round.apply(.select(2))

        XCTAssertEqual(round.selection.items, [7, 2])
        XCTAssertNil(round.submission)
        XCTAssertTrue(round.canReview)
        XCTAssertFalse(round.canSelect(4))
        XCTAssertTrue(round.canSelect(7))

        let selected = round
        round.apply(.select(4))
        XCTAssertEqual(round, selected)

        round.apply(.review)

        XCTAssertEqual(round.review, .comparison("卡片7", "卡片2"))
        XCTAssertEqual(round.submission, ["2", "7"])
    }

    func testCompareEditRequiresFreshReviewAfterReplacement() throws {
        var round = try makeRound(.compare)

        round.apply(.select(3))
        round.apply(.select(0))
        round.apply(.review)

        XCTAssertEqual(round.submission, ["0", "3"])

        round.apply(.edit)
        XCTAssertNil(round.submission)

        round.apply(.select(0))
        XCTAssertFalse(round.canReview)
        XCTAssertTrue(round.canSelect(1))

        round.apply(.select(1))
        XCTAssertNil(round.submission)

        round.apply(.review)
        XCTAssertEqual(round.review, .comparison("卡片3", "卡片1"))
        XCTAssertEqual(round.submission, ["1", "3"])
    }

    // MARK: - 物件搭配

    func testPricePairAllowsRemovalReplacementAndUndo() throws {
        var round = try makeRound(.pricePair, count: 6)

        round.apply(.select(5))
        XCTAssertNil(round.submission)

        round.apply(.select(1))
        XCTAssertEqual(round.submission, ["1", "5"])
        XCTAssertFalse(round.requiresReview)
        XCTAssertFalse(round.canSelect(3))

        round.apply(.select(3))
        XCTAssertEqual(round.selection.items, [5, 1])

        round.apply(.select(5))
        XCTAssertEqual(round.selection.items, [1])
        XCTAssertNil(round.submission)
        XCTAssertTrue(round.canSelect(3))

        round.apply(.select(3))
        XCTAssertEqual(round.submission, ["1", "3"])

        round.apply(.undo)
        XCTAssertEqual(round.selection.items, [1])
        XCTAssertNil(round.submission)

        round.apply(.undo)
        XCTAssertEqual(round.selection.items, [5, 1])
        XCTAssertEqual(round.submission, ["1", "5"])
    }

    func testPricePairTreatsCardTextAsOpaqueDisplayContent() throws {
        let board = makeBoard(
            "pricePair",
            cards: ["纪念章 30", "雨伞 8", "地图 12", "无标价的明信片"]
        )
        var round = try XCTUnwrap(Round(board: board))

        round.apply(.select(3))
        round.apply(.select(1))

        XCTAssertEqual(round.submission, ["1", "3"])
        XCTAssertEqual(round.cards, board.cards)

        round.apply(.review)
        XCTAssertNil(round.review)
        XCTAssertEqual(round.submission, ["1", "3"])
    }

    func testTwoItemModesUseAscendingNumericOriginalIndices() throws {
        for kind in [Round.Kind.compare, .pricePair] {
            for count in 2...8 {
                for first in 0..<count {
                    for second in 0..<count where first != second {
                        var round = try makeRound(kind, count: count)

                        round.apply(.select(first))
                        XCTAssertNil(round.submission)

                        round.apply(.select(second))

                        if kind == .compare {
                            XCTAssertNil(round.submission)
                            round.apply(.review)
                        }

                        XCTAssertEqual(
                            round.submission,
                            [min(first, second), max(first, second)].map {
                                String($0)
                            }
                        )
                    }
                }
            }
        }
    }

    // MARK: - 物物交换

    func testBarterRequiresOneItemFromEachSideAndReview() throws {
        var round = try makeRound(.barter, count: 6)

        round.apply(.select(5))
        round.apply(.select(4))

        XCTAssertNil(round.selection.owned)
        XCTAssertEqual(round.selection.wanted, 4)
        XCTAssertFalse(round.canReview)

        round.apply(.review)
        XCTAssertNil(round.review)

        round.apply(.select(0))
        round.apply(.select(2))

        XCTAssertEqual(round.selection.owned, 2)
        XCTAssertEqual(round.selection.wanted, 4)
        XCTAssertTrue(round.canReview)
        XCTAssertNil(round.submission)

        round.apply(.review)

        XCTAssertEqual(round.review, .exchange("卡片2", "卡片4"))
        XCTAssertEqual(round.submission, ["2", "4"])
    }

    func testBarterDeselectUndoAndChangeAfterReview() throws {
        var round = try makeRound(.barter)

        round.apply(.select(1))
        round.apply(.select(3))
        round.apply(.select(1))

        XCTAssertNil(round.selection.owned)
        XCTAssertEqual(round.selection.wanted, 3)
        XCTAssertFalse(round.canReview)

        round.apply(.undo)
        XCTAssertEqual(round.selection.owned, 1)
        XCTAssertTrue(round.canReview)

        round.apply(.review)
        XCTAssertEqual(round.submission, ["1", "3"])

        round.apply(.edit)
        round.apply(.select(2))

        XCTAssertNil(round.submission)
        XCTAssertEqual(round.selection.wanted, 2)

        round.apply(.review)
        XCTAssertEqual(round.review, .exchange("卡片1", "卡片2"))
        XCTAssertEqual(round.submission, ["1", "2"])

        round.apply(.reset)
        XCTAssertNil(round.review)
        XCTAssertNil(round.selection.owned)
        XCTAssertNil(round.selection.wanted)
        XCTAssertNil(round.submission)
        XCTAssertFalse(round.canUndo)
    }

    func testBarterAllSupportedCrossColumnCombinations() throws {
        for count in [4, 6, 8] {
            let half = count / 2

            for owned in 0..<half {
                for wanted in half..<count {
                    var round = try makeRound(.barter, count: count)

                    round.apply(.select(wanted))
                    round.apply(.select(owned))

                    XCTAssertNil(round.submission)
                    XCTAssertTrue(round.canReview)

                    round.apply(.review)

                    XCTAssertEqual(
                        round.submission,
                        [String(owned), String(wanted)]
                    )
                    XCTAssertEqual(
                        round.review,
                        .exchange("卡片\(owned)", "卡片\(wanted)")
                    )
                }
            }
        }
    }

    // MARK: - 确认与重试

    func testReviewLocksSelectionsUntilExplicitEdit() throws {
        for kind in [Round.Kind.silentOrder, .compare, .barter] {
            var round = try makeRound(kind)

            switch kind {
            case .silentOrder:
                for index in [3, 1, 2, 0] {
                    round.apply(.select(index))
                }

            case .compare:
                round.apply(.select(3))
                round.apply(.select(1))

            case .barter:
                round.apply(.select(1))
                round.apply(.select(2))

            default:
                XCTFail("意外玩法")
                continue
            }

            round.apply(.review)
            XCTAssertNotNil(round.submission)

            let reviewed = round

            for index in round.cards.indices {
                XCTAssertFalse(round.canSelect(index))
                round.apply(.select(index))
                round.apply(.assign(index, .b))
                round.apply(.moveUp(index))
                round.apply(.moveDown(index))
            }

            round.apply(.undo)
            round.apply(.review)

            XCTAssertEqual(round, reviewed)

            round.apply(.edit)
            XCTAssertNil(round.review)
            XCTAssertNil(round.submission)
            XCTAssertTrue(round.canReview)
        }
    }

    func testResetRestoresInitialStateForEveryMode() throws {
        for kind in Round.Kind.allCases {
            var round = try makeRound(kind)
            let initial = round

            switch kind {
            case .sort, .silentOrder:
                for index in [3, 0, 2, 1] {
                    round.apply(.select(index))
                }

            case .match:
                round.apply(.select(1))
                round.apply(.select(2))
                round.apply(.select(0))

            case .classify:
                round.apply(.assign(0, .a))
                round.apply(.assign(1, .b))

            case .compare, .pricePair:
                round.apply(.select(3))
                round.apply(.select(0))

            case .barter:
                round.apply(.select(1))
                round.apply(.select(3))
            }

            if round.canReview {
                round.apply(.review)
            }

            XCTAssertTrue(round.canReset)

            round.apply(.reset)

            XCTAssertEqual(round, initial)
            XCTAssertNil(round.submission)
            XCTAssertNil(round.pendingLeft)
            XCTAssertNil(round.review)
            XCTAssertFalse(round.canUndo)

            round.apply(.undo)
            XCTAssertEqual(round, initial)
        }
    }

    func testReadingSubmissionDoesNotConsumeOrAdvanceRound() throws {
        var round = try makeRound(.pricePair, count: 3)

        round.apply(.select(2))
        round.apply(.select(0))

        let ready = round

        XCTAssertEqual(round.submission, ["0", "2"])
        XCTAssertEqual(round.submission, ["0", "2"])
        XCTAssertEqual(round, ready)

        round.apply(.undo)
        XCTAssertNil(round.submission)

        round.apply(.select(1))
        XCTAssertEqual(round.submission, ["1", "2"])
    }

    func testIndependentBoardsDoNotShareSelectionState() throws {
        let firstBoard = makeBoard("sort", count: 4)
        let secondBoard = makeBoard("sort", count: 4)

        var first = try XCTUnwrap(Round(board: firstBoard))
        let second = try XCTUnwrap(Round(board: secondBoard))

        first.apply(.select(3))
        first.apply(.select(1))

        XCTAssertNotEqual(first.board.challengeId, second.board.challengeId)
        XCTAssertEqual(first.selection.items, [3, 1])
        XCTAssertTrue(second.selection.items.isEmpty)
        XCTAssertEqual(second.remaining, [0, 1, 2, 3])
        XCTAssertNil(second.submission)
        XCTAssertFalse(second.canUndo)
    }
}
