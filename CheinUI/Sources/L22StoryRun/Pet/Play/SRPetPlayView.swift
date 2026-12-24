#if canImport(UIKit)
import SwiftUI
import UIKit

/// 一局小游戏的整个画面：地、东西、宠物、骰子、进度、按钮、赢输。铺满全屏，手势送回规则。
struct SRPetPlayView: View {
    @ObservedObject var stage: SRPetPlayStage
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityVoiceOverEnabled) private var hasVoice
    @Environment(\.accessibilitySwitchControlEnabled) private var hasSwitch
    @GestureState private var isPressing = false
    @State private var flash = 0.0

    var body: some View {
        field.ignoresSafeArea()
            .overlay { chrome }
            .onAppear { stage.reduced = reduced; stage.open() }
            .onDisappear { stage.pause() }
            .onChange(of: reduced) { _, on in stage.reduced = on }
            .onChange(of: phase) { _, now in if now == .active { stage.open() } else { stage.pause() } }
            .onChange(of: isPressing) { _, on in if !on { DispatchQueue.main.async { stage.touchCancelled() } } }   // 被系统打断的手指没有松手这一下
            .onChange(of: stage.flashes) { _, _ in flash = 0.95; withAnimation(.easeOut(duration: 0.36)) { flash = 0 } }
            .accessibilityElement(children: .contain).accessibilityLabel("和\(stage.pet.pet.name)玩")
            .accessibilityAction(.escape) { stage.leave() }
    }

    private var field: some View {
        GeometryReader { box in
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [SRGroundRGB(hex: stage.tone.sky).color, stage.colors.ground.color], startPoint: .top, endPoint: .center)
                SRPetPlayFloor(stage: stage, world: stage.world)
                SRPetPlayLayer(stage: stage, world: stage.world, isFront: false)
                SRPetPlayLifted(world: stage.world) { SRPetView(controller: stage.pet, top: 112) }
                SRPetPlayLayer(stage: stage, world: stage.world, isFront: true)
                if stage.hasFinder {
                    SRPetPlayCorners().stroke(stage.colors.ink.color, lineWidth: 3).padding(.horizontal, 44).padding(.top, box.size.height * 0.43).padding(.bottom, 150).allowsHitTesting(false).accessibilityHidden(true)
                }
                Color.clear.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).updating($isPressing) { _, on, _ in on = true }
                        .onChanged { stage.touch($0.location, start: $0.startLocation) }.onEnded { stage.released($0.location) })
                    .accessibilityHidden(true)
                Color.white.opacity(flash).allowsHitTesting(false).accessibilityHidden(true)
            }
            .frame(width: box.size.width, height: box.size.height)
            .onChange(of: box.size, initial: true) { _, size in stage.resize(size) }
        }
    }

    // MARK: 按钮和进度

    private var chrome: some View {
        VStack(spacing: 0) {
            HStack { Spacer(); quit }
            Spacer(minLength: 0).allowsHitTesting(false)
            if let outcome = stage.outcome {
                if stage.showsResult { SRPetPlayResult(stage: stage, outcome: outcome).transition(.opacity) }
            } else if let ask = stage.ask { SRPetPlayTalk(stage: stage, ask: ask) } else { playing }
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 14)
        .animation(reduced ? nil : .easeOut(duration: 0.3), value: stage.showsResult)
    }
    private var quit: some View {
        Button { stage.leave() } label: {
            SRPetPlayCross().stroke(stage.colors.ink.color, style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).frame(width: 14, height: 14).frame(width: 44, height: 44).background(stage.colors.panel.color, in: Circle())
        }.buttonStyle(.storyPressSilent).accessibilityLabel("不玩了").accessibilityIdentifier("petplay.quit")  // 点了自己会震
    }
    private var playing: some View {
        VStack(spacing: 12) {
            SRPetPlayMeter(meter: stage.meter, colors: stage.colors, reduced: reduced)
            switch stage.button {
            case .tap(let title)?: SRPetModeAction(title: title, colors: stage.colors, isPrimary: true, isSilent: true) { stage.press() }
            case .hold(let title)?: SRPetPlayHold(title: title, colors: stage.colors) { on in if on { stage.feel?.feel(.tap, strength: 1) }; stage.hold(on) }
            case nil: EmptyView()
            }
            // 不看屏幕、不拖、不卡时间：点一下往前走一步。
            if hasVoice || hasSwitch {
                SRPetModeAction(title: stage.stop.leg.playable?.verb ?? "继续", colors: stage.colors, isPrimary: false) { stage.assist() }.accessibilityValue(words)
            }
        }
    }
    private var words: String {
        switch stage.meter { case .none: ""; case .bar(let u): "\(Int(min(1, u) * 100))%"; case .pips(let n, let all, let rival): rival.map { "\(n) 比 \($0)" } ?? "\(n)，一共 \(all)" }
    }
}

