import Foundation

/// 湿地上的倒影：把宠物横着切成细条，每一条按水波左右挪一点，越远越淡。
/// 网页是在着色器里一个点一个点地挪；一条不到两个点宽，相邻两条差不到一个点，看不出是条。
struct SRPetReflection: Equatable, Sendable {
    struct Strip: Equatable, Sendable {
        /// 从脚往头顶数，占一格图高的哪一段。
        var low: Double, high: Double
        /// 往右挪多少，按一格图的宽算。
        var shift: Double
        var alpha: Double
        /// 糊几层（贴图缩小的层数），越远越糊。
        var blur: Double
    }
    /// 和本人一样高，不压扁。
    static let count = 96

    /// still：减弱动态时水面不动，但倒影还在。
    static func strips(time: Double, wet: Double, still: Bool = false) -> [Strip] {
        guard wet > 0.3 else { return [] }   // 只是有点潮的地照不出来
        let top = 1 - SRPetPlace.foot, t = still ? 0 : time
        return (0..<count).map { i in
            let low = top * Double(i) / Double(count), high = top * Double(i + 1) / Double(count)
            let h = (low + high) / 2 + SRPetPlace.foot
            return Strip(low: low, high: high, shift: sin(h * 46 + t * 1.7) * 0.012 * h, alpha: 0.34 * min(1, wet) * pow(1 - h, 1.5), blur: h * 2)
        }
    }
}
