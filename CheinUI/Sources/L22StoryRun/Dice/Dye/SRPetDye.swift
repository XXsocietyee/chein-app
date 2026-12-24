import Foundation

/// 骰子的光染到宠物身上，照网页 run.js 的 dye()。两盏灯：你那颗、它那颗。
/// 每一处毛按自己离灯多远、朝不朝灯算，灯走到哪儿亮就跟到哪儿；颜色和多亮直接读那颗骰子照在地上的光，不另外定。
struct SRPetDye: Equatable, Sendable {
    struct Lamp: Equatable, Sendable {
        /// 灯在哪儿，和骰子同一套坐标：x 向右，y 向上，z 朝着人。
        var place = DGVec3(0, 0, 0), color = SIMD3<Double>(1, 1, 1), power = 0.0

        /// gain：你那颗 4.5，它那颗 2.4。size 是那颗缩到几成，收走了就是 0。
        static func make(place: DGVec3, light: (color: SIMD3<Double>, shine: Double), size: Double, gain: Double, pet: DGGround) -> Lamp {
            let c = light.color / max(light.color.x, light.color.y, light.color.z, 0.01)
            let near = min(1, hypot(place.x - pet.x, -place.z - pet.distance) / 13), isRed = c.x > 0.9 && c.y < 0.4
            let bright = 0.5 + 0.7 * (0.3 * c.x + 0.59 * c.y + 0.11 * c.z)
            return Lamp(place: place, color: c, power: light.shine * gain * (isRed ? 1.7 : 1) * (0.35 + 0.65 * near) / bright * min(1, max(0, size)))
        }
    }
    static let mine = 4.5, his = 2.4

    /// 没被照到的地方暗下去多少：浅的地上只暗一点点。
    static func dark(look: DGLook, ground: String) -> Double {
        let c = SRDieSkin.rgb(ground)
        return look != .cyber && (max(c.x, c.y, c.z) + min(c.x, c.y, c.z)) / 2 > 0.5 ? 0.06 : 0.26
    }

    /// 排成着色器要的样子，位置和 SRWinShader 那张表一致：3 4 5 6 7 8 12 19 20 21 23。
    static func slots(_ a: Lamp, _ b: Lamp, dark: Double, pose: SRWinPetPose, spot: DGGround, camera: DGCamera, pixelsPerPoint: Double) -> [SIMD4<Float>] {
        func f(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> SIMD4<Float> { SIMD4(Float(a), Float(b), Float(c), Float(d)) }
        let foot = camera.project(spot)
        var v = [SIMD4<Float>](repeating: .zero, count: SRWinShader.slots)
        v[3] = f(0, 0, camera.width, camera.height)
        v[4] = f(a.place.x, a.place.y, a.place.z, a.power); v[5] = f(b.place.x, b.place.y, b.place.z, b.power)
        // 宠物那张图一直朝着人，站在边上时跟着转一点
        v[6] = f(spot.x, -spot.distance, atan2(camera.pan - spot.x, max(1, spot.distance - camera.push)), 0)
        v[7] = f(a.color.x, a.color.y, a.color.z, dark); v[8] = f(b.color.x, b.color.y, b.color.z, 0)
        v[12] = f(camera.horizon, pixelsPerPoint, camera.focal, 0)
        v[19] = f(pose.width, pose.height, pose.tall, pose.lift); v[20] = f(pose.scaleX, pose.scaleY, pose.tilt, pose.flipped ? -1 : 1)
        v[21] = f(foot.x, foot.y, foot.scale, 0); v[23] = f(0, 0, 0, SRPetCell.wide.foot)
        return v
    }
}