/// 一层台面，跟着每一帧重画。
private struct SRPetPlayLayer: View {
    let stage: SRPetPlayStage
    @ObservedObject var world: SRPetPlayWorld
    let isFront: Bool
    @Environment(\.displayScale) private var displayScale
    var body: some View {
        Canvas { c, _ in
            _ = world.frame
            let time = stage.reduced ? 0 : stage.time, art = SRPetArtPaint(camera: stage.camera, store: stage.art, time: time, still: stage.reduced, displayScale: displayScale)
            let paint = SRPetPlayPaint(camera: stage.camera, tone: stage.tone, colors: stage.colors, skin: stage.skin, time: time, ghost: stage.ghost, art: art)
            if isFront { front(paint, c) } else { art.store.beginFrame(); back(paint, c) }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
    private func back(_ paint: SRPetPlayPaint, _ c: GraphicsContext) {
        if let r = stage.ringNow { paint.base.ring(r.spot, age: r.age, big: r.big, c) }
        paint.words(stage.words.all, c)
        if let p = stage.prop { paint.prop(p, rig: stage.rig, c) }
        paint.shadows(stage.items(front: false) + stage.items(front: true), c)
        paint.items(stage.items(front: false), rig: nil, dashes: stage.dashes, c)
    }
    private func front(_ paint: SRPetPlayPaint, _ c: GraphicsContext) {
        paint.items(stage.items(front: true), rig: nil, dashes: stage.dashes, c)
        if let d = stage.die { paint.die(d.shape, age: d.age, at: d.spot, height: d.height, c) }
        paint.puffs(stage.puffs, c)
        paint.photos(stage.photoItems, stage.photos, c)
        if let age = stage.stampAge { paint.stamp(stage.stop.carry, mark: stage.stop.number, age: age, c) }
        guard let cue = stage.cue, stage.cueAlpha > 0.01 else { return }
        var faded = c
        faded.opacity *= stage.cueAlpha
        paint.base.cue(cue, faded, moving: !stage.reduced)
    }
}
private struct SRPetPlayFloor: View {
    @ObservedObject var stage: SRPetPlayStage
    @ObservedObject var world: SRPetPlayWorld
    /// 倒影由宠物那一层自己画，这里不再放一份。
    var body: some View { SRGroundView(tone: stage.tone, camera: stage.camera, scroll: world.scroll, light: world.light) { EmptyView() }.petHeight(stage.pet.tall) }
}
private struct SRPetPlayLifted<Content: View>: View {
    @ObservedObject var world: SRPetPlayWorld
    @ViewBuilder var content: Content
    var body: some View { content.offset(y: -world.petLift).allowsHitTesting(false) }
}
private struct SRPetPlayCorners: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let n: CGFloat = 28
        for (x, sx) in [(r.minX, CGFloat(1)), (r.maxX, CGFloat(-1))] {
            for (y, sy) in [(r.minY, CGFloat(1)), (r.maxY, CGFloat(-1))] { p.move(to: CGPoint(x: x + n * sx, y: y)); p.addLine(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x, y: y + n * sy)) }
        }
        return p
    }
}
private struct SRPetPlayCross: Shape {
    func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); return p }
}

/// 一排圆点：得一个实一个；比大小时左边你、右边它。「摇」是一条越来越满的线。
private struct SRPetPlayMeter: View {
    let meter: SRPetModeMeter, colors: SRPetModeColors, reduced: Bool
    private var rivalColor: Color { let orange = SRGroundRGB(hex: "#ff8a2b"); return (orange.contrast(with: colors.ground) >= 3 ? orange : SRGroundRGB(hex: "#c24a05").contrast(with: colors.ground) >= 3 ? SRGroundRGB(hex: "#c24a05") : colors.accent).color }
    var body: some View {
        switch meter {
        case .none: EmptyView()
        case .bar(let u):
            GeometryReader { g in Capsule().fill(colors.ink.color.opacity(0.22)).overlay(alignment: .leading) { Capsule().fill(colors.ink.color).frame(width: g.size.width * min(1, max(0, u))) } }.frame(height: 6).accessibilityHidden(true)
        case .pips(let n, let all, let rival):
            HStack { row(n, all, colors.ink.color); if let rival { Spacer(); row(rival, all, rivalColor) } }
                .frame(maxWidth: .infinity, minHeight: 14).padding(.horizontal, 6).animation(reduced ? nil : .easeInOut(duration: 0.25), value: meter).accessibilityHidden(true)
        }
    }
    private func row(_ n: Int, _ all: Int, _ on: Color) -> some View {
        HStack(spacing: all > 12 ? 4 : 8) { ForEach(0..<all, id: \.self) { i in Circle().fill(i < n ? on : colors.ink.color.opacity(0.25)).frame(width: all > 12 ? 9 : 12, height: all > 12 ? 9 : 12) } }
    }
}

