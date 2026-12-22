import XCTest
@testable import Questify

final class StudioKitRulesTests: XCTestCase {
    private struct Fixture {
        let kind: String
        let a: String
        let b: String

        init(_ kind: String, _ a: String, _ b: String) {
            self.kind = kind
            self.a = a
            self.b = b
        }
    }

    private let now = Date(timeIntervalSince1970: 1_704_110_400)

    private var fixtures: [Fixture] {
        [
            Fixture("qa", "甲\n乙", "乙"),
            Fixture("predict", "甲\n乙", "乙"),
            Fixture("blindTaste", "甲\n乙", "乙"),
            Fixture("musicCorner", "甲\n乙\n丙", "乙"),
            Fixture("trueFalse", "甲\n乙", "乙"),
            Fixture("branch", "甲\n乙", "保密剧情甲\n保密剧情乙"),
            Fixture("profile", "甲\n乙", "保密档案甲\n保密档案乙"),
            Fixture("estimate", "米", "100|5"),
            Fixture("typeIn", "", "保密短答"),
            Fixture("note", "", ""),
            Fixture("diyName", "", ""),
            Fixture("sort", "甲\n乙\n丙", ""),
            Fixture("silentOrder", "甲\n乙\n丙", ""),
            Fixture("match", "左一|右一\n左二|右二", ""),
            Fixture("classify", "苹果|甲\n梨子|乙", ""),
            Fixture("compare", "甲\n乙\n丙", "丙|甲"),
            Fixture("pricePair", "甲\n乙\n丙", "丙|甲"),
            Fixture("barter", "持甲\n持乙\n换甲\n换乙", "持乙|换甲"),
            Fixture("coinFlip", "正面\n反面", ""),
            Fixture("diceRoll", "一\n二\n三\n四\n五\n六", ""),
            Fixture("random", "甲\n乙\n丙", ""),
            Fixture("reaction", "", "300"),
            Fixture("ballShake", "", "3"),
            Fixture("quietHold", "", "2"),
            Fixture("countdown", "", "3"),
            Fixture("stopwatch", "", "2"),
            Fixture("imageGuess", "moon\n甲\n乙", "乙"),
            Fixture("jigsaw", "moon", ""),
            Fixture("scratchCard", "公开刮卡内容", ""),
            Fixture("hiddenObject", "甲\n乙\n丙", "乙"),
            Fixture("bingo", "一\n二\n三\n四\n五\n六\n七\n八\n九", ""),
            Fixture("hangman", "春\n夏\n秋\n冬\n风\n雨", "春风"),
            Fixture("mixer", "鼓\n琴", "0|3"),
            Fixture("shout", "", ""),
            Fixture("slowTask", "", "2"),
            Fixture("dailySign", "", ""),
            Fixture("timeWindow", "09:00\n21:00\n档案甲\n档案乙", "档案乙"),
            Fixture("steps", "档案甲\n档案乙", "5|档案乙"),
            Fixture("walk", "档案甲\n档案乙", "10|档案乙"),
            Fixture("photoCheck", "档案甲\n档案乙", "2|档案乙"),
            Fixture("scan", "档案甲\n档案乙", "CHEIN-SECRET123|档案乙"),
            Fixture("compass", "档案甲\n档案乙", "359|档案乙")
        ]
    }

    private func make(
        _ kind: String,
        _ a: String,
        _ b: String,
        at date: Date? = nil
    ) throws -> StudioKitBoard {
        try XCTUnwrap(
            StudioKitRules.open(
                kind, a, b,
                prompt: "公开提示",
                challengeId: UUID(),
                now: date ?? now
            )
        )
    }

