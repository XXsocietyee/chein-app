import Foundation
import SRCore

/// 现有玩法的配置 ⇄ 七种题的新题面。和小程序 `q-shell/contract.js` 是同一套规则。
/// 建不出来（回 nil）就不是这七种，或者新画面画不下：主机走现有画面。主线、支线都用它。这里不判对错。
public struct QZKit: Equatable, Sendable {
    /// 交整份用的现有动作和字段，逐字段不变。
    public struct Write: Equatable, Sendable {
        public var action: String, payload: [String: JSONValue]
        public init(action: String, payload: [String: JSONValue]) { self.action = action; self.payload = payload }
    }

    public var question: QZQuestion
    /// 打开之前服务器就说做完了：对了是 `.right`，次数用完没做对是 `.ended`。
    public private(set) var passed: QZVerdict?
    /// 服务器记着的上一次那份答案，用来摆成品。逐项判的题用 `run.judges`，不看它。
    public private(set) var answer: QZPayload?
    /// 以前在这一站错过没有。
    public private(set) var missedBefore: Bool
    private let isTyped: Bool

    /// 题已经换好了，只借它把答案换成整份交的样子。
    public init(_ question: QZQuestion, passed: QZVerdict? = nil, answer: QZPayload? = nil, missedBefore: Bool = false) {
        self.question = question; self.passed = passed; self.answer = answer; self.missedBefore = missedBefore; isTyped = false
    }

    static let most = (choice: 6, image: 6, order: 8, match: 8)

