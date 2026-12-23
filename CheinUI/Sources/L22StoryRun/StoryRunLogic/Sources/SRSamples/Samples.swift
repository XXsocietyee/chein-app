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
    /// 同一个状态换一只宠物：样例里写的是阿蓬，编号和名字一起换。
    public static func run(_ name: String, pet: Pet) -> RunState {
        guard let run = byPet[pet]?[name]?.run else { fatalError("samples.json 里没有「\(name)」") }
        return run
    }
    private static let byPet: [Pet: [String: RunSnapshot]] = {
        let text = String(decoding: raw, as: UTF8.self)
        return Dictionary(uniqueKeysWithValues: Pet.allCases.map { pet -> (Pet, [String: RunSnapshot]) in
            let mine = text.replacingOccurrences(of: Pet.peng.name, with: pet.name).replacingOccurrences(of: "\"\(Pet.peng.rawValue)\"", with: "\"\(pet.rawValue)\"")
            return (pet, try! JSONDecoder().decode([String: RunSnapshot].self, from: Data(mine.utf8)))
        })
    }()
}
