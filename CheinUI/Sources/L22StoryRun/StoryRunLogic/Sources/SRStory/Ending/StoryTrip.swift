import Foundation
import SRCore

/// 一次收下的只读快照。纪念、护照和记录不各自重读同一局。
public struct StoryTrip: Equatable, Sendable {
    public struct Node: Equatable, Sendable {
        let usedHints: [String]?
        let skipped: Bool
        let doneAt: Int64?

        public init(usedHints: [String]?, skipped: Bool = false, completionMode: String? = nil, doneAt: Int64? = nil) {
            self.usedHints = usedHints
            self.skipped = skipped || completionMode?.uppercased() == "SKIPPED"
            self.doneAt = doneAt
        }
    }

    /// 缺字段和显式 [] 只有原始 usedHints 能区分。旧主机给出的非空记录仍可用。
    public static func record(_ source: StoryToolsRead) -> StoryToolsRead {
        var data = source
        data.stops = source.stops.compactMap { stop in
            let node = source.tripNodes[stop.id]
            guard node?.skipped != true else { return nil }
            var copy = stop
            copy.hints = node?.usedHints ?? (stop.hints?.isEmpty == false ? stop.hints : nil)
            return copy
        }
        let done = data.stops.filter(\.done)
        if done.allSatisfy({ (source.tripNodes[$0.id]?.doneAt ?? 0) > 0 }) {
            let times = source.tripNodes
            data.stops = done.sorted { (times[$0.id]?.doneAt ?? 0) < (times[$1.id]?.doneAt ?? 0) }
                + data.stops.filter { !$0.done }
        }
        return data
    }

    public let read: StoryToolsRead
    public let stamps: [StoryStamp]
    public let positions: [Int: StoryGeo]
    public let book: StoryPassportBook
    public var recap: StoryRecapView { StoryRecapView(read) }

    /// 护照只用已完成的站。没拿到本局的卡、走站或结局，继续留在结局。
    public init?(_ source: StoryToolsRead?, finished: Bool, run: RunState?, completedStops: Set<Int>? = nil,
                 position: (Int) -> StoryGeo?) {
        guard finished, var data = source, !data.topic.allSatisfy(\.isWhitespace) else { return nil }
        if let completedStops, Set(data.done.map(\.id)) != completedStops { return nil }
        guard Set(data.stops.map(\.id)).count == data.stops.count else { return nil }
        if let run {
            guard run.phase == .done, run.card != nil, run.ending != nil, run.end?.final != false,
                  let id = run.sessionId, !id.isEmpty, data.run == nil || data.run?.sessionId == id else { return nil }
        } else if data.run != nil { return nil }
        data = Self.record(data)
        data.run = run
        data.medals = data.medals.compactMap(StoryClueRow.clean)
        if StoryClueRow.clean(data.ending) == nil, let line = run?.ending?.lines.first {
            data.ending = (run?.pet ?? data.pet).fill(line)
        }
        let stamps = StoryStamp.all(data)
        guard !stamps.isEmpty else { return nil }
        var points: [Int: StoryGeo] = [:]
        for stop in stamps {
            if let p = position(stop.id), p.isValid, p.latitude != 0, p.longitude != 0 { points[stop.id] = p }
        }
        let measured = Self.distance(stamps.compactMap { points[$0.id] })
        data.kilometres = Self.kilometres(data.kilometres ?? measured)
        self.read = data
        self.positions = points
        self.stamps = stamps
        book = StoryPassportBook(stops: stamps.count, medals: !data.medals.isEmpty,
                                 summary: data.kilometres != nil || (data.seconds ?? 0) > 0,
                                 route: !points.isEmpty)
    }

    /// pages/play/index.js _reviewDistanceKm，utils/geo.js haversine。
    static func distance(_ points: [StoryGeo]) -> String? {
        guard points.count >= 2 else { return nil }
        let rad = Double.pi / 180
        var km = 0.0
        for (a, b) in zip(points, points.dropFirst()) {
            let x = sin((b.latitude - a.latitude) * rad / 2)
            let y = sin((b.longitude - a.longitude) * rad / 2)
            let h = x * x + cos(a.latitude * rad) * cos(b.latitude * rad) * y * y
            km += 12742 * asin(sqrt(min(1, h)))
        }
        return String(format: km >= 10 ? "%.0f" : "%.1f", km)
    }

    /// run-passport/lib/model.js sumOf。小于显示精度也不印 0。
    static func kilometres(_ raw: String?) -> String? {
        guard let raw, let value = Double(raw), value.isFinite, value > 0 else { return nil }
        let km = (value * 10).rounded() / 10
        guard km.isFinite, km > 0 else { return nil }
        return String(format: km.rounded() == km ? "%.0f" : "%.1f", km)
    }

    public static func dice(_ run: RunState?) -> [DieResult] {
        [run?.start, run?.mid, run?.end].compactMap { $0 }.filter(\.final)
    }

    public func arrival(_ stop: Int) -> String? {
        guard let ms = read.tripNodes[stop]?.doneAt, ms > 0 else { return nil }
        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US_POSIX")
        clock.timeZone = TimeZone(secondsFromGMT: 8 * 3600)
        clock.dateFormat = "HH:mm"
        return clock.string(from: Date(timeIntervalSince1970: Double(ms) / 1000))
    }

    public var items: [StoryThing] {
        Array(StoryBagView(read).slots.compactMap { slot -> StoryThing? in
            if case .thing(let thing) = slot, !thing.name.isEmpty { return thing }
            return nil
        }.prefix(12))
    }

    public var clue: String {
        let text = StoryBagView(read).scraps.filter { $0.photo == nil && !$0.id.hasPrefix("photo:") }.compactMap(\.text)
        return SRPassportClue.last(text, secrets: read.stops.flatMap { [$0.answer, $0.pass].compactMap { $0 } })
    }
}

/// 只有按钮可以盖章或回票夹。翻页、重入、快速连点都不能绕过盖章。
public struct StoryPassportFlow: Equatable, Sendable {
    public enum Stage: Equatable, Sendable { case map, card, book, closing, wallet }
    public private(set) var stage: Stage
    public private(set) var page: Int
    public private(set) var sealed: Bool
    private let count: Int
    private var pressed: Double?

    public init(book: StoryPassportBook, hasMap: Bool, sealed: Bool) {
        self.sealed = sealed
        stage = sealed ? .book : hasMap ? .map : .card
        page = book.seal
        count = book.pages.count
    }
    public mutating func advance() {
        switch stage {
        case .map: stage = .card
        case .card: stage = .book
        default: break
        }
    }
    public mutating func turn(_ delta: Int) {
        guard stage == .book, sealed, delta == 1 || delta == -1 else { return }
        page = min(count - 1, max(0, page + delta))
    }
    public mutating func stamp(at now: Double) -> Bool {
        guard stage == .book, !sealed else { return false }
        sealed = true
        pressed = now
        return true
    }
    public mutating func close(at now: Double) {
        guard stage == .book, sealed, pressed.map({ now - $0 >= 0.6 }) ?? true else { return }
        stage = .closing
    }
    public mutating func finish() -> Bool {
        guard stage == .closing else { return false }
        stage = .wallet
        return true
    }

    /// subpackagePass/run-passport/times.js 的 home 和 still.home，单位毫秒。
    public static func duration(_ look: Look, reduced: Bool) -> Int {
        reduced ? (look == .stardust ? 500 : 320) : 1890
    }
}
