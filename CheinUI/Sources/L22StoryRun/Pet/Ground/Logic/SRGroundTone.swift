import Foundation

/// 一块地用的颜色和光。地面自己不配颜色：天、地是故事那张底图量出来的平均色，换了底图它就跟着变。
public struct SRGroundTone: Equatable, Sendable {
    /// 都是 `#rrggbb`。sky 是远处那一段底，ground 是脚下那一段底，ink 是压在地上的字，haze 是地面往远处化进去的颜色。
    public var sky: String, ground: String, ink: String, haze: String
    public var look: DGLook
    public var accent: String, accent2: String
    /// 灯光的颜色、那一摊光有多亮。
    public var lit: String, pool: Double
    /// 湿、雨、雪、斜阳、灯牌倒影，0…1。
    public var wet = 0.0, rain = 0.0, snow = 0.0, sun = 0.0, neon = 0.0
    public var isLight: Bool
    public var shadow: String, shadowOpacity: Double
    /// 这一格的骰子在画面上有多亮（网页里读像素读出来的）。换了别的骰子，由外面传新的。
    public var dieLuminance: Double
    public var sheet: SRGroundSheet?
    /// 宠物模式走的那条路；别处是 nil。
    public var road: SRGroundRoad?

    private struct Cell { var sky: String, ground: String, ink: String, accent: String, accent2: String, die: Double }

    /// 二十格的数，在原型里逐格跑到掷骰那一屏量的（stage.js 的 skin()、look1()）。
    private static func cell(_ look: DGLook, _ palette: DGPalette) -> Cell {
        switch (look, palette) {
        case (.stardust, .standard): return Cell(sky: "#0e0e0f", ground: "#131416", ink: "#f2f2f0", accent: "#e9e2d0", accent2: "#9aa0aa", die: 0.0663)
        case (.stardust, .red): return Cell(sky: "#2d1217", ground: "#31171d", ink: "#fff4f5", accent: "#ffb8ac", accent2: "#e0aab1", die: 0.0432)
        case (.stardust, .yellow): return Cell(sky: "#2d260d", ground: "#312a14", ink: "#fffbef", accent: "#f2d58a", accent2: "#dfcd9a", die: 0.0890)
        case (.stardust, .blue): return Cell(sky: "#121d19", ground: "#17221f", ink: "#f2f4ef", accent: "#dce8d2", accent2: "#a6b4ab", die: 0.0505)
        case (.stardust, .white): return Cell(sky: "#edeef1", ground: "#e6e8eb", ink: "#111318", accent: "#111318", accent2: "#575e6c", die: 0.0239)
        case (.paper, .standard): return Cell(sky: "#252421", ground: "#262421", ink: "#eee6d2", accent: "#d9a93f", accent2: "#a89c80", die: 0.0534)
        case (.paper, .red): return Cell(sky: "#ede5d5", ground: "#e9e2d1", ink: "#2a2420", accent: "#b02c24", accent2: "#5d524c", die: 0.0864)
        case (.paper, .yellow): return Cell(sky: "#dccaa5", ground: "#d8c7a2", ink: "#2e2416", accent: "#8a2b1c", accent2: "#55442b", die: 0.1885)
        case (.paper, .blue): return Cell(sky: "#cfb289", ground: "#ccaf87", ink: "#1e140a", accent: "#8e2a1e", accent2: "#2a1e12", die: 0.0716)
        case (.paper, .white): return Cell(sky: "#eae6de", ground: "#e5e1d9", ink: "#1f1c18", accent: "#b0302a", accent2: "#5f5950", die: 0.0617)
        case (.survival, .standard): return Cell(sky: "#2a3348", ground: "#0c111f", ink: "#e4e7e9", accent: "#ff8a3d", accent2: "#8e959a", die: 0.0270)
        case (.survival, .red): return Cell(sky: "#7d8d9f", ground: "#384f67", ink: "#f3e3e0", accent: "#7fe6c4", accent2: "#b08a86", die: 0.0335)
        case (.survival, .yellow): return Cell(sky: "#47699c", ground: "#4f6e9c", ink: "#fff2dc", accent: "#8fd3ff", accent2: "#cdb38a", die: 0.0504)
        case (.survival, .blue): return Cell(sky: "#a7b1be", ground: "#465870", ink: "#eaf0e6", accent: "#ffb35c", accent2: "#95a392", die: 0.0229)
        case (.survival, .white): return Cell(sky: "#b3b2aa", ground: "#acafac", ink: "#14202b", accent: "#d4561e", accent2: "#475663", die: 0.0566)
        case (.cyber, .standard): return Cell(sky: "#07070b", ground: "#07080c", ink: "#ecebe4", accent: "#f3e600", accent2: "#24e0e8", die: 0.0275)
        case (.cyber, .red): return Cell(sky: "#171527", ground: "#181629", ink: "#fff1ec", accent: "#ff9e7a", accent2: "#8fb8ff", die: 0.0313)
        case (.cyber, .yellow): return Cell(sky: "#140d0d", ground: "#150d0e", ink: "#ffebdd", accent: "#ffb347", accent2: "#ff6583", die: 0.0338)
        case (.cyber, .blue): return Cell(sky: "#0f1319", ground: "#10141a", ink: "#eef2f6", accent: "#9fd0ff", accent2: "#99a2ad", die: 0.0348)
        case (.cyber, .white): return Cell(sky: "#0c1018", ground: "#0c111a", ink: "#ffffff", accent: "#ff3b4e", accent2: "#00c2d1", die: 0.2306)
        }
    }

