#if DEBUG
import Foundation

/// 宠物每一格的手势，和网页那边用的是同一张表：一步一帧，一帧 1/60 秒；这一格的步子走完就是要截的那一刻。
/// 画廊拿它喂真的触摸，画图用的替身（Checks/dice/Draw）也拿它，两边不会各走各的。
enum StoryRunPetHand {
    enum Move: Equatable {
        /// 按下：离中间多远、离脚多高，都按它自己的身高算，往上是正。
        case down(u: Double, v: Double)
        /// 手指挪几点，屏幕方向，往下是正；它在屏幕上 182 点高时的数，个子变了按比例乘。
        case by(Double, Double)
        case rest, up
        /// 不是手势：开口说一句、起步溜达、四十秒没人碰。
        case say, stroll, doze
    }
    static let frame = 1.0 / 60, tall = 182.0

    /// 从站着开始走这么多步；不归这张表的格子是 nil。
    static func moves(_ id: String) -> [Move]? {
        switch id {
        case "pet-stand": []
        case "pet-press": Array(rub.prefix(9))
        case "pet-rub-right": Array(rub.prefix(15))
        case "pet-rub-up": Array(rub.prefix(20))
        case "pet-rub-left": Array(rub.prefix(36))
        case "pet-tuft": Array(rub.prefix(44))
        case "pet-rub-hold": Array(rub.prefix(57))
        case "pet-release-33": rub + after(2)
        case "pet-release-100": rub + after(6)
        case "pet-release-200": rub + after(12)
        case "pet-release-still": rub + after(82)
        case "pet-tap-head": press(0.02, 0.85, 3) + after(6)
        case "pet-tap-belly-1": belly(1) + after(6)
        case "pet-tap-belly-2": belly(2) + after(6)
        case "pet-tap-belly-3": belly(3) + after(6)
        case "pet-tap-belly-4": belly(4) + after(6)
        case "pet-tap-foot": press(0.05, 0.08, 3) + after(12)
        case "pet-light": press(0.05, 0.08, 3) + after(42)
        case "pet-lift": Array(lift.prefix(38))
        case "pet-swing-right": Array(lift.prefix(56))   // 手停住以后脚才甩到头
        case "pet-swing-left": Array(lift.prefix(76))
        case "pet-land": lift + after(40)
        case "pet-toss-1": toss + after(4)
        case "pet-toss-2": toss + after(15)
        case "pet-toss-3": toss + after(30)
        case "pet-toss-4": toss + after(48)
        case "pet-toss-5": toss + after(60)
        case "pet-toss-6": toss + after(96)
        case "pet-toss-7": toss + after(144)
        case "pet-toss-8": toss + after(204)
        case "pet-crash": crash + after(48)
        case "pet-sleep": [.doze] + many(.rest, 90)
        case "pet-wake": join([[.doze], many(.rest, 90), press(0.1, 0.45, 12)])
        case "pet-wander": [.stroll] + many(.rest, 23)
        case "pet-say": [.say] + many(.rest, 23)
        default: nil
        }
    }
    /// 那一步在第几秒。
    static func seconds(_ id: String) -> Double { Double(moves(id)?.count ?? 0) * frame }
    /// 说话那一格：每只说自己的。
    static func line(_ pet: DGPet) -> String { SRPetWords.line("快到了，我的角在发痒。", pet: pet) }

    /// 站在哪、多大：脚在场地底边，阿蓬从头到脚 182 点，屏幕高了跟着大。
    static func stand(_ camera: DGCamera) -> (home: DGGround, tall: Double) {
        let far = camera.distance(atScreenY: camera.line(0.99))
        return (DGGround(distance: far, x: 0), tall * camera.height / 844 / camera.scale(at: far))
    }
    /// 按在它身上哪儿。矮的按矮的算，五只点到的是同一处。
    static func point(u: Double, v: Double, foot: (x: Double, y: Double), height: Double, shape: SRPetShape) -> (x: Double, y: Double) {
        (foot.x + u * height, foot.y - v * height * shape.tall / SRPetShape.of(.peng).tall)
    }

