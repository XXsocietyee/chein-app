import CheinAssets
import SRCore
import SRSkins
import SwiftUI

/// 背景跟着阅读动。都不给就是一屏静止的位置。
struct BackdropPlace: Equatable {
    /// 第几章，街景按章换。
    var chapter = 0
    /// 往下读了多少点；这一章读到几成。
    var scrolled = 0.0, read = 0.0
    /// 手机倾斜，-1～1。
    var tilt = CGSize.zero
    /// 街景的署名。阅读页不挂，免得压住底下的「边走边听」，出发页必须挂。
    var credited = true
    /// 掷骰那一屏：只要这一套的底色，不垫街景。
    var isBare = false
}

/// 掷骰这一局里、清单（SRScenePictures）里有故事底的外观和配色，铺压暗的场景图，和掷骰那一屏是同一个地方；别处照旧。
/// 整屏背景：星尘的星空、纸本的五种纸、末世的五种天、城市的街。减弱动态时停住，减弱透明时只剩底色。
struct SkinBackdrop: View {
    let skin: Skin
    let reducedMotion: Bool
    var place = BackdropPlace()
    /// 上面盖着东西、不在前台：停在这一刻，回来从这一刻接着，不从头来。
    var isPaused = false
    @Environment(\.accessibilityReduceTransparency) private var solid
    @State private var plates: SkinPlates?
    @State private var stoppedAt: Double?
    @State private var away = 0.0
    #if canImport(UIKit)
    /// 只有掷骰这一局的总入口会给。普通主题的题面也用这个背景（StoryScreenBackdrop），那里没有它，一个像素都不变。
    @Environment(\.srEntrance) private var game
    @Environment(\.srHushed) private var isEntering
    #endif
    /// 最近画好的那一份。封面淡掉、故事页接上时直接用，云和纸纹不会先空一下。
    @MainActor private static var last: (key: Plate, plates: SkinPlates)?
    #if os(iOS)
    @StateObject private var lean = StoryCardTilt()
    private var tilt: CGSize { reducedMotion ? place.tilt : CGSize(width: lean.x, height: lean.y) }
    #else
    private var tilt: CGSize { place.tilt }
    #endif

