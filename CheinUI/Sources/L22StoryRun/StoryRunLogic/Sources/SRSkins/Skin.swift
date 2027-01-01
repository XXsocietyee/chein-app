import SRCore

/// 0～1 的颜色，不依赖界面。
public struct RGBA: Equatable, Sendable {
    public var r: Double, g: Double, b: Double, a: Double
    public init(_ hex: UInt32, _ a: Double = 1) {
        r = Double(hex >> 16 & 255) / 255; g = Double(hex >> 8 & 255) / 255; b = Double(hex & 255) / 255; self.a = a
    }
}

/// 一套外观的全部颜色和材料参数。数值从网页原型逐个读出，见 `web-skins.json`。
public struct Skin: Equatable, Sendable {
    /// 骰子：底、数字、棱。`facet` 是平面小骰子的另一面，`outline` 是它的描边（浅色骰子的棱在浅底上看不见，换成灰）。
    public struct Die: Equatable, Sendable { public var body: RGBA, number: RGBA, edge: RGBA, facet: RGBA, outline: RGBA }
    public struct Button: Equatable, Sendable { public var fill: RGBA, ink: RGBA }

    public var look: Look, palette: Palette
    public var ground: RGBA, ink: RGBA, dim: RGBA, line: RGBA, accent: RGBA
    /// 发光、勾和叉用。写成字用下面 `text` 开头的三个。
    public var right: RGBA, wrong: RGBA
    /// 「对」「错」「提示」写成字时的颜色。浅底上加深过，对底色不低于 4.5:1（业主 12-23 定，和小程序同一组）；深底和 right、wrong、hint 一样。
    public var textRight: RGBA, textWrong: RGBA, textHint: RGBA
    public var die: Die

    /// 浅底深字
    public var isLight: Bool
    public var mute: RGBA, accent2: RGBA, glass: RGBA
    /// 卡片底、弹出层底、控件底
    public var card: RGBA, panel: RGBA, control: RGBA
    /// 最显眼的那个、旁边的那个、题目里的「继续」
    public var primary: Button, secondary: Button, proceed: Button
    /// 做题时盖在背景上的一层，让字看得清；提示用的金色
    public var veil: RGBA, hint: RGBA
    /// 掷完以后的骰子
    public var dieWon: Die, dieLost: Die
    public var glow: Glow
    public var floor: Floor
    public var material: SkinMaterial
    /// 背景从上到下的颜色
    public var sky: [RGBA]
    /// 只有纸本有
    public var sheet: Sheet?
}

extension Skin {
    /// 立体骰子里的光。
    public struct Glow: Equatable, Sendable {
        /// 没亮的数字；没亮的面压到原色的几成
        public var number: RGBA, shade: Double
        public var idle: RGBA, won: RGBA, lost: RGBA, crit: RGBA
        /// 幸运 1～5 颗的幸运面，由暖到金；`luckyShine` 只给第 5 颗
        public var lucky: [RGBA], luckyShine: RGBA
        /// 有 `count` 颗幸运时幸运面的颜色，0 颗没有幸运面。
        public func luckyFace(_ count: Int) -> RGBA? { count < 1 ? nil : lucky[min(count, lucky.count) - 1] }
    }

    /// 骰子和宠物脚下的地。后五项 0～1：湿、雨点、雪、斜阳、灯牌倒影。
    public struct Floor: Equatable, Sendable {
        public var base: RGBA, lit: RGBA, ink: RGBA
        /// 脚下那一摊光有多亮
        public var pool: Double, isLight: Bool
        public var wet: Double, rain: Double, snow: Double, sun: Double, neon: Double
    }

    /// 心和星碎掉、得到时用的材料。长度按心形 24 格宽算，`seconds` 是碎完要多久。
    public enum SkinMaterial: Equatable, Sendable {
        /// 一把尘：几粒、多大、飞多快
        case dust(count: Int, radius: ClosedRange<Double>, speed: ClosedRange<Double>, seconds: Double)
        /// 剪成两半的纸：往下掉多远、背面颜色
        case paper(fall: Double, back: RGBA, seconds: Double)
        /// 一条心跳线：从多粗到多细、跳多高
        case pulse(width: Double, thin: Double, height: Double, seconds: Double)
        /// 一根灯管：管粗、芯粗、光晕，灭了的颜色、火星的颜色，灭之前闪的亮度
        case tube(width: Double, core: Double, blur: Double, off: RGBA, spark: RGBA, flicker: [Double], seconds: Double)
    }

    /// 纸纹。根数按 390 × 844 一屏算。
    public struct Sheet: Equatable, Sendable {
        public var fibre: RGBA, fibreLight: RGBA
        public var count: Int, length: ClosedRange<Double>, alpha: ClosedRange<Double>
        /// 金箔、树皮屑、红格、边上发黄
        public var gold = 0, specks = 0, isRuled = false, isFoxed = false
        /// 纸浆深浅不匀的程度、纸面的细齿（0～255 里的几格）
        public var cloud = 0.03, grain = 2.0
    }
}