    /// - kit: `qa`、`hangman`、`sort`、`match`、`classify`、`branch`，就是现有配置里那一段的名字。
    /// - config: 服务器下发的那一段，原样给。
    /// - title: 选字没写题面时用这一站的题干。`fallbackTitle` 是同一件事，两个都给就用它。
    /// - image: 选项里的图怎么变成能取的地址；默认只认 https。
    /// 指认结案（带人物卡的选项题）不是这七种，主机自己先分开。
    public init?(_ kit: String, config c: JSONValue, id: String, title: String = "", canHint: Bool = false, fallbackTitle: String = "",
                 image: (String) -> URL? = { $0.hasPrefix("https://") ? URL(string: $0) : nil }) {
        func first(_ keys: [String]) -> String {
            keys.compactMap { c[$0].text }.first { !$0.allSatisfy(\.isWhitespace) } ?? ""
        }
        guard !c["referenceUrl"].isFilled else { return nil }
        var typed = false, asked = first(["prompt", "title"])
        let body: QZBody
        var table: QZTable?
        switch kit {
        case "qa":
            let mode = (c["mode"].text ?? "").uppercased()
            if mode == "TYPE" {
                let pool = c["letterPool"]["chars"].texts, n = c["letterPool"]["answerLength"].whole ?? 0
                guard !pool.isEmpty, (1...pool.count).contains(n) else { return nil }
                typed = true
                body = .spell(slots: (0..<n).map { QZSlot(index: $0, kind: .blank) }, pool: pool)
            } else {
                guard mode == "PICK", !c["audioUrl"].isFilled, !c["imageUrl"].isFilled else { return nil }
                let items = c["options"].list.map { o in
                    QZItem(id: o["id"].text ?? "", text: o["label"].text ?? o["t"].text ?? o["alt"].text ?? "", image: (o["img"].text ?? o["imageUrl"].text).flatMap { $0.isEmpty ? nil : image($0) })
                }
                guard Self.isSound(items, 2) else { return nil }
                // 带「多选」的一律不当表格（contract.js 的 tableOf）
                table = c["multi"].flag == true ? nil : Self.table(c, items, memo: id)
                let pictures = items.filter { $0.image != nil }.count
                if table != nil { body = .choice(items) }
                else if pictures == items.count, items.count <= 4 { body = .image(items) }
                else if pictures == 0, items.count <= Self.most.choice, items.allSatisfy({ !$0.text.isEmpty }) { body = .choice(items) }
                else { return nil }
            }
        case "hangman":
            let pool = c["pool"].texts
            let slots = c["slots"].list.enumerated().map { i, s -> QZSlot in
                let kind = QZSlot.Kind(rawValue: s["kind"].text ?? "") ?? .blank
                return QZSlot(index: s["i"].whole ?? i, kind: kind, char: kind == .blank ? "" : s["ch"].text ?? "", stub: kind == .blank ? Self.stub(s["stub"]) : nil)
            }
            guard c["inputMode"].text == "pool", !pool.isEmpty, slots.contains(where: \.isFillable), Set(slots.map(\.index)).count == slots.count else { return nil }
            body = .spell(slots: slots, pool: pool)
        case "sort":
            let rows = c["items"].list, items = Self.rows(rows)
            guard Self.isSound(items, 2), items.count <= Self.most.order, !rows.contains(where: { $0["img"].isFilled }) else { return nil }
            body = .order(items, word: nil)
        case "match":
            let left = Self.rows(c["left"].list), right = Self.rows(c["right"].list)
            guard Self.isSound(left, 2), Self.isSound(right, left.count), right.count <= Self.most.match else { return nil }
            body = .match(left: left, right: right)
        case "classify":
            let bins = Self.rows(c["bins"].list), items = Self.rows(c["items"].list)
            guard Self.isSound(bins, 2), Self.isSound(items, 1) else { return nil }
            body = .sorting(bins: bins, items: items)
        case "branch":
            // 主线给现在这一段，支线给整份配置里的第一段
            let s = c["currentStep"].isFilled ? c["currentStep"] : c["steps"].list.first ?? .null
            let step = Self.step(s)
            // 只剩一个选项的一段也有，照样写
            guard !step.id.isEmpty, step.terminal || Self.isSound(step.options, 1) else { return nil }
            asked = ""; body = .story(step)
        default: return nil
        }
        if body.kind == .spell {
            asked = first(["prompt", "title", "question"])
            if asked.isEmpty { asked = fallbackTitle.allSatisfy(\.isWhitespace) ? title : fallbackTitle }
        }
        question = QZQuestion(id: id, title: asked.trimmingCharacters(in: .whitespacesAndNewlines), body: body, canHint: canHint)
        question.table = table
        question.revision = [c["sessionId"], c["version"], c["attempts"]].map { $0.text ?? "" }.joined(separator: "/")
        question.lead = c["lead"].text ?? ""
        if body.kind == .spell, let heading = c["title"].text, !heading.isEmpty, heading != asked {
            question.title = heading
            question.lead = [question.lead, asked].filter { !$0.isEmpty }.joined(separator: "\n")
        }
        // 没有这个字段就是没填
        if body.kind == .order { question.hasWord = c["hasWord"].flag == true }
        if let limit = c["limitSeconds"].whole, limit > 0 { question.limit = Double(limit) }
        question.isMulti = kit == "qa" && (body.kind == .choice || body.kind == .image) && Self.isMulti(c)
        isTyped = typed
        missedBefore = kit != "branch" && (c["attempts"].whole ?? 0) > 0 && c["passed"].flag != true
        if case let .story(step) = body {
            passed = step.terminal ? QZVerdict(.ended, reply: Self.ending(step)) : nil
        } else if let v = Self.verdict(c), v.outcome != .wrong {
            passed = v; answer = Self.last(c, question)
        }
    }

    /// 现有接口交过以后，服务器回来的那一段 → 回执。分不出对错时回 nil。
    /// 逐项判的走 `QZJudge.verdict`，整份补交的回应用这里的 `reply`。
    public static func verdict(_ c: JSONValue) -> QZVerdict? {
        let isRight = c["passed"].flag == true || c["solved"].flag == true
        // 逐字猜词（只有它有 `solved`）答对以后，`lastFeedback` 还是上次答错的那句
        let reply = said(c["solved"].flag == true ? c["feedback"].text : c["lastFeedback"].text ?? c["feedback"].text)
        if isRight { return QZVerdict(.right, reply: reply) }
        var missed: QZVerdict
        if c["finished"].flag == true || c["terminal"].flag == true { missed = QZVerdict(.ended, reply: reply) }
        else {
            guard (c["attempts"].whole ?? 0) > 0 else { return nil }
            missed = QZVerdict(.wrong, reply: reply.isEmpty && isMulti(c) ? multiReply : reply, cooldown: Double(min(30, max(0, c["mistakeCooldownSec"].whole ?? 0))))
        }
        missed.rule = max(0, c["lastRule"].whole ?? 0)
        return missed
    }

