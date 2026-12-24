import Foundation

/// 实心的心、闪电、星、条里的一格、把手：四套外观各是一叠图层，从下往上，都不描边。这里只有数，画在 SRSolid。
/// 数照小程序 run-points/engine/solid.js 和 dress.js，一个都不另定。
enum SRSolidTone {
    /// 小图是 24 格里的 23 格见方，图形本身长 14.5 格，四边留给光和影子。
    static let box = 23.0, long = 14.5
    /// 四套外观；lit 是闪一下时盖在上面的那一张。
    enum Finish: Hashable, Sendable { case look(DGLook), lit }

    enum Step: Equatable, Sendable {
        case move(Double, Double), line(Double, Double), curve(Double, Double, Double, Double, Double, Double), close
    }
    struct Stop: Equatable, Sendable {
        var at: Double, color: SRGroundRGB
        init(_ at: Double, _ color: SRGroundRGB) { self.at = at; self.color = color }
    }
    /// 一种颜色、从上到下两种、一路变过去。
    enum Fill: Equatable, Sendable { case flat, fade(SRGroundRGB), ramp([Stop]) }
    /// 填哪一条轮廓：图形自己、上半面的亮面、旁边一小点、一小块磨掉的漆。
    enum Outline: Equatable, Sendable { case body, gleam, dot, chip(Double, Double, Double) }

    /// 一层。halo 大于 0 的只用来做外面的光和影子；x、y 挪多少，zoom 缩多少。没写的就是 nil。
    struct Layer: Equatable, Sendable {
        var color: SRGroundRGB, fill = Fill.flat, alpha: Double?, halo = 0.0, x = 0.0, y = 0.0, zoom: Double?, outline = Outline.body

        init(_ color: SRGroundRGB, fill: Fill = .flat, alpha: Double? = nil, halo: Double = 0, x: Double = 0, y: Double = 0, zoom: Double? = nil, outline: Outline = .body) {
            self.color = color; self.fill = fill; self.alpha = alpha; self.halo = halo
            self.x = x; self.y = y; self.zoom = zoom; self.outline = outline
        }
        var stops: [Stop] {
            switch fill { case .flat: [Stop(0, color), Stop(1, color)]; case .fade(let to): [Stop(0, color), Stop(1, to)]; case .ramp(let list): list }
        }
    }

    // MARK: 颜色

    static func mix(_ a: SRGroundRGB, _ b: SRGroundRGB, _ t: Double) -> SRGroundRGB {
        func one(_ p: Double, _ q: Double) -> Double { (p * (1 - t) + q * t).rounded() }
        return SRGroundRGB(one(a.r, b.r), one(a.g, b.g), one(a.b, b.b))
    }
    /// 图形自己的颜色，比字更亮更纯。
    static func gem(_ stat: DGStat) -> (main: SRGroundRGB, bright: SRGroundRGB) {
        switch stat {
        case .hp: (SRGroundRGB(hex: "#ff2f4b"), SRGroundRGB(hex: "#ff8f9a"))
        case .stamina: (SRGroundRGB(hex: "#ffad0a"), SRGroundRGB(hex: "#ffe27a"))
        case .luck: (SRGroundRGB(hex: "#0fcf74"), SRGroundRGB(hex: "#7dffb8"))
        }
    }
    /// 大数字的颜色。亮底上用深两成的同色，不描边也有 3 倍对比。
    static func figure(_ stat: DGStat, isLight: Bool) -> SRGroundRGB {
        let tint = SRDuelInk.tint(stat, isLight: isLight)
        return isLight ? mix(SRGroundRGB(hex: tint.main), black, 0.2) : SRGroundRGB(hex: tint.bright)
    }
    private static let white = SRGroundRGB(255, 255, 255), black = SRGroundRGB(0, 0, 0)

    // MARK: 图层