/// 按住才走。按下变橙，缩一点。
private struct SRPetPlayHold: View {
    let title: String, colors: SRPetModeColors, action: (Bool) -> Void
    @GestureState private var isDown = false
    @State private var isOn = false
    var body: some View {
        Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: .infinity, minHeight: 64)
            .foregroundStyle(isOn ? SRGroundRGB(hex: "#1b0f05").color : colors.ground.color)
            .background(isOn ? SRGroundRGB(hex: "#ff8a2b").color : colors.ink.color, in: RoundedRectangle(cornerRadius: colors.look == .paper ? 8 : 32)).scaleEffect(isOn ? 0.97 : 1).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).updating($isDown) { _, on, _ in on = true }.onChanged { _ in set(true) }.onEnded { _ in set(false) })
            .onChange(of: isDown) { _, on in if !on { set(false) } }
            .onDisappear { set(false) }
            .accessibilityAddTraits(.isButton)
    }
    private func set(_ on: Bool) { guard on != isOn else { return }; isOn = on; action(on) }
}

/// 玩完了：赢了给什么、再来、回到故事。输了没有字，只有两个按钮。
private struct SRPetPlayResult: View {
    @ObservedObject var stage: SRPetPlayStage
    let outcome: SRPetPlayStage.Outcome
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var colors: SRPetModeColors { stage.colors }
    var body: some View {
        VStack(spacing: 12) {
            if outcome.win {
                HStack(spacing: 8) {
                    Canvas { c, size in SRPetModePaint.cookie(c, center: CGPoint(x: size.width / 2, y: size.height / 2), radius: 19) }.frame(width: 40, height: 40).accessibilityElement().accessibilityLabel("一块饼干")
                    // 服务器给了什么就写什么；幸运满了没加上，就不写。
                    if outcome.isFirst, let words = stage.gift?.words { Text(words).font(.subheadline.weight(.bold)).foregroundStyle(colors.ink.color).padding(.horizontal, 14).frame(minHeight: 36).background(colors.panel.color, in: Capsule()).transition(.scale.combined(with: .opacity)) }
                    if stage.needsRetry { Button { stage.onRetry() } label: { Text("再试一次").font(.subheadline.weight(.bold)).foregroundStyle(colors.ink.color).padding(.horizontal, 14).frame(minHeight: 44).background(colors.panel.color, in: Capsule()) }.buttonStyle(.storyPress) }
                }.animation(reduced ? nil : .spring(duration: 0.4), value: stage.gift)
            }
            HStack(spacing: 10) {
                SRPetModeAction(title: stage.isTalk ? "再问问" : "再来", colors: colors, isPrimary: !outcome.win, isSilent: true) { stage.again() }
                SRPetModeAction(title: "回到故事", colors: colors, isPrimary: outcome.win) { stage.close(); stage.onStory() }
            }
        }
    }
}

