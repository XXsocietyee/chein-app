import Foundation
import SRCore

// 出发画面、章节标题的规则和版式数字。原型出处：proto/run/src/base.html 的 showBrief、.brief__*、.chh、chapterRoute。

/// 中英两份字。界面里再转成 CheinCopy。
public struct StoryFrontWords: Equatable, Sendable {
    public var zh: String, en: String
    public init(zh: String, en: String) { self.zh = zh; self.en = en }
}

/// 出发画面上的一个数。没有的数据不画，也不补零。
public struct StoryFact: Identifiable, Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable { case minutes, kilometers, stops, year }
    public var kind: Kind
    public var value: Double?
    public var id: String { kind.rawValue }
    public init(_ kind: Kind, _ value: Double?) { self.kind = kind; self.value = value }

    /// 要画的那几个：值要有、要大于零；同一种只留第一个。
    public static func shown(_ facts: [StoryFact]) -> [StoryFact] {
        var seen = Set<Kind>()
        return facts.filter { fact in
            fact.number != nil && seen.insert(fact.kind).inserted
        }
    }

    /// 写在屏幕上的数：公里最多一位小数，其余取整。写出来是 0 的也当没有。
    public var number: String? {
        guard let value, value.isFinite, value > 0, value < 1_000_000 else { return nil }
        let tenths = kind == .kilometers ? Int((value * 10).rounded()) : Int(value.rounded()) * 10
        guard tenths > 0 else { return nil }
        return tenths % 10 == 0 ? String(tenths / 10) : "\(tenths / 10).\(tenths % 10)"
    }

    public var unit: StoryFrontWords {
        switch kind {
        case .minutes: StoryFrontWords(zh: "分钟", en: "min")
        case .kilometers: StoryFrontWords(zh: "公里", en: "km")
        case .stops: StoryFrontWords(zh: "站", en: number == "1" ? "stop" : "stops")
        case .year: StoryFrontWords(zh: "年", en: "year")
        }
    }
}

/// 出发画面里的「第一站」：站名和地址，都由服务器给。
public struct StoryFirstStop: Equatable, Sendable {
    public var name: String, address: String
    public init(name: String, address: String = "") { self.name = name; self.address = address }
}

