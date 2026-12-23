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

/// 图放在哪。换图用新的前缀，不覆盖旧的；地址只在这里写一次。
enum SRPetSource {
    /// stage 一格 360 × 381，small 一格 240 × 254。
    enum Size: String, Sendable { case stage, small }
    static let base = "https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261223/pets5-1/"

    static func url(_ pet: DGPet, _ clip: DGPetClip, _ size: Size) -> URL { URL(string: "\(base)\(pet.rawValue)/\(clip.rawValue)@\(size.rawValue).webp")! }
    /// 一张不动的，动作图没到时先放它。
    static func still(_ pet: DGPet, _ size: Size) -> URL { URL(string: "\(base)\(pet.rawValue)/still@\(size.rawValue).webp")! }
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
