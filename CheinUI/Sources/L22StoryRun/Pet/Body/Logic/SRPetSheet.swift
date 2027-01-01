import Foundation

/// 序列图：一行 8 格，从左到右、从上到下。每格多大从图片本身算，不写死。五个宠物同一张表。
struct SRPetSheet: Equatable, Sendable {
    static let columns = 8
    var frames: Int, fps: Double, pingpong: Bool
    var rows: Int { (frames + Self.columns - 1) / Self.columns }

    static func info(_ clip: DGPetClip) -> SRPetSheet {
        switch clip {
        case .idle: SRPetSheet(frames: 32, fps: 12, pingpong: true)
        case .sniff: SRPetSheet(frames: 24, fps: 15, pingpong: false)
        case .cheer: SRPetSheet(frames: 14, fps: 15, pingpong: false)
        case .sad: SRPetSheet(frames: 16, fps: 10, pingpong: true)
        case .sleep: SRPetSheet(frames: 16, fps: 8, pingpong: true)
        case .talk: SRPetSheet(frames: 24, fps: 15, pingpong: false)
        case .poke: SRPetSheet(frames: 20, fps: 18, pingpong: false)
        case .walk, .walkf, .walkr, .walks, .walkb, .walkq: SRPetSheet(frames: 16, fps: 20, pingpong: false)
        }
    }

    /// 第几格在图上的哪里。
    func rect(frame: Int, imageWidth: Int, imageHeight: Int) -> (x: Int, y: Int, width: Int, height: Int) {
        let i = min(frames - 1, max(0, frame)), w = imageWidth / Self.columns, h = imageHeight / rows
        return (i % Self.columns * w, i / Self.columns * h, w, h)
    }
}

/// 一格图的两种格子。伸手、甩手那几张出了旧格子，换成放宽的：同一个中心，左右各多 40、上下各多 26（原图像素），身子大小和脚的位置不变。
/// 是哪种看图自己的长宽比，不用另外记。摆放一律照 narrow（SRPetPlace.cell），画的时候按这里放大。
enum SRPetCell: Equatable, Sendable {
    case narrow, wide
    static func of(width: Double, height: Double) -> SRPetCell { width > height * 0.97 ? .wide : .narrow }
    /// 比 narrow 宽几倍、高几倍；脚离底边占一格高的多少。
    var across: Double { self == .wide ? 560.0 / 480 : 1 }
    var up: Double { self == .wide ? 560.0 / 508 : 1 }
    var foot: Double { self == .wide ? 64.0 / 560 : SRPetPlace.foot }
    /// narrow 那一块在这一格里占哪儿。
    var inner: (x: Double, y: Double, width: Double, height: Double) { ((1 - 1 / across) / 2, (1 - 1 / up) / 2, 1 / across, 1 / up) }
}

/// 图放在哪。换图用新的前缀，不覆盖旧的；地址只在这里写一次。
enum SRPetSource {
    /// stage 一格 360 × 381，small 一格 240 × 254；放宽的是 420 × 420 和 280 × 280。
    enum Size: String, Sendable { case stage, small }
    static let base = "https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261223/"
    /// 阿蓬这六张重新出过，手不再碰到格子边。
    static func isWide(_ pet: DGPet, _ clip: DGPetClip) -> Bool { pet == .peng && [.cheer, .sniff, .talk, .walk, .walkr, .walks].contains(clip) }

    static func url(_ pet: DGPet, _ clip: DGPetClip, _ size: Size) -> URL { URL(string: "\(base)\(isWide(pet, clip) ? "pets5-2" : "pets5-1")/\(pet.rawValue)/\(clip.rawValue)@\(size.rawValue).webp")! }
    /// 一张不动的，动作图没到时先放它。
    static func still(_ pet: DGPet, _ size: Size) -> URL { URL(string: "\(base)pets5-1/\(pet.rawValue)/still@\(size.rawValue).webp")! }
}

/// 走到第几格了。动作一直循环，由外面到时间换回 idle；减弱动态停在一格上。
struct SRPetClock: Sendable {
    static let fade = 0.14

    func frame(_ clip: DGPetClip, elapsed: Double, reduced: Bool) -> Int {
        let s = SRPetSheet.info(clip)
        if reduced { return min(4, s.frames - 1) }
        guard elapsed.isFinite, elapsed > 0 else { return 0 }
        let i = Int((elapsed * s.fps).truncatingRemainder(dividingBy: Double(s.pingpong ? 2 * s.frames - 2 : s.frames)))
        return i < s.frames ? i : 2 * s.frames - 2 - i
    }

    /// 换动作的叠化：旧的那张和新的这张各画多浓。
    func blend(elapsed: Double) -> (old: Double, new: Double) {
        let b = min(1, max(0, elapsed / Self.fade))
        return b >= 1 ? (0, 1) : (1 - b * b, min(1, b * 1.4))
    }
}
