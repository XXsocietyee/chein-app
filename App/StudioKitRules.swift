import Foundation

struct StudioKitBoard: Codable, Equatable, Sendable {
    let kind: String
    let cards: [String]
    let prompt: String
    let number: Int
    let challengeId: UUID
}

enum StudioKitRules {
    static let kinds: [String] = [
        "qa", "predict", "blindTaste", "musicCorner", "trueFalse",
        "branch", "profile", "estimate", "typeIn", "note", "diyName",
        "sort", "silentOrder", "match", "classify", "compare", "pricePair",
        "barter", "coinFlip", "diceRoll", "random", "reaction", "ballShake",
        "quietHold", "countdown", "stopwatch", "imageGuess", "jigsaw",
        "scratchCard", "hiddenObject", "bingo", "hangman", "mixer", "shout",
        "slowTask", "dailySign", "timeWindow", "steps", "walk", "photoCheck",
        "scan", "compass"
    ]

    private struct Parsed {
        let cards: [String]
        var text: [String] = []
        var integers: [Int] = []
    }

    private static let icons: Set<String> = [
        "moon", "sun", "star", "leaf", "key",
        "boat", "bird", "clock", "door", "bell"
    ]

    static func issue(_ kind: String, _ a: String, _ b: String) -> String? {
        let key = normalized(kind)
        guard kind == key, kinds.contains(key) else {
            return "不支持此玩法。"
        }
        guard parse(key, a, b) != nil else {
            return invalidReason(for: key)
        }
        return nil
    }

    static func open(
        _ kind: String,
        _ a: String,
        _ b: String,
        prompt: String,
        challengeId: UUID,
        now: Date
    ) -> StudioKitBoard? {
        let key = normalized(kind)
        guard kind == key, let parsed = parse(key, a, b) else { return nil }

        var cards = parsed.cards
        var number = projectedNumber(key, parsed)

        switch key {
        case "sort", "silentOrder":
            cards = shuffledDifferently(cards)

        case "match":
            let half = cards.count / 2
            cards = Array(cards.prefix(half))
                + shuffledDifferently(Array(cards.suffix(half)))

        case "hangman":
            cards = shuffledDifferently(cards)

        case "coinFlip", "diceRoll", "random":
            guard !cards.isEmpty else { return nil }
            number = Int.random(in: cards.indices)

        case "dailySign":
            guard let day = beijingDay(now) else { return nil }
            cards = [day]

        default:
            break
        }

        return StudioKitBoard(
            kind: key,
            cards: cards,
            prompt: prompt,
            number: number,
            challengeId: challengeId
        )
    }

