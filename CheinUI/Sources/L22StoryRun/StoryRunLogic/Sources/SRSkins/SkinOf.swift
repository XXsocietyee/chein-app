import SRCore

extension Skin {
    public static func of(_ look: Look, _ palette: Palette) -> Skin {
        let v = row(look, palette), ground = RGBA(v.ground), ink = RGBA(v.ink), panel = RGBA(v.panel)
        let right = look == .cyber ? RGBA(0x5dffb0) : RGBA(0x34c759), wrong = RGBA(0xff453a), hint = v.isLight ? RGBA(0xb8842b) : RGBA(0xedbb5c)
        let text = words(look, palette) ?? (right, wrong, hint)
        return Skin(
            look: look, palette: palette, ground: ground, ink: ink, dim: RGBA(v.dim), line: v.line, accent: RGBA(v.accent),
            right: right, wrong: wrong, textRight: text.0, textWrong: text.1, textHint: text.2, die: v.die,
            isLight: v.isLight, mute: RGBA(v.mute), accent2: RGBA(v.accent2), glass: v.glass,
            card: RGBA(v.card), panel: panel, control: RGBA(v.control),
            primary: Button(fill: ink, ink: ground), secondary: Button(fill: panel, ink: ink), proceed: Button(fill: RGBA(v.proceed), ink: ground),
            veil: veil(look, v), hint: hint,
            dieWon: v.won, dieLost: v.lost, glow: glow(look, v), floor: v.floor, material: material(look),
            sky: v.sky.map { RGBA($0) }, sheet: look == .paper ? sheet(palette) : nil)
    }

    /// 六套浅底上写成字的对、错、提示。只调明暗，不换色相。纸本蓝按故事页真正的底 0xb08c62 算。
    private static func words(_ look: Look, _ palette: Palette) -> (RGBA, RGBA, RGBA)? {
        let v: (UInt32, UInt32, UInt32)
        switch (look, palette) {
        case (.stardust, .white): v = (0x22813a, 0xe20d00, 0x936922)
        case (.paper, .red): v = (0x207936, 0xd50c00, 0x8a6320)
        case (.paper, .yellow): v = (0x1b682f, 0xb80a00, 0x75541b)
        case (.paper, .blue): v = (0x0d3317, 0x5e0500, 0x3a290d)
        case (.paper, .white): v = (0x217d38, 0xdc0c00, 0x8f6621)
        case (.survival, .white): v = (0x1f7836, 0xd20c00, 0x876120)
        default: return nil
        }
        return (RGBA(v.0), RGBA(v.1), RGBA(v.2))
    }

    /// 末世和城市的背景亮暗不匀，做题时盖一层底色；星尘、纸本不用。
    private static func veil(_ look: Look, _ row: Row) -> RGBA {
        switch look {
        case .stardust, .paper: RGBA(0x000000, 0)
        case .survival: RGBA(row.ground, row.isLight ? 166.0 / 255 : 153.0 / 255)
        case .cyber: RGBA(row.ground, 224.0 / 255)
        }
    }

    private static func glow(_ look: Look, _ row: Row) -> Glow {
        func make(_ idle: UInt32, _ won: UInt32, _ lost: UInt32, _ lucky: [UInt32], _ shine: UInt32) -> Glow {
            Glow(number: RGBA(row.unlit), shade: row.shade, idle: RGBA(idle), won: RGBA(won), lost: RGBA(lost), crit: RGBA(0xffc233),
                 lucky: lucky.map { RGBA($0) }, luckyShine: RGBA(shine))
        }
        switch look {
        case .stardust: return make(0xcfe0ff, 0x3dff86, 0xff4a3d, [0xb98a7c, 0xd28d6c, 0xea9358, 0xff9c4a, 0xffd257], 0xffd766)
        case .paper: return make(0xffb45c, 0x6fe07a, 0xff5238, [0xb0826a, 0xc9835a, 0xe0854a, 0xf58c42, 0xf0bd4a], 0xffc64a)
        case .survival: return make(0xff7a2a, 0x4dff8a, 0xff3a22, [0xb27f6c, 0xcf7f58, 0xea8044, 0xff8636, 0xffbe32], 0xffb325)
        case .cyber: return make(0x7fe6ff, 0x35ff9a, 0xff3b52, [0xb88492, 0xd8867e, 0xf28a66, 0xff9552, 0xffc926], 0xffcb2e)
        }
    }

    private static func material(_ look: Look) -> SkinMaterial {
        switch look {
        case .stardust: .dust(count: 240, radius: 0.7...2.3, speed: 30...210, seconds: 1.15)
        case .paper: .paper(fall: 560, back: RGBA(0xa8322a), seconds: 1.5)
        case .survival: .pulse(width: 4, thin: 2.4, height: 46, seconds: 1.5)
        case .cyber: .tube(width: 6, core: 2.2, blur: 26, off: RGBA(0x6f7480), spark: RGBA(0xffd27a), flicker: [1, 0.15, 1, 1, 0.08, 0.7, 0.1, 1, 0], seconds: 1.4)
        }
    }

    /// 乌金笺、红格信笺、旧纸、牛皮纸、宣纸
    private static func sheet(_ palette: Palette) -> Sheet {
        switch palette {
        case .standard: Sheet(fibre: RGBA(0x564a3a), fibreLight: RGBA(0x786c56), count: 240, length: 6...26, alpha: 0.05...0.10, gold: 70, cloud: 0.035, grain: 3)
        case .red: Sheet(fibre: RGBA(0xbeae90), fibreLight: RGBA(0xfffcf4), count: 700, length: 8...34, alpha: 0.07...0.14, isRuled: true, cloud: 0.025, grain: 1.6)
        case .yellow: Sheet(fibre: RGBA(0xaa8c60), fibreLight: RGBA(0xf4e8cc), count: 900, length: 4...18, alpha: 0.08...0.15, isFoxed: true, cloud: 0.045, grain: 2)
        case .blue: Sheet(fibre: RGBA(0x8c6840), fibreLight: RGBA(0xecd4b0), count: 3000, length: 2...10, alpha: 0.10...0.20, specks: 90, cloud: 0.03, grain: 2.5)
        case .white: Sheet(fibre: RGBA(0xb4aa96), fibreLight: RGBA(0xffffff), count: 800, length: 24...96, alpha: 0.06...0.12, cloud: 0.055, grain: 1.2)
        }
    }
}