    /// 不判对错的题服务器只收一项，照旧当单选（contract.js 的 many）。
    private static func isMulti(_ c: JSONValue) -> Bool { c["multi"].flag == true && c["judge"].flag != false }
    /// 多选没写回应时的那一句（contract.js 的 receipt）。
    static let multiReply = "还不对，可以再选一次。"

    /// 作者写的一句话，去掉两头的空白和「[手写]」记号。
    static func said(_ text: String?) -> String {
        let said = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return said.hasPrefix("[手写]") ? String(said.dropFirst(4)).trimmingCharacters(in: .whitespaces) : said
    }

    /// 剧情选择交过以后：下一段，或者走到头。
    public static func next(_ c: JSONValue) -> QZVerdict? {
        let s = step(c["currentStep"])
        guard !s.id.isEmpty else { return nil }
        return s.terminal ? QZVerdict(.ended, reply: ending(s)) : QZVerdict(.next(s))
    }
    /// 结局：标题自己一行，下面是正文。
    private static func ending(_ s: QZStoryStep) -> String { [s.title, s.text].filter { !$0.allSatisfy(\.isWhitespace) }.joined(separator: "\n") }

    /// 玩家的作答 → 现有接口。没做完、对不上题面回 nil。
    public func whole(_ payload: QZPayload) -> Write? {
        guard QZSession.fits(payload, question) else { return nil }
        switch (payload, question.body) {
        // 多选只认 optionIds，单选只认 optionId：发错了服务器不报错，会当成另一种读
        case let (.picks(ids), .choice(items)), let (.picks(ids), .image(items)):
            return Write(action: "SUBMIT_QA", payload: ["optionIds": .array(items.map(\.id).filter { ids.contains($0) }.map(JSONValue.string))])
        case let (.pick(_, id), _): return Write(action: "SUBMIT_QA", payload: ["optionId": .string(id)])
        case let (.branch(_, id), _): return Write(action: "CHOOSE", payload: ["optionId": .string(id)])
        case let (.order(ids), _): return Write(action: "SUBMIT_SORT", payload: ["order": .array(ids.map(JSONValue.string))])
        case let (.slots(map), .spell(slots, _)):
            guard slots.allSatisfy({ !$0.isFillable || map[$0.index] != nil }) else { return nil }
            if isTyped { return Write(action: "SUBMIT_QA", payload: ["input": .string(QZPayload.text(map, slots))]) }
            return Write(action: "SUBMIT_HANGMAN", payload: ["slots": .object(Dictionary(uniqueKeysWithValues: map.map { (String($0.key), .string($0.value)) }))])
        case let (.pairs(list), .match(left, _)):
            guard list.count == left.count else { return nil }
            return Write(action: "SUBMIT_MATCH", payload: ["pairs": .array(list.map { .array([.string($0.left), .string($0.right)]) })])
        case let (.placement(map), .sorting(_, items)):
            guard map.count == items.count else { return nil }
            return Write(action: "SUBMIT_CLASSIFY", payload: ["placement": .object(map.mapValues(JSONValue.string))])
        default: return nil
        }
    }

    // MARK: 读