    static func accepts(
        _ board: StudioKitBoard,
        _ a: String,
        _ b: String,
        _ values: [String],
        now: Date
    ) -> Bool {
        guard board.kind == normalized(board.kind),
              let parsed = parse(board.kind, a, b),
              matchesProjection(board, parsed),
              let values = normalizedValues(values)
        else {
            return false
        }

        switch board.kind {
        case "qa", "predict", "blindTaste", "musicCorner", "trueFalse",
             "imageGuess", "hiddenObject":
            return values == parsed.integers.map { String($0) }

        case "branch", "profile":
            return values.count == 1
                && integer(values[0], maximum: board.cards.count - 1) != nil

        case "estimate":
            guard parsed.integers.count == 2,
                  values.count == 1,
                  let actual = integer(values[0], maximum: 999_999)
            else {
                return false
            }
            return abs(actual - parsed.integers[0]) <= parsed.integers[1]

        case "typeIn", "hangman":
            return values == parsed.text

        case "note":
            return values == ["sealed"]

        case "diyName":
            return values == ["named"]

        case "sort", "silentOrder":
            guard let indices = indices(
                values,
                count: board.cards.count,
                allowed: board.cards.indices
            ) else {
                return false
            }
            return indices.map { board.cards[$0] } == parsed.cards

        case "match":
            let half = board.cards.count / 2
            guard let indices = indices(
                values,
                count: half,
                allowed: half..<board.cards.count
            ) else {
                return false
            }
            return indices.map { board.cards[$0] }
                == Array(parsed.cards.suffix(half))

        case "classify", "compare", "pricePair", "barter", "mixer":
            return values == parsed.integers.map { String($0) }

        case "coinFlip", "diceRoll", "random":
            return values == [String(board.number)]

        case "reaction", "countdown", "stopwatch":
            if values == ["accessible", "4"] {
                return true
            }
            guard values.count == 2,
                  values[0] == "ms",
                  let actual = integer(values[1], minimum: 1, maximum: 999_999),
                  let target = parsed.integers.first
            else {
                return false
            }
            switch board.kind {
            case "reaction":
                return actual <= target
            case "countdown":
                return actual <= target * 1_000
            default:
                return abs(actual - target * 1_000) <= 500
            }

        case "ballShake":
            guard values.count == 2,
                  values[0] == "shake" || values[0] == "tap",
                  let target = parsed.integers.first
            else {
                return false
            }
            return values[1] == String(target)

        case "quietHold":
            guard values.count == 2,
                  values[0] == "still" || values[0] == "hold",
                  let actual = integer(values[1], maximum: 999_999),
                  let target = parsed.integers.first
            else {
                return false
            }
            return actual >= target

        case "jigsaw":
            return values == (0..<9).map { String($0) }

        case "scratchCard":
            return values.count == 2
                && values[0] == "scratch"
                && integer(values[1], minimum: 60, maximum: 100) != nil

        case "bingo":
            guard let selected = indices(values, count: 3, allowed: 0..<9),
                  selected == selected.sorted()
            else {
                return false
            }
            let lines = [
                [0, 1, 2], [3, 4, 5], [6, 7, 8],
                [0, 3, 6], [1, 4, 7], [2, 5, 8],
                [0, 4, 8], [2, 4, 6]
            ]
            return lines.contains(selected)

        case "shout":
            return values == ["voice"] || values == ["tap", "4"]

        case "slowTask":
            guard values.count == 2,
                  values[0] == "seconds",
                  let actual = integer(values[1], maximum: 999_999),
                  let target = parsed.integers.first
            else {
                return false
            }
            return actual >= target

        case "dailySign":
            guard let day = board.cards.first else { return false }
            return values == ["day", day]

        case "timeWindow":
            guard parsed.integers.count == 3 else { return false }
            if values == ["archive", String(parsed.integers[2])] {
                return true
            }
            guard values == ["window"],
                  let parts = beijingComponents(now),
                  let hour = parts.hour,
                  let minute = parts.minute
            else {
                return false
            }
            let current = hour * 60 + minute
            let start = parsed.integers[0]
            let end = parsed.integers[1]
            if start < end {
                return current >= start && current < end
            }
            return current >= start || current < end

        case "steps", "walk", "photoCheck", "scan", "compass":
            guard parsed.integers.count == 2 else { return false }
            if values == ["archive", String(parsed.integers[1])] {
                return true
            }
            guard values.count == 2 else { return false }
            let target = parsed.integers[0]

            switch board.kind {
            case "steps":
                guard values[0] == "steps",
                      let actual = integer(values[1], maximum: 999_999)
                else {
                    return false
                }
                return actual >= target

            case "walk":
                guard values[0] == "meters",
                      let actual = integer(values[1], maximum: 999_999)
                else {
                    return false
                }
                return actual >= target

            case "photoCheck":
                return values == ["vision", String(target)]

            case "scan":
                guard let code = parsed.text.first else { return false }
                return values == ["scan", code]

            default:
                guard values[0] == "bearing",
                      let actual = integer(values[1], maximum: 359)
                else {
                    return false
                }
                let difference = abs(actual - target)
                return min(difference, 360 - difference) <= 15
            }

        default:
            return false
        }
    }

