#if canImport(UIKit)
import SwiftUI
import UIKit

/// 底下和两边的按钮：主要的一个用字的颜色铺满，次要的浮在面板上。
struct SRPetModeAction: View {
    let title: String, colors: SRPetModeColors, isPrimary: Bool, isSilent: Bool, action: () -> Void
    /// - isSilent: 点了以后自己会震的，按下去就不再震。
    init(title: String, colors: SRPetModeColors, isPrimary: Bool, isSilent: Bool = false, action: @escaping () -> Void) { self.title = title; self.colors = colors; self.isPrimary = isPrimary; self.isSilent = isSilent; self.action = action }
    var body: some View {
        Button(action: action) {
            // 放不下就换行，按钮跟着长高，字不缩
            Text(title).font(.headline).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 12).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle((isPrimary ? colors.ground : colors.ink).color)
                .background((isPrimary ? colors.ink : colors.panel).color, in: RoundedRectangle(cornerRadius: colors.look == .paper || colors.look == .cyber ? 8 : 26, style: .continuous))
                .contentShape(Rectangle())
        }.buttonStyle(isSilent ? .storyPressSilent : .storyPress)  // 点了自己会震的由叫的人说
    }
}

/// 宠物这一面：走着的这段路。小游戏开始以后整个画面交给 SRPetPlayView。地面和宠物本体从外面塞进来，按同一个镜头铺满全屏。
struct SRPetModeView<Ground: View, Pet: View>: View {
    @ObservedObject var stage: SRPetModeStage
    @ObservedObject var scene: SRPetModeScene
    private let ground: Ground, pet: Pet
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @ScaledMetric(relativeTo: .subheadline) private var chipGrown = 1.0
    private var colors: SRPetModeColors { stage.colors }

    init(stage: SRPetModeStage, scene: SRPetModeScene, @ViewBuilder ground: () -> Ground, @ViewBuilder pet: () -> Pet) {
        self.stage = stage; self.scene = scene; self.ground = ground(); self.pet = pet()
    }

    var body: some View {
        field.ignoresSafeArea()
            .overlay { if let kit = scene.kit { kitPanel(kit) } }
            .overlay { chrome }
            .onAppear { scene.reduced = reduced; scene.open() }
            .onDisappear { scene.pause() }
            .onChange(of: reduced) { _, on in scene.reduced = on }
            .onChange(of: phase) { _, now in if now == .active { scene.open() } else { scene.pause() } }
            .accessibilityElement(children: .contain).accessibilityLabel("和\(stage.pet.name)玩")
            .accessibilityAction(.escape) { stage.send(scene.isPlaying ? .leave : .close) }
    }

