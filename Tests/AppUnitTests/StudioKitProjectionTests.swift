import XCTest
@testable import Questify

final class StudioKitProjectionTests: XCTestCase {
    private let prompt = "城瘾 TEST 排练\n请完成本题"
    private let challengeId = UUID(
        uuidString: "01234567-89AB-CDEF-8012-3456789ABCDE"
    )!

    private struct DecodedReceipt: Decodable {
        let challengeId: UUID
        let values: [String]
    }

    private func board(
        _ kind: String,
        _ cards: [String] = [],
        _ number: Int = 0,
        prompt customPrompt: String? = nil,
        challengeId customID: UUID? = nil
    ) -> StudioKitBoard {
        StudioKitBoard(
            kind: kind,
            cards: cards,
            prompt: customPrompt ?? prompt,
            number: number,
            challengeId: customID ?? challengeId
        )
    }

    private func cards(_ count: Int) -> [String] {
        (0..<count).map { "卡片\($0)" }
    }

    private func letters(_ count: Int) -> [String] {
        Array("甲乙丙丁戊己庚辛壬癸子丑寅卯辰巳午未")
            .prefix(count)
            .map { String($0) }
    }

    private func assertValid(
        _ subject: StudioKitBoard,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(
            StudioKitProjection.valid(subject, prompt: subject.prompt),
            "应接受 \(subject.kind)，卡片数 \(subject.cards.count)，参数 \(subject.number)",
            file: file,
            line: line
        )
    }

    private func assertInvalid(
        _ subject: StudioKitBoard,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertFalse(
            StudioKitProjection.valid(subject, prompt: subject.prompt),
            "应拒绝 \(subject.kind)，卡片数 \(subject.cards.count)，参数 \(subject.number)",
            file: file,
            line: line
        )

        XCTAssertNil(
            StudioKitProjection.answer(subject, values: ["0"]),
            "无效板面不得生成回执",
            file: file,
            line: line
        )
    }

    private func assertRejected(
        _ subject: StudioKitBoard,
        _ submissions: [[String]],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        assertValid(subject, file: file, line: line)

        for values in submissions {
            XCTAssertNil(
                StudioKitProjection.answer(subject, values: values),
                "\(subject.kind) 接受了非法回执 \(values)",
                file: file,
                line: line
            )
        }
    }