    var body: some View {
        GeometryReader { box in
            let key = Plate(look: skin.look, palette: skin.palette, size: box.size), plates = self.plates ?? (Self.last?.key == key ? Self.last?.plates : nil)
            ZStack {
                Color(skin.ground)
                if !solid, hasScene { picture(box.size) } else if !solid {
                    switch skin.look {
                    case .cyber: SkinStreet(palette: skin.palette, chapter: place.chapter, moves: !reducedMotion, isPaused: isPaused || place.isBare)
                        .opacity(place.isBare ? 0 : 1).animation(reducedMotion ? nil : .easeInOut(duration: 0.4), value: place.isBare)
                    case .paper: PaperSheet(image: plates?.images.first, scrolled: place.scrolled, tilt: tilt, isLight: skin.isLight)
                    case .stardust, .survival: sky(plates)
                    }
                }
            }
            .task(id: key) {
                guard !solid, !hasScene, skin.look != .cyber, box.size.width > 0 else { return }
                if let last = Self.last, last.key == key { self.plates = last.plates; return }
                let skin = skin, w = box.size.width, h = box.size.height
                self.plates = nil
                let drawn = await Task.detached(priority: .userInitiated) { SkinPlates.draw(skin, width: w, height: h) }.value
                Self.last = (key, drawn)
                self.plates = drawn
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        #if canImport(UIKit)
        // 一进这一局就先把掷骰和故事的图存到手机里，不解
        .onAppear { if let worn, let all = SRScenePictures.scene(worn.look, worn.palette) { SRSceneStore.shared.early(all) } }
        #endif
        #if os(iOS)
        // 手机歪一点，星星、云、纸跟着挪一点；城市是一段片子，不挪
        .onChange(of: reducedMotion || isPaused || hasScene || skin.look == .cyber, initial: true) { _, still in still ? lean.stop() : lean.start() }
        .onDisappear { lean.stop() }
        #endif
        .onChange(of: isPaused, initial: true) { _, paused in
            let now = Date.timeIntervalSinceReferenceDate
            if paused { stoppedAt = now } else if let at = stoppedAt { away += now - at; stoppedAt = nil }
        }
        .overlay(alignment: .bottomTrailing) {
            if skin.look == .cyber, place.credited, !place.isBare, !solid, !hasScene {
                Text(verbatim: SkinScene.Street.credit)
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.trailing, 12)
                    .padding(.bottom, 8)
                    .allowsHitTesting(false)
            }
        }
    }

    #if canImport(UIKit)
    private var worn: (look: DGLook, palette: DGPalette)? {
        guard game != nil, let look = DGLook(rawValue: skin.look.rawValue), let palette = DGPalette(rawValue: skin.palette.rawValue) else { return nil }
        return (look, palette)
    }
    private var scene: SRScenePictures.Scene? { worn.flatMap { SRScenePictures.story($0.look, $0.palette) } }
    private var hasScene: Bool { scene != nil }
    /// 掷骰那一屏前面自己铺着地：这里只留底色，进场收尾时不透出别的图。
    @ViewBuilder private func picture(_ size: CGSize) -> some View {
        if let scene, size.width > 0 {
            SRScenePlate(scene: scene, part: .story, camera: DGCamera(width: size.width, height: size.height), still: reducedMotion, isOn: !place.isBare)
                .clipped()
                .opacity(place.isBare ? 0 : 1).animation(reducedMotion ? nil : .easeInOut(duration: 0.4), value: place.isBare)
                // 正文在滚、进场还在走，都不解图、不换图
                .onChange(of: place.scrolled) { _, _ in SRSceneStore.shared.busy() }
                .onChange(of: isEntering, initial: true) { _, on in SRSceneStore.shared.entrance(on) }
        }
    }
    #else
    private var hasScene: Bool { false }
    private func picture(_ size: CGSize) -> some View { EmptyView() }
    #endif

    private var leaned: BackdropPlace { var p = place; p.tilt = tilt; return p }

    private struct Plate: Hashable { var look: Look, palette: Palette, size: CGSize }

    private func sky(_ plates: SkinPlates?) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reducedMotion || isPaused)) { timeline in
            // 取余：时间戳太大，直接乘会丢小数
            let place = leaned, time = reducedMotion ? 0 : ((stoppedAt ?? timeline.date.timeIntervalSinceReferenceDate) - away).truncatingRemainder(dividingBy: 7200)
            Canvas(opaque: true) { context, size in
                let paint = SkyPaint(skin: skin, place: place, plates: plates?.images ?? [], w: size.width, h: size.height, time: time, still: reducedMotion)
                if let weather = SkinScene.weather(skin) { paint.weather(&context, weather) } else { paint.stars(&context) }
            }
        }
    }
}

/// 纸跟着字走：一张正、一张翻过来接着铺，接缝看不出来。
private struct PaperSheet: View {
    var image: CGImage?
    var scrolled: Double, tilt: CGSize, isLight: Bool