/// 「问」：它说的在左，你说的在右；底下是能给它看的东西和现在能问的话。
private struct SRPetPlayTalk: View {
    @ObservedObject var stage: SRPetPlayStage
    let ask: SRPetPlayAsk
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.srPetBubble) private var tone
    @ScaledMetric(relativeTo: .callout) private var grown = 1.0
    @ScaledMetric(relativeTo: .subheadline) private var nameGrown = 1.0
    private var room: Double { stage.camera.width - 32 }
    private var colors: SRPetModeColors { stage.colors }
    var body: some View {
        VStack(spacing: 10) {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(ask.log.indices, id: \.self) { i in line(ask.log[i]).id(i) }
                        if ask.isWaiting { SRPetPlayDots(colors: colors, reduced: reduced).id("dots") }
                    }.padding(.top, 22).frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
                .mask { VStack(spacing: 0) { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 22); Color.black } }
                .onChange(of: ask, initial: true) { _, now in
                    withAnimation(reduced ? nil : .easeOut(duration: 0.25)) { if now.isWaiting { reader.scrollTo("dots", anchor: .bottom) } else if !now.log.isEmpty { reader.scrollTo(now.log.count - 1, anchor: .bottom) } }
                }
            }.frame(maxHeight: 250)
            // 字很大、话又长的时候最多占小半屏，里面能上下滚；平时有多高就多高
            SRPetAtMost(height: stage.camera.height * 0.42) { ScrollView { choices }.scrollBounceBehavior(.basedOnSize) }.disabled(ask.isWaiting).opacity(ask.isWaiting ? 0.45 : 1)
        }
    }
    @ViewBuilder private var choices: some View {
        if !ask.replies.isEmpty {
            VStack(spacing: 8) { ForEach(ask.replies.indices, id: \.self) { i in SRPetModeAction(title: ask.replies[i].text, colors: colors, isPrimary: false, isSilent: true, said: tone) { stage.reply(i) } } }
        } else {
            VStack(spacing: 8) {
                if !ask.things.isEmpty {
                    // 两行摆得下就全摆出来；背包里东西多到两行也摆不下，才是一长串，横着滑
                    if fitsTwoRows { SRPetFlow() { thingButtons }.frame(maxWidth: .infinity, alignment: .leading) } else {
                        ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: SRPetTalk.chipGap) { thingButtons } }
                    }
                }
                ForEach(ask.questions) { f in SRPetModeAction(title: f.ask ?? "", colors: colors, isPrimary: false, isSilent: true, said: tone) { stage.question(f.id) } }
                if ask.canFinish { SRPetModeAction(title: "聊完了", colors: colors, isPrimary: true) { stage.finishAsk() } }
            }
        }
    }
    private var nameLetter: Double { SRPetTalk.letter(15, grown: nameGrown) }
    private var fitsTwoRows: Bool {
        let widths = ask.things.map { SRPetRuler.width($0.name, letter: nameLetter, weight: .medium) + 62 }   // 图 36，左 5，中间 6，右 14，再留 1
        return widths.allSatisfy { $0 <= room } && SRPetTalk.flow(widths, room: room, gap: SRPetTalk.chipGap).count <= 2
    }
    private var thingButtons: some View {
        ForEach(ask.things) { t in
            Button { stage.showThing(t.id) } label: {
                HStack(spacing: 6) { SRPetPlayPicture(thing: t, colors: colors).frame(width: 36, height: 36); Text(t.name).font(.system(size: nameLetter, weight: .medium)).fixedSize() }
                    .foregroundStyle((tone.isPlain ? colors.ink : tone.mineInk).color).padding(.leading, 5).padding(.trailing, 14).frame(minHeight: 44).petBubbleMine(tone, in: Capsule(), plain: colors.panel)
            }.buttonStyle(.storyPressSilent).accessibilityLabel("把\(t.name)给它看")  // 点了自己会震
        }
    }
    @ViewBuilder private func line(_ l: SRPetPlayAsk.Line) -> some View {
        switch l {
        case .theirs(let t): bubble(t, isMine: false).frame(maxWidth: .infinity, alignment: .leading)
        case .mine(let t): bubble(t, isMine: true).frame(maxWidth: .infinity, alignment: .trailing)
        case .shown(let t): SRPetPlayPicture(thing: t, colors: colors).frame(width: 84, height: 84).padding(8).petBubbleMine(tone, in: RoundedRectangle(cornerRadius: 18), line: 1, plain: colors.panel).frame(maxWidth: .infinity, alignment: .trailing).accessibilityElement().accessibilityLabel("给它看：\(t.name)")
        case .road(let t):
            let word = colors.accent.contrast(with: .black) >= colors.accent.contrast(with: .white) ? Color.black : Color.white
            ViewThatFits(in: .horizontal) { HStack(spacing: 10) { Text("多了一条路").bold(); Text(t) }; VStack(alignment: .leading, spacing: 4) { Text("多了一条路").bold(); Text(t).fixedSize(horizontal: false, vertical: true) } }.font(.subheadline).foregroundStyle(word).padding(.horizontal, 16).padding(.vertical, 12).background(colors.accent.color, in: RoundedRectangle(cornerRadius: 18)).accessibilityElement(children: .combine)
        }
    }
    /// 一句最多四行，聊天框矮就再少一行，整句都露得出来；更长的拆成几个框，一个接一个。
    private func bubble(_ text: String, isMine: Bool) -> some View {
        let letter = SRPetTalk.letter(16, grown: grown), rows = SRPetPlayAsk.rows(letter: letter)
        let parts = SRPetRuler.parts(text, letter: letter, weight: .regular, most: min(room - 28, 242 * max(1, grown)), widest: room - 28, comfy: .infinity, rows: rows)
        return VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
            ForEach(parts.indices, id: \.self) { i in
                piece(parts[i].joined(separator: "\n"), letter: letter, isMine: isMine)
            }
        }
    }
    /// 它说的是气泡的料；你说的是另一种颜色，里面的数字不另上色。
    @ViewBuilder private func piece(_ words: String, letter: Double, isMine: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        if isMine {
            Text(words).font(.system(size: letter)).foregroundStyle((tone.isPlain ? colors.ground : tone.mineInk).color).fixedSize().padding(.horizontal, 14).padding(.vertical, 9)
                .petBubbleMine(tone, in: shape, line: 1, plain: colors.ink)
        } else {
            tone.text(words).font(.system(size: letter)).foregroundStyle((tone.isPlain ? colors.ink : tone.ink).color).fixedSize().padding(.horizontal, 14).padding(.vertical, 9)
                .background { if tone.isPlain { shape.fill(colors.panel.color) } else { SRPetBubblePlate(tone: tone, corners: .init(18), isFlat: true) } }
        }
    }
}
/// 背包里的一样东西：认识的画零件，不认识的画成写着名字的吊牌。
private struct SRPetPlayPicture: View {
    let thing: SRPetPlayThingShown, colors: SRPetModeColors
    var body: some View {
        if let part = thing.part.flatMap(SRPetModePart.init(rawValue:)) { SRPetArtIcon(code: SRPetArtSource.item(part.rawValue)) } else {
            Canvas { c, size in
                var d = c
                d.translateBy(x: size.width / 2, y: size.height / 2); Self.tag(thing.name, d, size.width)
            }.accessibilityHidden(true)
        }
    }
    /// 黄纸吊牌：最多八个字，过四个字折两行。
    static func tag(_ name: String, _ c: GraphicsContext, _ width: Double) {
        let k = width / 300
        var path = Path()
        path.addLines([(44, 4), (296, 4), (296, 196), (44, 196), (4, 100)].map { CGPoint(x: ($0.0 - 150) * k, y: ($0.1 - 100) * k) }); path.closeSubpath()
        c.fill(path, with: .color(SRGroundRGB(hex: "#e6d3a6").color)); c.fill(Path(ellipseIn: CGRect(x: -123 * k, y: -13 * k, width: 26 * k, height: 26 * k)), with: .color(SRGroundRGB(hex: "#7a4a1e").color))
        let all = Array(name.prefix(8)), n = all.count > 4 ? (all.count + 1) / 2 : all.count, size = min(66, 210 / Double(max(1, n)))
        let rows = [String(all.prefix(n)), String(all.dropFirst(n))].filter { !$0.isEmpty }
        for (i, row) in rows.enumerated() { c.draw(c.resolve(Text(row).font(.system(size: size * k, weight: .bold)).foregroundColor(SRGroundRGB(hex: "#2b1c10").color)), at: CGPoint(x: 22 * k, y: (2 + (Double(i) - Double(rows.count - 1) / 2) * size * 1.15) * k)) }
    }
}
/// 它在想：三个点轮着亮。
private struct SRPetPlayDots: View {
    let colors: SRPetModeColors, reduced: Bool
    @Environment(\.srPetBubble) private var tone
    @State private var on = false
    var body: some View {
        HStack(spacing: 5) { ForEach(0..<3, id: \.self) { i in Circle().fill((tone.isPlain ? colors.ink : tone.ink).color).frame(width: 7, height: 7).opacity(on ? 1 : 0.35).animation(reduced ? nil : .easeInOut(duration: 0.5).repeatForever(autoreverses: true).delay(Double(i) * 0.15), value: on) } }
            .padding(.horizontal, 14).frame(height: 36).background { if tone.isPlain { Capsule().fill(colors.panel.color) } else { SRPetBubblePlate(tone: tone, corners: .init(18), isFlat: true) } }.onAppear { on = true }.accessibilityHidden(true)
    }
}
#endif