    private static func steps(_ n: Int, _ make: (Double) -> Layer) -> [Layer] { (1...n).map { make(Double($0) / Double(n)) } }
    /// 外面的光、影子：很多层很淡的叠起来，看不出台阶。
    private static func halo(_ c: SRGroundRGB, _ width: Double, _ alpha: Double, _ n: Int, x: Double = 0, y: Double = 0) -> [Layer] {
        steps(n) { u in Layer(c, alpha: alpha / Double(n) * 1.6, halo: width * (1.04 - u * 0.96), x: x, y: y) }
    }
    /// 里面的光：同一个形往里一层层缩，往一边挪，越缩越亮。
    private static func glow(_ c: SRGroundRGB, _ alpha: Double, _ n: Int, _ from: Double, _ to: Double, _ x: Double, _ y: Double) -> [Layer] {
        steps(n) { u in Layer(c, alpha: alpha / Double(n) * 1.7, x: x * u, y: y * u, zoom: from + (to - from) * u) }
    }

    /// 一叠。hasDot：心的亮面旁边还有一小点。
    static func layers(_ c: SRGroundRGB, _ hi: SRGroundRGB, _ finish: Finish, isLight: Bool, hasDot: Bool = false) -> [Layer] {
        switch finish {
        case .look(.stardust): gemstone(c, hi, isLight, hasDot)
        case .look(.paper): paper(c, isLight)
        case .look(.survival): metal(c, hi, isLight)
        case .look(.cyber): lamp(c, hi)
        case .lit: [Layer(hi, alpha: isLight ? 0 : 0.3, halo: 4), Layer(isLight ? mix(c, white, 0.6) : mix(hi, white, 0.5))]
        }
    }
    static func stack(_ stat: DGStat, _ finish: Finish, isLight: Bool) -> [Layer] {
        let c = gem(stat)
        return layers(c.main, c.bright, finish, isLight: isLight, hasDot: stat == .hp)
    }

    /// 宝石：外沿深，光从右下的里面透出来，上半面一整片亮面。
    private static func gemstone(_ c: SRGroundRGB, _ hi: SRGroundRGB, _ isLight: Bool, _ hasDot: Bool) -> [Layer] {
        var out = isLight ? halo(black, 2.2, 0.24, 5, x: 0.2, y: 0.8) : halo(c, 4.2, 0.42, 8)
        out.append(Layer(mix(hi, white, 0.5), fill: .fade(mix(hi, white, 0.1))))
        out.append(Layer(mix(c, white, 0.1), fill: .fade(mix(c, black, 0.42)), x: 0.16, y: 0.24, zoom: 0.95))
        out += glow(hi, 1, 16, 0.84, 0.16, 1.1, 2.3)
        out += glow(white, 0.4, 8, 0.46, 0.1, 1.2, 2.7)
        out.append(Layer(white, alpha: 0.92, outline: .gleam))
        if hasDot { out.append(Layer(white, alpha: 0.95, outline: .dot)) }
        return out
    }
    /// 剪纸：一叠色纸，最上面一张干净的纯色，边上看得见厚度。
    private static func paper(_ c: SRGroundRGB, _ isLight: Bool) -> [Layer] {
        var out = halo(black, 3, isLight ? 0.3 : 0.5, 6, x: 0.5, y: 1.7)
        out += steps(8) { u in Layer(mix(c, black, 0.46 - u * 0.14), x: 0.5 * (1 - u), y: 1.15 * (1 - u) + 0.12) }
        out.append(Layer(mix(c, white, 0.42)))
        out.append(Layer(mix(c, white, 0.1), fill: .fade(mix(c, black, 0.07)), x: 0.1, y: 0.22, zoom: 0.965))
        return out
    }
    /// 金属：厚厚一块，侧面压在下面；面上天光、地平线、反光三段。
    private static func metal(_ c: SRGroundRGB, _ hi: SRGroundRGB, _ isLight: Bool) -> [Layer] {
        let m = mix(c, SRGroundRGB(hex: "#7a5a3c"), 0.1), edge = mix(hi, white, 0.75)
        var out = halo(black, 2.4, isLight ? 0.34 : 0.6, 5, x: 0.4, y: 1.7)
        out += steps(12) { u in Layer(mix(m, black, 0.74 - u * 0.2), x: 0.36 * (1 - u), y: 1.5 * (1 - u) + 0.1) }
        out.append(Layer(edge, fill: .ramp([Stop(0, edge), Stop(0.5, m), Stop(1, mix(m, black, 0.55))])))
        let face: [Stop] = [Stop(0, mix(m, white, 0.5)), Stop(0.4, mix(m, white, 0.06)), Stop(0.5, mix(m, black, 0.42)),
                            Stop(0.56, mix(m, black, 0.3)), Stop(0.86, mix(m, white, 0.2)), Stop(1, m)]
        out.append(Layer(m, fill: .ramp(face), x: 0.08, y: 0.14, zoom: 0.88))
        out.append(Layer(white, alpha: 0.5, outline: .chip(9.4, 9.6, 1.5)))
        out.append(Layer(black, alpha: 0.4, outline: .chip(14, 14.4, 1.3)))
        out.append(Layer(white, alpha: 0.34, outline: .chip(14.1, 14.75, 1.2)))
        return out
    }
    /// 灯：整块点亮，越往里越白，光往外晕开。
    private static func lamp(_ c: SRGroundRGB, _ hi: SRGroundRGB) -> [Layer] {
        halo(c, 4.2, 0.95, 8) + [Layer(c)] + steps(14) { u in Layer(mix(hi, white, u), alpha: 0.2, zoom: 0.96 - u * 0.66) }
    }