    private static let rub: [Move] = join([press(0.02, 0.4, 9), many(.by(8, 0), 6), many(.by(3, -6), 5), many(.by(-7, 2), 16), many(.by(7, 0), 8), many(.by(-7, 0), 8), many(.rest, 5), many(.by(6, 0), 10)])
    private static let lift: [Move] = join([press(0, 0.6, 24), many(.by(0, -9), 14), many(.by(12, 0), 9), many(.rest, 9), many(.by(-12, 0), 9), many(.rest, 60)])
    private static let toss: [Move] = join([press(0, 0.6, 24), many(.by(3, -14), 8)])
    /// 拎得比人还高再松手，直直掉下来。网页那张表里没有这一格，步子是这边定的。
    private static let crash: [Move] = join([press(0, 0.6, 24), many(.by(0, -9), 40), many(.rest, 9)])

    private static func join(_ parts: [[Move]]) -> [Move] { parts.flatMap { $0 } }
    private static func many(_ move: Move, _ n: Int) -> [Move] { Array(repeating: move, count: n) }
    private static func press(_ u: Double, _ v: Double, _ frames: Int) -> [Move] { [.down(u: u, v: v)] + many(.rest, frames - 1) }
    /// 松手，再过这么多帧。
    private static func after(_ frames: Int) -> [Move] { [.up] + many(.rest, frames - 1) }
    /// 肚子连着点，每次隔 36 帧。
    private static func belly(_ times: Int) -> [Move] {
        var out: [Move] = []
        for i in 0..<times { out += press(0.1, 0.45, 3); if i < times - 1 { out += after(36) } }
        return out
    }
}
#endif

#if DEBUG && canImport(UIKit)
import SRCore
import SwiftUI
import UIKit

extension StoryRunGallery {
    static func pets(_ shot: StoryRunShot, _ p: PartContext) -> AnyView? {
        if let moves = StoryRunPetHand.moves(shot.id) { return AnyView(StoryRunPetTouch(moves: moves, context: p)) }
        switch shot.id {
        case "pet-corner", "pet-corner-say", "pet-tuck": return AnyView(StoryRunPetCorner(id: shot.id, context: p))
        case "pet-mode", "pet-talk", "pet-arrive": return AnyView(StoryRunPetMode(id: shot.id, context: p))
        default: return StoryRunPetGame.of(shot.id).map { AnyView(StoryRunPetPlay(game: $0, context: p)) }
        }
    }
}

private extension PartContext {
    var dgPet: DGPet { DGPet(rawValue: pet.rawValue)! }
    var tone: SRGroundTone { .make(look: DGLook(rawValue: look.rawValue)!, palette: DGPalette(rawValue: palette.rawValue)!) }
}

/// 停在那一刻：把屏幕照下来盖在上面，底下照旧走它的，正式的界面一行都不用改。
@MainActor private final class StoryRunFreeze: ObservableObject {
    @Published private(set) var picture: UIImage?
    fileprivate weak var probe: UIView?
    func take() {
        guard picture == nil, let window = probe?.window else { return }
        picture = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: false) }
    }
}
private struct StoryRunPetProbe: UIViewRepresentable {
    let freeze: StoryRunFreeze
    func makeUIView(context: Context) -> UIView { let v = UIView(); v.isUserInteractionEnabled = false; freeze.probe = v; return v }
    func updateUIView(_ view: UIView, context: Context) { freeze.probe = view }
}
private struct StoryRunFrozen: ViewModifier {
    @ObservedObject var freeze: StoryRunFreeze
    func body(content: Content) -> some View {
        content.background { StoryRunPetProbe(freeze: freeze) }
            .overlay {
                // 有了这一张就可以截了。
                if let picture = freeze.picture { Image(uiImage: picture).resizable().ignoresSafeArea().accessibilityIdentifier("storyrun.held") }
            }
    }
}