    /// 仅在 accepts 返回 true 后调用；此方法不替代回执校验。
    static func consequence(
        _ board: StudioKitBoard,
        _ b: String,
        _ values: [String]
    ) -> String {
        let result = rawConsequence(board, b, values)
        guard !result.isEmpty else { return "" }
        switch board.kind {
        case "coinFlip", "diceRoll", "random": return "结果：\(result)。"
        default: return result
        }
    }

    // The channel returns the chosen text without the local player's presentation punctuation.
    static func rawConsequence(
        _ board: StudioKitBoard,
        _ b: String,
        _ values: [String]
    ) -> String {
        guard let values = normalizedValues(values) else { return "" }

        switch board.kind {
        case "branch", "profile":
            let maximum = board.kind == "branch" ? 4 : 6
            let outcomes = secretLines(b)
            guard board.number == 0,
                  validCards(board.cards, minimum: 2, maximum: maximum),
                  outcomes.count == board.cards.count,
                  outcomes.allSatisfy({ validText($0, maximum: 300) }),
                  values.count == 1,
                  let index = integer(values[0], maximum: outcomes.count - 1)
            else {
                return ""
            }
            return outcomes[index]

        case "coinFlip", "diceRoll", "random":
            let minimum = board.kind == "diceRoll" ? 6 : 2
            let maximum: Int
            switch board.kind {
            case "coinFlip": maximum = 2
            case "diceRoll": maximum = 6
            default: maximum = 8
            }
            guard normalized(b).isEmpty,
                  validCards(board.cards, minimum: minimum, maximum: maximum),
                  board.cards.indices.contains(board.number),
                  values == [String(board.number)]
            else {
                return ""
            }
            return board.cards[board.number]

        default:
            return ""
        }
    }

