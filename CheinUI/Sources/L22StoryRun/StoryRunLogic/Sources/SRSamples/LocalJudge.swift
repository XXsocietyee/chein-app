import SRCore

/// 逐项判题：合同 rules.js 里 judgeMatch / judgeSort / judgeOrder / judgeSpell。只给假服务器用，正式的答案在服务器上。
enum LocalJudge {
    static let empty: [QuestionKind: JSONValue] = [
        .match: .object(["pairs": .array([])]), .sorting: .object(["placement": .object([:])]), .order: .object(["order": .array([])]), .spell: .object(["text": .string("")]),
    ]

    /// 排错以后看一眼：几条连着接得上的算一截，只说每一截头一条该在第几。
    static func peek(word: String, answer: JSONValue, order: JSONValue, bad: [JSONValue]) -> JSONValue? {
        guard !word.isEmpty, let first = order["order"].strings.first else { return nil }
        let right = answer.strings
        return .object(["text": .string(word), "at": .object(Dictionary(uniqueKeysWithValues: ([first] + bad.map(\.text)).map { ($0, .number(Double(right.firstIndex(of: $0) ?? 0))) }))])
    }

    /// 返回 nil：交上来的东西不成样子，暂时不能交。
    static func judge(_ kind: QuestionKind, answer: JSONValue, done: JSONValue, payload: JSONValue, round: Int) -> (bad: [JSONValue], done: JSONValue, solved: Bool)? {
        switch kind {
        case .match:
            // 右边有多出来的，答案就写成 {pairs, extra}；连到多出来的算错，左边全对上就算完
            let all = (answer["pairs"].list + answer.list).map(\.strings), extra = answer["extra"].strings, made = done["pairs"].list.map(\.strings), pair = payload["pair"].strings
            guard pair.count == 2, all.contains(where: { $0[0] == pair[0] }), all.contains(where: { $0[1] == pair[1] }) || extra.contains(pair[1]),
                  !made.contains(where: { $0[0] == pair[0] || $0[1] == pair[1] }) else { return nil }
            guard all.contains(pair) else { return (pair.map(JSONValue.string), done, false) }
            return ([], .object(["pairs": .array(done["pairs"].list + [payload["pair"]])]), made.count + 1 == all.count)
        case .sorting:
            let place = answer["placement"].fields.mapValues(\.text), cats = answer["cats"].strings
            var placed = done["placement"].fields
            let left = Set(place.keys).subtracting(placed.keys), rows = payload["rows"].strings, inside = payload["in"].strings
            guard payload["cat"].text == cats[round], case .array = payload["in"], rows.count == left.count, Set(rows) == left, left.isSuperset(of: inside) else { return nil }
            if let x = rows.first(where: { (place[$0] == cats[round]) != inside.contains($0) }) { return ([.string(x)], done, false) }
            for i in inside { placed[i] = .string(cats[round]) }
            let last = round == cats.count - 2
            if last { for i in rows where placed[i] == nil { placed[i] = .string(cats[round + 1]) } }
            return ([], .object(["placement": .object(placed)]), last)
        case .order:
            let right = answer.strings, mine = payload["order"].strings
            guard mine.count == right.count, Set(mine) == Set(right) else { return nil }
            let at = Dictionary(uniqueKeysWithValues: right.enumerated().map { ($1, $0) })
            let bad = zip(mine, mine.dropFirst()).filter { at[$1]! != at[$0]! + 1 }.map { JSONValue.string($1) }
            return bad.isEmpty ? ([], .object(["order": payload["order"]]), true) : (bad, done, false)
        case .spell:
            let right = Array(answer.text), mine = Array(payload["text"].text)
            guard mine.count == right.count else { return nil }
            let bad = mine.indices.filter { mine[$0] != right[$0] }.map { JSONValue.number(Double($0)) }
            return bad.isEmpty ? ([], .object(["text": payload["text"]]), true) : (bad, done, false)
        default: return nil
        }
    }
}

private extension JSONValue {
    subscript(key: String) -> JSONValue { fields[key] ?? .null }
    var fields: [String: JSONValue] { if case .object(let v) = self { v } else { [:] } }
    var list: [JSONValue] { if case .array(let v) = self { v } else { [] } }
    var text: String { if case .string(let v) = self { v } else { "" } }
    var strings: [String] { list.map(\.text) }
}