    /// 条里的一格：外面的光和影子不要，不然细缝会糊上；星尘、城市里面的亮压淡，不然看着像镶了边。
    static func cell(_ stat: DGStat, _ look: DGLook, isLight: Bool) -> [Layer] {
        stack(stat, .look(look), isLight: isLight).filter { $0.halo == 0 && $0.outline != .dot }.map { layer in
            guard look == .cyber || look == .stardust, layer.zoom != nil, let alpha = layer.alpha else { return layer }
            var dim = layer
            dim.alpha = alpha * 0.22
            return dim
        }
    }
    /// 把手：同一叠材质，颜色用这一套的字色。外面只留影子（城市那套留光），边上不留圈。
    static func handle(ink: String, look: DGLook, isLight: Bool) -> [Layer] {
        let c = SRGroundRGB(hex: ink), all = layers(c, isLight ? mix(c, white, 0.25) : white, .look(look), isLight: isLight)
        guard look != .cyber else { return all }
        return all.filter { $0.halo > 0 ? $0.color == black : $0.color != white && $0.outline == .body && ($0.zoom != nil || $0.x != 0 || $0.y != 0) }.map { layer in
            guard layer.fill != .flat else { return layer }
            var plain = layer
            if case .fade = layer.fill { plain.fill = .flat }
            plain.zoom = 1; plain.x = 0; plain.y = 0
            return plain
        }
    }

    // MARK: 轮廓

