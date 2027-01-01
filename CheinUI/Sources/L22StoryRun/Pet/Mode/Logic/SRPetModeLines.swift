import Foundation

/// 它为了什么开口。
public enum SRPetModeTopic: String, CaseIterable, Codable, Sendable {
    case hello, back, on, near, here, ok, bad, hint, wake, walk
    case poke, again, lots, head, foot, rub, lift, drop, fly, land
    case fetch, eat, full, dig, far, done, chapterEnd
    case seen, found, miss, win, lose, stop, shot, oops
}

/// 它会说的全部的话。只有这些，不接别的来源；不说剧情，不说地点。
public enum SRPetModeLines {
    static func lines(_ topic: SRPetModeTopic) -> [String] {
        switch topic {
        case .hello: ["我叫{pet}，跟我走！"]
        case .back: ["来啦！"]
        case .on: ["等等我，我跟你走。"]
        case .near: ["有味道，就在附近。", "快到了，我的角在发痒。", "往前一点，再往前一点。"]
        case .here: ["就是这儿！"]
        case .ok: ["我就知道你行。", "你动脑，我带路。", "今天的你好厉害。"]
        case .bad: ["换一个试试？", "我刚才也想选那个。"]
        case .hint: ["我闻到一条线索"]
        case .wake: ["我没睡。", "到了吗？"]
        case .walk: ["你走前面，我断后。", "脚步声我都记得。", "走累了就叫我。", "前面那个，你看见没？"]
        case .poke: ["痒！", "别戳，刚梳好的毛。", "肚子那块最软。"]
        case .again: ["还来！", "再戳我就掉毛了。", "你手好凉。"]
        case .lots: ["不理你了。", "……好吧，再摸一下。"]
        case .head: ["嘿，别压角。", "头发乱了！"]
        case .foot: ["别挠脚！", "痒痒痒！"]
        case .rub: ["左边一点……", "别停。", "就这儿，舒服。"]
        case .lift: ["飞起来了！", "高一点！"]
        case .drop: ["哎哟！", "轻点放。"]
        case .fly: ["再来一次！", "我自己跑回来了。"]
        case .land: ["落地！", "站稳了。"]
        case .fetch: ["接到了！", "再扔远一点。", "给你，有点湿。"]
        case .eat: ["还有吗？", "掉渣了，别告诉别人。", "这块最好吃。"]
        case .full: ["没有饼干了。赢我就有。"]
        case .dig: ["看，我刨到的！", "嘿，这儿有东西！"]
        case .far: ["还没到呢，往前走。", "那个？再走走就到了。"]
        case .done: ["它动了！", "修好了！"]
        case .chapterEnd: ["走完啦，歇会儿？"]
        case .seen: ["看见你了！", "动了动了！"]
        case .found: ["你怎么知道！", "眼真尖。"]
        case .miss: ["我在这儿呢！", "猜错啦。"]
        case .win: ["我赢了！", "看我的。"]
        case .lose: ["再来一把。", "你运气真好。"]
        case .stop: ["我数完了。"]
        case .shot: ["这张好看！", "再来一张！"]
        case .oops: ["还没摆好呢！", "别拍这张！"]
        }
    }

    /// 快走到一样东西跟前时说的，按东西分。
    static func near(object: String) -> String? {
        switch object {
        case "gramo": "前面有人在放唱片？"
        case "telegraph": "滴、滴滴……你听。"
        case "clock": "好大一口钟。"
        case "rail": "这儿风真大。"
        case "portico": "柱子这么粗，好躲。"
        case "camera": "等等，我头发乱不乱？"
        case "frame": "站远一点，我看看。"
        case "mailbox": "绿的！能投信的！"
        case "sign": "那儿有块牌子。"
        case "gate": "有扇门，敲不敲？"
        case "tree": "树底下凉快。"
        case "safe": "它咔哒咔哒响。"
        case "well": "底下黑黑的。"
        case "meter": "它在转，我看见了。"
        case "radio": "它在嗡嗡响。"
        case "boat": "有船！"
        case "seal": "啪，盖一下！"
        case "crate": "箱子！我能钻进去。"
        default: nil
        }
    }

    // MARK: 问它

    /// 网页聊天那一面底下的三句快捷话，和它写好的回答。{} 里的字到时候再填。
    static let ask: [SRPetModeAsk: String] = [.ahead: "前面是什么？", .far: "还有多远？", .spin: "转个圈", .who: "你是谁？", .tired: "走累了"]
    static let ahead = "{object}！到了咱俩{verb}。", aheadHere = "{object}！来，{verb}。", farHere = "就是这儿！", who = "我叫{pet}。", tired = "那就坐会儿，我也趴一下。", farLong = "还有 {m} 米。慢慢走，我不急。", farShort = "还有 {m} 米，我闻到了。", spin = "看好了！"