    private var field: some View {
        GeometryReader { box in
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [SRGroundRGB(hex: stage.tone.sky).color, colors.ground.color], startPoint: .top, endPoint: .center)
                if scene.isReady { ground }
                SRPetModeLayer(stage: stage, scene: scene, world: scene.world, isFront: false)
                pet.allowsHitTesting(false)
                SRPetModeLayer(stage: stage, scene: scene, world: scene.world, isFront: true)
                SRPetModeSpeech(scene: scene, world: scene.world)
                // 点地、点前面那件归下面这层；落在它身上的手指归最上面那层。
                Color.clear.contentShape(Rectangle()).onTapGesture { at in scene.tap(at) }.accessibilityHidden(true)
                SRPetTouchView(stage: scene.hands)
            }
            .frame(width: box.size.width, height: box.size.height)
            .onChange(of: box.size, initial: true) { _, size in scene.resize(size) }
        }
    }

    private func kitPanel(_ kit: SRPetModeKitContent) -> some View {
        // 字号放到最大、屏幕又矮的时候能滚。
        GeometryReader { box in
            ScrollView {
                SRPetPlayKitView(steps: [.init(kit)], look: stage.look, colors: colors, feel: { stage.feel?.feel($0, strength: 1) }, say: { scene.say(line: $0) }, onSolved: { scene.kitSolved() })
                    .frame(maxWidth: .infinity, minHeight: max(0, box.size.height - 150))
            }
            .scrollBounceBehavior(.basedOnSize).padding(.top, 110)
        }
    }

    // MARK: 顶上和底下

    private var chrome: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                SRPetModeStoryButton(stage: stage)
                Spacer(minLength: 0)
                Text(stage.pet.name).font(.headline).foregroundStyle(colors.ink.color).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                // 只有还有多远这一个数，不写下一站叫什么。
                if let m = stage.machine.leg.metersLeft, !scene.isPlaying {
                    let left = stage.machine.isArrived ? 0 : m
                    HStack(alignment: .firstTextBaseline, spacing: 3) { Text("\(left)").font(.title2.weight(.bold).monospacedDigit()).contentTransition(.numericText()); Text("米").font(.subheadline.weight(.medium)) }
                        .foregroundStyle(colors.ink.color).lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 12).frame(minHeight: 44).background(colors.ground.color.opacity(0.72), in: Capsule())
                        .accessibilityElement(children: .ignore).accessibilityLabel(stage.machine.isArrived ? "到了" : "还有 \(m) 米")
                }
                if let open = stage.onSettings, !scene.isPlaying {
                    Button(action: open) { SRPetModeGear().stroke(colors.ink.color, style: StrokeStyle(lineWidth: 1.9, lineCap: .round)).frame(width: 24, height: 24).frame(width: 44, height: 44).background(colors.panel.color, in: Circle()) }
                        .buttonStyle(.storyPress).accessibilityLabel("设置")
                }
                if scene.isPlaying { quit }
            }
            Spacer(minLength: 0).allowsHitTesting(false)
            if let won = scene.kitWon { if won.isShown { kitResult(won).transition(.opacity) } } else if scene.kit == nil { walking }
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 14)
        .animation(reduced ? nil : .easeOut(duration: 0.3), value: scene.kitWon)
    }

    private var quit: some View {
        Button { stage.send(.leave) } label: {
            SRPetModeCross().stroke(colors.ink.color, style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).frame(width: 14, height: 14).frame(width: 44, height: 44).background(colors.panel.color, in: Circle())
        }.buttonStyle(.storyPress).accessibilityLabel("不玩了")
    }

    private var walking: some View {
        VStack(spacing: 12) {
            tray
            if stage.machine.phase == .arrived {
                SRPetModeAction(title: "回到故事", colors: colors, isPrimary: !stage.machine.canStart || stage.machine.isDone) { stage.backToStory() }
            }
        }
    }
    /// 玩小游戏时整条都不在。底下那一排不动，放不下的快捷话往上添行。
    private var tray: some View {
        let seats = chips
        return VStack(alignment: .leading, spacing: SRPetTalk.chipGap) {
            ForEach(seats.above, id: \.self) { chipRow($0) }.disabled(scene.speech == .dots)
            things(seats.inside)
        }
    }
    private func things(_ inside: [Int]) -> some View {
        HStack(spacing: 10) {
            SRPetModeThrow(tap: { scene.aim = nil; stage.send(.throwBall) }, drag: { _ in }, drop: { g in
                guard SRPetModeBall.isThrow(tapped: false, rise: -g.translation.height) else { return false }
                scene.aim = (side: Double(g.velocity.width) / 1000, up: max(0.5, -Double(g.velocity.height) / 1000)); stage.send(.throwBall)
                return true
            }) { Canvas { c, size in c.translateBy(x: size.width / 2, y: size.height / 2); SRPetModePaint.ball(c, radius: 25, look: stage.look) }.frame(width: 52, height: 52) }
                .opacity(scene.isBallOut ? 0 : 1).animation(reduced ? nil : .easeInOut(duration: 0.2), value: scene.isBallOut).disabled(scene.isBallOut).accessibilityLabel("把球扔出去").accessibilityHidden(scene.isBallOut)
            if stage.machine.cookies > 0 {
                SRPetModeThrow(tap: { stage.send(.feed) }, drag: { scene.lure($0) }, drop: { g in
                    // 递到它嘴边才算喂，半路松手就回来。
                    guard scene.isNearMouth(g.location) else { return false }
                    stage.send(.feed)
                    return true
                }) {
                    Canvas { c, size in SRPetModePaint.cookie(c, center: CGPoint(x: size.width / 2, y: size.height / 2), radius: 23) }.frame(width: 52, height: 52)
                        .overlay(alignment: .topTrailing) { Text("\(stage.machine.cookies)").font(.caption.weight(.bold)).foregroundStyle(colors.ground.color).padding(.horizontal, 6).frame(minWidth: 20, minHeight: 20).background(colors.ink.color, in: Capsule()).offset(x: 3, y: -3) }
                }.accessibilityLabel("喂一块饼干，还有 \(stage.machine.cookies) 块")
            }
            chipRow(inside).frame(maxWidth: .infinity, alignment: .leading).disabled(scene.speech == .dots)
            // 收下了、还没装上，才在这儿。做成以后就没了。
            if hasPartButton {
                SRPetModePartButton(stage: stage, isReady: stage.machine.canStart) {
                    if stage.machine.canStart { stage.send(.pick) } else { stage.feel?.feel(.tap, strength: 1); scene.say(.far) }
                }
            }
        }.frame(minHeight: 64)
    }
    /// 这时候能问的几句，和它们各多宽。一屏全看得见：中间放不下的排到上面一行，不横着滑，不缩。
    private var asks: [SRPetModeAsk] { SRPetModeAsk.open(stage.machine.leg) }
    private var hasPartButton: Bool { stage.machine.hasPart && !stage.machine.isDone && (stage.machine.canStart || stage.machine.phase == .carrying) }
    private var chips: (above: [[Int]], inside: [Int]) {
        let letter = SRPetTalk.chipLetter(grown: chipGrown), room = scene.camera.width - 32
        let widths = asks.map { SRPetRuler.width(SRPetModeLines.ask[$0] ?? "", letter: letter, weight: .medium) + SRPetTalk.chipSide * 2 + 1 }
        return SRPetTalk.chips(widths, room: room, slot: room - 62 - (stage.machine.cookies > 0 ? 62 : 0) - (hasPartButton ? 74 : 0))
    }
    private func chipRow(_ row: [Int]) -> some View { HStack(spacing: SRPetTalk.chipGap) { ForEach(row.map { asks[$0] }, id: \.self) { chip($0) } } }
    private func chip(_ q: SRPetModeAsk) -> some View {
        let shape = RoundedRectangle(cornerRadius: stage.look == .paper ? 6 : stage.look == .cyber ? 8 : 26, style: .continuous)
        return Button { scene.ask(q) } label: {
            Text(SRPetModeLines.ask[q] ?? "").font(.system(size: SRPetTalk.chipLetter(grown: chipGrown), weight: .medium)).fixedSize().padding(.horizontal, SRPetTalk.chipSide).frame(minHeight: 44).foregroundStyle(colors.ink.color).background(colors.panel.color, in: shape).contentShape(shape)
        }.buttonStyle(.storyPressSilent)  // 点了自己会震
    }

    /// 动手模块做成以后的奖励和按钮，和小游戏的一样。
    private func kitResult(_ won: SRPetModeScene.KitResult) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Canvas { c, size in SRPetModePaint.cookie(c, center: CGPoint(x: size.width / 2, y: size.height / 2), radius: 19) }.frame(width: 40, height: 40).accessibilityElement().accessibilityLabel("一块饼干")
                // 服务器给了什么就写什么；幸运满了没加上，就不写。
                if won.isFirst, let words = stage.gift?.words { Text(words).font(.subheadline.weight(.bold)).foregroundStyle(colors.ink.color).padding(.horizontal, 14).frame(minHeight: 36).background(colors.panel.color, in: Capsule()).transition(.scale.combined(with: .opacity)) }
                if stage.needsRetry { Button { stage.retry() } label: { Text("再试一次").font(.subheadline.weight(.bold)).foregroundStyle(colors.ink.color).padding(.horizontal, 14).frame(minHeight: 44).background(colors.panel.color, in: Capsule()) }.buttonStyle(.storyPress) }
            }.animation(reduced ? nil : .spring(duration: 0.4), value: stage.gift)
            HStack(spacing: 10) {
                SRPetModeAction(title: "再来", colors: colors, isPrimary: false) { stage.send(.pick) }
                SRPetModeAction(title: "回到故事", colors: colors, isPrimary: true) { stage.backToStory() }
            }
        }
    }
}

