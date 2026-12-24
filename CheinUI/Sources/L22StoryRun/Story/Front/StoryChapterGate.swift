import CheinAssets
import CheinDesign
import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 章节封面（chapterGate）：星尘转三角锥，纸本写章号盖印，末世在雾上写字，城市用点拼数字。
/// 演的时候点一下就直接到最后。`advances` 是第一章：没有按钮，停一会儿自己接着走，点一下提前；旁白、切换控制、特大字还是留着按钮。
/// 点「开始阅读」立刻回调 `onOpen`，自己再用 `StoryGateTimeline.leave` 秒淡出，主机等它淡完再拿掉。
public struct StoryChapterGate: View {
    private let chapter: StoryChapter
    private let stopCount: Int
    private let images: [URL]
    private let topicTitle: String, summary: String
    private let advances: Bool, isTitleAway: Bool, isHeld: Bool
    private let onEvent: ((StoryEvent) -> Void)?, onTitle: ((CGRect) -> Void)?
    private let onOpen: () -> Void

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 27
    @ScaledMetric(relativeTo: .footnote) private var typeScale: CGFloat = 1
    @State private var start = Date.now
    @State private var skippedAt: Double?
    @State private var entered = false
    @State private var captioned = false
    @State private var settled = false
    @State private var leaving = false
    @State private var faces: [Int: CGImage] = [:]
    @State private var dust = StoryGateDustBox()
    /// 头一行字的上沿离这一屏顶多远；没量到以前不压。
    @State private var wordsTop: Double?

    /// `onTitle` 报章名在屏幕哪里；`isTitleAway` 是主机已经接过去带着走了，这里就不再画；`isHeld` 是主机还没排好底下那一页，先别淡。
    /// `images` 按章的顺序放，第一张同时当封面兜底。`topicTitle` 刻在纸本的印上，不给就刻章名。
    public init(chapter: StoryChapter, stopCount: Int, images: [URL], topicTitle: String = "", summary: String = "", advances: Bool = false, isTitleAway: Bool = false, isHeld: Bool = false,
                onEvent: ((StoryEvent) -> Void)? = nil, onTitle: ((CGRect) -> Void)? = nil, onOpen: @escaping () -> Void) {
        self.chapter = chapter; self.stopCount = stopCount; self.images = images
        self.topicTitle = topicTitle; self.summary = summary; self.onEvent = onEvent; self.onOpen = onOpen
        self.advances = advances; self.isTitleAway = isTitleAway; self.isHeld = isHeld; self.onTitle = onTitle
    }

    private var goesOn: Bool { advances && !voiceOver && !switchControl && !typeSize.isAccessibilitySize }
    private var index: Int { max(0, chapter.number - 1) }
    private var glyphs: [String] { StoryGateBrush.glyphs(chapter.number, english: lang == .en) }
    private var timeline: StoryGateTimeline {
        let count: Int
        switch skin.look {
        case .stardust: count = 1
        case .paper: count = glyphs.count
        case .survival: count = String(chapter.number).count
        case .cyber: count = StoryGateDots.digits(chapter.number).count
        }
        return StoryGateTimeline(look: skin.look, chapterIndex: index, glyphs: count,
                                 writing: skin.look == .survival ? StoryGateDigits.of(chapter.number).writing : nil)
    }
    /// 三角锥停下来以后还在慢慢晃，其余画完就不再刷新。
    private var still: Bool { reduceMotion || (settled && skin.look != .stardust) }