    public static func make(look: DGLook, palette: DGPalette) -> SRGroundTone {
        let c = cell(look, palette)
        var tone = build(look: look, sky: c.sky, ground: c.ground, ink: c.ink, accent: c.accent, accent2: c.accent2, die: c.die)
        switch look {
        case .stardust: break
        case .paper: tone.sheet = .make(palette)
        case .survival:
            switch palette {
            case .standard: tone.wet = 1; tone.rain = 1            // 暴雨
            case .red: tone.wet = 0.8; tone.rain = 0.55
            case .yellow: tone.wet = 0.25; tone.sun = 1            // 放晴
            case .blue: tone.snow = 1
            case .white: tone.wet = 0.45                           // 雾
            }
        case .cyber:
            switch palette {
            case .standard: tone.neon = 1; tone.wet = 1            // 夜
            case .red: tone.neon = 0.7; tone.wet = 0.7             // 天快亮
            case .yellow: tone.neon = 0.7; tone.wet = 0.6          // 黄昏
            case .blue: tone.neon = 0.4; tone.wet = 0.8            // 阴
            case .white: tone.neon = 0.18; tone.wet = 0.2          // 白天
            }
        }
        return tone
    }

    /// 发布者新配的颜色。底不能动（那是故事的底），字看不清就把字往黑或往白挪到 4.5 为止。
    public static func make(look: DGLook, base: String, ink: String) -> SRGroundTone {
        let ground = SRGroundRGB(hex: base)
        let readable = Self.readable(SRGroundRGB(hex: ink), on: ground)
        let die = min(0.6, max(0.05, readable.luminance * 0.3))
        var tone = build(look: look, sky: ground.hex, ground: ground.hex, ink: readable.hex, accent: readable.hex, accent2: readable.hex, die: die)
        switch look {
        case .stardust: break
        case .paper: tone.sheet = .make(base: ground)
        case .survival: if tone.isLight { tone.wet = 0.45 } else { tone.wet = 0.8; tone.rain = 0.55 }
        case .cyber: if tone.isLight { tone.neon = 0.18; tone.wet = 0.2 } else { tone.neon = 0.7; tone.wet = 0.7 }
        }
        return tone
    }

    private static func build(look: DGLook, sky: String, ground: String, ink: String, accent: String, accent2: String, die: Double) -> SRGroundTone {
        let low = SRGroundRGB(hex: ground), word = SRGroundRGB(hex: ink), light = low.luminance > 0.22
        let lit: SRGroundRGB
        if light { lit = SRGroundRGB(255, 252, 244) } else {
            switch look {
            case .stardust: lit = word.mixed(SRGroundRGB(hex: accent), 0.5)
            case .paper: lit = SRGroundRGB(255, 206, 138)
            case .survival: lit = word.mixed(SRGroundRGB(190, 210, 235), 0.5)
            case .cyber: lit = word.mixed(SRGroundRGB(hex: accent2), 0.3)
            }
        }
        let pool = light || look == .survival || look == .cyber ? 0.22 : 0.27
        return SRGroundTone(sky: sky, ground: ground, ink: ink, haze: sky, look: look, accent: accent, accent2: accent2,
                            lit: lit.hex, pool: pool, isLight: light, shadow: low.mixed(.black, light ? 0.72 : 0.9).hex,
                            shadowOpacity: light ? 0.3 : 0.5, dieLuminance: die, sheet: nil, road: nil)
    }