    var body: some View {
        Canvas { context, size in
            let edge = SkinPlates.margin
            if let image {
                let w = size.width + edge * 2, h = size.height + edge * 2, sheet = context.resolve(Image(decorative: image, scale: 1))
                let x = -edge - tilt.width * 4, from = (scrolled / h).rounded(.down)
                for k in [from - 1, from, from + 1] {
                    let y = k * h - scrolled - edge - tilt.height * 4
                    guard y < size.height, y + h > 0 else { continue }
                    context.drawLayer { layer in
                        if k.truncatingRemainder(dividingBy: 2) != 0 { layer.translateBy(x: x, y: y + h); layer.scaleBy(x: 1, y: -1) } else { layer.translateBy(x: x, y: y) }
                        layer.draw(sheet, in: CGRect(x: 0, y: 0, width: w, height: h))
                    }
                }
            }
            // 斜着打过来的一道光，跟着手机倾斜走
            let light = isLight ? Color.white.opacity(0.05) : Color(RGBA(0xFFF0C8)).opacity(0.03)
            let shine = Gradient(stops: [.init(color: light.opacity(0), location: 0), .init(color: light, location: min(0.95, max(0.05, 0.5 + tilt.width * 0.25))), .init(color: .black.opacity(0.04), location: 1)])
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(shine, startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
        }
    }
}

/// 街：先是这一章的那张图，能动就换成循环片。上面压暗，正中读字的一栏更暗，两边留着街。
private struct SkinStreet: View {
    var palette: Palette, chapter: Int, moves: Bool, isPaused = false

    var body: some View {
        let veil = SkinScene.Street.veil(palette), night = Color(RGBA(0x04060C))
        ZStack {
            CheinRemotePicture(url: SkinScene.Street.still(palette, chapter: chapter), exactPixels: false) { _ in Color.clear }
            if moves { StreetLoop(url: SkinScene.Street.loop(palette), isPaused: isPaused) }
            night.opacity(veil.all)
            LinearGradient(stops: [.init(color: night.opacity(0), location: 0), .init(color: night.opacity(veil.column), location: 0.14),
                                   .init(color: night.opacity(veil.column), location: 0.86), .init(color: night.opacity(0), location: 1)], startPoint: .leading, endPoint: .trailing)
            LinearGradient(stops: [.init(color: .black.opacity(0.4), location: 0), .init(color: .clear, location: 0.2),
                                   .init(color: .clear, location: 0.8), .init(color: .black.opacity(0.45), location: 1)], startPoint: .top, endPoint: .bottom)
        }
        .clipped()
    }
}

/// 一帧天。
private struct SkyPaint {
    var skin: Skin, place: BackdropPlace, plates: [CGImage]
    var w: Double, h: Double, time: Double, still: Bool
    private var all: Path { Path(CGRect(x: 0, y: 0, width: w, height: h)) }

    // MARK: 星尘

    func stars(_ c: inout GraphicsContext) {
        c.fill(all, with: .color(Color(skin.ground)))
        if let nebula = plates.first {
            c.drawLayer { layer in
                layer.opacity = 0.9
                layer.blendMode = skin.isLight ? .multiply : .plusLighter
                layer.translateBy(x: w / 2 - place.tilt.width * 7.5, y: h / 2 - place.tilt.height * 5 + place.read * 6)
                layer.rotate(by: .radians(sin(time * 0.004) * 0.3))
                layer.draw(Image(decorative: nebula, scale: 1), in: CGRect(x: -w * 0.7, y: -h * 0.7, width: w * 1.4, height: h * 1.4))
            }
        }
        let cold = Color(RGBA(skin.isLight ? 0x1E2230 : 0xEBF0FF)), warm = Color(RGBA(skin.isLight ? 0x503C1E : 0xFFE4C4))
        for i in 0..<SkinScene.starCount {
            guard let s = SkinScene.star(i, width: w, height: h, time: time, scrolled: place.scrolled, read: place.read, tiltX: place.tilt.width, tiltY: place.tilt.height) else { continue }
            c.fill(circle(s.x, s.y, s.radius), with: .color((s.isWarm ? warm : cold).opacity(s.alpha)))
        }
        if !still, let m = SkinScene.meteor(time: time) {
            let from = CGPoint(x: m.x * w - m.progress * 260, y: m.y * h + m.progress * 130), to = CGPoint(x: from.x + 120, y: from.y - 60)
            c.stroke(line([from, to]), with: .linearGradient(Gradient(colors: [cold.opacity(0.85 * (1 - m.progress)), cold.opacity(0)]), startPoint: from, endPoint: to), lineWidth: 1.2)
        }
    }