    private func assertEncoded(
        _ subject: StudioKitBoard,
        _ values: [String],
        expected: [String]? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        assertValid(subject, file: file, line: line)

        let encoded = try XCTUnwrap(
            StudioKitProjection.answer(subject, values: values),
            "\(subject.kind) 未生成回执",
            file: file,
            line: line
        )

        XCTAssertTrue(
            encoded.hasPrefix("kit1:"),
            file: file,
            line: line
        )
        XCTAssertLessThanOrEqual(
            encoded.utf8.count,
            8192,
            file: file,
            line: line
        )

        let json = Data(encoded.dropFirst("kit1:".count).utf8)
        let receipt = try JSONDecoder().decode(DecodedReceipt.self, from: json)

        XCTAssertEqual(
            receipt.challengeId,
            subject.challengeId,
            file: file,
            line: line
        )
        XCTAssertEqual(
            receipt.values,
            expected ?? values,
            file: file,
            line: line
        )

        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: json) as? [String: Any],
            file: file,
            line: line
        )

        XCTAssertEqual(
            Set(object.keys),
            Set(["challengeId", "values"]),
            "回执只能包含局号和提交值",
            file: file,
            line: line
        )

        XCTAssertEqual(
            encoded,
            StudioKitProjection.answer(subject, values: values),
            "相同输入应生成稳定编码",
            file: file,
            line: line
        )
    }

    // MARK: - 全部玩法

    func testAll42KindsHaveValidPublicBoardsAndReceipts() throws {
        let examples: [(StudioKitBoard, [String])] = [
            (board("qa", ["茶", "咖啡"]), ["0"]),
            (board("predict", ["晴天", "雨天", "阴天"]), ["2"]),
            (board("blindTaste", ["酸", "甜", "苦"]), ["1"]),
            (board("musicCorner", ["钢琴", "吉他", "小提琴"]), ["2"]),
            (board("trueFalse", ["是", "否"]), ["0"]),
            (board("branch", ["走小巷", "走大道"]), ["1"]),
            (board("profile", ["探索者", "记录者", "观察者"]), ["0"]),
            (board("estimate", ["米"]), ["125"]),
            (board("typeIn"), ["城瘾"]),
            (board("note"), ["sealed"]),
            (board("diyName"), ["named"]),

            (board("sort", ["秋", "春", "夏"]), ["1", "2", "0"]),
            (board("silentOrder", ["晚", "早"]), ["1", "0"]),
            (board("match", ["北京", "上海", "外滩", "故宫"]), ["3", "2"]),
            (board("classify", ["苹果", "黄瓜", "梨"]), ["0", "1", "0"]),
            (board("compare", ["红", "黄", "蓝"]), ["0", "2"]),
            (board("pricePair", ["面包", "牛奶", "果汁"]), ["1", "2"]),
            (board("barter", ["石头", "树枝", "花朵", "贝壳"]), ["1", "3"]),

            (board("coinFlip", ["正面", "反面"], 1), ["1"]),
            (board("diceRoll", cards(6), 5), ["5"]),
            (board("random", ["东", "南", "西", "北"], 2), ["2"]),
            (board("reaction", [], 800), ["ms", "520"]),
            (board("ballShake", [], 8), ["tap", "8"]),
            (board("quietHold", [], 5), ["hold", "6"]),
            (board("countdown", [], 10), ["ms", "9600"]),
            (board("stopwatch", [], 5), ["ms", "4950"]),

            (board("imageGuess", ["moon", "月亮", "太阳"]), ["1"]),
            (board("jigsaw", ["boat"]), (0..<9).map { String($0) }),
            (board("scratchCard", ["隐藏线索"]), ["scratch", "75"]),
            (board("hiddenObject", ["树", "桥", "船"], 2), ["2"]),
            (board("bingo", cards(9)), ["0", "4", "8"]),
            (board("hangman", ["城", "风", "瘾", "光", "影"], 2), ["城瘾"]),

            (board("mixer", ["鼓声", "人声", "贝斯"]), ["0", "3", "2"]),
            (board("shout"), ["tap", "4"]),
            (board("slowTask", [], 6), ["seconds", "7"]),
            (board("dailySign", ["2024-02-29"]), ["day", "2024-02-29"]),
            (
                board("timeWindow", ["22:30", "06:00", "夜景", "日景"]),
                ["archive", "2"]
            ),

            (board("steps", ["楼梯", "电梯"], 30), ["steps", "36"]),
            (board("walk", ["河边", "广场"], 50), ["meters", "55"]),
            (board("photoCheck", ["文字", "图案"], 1), ["vision", "1"]),
            (board("scan", ["入口", "出口"]), ["scan", "CHEIN-A12"]),
            (board("compass", ["北门", "南门"], 359), ["bearing", "3"])
        ]

        let kinds = examples.map { $0.0.kind }

        XCTAssertEqual(examples.count, 42)
        XCTAssertEqual(Set(kinds).count, 42)
        XCTAssertEqual(Set(kinds), Set(StudioKitRules.kinds))

        for (subject, values) in examples {
            try assertEncoded(subject, values)
        }
    }

    // MARK: - 玩法与题面

    func testUnknownAndIncorrectlyCasedKindsAreRejected() {
        for kind in ["", "QA", "TrueFalse", "qa ", " kit", "kit", "unknown"] {
            assertInvalid(board(kind, cards(2)))
        }
    }

    func testPromptRequiresExactUTF8WithoutNormalizationOrTrimming() {
        let composed = "城瘾 Café\n第二行"
        let decomposed = "城瘾 Cafe\u{0301}\n第二行"
        let subject = board("qa", cards(2), prompt: composed)

        XCTAssertEqual(composed, decomposed)
        XCTAssertTrue(StudioKitProjection.valid(subject, prompt: composed))
        XCTAssertFalse(StudioKitProjection.valid(subject, prompt: decomposed))
        XCTAssertFalse(StudioKitProjection.valid(subject, prompt: composed + " "))
        XCTAssertFalse(
            StudioKitProjection.valid(
                subject,
                prompt: composed.replacingOccurrences(of: "\n", with: "\r\n")
            )
        )

        assertValid(board("note", prompt: "第一行\r\n第二行\n第三行"))
    }

    func testPromptScalarLimitAndUnsafeControls() {
        let limit = String(repeating: "🌙", count: 4096)

        assertValid(board("note", prompt: limit))
        assertInvalid(board("note", prompt: limit + "字"))

        for fragment in ["\0", "\t", "\u{0007}", "\u{007F}", "\u{202E}", "\u{FEFF}"] {
            assertInvalid(board("note", prompt: "第一行" + fragment + "第二行"))
        }
    }

    func testInvalidCardsAndCanonicalDuplicatesAreRejected() {
        let invalidCards = [
            "",
            " ",
            "　",
            " 前置空格",
            "后置空格 ",
            "第一行\n第二行",
            "第一行\r第二行",
            "甲|乙",
            "甲\u{0000}乙",
            "甲\t乙",
            "甲\u{007F}乙",
            "甲\u{0085}乙",
            "甲\u{200B}乙",
            "甲\u{2028}乙",
            "甲\u{2029}乙",
            "甲\u{202E}乙",
            "甲\u{2066}乙",
            "甲\u{FEFF}乙",
            String(repeating: "字", count: 81)
        ]

        for invalid in invalidCards {
            assertInvalid(board("qa", ["正常选项", invalid]))
        }

        assertInvalid(board("qa", ["重复", "重复"]))
        assertInvalid(board("qa", ["Café", "Cafe\u{0301}"]))
        assertInvalid(board("match", ["甲", "乙", "甲", "丙"]))
        assertInvalid(board("imageGuess", ["moon", "moon", "太阳"]))
        assertInvalid(board("timeWindow", ["09:00", "10:00", "甲", "甲"]))
        assertInvalid(board("bingo", Array(repeating: "同一张卡", count: 9)))

        assertValid(board("qa", ["选项 A", "选项 B"]))
        assertValid(board("qa", [String(repeating: "🌙", count: 80), "星星"]))
    }

    // MARK: - 板面数量与参数

    func testOrdinaryCardCountBoundaries() {
        let ranges: [(String, Int, Int)] = [
            ("qa", 2, 8),
            ("predict", 2, 8),
            ("blindTaste", 2, 6),
            ("musicCorner", 3, 8),
            ("trueFalse", 2, 2),
            ("branch", 2, 4),
            ("profile", 2, 6),
            ("estimate", 1, 1),
            ("sort", 2, 8),
            ("silentOrder", 2, 8),
            ("classify", 2, 8),
            ("compare", 2, 8),
            ("pricePair", 2, 8),
            ("coinFlip", 2, 2),
            ("diceRoll", 6, 6),
            ("random", 2, 8),
            ("scratchCard", 1, 1),
            ("hiddenObject", 3, 8),
            ("bingo", 9, 9),
            ("mixer", 2, 4),
            ("scan", 2, 2)
        ]

        for (kind, minimum, maximum) in ranges {
            assertValid(board(kind, cards(minimum)))
            assertValid(board(kind, cards(maximum)))
            assertInvalid(board(kind, cards(minimum - 1)))
            assertInvalid(board(kind, cards(maximum + 1)))
        }
    }

    func testEmptyMaterialKindsRejectAdditionalCardsAndNumbers() {
        for kind in ["typeIn", "note", "diyName", "shout"] {
            assertValid(board(kind))
            assertInvalid(board(kind, ["多余材料"]))
            assertInvalid(board(kind, [], 1))
            assertInvalid(board(kind, [], -1))
        }
    }

    func testOrdinaryBoardsCannotCarryAdditionalNumber() {
        let subjects = [
            board("qa", cards(2)),
            board("predict", cards(2)),
            board("blindTaste", cards(2)),
            board("musicCorner", cards(3)),
            board("trueFalse", cards(2)),
            board("branch", cards(2)),
            board("profile", cards(2)),
            board("estimate", cards(1)),
            board("sort", cards(2)),
            board("silentOrder", cards(2)),
            board("match", cards(4)),
            board("classify", cards(2)),
            board("compare", cards(2)),
            board("pricePair", cards(2)),
            board("barter", cards(4)),
            board("imageGuess", ["sun", "甲", "乙"]),
            board("jigsaw", ["moon"]),
            board("scratchCard", cards(1)),
            board("bingo", cards(9)),
            board("mixer", cards(2)),
            board("dailySign", ["2025-01-01"]),
            board("timeWindow", ["08:00", "09:00", "甲", "乙"]),
            board("scan", cards(2))
        ]

        for subject in subjects {
            assertValid(subject)
            assertInvalid(board(subject.kind, subject.cards, 1))
            assertInvalid(board(subject.kind, subject.cards, -1))
        }
    }

    func testMatchAndBarterRequireTwoEqualColumns() {
        for kind in ["match", "barter"] {
            for count in [4, 6, 8] {
                assertValid(board(kind, cards(count)))
            }

            for count in [0, 1, 2, 3, 5, 7, 9, 10, 16] {
                assertInvalid(board(kind, cards(count)))
            }
        }

        assertInvalid(board("match", ["甲|乙", "丙|丁", "戊", "己"]))
        assertInvalid(board("classify", ["苹果|甲", "黄瓜|乙"]))
    }

    func testRandomAndHiddenObjectRequireValidPublicIndex() {
        let examples = [
            ("coinFlip", 2),
            ("diceRoll", 6),
            ("random", 8),
            ("hiddenObject", 3)
        ]

        for (kind, count) in examples {
            assertValid(board(kind, cards(count), 0))
            assertValid(board(kind, cards(count), count - 1))
            assertInvalid(board(kind, cards(count), -1))
            assertInvalid(board(kind, cards(count), count))
            assertInvalid(board(kind, cards(count), Int.max))
            assertInvalid(board(kind, cards(count), Int.min))
        }
    }

    func testTimedAndCountedBoardNumberBoundaries() {
        let ranges: [(String, Int, Int)] = [
            ("reaction", 300, 10_000),
            ("ballShake", 3, 24),
            ("quietHold", 2, 15),
            ("countdown", 3, 30),
            ("stopwatch", 2, 30),
            ("slowTask", 2, 30)
        ]

        for (kind, minimum, maximum) in ranges {
            assertValid(board(kind, [], minimum))
            assertValid(board(kind, [], maximum))
            assertInvalid(board(kind, [], minimum - 1))
            assertInvalid(board(kind, [], maximum + 1))
            assertInvalid(board(kind, [], Int.max))
            assertInvalid(board(kind, [], Int.min))
            assertInvalid(board(kind, ["多余材料"], minimum))
        }
    }

    func testArchiveBoardNumberAndCardBoundaries() {
        let ranges: [(String, Int, Int)] = [
            ("steps", 5, 300),
            ("walk", 10, 300),
            ("photoCheck", 0, 2),
            ("scan", 0, 0),
            ("compass", 0, 359)
        ]

        for (kind, minimum, maximum) in ranges {
            assertValid(board(kind, cards(2), minimum))
            assertValid(board(kind, cards(2), maximum))
            assertInvalid(board(kind, cards(2), minimum - 1))
            assertInvalid(board(kind, cards(2), maximum + 1))
            assertInvalid(board(kind, [], minimum))
            assertInvalid(board(kind, cards(1), minimum))
            assertInvalid(board(kind, cards(3), minimum))
            assertInvalid(board(kind, ["甲", "甲"], minimum))
        }
    }

    // MARK: - 图标、字卡与日期

    func testIconWhitelistAndOptionCount() {
        let icons = [
            "moon", "sun", "star", "leaf", "key",
            "boat", "bird", "clock", "door", "bell"
        ]

        for icon in icons {
            assertValid(board("jigsaw", [icon]))
            assertValid(board("imageGuess", [icon] + cards(2)))
            assertValid(board("imageGuess", [icon] + cards(6)))
        }

        for icon in ["Moon", "SUN", "cloud", "moon.fill", "🌙", " moon", "moon "] {
            assertInvalid(board("jigsaw", [icon]))
            assertInvalid(board("imageGuess", [icon] + cards(2)))
        }

        assertInvalid(board("jigsaw"))
        assertInvalid(board("jigsaw", ["moon", "sun"]))
        assertInvalid(board("imageGuess"))
        assertInvalid(board("imageGuess", ["moon"]))
        assertInvalid(board("imageGuess", ["moon", "月亮"]))
        assertInvalid(board("imageGuess", ["moon"] + cards(7)))
    }

    func testHangmanUsesUnicodeScalarsAndPublicLength() {
        assertValid(board("hangman", letters(5), 2))
        assertValid(board("hangman", letters(16), 8))
        assertValid(board("hangman", ["甲", "乙", "丙", "丁", "🌙"], 8))

        assertInvalid(board("hangman", letters(4), 2))
        assertInvalid(board("hangman", letters(17), 2))
        assertInvalid(board("hangman", letters(5), 1))
        assertInvalid(board("hangman", letters(5), 9))
        assertInvalid(board("hangman", ["甲", "乙", "丙", "丁", "甲"], 2))
        assertInvalid(board("hangman", ["甲", "乙", "丙", "丁", "城市"], 2))
        assertInvalid(board("hangman", ["甲", "乙", "丙", "丁", "e\u{0301}"], 2))
        assertInvalid(board("hangman", ["甲", "乙", "丙", "丁", "🇨🇳"], 2))
    }

    func testDailySignAcceptsOnlyRealGregorianDates() {
        for date in [
            "1900-02-28", "2000-02-29", "2024-02-29",
            "2025-01-01", "2025-12-31", "9999-12-31"
        ] {
            assertValid(board("dailySign", [date]))
        }

        for date in [
            "0000-01-01",
            "1900-02-29",
            "2100-02-29",
            "2023-02-29",
            "2024-02-30",
            "2025-04-31",
            "2025-00-01",
            "2025-13-01",
            "2025-01-00",
            "2025-01-32",
            "2025-1-01",
            "2025-01-1",
            "25-01-01",
            "2025/01/01",
            "2025-01-01T00:00",
            "２０２５-０１-０１",
            "+025-01-01"
        ] {
            assertInvalid(board("dailySign", [date]))
        }

        assertInvalid(board("dailySign"))
        assertInvalid(board("dailySign", ["2025-01-01", "2025-01-02"]))
    }

    func testTimeWindowRequiresStrictDistinctTimesAndTwoArchives() {
        assertValid(board("timeWindow", ["00:00", "23:59", "甲", "乙"]))
        assertValid(board("timeWindow", ["23:59", "00:00", "甲", "乙"]))
        assertValid(board("timeWindow", ["08:00", "08:01", "甲", "乙"]))

        for time in [
            "0:00", "00:0", "1:30", "24:00", "23:60",
            "12:99", "-1:00", "09:00:00", "09.00",
            "０９:００", "09：00", " 09:00", "09:00 "
        ] {
            assertInvalid(board("timeWindow", [time, "18:00", "甲", "乙"]))
            assertInvalid(board("timeWindow", ["08:00", time, "甲", "乙"]))
        }

        assertInvalid(board("timeWindow", ["08:00", "08:00", "甲", "乙"]))
        assertInvalid(board("timeWindow", ["08:00", "18:00", "甲"]))
        assertInvalid(board("timeWindow", ["08:00", "18:00", "甲", "乙", "丙"]))
        assertInvalid(board("timeWindow", ["08:00", "18:00", "08:00", "乙"]))
    }

    // MARK: - 编码安全

    func testReceiptHasStableSortedJSONAndOnlyRequiredFields() throws {
        let subject = board("qa", ["公开选项甲", "公开选项乙"])
        let encoded = try XCTUnwrap(
            StudioKitProjection.answer(subject, values: ["1"])
        )

        let expected =
            "kit1:{\"challengeId\":\"\(challengeId.uuidString)\",\"values\":[\"1\"]}"

        XCTAssertEqual(encoded, expected)
        XCTAssertFalse(encoded.contains("公开选项"))
        XCTAssertFalse(encoded.contains(prompt))
        XCTAssertFalse(encoded.contains("\"kind\""))
        XCTAssertFalse(encoded.contains("\"number\""))
        XCTAssertFalse(encoded.contains("\"cards\""))

        try assertEncoded(subject, ["1"])
    }

    func testNewChallengeUsesNewIDAndRetryKeepsOriginalID() throws {
        let first = board("note")
        let second = board("note", challengeId: UUID())

        let initial = try XCTUnwrap(
            StudioKitProjection.answer(first, values: ["sealed"])
        )
        let retry = try XCTUnwrap(
            StudioKitProjection.answer(first, values: ["sealed"])
        )
        let next = try XCTUnwrap(
            StudioKitProjection.answer(second, values: ["sealed"])
        )

        XCTAssertEqual(initial, retry)
        XCTAssertNotEqual(initial, next)

        try assertEncoded(first, ["sealed"])
        try assertEncoded(second, ["sealed"])
    }

    func testValuesAreTrimmedAndNormalizedToNFC() throws {
        let subject = board("typeIn")
        let decomposed = "  Cafe\u{0301}　"
        let encoded = try XCTUnwrap(
            StudioKitProjection.answer(subject, values: [decomposed])
        )

        try assertEncoded(subject, [decomposed], expected: ["Café"])
        try assertEncoded(board("qa", cards(2)), [" 1 "], expected: ["1"])

        let data = Data(encoded.dropFirst("kit1:".count).utf8)
        let decoded = try JSONDecoder().decode(DecodedReceipt.self, from: data)

        XCTAssertTrue(
            try XCTUnwrap(decoded.values.first).utf8.elementsEqual("Café".utf8)
        )
    }

    func testJSONEscapingCannotAddFields() throws {
        let text = "城瘾\"],\"extra\":\"内容\\路径/结束"
        try assertEncoded(board("typeIn"), [text])
    }

    func testValuesRejectEmptyUnsafeAndOversizedInput() throws {
        let subject = board("typeIn")

        assertRejected(subject, [
            [],
            [""],
            [" "],
            ["　"],
            ["甲", "乙"],
            Array(repeating: "甲", count: 17),
            [String(repeating: "字", count: 81)],
            [String(repeating: "🌙", count: 81)],
            [String(repeating: "字", count: 8193)]
        ])

        for fragment in [
            "\0", "\t", "\n", "\r", "\u{000B}", "\u{001F}",
            "\u{007F}", "\u{0085}", "\u{200B}", "\u{2028}",
            "\u{2029}", "\u{202E}", "\u{2066}", "\u{FEFF}"
        ] {
            assertRejected(subject, [
                ["甲" + fragment + "乙"],
                [fragment + "甲"],
                ["甲" + fragment]
            ])
        }

        try assertEncoded(subject, [String(repeating: "🌙", count: 80)])
    }

    func testInvalidBoardNeverEncodesOtherwiseWellFormedValues() {
        XCTAssertNil(
            StudioKitProjection.answer(
                board("note", ["泄露材料"]),
                values: ["sealed"]
            )
        )
        XCTAssertNil(
            StudioKitProjection.answer(
                board("steps", cards(2), 301),
                values: ["archive", "0"]
            )
        )
        XCTAssertNil(
            StudioKitProjection.answer(
                board("dailySign", ["2023-02-29"]),
                values: ["day", "2023-02-29"]
            )
        )
    }

    func testDecimalGrammarAndOverflow() throws {
        let invalidNumbers = [
            "", "+1", "-1", "-0", "00", "01", "000001",
            "1.0", "1e2", "1 0", "０", "１２", "١",
            "1000000", "9223372036854775808",
            "18446744073709551616", String(repeating: "9", count: 80)
        ]

        let estimate = board("estimate", ["米"])

        for text in invalidNumbers {
            assertRejected(estimate, [[text]])
            assertRejected(board("qa", cards(2)), [[text]])
            assertRejected(board("steps", cards(2), 5), [["steps", text]])
        }

        try assertEncoded(estimate, ["0"])
        try assertEncoded(estimate, ["999999"])
        assertRejected(estimate, [["1", "2"]])
    }

    // MARK: - 各组回执结构

    func testChoiceIndicesUseDisplayedCards() throws {
        for kind in [
            "qa", "predict", "blindTaste", "trueFalse",
            "branch", "profile", "coinFlip", "random"
        ] {
            let subject = board(kind, cards(2))

            try assertEncoded(subject, ["0"])
            assertRejected(subject, [["2"], ["-1"], ["01"], ["0", "1"]])
        }

        assertRejected(board("musicCorner", cards(3)), [["3"], ["1", "2"]])
        assertRejected(board("diceRoll", cards(6), 2), [["6"], ["1", "2"]])
        assertRejected(board("hiddenObject", cards(3), 1), [["3"], ["1", "0"]])

        let image = board("imageGuess", ["moon", "月亮", "星星"])

        try assertEncoded(image, ["1"])
        try assertEncoded(image, ["2"])
        assertRejected(image, [["0"], ["3"], ["01"], ["1", "2"]])
    }

    func testPrivateNoteAndNameNeverAcceptUserContent() throws {
        try assertEncoded(board("note"), ["sealed"])
        try assertEncoded(board("diyName"), ["named"])

        assertRejected(board("note"), [
            ["我的短笺"],
            ["named"],
            ["sealed", "短笺"],
            ["SEALED"]
        ])

        assertRejected(board("diyName"), [
            ["我的名字"],
            ["sealed"],
            ["named", "名字"],
            ["NAMED"]
        ])
    }

    func testSortingRequiresCompleteDistinctPermutation() throws {
        for kind in ["sort", "silentOrder"] {
            let subject = board(kind, cards(4))

            try assertEncoded(subject, ["3", "1", "0", "2"])
            try assertEncoded(subject, ["0", "1", "2", "3"])

            assertRejected(subject, [
                ["0", "1", "2"],
                ["0", "1", "2", "3", "4"],
                ["0", "1", "1", "3"],
                ["0", "1", "2", "4"],
                ["0", "1", "02", "3"]
            ])
        }
    }

    func testMatchUsesAbsoluteRightColumnIndices() throws {
        let subject = board("match", cards(6))

        try assertEncoded(subject, ["5", "3", "4"])

        assertRejected(subject, [
            ["0", "1", "2"],
            ["2", "3", "4"],
            ["3", "3", "5"],
            ["3", "4", "6"],
            ["3", "4"],
            ["3", "4", "5", "0"]
        ])
    }

    func testClassificationPairsAndBarterShapes() throws {
        let classification = board("classify", cards(3))

        try assertEncoded(classification, ["1", "0", "1"])
        try assertEncoded(classification, ["0", "0", "0"])

        assertRejected(classification, [
            ["0", "1"],
            ["0", "1", "2"],
            ["0", "01", "1"],
            ["甲", "乙", "甲"]
        ])

        for kind in ["compare", "pricePair"] {
            let subject = board(kind, cards(4))

            try assertEncoded(subject, ["0", "3"])

            assertRejected(subject, [
                ["0"],
                ["1", "1"],
                ["3", "0"],
                ["0", "4"],
                ["0", "1", "2"]
            ])
        }

        let barter = board("barter", cards(6))

        try assertEncoded(barter, ["2", "3"])
        assertRejected(barter, [
            ["0", "2"],
            ["3", "4"],
            ["5", "0"],
            ["1", "6"],
            ["1"],
            ["1", "3", "4"]
        ])
    }

    func testTimedReceiptsAndAccessibleAlternatives() throws {
        let timed = [
            board("reaction", [], 300),
            board("countdown", [], 3),
            board("stopwatch", [], 2)
        ]

        for subject in timed {
            try assertEncoded(subject, ["accessible", "4"])
            try assertEncoded(subject, ["ms", "1"])
            try assertEncoded(subject, ["ms", "999999"])

            assertRejected(subject, [
                ["ms"],
                ["ms", "0"],
                ["ms", "-1"],
                ["ms", "01"],
                ["ms", "1000000"],
                ["seconds", "2"],
                ["accessible", "3"],
                ["accessible", "04"],
                ["accessible", "4", "0"]
            ])
        }
    }

    func testShakeHoldAndSlowTaskReceipts() throws {
        let shake = board("ballShake", [], 6)

        try assertEncoded(shake, ["shake", "6"])
        try assertEncoded(shake, ["tap", "6"])

        assertRejected(shake, [
            ["shake"],
            ["tap", "5"],
            ["shake", "06"],
            ["shake", "25"],
            ["voice", "6"],
            ["tap", "6", "6"]
        ])

        let hold = board("quietHold", [], 4)

        try assertEncoded(hold, ["still", "4"])
        try assertEncoded(hold, ["hold", "999999"])

        assertRejected(hold, [
            ["still", "-1"],
            ["hold", "1000000"],
            ["hold", "4.5"],
            ["tap", "4"],
            ["still", "4", "5"]
        ])

        let slow = board("slowTask", [], 10)

        try assertEncoded(slow, ["seconds", "10"])
        try assertEncoded(slow, ["seconds", "999999"])

        assertRejected(slow, [
            ["seconds", "01"],
            ["seconds", "1000000"],
            ["ms", "10000"],
            ["seconds"]
        ])
    }

    func testJigsawScratchAndBingoReceiptShapes() throws {
        let jigsaw = board("jigsaw", ["leaf"])
        let solved = (0..<9).map { String($0) }

        try assertEncoded(jigsaw, solved)

        assertRejected(jigsaw, [
            Array(solved.dropLast()),
            solved + ["9"],
            ["0", "1", "2", "3", "4", "5", "6", "7", "7"],
            ["1", "0", "2", "3", "4", "5", "6", "7", "8"]
        ])

        let scratch = board("scratchCard", ["公开线索"])

        try assertEncoded(scratch, ["scratch", "60"])
        try assertEncoded(scratch, ["scratch", "100"])

        assertRejected(scratch, [
            ["scratch", "59"],
            ["scratch", "101"],
            ["scratch", "060"],
            ["scratch", "60%"],
            ["scratch"],
            ["tap", "60"]
        ])

        let bingo = board("bingo", cards(9))

        try assertEncoded(bingo, ["0", "1", "2"])
        try assertEncoded(bingo, ["2", "4", "6"])

        assertRejected(bingo, [
            ["0", "1"],
            ["0", "1", "2", "3"],
            ["0", "0", "1"],
            ["2", "1", "0"],
            ["0", "1", "9"],
            ["0", "01", "2"]
        ])
    }

    func testHangmanAndMixerReceiptShapes() throws {
        let hangman = board("hangman", ["甲", "乙", "丙", "丁", "🌙"], 3)

        try assertEncoded(hangman, ["甲🌙甲"])

        assertRejected(hangman, [
            ["甲乙"],
            ["甲乙丙丁"],
            ["甲乙戊"],
            ["甲", "乙", "丙"]
        ])

        let mixer = board("mixer", cards(4))

        try assertEncoded(mixer, ["0", "1", "2", "3"])
        try assertEncoded(mixer, ["0", "0", "0", "0"])

        assertRejected(mixer, [
            ["0", "1", "2"],
            ["0", "1", "2", "3", "0"],
            ["0", "1", "2", "4"],
            ["0", "1", "-1", "3"],
            ["0", "1", "02", "3"]
        ])
    }

    func testShoutOnlyAcceptsExplicitReceiptForms() throws {
        let subject = board("shout")

        try assertEncoded(subject, ["voice"])
        try assertEncoded(subject, ["tap", "4"])

        assertRejected(subject, [
            ["voice", "4"],
            ["tap"],
            ["tap", "3"],
            ["tap", "04"],
            ["accessible", "4"],
            ["音频数据"]
        ])
    }

    func testDailySignUsesLockedDateAcrossDays() throws {
        let subject = board("dailySign", ["2000-02-29"])

        try assertEncoded(subject, ["day", "2000-02-29"])

        assertRejected(subject, [
            ["day", "2000-03-01"],
            ["day", "2000-2-29"],
            ["2000-02-29"],
            ["day", "2000-02-29", "额外参数"]
        ])
    }

    func testTimeWindowHasIndependentArchiveRoute() throws {
        let subject = board("timeWindow", ["23:30", "04:30", "甲", "乙"])

        try assertEncoded(subject, ["window"])
        try assertEncoded(subject, ["archive", "2"])
        try assertEncoded(subject, ["archive", "3"])

        assertRejected(subject, [
            ["window", "23:30"],
            ["archive", "0"],
            ["archive", "1"],
            ["archive", "4"],
            ["archive", "02"],
            ["archive", "甲"],
            ["archive", "2", "3"]
        ])
    }

    func testDeviceKindsAllowExactlyTwoArchiveIndices() throws {
        let subjects = [
            board("steps", cards(2), 5),
            board("walk", cards(2), 10),
            board("photoCheck", cards(2), 2),
            board("scan", cards(2)),
            board("compass", cards(2), 359)
        ]

        for subject in subjects {
            try assertEncoded(subject, ["archive", "0"])
            try assertEncoded(subject, ["archive", "1"])

            assertRejected(subject, [
                ["archive"],
                ["archive", "-1"],
                ["archive", "2"],
                ["archive", "01"],
                ["archive", "0", "1"],
                ["window"],
                ["accessible", "4"]
            ])
        }
    }

    func testDeviceReceiptTagsAndNumericDomains() throws {
        let steps = board("steps", cards(2), 5)
        let walk = board("walk", cards(2), 10)
        let photo = board("photoCheck", cards(2), 2)
        let compass = board("compass", cards(2), 0)

        try assertEncoded(steps, ["steps", "999999"])
        try assertEncoded(walk, ["meters", "999999"])
        try assertEncoded(photo, ["vision", "2"])
        try assertEncoded(compass, ["bearing", "0"])
        try assertEncoded(compass, ["bearing", "359"])

        assertRejected(steps, [
            ["meters", "10"],
            ["steps", "1000000"],
            ["steps", "-5"],
            ["steps", "5", "6"]
        ])

        assertRejected(walk, [
            ["steps", "10"],
            ["meters", "10.5"],
            ["meters", "1000000"]
        ])

        assertRejected(photo, [
            ["vision", "3"],
            ["vision", "-1"],
            ["vision", "02"],
            ["photo", "2"]
        ])

        assertRejected(compass, [
            ["bearing", "360"],
            ["bearing", "-1"],
            ["bearing", "001"],
            ["bearing", "1.5"],
            ["compass", "0"]
        ])
    }

    func testScanCodeRequiresExactASCIIGrammar() throws {
        let subject = board("scan", ["档案甲", "档案乙"])

        try assertEncoded(subject, ["scan", "CHEIN-A09"])
        try assertEncoded(
            subject,
            ["scan", "CHEIN-" + String(repeating: "Z", count: 24)]
        )

        let invalidCodes = [
            "CHEIN-",
            "CHEIN-A1",
            "CHEIN-" + String(repeating: "A", count: 25),
            "chein-ABC",
            "CHEIN-abc",
            "CHEIN-A_B",
            "CHEIN-A-B",
            "CHEIN-A B",
            "CHEIN-甲乙丙",
            "CHEIN-ＡＢＣ",
            "CHEIN-１２３",
            "CHEIN-ABC|DEF",
            "XCHEIN-ABC",
            "CHEIN:ABC"
        ]

        for code in invalidCodes {
            assertRejected(subject, [["scan", code]])
        }

        assertRejected(subject, [
            ["scan"],
            ["CHEIN-ABC"],
            ["scan", "CHEIN-ABC", "额外参数"],
            ["vision", "1"]
        ])
    }

    // MARK: - 投影层不判题

    func testProjectionDoesNotEvaluateCorrectnessOrPerformance() throws {
        let choice = board("qa", ["选项甲", "选项乙"])

        try assertEncoded(choice, ["0"])
        try assertEncoded(choice, ["1"])

        try assertEncoded(board("estimate", ["米"]), ["999999"])
        try assertEncoded(board("typeIn"), ["任意合法短答"])
        try assertEncoded(board("reaction", [], 300), ["ms", "301"])
        try assertEncoded(board("stopwatch", [], 5), ["ms", "9000"])
        try assertEncoded(board("countdown", [], 3), ["ms", "4000"])
        try assertEncoded(board("quietHold", [], 10), ["still", "2"])
        try assertEncoded(board("slowTask", [], 10), ["seconds", "1"])
        try assertEncoded(board("steps", cards(2), 100), ["steps", "5"])
        try assertEncoded(board("walk", cards(2), 100), ["meters", "10"])
        try assertEncoded(board("compass", cards(2), 0), ["bearing", "180"])
        try assertEncoded(board("bingo", cards(9)), ["0", "1", "4"])
    }
}
