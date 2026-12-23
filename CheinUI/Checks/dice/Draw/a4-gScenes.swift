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
        DGLook.allCases.map { touch("pet-stand", pet, $0) } + hands.map { touch($0, pet) } + [touch("pet-light", pet, .stardust), touch("pet-light", pet, .paper)]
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
