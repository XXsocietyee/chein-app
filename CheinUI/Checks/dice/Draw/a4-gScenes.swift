// 只给画图用，不进产品。编号和 checks/shots.md 一样；name 是存成 PNG 的名字，seconds 是摆上去以后等几秒再存。
import SwiftUI
@testable import L22StoryRun

struct SRPetScene { var name: String, seconds: Double, view: @MainActor () -> AnyView }

@MainActor enum A4gScenes {
    static let camera = DGCamera(width: 402, height: 874)
    /// 阿蓬的排在前面，另外四只跟在后面。
    static var all: [SRPetScene] { DGPet.allCases.flatMap(scenes) }

    /// 任务书点名先画的在最前面。
    static let hands = ["pet-rub-right", "pet-rub-left", "pet-release-100", "pet-tap-head", "pet-tap-belly-1", "pet-tap-belly-4", "pet-tap-foot", "pet-lift",
                        "pet-toss-1", "pet-toss-2", "pet-toss-3", "pet-toss-4", "pet-toss-5", "pet-toss-6", "pet-toss-7", "pet-toss-8",
                        "pet-press", "pet-rub-up", "pet-tuft", "pet-rub-hold", "pet-release-33", "pet-release-200", "pet-release-still", "pet-tap-belly-2", "pet-tap-belly-3",
                        "pet-swing-right", "pet-swing-left", "pet-land", "pet-crash", "pet-sleep", "pet-wake", "pet-wander", "pet-say"]

    static func scenes(_ pet: DGPet) -> [SRPetScene] {
        var out: [SRPetScene] = DGLook.allCases.map { touch("pet-stand", pet, $0) }
        out += hands.map { touch($0, pet) }
        out.append(touch("pet-light", pet, .stardust)); out.append(touch("pet-light", pet, .paper))
        for id in ["pet-mode", "pet-arrive", "pet-talk", "pet-ready", "pet-playing", "pet-back"] { out += DGLook.allCases.map { mode(id, pet, $0) } }
        return out
    }

    /// 手势已经在摆上去以前走完了，画面是停住的；等一秒只为地上的纹理铺好。
    static func touch(_ id: String, _ pet: DGPet, _ look: DGLook = .paper) -> SRPetScene {
        SRPetScene(name: "\(id)-\(look.rawValue)-\(pet.rawValue)", seconds: 1) {
            let tone = SRGroundTone.make(look: look, palette: .standard)
            return AnyView(ZStack(alignment: .topLeading) {
                SRPetDrawGround(tone: tone, camera: camera, light: SRGroundLight(die: nil, pet: StoryRunPetHand.stand(camera).home, air: true))
                SRPetDrawView(pose: SRPetDrawRig.pose(id, pet: pet, tone: tone, camera: camera))
            }.frame(width: camera.width, height: camera.height).ignoresSafeArea())
        }
    }
}

extension A4gScenes {
    /// 宠物模式：真的 SRPetModeView 和按钮，只换宠物和地面这两层。
    static func mode(_ id: String, _ pet: DGPet, _ look: DGLook) -> SRPetScene {
        SRPetScene(name: "\(id)-\(look.rawValue)-\(pet.rawValue)", seconds: SRPetDrawMode.settle(id)) { AnyView(SRPetDrawMode(id: id, pet: pet, look: look)) }
    }
}

private struct SRPetDrawMode: View {
    let id: String
    @StateObject private var stage: SRPetModeStage
    init(id: String, pet: DGPet, look: DGLook) {
        self.id = id
        _stage = StateObject(wrappedValue: SRPetModeStage(stop: StoryRunPetHand.stop(Self.steps[id] == nil ? id : "pet-arrive"), pet: pet, tone: .make(look: look, palette: .standard)))
    }
    /// 到站以后往下走几步，每一步隔几秒：收下零件、装上去开玩、不玩了回来。
    static let steps: [String: [SRPetModeEvent]] = ["pet-ready": [.tapPet], "pet-playing": [.tapPet, .pick], "pet-back": [.tapPet, .pick, .leave]]
    static func settle(_ id: String) -> Double { steps[id].map { 3.8 + 2.4 * Double($0.count) } ?? StoryRunPetHand.settle(id) }
    var body: some View {
        ZStack {
            stage.colors.ground.color.ignoresSafeArea()
            if let scene = stage.scene {
                SRPetModeView(stage: stage, scene: scene) { SRPetDrawFloor(stage: stage, scene: scene) } pet: { SRPetDrawLive(scene: scene) }
            }
        }
        .task {
            stage.send(.open)
            if let steps = Self.steps[id] {
                try? await Task.sleep(for: .seconds(3.8))
                for step in steps { stage.send(step); try? await Task.sleep(for: .seconds(2.4)) }
                return
            }
            guard id == "pet-talk" else { return }
            try? await Task.sleep(for: .seconds(StoryRunPetHand.settle(id) - 0.6)); stage.scene?.hands.pokeForVoice()
        }
    }
}
private struct SRPetDrawFloor: View {
    let stage: SRPetModeStage, scene: SRPetModeScene
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / 15)) { _ in
            SRPetDrawGround(tone: stage.tone, camera: scene.camera, light: scene.world.light, scroll: scene.world.scroll.offset)
        }
    }
}
/// 真的控制器在动，这里照着它现在的样子画。SRPetView 藏在下面不露出来：控制器靠它那一层的节拍才会往前走。
private struct SRPetDrawLive: View {
    /// 第几格是播放器自己记着的，外面看不到，照同一只钟从换动作那一刻数起。
    @MainActor private final class Reel {
        var clip = DGPetClip.idle, since = Date.now
        func seconds(_ now: DGPetClip, _ at: Date) -> Double { if now != clip { clip = now; since = at }; return max(0, at.timeIntervalSince(since)) }
    }
    let scene: SRPetModeScene
    @State private var reel = Reel()
    var body: some View {
        let c = scene.pet
        ZStack(alignment: .topLeading) {
            SRPetView(controller: c, top: 112).opacity(0)
            TimelineView(.periodic(from: .now, by: 1.0 / 15)) { time in
                let clip = c.player.clip, seconds = reel.seconds(clip, time.date)
                let frame = scene.holdsPart && clip == .cheer || c.body.isHeld ? 5 : SRPetClock().frame(clip, elapsed: seconds, reduced: c.reduced)
                SRPetDrawView(pose: SRPetDrawPose(pet: c.pet, camera: c.camera, place: c.place, body: c.body, isFlipped: c.walk.isWalking && c.walk.isFlipped,
                                                  layers: [.init(clip: clip, frame: frame, alpha: 1)], puffs: c.puffs, line: c.bubble?.text), top: 112)
            }
        }
    }
}

/// 地面替身：正式代码里「没有 Metal 时」那一种画法，纹理数据是同一份。
struct SRPetDrawGround: View {
    let tone: SRGroundTone, camera: DGCamera, light: SRGroundLight
    var scroll = 0.0
    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [SRGroundRGB(hex: tone.sky).color, SRGroundRGB(hex: tone.ground).color], startPoint: .top, endPoint: .center)
            SRGroundPlain(tone: tone, seed: 20, camera: camera, scroll: scroll, light: light)
        }.frame(width: camera.width, height: camera.height)
    }
}
