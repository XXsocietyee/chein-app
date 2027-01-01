import Foundation
import SRCore

/// 合同里的 samples.json：每个状态一份完整的服务器回应。预览和测试都用它，不自己编数据。
public enum Samples {
    public static let all: [String: RunSnapshot] = {
        try! JSONDecoder().decode([String: RunSnapshot].self, from: raw)
    }()
    public static let resourceURL = Bundle.module.url(forResource: "samples", withExtension: "json")
    static let raw = try! Data(contentsOf: resourceURL!)
    public static func run(_ name: String) -> RunState {
        guard let run = all[name]?.run else { fatalError("samples.json 里没有「\(name)」") }
        return run
    }
    /// 同一个状态换一只宠物。样例里写的是阿蓬，编号和名字一起换。
    public static func run(_ name: String, pet: Pet) -> RunState {
        let text = String(decoding: try! JSONEncoder().encode(run(name)), as: UTF8.self)
            .replacingOccurrences(of: Pet.peng.name, with: pet.name).replacingOccurrences(of: #""pet":"peng""#, with: #""pet":"\#(pet.rawValue)""#)
        return try! JSONDecoder().decode(RunState.self, from: Data(text.utf8))
    }
}
