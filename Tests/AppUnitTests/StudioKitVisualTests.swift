import XCTest
import SwiftUI
@testable import Questify

final class StudioKitVisualTests: XCTestCase {
    private let observationCards = [
        "路灯", "长椅", "红砖", "树影", "招牌", "窗户", "石阶", "屋檐", "花盆"
    ]

    private func board(
        _ kind: String,
        _ cards: [String],
        number: Int = 0,
        seed: UInt8 = 1
    ) -> StudioKitBoard {
        StudioKitBoard(
            kind: kind,
            cards: cards,
            prompt: "请根据题面完成操作",
            number: number,
            challengeId: UUID(uuid: (
                0, 1, 2, 3, 4, 5, 6, 7,
                8, 9, 10, 11, 12, 13, 14, seed
            ))
        )
    }

    private func makeGame(
        _ kind: String,
        _ cards: [String],
        number: Int = 0,
        seed: UInt8 = 1,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> StudioKitVisualGame {
        try XCTUnwrap(
            StudioKitVisualGame(
                board: board(kind, cards, number: number, seed: seed)
            ),
            file: file,
            line: line
        )
    }

    func testAllSupportedMotifsHaveDistinctSymbolsAndDescriptions() throws {
        let identifiers = [
            "moon", "sun", "star", "leaf", "key",
            "boat", "bird", "clock", "door", "bell"
        ]

        XCTAssertEqual(
            Set(StudioKitVisualMotif.allCases.map(\.rawValue)),
            Set(identifiers)
        )
        XCTAssertEqual(Set(StudioKitVisualMotif.allCases.map(\.symbol)).count, 10)

        for identifier in identifiers {
            let motif = try XCTUnwrap(StudioKitVisualMotif(rawValue: identifier))
            XCTAssertFalse(motif.symbol.isEmpty)
            XCTAssertFalse(motif.visualDescription.isEmpty)

            let guess = try makeGame("imageGuess", [identifier, "甲", "乙"])
            XCTAssertEqual(guess.kind, .imageGuess(motif))

            let puzzle = try makeGame("jigsaw", [identifier])
            XCTAssertEqual(puzzle.kind, .jigsaw(motif))
        }
    }

    func testMalformedBoardsAreRejected() {
        let invalidBoards = [
            board("unknown", ["甲"]),
            board("imageGuess", []),
            board("imageGuess", ["moon"]),
            board("imageGuess", ["moon", "月亮"]),
            board("imageGuess", ["moon", "甲", "乙", "丙", "丁", "戊", "己", "庚"]),
            board("imageGuess", ["Moon", "甲", "乙"]),
            board("imageGuess", ["moon ", "甲", "乙"]),
            board("imageGuess", ["other", "甲", "乙"]),
            board("imageGuess", ["moon", "甲", "甲"]),
            board("imageGuess", ["moon", "", "乙"]),
            board("jigsaw", []),
            board("jigsaw", ["moon", "star"]),
            board("jigsaw", ["unknown"]),
            board("scratchCard", []),
            board("scratchCard", ["甲", "乙"]),
            board("scratchCard", [" \t "]),
            board("scratchCard", ["第一行\n第二行"]),
            board("hiddenObject", ["甲", "乙"]),
            board("hiddenObject", observationCards),
            board("hiddenObject", ["甲", "乙", "丙"], number: -1),
            board("hiddenObject", ["甲", "乙", "丙"], number: 3),
            board("hiddenObject", ["甲", "乙", "甲"], number: 0),
            board("bingo", Array(observationCards.prefix(8))),
            board("bingo", observationCards + ["桥"]),
            board("bingo", Array(repeating: "灯", count: 9)),
            board("hangman", ["甲", "乙", "丙", "丁"], number: 2),
            board("hangman", ["甲", "乙", "丙", "丁", "甲"], number: 2),
            board("hangman", ["甲", "乙", "丙", "丁", "戊己"], number: 2),
            board("hangman", ["甲", "乙", "丙", "丁", "戊"], number: 1),
            board("hangman", ["甲", "乙", "丙", "丁", "戊"], number: 9),
            board("hangman", (0..<17).map { String($0) }, number: 2)
        ]

        for invalid in invalidBoards {
            XCTAssertNil(
                StudioKitVisualGame(board: invalid),
                "应拒绝异常题目 \(invalid.kind)，卡片数 \(invalid.cards.count)"
            )
        }
    }

    func testEveryModeRequiresPlayerInteractionBeforeSubmission() throws {
        let games = [
            try makeGame("imageGuess", ["star", "甲", "乙"]),
            try makeGame("jigsaw", ["leaf"]),
            try makeGame("scratchCard", ["暗格文字"]),
            try makeGame("hiddenObject", ["甲", "乙", "丙"], number: 1),
            try makeGame("bingo", observationCards),
            try makeGame("hangman", ["甲", "乙", "丙", "丁", "戊"], number: 2)
        ]

        for game in games {
            XCTAssertNil(game.answer)
        }
    }

    func testImageGuessRequiresObservationAndUsesOriginalCardIndices() throws {
        var game = try makeGame(
            "imageGuess",
            ["moon", "太阳", "月亮", "星星", "树叶", "铃铛", "船"]
        )

        XCTAssertEqual(game.order, [1, 2, 3, 4, 5, 6])

        game.choose(1)
        XCTAssertNil(game.choice)
        XCTAssertNil(game.answer)

        game.reveal(-1)
        game.reveal(9)
        XCTAssertTrue(game.revealed.isEmpty)

        game.reveal(4)
        game.reveal(4)
        XCTAssertEqual(game.revealed, Set([4]))
        XCTAssertNil(game.answer)

        game.choose(0)
        game.choose(7)
        game.choose(-1)
        XCTAssertNil(game.answer)

        game.choose(1)
        XCTAssertEqual(game.answer, ["1"])

        game.choose(6)
        XCTAssertEqual(game.answer, ["6"])

        game.choose(6)
        XCTAssertNil(game.answer)

        game.choose(2)
        XCTAssertEqual(game.answer, ["2"])

        for index in 0..<9 {
            game.reveal(index)
        }
        XCTAssertEqual(game.revealed.count, 9)
        XCTAssertEqual(game.answer, ["2"])
    }

    func testImageGuessDoesNotInferChoiceFromMotifOrText() throws {
        var game = try makeGame("imageGuess", ["sun", "夜晚", "清晨"])

        for index in 0..<9 {
            game.reveal(index)
        }

        XCTAssertNil(game.answer)
        game.choose(1)
        XCTAssertEqual(game.answer, ["1"])
        game.choose(2)
        XCTAssertEqual(game.answer, ["2"])
    }

    func testPuzzleStartsUnsolvedAndUsesChallengeSeed() throws {
        var arrangements = Set<[Int]>()

        for seed in UInt8(0)...UInt8(31) {
            let first = try makeGame("jigsaw", ["boat"], seed: seed)
            let second = try makeGame("jigsaw", ["boat"], seed: seed)

            XCTAssertEqual(first.order, second.order)
            XCTAssertEqual(first.order.sorted(), Array(0..<9))
            XCTAssertFalse(first.isAssembled)
            XCTAssertNil(first.selectedPiece)
            XCTAssertNil(first.answer)
            arrangements.insert(first.order)
        }

        XCTAssertGreaterThan(arrangements.count, 1)
    }

    func testPuzzleSelectionCancellationAndExchange() throws {
        var game = try makeGame("jigsaw", ["key"])
        let original = game.order

        game.tapPiece(at: -1)
        game.tapPiece(at: 9)
        XCTAssertNil(game.selectedPiece)
        XCTAssertEqual(game.order, original)

        game.tapPiece(at: 3)
        XCTAssertEqual(game.selectedPiece, 3)
        XCTAssertEqual(game.order, original)
        XCTAssertNil(game.answer)

        game.tapPiece(at: 3)
        XCTAssertNil(game.selectedPiece)
        XCTAssertEqual(game.order, original)

        game.tapPiece(at: 1)
        game.tapPiece(at: 99)
        XCTAssertEqual(game.selectedPiece, 1)
        XCTAssertEqual(game.order, original)

        game.tapPiece(at: 7)
        var expected = original
        expected.swapAt(1, 7)

        XCTAssertEqual(game.order, expected)
        XCTAssertNil(game.selectedPiece)
        XCTAssertEqual(game.order.sorted(), Array(0..<9))
    }

    func testPuzzleOnlySubmitsActualCompletedArrangement() throws {
        for seed in UInt8(0)...UInt8(15) {
            var game = try makeGame("jigsaw", ["clock"], seed: seed)
            var swaps = 0

            for destination in 0..<9 {
                if game.order[destination] == destination {
                    continue
                }

                XCTAssertNil(game.answer)
                let source = try XCTUnwrap(game.order.firstIndex(of: destination))
                game.tapPiece(at: destination)
                XCTAssertNil(game.answer)
                game.tapPiece(at: source)
                swaps += 1

                XCTAssertEqual(game.order[destination], destination)
                XCTAssertEqual(game.order.sorted(), Array(0..<9))

                if !game.isAssembled {
                    XCTAssertNil(game.answer)
                }
            }

            XCTAssertGreaterThan(swaps, 0)
            XCTAssertTrue(game.isAssembled)
            XCTAssertEqual(game.order, Array(0..<9))
            XCTAssertEqual(game.answer, ["0", "1", "2", "3", "4", "5", "6", "7", "8"])

            game.tapPiece(at: 4)
            XCTAssertNil(game.selectedPiece)
            XCTAssertEqual(game.answer, game.order.map { String($0) })
        }
    }

    func testScratchGridRequiresExactlySixtyPercentOrMore() throws {
        var game = try makeGame("scratchCard", ["桥下有风"])

        XCTAssertEqual(game.scratch.percentage, 0)
        XCTAssertEqual(game.scratch.clearedCount, 0)
        XCTAssertNil(game.answer)

        for index in 0..<14 {
            game.scratch.clearCell(index)
        }

        XCTAssertEqual(game.scratch.percentage, 56)
        XCTAssertEqual(game.scratch.clearedCount, 5_600)
        XCTAssertFalse(game.scratch.canSubmit)
        XCTAssertNil(game.answer)

        game.scratch.clearCell(14)
        XCTAssertEqual(game.scratch.percentage, 60)
        XCTAssertEqual(game.scratch.clearedCount, 6_000)
        XCTAssertTrue(game.scratch.canSubmit)
        XCTAssertEqual(game.answer, ["scratch", "60"])

        game.scratch.clearCell(15)
        XCTAssertEqual(game.answer, ["scratch", "64"])

        for index in 0..<25 {
            game.scratch.clearCell(index)
        }
        XCTAssertEqual(game.scratch.clearedCount, 10_000)
        XCTAssertEqual(game.answer, ["scratch", "100"])
    }

    func testScratchGridDoesNotCountRepeatedOrInvalidCells() {
        var scratch = StudioKitVisualScratch()

        scratch.clearCell(-1)
        scratch.clearCell(25)
        scratch.clearCell(Int.max)

        XCTAssertEqual(scratch.clearedCount, 0)
        XCTAssertFalse(scratch.isCellCleared(-1))
        XCTAssertEqual(scratch.cellPercentage(25), 0)

        scratch.clearCell(12)
        scratch.clearCell(12)
        scratch.clearCell(12)

        XCTAssertEqual(scratch.clearedCount, 400)
        XCTAssertEqual(scratch.percentage, 4)
        XCTAssertTrue(scratch.isCellCleared(12))
        XCTAssertEqual(scratch.cellPercentage(12), 100)
        XCTAssertFalse(scratch.isCellCleared(11))
        XCTAssertTrue(scratch.isCleared(x: 40, y: 40))
        XCTAssertTrue(scratch.isCleared(x: 59, y: 59))
        XCTAssertFalse(scratch.isCleared(x: 60, y: 60))
    }

    func testScratchStrokeCoversContinuousGeometryWithoutDoubleCounting() {
        var scratch = StudioKitVisualScratch()
        let start = CGPoint(x: 0.1, y: 0.5)
        let end = CGPoint(x: 0.9, y: 0.5)

        scratch.rub(from: start, to: end)
        let count = scratch.clearedCount

        XCTAssertGreaterThan(count, 0)
        XCTAssertLessThan(count, 6_000)

        for x in 10...89 {
            XCTAssertTrue(scratch.isCleared(x: x, y: 50))
        }

        XCTAssertFalse(scratch.isCleared(x: 50, y: 20))
        XCTAssertFalse(scratch.isCleared(x: 50, y: 80))
        XCTAssertFalse(scratch.isCleared(x: -1, y: 0))
        XCTAssertFalse(scratch.isCleared(x: 100, y: 0))

        scratch.rub(from: start, to: end)
        scratch.rub(from: end, to: start)

        XCTAssertEqual(scratch.clearedCount, count)
        XCTAssertEqual(scratch.percentage, count / 100)
    }

    func testScratchTapAndGridShareOneCoverageMask() {
        var scratch = StudioKitVisualScratch()
        let center = CGPoint(x: 0.5, y: 0.5)

        scratch.rub(from: center, to: center)
        let initialCount = scratch.clearedCount

        XCTAssertGreaterThan(initialCount, 0)
        XCTAssertLessThan(initialCount, 400)
        XCTAssertTrue(scratch.isCleared(x: 50, y: 50))
        XCTAssertGreaterThan(scratch.cellPercentage(12), 0)
        XCTAssertLessThan(scratch.cellPercentage(12), 100)

        scratch.clearCell(12)
        XCTAssertEqual(scratch.clearedCount, 400)
        XCTAssertEqual(scratch.percentage, 4)

        scratch.rub(from: center, to: center)
        XCTAssertEqual(scratch.clearedCount, 400)

        scratch.clearCell(0)
        XCTAssertEqual(scratch.clearedCount, 800)
    }

    func testScratchRejectsInvalidCoordinatesAndClipsAtEdges() {
        var scratch = StudioKitVisualScratch()

        let invalidPoints = [
            CGPoint(x: -0.1, y: 0.5),
            CGPoint(x: 1.1, y: 0.5),
            CGPoint(x: 0.5, y: -1),
            CGPoint(x: 0.5, y: 2),
            CGPoint(x: CGFloat.nan, y: 0),
            CGPoint(x: 0, y: CGFloat.infinity)
        ]

        for point in invalidPoints {
            scratch.rub(from: point, to: .zero)
            scratch.rub(from: .zero, to: point)
        }

        XCTAssertEqual(scratch.clearedCount, 0)

        scratch.rub(from: .zero, to: .zero)
        XCTAssertTrue(scratch.isCleared(x: 0, y: 0))
        XCTAssertFalse(scratch.isCleared(x: 99, y: 99))

        let corner = CGPoint(x: 1, y: 1)
        scratch.rub(from: corner, to: corner)
        XCTAssertTrue(scratch.isCleared(x: 99, y: 99))
        XCTAssertLessThan(scratch.clearedCount, 400)
    }

    func testScratchDragAloneCanReachThresholdAndReportsActualPercentage() throws {
        var game = try makeGame("scratchCard", ["明亮的窗"])

        for row in 0..<10 {
            let y = (CGFloat(row) + 0.5) / 10
            game.scratch.rub(
                from: CGPoint(x: 0, y: y),
                to: CGPoint(x: 1, y: y)
            )

            let actual = game.scratch.clearedCount / 100
            XCTAssertEqual(game.scratch.percentage, actual)

            if actual < 60 {
                XCTAssertNil(game.answer)
            } else {
                XCTAssertEqual(game.answer, ["scratch", String(actual)])
            }
        }

        XCTAssertEqual(game.scratch.percentage, 100)
        XCTAssertEqual(game.answer, ["scratch", "100"])
    }

    func testScratchMaskMatchesClearedGeometry() {
        var scratch = StudioKitVisualScratch()
        let size = CGSize(width: 200, height: 300)

        let initial = scratch.coveredPath(in: size)
        XCTAssertTrue(initial.contains(CGPoint(x: 100, y: 150)))

        scratch.clearCell(12)
        let partiallyCleared = scratch.coveredPath(in: size)

        XCTAssertFalse(partiallyCleared.contains(CGPoint(x: 101, y: 151)))
        XCTAssertTrue(partiallyCleared.contains(CGPoint(x: 11, y: 11)))

        for index in 0..<25 {
            scratch.clearCell(index)
        }

        XCTAssertTrue(scratch.coveredPath(in: size).isEmpty)
        XCTAssertTrue(scratch.coveredPath(in: .zero).isEmpty)
    }

    func testHiddenObjectsOccupyDifferentRegionsAndPreserveOriginalIndices() throws {
        for count in 3...8 {
            let cards = Array(observationCards.prefix(count))
            var game = try makeGame("hiddenObject", cards, number: count - 1)

            let occupied = (0..<9).compactMap { game.searchCard(at: $0) }
            XCTAssertEqual(occupied.count, count)
            XCTAssertEqual(Set(occupied), Set(cards.indices))
            XCTAssertNil(game.searchCard(at: -1))
            XCTAssertNil(game.searchCard(at: 9))
            XCTAssertNil(game.answer)

            for slot in 0..<9 {
                guard let originalIndex = game.searchCard(at: slot) else { continue }
                game.choose(originalIndex)
                XCTAssertEqual(game.answer, [String(originalIndex)])
            }
        }
    }

    func testHiddenObjectDoesNotPreselectOrRejectWrongTargetLocally() throws {
        let cards = ["招牌", "树", "钟", "门", "花"]
        var game = try makeGame("hiddenObject", cards, number: 3)

        XCTAssertEqual(game.kind, .hiddenObject(3))
        XCTAssertNil(game.choice)

        game.choose(0)
        XCTAssertEqual(game.answer, ["0"])

        game.choose(99)
        game.choose(-1)
        XCTAssertEqual(game.answer, ["0"])

        game.choose(3)
        XCTAssertEqual(game.answer, ["3"])

        game.choose(3)
        XCTAssertNil(game.answer)
    }

    func testHiddenObjectLayoutIsIndependentOfTarget() throws {
        let cards = Array(observationCards.prefix(8))
        let first = try makeGame("hiddenObject", cards, number: 0, seed: 42)
        let second = try makeGame("hiddenObject", cards, number: 7, seed: 42)

        XCTAssertEqual(first.order, second.order)

        for slot in 0..<9 {
            XCTAssertEqual(first.searchCard(at: slot), second.searchCard(at: slot))
        }
    }

    func testBingoAcceptsAllEightLinesInAscendingOriginalIndexOrder() throws {
        let lines = [
            [0, 1, 2], [3, 4, 5], [6, 7, 8],
            [0, 3, 6], [1, 4, 7], [2, 5, 8],
            [0, 4, 8], [2, 4, 6]
        ]

        for line in lines {
            var game = try makeGame("bingo", observationCards)
            XCTAssertEqual(game.order, Array(0..<9))

            game.toggleBingo(line[2])
            XCTAssertNil(game.answer)
            game.toggleBingo(line[0])
            XCTAssertNil(game.answer)
            game.toggleBingo(line[1])

            XCTAssertTrue(game.hasBingoLine)
            XCTAssertEqual(game.answer, line.map { String($0) })
        }
    }

    func testBingoRejectsEveryNonLineTriple() throws {
        let validLines: Set<[Int]> = [
            [0, 1, 2], [3, 4, 5], [6, 7, 8],
            [0, 3, 6], [1, 4, 7], [2, 5, 8],
            [0, 4, 8], [2, 4, 6]
        ]

        var tested = 0

        for first in 0..<7 {
            for second in (first + 1)..<8 {
                for third in (second + 1)..<9 {
                    let indices = [first, second, third]
                    guard !validLines.contains(indices) else { continue }

                    var game = try makeGame("bingo", observationCards)
                    for index in indices {
                        game.toggleBingo(index)
                    }

                    XCTAssertFalse(game.hasBingoLine)
                    XCTAssertNil(game.answer)
                    tested += 1
                }
            }
        }

        XCTAssertEqual(tested, 76)
    }

    func testBingoAllowsCorrectionWithoutAddingFourthMark() throws {
        var game = try makeGame("bingo", observationCards)

        game.toggleBingo(-1)
        game.toggleBingo(9)
        XCTAssertTrue(game.marked.isEmpty)

        game.toggleBingo(0)
        game.toggleBingo(1)
        game.toggleBingo(5)
        XCTAssertNil(game.answer)

        game.toggleBingo(2)
        XCTAssertEqual(game.marked, Set([0, 1, 5]))
        XCTAssertNil(game.answer)

        game.toggleBingo(5)
        game.toggleBingo(2)
        XCTAssertEqual(game.answer, ["0", "1", "2"])

        game.toggleBingo(1)
        XCTAssertNil(game.answer)
        XCTAssertEqual(game.marked, Set([0, 2]))
    }

    func testHangmanAllowsRepeatedLettersAndUndo() throws {
        var game = try makeGame(
            "hangman",
            ["城", "风", "人", "花", "月"],
            number: 4
        )

        game.undoLetter()
        game.appendLetter(-1)
        game.appendLetter(5)
        XCTAssertTrue(game.letters.isEmpty)
        XCTAssertEqual(game.spelling, "")
        XCTAssertNil(game.answer)

        game.appendLetter(0)
        game.appendLetter(0)
        game.appendLetter(1)
        XCTAssertEqual(game.spelling, "城城风")
        XCTAssertNil(game.answer)

        game.appendLetter(1)
        XCTAssertEqual(game.answer, ["城城风风"])

        game.appendLetter(2)
        XCTAssertEqual(game.letters, [0, 0, 1, 1])
        XCTAssertEqual(game.answer, ["城城风风"])

        game.undoLetter()
        XCTAssertNil(game.answer)
        XCTAssertEqual(game.spelling, "城城风")

        game.appendLetter(4)
        XCTAssertEqual(game.answer, ["城城风月"])

        for _ in 0..<8 {
            game.undoLetter()
        }
        XCTAssertTrue(game.letters.isEmpty)
        XCTAssertNil(game.answer)
    }

    func testHangmanPresentsShuffledKeyboardWithoutChangingCardIdentity() throws {
        let cards = ["城", "市", "微", "风", "桥", "花", "月", "夜"]
        var arrangements = Set<[Int]>()

        for seed in UInt8(0)...UInt8(15) {
            var game = try makeGame("hangman", cards, number: 2, seed: seed)
            let repeated = try makeGame("hangman", cards, number: 2, seed: seed)

            XCTAssertEqual(game.order, repeated.order)
            XCTAssertNotEqual(game.order, Array(cards.indices))
            XCTAssertEqual(game.order.sorted(), Array(cards.indices))
            XCTAssertEqual(game.cards, cards)

            let first = game.order[0]
            let second = game.order[1]
            game.appendLetter(first)
            game.appendLetter(second)

            XCTAssertEqual(game.answer, [cards[first] + cards[second]])
            arrangements.insert(game.order)
        }

        XCTAssertGreaterThan(arrangements.count, 1)
    }

    func testHangmanSupportsMaximumWordLengthAndSingleScalarCards() throws {
        let cards = [
            "甲", "乙", "丙", "丁", "戊", "己", "庚", "辛",
            "壬", "癸", "春", "夏", "秋", "冬", "🌙", "🚀"
        ]
        XCTAssertNil(StudioKitVisualGame(board: board(
            "hangman", ["甲", "乙", "丙", "丁", "👩‍🚀"], number: 2
        )))
        var game = try makeGame("hangman", cards, number: 8)

        for index in [15, 14, 15, 14, 0, 1, 2] {
            game.appendLetter(index)
        }

        XCTAssertNil(game.answer)
        game.appendLetter(3)

        XCTAssertEqual(game.spelling.count, 8)
        XCTAssertEqual(game.answer, ["🚀🌙🚀🌙甲乙丙丁"])
    }

    func testOperationsFromOtherModesCannotProduceAnAnswer() throws {
        var game = try makeGame("jigsaw", ["door"])
        let original = game.order

        game.choose(0)
        game.reveal(1)
        game.toggleBingo(0)
        game.appendLetter(0)
        game.undoLetter()
        game.scratch.clearCell(0)

        XCTAssertEqual(game.order, original)
        XCTAssertNil(game.choice)
        XCTAssertTrue(game.revealed.isEmpty)
        XCTAssertTrue(game.marked.isEmpty)
        XCTAssertTrue(game.letters.isEmpty)
        XCTAssertNil(game.answer)
    }

    func testRestartRestoresOriginalStateWithoutChangingSeededLayout() throws {
        let initial = try makeGame("jigsaw", ["bell"], seed: 19)
        var game = initial

        game.tapPiece(at: 0)
        game.tapPiece(at: 1)
        XCTAssertNotEqual(game.order, initial.order)

        game = initial
        XCTAssertEqual(game.order, initial.order)
        XCTAssertNil(game.selectedPiece)
        XCTAssertNil(game.answer)

        let scratchInitial = try makeGame("scratchCard", ["河岸"])
        var scratchGame = scratchInitial

        for index in 0..<15 {
            scratchGame.scratch.clearCell(index)
        }

        XCTAssertEqual(scratchGame.answer, ["scratch", "60"])
        XCTAssertEqual(scratchInitial.scratch.percentage, 0)

        scratchGame = scratchInitial
        XCTAssertEqual(scratchGame.scratch.percentage, 0)
        XCTAssertNil(scratchGame.answer)
    }
}
