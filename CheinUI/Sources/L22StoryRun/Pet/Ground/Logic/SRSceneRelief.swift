import Foundation

/// 场景图缩小的一份底细：哪里亮、哪里湿、哪里是缝。赢的那一下照着它，把底下真的那块地照亮。
/// 图本身由底下那几层贴，这里不再画一遍，所以小就够了。
enum SRSceneRelief {
    /// 原图的四分之一。
    static let width = 350, height = 775
    /// 比周围暗到几成算缝里最深的地方；差不到这么多的不算。
    static let deep = 0.42, slight = 0.16

    /// 缝：比自己周围一圈暗的地方。light 从上到下、从左到右，0…255；出来的也是 0…255，越大越是缝。
    /// 越往下离人越近、石头越大，看的那一圈也越大。
    static func seams(_ light: [UInt8], width w: Int, height h: Int) -> [UInt8] {
        guard w > 0, h > 0, light.count == w * h else { return [] }
        // 先把左上角到每一点加起来，要哪一块的平均都只算四下。
        let wide = w + 1
        var sum = [Int](repeating: 0, count: wide * (h + 1)), out = [UInt8](repeating: 0, count: w * h)
        for y in 0..<h {
            var row = 0
            for x in 0..<w {
                let i = (y + 1) * wide + x + 1
                row += Int(light[y * w + x])
                sum[i] = sum[i - wide] + row
            }
        }
        for y in 0..<h {
            let r = reach(row: y, of: h), top = max(0, y - r), bottom = min(h, y + r + 1)
            for x in 0..<w {
                let left = max(0, x - r), right = min(w, x + r + 1), i = y * w + x
                let all = sum[bottom * wide + right] - sum[top * wide + right] - sum[bottom * wide + left] + sum[top * wide + left]
                let around = max(6, Double(all) / Double((bottom - top) * (right - left)))
                let u = min(1, max(0, ((around - Double(light[i])) / around - slight) / (deep - slight)))
                out[i] = UInt8(255 * u * u * (3 - 2 * u))
            }
        }
        return out
    }
    static func reach(row y: Int, of h: Int) -> Int { 3 + 7 * y / max(1, h) }
}