    public var body: some View {
        GeometryReader { geometry in
            let layout = StoryGateLayout(width: geometry.size.width, height: geometry.size.height, largeType: typeSize.isAccessibilitySize)
            ZStack(alignment: .bottom) {
                art(layout, insets: geometry.safeAreaInsets)
                veil(layout, height: geometry.size.height, insets: geometry.safeAreaInsets)
                caption(layout)
            }
            .coordinateSpace(name: Self.space)
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .bottom)
        }
        .background { SkinBackdrop(skin: skin.base, reducedMotion: reduceMotion, place: BackdropPlace(chapter: index)) }
        .contentShape(Rectangle())
        .onTapGesture { if !captioned { skip() } else if goesOn { open() } }  // 验收放行 S16：点一下跳过过场，过场自己会走完
        .opacity(leaving && !isHeld ? 0 : entered ? 1 : 0)
        .animation(leaving ? StoryGateTimeline.ease.animation(reduceMotion ? 0.2 : StoryGateTimeline.leave) : nil, value: leaving && !isHeld)
        .allowsHitTesting(!leaving)
        .onAppear(perform: begin)
        .task { await play() }
        .task(id: images) { await load() }
        .task(id: goesOn && captioned) {
            guard goesOn, captioned else { return }
            let line = timeline, rest = skippedAt == nil && !reduceMotion ? line.openAt - line.caption : StoryGateTimeline.stay
            guard (try? await Task.sleep(for: .seconds(rest))) != nil else { return }
            open()
        }
        .accessibilityIdentifier("story.gate")
    }

    // MARK: 节奏

    private func begin() {
        start = .now
        if reduceMotion { entered = true; captioned = true; settled = true } else {
            withAnimation(StoryGateTimeline.ease.animation(StoryGateTimeline.enter)) { entered = true }
        }
    }

    private func play() async {
        guard !reduceMotion else { return }
        let line = timeline
        var past = 0.0
        if let seal = line.sealStart, hasSeal {
            guard await wait(until: seal, &past) else { return }
            onEvent?(.feel("seal"))
        }
        guard await wait(until: line.caption, &past) else { return }
        captioned = true
        guard await wait(until: line.end, &past) else { return }
        settled = true
    }

    /// 等到那一刻；中途跳过了就不用再等。
    private func wait(until time: Double, _ past: inout Double) async -> Bool {
        do { try await Task.sleep(for: .seconds(max(0, time - past))) } catch { return false }
        past = time
        return skippedAt == nil
    }

    private func skip() {
        skippedAt = Date.now.timeIntervalSince(start)
        captioned = true
        // 字还要浮上来；画停在最后一刻，不用再刷新。
        settled = true
    }

    private func open() {
        guard !leaving else { return }
        leaving = true
        onOpen()
    }

    private func load() async {
        guard skin.look == .stardust else { return }
        for (slot, number) in StoryPyramid.slots(chapterIndex: index) {
            guard let url = StoryPyramid.image(number, in: images) else { continue }
            let picture = await CheinImagePipeline.shared.image(.remote(url), points: CGSize(width: 250, height: 270), scale: displayScale)
            if Task.isCancelled { return }
            if let picture { faces[slot] = picture }
        }
    }

    // MARK: 画

    private var hasSeal: Bool { !StoryGateBrush.sealText(topic: topicTitle, chapter: chapter.name).isEmpty }

    private func art(_ layout: StoryGateLayout, insets: EdgeInsets) -> some View {
        let line = timeline
        let brush = StoryGateArt(line: line, layout: layout, skin: skin, number: chapter.number, index: index, glyphs: glyphs,
                                 seal: StoryGateBrush.sealText(topic: topicTitle, chapter: chapter.name), faces: faces,
                                 digits: skin.look == .survival ? StoryGateDigits.of(chapter.number) : nil, dust: reduceMotion ? nil : dust)
        return TimelineView(.animation(minimumInterval: nil, paused: still)) { frame in
            let elapsed = max(0, frame.date.timeIntervalSince(start))
            let time = line.clock(elapsed: elapsed, skipped: reduceMotion || skippedAt != nil || settled)
            let sway = reduceMotion ? 0 : elapsed - (skippedAt ?? line.beats.last?.end ?? 0)
            Canvas { context, size in
                brush.draw(&context, size: size, top: insets.top, time: time, elapsed: elapsed, sway: sway)
            }
        }
        .padding(.top, -insets.top)
        .padding(.bottom, -insets.bottom)
        .accessibilityHidden(true)
    }

    private static let space = "story.gate"

    /// 字底下压暗的那一层：图再花，章名和「第几章 · 几站」也看得清。字滚上去时最高只到写字那块的顶。
    @ViewBuilder private func veil(_ layout: StoryGateLayout, height: Double, insets: EdgeInsets) -> some View {
        if let wordsTop {
            let veil = StoryGateVeil(skin.base), color = Color(veil.color), top = max(wordsTop, height - layout.captionHeight - StoryGateLayout.bottom) - StoryGateVeil.gap
            VStack(spacing: 0) {
                LinearGradient(colors: veil.stops().map { color.opacity($0) }, startPoint: .top, endPoint: .bottom).frame(height: StoryGateVeil.fade)
                color.opacity(veil.amount)
            }
            .frame(height: max(StoryGateVeil.fade, height - top + StoryGateVeil.fade + Double(insets.bottom)))
            .padding(.bottom, -insets.bottom)
            .opacity(captioned ? 1 : 0)
            .animation(reduceMotion ? nil : StoryGateTimeline.ease.animation(StoryGateTimeline.captionLength), value: captioned)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func caption(_ layout: StoryGateLayout) -> some View {
        VStack(spacing: summary.isEmpty ? 12 : 27) {
            GeometryReader { room in
                ScrollView {
                    VStack(spacing: 0) {
                        item(0) {
                            Text(StoryFrontText.gateKicker(chapter.number, stops: stopCount).text(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .tracking(2.88)
                                .foregroundStyle(soft)
                        }
                        if !StoryFrontText.clean(chapter.name).isEmpty {
                            item(1) {
                                Text(chapter.name)
                                    .font(skin.title(titleSize, weight: .bold))
                                    .tracking(skin.look == .cyber ? 0.27 : 0)
                                    .foregroundStyle(skin.look == .survival ? StoryPaint.light : skin.ink)
                                    .accessibilityAddTraits(.isHeader)
                                    .opacity(isTitleAway ? 0 : 1)
                                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onTitle?($0) }
                                    .padding(.top, 14)
                            }
                        }
                        if !summary.isEmpty {
                            item(2) {
                                Text(summary)
                                    .font(skin.title(13.5 * typeScale, weight: .regular))
                                    .lineSpacing(6.8)
                                    .foregroundStyle(soft)
                                    .frame(maxWidth: typeSize.isAccessibilitySize ? nil : 300)
                                    .padding(.top, 15)
                            }
                        }
                    }
                    .shadow(color: StoryPaint.dark.opacity(shade), radius: 8, y: 1)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: Double.self) { Double($0.frame(in: .named(Self.space)).minY) } action: { wordsTop = $0 }
                    .frame(maxWidth: .infinity, minHeight: room.size.height, alignment: .bottom)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            item(3) {
                StoryFrontButton(label: CheinCopy(zh: "开始阅读", en: "Start reading").text(lang), primary: true, face: .gate, ready: captioned, action: open)
                    .accessibilityIdentifier("story.gate.open")
            }
            // 不放按钮时位置照样留着，字不往下掉
            .opacity(goesOn ? 0 : 1)
            .accessibilityHidden(goesOn)
        }
        .padding(.horizontal, StoryGateLayout.side)
        .padding(.bottom, StoryGateLayout.bottom)
        .frame(height: layout.captionHeight + StoryGateLayout.bottom)
        // 还没轮到字的时候，点哪里都是跳过。
        .allowsHitTesting(captioned && !goesOn)
    }

    /// 末世的字在暗的雾上，一律白字；其余用主题的次要色。
    private var soft: Color { skin.look == .survival ? StoryPaint.light.opacity(0.8) : skin.mute }

    /// 字后面的影子，纸本没有。
    private var shade: Double {
        switch skin.look {
        case .stardust: skin.isLight ? 0 : 0.35
        case .paper: 0
        case .survival: 0.55
        case .cyber: 0.6
        }
    }

    private func item(_ order: Int, @ViewBuilder content: () -> some View) -> some View {
        content()
            .opacity(captioned ? 1 : 0)
            .animation(reduceMotion ? nil : StoryGateTimeline.ease.animation(StoryGateTimeline.captionLength)
                .delay(StoryGateTimeline.captionDelays[order]), value: captioned)
            .offset(y: captioned ? 0 : 14)
            .animation(reduceMotion ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: StoryGateTimeline.captionLength)
                .delay(StoryGateTimeline.captionDelays[order]), value: captioned)
    }
}

/// 星尘的粒子要一步一步算，放在引用里，重画时接着算。
final class StoryGateDustBox {
    var dust: StoryGateDust?
}

/// 一帧封面。时间和几何都来自 Logic，这里只负责画。
struct StoryGateArt {
    let line: StoryGateTimeline, layout: StoryGateLayout, skin: StorySkin
    let number: Int, index: Int, glyphs: [String], seal: [String]
    let faces: [Int: CGImage]
    let digits: StoryGateDigits?
    let dust: StoryGateDustBox?

    func draw(_ context: inout GraphicsContext, size: CGSize, top: CGFloat, time: Double, elapsed: Double, sway: Double) {
        let stage = CGRect(x: (size.width - layout.stageWidth) / 2, y: top + layout.stageTop + layout.lift(line.look), width: layout.stageWidth, height: layout.stageHeight)
        switch line.look {
        case .stardust:
            specks(context, size, stage, elapsed)
            pyramid(context, stage, time, sway)
        case .paper: brush(context, stage, time)
        case .survival: fog(context, size, stage, time)
        case .cyber: dots(context, size, stage, time)
        }
    }

    // MARK: 星尘

    private func specks(_ context: GraphicsContext, _ size: CGSize, _ stage: CGRect, _ elapsed: Double) {
        guard let dust, size.width > 0 else { return }
        let unit = size.width / StoryGateDust.width
        var cloud = dust.dust ?? StoryGateDust(chapterIndex: index, centre: StoryGatePoint(stage.midX / unit, stage.midY / unit))
        cloud.advance(to: elapsed)
        dust.dust = cloud
        for mote in cloud.motes where mote.alpha > 0 {
            context.fill(circle(mote.x * unit, mote.y * unit, mote.size * unit), with: .color(skin.ink.opacity(mote.alpha)))
        }
    }

    private func pyramid(_ context: GraphicsContext, _ stage: CGRect, _ time: Double, _ sway: Double) {
        let cone = StoryPyramid(edge: layout.pyramidEdge), beat = line.beats[0].progress(time)
        var context = context
        if index == 0 {
            let rise = StoryFrontCurve(0.2, 0.8, 0.2, 1).at(beat)
            context.opacity = rise
            context.translateBy(x: stage.midX, y: stage.midY + 30 * (1 - rise))
            context.scaleBy(x: 0.9 + 0.1 * rise, y: 0.9 + 0.1 * rise)
            context.translateBy(x: -stage.midX, y: -stage.midY)
        }
        context.translateBy(x: stage.midX - cone.edge / 2, y: stage.midY - cone.drawnHeight / 2)
        let rotation = StoryPyramid.rotation(chapterIndex: index, progress: beat) + StoryPyramid.sway(sway)
        for face in cone.faces(rotation: rotation) where face.visible { side(context, face, cone) }
    }

    /// 贴图只按三个角摆（仿射），面里没有近大远小；边长 250、视距 1100，看不出来。
    private func side(_ context: GraphicsContext, _ face: StoryPyramid.Face, _ cone: StoryPyramid) {
        let w = cone.edge, h = cone.slant, a = face.corners[0], b = face.corners[1], c = face.corners[2]
        let ax = (b.x - c.x) / w, ay = (b.y - c.y) / w, dx = ((b.x + c.x) / 2 - a.x) / h, dy = ((b.y + c.y) / 2 - a.y) / h
        var context = context
        context.concatenate(CGAffineTransform(a: ax, b: ay, c: dx, d: dy, tx: a.x - ax * w / 2, ty: a.y - ay * w / 2))
        let whole = triangle(CGPoint(x: w / 2, y: 0), CGPoint(x: w, y: h), CGPoint(x: 0, y: h))
        context.clip(to: whole)
        context.fill(whole, with: .color(skin.ground))
        context.fill(whole, with: .color(skin.ink.opacity(0.08)))
        if let picture = faces[face.slot] {
            let wide = CGFloat(picture.width), tall = CGFloat(picture.height), k = max(w / wide, h / tall)
            context.draw(Image(decorative: picture, scale: 1), in: CGRect(x: (w - wide * k) / 2, y: (h - tall * k) / 2, width: wide * k, height: tall * k))
        }
        context.fill(whole, with: .linearGradient(Gradient(colors: [skin.ground.opacity(0.2 * face.shade), skin.ground.opacity(face.shade)]),
                                                  startPoint: CGPoint(x: 0, y: h * 0.45), endPoint: CGPoint(x: w, y: h * 0.6)))
        context.fill(whole, with: .linearGradient(Gradient(colors: [skin.ink.opacity(0.16), skin.ink.opacity(0)]),
                                                  startPoint: CGPoint(x: w * 0.3, y: 0), endPoint: CGPoint(x: w * 0.45, y: h * 0.45)))
        context.stroke(triangle(CGPoint(x: w * 0.5, y: h * 0.09), CGPoint(x: w * 0.92, y: h * 0.94), CGPoint(x: w * 0.08, y: h * 0.94)),
                       with: .color(skin.ink.opacity(0.55)), lineWidth: 0.6)
    }

    // MARK: 城市

    private func dots(_ context: GraphicsContext, _ size: CGSize, _ stage: CGRect, _ time: Double) {
        // 街上先压一层，中间深、四边浅，点阵才看得清（.gate__scrim）。
        var scrim = context
        let wide = size.width * 1.2, flat = size.height * 0.7 / max(1, wide)
        scrim.translateBy(x: size.width / 2, y: size.height * 0.45)
        scrim.scaleBy(x: 1, y: flat)
        scrim.fill(Path(CGRect(x: -size.width / 2, y: -size.height * 0.45 / flat, width: size.width, height: size.height / flat)),
                   with: .radialGradient(Gradient(colors: [StoryPaint.dark.opacity(0.55), StoryPaint.dark.opacity(0.25)]), center: .zero, startRadius: 0, endRadius: wide))
        let board = StoryGateDots(number: number, width: stage.width, height: stage.height)
        var context = context
        context.translateBy(x: stage.minX, y: stage.minY)
        for spot in board.ghost { context.fill(circle(spot.x, spot.y, board.cell * 0.36), with: .color(skin.ink.opacity(0.07))) }
        var landed = Path()
        for dot in board.lit {
            let alpha = dot.alpha(time), at = dot.position(time)
            if alpha >= 1 { landed.addPath(circle(at.x, at.y, board.cell * 0.38)) } else if alpha > 0 {
                context.fill(circle(at.x, at.y, board.cell * 0.38), with: .color(skin.accent.opacity(alpha)))
            }
        }
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: skin.accent, radius: 5))
            layer.fill(landed, with: .color(skin.accent))
        }
    }

    // MARK: 纸本

    private func brush(_ context: GraphicsContext, _ stage: CGRect, _ time: Double) {
        let place = StoryGateBrush.layout(count: glyphs.count, hasSeal: !seal.isEmpty, width: stage.width, height: stage.height)
        for (order, glyph) in glyphs.enumerated() {
            let written = StoryGateBrush.curve.at(line.beats[order].progress(time))
            guard written > 0 else { continue }
            let box = CGRect(x: stage.minX + place.origins[order].x, y: stage.minY + place.origins[order].y, width: place.glyph, height: place.glyph).insetBy(dx: -4, dy: -4)
            var pen = context
            if written < 1 {
                // 从上往下显出来，边上是软的。
                let edge = written * 1.15
                pen.clipToLayer { mask in
                    mask.fill(Path(box), with: .linearGradient(Gradient(stops: [.init(color: .black, location: max(0, edge - 0.15)), .init(color: .clear, location: min(1, edge))]),
                                                               startPoint: CGPoint(x: box.midX, y: box.minY), endPoint: CGPoint(x: box.midX, y: box.maxY)))
                }
            }
            pen.draw(Text(glyph).font(skin.brush(place.glyph)).foregroundStyle(skin.ink), at: CGPoint(x: box.midX, y: box.midY))
        }
        guard !seal.isEmpty, let beat = line.beats.last else { return }
        let press = StoryGateBrush.press(beat.progress(time))
        guard press.opacity > 0 else { return }
        stamp(context, CGPoint(x: stage.minX + place.sealOrigin.x + place.seal / 2, y: stage.minY + place.sealOrigin.y + place.seal / 2), place.seal, press)
    }

    private func stamp(_ context: GraphicsContext, _ centre: CGPoint, _ side: Double, _ press: (scale: Double, degrees: Double, opacity: Double)) {
        var context = context
        context.opacity = press.opacity
        context.translateBy(x: centre.x, y: centre.y)
        context.rotate(by: .degrees(press.degrees))
        context.scaleBy(x: press.scale, y: press.scale)
        context.translateBy(x: -side / 2, y: -side / 2)
        let shape = StoryGateBrush.sealShape(), cells = StoryGateBrush.sealCells(seal.count)
        context.drawLayer { layer in
            var block = Path()
            block.addLines(shape.edge.map { CGPoint(x: $0.x * side, y: $0.y * side) })
            block.closeSubpath()
            layer.fill(block, with: .color(CheinColor.sealInk))
            // 字、边框、缺口都是从印泥里挖掉的，露出后面的纸。
            layer.blendMode = .destinationOut
            let size = side * 0.76 / (seal.count > 2 ? 2 : Double(max(1, seal.count))) * 0.92
            for (order, glyph) in seal.enumerated() {
                layer.draw(Text(glyph).font(skin.brush(min(size, side * 0.5), weight: .black)).foregroundStyle(.black), at: CGPoint(x: cells[order].x * side, y: cells[order].y * side))  // 验收放行 S04：从印泥里挖掉的形状，黑色不会显示
            }
            layer.stroke(Path(CGRect(x: side * 0.114, y: side * 0.114, width: side * 0.772, height: side * 0.772)), with: .color(.black), lineWidth: side * 0.025)
            for gap in shape.gaps { layer.fill(circle(gap.at.x * side, gap.at.y * side, gap.radius * side), with: .color(.black)) }
            let worn = CGPoint(x: side * 0.9, y: side * 0.9)
            layer.fill(Path(CGRect(x: 0, y: 0, width: side, height: side)), with: .radialGradient(Gradient(colors: [.black.opacity(0.55), .clear]), center: worn, startRadius: 0, endRadius: side * 0.5))  // 验收放行 S04：同上
        }
    }

    // MARK: 末世

    private func fog(_ context: GraphicsContext, _ size: CGSize, _ stage: CGRect, _ time: Double) {
        let wiped = line.beats[0].progress(time), whole = Path(CGRect(origin: .zero, size: size))
        context.fill(whole, with: .color(StoryPaint.dark.opacity(0.4)))
        var veil = context
        veil.opacity = StoryGateFog.opacity(clear: line.beats[1].progress(time))
        // 这种天自己的颜色，不是磨砂玻璃。
        let sky = (SkinScene.weather(skin.base)?.sky ?? [skin.base.ground]).map { Color($0).opacity(0.9) }
        veil.fill(whole, with: .linearGradient(Gradient(colors: sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        if wiped > 0, let digits, digits.height > 0 {
            let brush = StoryGateFog.radius, tall = Double(stage.height) / (digits.height + brush * 2), wide = Double(stage.width) / (digits.width + brush * 2)
            let k: Double = min(1, tall, wide)
            let left = Double(stage.midX) - digits.width * k / 2, up = Double(stage.midY) - digits.height * k / 2
            var trail = Path()
            for spot in digits.strokes.prefix(Int((Double(digits.strokes.count) * wiped).rounded(.up))) {
                trail.addPath(circle(left + spot.x * k, up + spot.y * k, brush * k))
            }
            veil.fill(trail, with: .color(StoryPaint.light.opacity(0.9)))
        }
        // 字下面压一层静的底，雨不搅字。
        context.fill(Path(CGRect(x: 0, y: size.height * 0.48, width: size.width, height: size.height * 0.52)),
                     with: .linearGradient(Gradient(colors: [StoryPaint.dark.opacity(0), StoryPaint.dark.opacity(0.5)]), startPoint: CGPoint(x: 0, y: size.height * 0.48), endPoint: CGPoint(x: 0, y: size.height)))
    }

    private func circle(_ x: Double, _ y: Double, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    private func triangle(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Path {
        var path = Path()
        path.addLines([a, b, c])
        path.closeSubpath()
        return path
    }
}
