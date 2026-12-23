#if canImport(UIKit)
import SwiftUI
import UIKit

/// 底下和两边的按钮：主要的一个用字的颜色铺满，次要的浮在面板上。
struct SRPetModeAction: View {
    let title: String, colors: SRPetModeColors, isPrimary: Bool, action: () -> Void
    init(title: String, colors: SRPetModeColors, isPrimary: Bool, action: @escaping () -> Void) { self.title = title; self.colors = colors; self.isPrimary = isPrimary; self.action = action }
    var body: some View {
        Button(action: action) {
            Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle((isPrimary ? colors.ground : colors.ink).color)
                .background((isPrimary ? colors.ink : colors.panel).color, in: RoundedRectangle(cornerRadius: colors.look == .paper || colors.look == .cyber ? 8 : 26, style: .continuous))
                .contentShape(Rectangle())
        }.buttonStyle(SRPetModePress())
    }
}
struct SRPetModePress: ButtonStyle { func makeBody(configuration: Configuration) -> some View { configuration.label.scaleEffect(configuration.isPressed ? 0.97 : 1) } }

/// 宠物这一面。地面和宠物本体从外面塞进来：按同一个镜头铺满全屏。
struct SRPetModeView<Ground: View, Pet: View>: View {
    @ObservedObject var stage: SRPetModeStage
    @ObservedObject var scene: SRPetModeScene
    private let ground: Ground, pet: Pet
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityVoiceOverEnabled) private var hasVoice
    @Environment(\.accessibilitySwitchControlEnabled) private var hasSwitch
    @GestureState private var isPressing = false
    @GestureState private var isHeldDown = false
    @State private var flash = 0.0
    @State private var isHolding = false

    init(stage: SRPetModeStage, scene: SRPetModeScene, @ViewBuilder ground: () -> Ground, @ViewBuilder pet: () -> Pet) {
        self.stage = stage; self.scene = scene; self.ground = ground(); self.pet = pet()
    }
    private var colors: SRPetModeColors { stage.colors }

    var body: some View {
        stagefront.ignoresSafeArea()
            .overlay { if let kit = scene.kit { kitPanel(kit) } }
            .overlay { chrome }
            .onAppear { scene.reduced = reduced; scene.open() }
            .onDisappear { scene.pause() }
            .onChange(of: reduced) { _, on in scene.reduced = on }
            .onChange(of: phase) { _, now in if now == .active { scene.open() } else { scene.pause() } }
            .onChange(of: isPressing) { _, on in if !on { DispatchQueue.main.async { scene.touchCancelled() } } }   // 被系统打断的手指没有松手这一下
            .onChange(of: scene.flashes) { _, _ in flash = 0.95; withAnimation(.easeOut(duration: 0.36)) { flash = 0 } }
            .accessibilityElement(children: .contain).accessibilityLabel("和\(stage.pet.name)玩")
            .accessibilityAction(.escape) { stage.send(scene.isPlaying ? .leave : .close) }
    }

    private var stagefront: some View {
        GeometryReader { box in
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [SRGroundRGB(hex: stage.tone.sky).color, colors.ground.color], startPoint: .top, endPoint: .center)
                ground
                SRPetModeLayer(scene: scene, world: scene.world, colors: colors, isFront: false)
                SRPetModeLifted(world: scene.world) { pet }
                SRPetModeLayer(scene: scene, world: scene.world, colors: colors, isFront: true)
                if scene.hasFinder { finder(box.size) }
                Color.clear.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).updating($isPressing) { _, on, _ in on = true }
                        .onChanged { scene.touch($0.location, start: $0.startLocation) }.onEnded { scene.released($0.location) })
                    .accessibilityHidden(true)
                Color.white.opacity(flash).allowsHitTesting(false)
            }
            .frame(width: box.size.width, height: box.size.height)
            .onChange(of: box.size, initial: true) { _, size in scene.resize(size) }
        }
    }

    /// 取景框：四个角。
    private func finder(_ size: CGSize) -> some View {
        SRPetModeCorners().stroke(colors.ink.color, lineWidth: 3).padding(.horizontal, 44).padding(.top, size.height * 0.43).padding(.bottom, 150).allowsHitTesting(false).accessibilityHidden(true)
    }

    private func kitPanel(_ kit: SRPetModeKitContent) -> some View {
        // 字号放到最大、屏幕又矮的时候能滚。
        GeometryReader { box in
            ScrollView {
                SRPetModeKitView(content: kit, look: stage.look, colors: colors, feel: { stage.feel?.feel($0, strength: 1) }, say: { scene.say(line: $0) }, onSolved: { scene.kitSolved() })
                    .frame(maxWidth: .infinity, minHeight: max(0, box.size.height - 150))
            }
            .scrollBounceBehavior(.basedOnSize).padding(.top, 110)
        }
    }

    // MARK: 顶上和底下

    private var chrome: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { stage.send(.close) } label: {
                    Text("故事").font(.subheadline.weight(.semibold)).lineLimit(1).padding(.horizontal, 16).frame(minHeight: 44)
                        .foregroundStyle(colors.ink.color).background(colors.panel.color, in: RoundedRectangle(cornerRadius: stage.look == .cyber ? 8 : 22)).contentShape(Rectangle())
                }.buttonStyle(SRPetModePress()).accessibilityLabel("回到故事").accessibilityIdentifier("petmode.story")
                // 只有还有多远这一个数，不写下一站叫什么。
                if let m = stage.machine.leg.metersLeft, !scene.isPlaying {
                    HStack(alignment: .firstTextBaseline, spacing: 3) { Text("\(stage.machine.walked >= 1 ? 0 : m)").font(.title2.weight(.bold).monospacedDigit()).contentTransition(.numericText()); Text("米").font(.subheadline.weight(.medium)) }
                        .foregroundStyle(colors.ink.color).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 12).frame(minHeight: 44).background(colors.ground.color.opacity(0.72), in: Capsule())
                        .accessibilityElement(children: .ignore).accessibilityLabel(stage.machine.walked >= 1 ? "到了" : "还有 \(m) 米")
                }
                Spacer(minLength: 0)
            }
            if scene.isPlaying { HStack { Spacer(); quit }.padding(.top, 8) }
            Spacer(minLength: 0).allowsHitTesting(false)
            voicePet
            if scene.isPlaying { playing } else { walking }
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 14)
    }

    private var quit: some View {
        Button { stage.send(.leave) } label: {
            SRPetModeCross().stroke(colors.ink.color, style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).frame(width: 14, height: 14).frame(width: 44, height: 44).background(colors.panel.color, in: Circle())
        }.buttonStyle(SRPetModePress()).accessibilityLabel("不玩了")
    }

    /// 旁白用的那只：看不见，念得到，戳、摸都行。
    private var voicePet: some View {
        Color.clear.frame(width: 44, height: 1).allowsHitTesting(false)
            .accessibilityElement().accessibilityLabel(scene.holdsPart ? "\(stage.pet.name)，刨到了\(stage.stop.partName ?? "一样东西")" : stage.pet.name)
            .accessibilityAddTraits(.isButton).accessibilityHidden(scene.isPlaying)
            .accessibilityAction { scene.pokeForVoice() }.accessibilityAction(named: "摸一摸") { scene.rubForVoice() }
    }

    private var walking: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                SRPetModeThrow(tap: { scene.aim = nil; stage.send(.throwBall) }, drag: { _ in }, drop: { g in
                    let rise = -g.translation.height
                    guard SRPetModeBall.isThrow(tapped: false, rise: rise) else { return false }
                    scene.aim = (side: Double(g.velocity.width) / 1000, up: max(0.5, -Double(g.velocity.height) / 1000)); stage.send(.throwBall)
                    return true
                }) { Canvas { c, size in c.translateBy(x: size.width / 2, y: size.height / 2); SRPetModePaint.ball(c, radius: 25, look: stage.look) }.frame(width: 52, height: 52) }
                    .opacity(scene.isBallOut ? 0 : 1).disabled(scene.isBallOut).accessibilityLabel("把球扔出去").accessibilityHidden(scene.isBallOut)
                if stage.machine.cookies > 0 {
                    SRPetModeThrow(tap: { stage.send(.feed) }, drag: { scene.lure($0) }, drop: { g in
                        // 递到它嘴边才算喂，半路松手就回来。
                        let t = scene.pet.place.touch, at = g.location, near = CGRect(x: t.x - t.width * 0.3, y: t.y - 40, width: t.width * 1.6, height: t.height + 60).contains(at)
                        if near { stage.send(.feed) }
                        return near
                    }) {
                        Canvas { c, size in SRPetModePaint.cookie(c, center: CGPoint(x: size.width / 2, y: size.height / 2), radius: 23) }.frame(width: 52, height: 52)
                            .overlay(alignment: .topTrailing) { Text("\(stage.machine.cookies)").font(.caption.weight(.bold)).foregroundStyle(colors.ground.color).padding(.horizontal, 6).frame(minWidth: 20, minHeight: 20).background(colors.ink.color, in: Capsule()).offset(x: 3, y: -3) }
                    }.accessibilityLabel("喂一块饼干，还有 \(stage.machine.cookies) 块")
                }
                Spacer(minLength: 0)
                if stage.machine.canStart || stage.machine.phase == .carrying { partButton }
            }.frame(minHeight: 64)
            if stage.machine.phase == .arrived {
                SRPetModeAction(title: "回到故事", colors: colors, isPrimary: !stage.machine.canStart || stage.machine.isDone) { stage.send(.close) }
            } else if !stage.machine.hasLocation {
                SRPetModeAction(title: "我到了", colors: colors, isPrimary: true) { stage.send(.arrive) }
            }
        }
    }

    /// 缺的那块。到了就自己蹦，点它装上去。
    private var partButton: some View {
        SRPetModePartButton(stage: stage, isReady: stage.machine.canStart && !stage.machine.isDone) {
            if stage.machine.canStart { stage.send(.pick) } else { stage.feel?.feel(.tap, strength: 1); scene.say(.far) }
        }
    }

    @ViewBuilder private var playing: some View {
        VStack(spacing: 12) {
            if let outcome = scene.outcome { result(outcome) } else {
                SRPetModeMeterView(meter: scene.meter, colors: colors)
                if scene.round != nil {
                    switch scene.button {
                    case .tap(let title)?: SRPetModeAction(title: title, colors: colors, isPrimary: true) { scene.press() }
                    case .hold(let title)?: holdButton(title)
                    case nil: EmptyView()
                    }
                    if hasVoice || hasSwitch {
                        SRPetModeAction(title: stage.stop.leg.playable?.verb ?? "继续", colors: colors, isPrimary: false) { scene.assist() }.accessibilityValue(meterWords)
                    }
                }
            }
        }
    }
    private var meterWords: String {
        switch scene.meter { case .none: ""; case .bar(let u): "\(Int(min(1, u) * 100))%"; case .pips(let n, let all, let rival): rival.map { "\(n) 比 \($0)" } ?? "\(n)，一共 \(all)" }
    }
    private func holdButton(_ title: String) -> some View {
        Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: .infinity, minHeight: 64)
            .foregroundStyle(isHolding ? Color(red: 0.11, green: 0.06, blue: 0.02) : colors.ground.color)
            .background(isHolding ? Color(red: 1, green: 0.54, blue: 0.17) : colors.ink.color, in: RoundedRectangle(cornerRadius: stage.look == .paper ? 8 : 32)).scaleEffect(isHolding ? 0.97 : 1).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).updating($isHeldDown) { _, on, _ in on = true }.onChanged { _ in if !isHolding { isHolding = true; stage.feel?.feel(.tap, strength: 1); scene.hold(true) } }.onEnded { _ in letGo() })
            .onChange(of: isHeldDown) { _, on in if !on { letGo() } }.onDisappear { isHolding = false }
            .accessibilityAddTraits(.isButton)
    }
    private func letGo() { if isHolding { isHolding = false; scene.hold(false) } }

    private func result(_ outcome: SRPetModeScene.Outcome) -> some View {
        VStack(spacing: 12) {
            if outcome.win {
                SRPetModeStamp(paper: stage.stop.carry, mark: stage.stop.number) { stage.feel?.feel(.dieSettle, strength: 1) }.frame(maxHeight: 190)
                HStack(spacing: 8) {
                    Canvas { c, size in SRPetModePaint.cookie(c, center: CGPoint(x: size.width / 2, y: size.height / 2), radius: 19) }.frame(width: 40, height: 40).accessibilityLabel("一块饼干")
                    // 服务器给了什么就写什么；幸运满了没加上，就不写。
                    if let words = stage.gift?.words, outcome.first { Text(words).font(.subheadline.weight(.bold)).foregroundStyle(colors.ink.color).padding(.horizontal, 14).frame(minHeight: 36).background(colors.panel.color, in: Capsule()).transition(.scale.combined(with: .opacity)) }
                    if stage.needsRetry { Button("再试一次") { stage.retry() }.font(.subheadline.weight(.bold)).foregroundStyle(colors.ink.color).padding(.horizontal, 14).frame(minHeight: 44).background(colors.panel.color, in: Capsule()) }
                }.animation(reduced ? nil : .spring(duration: 0.4), value: stage.gift)
            }
            HStack(spacing: 10) {
                SRPetModeAction(title: "再来", colors: colors, isPrimary: !outcome.win) { scene.again() }
                SRPetModeAction(title: "回到故事", colors: colors, isPrimary: outcome.win) { stage.send(.close) }
            }
        }
    }
}

