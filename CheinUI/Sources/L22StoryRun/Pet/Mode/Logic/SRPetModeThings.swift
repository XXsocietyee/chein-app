import Foundation

/// 路尽头立着的东西。原始值和网页 props.js 的 O 一样。
public enum SRPetModeThing: String, CaseIterable, Codable, Sendable {
    case gramo, telegraph, clock, rail, portico, camera, frame, mailbox, sign, gate, tree, safe, well, meter, radio, boat, seal, crate
    case column, doll, robot, projector

    public var name: String {
        switch self {
        case .gramo: "留声机"; case .telegraph: "电报机"; case .clock: "大钟"; case .rail: "石桥栏"; case .portico: "石柱廊"
        case .camera: "老相机"; case .frame: "画架"; case .mailbox: "绿信筒"; case .sign: "路牌"; case .gate: "大门"
        case .tree: "梧桐树"; case .safe: "保险柜"; case .well: "老井"; case .meter: "电表"; case .radio: "收音机"
        case .boat: "老船"; case .seal: "大印章"; case .crate: "木箱"; case .column: "石柱"; case .doll: "套娃"
        case .robot: "铁皮机器人"; case .projector: "放映机"
        }
    }

    /// 高、宽、放多大；转的那块、指针、投进去的口在哪（从脚底正中量，没有就是 nil）。数从 props.js 每件的返回值抄。
    public struct Size: Equatable, Sendable {
        public var height: Double, width: Double, scale: Double
        public var spin: SRPetModePoint?, hand: SRPetModePoint?, mouth: Double?
        init(_ height: Double, _ width: Double, _ scale: Double = 1, spin: SRPetModePoint? = nil, hand: SRPetModePoint? = nil, mouth: Double? = nil) {
            self.height = height; self.width = width; self.scale = scale; self.spin = spin; self.hand = hand; self.mouth = mouth
        }
    }
    public var size: Size {
        switch self {
        case .gramo: Size(11, 8, spin: .init(2.75, 2.3))
        case .telegraph: Size(5, 9.6, 1.12)
        case .clock: Size(17, 7, 0.82, hand: .init(0, 7.6))
        case .rail: Size(10.5, 17, 0.78)
        case .portico: Size(14.6, 16, 0.8)
        case .camera: Size(13, 6)
        case .frame: Size(11.5, 9.6)
        case .mailbox: Size(11.6, 5.8, mouth: 8.1)
        case .sign: Size(11.6, 8, spin: .init(0, 9.6))
        case .gate: Size(15.5, 13.4, 0.8)
        case .tree: Size(15, 9, 0.85)
        case .safe: Size(9.8, 9.4, spin: .init(-1, 5.4))
        case .well: Size(11.4, 9, spin: .init(0, 8.4))
        case .meter: Size(12.4, 7, spin: .init(0, 2.4))
        case .radio: Size(10, 11, spin: .init(2.9, 2.6))
        case .boat: Size(11.5, 15, 0.72, mouth: 4)
        case .seal: Size(9, 8.4)
        case .crate: Size(5.4, 8.4, mouth: 5)
        case .column: Size(12, 3.4)
        case .doll: Size(10.4, 6.8, 0.95)
        case .robot: Size(13.4, 8.6, 0.82, spin: .init(4.1, 5.6))
        case .projector: Size(13, 9.6, 0.82, spin: .init(-2.1, 10.4))
        }
    }
}

public struct SRPetModePoint: Equatable, Codable, Sendable {
    public var x: Double, y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

/// 路上缺的那块。原始值和 props.js 的 P 一样。
public enum SRPetModePart: String, CaseIterable, Codable, Sendable {
    case crank, knob, hand, rope, wing, film, lens, stamp, key, ring, leaf, bulb, bucket, brush, coin, windkey, needle
    public var name: String {
        switch self {
        case .crank: "摇把"; case .knob: "电键帽"; case .hand: "指针"; case .rope: "麻绳"; case .wing: "铜翅膀"
        case .film: "胶卷"; case .lens: "镜头"; case .stamp: "邮票"; case .key: "铜钥匙"; case .ring: "门环"
        case .leaf: "梧桐叶"; case .bulb: "灯泡"; case .bucket: "水桶"; case .brush: "毛笔"; case .coin: "旧硬币"
        case .windkey: "发条钥匙"; case .needle: "唱针"
        }
    }
}

/// 它头上顶着的那张纸；接的、投的也是它。
public enum SRPetModePaper: String, CaseIterable, Codable, Sendable {
    case note, ticket, card, letter, poster, sketch, notice, stamp
    public var name: String {
        switch self {
        case .note: "便条"; case .ticket: "电影票"; case .card: "明信片"; case .letter: "信"
        case .poster: "启事"; case .sketch: "画稿"; case .notice: "告示"; case .stamp: "邮票"
        }
    }
    /// 竖着的两种。
    public var isTall: Bool { self == .poster || self == .sketch }
}

/// 到了怎么玩。前十三种和 play3d.js 的 GAMES 同名，后五种是 hands.js 的通用动手模块。
/// 网页还有一种 ask（跟东西聊天），业主定了不接 AI、没有输入框，所以这里不认它。
public enum SRPetModeGame: String, CaseIterable, Codable, Sendable {
    case d20, dice, light, watch, turn, code, strike, `catch`, hide, pose, fit, toss, hop
    /// 跟立着的那件东西聊，话在 SRPetModeStop.talk 里，不走 SRPetModeRounds。
    case ask
    case unpack, trim, overlay, dial, join

