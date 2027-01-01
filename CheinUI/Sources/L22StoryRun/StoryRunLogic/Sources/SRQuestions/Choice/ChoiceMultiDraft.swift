import Foundation

/// 多选还没交的那几项：每动一下就记一次，退出再进、杀掉重进都还在。只记选了什么，不记对错。
public struct QZMultiDraft: Codable, Equatable, Sendable {
    private struct Entry: Codable, Equatable, Sendable { var key: String, ids: [String] }
    private var entries: [Entry] = []
    /// 最多记几道题，多了丢最早的。
    static let limit = 20
    public init() {}

    /// 换了账号、换了一局，读不到别人的。
    static func key(scope: String, questionID: String) -> String { "\(scope.utf8.count):\(scope)\(questionID)" }

    /// 只给这道题里真有的。
    public func picks(scope: String, question: QZQuestion) -> [String] {
        guard question.isMulti, case let .choice(items) = question.body else { return [] }
        let key = Self.key(scope: scope, questionID: question.id), ids = entries.last { $0.key == key }?.ids ?? []
        return items.map(\.id).filter { ids.contains($0) }
    }
    /// 空的就是不记了。返回 false 是没变，不用存。
    public mutating func set(_ ids: [String], scope: String, questionID: String) -> Bool {
        let key = Self.key(scope: scope, questionID: questionID)
        guard (entries.last { $0.key == key }?.ids ?? []) != ids else { return false }
        entries.removeAll { $0.key == key }
        if !ids.isEmpty { entries.append(Entry(key: key, ids: ids)) }
        if entries.count > Self.limit { entries.removeFirst(entries.count - Self.limit) }
        return true
    }
}

public extension QZQuestion {
    /// 打开多选时先亮着哪几项（第几个）：交过没送到的那一份在前，没有就是还没交的。单选是空的。
    func multiStart(sent: [String], draft: [String]) -> [Int] {
        guard isMulti, case let .choice(items) = body else { return [] }
        let ids = sent.isEmpty ? draft : sent
        return items.indices.filter { ids.contains(items[$0].id) }
    }
    /// 选中的那一项写的是什么；多选是几项连起来。对不上题面是 nil。
    func chosen(_ answer: QZPayload) -> String? {
        guard case let .choice(items) = body else { return nil }
        switch answer {
        case let .pick(index, _): return items.indices.contains(index) ? items[index].text : nil
        case let .picks(ids):
            let texts = items.filter { ids.contains($0.id) }.map(\.text)
            return texts.isEmpty ? nil : texts.joined(separator: "、")
        default: return nil
        }
    }
}