    private static func parse(_ kind: String, _ a: String, _ b: String) -> Parsed? {
        guard kinds.contains(kind), plain(a, lines: true),
              plain(b, lines: kind == "branch" || kind == "profile") else { return nil }
        let rows = publicLines(a)
        let secret = normalized(b)

        switch kind {
        case "qa", "predict", "blindTaste", "musicCorner", "trueFalse":
            let minimum = kind == "musicCorner" ? 3 : 2
            let maximum: Int
            switch kind {
            case "trueFalse": maximum = 2
            case "blindTaste": maximum = 6
            default: maximum = 8
            }
            guard validCards(rows, minimum: minimum, maximum: maximum),
                  validText(secret, maximum: 80),
                  let answer = rows.firstIndex(of: secret)
            else {
                return nil
            }
            return Parsed(cards: rows, integers: [answer])

        case "branch", "profile":
            let outcomes = secretLines(b)
            guard validCards(
                rows, minimum: 2, maximum: kind == "branch" ? 4 : 6
            ),
            outcomes.count == rows.count,
            outcomes.allSatisfy({ validText($0, maximum: 300) })
            else {
                return nil
            }
            return Parsed(cards: rows, text: outcomes)

        case "estimate":
            guard validCards(rows, minimum: 1, maximum: 1),
                  let parts = fields(secret, count: 2),
                  let target = integer(parts[0], maximum: 999_999),
                  let tolerance = integer(parts[1], maximum: 999_999)
            else {
                return nil
            }
            return Parsed(cards: rows, integers: [target, tolerance])

        case "typeIn":
            guard rows.isEmpty, validText(secret, maximum: 80) else {
                return nil
            }
            return Parsed(cards: [], text: [secret])

        case "note", "diyName", "shout", "dailySign":
            guard rows.isEmpty, secret.isEmpty else { return nil }
            return Parsed(cards: [])

        case "sort", "silentOrder":
            guard secret.isEmpty,
                  validCards(rows, minimum: 2, maximum: 8)
            else {
                return nil
            }
            return Parsed(cards: rows)

        case "match":
            guard secret.isEmpty, (2...4).contains(rows.count) else {
                return nil
            }
            var left: [String] = []
            var right: [String] = []
            for row in rows {
                guard let pair = fields(row, count: 2),
                      pair.allSatisfy({ validText($0, maximum: 80) })
                else {
                    return nil
                }
                left.append(pair[0])
                right.append(pair[1])
            }
            let cards = left + right
            guard validCards(cards, minimum: 4, maximum: 8) else {
                return nil
            }
            return Parsed(cards: cards)

        case "classify":
            guard secret.isEmpty, (2...8).contains(rows.count) else {
                return nil
            }
            var cards: [String] = []
            var labels: [Int] = []
            for row in rows {
                guard let pair = fields(row, count: 2),
                      validText(pair[0], maximum: 80),
                      pair[1] == "甲" || pair[1] == "乙"
                else {
                    return nil
                }
                cards.append(pair[0])
                labels.append(pair[1] == "甲" ? 0 : 1)
            }
            guard validCards(cards, minimum: 2, maximum: 8),
                  Set(labels) == Set([0, 1])
            else {
                return nil
            }
            return Parsed(cards: cards, integers: labels)

        case "compare", "pricePair", "barter":
            let countsAreValid = kind != "barter"
                || [4, 6, 8].contains(rows.count)
            guard countsAreValid,
                  validCards(rows, minimum: 2, maximum: 8),
                  let pair = fields(secret, count: 2),
                  let first = rows.firstIndex(of: pair[0]),
                  let second = rows.firstIndex(of: pair[1]),
                  first != second
            else {
                return nil
            }
            if kind == "barter" {
                let half = rows.count / 2
                guard first < half, second >= half else { return nil }
                return Parsed(cards: rows, integers: [first, second])
            }
            return Parsed(cards: rows, integers: [first, second].sorted())

        case "coinFlip", "diceRoll", "random":
            let minimum = kind == "diceRoll" ? 6 : 2
            let maximum: Int
            switch kind {
            case "coinFlip": maximum = 2
            case "diceRoll": maximum = 6
            default: maximum = 8
            }
            guard secret.isEmpty,
                  validCards(rows, minimum: minimum, maximum: maximum)
            else {
                return nil
            }
            return Parsed(cards: rows)

        case "reaction", "ballShake", "quietHold", "countdown",
             "stopwatch", "slowTask":
            let range: ClosedRange<Int>
            switch kind {
            case "reaction": range = 300...10_000
            case "ballShake": range = 3...24
            case "quietHold": range = 2...15
            case "countdown": range = 3...30
            default: range = 2...30
            }
            guard rows.isEmpty,
                  let target = integer(
                    secret, minimum: range.lowerBound, maximum: range.upperBound
                  )
            else {
                return nil
            }
            return Parsed(cards: [], integers: [target])

        case "imageGuess":
            guard validCards(rows, minimum: 3, maximum: 7),
                  let icon = rows.first, icons.contains(icon),
                  validText(secret, maximum: 80),
                  let answer = rows.firstIndex(of: secret),
                  answer > 0
            else {
                return nil
            }
            return Parsed(cards: rows, integers: [answer])

        case "jigsaw":
            guard secret.isEmpty,
                  rows.count == 1,
                  let icon = rows.first, icons.contains(icon)
            else {
                return nil
            }
            return Parsed(cards: rows)

        case "scratchCard":
            guard secret.isEmpty,
                  validCards(rows, minimum: 1, maximum: 1)
            else {
                return nil
            }
            return Parsed(cards: rows)

        case "hiddenObject":
            guard validCards(rows, minimum: 3, maximum: 8),
                  validText(secret, maximum: 80),
                  let answer = rows.firstIndex(of: secret)
            else {
                return nil
            }
            return Parsed(cards: rows, integers: [answer])

        case "bingo":
            guard secret.isEmpty,
                  validCards(rows, minimum: 9, maximum: 9)
            else {
                return nil
            }
            return Parsed(cards: rows)

        case "hangman":
            guard validCards(rows, minimum: 5, maximum: 16),
                  rows.allSatisfy({ $0.unicodeScalars.count == 1 }),
                  validText(secret, maximum: 8),
                  (2...8).contains(secret.unicodeScalars.count)
            else {
                return nil
            }
            let available = Set(rows)
            guard secret.unicodeScalars.allSatisfy({
                available.contains(String($0))
            }) else {
                return nil
            }
            return Parsed(
                cards: rows,
                text: [secret],
                integers: [secret.unicodeScalars.count]
            )

        case "mixer":
            guard validCards(rows, minimum: 2, maximum: 4),
                  let parts = fields(secret, count: rows.count)
            else {
                return nil
            }
            var levels: [Int] = []
            for part in parts {
                guard let level = integer(part, maximum: 3) else { return nil }
                levels.append(level)
            }
            return Parsed(cards: rows, integers: levels)

        case "timeWindow":
            guard validCards(rows, minimum: 4, maximum: 4),
                  let start = clockMinute(rows[0]),
                  let end = clockMinute(rows[1]),
                  start != end,
                  let answer = rows.firstIndex(of: secret),
                  answer == 2 || answer == 3
            else {
                return nil
            }
            return Parsed(cards: rows, integers: [start, end, answer])

        case "steps", "walk", "photoCheck", "scan", "compass":
            guard validCards(rows, minimum: 2, maximum: 2),
                  let pair = fields(secret, count: 2),
                  let answer = rows.firstIndex(of: pair[1])
            else {
                return nil
            }
            if kind == "scan" {
                guard validScanCode(pair[0]) else { return nil }
                return Parsed(
                    cards: rows, text: [pair[0]], integers: [0, answer]
                )
            }
            let range: ClosedRange<Int>
            switch kind {
            case "steps": range = 5...300
            case "walk": range = 10...300
            case "photoCheck": range = 0...2
            default: range = 0...359
            }
            guard let target = integer(
                pair[0], minimum: range.lowerBound, maximum: range.upperBound
            ) else {
                return nil
            }
            return Parsed(cards: rows, integers: [target, answer])

        default:
            return nil
        }
    }

