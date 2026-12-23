import Foundation
import SRCore

public protocol StoryEchoStorage {
    func storyEchoData(for key: String) -> Data?
    func setStoryEchoData(_ data: Data?, for key: String)
}

extension UserDefaults: StoryEchoStorage {
    public func storyEchoData(for key: String) -> Data? { data(forKey: key) }
    public func setStoryEchoData(_ data: Data?, for key: String) {
        if let data { set(data, forKey: key) } else { removeObject(forKey: key) }
    }
}

/// 写过的话存在本机。账号和局各是各的：换了账号、开了新的一局，都看不到别人的。
public struct StoryEchoStore {
    /// 主线的站用序号，支线用自己的 id。
    public enum Place: Equatable, Sendable {
        case stop(Int), side(String)
        var key: String { switch self { case .stop(let id): "stop-\(id)"; case .side(let id): "side-\(id)" } }
    }

    private let storage: StoryEchoStorage, key: String?

    /// 没登录（账号为空）或没有局号时不存也不取，免得几个人混在一起。
    public init(account: String, run: String, storage: StoryEchoStorage = UserDefaults.standard) {
        self.storage = storage
        key = account.isEmpty || run.isEmpty ? nil : "story-said-\(account.utf8.count)-\(account)-\(run)"
    }

    public func put(_ said: [StorySaid], at place: Place) {
        var all = load()
        all[place.key] = said.isEmpty ? nil : said
        save(all)
    }

    public func said(at place: Place) -> [StorySaid]? { load()[place.key] }

    /// 取这一站该显示的几句，顺手丢掉和当前剧情对不上的记录。
    public func answer(at place: Place, script: StoryEchoScript, result: String, memory: [StorySaid]? = nil) -> StoryAnswer {
        let stored = said(at: place)
        if let stored, !script.fits(stored) { put([], at: place) }
        return script.resolve(memory: memory, stored: stored, result: result).map(StoryAnswer.said) ?? .none
    }

    public func clear() { if let key { storage.setStoryEchoData(nil, for: key) } }

    private func load() -> [String: [StorySaid]] {
        guard let key, let data = storage.storyEchoData(for: key) else { return [:] }
        return (try? JSONDecoder().decode([String: [StorySaid]].self, from: data)) ?? [:]
    }

    private func save(_ all: [String: [StorySaid]]) {
        guard let key else { return }
        storage.setStoryEchoData(all.isEmpty ? nil : try? JSONEncoder().encode(all), for: key)
    }
}

public extension Sequence where Element == StoryAnswer {
    /// 最后写下的那一句：结局和纪念卡用。
    var storyLastSaid: StorySaid? {
        reduce(nil) { last, answer in if case .said(let all) = answer { all.last ?? last } else { last } }
    }
}