    /// 一种轮廓：中心在哪、放大多少才和别的一样大；wide、tall 是圆角块的几格宽、几格高；squeeze 把里面的小磨痕按宽窄收一收。
    struct Form: Equatable, Sendable {
        var x: Double, y: Double, fit: Double, squeeze: Double, wide = 0.0, tall = 0.0, radius = 0.0
        var stat: DGStat?
        /// 这一层横竖各缩多少。块是长的，按比例缩会一头厚一头薄，所以四边收进去一样多。
        func scale(_ layer: Layer) -> (x: Double, y: Double) {
            let z = layer.zoom ?? 1
            guard stat == nil else { return (z * fit, z * fit) }
            let less = SRSolidTone.long * (1 - z) * 0.5 * squeeze
            return (1 - less / wide, 1 - less / tall)
        }
    }
    /// 三样图形，24 格见方，轮廓照用 SRDuelStatShape。
    static func form(_ stat: DGStat) -> Form {
        switch stat {
        case .hp: Form(x: 12, y: 13.25, fit: long / 14.5, squeeze: 1, stat: .hp)
        case .stamina: Form(x: 12, y: 12, fit: long / 17.5, squeeze: 1, stat: .stamina)
        case .luck: Form(x: 12, y: 11.25, fit: long / 15.5, squeeze: 1, stat: .luck)
        }
    }
    /// 圆角的块，中心是 0。
    static func block(wide: Double, tall: Double, radius: Double) -> Form {
        Form(x: 0, y: 0, fit: 1, squeeze: min(1, wide / long), wide: wide, tall: tall, radius: radius, stat: nil)
    }
    /// 一层的轮廓怎么走。图形自己的那条是 nil：它在 SRDuelStatShape 里。
    static func outline(_ form: Form, _ layer: Layer) -> [Step]? {
        switch layer.outline {
        case .body: form.stat == nil ? blockSteps(form) : nil
        case .gleam: form.stat.map(gleam) ?? blockGleam(form)
        case .dot: dot
        case .chip(let x, let y, let l): chip(form, x, y, l)
        }
    }
    /// 一小块磨掉的漆：斜着的一条，两头尖。磨痕写在 24 格里；块的中心是 0，挪过去、收窄。
    private static func chip(_ form: Form, _ x: Double, _ y: Double, _ l: Double) -> [Step] {
        func at(_ a: Double, _ b: Double) -> (Double, Double) { form.stat == nil ? ((a - 12) * form.squeeze, (b - 12) * form.squeeze) : (a, b) }
        let a = at(x - l, y + l * 0.5), b = at(x + l * 0.2, y - l * 0.35), c = at(x + l, y - l * 0.55), d = at(x - l * 0.1, y + l * 0.15)
        return [.move(a.0, a.1), .line(b.0, b.1), .line(c.0, c.1), .line(d.0, d.1), .close]
    }
    private static func gleam(_ stat: DGStat) -> [Step] {
        switch stat {
        case .hp: [.move(5.9, 10.9), .curve(5.5, 8.5, 7, 6.7, 9, 6.9), .curve(10.6, 7.1, 10.7, 8.2, 9.5, 8.6), .curve(8.1, 9, 7.4, 9.8, 7.1, 11.1), .curve(6.9, 11.9, 6.1, 11.8, 5.9, 10.9), .close]
        case .stamina: [.move(12.7, 4.9), .line(6.9, 12.3), .line(9.3, 12.3), .line(11.7, 9.1), .close]
        case .luck: [.move(11.8, 5), .line(10, 9.4), .line(5.6, 9.75), .line(6.9, 10.9), .line(11, 10.4), .close]
        }
    }
    private static let dot: [Step] = [.move(6.6, 12.6), .curve(7.2, 12.6, 7.4, 13.5, 7, 13.7), .curve(6.5, 13.8, 6.1, 12.8, 6.6, 12.6), .close]

    private static func blockSteps(_ f: Form) -> [Step] {
        let l = -f.wide / 2, t = -f.tall / 2, right = f.wide / 2, foot = f.tall / 2, r = f.radius, q = r * 0.45
        return [.move(l + r, t), .line(right - r, t), .curve(right - q, t, right, t + q, right, t + r),
                .line(right, foot - r), .curve(right, foot - q, right - q, foot, right - r, foot),
                .line(l + r, foot), .curve(l + q, foot, l, foot - q, l, foot - r),
                .line(l, t + r), .curve(l, t + q, l + q, t, l + r, t), .close]
    }
    private static func blockGleam(_ f: Form) -> [Step] {
        let l = -f.wide / 2, t = -f.tall / 2, right = f.wide / 2, r = f.radius, g = f.squeeze * 0.6
        return [.move(l + r, t + g), .line(right - r, t + g), .line(right - r - g, t + g * 2.4), .line(l + r, t + g * 2.4), .close]
    }
}