    private static func projectedNumber(_ kind: String, _ parsed: Parsed) -> Int {
        switch kind {
        case "reaction", "ballShake", "quietHold", "countdown", "stopwatch",
             "hiddenObject", "hangman", "slowTask", "steps", "walk",
             "photoCheck", "compass":
            return parsed.integers.first ?? 0
        default:
            return 0
        }
    }

    private static func matchesProjection(
        _ board: StudioKitBoard,
        _ parsed: Parsed
    ) -> Bool {
        switch board.kind {
        case "sort", "silentOrder":
            return board.number == 0
                && board.cards.count == parsed.cards.count
                && Set(board.cards) == Set(parsed.cards)
                && board.cards != parsed.cards

        case "match":
            let half = parsed.cards.count / 2
            return board.number == 0
                && board.cards.count == parsed.cards.count
                && Array(board.cards.prefix(half))
                    == Array(parsed.cards.prefix(half))
                && Set(board.cards.suffix(half))
                    == Set(parsed.cards.suffix(half))

        case "hangman":
            return board.number == projectedNumber(board.kind, parsed)
                && board.cards.count == parsed.cards.count
                && Set(board.cards) == Set(parsed.cards)

        case "coinFlip", "diceRoll", "random":
            return board.cards == parsed.cards
                && board.cards.indices.contains(board.number)

        case "dailySign":
            return board.number == 0
                && board.cards.count == 1
                && board.cards.first.map(validDay) == true

        default:
            return board.cards == parsed.cards
                && board.number == projectedNumber(board.kind, parsed)
        }
    }

    private static func plain(_ value: String, lines: Bool) -> Bool {
        value.unicodeScalars.allSatisfy {
            if lines && ($0.value == 10 || $0.value == 13) { return true }
            return !CharacterSet.controlCharacters.contains($0) && !CharacterSet.newlines.contains($0)
        }
    }

