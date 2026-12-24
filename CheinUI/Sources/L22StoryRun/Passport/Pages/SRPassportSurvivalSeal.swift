import CoreGraphics
import Foundation

private typealias Kit = SRPassportSurvivalKit

/// 盖章用的铁章：刷过漆又磕掉的铁座，四颗螺栓，一根螺杆，胶皮握柄上缠了一圈颜色。网页 seal.js 的 TOOL.survival。
enum SRPassportSurvivalSeal: SRPassportCarving {
    private typealias V = SIMD3<Float>
    static let base = 4
    static let boxes = [CGRect(x: -84, y: -86, width: 168, height: 170), CGRect(x: -20, y: -56, width: 40, height: 64), CGRect(x: -34, y: -78, width: 68, height: 92)]

    private static func nut(_ x: Float, _ y: Float, _ size: Float, _ z: Float) -> Float { max(max(abs(x) * 0.866 + abs(y) * 0.5, abs(y)) - size, z) }

    /// 印面、铁座、螺栓、垫圈和螺母、螺杆、握柄，各离这一点多远。
    static func parts(_ p: V) -> SIMD8<Float> {
        let bolt = nut(abs(p.x) - 40.3, abs(p.y) - 40.3, 5, abs(p.z - 14) - 3), washer = min(disc(p, 31, 12, 16), disc(p, 20, 16, 22))
        return SIMD8(disc(p, 68.5, 0, 5, 1), disc(p, 71, 4, 13, 1.3), bolt, min(washer, nut(p.x, p.y, 15, abs(p.z - 23) - 4.5)), disc(p, 7.5, 26, 60), disc(p, 26 - Kit.bump(p.z - 74, 8), 54, 102.5, 7), 1e9, 1e9)
    }

    static func look(_ part: Int, _ p: V, _ n: V) -> SRPassportCarvedLook {
        let rough = cloud(p.x * 0.09 + 3, p.y * 0.09 + p.z * 0.1), rust = Kit.dim(V(122, 66, 34), 0.7 + 0.6 * noise(p.x * 0.9, p.y * 0.9)), iron = steel(149, p, 26), reach = (p.x * p.x + p.y * p.y).squareRoot()
        switch part {
        case 0: return SRPassportCarvedLook(color: V(88, 14.5, 11.5), gloss: 0.4, sharp: 20)
        case 1:
            // 漆：越靠边磕得越厉害，掉漆的一圈先生锈，里头露出钢。
            let edge = Kit.step(0, 9, 70 - reach), worn = cloud(p.x * 0.1, p.y * 0.1 + 20) + (noise(p.x * 0.7, p.y * 0.7) - 0.5) * 0.16 - (0.44 + 0.30 * edge)
            let bare = Kit.step(0, 0.05, worn + (p.z < 11 ? 0.12 : 0)), rim = 1 - Kit.step(0.03, 0.1, abs(worn)), scratched = abs(noise(p.x * 0.05 + p.y * 0.02, p.y * 0.7 - p.x * 0.55) - 0.5) < 0.012
            let b = max(bare, scratched ? 0.7 : 0), paint = Kit.dim(V(91.6, 100.0, 92.4), 0.8 + 0.4 * cloud(p.x * 0.05 + 30, p.y * 0.05))
            let color = Kit.blend(Kit.blend(paint, rust, rim * 0.75), Kit.blend(iron, rust, 0.35 * Kit.step(0.5, 0.7, rough)), b)
            return SRPassportCarvedLook(color: color, metal: b * 0.8, gloss: 0.28, sharp: 26, bump: V((noise(p.x * 0.5, p.y * 0.5) - 0.5) * 0.14, (noise(p.x * 0.5 + 9, p.y * 0.5) - 0.5) * 0.14, 0))
        case 2, 3: return SRPassportCarvedLook(color: Kit.blend(iron, rust, Kit.step(0.48, 0.72, rough) * 0.75), metal: 0.75, gloss: 0.25, sharp: 40)
        case 4: return SRPassportCarvedLook(color: steel(145, p, 20), metal: 0.85, gloss: 0.3, sharp: 50, bump: V(0, sin(p.z * 2.6) * 0.3, sin(p.z * 2.6 + 0.6) * 0.5))
        default:
            let a = atan2(p.y, p.x), side = 1 - Kit.step(0.55, 0.8, n.z)
            if p.z > 64, p.z < 80, side > 0.2 {
                let gap = abs((p.z + a * 1.2).truncatingRemainder(dividingBy: 5.4) - 2.7) < 0.35
                return SRPassportCarvedLook(color: Kit.dim(V(255, 138, 61), (0.6 + 0.5 * cloud(a * 5, p.z * 0.3)) * (gap ? 0.6 : 1)), gloss: 0.3, sharp: 18)
            }
            let dust = Kit.step(0.5, 0.75, cloud(p.x * 0.12, p.y * 0.12 + p.z * 0.1)) * 34, rib = sin(a * 22) * 0.42 * side
            if n.z > 0.8, reach < 13 { return SRPassportCarvedLook(color: V(34 + dust, 34 + dust, 35 + dust), gloss: 0.4, sharp: 14, bump: V(0, 0, reach > 10.5 && reach < 12.5 ? -0.3 : 0)) }
            return SRPassportCarvedLook(color: V(30 + dust, 30 + dust * 0.95, 32 + dust * 0.86), gloss: 0.55, sharp: 16, bump: V(-sin(a) * rib, cos(a) * rib, 0))
        }
    }
}
