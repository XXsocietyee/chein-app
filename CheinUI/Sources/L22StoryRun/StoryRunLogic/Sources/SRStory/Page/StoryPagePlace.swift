import Foundation
import SRCore

/// 读到哪里。只记块的 id 和块内比例，不记像素。
public struct StoryReadingPlace: Codable, Equatable, Sendable {
    public var chapterID: String
    /// nil：还在一章的开头。
    public var blockID: String?
    /// 阅读线落在这一块从上到下的几成，0...1。
    public var fraction: Double
    /// 当时这一块有多少个字；不是正文为 nil。后来接长了，用它折算回原来那一句。
    public var length: Int?
    /// 它前面的块，近的在前。这一块被删掉时退到最近还在的那块。
    public var before: [String]

    public init(chapterID: String, blockID: String?, fraction: Double = 0, length: Int? = nil, before: [String] = []) {
        self.chapterID = chapterID; self.blockID = blockID; self.fraction = fraction; self.length = length; self.before = before
    }
    public static func top(_ chapterID: String) -> StoryReadingPlace { StoryReadingPlace(chapterID: chapterID, blockID: nil) }
}

/// 一行在内容里的位置（从内容最顶上算起）。
public struct StoryRowFrame: Equatable, Sendable {
    public var id: String, top: Double, height: Double, length: Int?
    public init(id: String, top: Double, height: Double, length: Int? = nil) {
        self.id = id; self.top = top; self.height = height; self.length = length
    }
}

/// 只在一次明确的返回或应声时消费一次。图片加载、定位更新、滚动回报都不产生请求。
public struct StoryStationPlacement: Equatable, Sendable {
    public enum Reason: Equatable, Sendable {
        case resume, pet, bag, history, foreground, resize, reply
    }

    public private(set) var reason: Reason?
    public private(set) var sequence = 0

    public init() {}

    public mutating func request(_ reason: Reason) {
        sequence += 1
        self.reason = reason
    }

    public mutating func take(_ sequence: Int, reduced: Bool) -> Bool? {
        guard sequence == self.sequence, let reason else { return nil }
        self.reason = nil
        return reason == .reply && !reduced
    }
}

public enum StoryPlaceMath {
    static let trail = 12

    /// `frames` 按从上到下的顺序。`line` 是阅读线离视口顶的距离。
    public static func capture(chapterID: String, frames: [StoryRowFrame], offset: Double, line: Double) -> StoryReadingPlace {
        let y = offset + line
        guard offset > 1, let i = frames.lastIndex(where: { $0.top <= y }) else { return .top(chapterID) }
        let f = frames[i]
        let part = f.height > 0 ? min(1, max(0, (y - f.top) / f.height)) : 0
        return StoryReadingPlace(chapterID: chapterID, blockID: f.id, fraction: part, length: f.length,
                                 before: frames[..<i].suffix(trail).reversed().map(\.id))
    }

    /// 回到同一句要滚到的位置；0 是一章开头。
    public static func offset(for place: StoryReadingPlace, chapterID: String, frames: [StoryRowFrame], line: Double, maxOffset: Double) -> Double {
        guard place.chapterID == chapterID, let id = place.blockID else { return 0 }
        let target: Double
        if let f = frames.first(where: { $0.id == id }) {
            var part = place.fraction.isFinite ? min(1, max(0, place.fraction)) : 0
            if let was = place.length, let now = f.length, now > was, was > 0 { part *= Double(was) / Double(now) }
            target = f.top + f.height * part
        } else if let f = place.before.lazy.compactMap({ id in frames.first { $0.id == id } }).first {
            target = f.top + f.height
        } else { return 0 }
        return min(max(0, maxOffset), max(0, target - line))
    }
}

/// 换字号、换主题、转屏时，先记住老位置，等新版式量好再回去；中间那几下滚动不算读者滑的。
public struct StoryPlaceKeeper: Equatable, Sendable {
    public private(set) var place: StoryReadingPlace
    public private(set) var restoring = true
    private var layout: String

    public init(chapterID: String, saved: StoryReadingPlace?, layout: String) {
        place = saved.flatMap { $0.chapterID == chapterID ? $0 : nil } ?? .top(chapterID)
        self.layout = layout
    }

    public mutating func relayout(_ next: String) { if next != layout { layout = next; restoring = true } }

    /// 返回 true 表示位置变了，该存。
    public mutating func scrolled(frames: [StoryRowFrame], offset: Double, line: Double, layout now: String) -> Bool {
        relayout(now)
        guard !restoring else { return false }
        let next = StoryPlaceMath.capture(chapterID: place.chapterID, frames: frames, offset: offset, line: line)
        defer { place = next }
        return next != place
    }

    /// 新版式量好了。返回要滚到的位置；行没量齐时返回 nil，继续等。
    public mutating func settled(frames: [StoryRowFrame], rows: Int, line: Double, maxOffset: Double) -> Double? {
        guard restoring, frames.count == rows else { return nil }
        return StoryPlaceMath.offset(for: place, chapterID: place.chapterID, frames: frames, line: line, maxOffset: maxOffset)
    }
    public mutating func restored() { restoring = false }
}

/// 谁的、哪一局。两样都有才存。
public struct StoryPlaceScope: Hashable, Sendable {
    public var account: String, run: String
    public init?(account: String?, run: String?) {
        guard let account, let run, !account.isEmpty, !run.isEmpty else { return nil }
        self.account = account; self.run = run
    }
    /// 带上长度，账号和局怎么拼都不会撞到一起。
    public var key: String { "story.place.\(account.utf8.count).\(account).\(run)" }
}

public protocol StoryPlaceStore {
    func load(_ scope: StoryPlaceScope) -> StoryReadingPlace?
    func save(_ place: StoryReadingPlace, _ scope: StoryPlaceScope)
    func remove(_ scope: StoryPlaceScope)
}

public struct StoryPlaceDefaults: StoryPlaceStore {
    private let defaults: UserDefaults
    public init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }
    public func load(_ scope: StoryPlaceScope) -> StoryReadingPlace? {
        defaults.data(forKey: scope.key).flatMap { try? JSONDecoder().decode(StoryReadingPlace.self, from: $0) }
    }
    public func save(_ place: StoryReadingPlace, _ scope: StoryPlaceScope) {
        if let data = try? JSONEncoder().encode(place) { defaults.set(data, forKey: scope.key) }
    }
    public func remove(_ scope: StoryPlaceScope) { defaults.removeObject(forKey: scope.key) }
}

/// 开局分到一半的分法：没点「出发」就退出，再进来还是这样。
public struct StorySplitDefaults {
    private let defaults: UserDefaults
    public init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }
    private func key(_ scope: StoryPlaceScope) -> String { "story.split." + scope.key }
    public func load(_ scope: StoryPlaceScope) -> RunStats? { defaults.data(forKey: key(scope)).flatMap { try? JSONDecoder().decode(RunStats.self, from: $0) } }
    public func save(_ split: RunStats, _ scope: StoryPlaceScope) { if let data = try? JSONEncoder().encode(split) { defaults.set(data, forKey: key(scope)) } }
    public func remove(_ scope: StoryPlaceScope) { defaults.removeObject(forKey: key(scope)) }
}
