import Foundation

/// 底色和没亮的数字跟大骰子同一套料，见 SRDieSkin.body、ink。
/// 故事里那颗小骰子：段尾等人点的、掷完留下来的、结尾排成一排的。只有颜色和画法，数字由服务器来。
struct SRDieMark: Equatable, Sendable {
    enum State: Equatable, Sendable { case waiting, passed(Int), failed(Int), lucky(Int) }
    /// 外圈、正中那一面、棱、数字。
    var body: String, face: String, edge: String, ink: String
    /// 结尾那种暗底发光的：正中的光；nil 是平常那种。这种还多一圈外框。
    var glow: String?

    static func make(skin: SRDieSkin, state: State, glowing: Bool = false) -> SRDieMark {
        let mix = SRDieSkin.mix, light = SRDieSkin.luminance
        /// 正中那一面比外圈亮一点；外圈本来就亮，就暗一点。
        func build(_ body: String, _ edge: String, _ ink: String) -> SRDieMark {
            let pale = light(body) > 0.55
            return SRDieMark(body: body, face: mix(body, pale ? "#8891a3" : "#ffffff", pale ? 0.18 : 0.16), edge: pale && light(edge) > 0.55 ? "#8d95a6" : edge, ink: ink)
        }
        let passed: Bool
        switch state {
        case .waiting: return build(skin.body, skin.edge, skin.ink)
        case .lucky:
            if glowing { return SRDieMark(body: "#2a1a04", face: "#5a3a0a", edge: "#ffe9a8", ink: "#ffe7a0", glow: "#e9b949") }
            return SRDieMark(body: "#e9b949", face: mix("#e9b949", "#ffffff", 0.16), edge: "#ffe9a8", ink: "#2a1900")
        case .passed: passed = true
        case .failed: passed = false
        }
        let hue = passed ? "#22b455" : "#ff3b30"
        // 骰子本身就是绿的、红的，或者底色太近，就翻成白的再写，免得看不出来。
        let clash = SRDieSkin.contrast(skin.body, hue) < 2.6 && light(skin.body) < 0.7 || tint(skin.base) == (passed ? 1 : 0)
        let ground = clash ? "#f3f1ed" : skin.body
        var ink = light(ground) > 0.4 ? (passed ? "#12883b" : "#e0251b") : hue
        var mark = build(ground, mix(ground, hue, 0.55), ink)
        if glowing { return SRDieMark(body: "#191613", face: "#2a2521", edge: mark.edge, ink: mix("#ffffff", ink, passed ? 0.20 : 0.24), glow: ink) }
        // 数字写在正中那一面上，按那一面再验一次，至少 3:1。
        for _ in 0..<12 where SRDieSkin.contrast(mark.face, ink) < 3 { ink = mix(ink, light(mark.face) > 0.25 ? "#000000" : "#ffffff", 0.12) }
        mark.ink = ink
        return mark
    }
    /// 偏哪种颜色：0 红，1 绿，2 蓝，nil 是灰的。
    private static func tint(_ hex: String) -> Int? {
        let c = SRDieSkin.rgb(hex) * 255, top = max(c.x, c.y, c.z)
        guard top - min(c.x, c.y, c.z) > 40 else { return nil }
        return top == c.x ? 0 : top == c.y ? 1 : 2
    }

    /// 40×40 里的几条线，和网页那张图一样。
    static let outline: [(Double, Double)] = [(20, 1.5), (36.5, 11), (36.5, 29), (20, 38.5), (3.5, 29), (3.5, 11)]
    static let middle: [(Double, Double)] = [(20, 9), (30.5, 27), (9.5, 27)]
    static let edges: [[(Double, Double)]] = [
        [(20, 1.5), (20, 9)], [(36.5, 11), (20, 9), (3.5, 11)], [(36.5, 11), (30.5, 27)], [(3.5, 11), (9.5, 27)],
        [(36.5, 29), (30.5, 27)], [(3.5, 29), (9.5, 27)], [(20, 38.5), (30.5, 27), (9.5, 27), (20, 38.5)],
    ]
}