/// 一层台面，跟着每一帧重画。
private struct SRPetModeLayer: View {
    let scene: SRPetModeScene
    @ObservedObject var world: SRPetModeWorld
    let colors: SRPetModeColors, isFront: Bool
    var body: some View {
        Canvas { c, size in
            _ = world.frame
            let paint = SRPetModePaint(camera: scene.camera, colors: colors, time: scene.time, ghost: scene.ghost, photos: scene.photos)
            if !isFront, let r = scene.ringNow { paint.ring(r.spot, age: r.age, big: r.big, c) }
            paint.draw(scene.items(front: isFront), c)
            guard isFront else { return }
            if let cue = scene.cue { paint.cue(cue, c, moving: !scene.reduced) }
            if let f = scene.flying(to: CGPoint(x: size.width - 48, y: size.height - 92)) { var d = c; d.translateBy(x: f.at.x, y: f.at.y); d.scaleBy(x: f.scale, y: -f.scale); SRPetModeSketch.of(f.part).draw(d, spin: 0, glow: 0, time: 0, turnsFlat: false) }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// 被拎起来、在垫子上跳：整层往上挪。
private struct SRPetModeLifted<Content: View>: View {
    @ObservedObject var world: SRPetModeWorld
    @ViewBuilder var content: Content
    var body: some View { content.offset(y: -world.petLift).allowsHitTesting(false) }
}

private struct SRPetModeCorners: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let n = 28.0
        for (x, sx) in [(Double(r.minX), 1.0), (Double(r.maxX), -1.0)] { for (y, sy) in [(Double(r.minY), 1.0), (Double(r.maxY), -1.0)] { p.move(to: CGPoint(x: x + n * sx, y: y)); p.addLine(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x, y: y + n * sy)) } }
        return p
    }
}
private struct SRPetModeCross: Shape { func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); return p } }

