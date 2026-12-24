import Foundation

/// 五个宠物的序列图。格子大小、帧数、脚底位置五个都一样，换谁都不挪位。
extension PetAct {
    /// 帧数、每秒几帧、是不是往返播放。
    public var clip: (frames: Int, fps: Double, pingPong: Bool) {
        switch self {
        case .idle: (32, 12, true)
        case .walk, .walkf, .walkr, .walks, .walkb, .walkq: (16, 20, false)
        case .sniff, .talk: (24, 15, false)
        case .cheer: (14, 15, false)
        case .sad: (16, 10, true)
        case .sleep: (16, 8, true)
        case .poke: (20, 18, false)
        }
    }

    /// 从这个动作开始算过了几秒，该是第几帧。减弱动态时停在一帧上。
    public func frame(at seconds: Double, reduced: Bool = false) -> Int {
        let (n, fps, pingPong) = clip
        if reduced { return min(4, n - 1) }
        let i = Int(max(0, seconds) * fps)
        guard pingPong else { return i % n }
        let k = i % (2 * n - 2)
        return k < n ? k : 2 * n - 2 - k
    }
}

/// 一张序列图：谁、什么动作、哪种大小。8 列。
public struct PetSheet: Hashable, Sendable {
    public enum Size: String, Sendable {
        case stage, small
        /// 摆放用的格子，五个宠物、每个动作都一样。
        public var cell: (width: Int, height: Int) { self == .stage ? (360, 381) : (240, 254) }
    }
    public static let columns = 8
    /// 图在哪，只写在这一处。换图用新前缀，不覆盖旧的。
    public static let base = URL(string: "https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261223/pets5-1/")!
    private static let wideBase = URL(string: "https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261223/pets5-2/")!

    public var pet: Pet, act: PetAct, size: Size
    public init(_ pet: Pet, _ act: PetAct, _ size: Size) { self.pet = pet; self.act = act; self.size = size }

    /// 屏幕上画多宽、几倍屏，挑够用的那张。
    public static func size(width: Double, scale: Double) -> Size { width * scale > Double(Size.small.cell.width) * 1.2 ? .stage : .small }

    public var path: String { "\(pet.rawValue)/\(act.rawValue)@\(size.rawValue).webp" }
    public var url: URL { (isWide ? Self.wideBase : Self.base).appendingPathComponent(path) }
    /// 阿蓬这六张重新出过，格子放宽，伸手甩手不再碰到边。中心没变：左右各多 40、上下各多 26（原图 480 × 508），身子大小和脚的位置照旧。
    public var isWide: Bool { pet == .peng && [.cheer, .sniff, .talk, .walk, .walkr, .walks].contains(act) }
    /// 图里一格多大（像素）。
    public var cell: (width: Int, height: Int) { isWide ? (size == .stage ? (420, 420) : (280, 280)) : size.cell }
    /// 画的时候比摆放的格子宽几倍、高几倍，中心对中心。
    public var spill: (across: Double, up: Double) { isWide ? (560.0 / 480, 560.0 / 508) : (1, 1) }
    /// 静止的一张（idle 第 12 帧），一格大小。选宠物、纪念卡这种不动的地方用。
    public static func still(_ pet: Pet, _ size: Size) -> URL { base.appendingPathComponent("\(pet.rawValue)/still@\(size.rawValue).webp") }
    public var pixels: (width: Int, height: Int) {
        let rows = (act.clip.frames + Self.columns - 1) / Self.columns
        return (cell.width * Self.columns, cell.height * rows)
    }
    /// 解开以后占多少内存。
    public var bytes: Int { pixels.width * pixels.height * 4 }
    /// 第几帧在图里的位置（像素）。
    public func origin(frame: Int) -> (x: Int, y: Int) { (frame % Self.columns * cell.width, frame / Self.columns * cell.height) }
}

extension Pet {
    /// 这一局是谁：有局听这一局的，中途在外面换了也不变；还没开局用玩家选中的，没选过是阿蓬。
    public static func current(run: RunState?, picked: String?) -> Pet { run?.pet ?? picked.flatMap(Pet.init) ?? .peng }
}

/// 解开的图最多留这么多，满了先放最久没用的。正在画的那张（最后用的）永远留着。
public struct SheetCache<Image> {
    public let limit: Int
    private var held: [(sheet: PetSheet, image: Image)] = []
    public init(limit: Int = 32 << 20) { self.limit = limit }

    public var bytes: Int { held.reduce(0) { $0 + $1.sheet.bytes } }
    public var count: Int { held.count }

    public mutating func get(_ sheet: PetSheet) -> Image? {
        guard let i = held.firstIndex(where: { $0.sheet == sheet }) else { return nil }
        held.append(held.remove(at: i))
        return held.last!.image
    }
    /// 只看不算用过。画的时候用这个，免得每一帧都改动。
    public func peek(_ sheet: PetSheet) -> Image? { held.first { $0.sheet == sheet }?.image }
    public mutating func put(_ image: Image, for sheet: PetSheet) {
        held.removeAll { $0.sheet == sheet || $0.sheet.pet != sheet.pet }
        held.append((sheet, image))
        while bytes > limit, held.count > 1 { held.removeFirst() }
    }
    /// 内存告急：只留正在画的那张。离开页面：全放。
    public mutating func trim() { held = Array(held.suffix(1)) }
    public mutating func clear() { held = [] }
}
