import Foundation

/// 四套主题。代号和服务器、小程序一致。
public enum Look: String, CaseIterable, Codable, Sendable {
    case stardust, paper, survival, cyber
    /// 选择题的样子由主题定，发布者不能选：星尘、末世是圆形句号，纸本、城市是竹简。
    public var choiceStyle: ChoiceStyle { self == .stardust || self == .survival ? .dot : .bamboo }
}

public enum ChoiceStyle: String, Sendable { case dot, bamboo }

/// 五种配色。`standard` 对应服务器的 `default`。
public enum Palette: String, CaseIterable, Codable, Sendable {
    case standard = "default", red, yellow, blue, white
}

/// 五个宠物。开局掷完就定死，这一局里不变；没开局时用玩家当下选中的那个。
public enum Pet: String, CaseIterable, Codable, Sendable {
    case peng, douya, gudu, mashu, mian
    public var name: String {
        switch self {
        case .peng: "阿蓬"
        case .douya: "豆芽"
        case .gudu: "咕嘟"
        case .mashu: "麻薯"
        case .mian: "绵绵"
        }
    }
    /// 台词里的名字一律写 `{pet}`，不写死。
    public func fill(_ text: String) -> String { text.replacingOccurrences(of: "{pet}", with: name) }
}
