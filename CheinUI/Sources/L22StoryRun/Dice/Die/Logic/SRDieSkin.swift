import Foundation

/// 一套主题、一种配色的骰子：颜色从网页 skin.js 的表来，xmas 不要。
struct SRDieSkin: Equatable, Sendable {
    /// 眼睛看到的骰子底色和没亮的数字色；对比度就按这两个算。底色是料在平常光下的样子，和着色器同一组数。
    var body: String, ink: String, edge: String
    /// 亮着的数字和棱、过了、没过、掷出 20。
    var glow: String, passed: String, failed: String, critical: String
    /// 一到五颗幸运：前四颗是铜，一颗比一颗暖；第五颗才是金。
    var luck: [String]
    /// 满五颗的金、翻盘那一刻的光。
    var gold: String, luckGlow: String
    /// 配色表里的底色和压暗多少，着色器拿它给料染色。
    var base: String, dim: Double
    /// 地上的影子和漏在地上的光。
    var shade: String, shadeStrength: Double, floorLift: Double
    /// 哪种料：0 抛光的黑曜石，1 压实的厚纸，2 锻过的旧铁，3 磨过的深色石头。四种都不透。
    var kind: Int
    /// 棱上背光那一点留不留粉：只有城市、配色的字是粉的才留。
    var trim: Double

    /// 四种料自己的颜色，和 SRDieShader 里的 M 是同一组数。
    static let stones: [SIMD3<Double>] = [SIMD3(0.030, 0.032, 0.038), SIMD3(0.360, 0.324, 0.268), SIMD3(0.128, 0.134, 0.144), SIMD3(0.092, 0.102, 0.122)]
    /// 平常光下一面有多亮；着色器里受光、背光各在它两边。
    static let daylight = 1.0
    /// 料染上配色以后是什么颜色。配色给的是深字，就用那个浅底，字才看得清。
    static func stone(kind: Int, base: String, ink: String, dim: Double) -> String {
        func grey(_ c: SIMD3<Double>) -> Double { 0.3 * c.x + 0.59 * c.y + 0.11 * c.z }
        let b = rgb(base), light = grey(b), pale = SRDieMath.ease((grey(rgb(ink)) - 0.2) / 0.25)
        let tint: SIMD3<Double> = (b - light) * 0.42, deep: SIMD3<Double> = stones[kind] + tint, shallow: SIMD3<Double> = b * (dim * 0.95 * 0.98)
        let safe = deep.clamped(lowerBound: SIMD3(repeating: 0.012), upperBound: SIMD3(repeating: 1)), blend: SIMD3<Double> = shallow + (safe - shallow) * pale
        return hex(blend * daylight)
    }
    /// 亮着的数字背后那一面：压暗，字才显得亮。
    var litBody: String {
        let b = Self.rgb(base), light = 0.3 * b.x + 0.59 * b.y + 0.11 * b.z
        return Self.mix("#000000", body, 0.42 + (0.13 - 0.42) * light)
    }
    static func hex(_ c: SIMD3<Double>) -> String {
        "#" + (0..<3).map { i in
            let v = Int((c[i] * 255).rounded()), s = String(min(255, max(0, v)), radix: 16)
            return s.count < 2 ? "0" + s : s
        }.joined()
    }

    static func make(look: DGLook, palette: DGPalette) -> SRDieSkin {
        let c = table(look, palette), k: Int, glow: String, pass: String, fail: String, luck: [String], halo: String
        switch look {
        case .stardust:
            (k, glow, pass, fail, halo) = (0, "#cfe0ff", "#3dff86", "#ff4a3d", "#ffd766")
            luck = ["#b98a7c", "#d28d6c", "#ea9358", "#ff9c4a", "#ffd257"]
        case .paper:
            (k, glow, pass, fail, halo) = (1, "#ffb45c", "#6fe07a", "#ff5238", "#ffc64a")
            luck = ["#b0826a", "#c9835a", "#e0854a", "#f58c42", "#f0bd4a"]
        case .survival:
            (k, glow, pass, fail, halo) = (2, "#ff7a2a", "#4dff8a", "#ff3a22", "#ffb325")
            luck = ["#b27f6c", "#cf7f58", "#ea8044", "#ff8636", "#ffbe32"]
        case .cyber:
            (k, glow, pass, fail, halo) = (3, "#7fe6ff", "#35ff9a", "#ff3b52", "#ffcb2e")
            luck = ["#b88492", "#d8867e", "#f28a66", "#ff9552", "#ffc926"]
        }
        let light = luminance(c.base), pale = light > 0.5, white = pale && luminance(c.ink) > 0.6
        var ink = c.ink
        // 没亮的时候，数字对那一面至少 3:1。
        let down = pale || light > 0.25 && luminance(ink) < light
        for _ in 0..<12 where !white && contrast(mix(c.base, "#000000", 0.3), ink) < 3.8 { ink = mix(ink, down ? "#000000" : "#ffffff", 0.12) }
        let dim = white ? 0.555 : 0.8, ground = luminance(c.ground), isPink = look == .cyber && rgb(ink).x > rgb(ink).y * 1.3 && rgb(ink).z > rgb(ink).y
        // 没亮的数字是刻在料里的：末世压成旧铜，城市是冷灰带一点青。
        let bright = luminance(ink) > 0.25
        if look == .survival, bright { ink = mix(ink, "#cc9a78", 0.90) }
        if look == .cyber { ink = mix(ink, bright ? "#a3bcc4" : "#1c3036", 0.92) }
        let body = stone(kind: k, base: c.base, ink: ink, dim: dim), deeper = luminance(ink) < luminance(body)
        for _ in 0..<12 where contrast(body, ink) < 5.4 { ink = mix(ink, deeper ? "#000000" : "#ffffff", 0.12) }
        return SRDieSkin(body: body, ink: ink, edge: c.edge, glow: glow, passed: pass, failed: fail,
                         critical: "#ffc233", luck: luck, gold: luck[4], luckGlow: halo, base: c.base, dim: dim,
                         shade: mix(c.ground, "#000000", ground > 0.22 ? 0.72 : 0.9), shadeStrength: ground > 0.22 ? 0.3 : 0.5,
                         floorLift: k == 1 ? 0.55 : 0, kind: k, trim: isPink ? 1 : 0)
    }