    private static func rows(_ list: [JSONValue]) -> [QZItem] { list.map { QZItem(id: $0["id"].text ?? "", text: $0["label"].text ?? $0["t"].text ?? "") } }
    private static func isSound(_ items: [QZItem], _ least: Int) -> Bool {
        items.count >= least && !items.contains { $0.id.isEmpty } && Set(items.map(\.id)).count == items.count
    }
    /// 证据表。列、行不够，或者行和选项的 id 没有同序对上，就是 nil，当普通选择题（小程序 contract.js 的 tableOf）。
    private static func table(_ c: JSONValue, _ items: [QZItem], memo: String) -> QZTable? {
        let t = c["table"], columns = t["columns"].list.map { $0.text ?? "" }, rows = t["rows"].list
        guard columns.count > 1, rows.count > 1, rows.map({ $0["id"].text ?? "" }) == items.map(\.id) else { return nil }
        let isMissed = (c["attempts"].whole ?? 0) > 0 && c["passed"].flag != true, wrong = isMissed ? c["lastOptionId"].text : nil
        return QZTable(columns: columns, rows: rows.map { row in
            let cells = row["cells"].list
            return QZTable.Row(id: row["id"].text ?? "", cells: columns.indices.map { cells.indices.contains($0) ? cells[$0].text ?? "" : "" })
        }, rules: c["rules"].list.map { QZTable.Rule(k: $0["k"].text ?? "", t: $0["t"].text ?? "") }, memo: memo,
                       wrongID: wrong, wrongRule: wrong == nil ? 0 : max(0, c["lastRule"].whole ?? 0))
    }
    /// 选字的残字：少一样、多一样、有不是数的，就当没有。
    private static func stub(_ s: JSONValue) -> QZStub? {
        func numbers(_ v: JSONValue) -> [Double]? {
            guard case let .array(all) = v else { return nil }
            let out: [Double] = all.compactMap { if case let .number(n) = $0 { n } else { nil } }
            return out.count == all.count ? out : nil
        }
        guard case let .array(rings) = s["d"], let box = numbers(s["box"]), let o = numbers(s["o"]) else { return nil }
        let d = rings.compactMap(numbers)
        return d.count == rings.count ? QZStub(box: box, o: o, d: d) : nil
    }
    private static func step(_ s: JSONValue) -> QZStoryStep {
        QZStoryStep(id: s["id"].text ?? "", title: s["title"].text ?? "", text: s["body"].text ?? "", options: rows(s["options"].list), terminal: s["terminal"].flag == true)
    }

    private static func last(_ c: JSONValue, _ question: QZQuestion) -> QZPayload? {
        let said: QZPayload?, body = question.body
        switch body {
        case let .choice(items) where question.isMulti, let .image(items) where question.isMulti:
            let ids = c["lastOptionIds"].list.compactMap(\.text)
            said = .picks(items.map(\.id).filter { ids.contains($0) })
        case let .choice(items), let .image(items):
            // 次数用完时服务器会给正确的那个；成品摆玩家自己选的
            said = items.firstIndex { $0.id == c["lastOptionId"].text }.map { .pick(index: $0, optionID: items[$0].id) }
        case let .spell(slots, _):
            said = .slots(Dictionary(uniqueKeysWithValues: slots.filter { $0.isFillable && !$0.char.isEmpty }.map { ($0.index, $0.char) }))
        case .order: said = .order(c["lastOrder"].texts)
        case .match, .sorting, .story: said = nil
        }
        return said.flatMap { QZSession.fits($0, question) ? $0 : nil }
    }
}

extension JSONValue {
    subscript(_ key: String) -> JSONValue { if case let .object(o) = self { o[key] ?? .null } else { .null } }
    var list: [JSONValue] { if case let .array(a) = self { a } else { [] } }
    /// 服务器偶尔把编号写成数字。
    var text: String? {
        switch self {
        case let .string(s): s
        case let .number(n) where n == n.rounded() && abs(n) < 1e15: String(Int(n))
        default: nil
        }
    }
    var texts: [String] { list.compactMap { if case let .string(s) = $0, !s.isEmpty { s } else { nil } } }
    var flag: Bool? { if case let .bool(b) = self { b } else { nil } }
    var whole: Int? { if case let .number(n) = self, n == n.rounded(), abs(n) < 1e15 { Int(n) } else { nil } }
    /// 不是空的：空串、空表、null 都算没有。
    var isFilled: Bool {
        switch self {
        case .null: false
        case let .string(s): !s.isEmpty
        case let .array(a): !a.isEmpty
        case let .object(o): !o.isEmpty
        case let .bool(b): b
        case .number: true
        }
    }
}