/// 拿起来能甩、能递的小东西。没接住就弹回来。
private struct SRPetModeThrow<Label: View>: View {
    let tap: () -> Void, drag: (Bool) -> Void, drop: (DragGesture.Value) -> Bool
    @ViewBuilder var label: Label
    @State private var shift = CGSize.zero
    @State private var isHeld = false
    @GestureState private var isPressing = false
    var body: some View {
        label.contentShape(Circle()).scaleEffect(isHeld ? 1.12 : 1).offset(shift)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).updating($isPressing) { _, on, _ in on = true }
                .onChanged { g in if !isHeld { isHeld = true; drag(true) }; shift = g.translation }
                .onEnded { g in
                    let isTap = hypot(g.translation.width, g.translation.height) < 8
                    isHeld = false; drag(false)
                    if isTap { tap(); shift = .zero } else if drop(g) { shift = .zero } else { withAnimation(.spring(duration: 0.3, bounce: 0.35)) { shift = .zero } }
                })
            .onChange(of: isPressing) { _, on in if !on { DispatchQueue.main.async { if isHeld { isHeld = false; drag(false); shift = .zero } } } }
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityAction { tap() }
    }
}

private struct SRPetModePartButton: View {
    @ObservedObject var stage: SRPetModeStage
    let isReady: Bool, action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var up = false
    private var words: String {
        let part = stage.stop.partName, verb = stage.stop.leg.playable?.verb ?? "开始"
        guard stage.machine.canStart else { return part ?? "收着的东西" }
        if let part { return "把\(part)装上去，\(verb)" }
        return verb
    }
    var body: some View {
        Button(action: action) {
            Canvas { c, size in
                var d = c
                d.translateBy(x: size.width / 2, y: size.height / 2)
                if let part = stage.stop.part { d.scaleBy(x: 20, y: -20); SRPetModeSketch.of(part).draw(d, spin: 0, glow: 0, time: 0, turnsFlat: false) }
                else if let thing = stage.stop.thing { let k = 44 / max(thing.size.height, thing.size.width); d.translateBy(x: 0, y: 22); d.scaleBy(x: k, y: -k); SRPetModeSketch.of(thing).draw(d, spin: 0, glow: 0, time: 0, turnsFlat: false) }
                else { SRPetModePaint.paper(stage.stop.carry, mark: 0, d, unit: 24) }
            }
            .frame(width: 64, height: 64).background(stage.colors.panel.color, in: Circle()).overlay(Circle().strokeBorder(stage.colors.accent.color, lineWidth: isReady ? 3 : 0))
            .offset(y: up ? -9 : 0).rotationEffect(.degrees(up ? -7 : 0))
        }
        .buttonStyle(SRPetModePress())
        .accessibilityLabel(words)
        .accessibilityIdentifier("petmode.part")
        .task(id: isReady) {
            // 到了：它自己一直轻轻蹦，这是现在唯一要点的。
            guard isReady, !reduced else { up = false; return }
            while !Task.isCancelled {
                withAnimation(.easeOut(duration: 0.22)) { up = true }; try? await Task.sleep(for: .seconds(0.22))
                withAnimation(.easeIn(duration: 0.22)) { up = false }; try? await Task.sleep(for: .seconds(1.06))
            }
        }
    }
}

