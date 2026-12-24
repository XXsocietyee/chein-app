#if canImport(UIKit)
import Combine
import SwiftUI

/// 骰子那颗，除了公用口子以外还要用到的几样。
@MainActor protocol SRDuelDie: DGDieHandle {
    /// 轮到玩家动手：自己晃一下示范。
    var inviting: Bool { get set }
    var onBeat: ((SRDieBeat) -> Void)? { get set }
    func appear(falling: Bool)
    func hide()
    /// 拎着摇得多用力，0…1.1。
    var charge: Double { get }
    /// 换字，指定用几秒。
    func setFace(_ text: String?, duration: Double)
}
extension SRDieController: SRDuelDie {}

/// 晃手机要用到的骰子那两样。假骰子没有也行。
@MainActor protocol SRDuelShakenDie: AnyObject {
    var canBeThrown: Bool { get }
    /// 摇到一半停了：直着落回原处。
    func putDown()
    func nod(_ x: Double)
    func slosh(x: Double, y: Double)
}
extension SRDieController: SRDuelShakenDie {}

/// 能说好几秒走到的宠物。不会的就按差不多的速度走。
@MainActor protocol SRDuelPetWalker: DGPetHandle { func walk(to spot: DGGround, seconds: Double); func slide(to spot: DGGround, quick: Double) }
extension SRPetController: SRDuelPetWalker {}

/// 宠物脚边那颗。
@MainActor protocol SRDuelRival: AnyObject {
    var onScreen: (x: Double, y: Double, radius: Double) { get }
    var spot: DGGround { get }
    /// 半径几个单位；自己多亮，0…1。
    var size: Double { get }
    var shine: Double { get }
    func hop(_ height: Double)
    func setHeat(_ value: Double)
    /// 收走：1 还是原来大小，0 就没了。
    func shrink(_ size: Double)
}
extension SRDieRivalController: SRDuelRival {}

/// 交给输赢那一层的东西。elapsed 是落定以后已经用掉几秒；leaped 是最后那颗加成刚越过门槛。
struct SRDuelVerdictInput: Equatable, Sendable {
    var receipt: DGReceipt, need: Int, kind: DGRollKind, elapsed: Double, leaped: Bool, reduced: Bool
}
/// 输赢那一层的口子：从 play 到它返回，宠物和两颗骰子的光都归它。
@MainActor protocol SRDuelVerdict: AnyObject {
    /// 结果到了，先把输赢说出来；play 随后就到。
    func call(_ input: SRDuelVerdictInput)
    func play(_ input: SRDuelVerdictInput) async
    func hurry()
    /// 开局后面还有两屏：灯收掉，宠物和骰子还回来。
    func leave()
}

extension SRDuelVerdict { func call(_ input: SRDuelVerdictInput) {} }

/// 地面、输赢、宠物、骰子四层要一起用的镜头和光。每一帧会变，单独放，第 5 层不跟着重算。
/// entry：刚进来时镜头还差多少收好，1…0。
struct SRDuelScene: Equatable { var camera: DGCamera, light: SRGroundLight, entry = 0.0 }
@MainActor final class SRDuelSceneModel: ObservableObject {
    @Published var value: SRDuelScene
    init(_ value: SRDuelScene) { self.value = value }
}

/// 底下那一句引导现在的样子。lean 是示范晃到哪，-1 到 1。
@MainActor final class SRDuelGuideModel: ObservableObject {
    struct Shown: Equatable { var text = SRDuelGuide.swipe, hasPhone = false, isOn = false, lean = 0.0 }
    @Published var shown = Shown()
}

/// 正在飞的东西。加成、星、光点、那颗平面小骰子、尾巴、尘。
@MainActor final class SRDuelFlightModel: ObservableObject {
    struct Pose: Equatable { var x = 0.0, y = 0.0, degrees = 0.0, scale = 1.0, opacity = 1.0, isUsed = false }
    struct Loose: Identifiable, Equatable { enum Kind { case star, spark }; var id: Int, kind: Kind, x: Double, y: Double, scale: Double, degrees: Double, size: Double }
    /// 骰子肩上攒着的那个「+N」。
    struct Plus: Equatable { var value: Int, x: Double, y: Double, scale: Double, opacity: Double }
    struct Trail: Equatable { var x: Double, y: Double, born: Double }
    struct Dust: Equatable { var x: Double, y: Double, unit: Double, born: Double, seed: UInt64, count: Int }
    struct Chip: Equatable { var x: Double, y: Double, scale: Double, degrees: Double, state: SRDieMark.State }
    /// 宠物手里晃的那张小纸。
    struct Card: Equatable { var x: Double, y: Double, width: Double, radians: Double, scale: Double }

    @Published var pieces: [Pose]
    @Published var loose: [Loose] = []
    @Published var plus: Plus?
    @Published var chip: Chip?
    @Published var card: Card?
    @Published fileprivate(set) var trails: [Trail] = []
    @Published fileprivate(set) var dust: [Dust] = []
    @Published fileprivate(set) var now = 0.0

    init(count: Int) { pieces = Array(repeating: Pose(), count: count) }

    var isBusy: Bool { !trails.isEmpty || !dust.isEmpty }
    func trail(x: Double, y: Double, at now: Double) { trails.append(Trail(x: x, y: y, born: now)) }
    func puff(_ item: Dust) { dust.append(item) }
    func tick(_ time: Double) {
        guard isBusy else { return }
        now = time
        if let first = trails.first, time - first.born > Self.trailLife { trails.removeAll { time - $0.born > Self.trailLife } }
        if let first = dust.first, time - first.born > Self.dustLife { dust.removeAll { time - $0.born > Self.dustLife } }
    }
    func clear() { loose = []; plus = nil; chip = nil; card = nil; trails = []; dust = [] }
    static let trailLife = 0.3, dustLife = 0.7
}
#endif
