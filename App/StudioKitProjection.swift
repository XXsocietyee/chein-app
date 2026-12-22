import Foundation

enum StudioKitProjection {
    private static let prefix = "kit1:"
    private static let maximumBytes = 8192

    private static let icons: Set<String> = [
        "moon", "sun", "star", "leaf", "key",
        "boat", "bird", "clock", "door", "bell"
    ]

    private struct Receipt: Encodable {
        let challengeId: UUID
        let values: [String]
    }

    // Editor and player must accept the same prompt without altering the authored bytes.
    static func promptIssue(_ text: String) -> String? {
        let limit = 4096
        guard !safeText(text, limit: limit, multiline: true) else { return nil }
        return text.unicodeScalars.count > limit
            ? "玩法库剧情最多 4096 字，请缩短剧情。"
            : "请将玩法库剧情中的制表符、不可见字符或组合表情换成普通文字。"
    }

    /// 仅验证公开板面。题面必须与调用方持有的原始 UTF-8 内容完全一致。
    static func valid(_ board: StudioKitBoard, prompt: String) -> Bool {
        guard StudioKitRules.kinds.contains(board.kind),
              promptIssue(board.prompt) == nil,
              board.prompt.utf8.elementsEqual(prompt.utf8),
              board.cards.count <= 16,
              board.cards.allSatisfy(validCard),
              Set(board.cards).count == board.cards.count else {
            return false
        }

        let cards = board.cards
        let count = cards.count
        let number = board.number

        switch board.kind {
        case "qa", "predict", "compare", "pricePair", "classify":
            return (2...8).contains(count) && number == 0

        case "blindTaste":
            return (2...6).contains(count) && number == 0

        case "musicCorner":
            return (3...8).contains(count) && number == 0

        case "trueFalse":
            return count == 2 && number == 0

        case "branch":
            return (2...4).contains(count) && number == 0

        case "profile":
            return (2...6).contains(count) && number == 0

        case "estimate":
            return count == 1 && number == 0

        case "typeIn", "note", "diyName", "shout":
            return cards.isEmpty && number == 0

        case "sort", "silentOrder":
            return (2...8).contains(count) && number == 0

        case "match", "barter":
            return (4...8).contains(count)
                && count.isMultiple(of: 2)
                && number == 0

        case "coinFlip":
            return count == 2 && cards.indices.contains(number)

        case "diceRoll":
            return count == 6 && cards.indices.contains(number)

        case "random":
            return (2...8).contains(count) && cards.indices.contains(number)

        case "reaction":
            return cards.isEmpty && (300...10_000).contains(number)

        case "ballShake":
            return cards.isEmpty && (3...24).contains(number)

        case "quietHold":
            return cards.isEmpty && (2...15).contains(number)

        case "countdown":
            return cards.isEmpty && (3...30).contains(number)

        case "stopwatch", "slowTask":
            return cards.isEmpty && (2...30).contains(number)

        case "imageGuess":
            return (3...7).contains(count)
                && icons.contains(cards[0])
                && number == 0

        case "jigsaw":
            return count == 1 && icons.contains(cards[0]) && number == 0

        case "scratchCard":
            return count == 1 && number == 0

        case "hiddenObject":
            return (3...8).contains(count) && cards.indices.contains(number)

        case "bingo":
            return count == 9 && number == 0

        case "hangman":
            return (5...16).contains(count)
                && (2...8).contains(number)
                && cards.allSatisfy { $0.unicodeScalars.count == 1 }

        case "mixer":
            return (2...4).contains(count) && number == 0

        case "dailySign":
            return count == 1 && validDate(cards[0]) && number == 0

        case "timeWindow":
            return count == 4
                && validTime(cards[0])
                && validTime(cards[1])
                && cards[0] != cards[1]
                && number == 0

        case "steps":
            return count == 2 && (5...300).contains(number)

        case "walk":
            return count == 2 && (10...300).contains(number)

        case "photoCheck":
            return count == 2 && (0...2).contains(number)

        case "scan":
            return count == 2 && number == 0

        case "compass":
            return count == 2 && (0...359).contains(number)

        default:
            return false
        }
    }