private struct SRPetModeMeterView: View {
    let meter: SRPetModeMeter, colors: SRPetModeColors
    var body: some View {
        switch meter {
        case .none: EmptyView()
        case .bar(let u):
            GeometryReader { g in Capsule().fill(colors.ink.color.opacity(0.22)).overlay(alignment: .leading) { Capsule().fill(colors.ink.color).frame(width: g.size.width * min(1, max(0, u))) } }.frame(height: 6).accessibilityHidden(true)
        case .pips(let n, let all, let rival):
            HStack {
                row(n, all, colors.ink.color)
                if let rival { Spacer(); row(rival, all, Color(red: 1, green: 0.54, blue: 0.17)) }
            }.frame(maxWidth: .infinity).frame(minHeight: 14).accessibilityHidden(true)
        }
    }
    private func row(_ n: Int, _ all: Int, _ on: Color) -> some View {
        HStack(spacing: all > 12 ? 4 : 8) { ForEach(0..<all, id: \.self) { i in Circle().fill(i < n ? on : colors.ink.color.opacity(0.3)).frame(width: all > 12 ? 9 : 12, height: all > 12 ? 9 : 12) } }
    }
}

/// 赢了：头上那张纸飞到眼前，啪地盖上这一站的章。
private struct SRPetModeStamp: View {
    let paper: SRPetModePaper, mark: Int, onHit: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var isNear = false
    @State private var isHit = false
    var body: some View {
        ZStack { sheet(0).opacity(isHit ? 0 : 1); sheet(mark).opacity(isHit ? 1 : 0) }
            .frame(width: 230, height: 190).scaleEffect((isNear ? 1 : 0.35) * (isHit ? 1 : 1.04)).rotationEffect(.degrees(isHit ? -3 : 0)).opacity(isNear ? 1 : 0)
            .shadow(color: .black.opacity(0.3), radius: 14, y: 10)
            .accessibilityElement().accessibilityLabel("\(paper.name)上盖了第 \(mark) 个章")
            .task {
                if reduced { isNear = true; isHit = true; onHit(); return }
                withAnimation(.easeOut(duration: 0.55)) { isNear = true }
                try? await Task.sleep(for: .seconds(0.85))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(duration: 0.18, bounce: 0.4)) { isHit = true }; onHit()
            }
    }
    private func sheet(_ mark: Int) -> some View { Canvas { c, size in c.translateBy(x: size.width / 2, y: size.height / 2); SRPetModePaint.paper(paper, mark: mark, c, unit: paper.isTall ? 104 : 108) } }
}

