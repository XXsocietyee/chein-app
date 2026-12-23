import Foundation
import SRCore

/// 合同里的 samples.json：每个状态一份完整的服务器回应。预览和测试都用它，不自己编数据。
public enum Samples {
    public static let all: [String: RunSnapshot] = {
        try! JSONDecoder().decode([String: RunSnapshot].self, from: raw)
    }()
    static let raw = try! Data(contentsOf: Bundle.module.url(forResource: "samples", withExtension: "json")!)
    public static func run(_ name: String) -> RunState {
        guard let run = all[name]?.run else { fatalError("samples.json 里没有「\(name)」") }
        return run
    }
}
