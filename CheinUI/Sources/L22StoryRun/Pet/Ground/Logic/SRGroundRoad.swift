import Foundation

/// 宠物模式走的那条路：纸、雪、石板、太空，一套主题一种，不跟五种配色变。数从网页 play3d.js 的 GROUND 抄。
public struct SRGroundRoad: Equatable, Sendable {
    public enum Kind: Int, Sendable { case paper = 0, slabs = 1, snow = 2, space = 3 }
    public var kind: Kind
    /// 天；近处的地、远处的地；脚印（太空里是圈）的颜色。
    public var sky: String, near: String, far: String, mark: String
    /// 字、字底下的色、面板、垫子、点缀。
    public var ink: String, back: String, panel: String, pad: String, accent: String
    public var shadow: String, shadowOpacity: Double
    /// 空中飘的：几粒、多大、往下掉多快。
    public var dust: Int, dustSize: Double, dustFall: Double
    public static let stars = 1500

    public static func of(_ look: DGLook) -> SRGroundRoad {
        switch look {
        case .paper: SRGroundRoad(kind: .paper, sky: "#d3be93", near: "#e9dcbb", far: "#c9b384", mark: "#4a3110", ink: "#2a1e12", back: "#eaddbf", panel: "#efe4cc", pad: "#c8ab80", accent: "#8e2a1e", shadow: "#4a3110", shadowOpacity: 0.34, dust: 40, dustSize: 0.5, dustFall: -0.6)
        case .cyber: SRGroundRoad(kind: .slabs, sky: "#0c0f15", near: "#262c37", far: "#0b0e14", mark: "#000000", ink: "#eef2f8", back: "#0c0f15", panel: "#252b36", pad: "#2b313d", accent: "#a5cdf8", shadow: "#000000", shadowOpacity: 0.5, dust: 0, dustSize: 0.5, dustFall: 0)
        case .survival: SRGroundRoad(kind: .snow, sky: "#6f88a3", near: "#f1f6fa", far: "#b4c6d7", mark: "#2c4664", ink: "#ffffff", back: "#5f7892", panel: "#3c4d5c", pad: "#34434f", accent: "#f2a65a", shadow: "#2c4664", shadowOpacity: 0.32, dust: 170, dustSize: 0.75, dustFall: -4.2)
        case .stardust: SRGroundRoad(kind: .space, sky: "#04050b", near: "#04050b", far: "#04050b", mark: "#ffd27a", ink: "#f2f2f0", back: "#04050b", panel: "#1d1f29", pad: "#23252f", accent: "#e9e2d0", shadow: "#000000", shadowOpacity: 0, dust: 36, dustSize: 0.35, dustFall: 0.5)
        }
    }
}

public extension SRGroundTone {
    /// 宠物模式脚下这块地。
    static func road(_ look: DGLook) -> SRGroundTone {
        let r = SRGroundRoad.of(look)
        var tone = SRGroundTone.make(look: look, base: r.back, ink: r.ink)
        tone.sky = r.sky; tone.haze = r.sky; tone.ink = r.ink; tone.accent = r.mark; tone.accent2 = r.accent
        // 铺了场景图的，水洼在图上，照得出它的倒影
        tone.wet = SRScenePictures.scene(look, .standard)?.wet ?? 0; tone.rain = 0; tone.sun = 0; tone.neon = 0; tone.sheet = nil
        tone.snow = r.kind == .snow ? 1 : 0
        tone.shadow = r.shadow; tone.shadowOpacity = r.shadowOpacity
        tone.road = r
        return tone
    }
}