// MARK: 接上真的地面和真的宠物

/// 故事页在最上面盖这一层就行：平时是右下角那只，点进去是宠物那一面。
struct SRPetModeHost: View {
    @ObservedObject var stage: SRPetModeStage
    var walksIn = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        ZStack {
            if let scene = stage.scene { SRPetModeScreen(stage: stage, scene: scene).id(ObjectIdentifier(scene)).transition(.opacity) } else { SRPetModeCornerView(stage: stage, walksIn: walksIn).transition(.opacity) }
        }.animation(reduced ? nil : .easeInOut(duration: 0.4), value: stage.scene == nil)
    }
}

struct SRPetModeScreen: View {
    let stage: SRPetModeStage
    @ObservedObject var scene: SRPetModeScene
    var body: some View {
        SRPetModeView(stage: stage, scene: scene) { SRPetModeFloor(stage: stage, scene: scene, world: scene.world) } pet: { SRPetView(controller: scene.pet, top: 112) }
    }
}

private struct SRPetModeFloor: View {
    let stage: SRPetModeStage
    @ObservedObject var scene: SRPetModeScene
    @ObservedObject var world: SRPetModeWorld
    var body: some View {
        if scene.isReady { SRGroundView(tone: stage.tone, camera: scene.camera, scroll: world.scroll, light: world.light) { SRPetModeMirror(scene: scene, world: world) }.petHeight(scene.pet.tall) }
    }
}

/// 湿地上倒影里的那只。SRPetView 自己带着走帧的定时器，放两份会走得快一倍，所以这里只照着它现在这一格再画一遍。
private struct SRPetModeMirror: View {
    let scene: SRPetModeScene
    @ObservedObject var world: SRPetModeWorld
    var body: some View {
        Canvas { c, _ in
            _ = world.frame
            let cell = scene.pet.place.cell, flips = scene.pet.walk.isWalking && scene.pet.walk.isFlipped
            for l in scene.pet.player.layers where l.unit.width > 0 && l.unit.height > 0 {
                let w = cell.width / l.unit.width, h = cell.height / l.unit.height
                var d = c
                d.opacity *= l.alpha
                if flips { d.translateBy(x: cell.x * 2 + cell.width, y: 0); d.scaleBy(x: -1, y: 1) }
                d.clip(to: Path(CGRect(x: cell.x, y: cell.y, width: cell.width, height: cell.height)))
                d.draw(Image(decorative: l.image, scale: 1), in: CGRect(x: cell.x - l.unit.minX * w, y: cell.y - l.unit.minY * h, width: w, height: h))
            }
        }
    }
}
#endif