/// 图先下到手机里再开始，不然换动作那一下还是旧的。
@MainActor private func storyRunFetch(_ pet: DGPet, _ clips: [DGPetClip] = DGPetClip.allCases) async {
    await withTaskGroup(of: Void.self) { group in
        for clip in clips { group.addTask { await SRPetLoader.warm(SRPetSource.url(pet, clip, .stage)) } }
    }
}

/// 一只站着，按那张表喂同样的手势，走完就停。
private struct StoryRunPetTouch: View {
    let moves: [StoryRunPetHand.Move], context: PartContext
    @State private var stage: SRPetTouchStage?
    @StateObject private var freeze = StoryRunFreeze()

    var body: some View {
        let tone = context.tone
        GeometryReader { box in
            let camera = DGCamera(width: box.size.width, height: box.size.height)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [SRGroundRGB(hex: tone.sky).color, SRGroundRGB(hex: tone.ground).color], startPoint: .top, endPoint: .center)
                SRGroundView(tone: tone, camera: camera, scroll: SRGroundScroll(), light: SRGroundLight(die: nil, pet: StoryRunPetHand.stand(camera).home, air: true))
                if let stage { SRPetView(controller: stage.controller); SRPetTouchView(stage: stage) }
            }
            .task { await play(camera, tone) }
        }
        .ignoresSafeArea()
        .modifier(StoryRunFrozen(freeze: freeze))
        .onDisappear { stage?.close() }
    }

    private func play(_ camera: DGCamera, _ tone: SRGroundTone) async {
        guard stage == nil, camera.width > 0 else { return }
        await storyRunFetch(context.dgPet)
        guard !Task.isCancelled else { return }
        let at = StoryRunPetHand.stand(camera), body = SRPetController(pet: context.dgPet, camera: camera, spot: at.home)
        body.tall = at.tall; body.wet = tone.wet; body.dust = SRGroundRGB(hex: tone.ground).mixed(.white, 0.4).hex
        let s = SRPetTouchStage(controller: body, home: at.home, look: tone.look)
        s.roams = false   // 开始以前别自己走开
        stage = s
        guard !moves.isEmpty else { return }
        try? await Task.sleep(for: .seconds(1))
        if moves.first == .doze {
            // 真等满四十秒；这四十秒里不让它溜达，到点才放开，一放开就睡。
            try? await Task.sleep(for: .seconds(SRPetRoam.sleepAfter))
        }
        s.roams = moves.contains(.doze) || moves.contains(.up)
        await follow(s)
        guard !Task.isCancelled else { return }
        freeze.take()
    }

    /// 按表一帧一步。晚了就连着补，不越拖越长。
    private func follow(_ s: SRPetTouchStage) async {
        let clock = ContinuousClock(), start = clock.now, c = s.controller
        var finger = CGPoint.zero
        for (i, move) in moves.enumerated() {
            let height = c.tall * c.camera.scale(at: c.spot.distance), k = height / StoryRunPetHand.tall
            switch move {
            case .down(let u, let v):
                // 脚现在在屏幕哪里：星尘里它浮着，连着点的时候它正在半空，都从控制器问。
                let at = c.camera.project(c.spot), low = c.locate(x: at.x, y: at.y).v * height
                let p = StoryRunPetHand.point(u: u, v: v, foot: (at.x, at.y + low), height: height, shape: c.shape)
                finger = CGPoint(x: p.x, y: p.y); s.down(finger)
            case .by(let dx, let dy): finger.x += dx * k; finger.y += dy * k; s.move(finger)
            case .up: s.up(finger)
            case .say: s.speak(StoryRunPetHand.line(c.pet))
            case .stroll: c.walk(to: DGGround(distance: s.home.distance + 6, x: s.home.x + 1.5), speed: 24)
            case .rest, .doze: break
            }
            try? await clock.sleep(until: start + .seconds(Double(i + 1) * StoryRunPetHand.frame))
            if Task.isCancelled { return }
        }
    }
}

