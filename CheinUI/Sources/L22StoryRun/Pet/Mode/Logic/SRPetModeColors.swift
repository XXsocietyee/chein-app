import Foundation

/// 按钮、垫子用的颜色。宠物模式那条路自己带着一份；别处从脚下那块地算出来。
public struct SRPetModeColors: Equatable, Sendable {
    public let ink: SRGroundRGB, ground: SRGroundRGB, panel: SRGroundRGB, accent: SRGroundRGB, pad: SRGroundRGB, shadow: SRGroundRGB, shadowAlpha: Double
    public let look: DGLook

    public init(_ tone: SRGroundTone) {
        look = tone.look; shadow = SRGroundRGB(hex: tone.shadow)
        if let road = tone.road {
            ink = SRGroundRGB(hex: road.ink); ground = SRGroundRGB(hex: road.back); panel = SRGroundRGB(hex: road.panel); accent = SRGroundRGB(hex: road.accent); pad = SRGroundRGB(hex: road.pad); shadowAlpha = road.shadowOpacity
            return
        }
        ink = SRGroundRGB(hex: tone.ink); ground = SRGroundRGB(hex: tone.ground)
        // 面板先往字的方向浮起来一点；字会看不清，就改往反方向沉下去。
        let raised = ground.mixed(ink, 0.14), sunk = ground.mixed(tone.isLight ? .white : .black, 0.34)
        panel = raised.contrast(with: ink) >= 4.6 ? raised : sunk
        let bright = SRGroundRGB(hex: tone.accent)
        accent = bright.contrast(with: ground) >= 3 && bright.contrast(with: panel) >= 3 ? bright : ink
        pad = ground.mixed(ink, 0.3)
        shadowAlpha = tone.look == .stardust ? 0 : tone.shadowOpacity
    }
}

/// 动手模块的材质：四套主题各三种，第一种是默认的。颜色从 hands.css 抄。
public struct SRPetModeMaterial: Equatable, Sendable {
    public enum Fastener: String, Sendable { case wax, pin, screw, star, gem, led }
    public var name: String, light: String, dark: String, ink: String, mark: String, fastener: Fastener
    public static func all(_ look: DGLook) -> [SRPetModeMaterial] {
        switch look {
        case .paper: [.init(name: "书信", light: "#e4d3ad", dark: "#c9b283", ink: "#3a2a17", mark: "#8e2f24", fastener: .wax), .init(name: "档案", light: "#b98d58", dark: "#8f6636", ink: "#2a1b0c", mark: "#7c2d20", fastener: .pin), .init(name: "旧物", light: "#3e6a4c", dark: "#24402f", ink: "#eadfbe", mark: "#c9a35a", fastener: .screw)]
        case .stardust: [.init(name: "星图", light: "#1c2b5a", dark: "#0b1230", ink: "#eaf0ff", mark: "#ffd98a", fastener: .star), .init(name: "神话", light: "#6b4a86", dark: "#2d1b45", ink: "#fff1d6", mark: "#f0c266", fastener: .gem), .init(name: "天文台", light: "#8d979d", dark: "#4c565c", ink: "#10161a", mark: "#d9dfe2", fastener: .screw)]
        case .survival: [.init(name: "荒野", light: "#8a5236", dark: "#4a2a1b", ink: "#f1e4d3", mark: "#e0a45c", fastener: .screw), .init(name: "避难所", light: "#7d5634", dark: "#4b3019", ink: "#f3e5cd", mark: "#d9a55b", fastener: .pin), .init(name: "工厂", light: "#8d979d", dark: "#4c565c", ink: "#10161a", mark: "#d9dfe2", fastener: .screw)]
        case .cyber: [.init(name: "夜市", light: "#35184f", dark: "#130820", ink: "#ffe9fb", mark: "#ff4fb4", fastener: .led), .init(name: "机房", light: "#22303a", dark: "#0c1318", ink: "#d5f7ff", mark: "#3fd0ff", fastener: .led), .init(name: "街机", light: "#1f3f9e", dark: "#0d1b4e", ink: "#ffffff", mark: "#ffcc33", fastener: .gem)]
        }
    }
}