    /// 编码 TEST 排练回执。仅检查板面、参数结构和公开取值域。
    /// 正确答案、完成条件、时段、成绩和奖励均由调用方或服务端处理。
    static func answer(_ board: StudioKitBoard, values: [String]) -> String? {
        guard valid(board, prompt: board.prompt),
              (1...16).contains(values.count) else {
            return nil
        }

        var normalized: [String] = []
        normalized.reserveCapacity(values.count)

        for value in values {
            guard safeText(value, limit: 80, multiline: false) else {
                return nil
            }

            let text = value
                .precomposedStringWithCanonicalMapping
                .trimmingCharacters(in: .whitespacesAndNewlines)

            guard !text.isEmpty,
                  safeText(text, limit: 80, multiline: false) else {
                return nil
            }

            normalized.append(text)
        }

        guard validValues(normalized, for: board) else {
            return nil
        }

        let receipt = Receipt(
            challengeId: board.challengeId,
            values: normalized
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]

        guard let data = try? encoder.encode(receipt),
              data.count <= maximumBytes - prefix.utf8.count,
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }

        return prefix + json
    }

    // MARK: - 公开文本

    private static func safeText(
        _ text: String,
        limit: Int,
        multiline: Bool
    ) -> Bool {
        var count = 0

        for scalar in text.unicodeScalars {
            count += 1
            guard count <= limit else {
                return false
            }

            if multiline && (scalar.value == 10 || scalar.value == 13) {
                continue
            }

            switch scalar.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator:
                return false
            default:
                break
            }
        }

        return true
    }

    private static func validCard(_ card: String) -> Bool {
        guard !card.isEmpty,
              safeText(card, limit: 80, multiline: false),
              !card.unicodeScalars.contains(where: { $0.value == 124 }),
              card.utf8.elementsEqual(
                card.trimmingCharacters(in: .whitespacesAndNewlines).utf8
              ) else {
            return false
        }

        let normalized = card.precomposedStringWithCanonicalMapping
        return safeText(normalized, limit: 80, multiline: false)
    }

    // MARK: - 时间与日期

    private static func fixedDigits(
        _ field: Substring,
        width: Int
    ) -> Int? {
        guard field.utf8.count == width,
              field.utf8.allSatisfy({ (48...57).contains($0) }) else {
            return nil
        }

        return Int(field)
    }

    private static func validTime(_ text: String) -> Bool {
        guard text.utf8.count == 5 else {
            return false
        }

        let parts = text.split(
            separator: ":",
            omittingEmptySubsequences: false
        )

        guard parts.count == 2,
              let hour = fixedDigits(parts[0], width: 2),
              let minute = fixedDigits(parts[1], width: 2) else {
            return false
        }

        return (0...23).contains(hour) && (0...59).contains(minute)
    }

    /// 校验锁版日期的公历格式，不依赖设备时区、当前日期或用户日历。
    private static func validDate(_ text: String) -> Bool {
        guard text.utf8.count == 10 else {
            return false
        }

        let parts = text.split(
            separator: "-",
            omittingEmptySubsequences: false
        )

        guard parts.count == 3,
              let year = fixedDigits(parts[0], width: 4),
              let month = fixedDigits(parts[1], width: 2),
              let day = fixedDigits(parts[2], width: 2),
              (1...9999).contains(year),
              (1...12).contains(month) else {
            return false
        }

        let leapYear = year.isMultiple(of: 400)
            || (year.isMultiple(of: 4) && !year.isMultiple(of: 100))

        let monthLengths = [
            31, leapYear ? 29 : 28, 31, 30,
            31, 30, 31, 31, 30, 31, 30, 31
        ]

        return (1...monthLengths[month - 1]).contains(day)
    }

    // MARK: - 回执结构

    /// 仅接受无符号、无前导零的 ASCII 十进制整数。
    private static func decimal(
        _ text: String,
        in bounds: ClosedRange<Int> = 0...999_999
    ) -> Int? {
        let bytes = text.utf8

        guard (1...6).contains(bytes.count),
              bytes.count == 1 || bytes.first != 48,
              bytes.allSatisfy({ (48...57).contains($0) }),
              let value = Int(text),
              bounds.contains(value) else {
            return nil
        }

        return value
    }

    private static func validScanCode(_ text: String) -> Bool {
        guard text.hasPrefix("CHEIN-") else {
            return false
        }

        let suffix = text.utf8.dropFirst(6)

        return (3...24).contains(suffix.count)
            && suffix.allSatisfy {
                (65...90).contains($0) || (48...57).contains($0)
            }
    }

    private static func validValues(
        _ values: [String],
        for board: StudioKitBoard
    ) -> Bool {
        guard let first = values.first else {
            return false
        }

        let cards = board.cards
        let count = cards.count

        func indices(
            _ requiredCount: Int,
            in range: Range<Int>,
            ascending: Bool = false
        ) -> Bool {
            guard values.count == requiredCount else {
                return false
            }

            var seen = Set<Int>()
            var previous: Int?

            for text in values {
                guard let index = decimal(text),
                      range.contains(index),
                      seen.insert(index).inserted else {
                    return false
                }

                if ascending, let previous, index <= previous {
                    return false
                }

                previous = index
            }

            return true
        }

        func taggedNumber(
            _ tags: [String],
            in bounds: ClosedRange<Int>
        ) -> Bool {
            values.count == 2
                && tags.contains(first)
                && decimal(values[1], in: bounds) != nil
        }

        func archive() -> Bool {
            taggedNumber(["archive"], in: 0...1)
        }

        switch board.kind {
        case "qa", "predict", "blindTaste", "musicCorner", "trueFalse",
             "branch", "profile", "coinFlip", "diceRoll", "random",
             "hiddenObject":
            return indices(1, in: cards.indices)

        case "estimate":
            return values.count == 1 && decimal(first) != nil

        case "typeIn":
            return values.count == 1

        case "note":
            return values == ["sealed"]

        case "diyName":
            return values == ["named"]

        case "sort", "silentOrder":
            return indices(count, in: cards.indices)

        case "match":
            let half = count / 2
            return indices(half, in: half..<count)

        case "classify":
            return values.count == count
                && values.allSatisfy { $0 == "0" || $0 == "1" }

        case "compare", "pricePair":
            return indices(2, in: cards.indices, ascending: true)

        case "barter":
            let half = count / 2

            guard values.count == 2,
                  let held = decimal(values[0]),
                  let requested = decimal(values[1]) else {
                return false
            }

            return (0..<half).contains(held)
                && (half..<count).contains(requested)

        case "reaction", "countdown", "stopwatch":
            return values == ["accessible", "4"]
                || taggedNumber(["ms"], in: 1...999_999)

        case "ballShake":
            return taggedNumber(["shake", "tap"], in: 3...24)
                && values[1] == String(board.number)

        case "quietHold":
            return taggedNumber(["still", "hold"], in: 0...999_999)

        case "imageGuess":
            return indices(1, in: 1..<count)

        case "jigsaw":
            return indices(9, in: 0..<9, ascending: true)

        case "scratchCard":
            return taggedNumber(["scratch"], in: 60...100)

        case "bingo":
            return indices(3, in: cards.indices, ascending: true)

        case "hangman":
            guard values.count == 1,
                  first.unicodeScalars.count == board.number else {
                return false
            }

            let available = Set(cards)
            return first.unicodeScalars.allSatisfy {
                available.contains(String($0))
            }

        case "mixer":
            return values.count == count
                && values.allSatisfy { decimal($0, in: 0...3) != nil }

        case "shout":
            return values == ["voice"] || values == ["tap", "4"]

        case "slowTask":
            return taggedNumber(["seconds"], in: 0...999_999)

        case "dailySign":
            return values == ["day", cards[0]]

        case "timeWindow":
            return values == ["window"]
                || taggedNumber(["archive"], in: 2...3)

        case "steps":
            return archive()
                || taggedNumber(["steps"], in: 0...999_999)

        case "walk":
            return archive()
                || taggedNumber(["meters"], in: 0...999_999)

        case "photoCheck":
            return archive()
                || taggedNumber(["vision"], in: 0...2)

        case "scan":
            return archive()
                || (values.count == 2
                    && first == "scan"
                    && validScanCode(values[1]))

        case "compass":
            return archive()
                || taggedNumber(["bearing"], in: 0...359)

        default:
            return false
        }
    }
}