    static func near(object: String, pet: DGPet) -> String? { near(object: object).map { own($0, pet: pet) } }

    public static var all: [String] {
        SRPetModeTopic.allCases.flatMap(lines) + SRPetModeThing.allCases.compactMap { near(object: $0.rawValue) } + SRPetWords.own.values.flatMap(\.values).sorted()
            + SRPetModeAsk.allCases.compactMap { ask[$0] } + [ahead, aheadHere, farHere, farLong, farShort, spin, who, tired]
    }

    /// 第 count 次说这个话题该说哪一句，从 0 数。轮着来，挨着的两次不会一样（只有一句的除外）。
    public static func next(_ topic: SRPetModeTopic, count: Int) -> String { pick(lines(topic), count) }

    public static func next(_ topic: SRPetModeTopic, count: Int, pet: DGPet) -> String { own(next(topic, count: count), pet: pet) }

    static func own(_ line: String, pet: DGPet) -> String { SRPetWords.line(line, pet: pet) }

    private static func pick(_ all: [String], _ count: Int) -> String {
        let i = count % all.count
        return all[i < 0 ? i + all.count : i]
    }
}

/// 每个话题说到第几句了。
public struct SRPetModeTalk: Equatable, Sendable {
    private var counts: [SRPetModeTopic: Int] = [:]
    public init() {}
    public mutating func line(_ topic: SRPetModeTopic, pet: DGPet) -> String {
        defer { counts[topic, default: 0] += 1 }
        return SRPetModeLines.next(topic, count: counts[topic, default: 0], pet: pet)
    }
    /// 气泡留多久：字越多越久。
    public static func seconds(_ line: String) -> Double { SRPetTouchTalk.seconds(line) }
}

extension SRPetModeTopic {
    /// 宠物本体被碰到时报的话题，名字和这里的一样。
    init(_ topic: SRPetTopic) {
        switch topic {
        case .wake: self = .wake; case .poke: self = .poke; case .again: self = .again; case .lots: self = .lots; case .head: self = .head; case .foot: self = .foot
        case .rub: self = .rub; case .lift: self = .lift; case .drop: self = .drop; case .fly: self = .fly; case .land: self = .land
        }
    }
    /// 开口的时候嘴跟着动几秒。别的话题有自己的动作，不抢。
    var mouth: Double? { switch self { case .hello, .back, .walk: 1.9; default: nil } }
}

/// 点一下就能问的几句。没有输入框，也不接 AI，回答全是写好的。
public enum SRPetModeAsk: String, CaseIterable, Sendable {
    case ahead, far, spin, who, tired
    /// 点了以后它想这么久才开口。
    static let think = 0.45
    struct Answer: Equatable, Sendable { var line: String, clip: DGPetClip, seconds: Double, hop = 0.0 }

    /// 现在问得出答案的才露出来：前面什么都没立就不问前面，没有定位就不问多远。到了也留着，玩小游戏时才收起。
    static func open(_ leg: SRPetModeLeg) -> [SRPetModeAsk] {
        allCases.filter { switch $0 { case .ahead: leg.object != nil; case .far: leg.metersLeft != nil; case .spin, .who, .tired: true } }
    }
    /// object 是前面那件东西叫什么。
    func answer(_ leg: SRPetModeLeg, isHere: Bool, object: String?, pet: DGPet) -> Answer? {
        switch self {
        case .ahead:
            guard let key = leg.object, let object else { return nil }
            let line: String
            if let verb = leg.playable?.verb { line = (isHere ? SRPetModeLines.aheadHere : SRPetModeLines.ahead).replacingOccurrences(of: "{object}", with: object).replacingOccurrences(of: "{verb}", with: verb) }
            else { line = SRPetModeLines.near(object: key, pet: pet) ?? object + "！" }   // 这一站没有玩法，不说「到了咱俩」
            return Answer(line: line, clip: .talk, seconds: Self.mouth(line))
        case .far:
            guard let m = leg.metersLeft else { return nil }
            if isHere { return Answer(line: SRPetModeLines.farHere, clip: .talk, seconds: 2) }
            return Answer(line: (m > 150 ? SRPetModeLines.farLong : SRPetModeLines.farShort).replacingOccurrences(of: "{m}", with: "\(m)"), clip: m <= 150 ? .sniff : .talk, seconds: 2)
        case .spin: return Answer(line: SRPetModeLines.spin, clip: .cheer, seconds: 1.9, hop: 4)
        case .who: let line = SRPetModeLines.who.replacingOccurrences(of: "{pet}", with: pet.name); return Answer(line: line, clip: .talk, seconds: Self.mouth(line))
        case .tired: return Answer(line: SRPetModeLines.tired, clip: .sleep, seconds: 5)
        }
    }
    static func mouth(_ line: String) -> Double { min(3.6, max(1.2, Double(line.count) * 0.13)) }
}