    private func date(_ value: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: value))
    }

    private func replacing(
        _ board: StudioKitBoard,
        kind: String? = nil,
        cards: [String]? = nil,
        number: Int? = nil
    ) -> StudioKitBoard {
        StudioKitBoard(
            kind: kind ?? board.kind,
            cards: cards ?? board.cards,
            prompt: board.prompt,
            number: number ?? board.number,
            challengeId: board.challengeId
        )
    }

    private func solution(_ board: StudioKitBoard) -> [String] {
        switch board.kind {
        case "qa", "predict", "blindTaste", "musicCorner", "trueFalse":
            return ["1"]
        case "branch", "profile":
            return ["1"]
        case "estimate":
            return ["100"]
        case "typeIn":
            return ["保密短答"]
        case "note":
            return ["sealed"]
        case "diyName":
            return ["named"]
        case "sort", "silentOrder":
            return ["甲", "乙", "丙"].map {
                board.cards.firstIndex(of: $0).map { String($0) } ?? "-1"
            }
        case "match":
            return ["右一", "右二"].map {
                board.cards.firstIndex(of: $0).map { String($0) } ?? "-1"
            }
        case "classify":
            return ["0", "1"]
        case "compare", "pricePair":
            return ["0", "2"]
        case "barter":
            return ["1", "2"]
        case "coinFlip", "diceRoll", "random", "hiddenObject":
            return [String(board.number)]
        case "reaction":
            return ["ms", "300"]
        case "ballShake":
            return ["shake", "3"]
        case "quietHold":
            return ["still", "2"]
        case "countdown":
            return ["ms", "3000"]
        case "stopwatch":
            return ["ms", "2000"]
        case "imageGuess":
            return ["2"]
        case "jigsaw":
            return (0..<9).map { String($0) }
        case "scratchCard":
            return ["scratch", "60"]
        case "bingo":
            return ["0", "1", "2"]
        case "hangman":
            return ["春风"]
        case "mixer":
            return ["0", "3"]
        case "shout":
            return ["voice"]
        case "slowTask":
            return ["seconds", "2"]
        case "dailySign":
            return ["day", board.cards.first ?? ""]
        case "timeWindow":
            return ["archive", "3"]
        case "steps":
            return ["steps", "5"]
        case "walk":
            return ["meters", "10"]
        case "photoCheck":
            return ["vision", "2"]
        case "scan":
            return ["scan", "CHEIN-SECRET123"]
        case "compass":
            return ["bearing", "0"]
        default:
            return []
        }
    }

    func testAll42KindsInContractOrderHaveValidRoundTrips() throws {
        XCTAssertEqual(StudioKitRules.kinds, fixtures.map(\.kind))
        XCTAssertEqual(StudioKitRules.kinds.count, 42)
        XCTAssertEqual(Set(StudioKitRules.kinds).count, 42)

        for fixture in fixtures {
            XCTAssertNil(
                StudioKitRules.issue(fixture.kind, fixture.a, fixture.b),
                fixture.kind
            )
            let id = UUID()
            let prompt = "  原样提示\n保留换行  "
            let board = try XCTUnwrap(
                StudioKitRules.open(
                    fixture.kind, fixture.a, fixture.b,
                    prompt: prompt, challengeId: id, now: now
                ),
                fixture.kind
            )
            XCTAssertEqual(board.kind, fixture.kind)
            XCTAssertEqual(board.challengeId, id)
            XCTAssertEqual(board.prompt, prompt)
            XCTAssertEqual(Set(board.cards).count, board.cards.count)
            XCTAssertTrue(
                StudioKitRules.accepts(
                    board, fixture.a, fixture.b, solution(board), now: now
                ),
                fixture.kind
            )
            XCTAssertFalse(
                StudioKitRules.accepts(
                    board, fixture.a, fixture.b, [], now: now
                ),
                fixture.kind
            )
            XCTAssertFalse(
                StudioKitRules.accepts(
                    board, fixture.a, fixture.b,
                    Array(repeating: "0", count: 17), now: now
                ),
                fixture.kind
            )
            let encoded = try JSONEncoder().encode(board)
            XCTAssertEqual(
                try JSONDecoder().decode(StudioKitBoard.self, from: encoded),
                board
            )
        }
    }

    func testRepresentativeInvalidConfigurationsAreRejected() {
        let invalid: [Fixture] = [
            Fixture("QA", "甲\n乙", "乙"),
            Fixture("unknown", "", ""),
            Fixture("qa", "甲", "甲"),
            Fixture("qa", "甲\n甲", "甲"),
            Fixture("qa", "甲|乙\n丙", "丙"),
            Fixture("qa", "甲\u{0000}乙\n丙", "丙"),
            Fixture("qa", "\(String(repeating: "长", count: 81))\n乙", "乙"),
            Fixture("predict", "甲\n乙", "丙"),
            Fixture("blindTaste", "一\n二\n三\n四\n五\n六\n七", "一"),
            Fixture("musicCorner", "甲\n乙", "甲"),
            Fixture("trueFalse", "甲\n乙\n丙", "甲"),
            Fixture("branch", "甲\n乙", "只有一个后果"),
            Fixture("branch", "甲\n乙", "后果甲\n\n后果乙"),
            Fixture("profile", "一\n二\n三\n四\n五\n六\n七", "一\n二\n三\n四\n五\n六\n七"),
            Fixture("profile", "甲\n乙", "\(String(repeating: "长", count: 301))\n后果乙"),
            Fixture("estimate", "米", "1000000|0"),
            Fixture("estimate", "米", "1|1000000"),
            Fixture("estimate", "米", "01|0"),
            Fixture("estimate", "米", "-1|0"),
            Fixture("estimate", "米", "1|0|2"),
            Fixture("estimate", "米\n秒", "1|0"),
            Fixture("typeIn", "不应公开", "答案"),
            Fixture("typeIn", "", "第一行\n第二行"),
            Fixture("typeIn", "", ""),
            Fixture("note", "", "保密配置"),
            Fixture("diyName", "公开材料", ""),
            Fixture("sort", "甲\n乙", "额外配置"),
            Fixture("silentOrder", "甲", ""),
            Fixture("match", "甲|乙\n丙|甲", ""),
            Fixture("match", "甲|乙|丙\n丁|戊", ""),
            Fixture("classify", "苹果|甲\n梨子|甲", ""),
            Fixture("classify", "苹果|甲\n梨子|丙", ""),
            Fixture("classify", "苹果|甲\n苹果|乙", ""),
            Fixture("compare", "甲\n乙", "甲|甲"),
            Fixture("pricePair", "甲\n乙", "甲|丙"),
            Fixture("barter", "甲\n乙\n丙\n丁", "丙|甲"),
            Fixture("barter", "甲\n乙\n丙", "甲|丙"),
            Fixture("coinFlip", "甲\n乙", "额外配置"),
            Fixture("diceRoll", "一\n二\n三\n四\n五", ""),
            Fixture("random", "一\n二\n三\n四\n五\n六\n七\n八\n九", ""),
            Fixture("reaction", "", "299"),
            Fixture("reaction", "", "10001"),
            Fixture("reaction", "公开材料", "300"),
            Fixture("ballShake", "", "2"),
            Fixture("quietHold", "", "16"),
            Fixture("countdown", "", "31"),
            Fixture("stopwatch", "", "1"),
            Fixture("imageGuess", "Moon\n甲\n乙", "乙"),
            Fixture("imageGuess", "moon\n甲\n乙", "moon"),
            Fixture("jigsaw", "moon\nsun", ""),
            Fixture("scratchCard", "甲\n乙", ""),
            Fixture("hiddenObject", "甲\n乙\n丙", "丁"),
            Fixture("bingo", "一\n二\n三\n四\n五\n六\n七\n八", ""),
            Fixture("hangman", "春\n夏\n秋\n冬", "春夏"),
            Fixture("hangman", "春天\n夏\n秋\n冬\n风", "夏秋"),
            Fixture("hangman", "春\n夏\n秋\n冬\n风", "春雨"),
            Fixture("mixer", "鼓\n琴", "0"),
            Fixture("mixer", "鼓\n琴", "0|4"),
            Fixture("shout", "", "额外配置"),
            Fixture("slowTask", "", "31"),
            Fixture("dailySign", "公开材料", ""),
            Fixture("timeWindow", "24:00\n09:00\n档案甲\n档案乙", "档案乙"),
            Fixture("timeWindow", "9:00\n21:00\n档案甲\n档案乙", "档案乙"),
            Fixture("timeWindow", "09:00\n09:00\n档案甲\n档案乙", "档案乙"),
            Fixture("timeWindow", "09:00\n21:00\n档案甲\n档案乙", "09:00"),
            Fixture("steps", "档案甲\n档案乙", "4|档案乙"),
            Fixture("walk", "档案甲\n档案乙", "301|档案乙"),
            Fixture("photoCheck", "档案甲\n档案乙", "3|档案乙"),
            Fixture("scan", "档案甲\n档案乙", "chein-ABC|档案乙"),
            Fixture("scan", "档案甲\n档案乙", "CHEIN-AB|档案乙"),
            Fixture("scan", "档案甲\n档案乙", "CHEIN-ABC_DEF|档案乙"),
            Fixture("scan", "档案甲\n档案乙", "CHEIN-\(String(repeating: "A", count: 25))|档案乙"),
            Fixture("compass", "档案甲\n档案乙", "360|档案乙"),
            Fixture("steps", "档案甲\n档案乙", "5|不存在"),
            Fixture("steps", "档案甲\n档案乙", "5|档案乙|额外字段")
        ]

        for fixture in invalid {
            XCTAssertNotNil(
                StudioKitRules.issue(fixture.kind, fixture.a, fixture.b),
                fixture.kind
            )
            XCTAssertNil(
                StudioKitRules.open(
                    fixture.kind, fixture.a, fixture.b,
                    prompt: "", challengeId: UUID(), now: now
                ),
                fixture.kind
            )
        }
    }

    func testNormalizationAndUnicodeScalarLimits() throws {
        let board = try make("qa", " \n cafe\u{301} \r\n 茶 \n", " café ")
        XCTAssertEqual(board.cards, ["café", "茶"])
        XCTAssertTrue(
            StudioKitRules.accepts(
                board, "café\n茶", "cafe\u{301}", [" 0 "], now: now
            )
        )

        let answer = try make("typeIn", "", "é")
        XCTAssertTrue(
            StudioKitRules.accepts(
                answer, "", " e\u{301} ", [" e\u{301} "], now: now
            )
        )
        XCTAssertNil(
            StudioKitRules.issue("qa", "\(String(repeating: "é", count: 80))\n茶", "茶")
        )
        XCTAssertNotNil(
            StudioKitRules.issue("qa", "café\ncafe\u{301}", "café")
        )
        XCTAssertNotNil(
            StudioKitRules.issue("hangman", "👩‍💻\n春\n夏\n秋\n冬", "春夏")
        )
    }

    func testStrictSubmissionShapeAndOverflowRejection() throws {
        let board = try make("qa", "甲\n乙", "乙")
        let invalid: [[String]] = [
            [], [""], ["+1"], ["-1"], ["01"], ["１"], ["1.0"],
            ["1", "额外字段"], ["2"], ["999999999999999999999999999999"],
            ["1\u{0000}"], ["1|0"]
        ]
        for values in invalid {
            XCTAssertFalse(
                StudioKitRules.accepts(board, "甲\n乙", "乙", values, now: now)
            )
        }

        let estimate = try make("estimate", "米", "100|5")
        for value in ["95", "100", "105"] {
            XCTAssertTrue(
                StudioKitRules.accepts(estimate, "米", "100|5", [value], now: now)
            )
        }
        for value in [
            "94", "106", "1000000", "-1", "+100", "0100",
            "999999999999999999999999999999999999999"
        ] {
            XCTAssertFalse(
                StudioKitRules.accepts(estimate, "米", "100|5", [value], now: now)
            )
        }
        let broad = try make("estimate", "米", "0|999999")
        XCTAssertTrue(
            StudioKitRules.accepts(broad, "米", "0|999999", ["999999"], now: now)
        )
    }

    func testProjectionPrivacyAndNonEchoingErrors() throws {
        let sensitive = [
            Fixture("branch", "甲\n乙", "不可公开的剧情甲\n不可公开的剧情乙"),
            Fixture("profile", "甲\n乙", "不可公开的档案甲\n不可公开的档案乙"),
            Fixture("typeIn", "", "不可公开的短答"),
            Fixture("mixer", "鼓\n琴", "1|3"),
            Fixture("scan", "档案甲\n档案乙", "CHEIN-PRIVATE987|档案乙")
        ]

        for fixture in sensitive {
            let board = try make(fixture.kind, fixture.a, fixture.b)
            let data = try JSONEncoder().encode(board)
            let json = String(decoding: data, as: UTF8.self)
            for secret in fixture.b.components(separatedBy: "\n") {
                XCTAssertFalse(json.contains(secret), fixture.kind)
            }
        }

        let scan = try make("scan", "档案甲\n档案乙", "CHEIN-PRIVATE987|档案乙")
        XCTAssertEqual(scan.cards, ["档案甲", "档案乙"])
        XCTAssertEqual(scan.number, 0)

        let classify = try make("classify", "苹果|甲\n梨子|乙", "")
        XCTAssertEqual(classify.cards, ["苹果", "梨子"])
        XCTAssertEqual(classify.number, 0)

        let estimate = try make("estimate", "米", "987654|123")
        XCTAssertEqual(estimate.cards, ["米"])
        XCTAssertEqual(estimate.number, 0)

        let marker = "绝不能回显的作者内容"
        let reason = try XCTUnwrap(StudioKitRules.issue("qa", marker, marker))
        XCTAssertFalse(reason.contains(marker))
        XCTAssertFalse(reason.isEmpty)
    }

    func testConsequencesRevealOnlySelectedOutcome() throws {
        for kind in ["branch", "profile"] {
            let b = "独立后果甲\n独立后果乙"
            let board = try make(kind, "甲\n乙", b)
            for (index, expected) in ["独立后果甲", "独立后果乙"].enumerated() {
                let values = [String(index)]
                XCTAssertTrue(
                    StudioKitRules.accepts(board, "甲\n乙", b, values, now: now)
                )
                XCTAssertEqual(StudioKitRules.consequence(board, b, values), expected)
            }
            XCTAssertEqual(StudioKitRules.consequence(board, b, ["2"]), "")
            XCTAssertEqual(StudioKitRules.consequence(board, b, ["01"]), "")
            XCTAssertEqual(StudioKitRules.consequence(board, "只有一条", ["0"]), "")
        }

        let qa = try make("qa", "甲\n乙", "乙")
        XCTAssertEqual(StudioKitRules.consequence(qa, "乙", ["1"]), "")
    }

    func testOrderingAndMatchingUseDisplayedIndices() throws {
        for kind in ["sort", "silentOrder"] {
            let board = try make(kind, "甲\n乙\n丙", "")
            XCTAssertNotEqual(board.cards, ["甲", "乙", "丙"])
            XCTAssertEqual(Set(board.cards), Set(["甲", "乙", "丙"]))
            XCTAssertTrue(
                StudioKitRules.accepts(
                    board, "甲\n乙\n丙", "", solution(board), now: now
                )
            )
            XCTAssertFalse(
                StudioKitRules.accepts(
                    board, "甲\n乙\n丙", "", ["0", "1", "2"], now: now
                )
            )
            XCTAssertFalse(
                StudioKitRules.accepts(
                    board, "甲\n乙\n丙", "", ["0", "0", "2"], now: now
                )
            )
            XCTAssertFalse(
                StudioKitRules.accepts(
                    replacing(board, cards: ["甲", "乙", "丙"]),
                    "甲\n乙\n丙", "", ["0", "1", "2"], now: now
                )
            )
        }

        let a = "左一|右一\n左二|右二"
        let board = try make("match", a, "")
        XCTAssertEqual(Array(board.cards.prefix(2)), ["左一", "左二"])
        XCTAssertTrue(
            StudioKitRules.accepts(board, a, "", solution(board), now: now)
        )
        for values in [["0", "1"], ["2", "2"], ["2", "4"], ["02", "3"]] {
            XCTAssertFalse(
                StudioKitRules.accepts(board, a, "", values, now: now)
            )
        }
    }

    func testRandomResultsAreLockedToExistingBoard() throws {
        for fixture in fixtures where ["coinFlip", "diceRoll", "random"].contains(fixture.kind) {
            let board = try make(fixture.kind, fixture.a, fixture.b)
            XCTAssertTrue(board.cards.indices.contains(board.number))
            let correct = [String(board.number)]
            for _ in 0..<3 {
                XCTAssertTrue(
                    StudioKitRules.accepts(
                        board, fixture.a, "", correct, now: now.addingTimeInterval(600)
                    )
                )
            }
            let other = (board.number + 1) % board.cards.count
            XCTAssertFalse(
                StudioKitRules.accepts(
                    board, fixture.a, "", [String(other)], now: now
                )
            )
            XCTAssertEqual(
                StudioKitRules.consequence(board, "", correct),
                "结果：\(board.cards[board.number])。"
            )
            XCTAssertEqual(
                StudioKitRules.consequence(board, "", [String(other)]), ""
            )
        }
    }

    func testTimedRulesBoundariesAndAccessibleAlternatives() throws {
        for kind in ["reaction", "countdown", "stopwatch"] {
            let b = kind == "reaction" ? "300" : "3"
            let board = try make(kind, "", b)
            XCTAssertTrue(
                StudioKitRules.accepts(board, "", b, ["accessible", "4"], now: now)
            )
            for values in [
                ["accessible", "3"], ["accessible", "04"],
                ["ms", "0"], ["ms", "-1"], ["ms", "1000000"],
                ["ms", "999999999999999999999999"]
            ] {
                XCTAssertFalse(
                    StudioKitRules.accepts(board, "", b, values, now: now)
                )
            }
        }

        let cases: [(String, String, [String], [String])] = [
            ("reaction", "300", ["ms", "300"], ["ms", "301"]),
            ("countdown", "3", ["ms", "3000"], ["ms", "3001"]),
            ("stopwatch", "2", ["ms", "1500"], ["ms", "1499"]),
            ("stopwatch", "2", ["ms", "2500"], ["ms", "2501"]),
            ("ballShake", "3", ["tap", "3"], ["tap", "4"]),
            ("quietHold", "2", ["hold", "2"], ["hold", "1"]),
            ("slowTask", "2", ["seconds", "2"], ["seconds", "1"])
        ]
        for (kind, b, good, bad) in cases {
            let board = try make(kind, "", b)
            XCTAssertTrue(StudioKitRules.accepts(board, "", b, good, now: now))
            XCTAssertFalse(StudioKitRules.accepts(board, "", b, bad, now: now))
        }

        for kind in ["quietHold", "slowTask"] {
            let board = try make(kind, "", "2")
            let tag = kind == "quietHold" ? "still" : "seconds"
            XCTAssertTrue(
                StudioKitRules.accepts(board, "", "2", [tag, "999999"], now: now)
            )
            XCTAssertFalse(
                StudioKitRules.accepts(board, "", "2", [tag, "1000000"], now: now)
            )
        }
    }

    func testImageScratchBingoAndHangmanBoundaries() throws {
        let image = try make("imageGuess", "moon\n甲\n乙", "乙")
        XCTAssertFalse(
            StudioKitRules.accepts(image, "moon\n甲\n乙", "乙", ["0"], now: now)
        )

        let scratch = try make("scratchCard", "公开内容", "")
        for percentage in ["60", "100"] {
            XCTAssertTrue(
                StudioKitRules.accepts(
                    scratch, "公开内容", "", ["scratch", percentage], now: now
                )
            )
        }
        for percentage in ["59", "101", "060"] {
            XCTAssertFalse(
                StudioKitRules.accepts(
                    scratch, "公开内容", "", ["scratch", percentage], now: now
                )
            )
        }

        let a = "一\n二\n三\n四\n五\n六\n七\n八\n九"
        let bingo = try make("bingo", a, "")
        for line in [
            [0, 1, 2], [3, 4, 5], [6, 7, 8],
            [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]
        ] {
            XCTAssertTrue(
                StudioKitRules.accepts(
                    bingo, a, "", line.map { String($0) }, now: now
                )
            )
        }
        for values in [
            ["2", "1", "0"], ["0", "0", "0"],
            ["0", "1", "3"], ["0", "4", "9"]
        ] {
            XCTAssertFalse(
                StudioKitRules.accepts(bingo, a, "", values, now: now)
            )
        }

        let letters = "春\n夏\n秋\n冬\n风"
        let hangman = try make("hangman", letters, "春春")
        XCTAssertEqual(hangman.number, 2)
        XCTAssertTrue(
            StudioKitRules.accepts(hangman, letters, "春春", ["春春"], now: now)
        )
        XCTAssertFalse(
            StudioKitRules.accepts(hangman, letters, "春春", ["春", "春"], now: now)
        )
    }

    func testDailySignLocksBeijingDateAcrossMidnight() throws {
        let before = try date("2024-02-29T15:59:59Z")
        let after = try date("2024-02-29T16:00:00Z")
        let board = try make("dailySign", "", "", at: before)
        XCTAssertEqual(board.cards, ["2024-02-29"])
        XCTAssertTrue(
            StudioKitRules.accepts(
                board, "", "", ["day", "2024-02-29"], now: after
            )
        )
        XCTAssertFalse(
            StudioKitRules.accepts(
                board, "", "", ["day", "2024-03-01"], now: after
            )
        )
        let next = try make("dailySign", "", "", at: after)
        XCTAssertEqual(next.cards, ["2024-03-01"])

        for invalid in ["2023-02-29", "2024-2-29", "0000-01-01", "2024-13-01"] {
            XCTAssertFalse(
                StudioKitRules.accepts(
                    replacing(board, cards: [invalid]),
                    "", "", ["day", invalid], now: after
                )
            )
        }
        XCTAssertNil(
            StudioKitRules.open(
                "dailySign", "", "", prompt: "", challengeId: UUID(),
                now: Date(timeIntervalSince1970: .infinity)
            )
        )
    }

    func testTimeWindowUsesBeijingStartInclusiveEndExclusive() throws {
        let a = "09:00\n17:00\n档案甲\n档案乙"
        let b = "档案乙"
        let board = try make("timeWindow", a, b)
        let checks: [(String, Bool)] = [
            ("2024-01-01T00:59:59Z", false),
            ("2024-01-01T01:00:00Z", true),
            ("2024-01-01T08:59:59Z", true),
            ("2024-01-01T09:00:00Z", false)
        ]
        for (stamp, expected) in checks {
            XCTAssertEqual(
                StudioKitRules.accepts(
                    board, a, b, ["window"], now: try date(stamp)
                ),
                expected
            )
            XCTAssertTrue(
                StudioKitRules.accepts(
                    board, a, b, ["archive", "3"], now: try date(stamp)
                )
            )
        }
        XCTAssertFalse(
            StudioKitRules.accepts(board, a, b, ["archive", "1"], now: now)
        )

        let overnight = "22:00\n02:00\n档案甲\n档案乙"
        let nightBoard = try make("timeWindow", overnight, b)
        let nightChecks: [(String, Bool)] = [
            ("2024-01-01T13:59:59Z", false),
            ("2024-01-01T14:00:00Z", true),
            ("2024-01-01T17:59:59Z", true),
            ("2024-01-01T18:00:00Z", false)
        ]
        for (stamp, expected) in nightChecks {
            XCTAssertEqual(
                StudioKitRules.accepts(
                    nightBoard, overnight, b, ["window"], now: try date(stamp)
                ),
                expected
            )
        }
        XCTAssertFalse(
            StudioKitRules.accepts(
                board, a, b, ["window"],
                now: Date(timeIntervalSince1970: .nan)
            )
        )
    }

    func testArchiveAlternativesAndNativeReceiptBoundaries() throws {
        let a = "档案甲\n档案乙"
        let cases: [(String, String, [String], [String])] = [
            ("steps", "5|档案乙", ["steps", "5"], ["steps", "4"]),
            ("walk", "10|档案乙", ["meters", "10"], ["meters", "9"]),
            ("photoCheck", "2|档案乙", ["vision", "2"], ["vision", "1"]),
            ("scan", "CHEIN-ABC123|档案乙", ["scan", "CHEIN-ABC123"], ["scan", "CHEIN-ABC124"]),
            ("compass", "359|档案乙", ["bearing", "14"], ["bearing", "15"])
        ]
        for (kind, b, good, bad) in cases {
            let board = try make(kind, a, b)
            XCTAssertTrue(StudioKitRules.accepts(board, a, b, good, now: now))
            XCTAssertFalse(StudioKitRules.accepts(board, a, b, bad, now: now))
            XCTAssertTrue(
                StudioKitRules.accepts(board, a, b, ["archive", "1"], now: now)
            )
            for values in [
                ["archive", "0"], ["archive", "2"],
                ["archive", "01"], ["archive", "1", "extra"]
            ] {
                XCTAssertFalse(
                    StudioKitRules.accepts(board, a, b, values, now: now)
                )
            }
        }

        let compass = try make("compass", a, "359|档案乙")
        for bearing in ["0", "344", "14", "359"] {
            XCTAssertTrue(
                StudioKitRules.accepts(
                    compass, a, "359|档案乙", ["bearing", bearing], now: now
                )
            )
        }
        for bearing in ["343", "15", "360", "-1", "0359"] {
            XCTAssertFalse(
                StudioKitRules.accepts(
                    compass, a, "359|档案乙", ["bearing", bearing], now: now
                )
            )
        }

        for (kind, b, tag) in [
            ("steps", "300|档案乙", "steps"),
            ("walk", "300|档案乙", "meters")
        ] {
            let board = try make(kind, a, b)
            XCTAssertTrue(
                StudioKitRules.accepts(board, a, b, [tag, "999999"], now: now)
            )
            XCTAssertFalse(
                StudioKitRules.accepts(board, a, b, [tag, "1000000"], now: now)
            )
        }
    }

    func testProjectionTamperingFailsWithoutCrashes() throws {
        let qa = try make("qa", "甲\n乙", "乙")
        for board in [
            replacing(qa, cards: []),
            replacing(qa, cards: ["甲", "丙"]),
            replacing(qa, number: 1),
            replacing(qa, number: Int.max),
            replacing(qa, number: Int.min),
            replacing(qa, kind: "unknown"),
            replacing(qa, kind: " qa ")
        ] {
            XCTAssertFalse(
                StudioKitRules.accepts(board, "甲\n乙", "乙", ["1"], now: now)
            )
        }

        let random = try make("coinFlip", "甲\n乙", "")
        XCTAssertFalse(
            StudioKitRules.accepts(
                replacing(random, number: Int.max),
                "甲\n乙", "", [String(Int.max)], now: now
            )
        )
        XCTAssertEqual(
            StudioKitRules.consequence(
                replacing(random, number: Int.min), "", [String(Int.min)]
            ),
            ""
        )

        let match = try make("match", "左一|右一\n左二|右二", "")
        XCTAssertFalse(
            StudioKitRules.accepts(
                replacing(match, cards: ["左一", "左二", "右一", "右一"]),
                "左一|右一\n左二|右二", "", ["2", "3"], now: now
            )
        )

        let scan = try make("scan", "档案甲\n档案乙", "CHEIN-ABC|档案乙")
        XCTAssertFalse(
            StudioKitRules.accepts(
                replacing(scan, number: 1),
                "档案甲\n档案乙", "CHEIN-ABC|档案乙",
                ["archive", "1"], now: now
            )
        )
    }
}
