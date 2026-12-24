import Foundation
import SRCore

/// HP 叫什么，只写在这一处；和小程序 `pages/playrun/core/hp.js` 一样。
/// 作者起过名字的照作者的；空着、服务器和背包页替作者补的「生命」「生命值」都叫 HP。
/// 只管开了掷骰的局；没开掷骰的主题照旧显示它自己的名字，不走这里。
public enum StoryHPName {
    public static let plain = "HP"
    private static let filled: Set<String> = ["", "生命", "生命值", "Health"]
    private static let filledLuck: Set<String> = ["", "幸运", "幸运值", "Luck"]

    public static func of(_ own: String?) -> String {
        let name = clean(own)
        return filled.contains(name) ? plain : name
    }
    /// 幸运、体力在作者没起名字时叫什么，由用的地方按中英文定；这里只回作者起过的那个。
    public static func ownLuck(_ own: String?) -> String? {
        let name = clean(own)
        return filledLuck.contains(name) ? nil : name
    }
    /// 句子里写 {hp}，换成名字；字母、数字和中文之间空一格（「没 HP 了」「没体温了」）。
    public static func line(_ text: String, _ name: String = plain) -> String {
        func isWord(_ c: Character?) -> Bool { c.map { $0 == "_" || $0.isASCII && ($0.isLetter || $0.isNumber) } ?? false }
        guard let spot = text.range(of: "{hp}") else { return text }
        let whole = (isWord(name.first) ? " " : "") + name + (isWord(name.last) ? " " : "")
        return text.replacingCharacters(in: spot, with: whole).trimmingCharacters(in: .whitespaces)
    }
    private static func clean(_ text: String?) -> String { (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// 这一局几个数的名字：HP 总有；幸运只在作者起过名字时有。
public struct StoryStatNames: Equatable, Sendable {
    public var hp: String, luck: String?
    public init(hp: String? = nil, luck: String? = nil) { self.hp = StoryHPName.of(hp); self.luck = StoryHPName.ownLuck(luck) }
}

public extension StoryToolsRead {
    /// 作者在主题里起的名字，跟着 `bag.values` 来。
    var names: StoryStatNames {
        func own(_ id: String) -> String? { bag?.values.first { $0.id == id }?.name }
        return StoryStatNames(hp: own("hp"), luck: own("luck"))
    }
}