    public var isKit: Bool { [.unpack, .trim, .overlay, .dial, .join].contains(self) }
    /// 旁白里念的一句：要做什么。前十四句从 legs.js 的 VERB 抄。
    public var verb: String {
        switch self {
        case .turn: "一起摇"; case .code: "我敲你跟"; case .strike: "卡着点敲"; case .catch: "帮我接纸"; case .hide: "猜我躲哪儿"
        case .pose: "给我拍照"; case .fit: "看我站哪儿"; case .toss: "往里投"; case .hop: "跟着我跳"; case .d20: "一起掷骰子"
        case .dice: "比比谁大"; case .light: "玩木头人"; case .watch: "一起数秒"; case .ask: "一起问问它"
        case .unpack: "拆开"; case .trim: "删字"; case .overlay: "新旧对照"; case .dial: "数一数"; case .join: "拼合"
        }
    }
}

/// 一站在宠物这一面要用的其余东西。leg 是定死的那六项，别的都在这里，没有也能玩。
public struct SRPetModeStop: Equatable, Codable, Sendable {
    /// 第几站，从 1 数。盖章和发 deed 都用它。
    public var number: Int, leg: SRPetModeLeg
    public var carry: SRPetModePaper
    /// 接几张、投几张；接的是什么；躲在什么后面；二十面骰几以上算成。
    public var count: Int?, item: String?, cover: SRPetModeThing?, need: Int?
    /// 五个动手模块的内容。
    public var kit: SRPetModeKitContent?
    /// 「问」的句子。
    var talk: SRPetPlayPerson?
    /// 服务器说这一站宠物安静：不冒出来。
    public var isQuiet: Bool
    public init(number: Int, leg: SRPetModeLeg, carry: SRPetModePaper = .letter, count: Int? = nil, item: String? = nil, cover: SRPetModeThing? = nil,
                need: Int? = nil, kit: SRPetModeKitContent? = nil, isQuiet: Bool = false) {
        self.number = number; self.leg = leg; self.carry = carry; self.count = count; self.item = item; self.cover = cover
        self.need = need; self.kit = kit; self.isQuiet = isQuiet
        // 动手模块没填内容就玩不了，当没配。
        if let game = leg.playable, game.isKit, kit?.game != game { self.leg.hasGame = false }
    }
    public var thing: SRPetModeThing? { leg.object.flatMap(SRPetModeThing.init(rawValue:)) }
    public var part: SRPetModePart? { leg.part.flatMap(SRPetModePart.init(rawValue:)) }
    /// 旁白念的名字：认识的东西念名字，作者自己起的照念。
    public var objectName: String? { thing?.name ?? leg.object }
    public var partName: String? { part?.name ?? leg.part }
}

/// 作者填的内容。答案只在这一段路的小游戏里用，不是故事的题；故事的题一律由服务器判。
public enum SRPetModeKitContent: Equatable, Codable, Sendable {
    case unpack(screws: Int, items: [String])
    case trim(text: String, keep: Int, need: [SRPetModeNeed])
    case overlay(before: URL, after: URL)
    case dial(rows: [SRPetModeRow], known: String?, picture: URL?)
    case join(picture: URL, columns: Int, rows: Int, ratio: Double)
    var game: SRPetModeGame {
        switch self { case .unpack: .unpack; case .trim: .trim; case .overlay: .overlay; case .dial: .dial; case .join: .join }
    }
}
/// 留下的字里要有这些意思。每一项里用 / 隔开的有一个就行。
public struct SRPetModeNeed: Equatable, Codable, Sendable {
    public var has: [String], say: String
    public init(has: [String], say: String) { self.has = has; self.say = say }
}
public struct SRPetModeRow: Equatable, Codable, Sendable {
    public var ask: String, answer: Int
    public init(ask: String, answer: Int) { self.ask = ask; self.answer = answer }
}