/// 路上那一段用的样子。东西只用《最后一件失物》那几件，不写站名。
extension StoryRunPetHand {
    static func stop(_ id: String) -> SRPetModeStop {
        id == "pet-arrive"
            ? SRPetModeStop(number: 1, leg: SRPetModeLeg(hasGame: true, object: "radio", part: "knob", game: "turn", metersLeft: 10, metersTotal: 300), carry: .note)
            : SRPetModeStop(number: 1, leg: SRPetModeLeg(hasGame: true, object: "radio", part: "knob", game: "turn", metersLeft: 250, metersTotal: 300), carry: .note)
    }
    /// 进去以后等几秒停：宠物模式里它走到跟前、打着招呼；到站是它已经把缺的那块刨出来、举在头上。
    static func settle(_ id: String) -> Double { id == "pet-arrive" ? 3.6 : id == "pet-talk" ? 4 : 1.6 }
}

/// 故事页右下角那只。底下垫几行字，只为看它挡不挡正文。
private struct StoryRunPetCorner: View {
    let id: String, context: PartContext
    @State private var stage: SRPetModeStage?

    var body: some View {
        let skin = context.skin
        ZStack {
            Text(String(repeating: "架子上的东西都挂着签。只有最里头那一件，没有。\n\n", count: 6)).font(.title3).foregroundStyle(Color(skin.ink)).padding(28)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            if let stage { SRPetModeHost(stage: stage, walksIn: id == "pet-corner") }
        }
        .background { SkinBackdrop(skin: skin, reducedMotion: context.reducedMotion) }
        .task { await play() }
        .onDisappear { stage?.shutdown() }
    }
    private func play() async {
        guard stage == nil else { return }
        await storyRunFetch(context.dgPet, [.idle, .walk, .poke, .sniff, .talk, .sleep])
        guard !Task.isCancelled else { return }
        let s = SRPetModeStage(stop: StoryRunPetHand.stop(id), pet: context.dgPet, tone: context.tone)
        stage = s
        try? await Task.sleep(for: .seconds(1))
        switch id {
        case "pet-tuck": s.send(.stow)
        case "pet-corner-say":
            // 一句留 2.8 秒，没收走之前接着说同一句，什么时候截都在。
            while !Task.isCancelled { s.corner.say(context.run.say.mid); try? await Task.sleep(for: .seconds(2)) }
        default: break
        }
    }
}

/// 点进去是宠物的那一面。
private struct StoryRunPetMode: View {
    let id: String, context: PartContext
    @State private var stage: SRPetModeStage?
    @StateObject private var freeze = StoryRunFreeze()

    var body: some View {
        ZStack {
            Color(context.skin.ground).ignoresSafeArea()
            if let stage { SRPetModeHost(stage: stage) }
        }
        .modifier(StoryRunFrozen(freeze: freeze))
        .task { await play() }
        .onDisappear { stage?.shutdown() }
    }
    private func play() async {
        guard stage == nil else { return }
        await storyRunFetch(context.dgPet)
        guard !Task.isCancelled else { return }
        let s = SRPetModeStage(stop: StoryRunPetHand.stop(id), pet: context.dgPet, tone: context.tone)
        stage = s
        s.send(.open)
        let all = StoryRunPetHand.settle(id)
        if id == "pet-talk" {
            // 打字聊天按业主的意思没有做，它只说写好的话：等招呼打完，戳它一下。
            try? await Task.sleep(for: .seconds(all - 0.6)); s.scene?.hands.pokeForVoice()
            try? await Task.sleep(for: .seconds(0.6))
        } else { try? await Task.sleep(for: .seconds(all)) }
        guard !Task.isCancelled else { return }
        freeze.take()
    }
}

