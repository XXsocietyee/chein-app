import Foundation

/// 底下那一屏（真的掷骰屏）这一刻的镜头。停下来时必须是默认值。
/// light 是宠物和骰子多亮，seen 是显出来几成；地和天不跟着缩，用 ground 换镜头，soil、sky 是它们显出来几成。
/// eye：镜头这一刻有多高。给了，骰子就按自己的远近长大，不跟着整屏一起放大；不给就只是整屏缩放。
struct SREntrancePose: Equatable {
    var scale = 1.0, x = 0.0, y = 0.0, turn = 0.0, light = 1.0, blur = 0.0, seen = 1.0, soil = 1.0, sky = 1.0, eye: Double?
    /// 灯照在宠物和骰子上是什么颜色，乘在 light 上。
    var tint = SIMD3(1.0, 1.0, 1.0)

    /// 整屏已经照宠物的远近缩过了。骰子离镜头近，长得更快：换成这个镜头去画，落在屏幕上正好是真的往前走。
    func camera(_ usual: DGCamera) -> DGCamera {
        guard let eye, scale > 0.001 else { return usual }
        var seen = usual
        let home = SRDuelLayout.home(usual).distance
        seen.push = usual.push - home * (1 / scale - 1); seen.zoom = 1 / scale
        seen.lift = eye - DGCamera.eye; seen.rise = seen.lift * usual.focal / home
        return seen
    }

    /// 地不缩放，镜头真的退到后面去：宠物的脚在屏幕上落在哪一点，两边都一样。
    func ground(_ usual: DGCamera) -> DGCamera {
        guard let eye, scale > 0.001 else { return usual }
        var seen = usual
        let home = SRDuelLayout.home(usual), stand = usual.project(home), far = home.distance / scale
        seen.push = usual.push - (far - home.distance); seen.lift = eye - DGCamera.eye
        seen.pan = usual.pan - x * far / usual.focal
        seen.rise = usual.horizon - (usual.height / 2 + y + scale * (stand.y - usual.height / 2) - eye * usual.focal / far)
        return seen
    }
}