    // MARK: 末世

    func weather(_ c: inout GraphicsContext, _ wx: SkinScene.Weather) {
        c.fill(all, with: .linearGradient(Gradient(colors: wx.sky.map { Color($0) }), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        if wx.hasSun { sun(&c) }
        if wx.hasHaze { haze(&c) }
        for (i, bank) in plates.enumerated() where wx.cloud != nil { drift(&c, bank, speed: i == 0 ? 4 : 9, tilt: i == 0 ? 12 : 22, y: Double(i) * 14 - 24 - place.tilt.height * 4) }
        // 顶栏那一条压一层，云再亮标题也看得清
        let band = wx.hasHaze ? Color(RGBA(0xF4F2EC)).opacity(0.2) : Color(RGBA(0x0E1622)).opacity(0.16)
        c.fill(Path(CGRect(x: 0, y: 0, width: w, height: h * 0.42)), with: .linearGradient(Gradient(colors: [band, band.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.42)))
        if wx.hasBolt, !still { thunder(&c) }
        rain(&c, wx)
        snow(&c, wx.flakes)
        if wx.hasSun { wind(&c) }
        let veil = Color(wx.veil)
        c.fill(all, with: .linearGradient(Gradient(stops: [.init(color: veil.opacity(0), location: 0), .init(color: veil.opacity(0.35), location: 0.2),
                                                           .init(color: veil, location: 0.4), .init(color: veil, location: 1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
    }

    private func drift(_ c: inout GraphicsContext, _ image: CGImage, speed: Double, tilt: Double, y: Double) {
        let span = Double(image.width), x = -SkinScene.wrap(time * speed + place.tilt.width * tilt, span), picture = c.resolve(Image(decorative: image, scale: 1))
        for at in [x, x + span] where at < w { c.draw(picture, in: CGRect(x: at, y: y, width: span, height: Double(image.height))) }
    }

    private func sun(_ c: inout GraphicsContext) {
        let at = CGPoint(x: w * 0.84 - place.tilt.width * 10, y: h * 0.075 - place.tilt.height * 8)
        glow(&c, at, w * 0.75, [(0, 0xFFFFFF, 1), (0.07, 0xFFFDF6, 0.95), (0.16, 0xECF2FF, 0.5), (0.45, 0xC8DCFF, 0.14), (1, 0xC8DCFF, 0)])
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.translateBy(x: at.x, y: at.y)
            layer.rotate(by: .radians(time * 0.02))
            for k in 0..<10 {
                let l = k % 2 == 0 ? 95.0 : 60.0, light = Color(RGBA(0xFFFAEB))
                var ray = Path()
                ray.move(to: CGPoint(x: 0, y: -14)); ray.addQuadCurve(to: CGPoint(x: l, y: 0), control: CGPoint(x: l / 2, y: -2))
                ray.addQuadCurve(to: CGPoint(x: 0, y: 14), control: CGPoint(x: l / 2, y: 2))
                layer.fill(ray, with: .linearGradient(Gradient(colors: [light.opacity(0.055), light.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: l, y: 0)))
                layer.rotate(by: .degrees(36))
            }
        }
        // 日晕，和两个镜头里的光斑
        glow(&c, at, w * 0.58 * 1.06, [(0, 0x78AAFF, 0), (0.811, 0x78AAFF, 0), (0.877, 0x96BEFF, 0.10), (0.915, 0xAAE6C8, 0.09), (0.947, 0xFFE6AA, 0.11), (0.974, 0xFFBEA0, 0.08), (1, 0xFFBEA0, 0)])
        for (far, r, hex, alpha) in [(0.78, 22.0, UInt32(0xD2E2FF), 0.16), (1.25, 9.0, UInt32(0xFFEBC8), 0.14)] {
            glow(&c, CGPoint(x: at.x + (w * 0.5 - at.x) * far, y: at.y + (h * 0.32 - at.y) * far), r, [(0, hex, alpha), (0.8, hex, alpha * 0.75), (1, hex, 0)])
        }
    }

    private func haze(_ c: inout GraphicsContext) {
        glow(&c, CGPoint(x: w * 0.55, y: h * 0.16), w * 0.5, [(0, 0xFDF7DD, 0.9), (0.35, 0xFDF7DD, 0.35), (1, 0xFDF7DD, 0)])
        if let mist = plates.first { drift(&c, mist, speed: 6, tilt: 0, y: 0) }
    }

    private func thunder(_ c: inout GraphicsContext) {
        // 没打下来的时候，远处的云里也一闪一闪
        let slot = Int(time / 1.3), since = time - Double(slot) * 1.3
        if since < 0.22, SkinScene.chance(slot + 90000) < 0.7 {
            glow(&c, CGPoint(x: w * SkinScene.chance(slot + 91000), y: h * 0.12), w * 0.7, [(0, 0xAAB9FF, 0.28 * (1 - since / 0.22)), (1, 0xAAB9FF, 0)])
        }
        guard let hit = SkinScene.strike(time: time) else { return }
        c.fill(all, with: .color(Color(RGBA(0xCDD6FF)).opacity(0.42 * hit.level)))
        c.drawLayer { layer in
            layer.addFilter(.shadow(color: Color(RGBA(0xBECDFF)), radius: 14))
            for (i, path) in SkinScene.bolt(hit.bolt, width: w, height: h).enumerated() {
                layer.stroke(line(path.map { CGPoint(x: $0.x, y: $0.y) }), with: .color(.white.opacity(hit.level)), style: StrokeStyle(lineWidth: i == 0 ? 3 : 1.4, lineCap: .round, lineJoin: .round))
            }
        }
    }

    private func rain(_ c: inout GraphicsContext, _ wx: SkinScene.Weather) {
        for i in 0..<wx.drops {
            let z = pow(SkinScene.chance(i), 2.2), speed = wx.isLight ? 380 + z * 520 : 620 + z * 1000, long = wx.isLight ? 9 + z * 22 : 18 + z * 60
            let fallen = SkinScene.wrap(SkinScene.chance(i + 1000) * h + time * speed, h + 100), y = fallen - 60
            let x = SkinScene.wrap(SkinScene.chance(i + 2000) * w * 1.5 - fallen * wx.slant, w * 1.5)
            c.stroke(line([CGPoint(x: x, y: y), CGPoint(x: x + long * wx.slant, y: y - long)]), with: .color(Color(RGBA(0xE1E9F2)).opacity(0.12 + z * 0.22)), lineWidth: wx.isLight ? 0.5 + z * 0.6 : 0.7 + z * 1.3)
        }
    }

    private func snow(_ c: inout GraphicsContext, _ count: Int) {
        for i in 0..<count {
            let z = pow(SkinScene.chance(i), 1.8), y = SkinScene.wrap(SkinScene.chance(i + 1000) * h + time * (18 + z * 60), h + 24) - 12
            let x = SkinScene.chance(i + 2000) * w - cos(time * 0.7 + SkinScene.chance(i + 3000) * 6.28) * (6 + z * 18) / 0.7
            let r = z < 0.55 ? 1 + z * 2.4 : z < 0.9 ? 2.6 + (z - 0.55) * 9 : 6 + (z - 0.9) * 70
            if z > 0.55 { glow(&c, CGPoint(x: x, y: y), r, [(0, 0xFFFFFF, z > 0.9 ? 0.55 : 0.8), (1, 0xFFFFFF, 0)]) } else { c.fill(circle(x, y, r), with: .color(.white.opacity(0.55 + z * 0.4))) }
        }
    }

    /// 晴天的风：几缕气流、阳光里的浮尘、七片叶子。
    private func wind(_ c: inout GraphicsContext) {
        for i in 0..<6 {
            let long = 160 + SkinScene.chance(i) * 260, x = SkinScene.wrap(SkinScene.chance(i + 100) * w * 2 + time * (160 + SkinScene.chance(i + 200) * 200), w * 2 + long) - long
            let y = h * (0.12 + SkinScene.chance(i + 300) * 0.7) + sin(time * 0.8 + Double(i)) * 6, alpha = 0.08 + SkinScene.chance(i + 400) * 0.08
            var air = Path()
            air.move(to: CGPoint(x: x, y: y)); air.addCurve(to: CGPoint(x: x + long, y: y - 2), control1: CGPoint(x: x + long * 0.3, y: y - 8), control2: CGPoint(x: x + long * 0.6, y: y + 8))
            c.stroke(air, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(alpha), .white.opacity(0)]), startPoint: CGPoint(x: x, y: y), endPoint: CGPoint(x: x + long, y: y)), lineWidth: 1.2)
        }
        for i in 0..<46 {
            let z = SkinScene.chance(i + 500), turn = SkinScene.chance(i + 800) * 6.28, x = SkinScene.wrap(SkinScene.chance(i + 600) * w + time * (24 + z * 50), w + 12) - 6
            let y = SkinScene.wrap(SkinScene.chance(i + 700) * h - time * 3, h + 12) - 6 - cos(time * 1.3 + turn) * 6
            c.fill(circle(x, y, 0.6 + z * 1.2), with: .color(Color(RGBA(0xFFFCEC)).opacity((0.25 + 0.45 * z) * (0.6 + 0.4 * sin(time * 3 + turn)))))
        }
        for i in 0..<7 {
            let turn = SkinScene.chance(i + 900) * 6.28, spin = turn + time * 4, size = 4 + SkinScene.chance(i + 1100) * 5
            let x = SkinScene.wrap(SkinScene.chance(i + 1200) * w + time * (70 + SkinScene.chance(i + 1300) * 110), w + 60) - 30
            let y = SkinScene.wrap(SkinScene.chance(i + 1400) * h + time * 14, h + 40) - 20 - cos(time * 2.6 + turn) * 11
            c.drawLayer { leaf in
                leaf.translateBy(x: x, y: y); leaf.rotate(by: .radians(spin)); leaf.scaleBy(x: 1, y: abs(cos(spin * 0.7)) * 0.6 + 0.2)
                leaf.fill(Path(ellipseIn: CGRect(x: -size, y: -size * 0.42, width: size * 2, height: size * 0.84)), with: .color(Color(RGBA(0xD6AA5C)).opacity(0.75)))
            }
        }
    }

    // MARK: 画法

    private func glow(_ c: inout GraphicsContext, _ at: CGPoint, _ radius: Double, _ stops: [(Double, UInt32, Double)]) {
        c.fill(circle(at.x, at.y, radius), with: .radialGradient(Gradient(stops: stops.map { .init(color: Color(RGBA($0.1, $0.2)), location: $0.0) }), center: at, startRadius: 0, endRadius: radius))
    }
    private func circle(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
    private func line(_ points: [CGPoint]) -> Path { Path { $0.addLines(points) } }
}

#Preview("二十套") {
    ScrollView {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
            ForEach(Look.allCases, id: \.self) { look in
                ForEach(Palette.allCases, id: \.self) { palette in
                    let skin = Skin.of(look, palette)
                    VStack(spacing: 6) {
                        Text("失物").font(SkinFont.title(24))
                        Text("带子").font(SkinFont.body(look, 14))
                        Text("20").foregroundStyle(Color(skin.die.number)).padding(6).background(Color(skin.die.body), in: Circle())
                    }
                    .foregroundStyle(Color(skin.ink))
                    .frame(maxWidth: .infinity, minHeight: 150)
                    .background { SkinBackdrop(skin: skin, reducedMotion: true) }
                    .clipped()
                }
            }
        }
    }
}

#Preview("雷暴") { SkinBackdrop(skin: .of(.survival, .standard), reducedMotion: false) }