    static func readable(_ ink: SRGroundRGB, on ground: SRGroundRGB) -> SRGroundRGB {
        // 十六进制只有整数，留一点余量，免得四舍五入以后又掉回 4.5 下面。
        if ink.contrast(with: ground) >= 4.5 { return ink }
        let target: SRGroundRGB = SRGroundRGB.black.contrast(with: ground) >= SRGroundRGB.white.contrast(with: ground) ? .black : .white
        return ink.reach(target) { $0.contrast(with: ground) >= 4.55 }
    }

    /// 骰子和脚下一样亮就看不出轮廓。返回脚下该有的亮度：已经差开 1.75 倍就不动，不够就往亮或往暗挪到差 1.95 倍，哪边近往哪边。
    /// 骰子本来就快黑了，往下几乎没有地方压，就往亮挪。
    public static func shade(under luminance: Double, dieLuminance: Double) -> Double {
        let ground = min(1, max(0, luminance)), die = min(1, max(0, dieLuminance)), ratio = 1.95
        if SRGroundRGB.contrast(die, ground) >= 1.75 { return ground }
        let down = (die + 0.05) / ratio - 0.05, up = (die + 0.05) * ratio - 0.05
        let canDown = down > 0.003, canUp = up <= 0.9
        if canDown && canUp { return ground - down <= up - ground ? down : up }
        return canDown ? down : up
    }

    /// 骰子脚下那一摊：颜色和盖多厚。alpha 是 0 表示本来就看得清，不用盖。
    public func patch(dieLuminance: Double? = nil) -> (color: SRGroundRGB, alpha: Double) {
        let die = dieLuminance ?? self.dieLuminance, low = SRGroundRGB(hex: ground)
        let now = low.mixed(SRGroundRGB(hex: lit), pool), from = now.luminance
        let want = Self.shade(under: from, dieLuminance: die)
        if want == from { return (now, 0) }
        let alpha = 0.94, darker = want < from
        // 盖 94%，底下的纹理还透一点；透上来的那 6% 也要算进去。
        let ok: (SRGroundRGB) -> Bool = { color in
            let seen = now.mixed(color, alpha).luminance
            return darker ? seen <= want : seen >= want
        }
        let target: SRGroundRGB = darker ? .black : .white
        let first = darker ? now.reach(target, until: ok) : now.reach(SRGroundRGB(hex: lit), until: ok)
        if ok(first) { return (first, alpha) }
        let second = first.reach(target, until: ok)
        return (second, ok(second) ? alpha : 1)
    }

    /// 顶上那一条字压在亮天上看不清：往反方向压一点，正好压到看得清为止。
    public func topShade() -> (color: SRGroundRGB, alpha: Double) {
        let top = SRGroundRGB(hex: sky), word = SRGroundRGB(hex: ink), light = word.luminance
        let target: SRGroundRGB = light > top.luminance ? .black : .white
        var step = 0
        while step < 30, SRGroundRGB.contrast(light, top.mixed(target, Double(step) * 0.02).luminance) < 4.8 { step += 1 }
        return (target, Double(step) * 0.02)
    }