/// 十三种小游戏，每种一件东西、缺的一块。
private struct StoryRunPetGame {
    var game: String?, object: String, part: String?, carry = SRPetModePaper.note, person: SRPetPlayPerson? = nil

    static func of(_ id: String) -> StoryRunPetGame? {
        switch id {
        case "pet-game-turn": StoryRunPetGame(game: "turn", object: "gramo", part: "crank")
        case "pet-game-code": StoryRunPetGame(game: "code", object: "telegraph", part: nil)
        case "pet-game-strike": StoryRunPetGame(game: "strike", object: "clock", part: "hand")
        case "pet-game-toss": StoryRunPetGame(game: "toss", object: "mailbox", part: "stamp", carry: .letter)
        case "pet-game-hop": StoryRunPetGame(game: "hop", object: "crate", part: "rope")
        case "pet-game-catch": StoryRunPetGame(game: "catch", object: "frame", part: nil, carry: .stamp)
        case "pet-game-hide": StoryRunPetGame(game: "hide", object: "portico", part: "wing")
        case "pet-game-pose": StoryRunPetGame(game: "pose", object: "camera", part: "film")
        case "pet-game-fit": StoryRunPetGame(game: "fit", object: "frame", part: "lens")
        case "pet-game-light": StoryRunPetGame(game: "light", object: "robot", part: "windkey")
        case "pet-game-watch": StoryRunPetGame(game: "watch", object: "meter", part: "bulb")
        case "pet-game-dice": StoryRunPetGame(game: "dice", object: "doll", part: "coin")
        case "pet-game-ask": StoryRunPetGame(game: nil, object: "doll", part: nil, person: doll)
        default: nil
        }
    }
    private static let doll = SRPetPlayPerson(name: "套娃", way: .ask, facts: [
        SRPetPlayFact(id: "a", ask: "你在这儿多久了？", say: "比这排架子还久。"),
        SRPetPlayFact(id: "b", ask: "谁把它放在最里头的？", say: "走得很慢的一个人。"),
    ], things: [SRPetPlayThingShown(id: "scarf", name: "一条旧围巾", part: nil)])
}

private struct StoryRunPetPlay: View {
    let game: StoryRunPetGame, context: PartContext
    @State private var stage: SRPetPlayStage?
    @StateObject private var freeze = StoryRunFreeze()

    var body: some View {
        ZStack {
            Color(context.skin.ground).ignoresSafeArea()
            if let stage { SRPetPlayView(stage: stage) }
        }
        .modifier(StoryRunFrozen(freeze: freeze))
        .task { await play() }
        .onDisappear { stage?.close() }
    }
    private func play() async {
        guard stage == nil else { return }
        await storyRunFetch(context.dgPet)
        guard !Task.isCancelled else { return }
        let stop = SRPetModeStop(number: 3, leg: SRPetModeLeg(hasGame: true, object: game.object, part: game.part, game: game.game), carry: game.carry, count: 7)
        let s = SRPetPlayStage(stop: stop, pet: context.dgPet, tone: context.tone, palette: DGPalette(rawValue: context.palette.rawValue)!, person: game.person, seed: 7)
        stage = s
        // 「对」的影子是开局那一刻剪下来的，图还没解好就是空的，所以等图好了重开一局。
        if game.game == "fit" { try? await Task.sleep(for: .seconds(1)); s.again() }
        // 开局先自己示范 2.4 秒，停在示范当中。
        try? await Task.sleep(for: .seconds(1.6))
        guard !Task.isCancelled else { return }
        freeze.take()
    }
}
#elseif DEBUG
import SRCore
import SwiftUI

extension StoryRunGallery {
    static func pets(_ shot: StoryRunShot, _ p: PartContext) -> AnyView? { nil }
}
#endif