    /// 1…luck 是暖的；上限五颗。
    static func warm(face: Int, luck: Int) -> Bool { face >= 1 && face <= min(5, luck) }

    static func contrast(_ a: String, _ b: String) -> Double {
        let x = luminance(a), y = luminance(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    /// 0…1 的三个分量，和网页一样不做色彩空间换算。
    static func rgb(_ hex: String) -> SIMD3<Double> {
        let v = UInt32(hex.dropFirst(), radix: 16) ?? 0
        return SIMD3(Double(v >> 16 & 255), Double(v >> 8 & 255), Double(v & 255)) / 255
    }

    static func luminance(_ hex: String) -> Double {
        let c = rgb(hex)
        func f(_ v: Double) -> Double { v <= 0.04 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * f(c.x) + 0.7152 * f(c.y) + 0.0722 * f(c.z)
    }

    static func mix(_ a: String, _ b: String, _ t: Double) -> String {
        let p = rgb(a) * 255, q = rgb(b) * 255
        return "#" + (0..<3).map { i in
            let v = Int((p[i] + (q[i] - p[i]) * t).rounded()), s = String(min(255, max(0, v)), radix: 16)
            return s.count < 2 ? "0" + s : s
        }.joined()
    }

    private static func table(_ look: DGLook, _ palette: DGPalette) -> (base: String, ink: String, edge: String, ground: String) {
        switch (look, palette) {
        case (.stardust, .standard): ("#e6e9ef", "#ffffff", "#ffffff", "#0a0a0a")
        case (.stardust, .blue): ("#1f6a5a", "#e6fff6", "#9fe3cf", "#0e1914")
        case (.stardust, .red): ("#b3322b", "#ffeadf", "#ffb9a4", "#2a0e12")
        case (.stardust, .yellow): ("#e2ad35", "#2b1d05", "#fff0bf", "#2a2208")
        case (.stardust, .white): ("#1b1c21", "#ffffff", "#8a8f9c", "#f5f6f8")
        case (.paper, .white): ("#26231f", "#f4ecdb", "#a59a86", "#f4f0e6")
        case (.paper, .red): ("#b23a2a", "#fff1dc", "#ffc7ae", "#f2ead8")
        case (.paper, .yellow): ("#f6ebcf", "#5a2c16", "#a9824f", "#e4d0a6")
        case (.paper, .blue): ("#27405f", "#f3e7cd", "#a9bcd2", "#d2b286")
        case (.paper, .standard): ("#17130f", "#e4b850", "#b98f35", "#1c1a18")
        case (.survival, .yellow): ("#c98f45", "#23170a", "#ffe0ad", "#2a1d0c")
        case (.survival, .blue): ("#27475f", "#eef8ff", "#9cc3dc", "#111a14")
        case (.survival, .standard): ("#373c43", "#ffd54a", "#98a1ab", "#0e1012")
        case (.survival, .red): ("#9a4a28", "#ffe6c9", "#e9a37b", "#1c0a0a")
        case (.survival, .white): ("#a3a9ac", "#14181a", "#e8ecee", "#e3e9ee")
        case (.cyber, .white): ("#f4f5f8", "#e6256b", "#ff8fb8", "#1a2230")
        case (.cyber, .blue): ("#16263c", "#86d8ff", "#4aa8e0", "#1c2128")
        case (.cyber, .red): ("#331628", "#ff9dba", "#ff5f8f", "#2a2442")
        case (.cyber, .yellow): ("#35200f", "#ffbe57", "#ff8a3c", "#2a1712")
        case (.cyber, .standard): ("#12151d", "#ff7bcb", "#5fe3ff", "#0b0b0f")
        }
    }
}