    /// 掷骰的提示写在屏幕下边 wordRow 以下，正好在骰子那摊光里。按这一条里最亮（或最暗）的情况算，往反方向压到 4.5 为止。
    public static let wordRow = 0.84
    public func wordShade(camera: DGCamera, die: DGGround = DGGround(distance: 14.1, x: 0), dieLuminance: Double? = nil) -> (color: SRGroundRGB, alpha: Double) {
        let word = SRGroundRGB(hex: ink), base = SRGroundRGB(hex: ground), bright = word.luminance > base.luminance
        let row = camera.distance(atScreenY: camera.height * Self.wordRow) + camera.push
        let away = (die.distance + 1.6 - row) / 5.4, near = away > 0 ? exp(-away * away) : 1
        var worst = base
        if bright {
            worst = worst.mixed(SRGroundRGB(255, 242, 214), sun * 0.14).mixed(SRGroundRGB(237, 245, 255), snow * 0.2)
        } else {
            worst = worst.mixed(.black, look == .paper ? 0.035 : look == .survival ? 0.2 * wet + 0.05 : look == .cyber ? 0.18 : 0)
        }
        let patch = self.patch(dieLuminance: dieLuminance), light = SRGroundRGB(hex: lit), wordLight = word.luminance
        // 光和垫底谁更碍事就按谁算；光本身帮忙的（浅底深字）不算它的好处。
        for color in [worst.mixed(light, near * pool), worst.mixed(light, near * pool).mixed(patch.color, min(1, near * 1.25) * patch.alpha)]
            where SRGroundRGB.contrast(wordLight, color.luminance) < SRGroundRGB.contrast(wordLight, worst.luminance) { worst = color }
        let target: SRGroundRGB = bright ? .black : .white
        var step = 0
        while step < 50, SRGroundRGB.contrast(wordLight, worst.mixed(target, Double(step) * 0.02).luminance) < 4.55 { step += 1 }
        return (target, Double(step) * 0.02)
    }

    /// 有没有自己会动的东西。纸和城市的地不会动，画一次就停。
    /// 掷骰那一场的纸地：几张手撕的纸压着，远处立着折纸的城。
    public var isPaved: Bool { sheet != nil && road == nil }
    public var isAlive: Bool { look == .stardust || wet > 0 && look == .survival || snow > 0 || sun > 0 }
}

/// 一张纸是什么纸。颜色、纤维多少照原型的 PAPER。
public struct SRGroundSheet: Equatable, Sendable {
    public var base: SRGroundRGB, dark: SRGroundRGB, pale: SRGroundRGB
    public var fibres: Int, shortest: Double, longest: Double, faint: Double, strong: Double
    public var cloud: Double, tooth: Double
    public var ruled = false, aged = false, long = false, specks = 0, gold = 0

    public static func make(_ palette: DGPalette) -> SRGroundSheet {
        switch palette {
        case .standard: // 乌金笺
            SRGroundSheet(base: .init(28, 26, 24), dark: .init(86, 74, 58), pale: .init(120, 108, 86), fibres: 240, shortest: 6, longest: 26, faint: 0.05, strong: 0.10, cloud: 0.035, tooth: 3, gold: 70)
        case .blue: // 牛皮纸
            SRGroundSheet(base: .init(210, 178, 134), dark: .init(140, 104, 64), pale: .init(236, 212, 176), fibres: 3000, shortest: 2, longest: 10, faint: 0.10, strong: 0.20, cloud: 0.03, tooth: 2.5, specks: 90)
        case .red: // 红格信笺
            SRGroundSheet(base: .init(242, 234, 216), dark: .init(190, 174, 144), pale: .init(255, 252, 244), fibres: 700, shortest: 8, longest: 34, faint: 0.07, strong: 0.14, cloud: 0.025, tooth: 1.6, ruled: true)
        case .yellow: // 旧纸
            SRGroundSheet(base: .init(228, 208, 166), dark: .init(170, 140, 96), pale: .init(244, 232, 204), fibres: 900, shortest: 4, longest: 18, faint: 0.08, strong: 0.15, cloud: 0.045, tooth: 2, aged: true)
        case .white: // 宣纸
            SRGroundSheet(base: .init(244, 240, 230), dark: .init(180, 170, 150), pale: .init(255, 255, 255), fibres: 800, shortest: 24, longest: 96, faint: 0.06, strong: 0.12, cloud: 0.055, tooth: 1.2, long: true)
        }
    }

    public static func make(base: SRGroundRGB) -> SRGroundSheet {
        SRGroundSheet(base: base, dark: base.mixed(.black, 0.25), pale: base.mixed(.white, 0.35), fibres: 800, shortest: 6, longest: 30, faint: 0.06, strong: 0.12, cloud: 0.035, tooth: 2)
    }
}