    private static func normalized(_ value: String) -> String {
        value.precomposedStringWithCanonicalMapping
            .replacingOccurrences(of: "\u{a0}", with: " ")
            .replacingOccurrences(of: "\u{2007}", with: " ")
            .replacingOccurrences(of: "\u{202f}", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func publicLines(_ value: String) -> [String] {
        value.precomposedStringWithCanonicalMapping
            .replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
            .map(normalized)
            .filter { !$0.isEmpty }
    }

    private static func secretLines(_ value: String) -> [String] {
        let value = normalized(value)
            .replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        guard !value.isEmpty else { return [] }
        return value.components(separatedBy: "\n").map(normalized)
    }

    private static func fields(_ value: String, count: Int) -> [String]? {
        let parts = value.components(separatedBy: "|").map(normalized)
        guard parts.count == count, parts.allSatisfy({ !$0.isEmpty }) else {
            return nil
        }
        return parts
    }

    private static func validText(_ value: String, maximum: Int) -> Bool {
        guard !value.isEmpty,
              value.unicodeScalars.count <= maximum,
              !value.contains("|")
        else {
            return false
        }
        return !value.unicodeScalars.contains {
            CharacterSet.controlCharacters.contains($0)
                || CharacterSet.newlines.contains($0)
        }
    }

    private static func validCards(
        _ cards: [String],
        minimum: Int,
        maximum: Int
    ) -> Bool {
        (minimum...maximum).contains(cards.count)
            && Set(cards).count == cards.count
            && cards.allSatisfy { validText($0, maximum: 80) }
    }

    private static func normalizedValues(_ values: [String]) -> [String]? {
        guard (1...16).contains(values.count), values.allSatisfy({ plain($0, lines: false) }) else { return nil }
        let result = values.map(normalized)
        guard result.allSatisfy({ validText($0, maximum: 80) }) else {
            return nil
        }
        return result
    }

    /// 仅接受规范 ASCII 十进制；在每次运算前检查上限。
    private static func integer(
        _ value: String,
        minimum: Int = 0,
        maximum: Int
    ) -> Int? {
        guard minimum >= 0, maximum >= minimum, !value.isEmpty else {
            return nil
        }
        let bytes = value.utf8
        if bytes.count > 1, bytes.first == 48 { return nil }
        var result = 0
        for byte in bytes {
            guard (48...57).contains(byte) else { return nil }
            let digit = Int(byte - 48)
            guard digit <= maximum, result <= (maximum - digit) / 10 else {
                return nil
            }
            result = result * 10 + digit
        }
        return result >= minimum ? result : nil
    }

    private static func indices(
        _ values: [String],
        count: Int,
        allowed: Range<Int>
    ) -> [Int]? {
        guard values.count == count, !allowed.isEmpty else { return nil }
        var result: [Int] = []
        for value in values {
            guard let index = integer(value, maximum: allowed.upperBound - 1),
                  allowed.contains(index)
            else {
                return nil
            }
            result.append(index)
        }
        return Set(result).count == result.count ? result : nil
    }

    private static func shuffledDifferently(_ cards: [String]) -> [String] {
        guard cards.count >= 2 else { return cards }
        var result = cards.shuffled()
        if result == cards {
            result.swapAt(0, 1)
        }
        return result
    }

    private static func validScanCode(_ code: String) -> Bool {
        guard code.hasPrefix("CHEIN-") else { return false }
        let suffix = code.dropFirst(6)
        guard (3...24).contains(suffix.utf8.count) else { return false }
        return suffix.utf8.allSatisfy {
            (65...90).contains($0) || (48...57).contains($0)
        }
    }

    private static func fixedDigits(_ value: String, count: Int) -> Int? {
        guard value.utf8.count == count, (1...4).contains(count) else {
            return nil
        }
        var result = 0
        for byte in value.utf8 {
            guard (48...57).contains(byte) else { return nil }
            result = result * 10 + Int(byte - 48)
        }
        return result
    }

    private static func clockMinute(_ value: String) -> Int? {
        let parts = value.components(separatedBy: ":")
        guard parts.count == 2,
              let hour = fixedDigits(parts[0], count: 2), hour <= 23,
              let minute = fixedDigits(parts[1], count: 2), minute <= 59
        else {
            return nil
        }
        return hour * 60 + minute
    }

    private static func beijingCalendar() -> Calendar? {
        guard let zone = TimeZone(secondsFromGMT: 8 * 3_600) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = zone
        return calendar
    }

    private static func beijingComponents(_ date: Date) -> DateComponents? {
        let interval = date.timeIntervalSince1970
        guard interval.isFinite,
              (-62_135_596_800.0...253_402_300_799.0).contains(interval),
              let calendar = beijingCalendar()
        else {
            return nil
        }
        let parts = calendar.dateComponents(
            [.era, .year, .month, .day, .hour, .minute], from: date
        )
        guard parts.era == 1,
              let year = parts.year, (1...9_999).contains(year),
              let month = parts.month, (1...12).contains(month),
              let day = parts.day, (1...31).contains(day),
              let hour = parts.hour, (0...23).contains(hour),
              let minute = parts.minute, (0...59).contains(minute)
        else {
            return nil
        }
        return parts
    }

    private static func beijingDay(_ date: Date) -> String? {
        guard let parts = beijingComponents(date),
              let year = parts.year,
              let month = parts.month,
              let day = parts.day
        else {
            return nil
        }
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    private static func validDay(_ value: String) -> Bool {
        let parts = value.components(separatedBy: "-")
        guard parts.count == 3,
              let year = fixedDigits(parts[0], count: 4), year >= 1,
              let month = fixedDigits(parts[1], count: 2),
              (1...12).contains(month),
              let day = fixedDigits(parts[2], count: 2),
              (1...31).contains(day),
              let calendar = beijingCalendar()
        else {
            return false
        }
        var components = DateComponents()
        components.era = 1
        components.year = year
        components.month = month
        components.day = day
        components.hour = 12
        guard let date = calendar.date(from: components) else { return false }
        let actual = calendar.dateComponents([.year, .month, .day], from: date)
        return actual.year == year && actual.month == month && actual.day == day
    }

    private static func invalidReason(for kind: String) -> String {
        switch kind {
        case "qa", "predict", "blindTaste", "musicCorner", "trueFalse":
            return "选项数量、唯一性或正确选项配置不符合要求。"
        case "branch", "profile":
            return "选项与逐行剧情后果必须数量一致，且符合数量和长度限制。"
        case "estimate":
            return "请填写一个单位，以及用竖线分隔的目标整数和容差。"
        case "typeIn":
            return "公开材料必须为空，答案须为一行且不超过80个字符。"
        case "note", "diyName", "shout", "dailySign":
            return "此玩法的公开材料和保密配置必须为空。"
        case "sort", "silentOrder":
            return "请填写2至8张互异卡片，保密配置必须为空。"
        case "match":
            return "请填写2至4行左右配对，所有展示文字必须互异。"
        case "classify":
            return "请填写2至8行文字与分类，且必须同时包含甲类和乙类。"
        case "compare", "pricePair", "barter":
            return "卡片数量或配对配置不符合要求，请检查选项和所属列。"
        case "coinFlip", "diceRoll", "random":
            return "公开选项数量不符合要求，或保密配置不为空。"
        case "reaction", "ballShake", "quietHold", "countdown",
             "stopwatch", "slowTask":
            return "公开材料必须为空，目标须为规定范围内的规范十进制整数。"
        case "imageGuess", "jigsaw":
            return "图标编号、选项数量或答案配置不符合要求。"
        case "scratchCard", "bingo":
            return "公开卡片数量或内容不符合要求，保密配置必须为空。"
        case "hiddenObject":
            return "请填写3至8张互异卡片，并指定其中一张为目标。"
        case "hangman":
            return "请填写5至16张互异单字卡片，答案须含2至8字且全部来自卡组。"
        case "mixer":
            return "请填写2至4条音轨，并为每轨配置一个0至3的档位。"
        case "timeWindow":
            return "请填写不同的开启和关闭时间、两张档案选项及正确档案。"
        default:
            return "目标或档案配置不符合此玩法的格式和范围要求。"
        }
    }
}