public enum StoryFrontText {
    private static let digits = ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]

    /// 第二章。十以后用数字（第 11 章），和现有章节列表一致。
    public static func chapter(_ number: Int) -> StoryFrontWords {
        let zh = (1...10).contains(number) ? "第\(digits[number - 1])章" : "第 \(number) 章"
        return StoryFrontWords(zh: zh, en: "Chapter \(number)")
    }

    /// 章节封面上的小字：第二章 · 3 站。没有站就只写章号。
    public static func gateKicker(_ number: Int, stops: Int) -> StoryFrontWords {
        let mark = chapter(number)
        guard stops > 0 else { return mark }
        return StoryFrontWords(zh: "\(mark.zh) · \(stops) 站", en: "\(mark.en) · \(stops) \(stops == 1 ? "stop" : "stops")")
    }

    /// 标题上面那行：第二章 · 主题名。
    public static func headingKicker(_ number: Int, topic: String) -> StoryFrontWords {
        let mark = chapter(number), name = clean(topic)
        return name.isEmpty ? mark : StoryFrontWords(zh: "\(mark.zh) · \(name)", en: "\(mark.en) · \(name)")
    }

    /// 本章要走 3 站 · 约 9 分钟。分钟没给就不写。
    public static func route(stops: Int, minutes: Int?) -> StoryFrontWords? {
        guard stops > 0 else { return nil }
        let zh = "本章要走 \(stops) 站", en = "\(stops) \(stops == 1 ? "stop" : "stops") in this chapter"
        guard let minutes, minutes > 0 else { return StoryFrontWords(zh: zh, en: en) }
        return StoryFrontWords(zh: "\(zh) · 约 \(minutes) 分钟", en: "\(en) · about \(minutes) min")
    }

    public static func greet(_ pet: Pet) -> StoryFrontWords {
        StoryFrontWords(zh: "先听\(pet.name)说两句", en: "Hear from \(pet.rawValue.capitalized) first")
    }

    public static func clean(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// 出发画面底下的按钮。同一时间只有一个是「现在该做的」。
public enum StoryFrontAction: Equatable, Sendable {
    case start, resume, greet

    /// 排好的顺序，第一个最显眼。有没走完的局时先接着上次，不然就是出发。
    public static func list(canResume: Bool, canGreet: Bool) -> [StoryFrontAction] {
        (canResume ? [.resume, .start] : [.start]) + (canGreet ? [.greet] : [])
    }

    public func words(_ pet: Pet) -> StoryFrontWords {
        switch self {
        case .start: StoryFrontWords(zh: "看路线，出发", en: "See the route and start")
        case .resume: StoryFrontWords(zh: "接着上次", en: "Continue")
        case .greet: StoryFrontText.greet(pet)
        }
    }

    /// 最大几档字号时只钉住最要紧的那个，其余跟着正文滚，不挡字。
    public static func pinned(_ all: [StoryFrontAction], largeType: Bool) -> [StoryFrontAction] {
        largeType ? Array(all.prefix(1)) : all
    }
}

/// 标题下面那条路线：每一站一个记号。
public struct StoryRouteMark: Identifiable, Equatable, Sendable {
    public enum State: Equatable, Sendable { case done, now, ahead }
    public let id: Int
    public var number: Int, name: String, state: State

    /// 走过的打勾；第一个能去的是现在该去的；其余在前面等着。最多一个「现在」。
    public static func marks(_ chapter: StoryChapter, firstNumber: Int = 1) -> [StoryRouteMark] {
        marks(chapter.blocks.compactMap { block -> StoryStop? in
            if case .stop(let stop) = block.kind { return stop }
            return nil
        }, firstNumber: firstNumber)
    }

    public static func marks(_ stops: [StoryStop], firstNumber: Int = 1) -> [StoryRouteMark] {
        let now = stops.firstIndex { [.open, .arrived, .checking].contains($0.state) }
        return stops.enumerated().map { index, stop in
            var state = index == now ? State.now : .ahead
            if case .done = stop.state { state = .done }
            return StoryRouteMark(id: stop.id, number: firstNumber + index, name: stop.name, state: state)
        }
    }
}

/// 上一章末尾那行字走到这一章标题的位置：共用的编号和节奏（echo.js carry：760 毫秒）。
public enum StoryHeadingMove {
    public static let seconds = 0.76
    public static let curve = StoryFrontCurve(0.5, 0, 0.15, 1)
    public static func id(_ chapterID: String) -> String { "story.title." + chapterID }
}

/// CSS 的 cubic-bezier。
public struct StoryFrontCurve: Equatable, Sendable {
    public let x1: Double, y1: Double, x2: Double, y2: Double
    public init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) { self.x1 = x1; self.y1 = y1; self.x2 = x2; self.y2 = y2 }

    public func at(_ x: Double) -> Double {
        if x <= 0 { return 0 }
        if x >= 1 { return 1 }
        var low = 0.0, high = 1.0
        for _ in 0..<30 {
            let mid = (low + high) / 2
            if Self.axis(mid, x1, x2) < x { low = mid } else { high = mid }
        }
        return Self.axis((low + high) / 2, y1, y2)
    }

    private static func axis(_ t: Double, _ a: Double, _ b: Double) -> Double {
        let u = 1 - t
        return 3 * u * u * t * a + 3 * u * t * t * b + t * t * t
    }
}

/// 「现在该做的」那个按钮自己先动一下：进来后一次，之后每五秒没动再一次。
public enum StoryFrontNudge {
    public static let first = 0.9, every = 5.0, length = 0.7

    /// 第几次示范之前要等多久。碰一下屏幕就从第 0 次重新数。
    public static func wait(round: Int) -> Double { round <= 0 ? first : every - length }
}

public enum StoryFrontLayout {
    /// .brief__c 左右 28，按钮左右 24、高 50。
    public static let side = 28.0, actionSide = 24.0, actionHeight = 50.0, hit = 44.0

    /// 安全区顶到第一行字：网页在 140，安全区顶是 47。最大几档字号时收紧，只让开返回按钮。
    public static func top(largeType: Bool) -> Double { largeType ? 56 : 93 }
    /// 整屏淡入。
    public static let enter = 0.6

    /// 标题字号：46，末世和城市 44（.brief__t）。之后再跟系统字号走。
    public static func titleSize(_ look: Look) -> Double { look == .survival || look == .cyber ? 44 : 46 }

    /// 封面的宽高比；大屏上内容最宽 440，封面最高就是 330。
    public static let coverAspect = 4.0 / 3, maxWidth = 440.0
}