/// 左上角「故事」：随时回去接着读。玩小游戏的时候也在。
private struct SRPetModeStoryButton: View {
    let stage: SRPetModeStage
    var body: some View {
        Button { stage.send(.close) } label: {
            Text("故事").font(.subheadline.weight(.semibold)).lineLimit(1).padding(.horizontal, 16).frame(minHeight: 44)
                .foregroundStyle(stage.colors.ink.color).background(stage.colors.panel.color, in: RoundedRectangle(cornerRadius: stage.look == .cyber ? 8 : 22)).contentShape(Rectangle())
        }.buttonStyle(.storyPress).accessibilityLabel("回到故事").accessibilityIdentifier("petmode.story")
    }
}

/// 一层台面，跟着每一帧重画。
private struct SRPetModeLayer: View {
    let stage: SRPetModeStage, scene: SRPetModeScene
    @ObservedObject var world: SRPetModeWorld
    let isFront: Bool
    @Environment(\.displayScale) private var displayScale
    var body: some View {
        Canvas { c, size in
            _ = world.frame
            let time = scene.reduced ? 0 : scene.time, art = SRPetArtPaint(camera: scene.camera, store: scene.art, time: time, still: scene.reduced, displayScale: displayScale)
            let paint = SRPetPlayPaint(camera: scene.camera, tone: stage.tone, colors: stage.colors, skin: scene.skin, time: time, ghost: nil, art: art)
            guard isFront else {
                art.store.beginFrame()
                if let r = scene.ringNow { paint.base.ring(r.spot, age: r.age, big: r.big, c) }
                if scene.kit == nil, let item = scene.standing { paint.prop(item, rig: scene.rig, c) }
                if let ball = scene.rolling { paint.shadows([ball], c) }
                if let card = scene.card { art.draw(card, c) }
                return
            }
            paint.small(scene.items, c)
            if let f = scene.flying(to: CGPoint(x: size.width - 48, y: size.height - 140)) { var d = c; d.translateBy(x: f.at.x, y: f.at.y); art.loose(SRPetArtSource.item(f.part.rawValue), unit: f.scale, d) }
            if let age = scene.stampAge { paint.stamp(stage.stop.carry, mark: stage.stop.number, age: age, c) }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
private struct SRPetModeFloor: View {
    let tone: SRGroundTone, scene: SRPetModeScene
    @ObservedObject var world: SRPetModeWorld
    /// 倒影由宠物那一层自己画，这里不再放一份。
    var body: some View { SRGroundView(tone: tone, camera: scene.camera, scroll: world.scroll, light: world.light) { EmptyView() }.petHeight(scene.pet.tall) }
}

/// 它说的话。气泡要让开头顶那张纸，所以不用 SRPetView 自带的那一个。
private struct SRPetModeSpeech: View {
    @ObservedObject var scene: SRPetModeScene
    @ObservedObject var world: SRPetModeWorld
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var size = CGSize(width: 120, height: 46)
    var body: some View {
        let at = SRPetPlace.bubble(head: scene.speechPoint, width: size.width, height: size.height, screen: scene.camera.width, top: 118, shift: 0, gap: 10)
        ZStack {
            switch scene.speech {
            case .none: EmptyView()
            case .dots: SRPetModeDots(tail: at.tail, reduced: reduced).background(ruler).transition(pop)
            case .line(let text): SRPetBubble(text: text, tail: at.tail, widest: scene.speechWidest).background(ruler).id(text).transition(pop)
            }
        }
        .fixedSize()
        .position(x: at.x, y: at.y)
        .animation(reduced ? nil : .timingCurve(0.2, 0.9, 0.3, 1.2, duration: 0.26), value: scene.speech)
        .allowsHitTesting(false).accessibilityHidden(true)   // 说的时候已经念过一遍
    }
    private var pop: AnyTransition { reduced ? .opacity : .asymmetric(insertion: .scale(scale: 0.9).combined(with: .opacity), removal: .opacity) }
    private var ruler: some View { GeometryReader { g in Color.clear.onChange(of: g.size, initial: true) { _, now in size = now } } }
}
/// 它在想：三个点轮着亮。
private struct SRPetModeDots: View {
    let tail: Double, reduced: Bool
    @State private var isOn = false
    var body: some View {
        HStack(spacing: 5) { ForEach(0..<3, id: \.self) { i in Circle().fill(Color(white: 0.07)).frame(width: 7, height: 7).opacity(isOn ? 1 : 0.35).animation(reduced ? nil : .easeInOut(duration: 0.5).repeatForever(autoreverses: true).delay(Double(i) * 0.15), value: isOn) } }
            .padding(.vertical, 18).padding(.horizontal, 18)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.white)
                    .overlay(alignment: .bottom) { RoundedRectangle(cornerRadius: 3).fill(.white).frame(width: 14, height: 14).rotationEffect(.degrees(45)).offset(x: tail, y: 5) }
                    .compositingGroup().shadow(color: .black.opacity(0.18), radius: 12, y: 6)
            }
            .onAppear { isOn = true }
    }
}

private struct SRPetModeCross: Shape { func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); return p } }
/// 齿轮，照网页那一个：一个小圆、一个大圆、八根短齿，画在 24 见方里。
private struct SRPetModeGear: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let k = r.width / 24, mid = CGPoint(x: r.midX, y: r.midY)
        for radius in [3.0, 6.4] { p.addEllipse(in: CGRect(x: mid.x - radius * k, y: mid.y - radius * k, width: radius * 2 * k, height: radius * 2 * k)) }
        for i in 0..<8 { let a = Double(i) * .pi / 4; p.move(to: CGPoint(x: mid.x + cos(a) * 6.5 * k, y: mid.y + sin(a) * 6.5 * k)); p.addLine(to: CGPoint(x: mid.x + cos(a) * 8.8 * k, y: mid.y + sin(a) * 8.8 * k)) }
        return p
    }
}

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
        if stage.stop.leg.playable == .ask, let name = stage.stop.objectName { return "跟\(name)聊聊" }
        if let part { return "把\(part)装上去，\(verb)" }
        return verb
    }
    var body: some View {
        Button(action: action) {
            ZStack {
                if let part = stage.stop.part { SRPetArtIcon(code: SRPetArtSource.item(part.rawValue)).frame(width: 46, height: 46) }
                else if let thing = stage.stop.thing { SRPetArtIcon(code: SRPetArtSource.thing(thing.rawValue)).frame(width: 46, height: 46) }
                else { Canvas { c, size in c.translateBy(x: size.width / 2, y: size.height / 2); SRPetModePaint.tag(stage.stop.leg.part ?? stage.stop.leg.object ?? "", c, 5.4) } }
            }
            .frame(width: 64, height: 64).background(stage.colors.panel.color, in: Circle()).overlay(Circle().strokeBorder(stage.colors.accent.color, lineWidth: isReady ? 3 : 0))
            .offset(y: up ? -9 : 0).rotationEffect(.degrees(up ? -7 : 0))
        }
        .buttonStyle(isReady ? .storyPress : .storyPressSilent)  // 还没到时点了自己会震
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

// MARK: 放进故事页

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
        if let game = scene.game { SRPetModeGameView(stage: stage, scene: scene, game: game).id(ObjectIdentifier(game)) } else {
            SRPetModeView(stage: stage, scene: scene) { SRPetModeFloor(tone: stage.tone, scene: scene, world: scene.world) } pet: { SRPetView(controller: scene.pet) }
        }
    }
}

/// 小游戏的画面，左上角仍然留着「故事」。
private struct SRPetModeGameView: View {
    let stage: SRPetModeStage, scene: SRPetModeScene
    @ObservedObject var game: SRPetPlayStage
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var isIn = false
    var body: some View {
        SRPetPlayView(stage: game)
            .overlay(alignment: .topLeading) { SRPetModeStoryButton(stage: stage).padding(.leading, 16).padding(.top, 8) }
            .opacity(isIn ? 1 : 0).background { stage.colors.ground.color.ignoresSafeArea() }
            .onAppear { if reduced { isIn = true } else { withAnimation(.easeOut(duration: 0.3)) { isIn = true } } }
            .onChange(of: game.outcome) { _, now in scene.played(now) }
    }
}
#endif
