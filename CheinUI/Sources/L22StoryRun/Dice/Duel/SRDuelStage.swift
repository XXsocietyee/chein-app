#if canImport(UIKit)
import SwiftUI

/// 掷骰这一场，铺满全屏。从后往前五层：地、输赢的光、宠物、骰子，最上面字和按钮归这里画。
/// 前四层从外面插进来，都拿同一个镜头；这里只认口子，不认是谁画的。
struct SRDuelStage<Ground: View, Win: View, Pet: View, Die: View>: View {
    @ObservedObject var director: SRDuelDirector
    /// 拎着骰子：故事页这时要关掉左边缘返回。
    @Binding var isHolding: Bool
    /// 摇一摇：外面每摇一次加一。
    var shake: Int
    /// 加成的小图，按名字取；没有就画一颗印记。
    var picture: (String) -> Image?
    private let ground: (SRDuelScene) -> Ground, win: (SRDuelScene) -> Win, pet: (SRDuelScene) -> Pet, die: (SRDuelScene) -> Die
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 整场亮起来了没有：故事那一页先倒下去一截，它才出来。
    @State private var isIn = false
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var shaker = SRDuelShake()

    init(director: SRDuelDirector, isHolding: Binding<Bool>, shake: Int = 0, picture: @escaping (String) -> Image? = { _ in nil },
         @ViewBuilder ground: @escaping (SRDuelScene) -> Ground, @ViewBuilder win: @escaping (SRDuelScene) -> Win,
         @ViewBuilder pet: @escaping (SRDuelScene) -> Pet, @ViewBuilder die: @escaping (SRDuelScene) -> Die) {
        self.director = director; _isHolding = isHolding; self.shake = shake; self.picture = picture
        self.ground = ground; self.win = win; self.pet = pet; self.die = die
    }

    var body: some View {
        GeometryReader { g in
            let edge = g.safeAreaInsets
            let size = CGSize(width: g.size.width + edge.leading + edge.trailing, height: g.size.height + edge.top + edge.bottom)
            ZStack(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    SRDuelBack(scene: director.scene, kind: director.input.kind, dealing: director.deal != nil, ground: ground, win: win, pet: pet, die: die)
                        .accessibilityHidden(true)
                    SRDuelFront(director: director, size: size, picture: picture)
                }
                .opacity(director.isOut || director.recovering ? 0 : 1)
                .allowsHitTesting(!director.recovering)
                .accessibilityHidden(director.recovering)
                .overlay {
                    if let ball = director.ball {
                        SRBallView(job: ball, ink: Color(duel: director.ink.ink), pet: director.input.pet,
                                   feel: director.feel, submit: director.recovered)
                            .padding(.top, edge.top).padding(.bottom, edge.bottom)
                            .background(Color(duel: director.ink.bg))
                            .transition(.opacity)
                    }
                }
                .animation(.linear(duration: reduceMotion ? 0 : 0.4), value: director.isOut)
                // 飞进来、飞回故事里的那颗不跟着淡。
                SRDuelChipLayer(flights: director.flights, skin: director.skin)
            }
            .opacity(isIn || reduceMotion ? 1 : 0)
            .animation(reduceMotion ? nil : .linear(duration: SRDuelLayout.enterFade).delay(SRDuelLayout.enterWait), value: isIn)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .coordinateSpace(.named(SRDuelSpace.name))
            .offset(x: -edge.leading, y: -edge.top)
            .onAppear { begin(size, edge.bottom); isIn = true }
            .onChange(of: size) { _, now in begin(now, edge.bottom) }
        }
        .onChange(of: reduceMotion) { _, on in director.setReduced(on) }
        .onChange(of: shake) { _, _ in director.shakenOutside() }
        // 切后台、按返回、不会再掷了，传感器都立刻停。
        .onChange(of: scenePhase == .active && director.mayStillThrow, initial: true) { _, on in
            if on { shaker.start(for: director) } else { shaker.stop() }
        }
        .onDisappear { shaker.stop(); director.leave() }
    }

    private func begin(_ size: CGSize, _ bottom: CGFloat) {
        guard size.width > 0, size.height > 0 else { return }
        let holding = $isHolding
        director.onHold = { holding.wrappedValue = $0 }
        director.bottomInset = Double(bottom)
        director.resize(width: Double(size.width), height: Double(size.height))
        director.enter(reduced: reduceMotion)
    }
}

enum SRDuelSpace { static let name = "srduel" }

/// 前四层。镜头每一帧都可能动，只有这几层跟着重算。
private struct SRDuelBack<Ground: View, Win: View, Pet: View, Die: View>: View {
    @ObservedObject var scene: SRDuelSceneModel
    let kind: DGRollKind
    let dealing: Bool
    let ground: (SRDuelScene) -> Ground, win: (SRDuelScene) -> Win, pet: (SRDuelScene) -> Pet, die: (SRDuelScene) -> Die

    var body: some View {
        let camera = scene.value.camera, entry = scene.value.entry
        let feet = camera.project(SRDuelLayout.home(camera)), drop = CGFloat(SRDuelLayout.entryDrop(entry, height: camera.height))
        let grown = CGFloat(SRDuelLayout.entryScale(entry, height: camera.height, tall: SRRunSetup.petTall(kind: kind, camera: camera)))
        return ZStack(alignment: .topLeading) {
            ground(scene.value)
            win(scene.value)
            // 刚进来那半秒镜头还在收：宠物由小长大，和骰子一起升到位。地铺满全屏，不跟着挪，免得上边漏一条。
            pet(scene.value)
                .scaleEffect(grown, anchor: UnitPoint(x: feet.x / max(1, camera.width), y: feet.y / max(1, camera.height)))
                .offset(y: drop)
            die(scene.value).offset(y: drop)
                .opacity(dealing ? 0 : 1)
                .allowsHitTesting(!dealing)
        }
    }
}

/// 第 5 层：字、加成、按钮、纸条、横杠，和正在飞的东西。
private struct SRDuelFront: View {
    @ObservedObject var director: SRDuelDirector
    let size: CGSize, picture: (String) -> Image?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            if director.canHurry {
                Color.clear.contentShape(Rectangle()).onTapGesture { director.tap() }.accessibilityHidden(true)
            }
            if director.input.kind == .first, !director.input.lines.lead.isEmpty {
                SRDuelLeadView(lines: director.input.lines.lead, ink: director.ink, width: size.width - 48, isGone: director.isLeadGone)
                    .padding(.bottom, director.footPadding + 10)
                    .frame(width: size.width, height: size.height, alignment: .bottom)
                    .allowsHitTesting(false)
            }
            SRDuelGrainLayer(grains: director.grains, isLight: director.ink.isLight).allowsHitTesting(false).accessibilityHidden(true)
            if director.deal == nil, !director.pieces.isEmpty { SRDuelRow(flights: director.flights, director: director, size: size, picture: picture) }
            foot
            let pointing = director.phase == .waiting && !director.isHeld && !director.isAsking
            SRDuelArrow(die: director.die, pet: director.pet, isPaper: director.look == .paper, camera: director.camera, isOn: pointing)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            if let paper = director.paper { SRDuelPaper(paper: paper, ink: director.ink, director: director, size: size) }
            SRDuelFlightLayer(flights: director.flights, ink: director.ink)
            spokenDie
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private var foot: some View {
        VStack(spacing: SRDuelType.gap) {
            if let deal = director.deal {
                SRDuelDealView(director: director, deal: deal).duelLowShade(director.ink).padding(.bottom, 22)
            }
            SRDuelActions(director: director).frame(minHeight: 54)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, director.footPadding)
        .frame(width: size.width, height: size.height, alignment: .bottom)
    }

    /// 旁白用的骰子：轮到你时它就是「掷」。
    private var spokenDie: some View {
        let spot = director.camera.project(SRDuelLayout.ground(x: Double(size.width) / 2, y: director.camera.line(0.93), height: 0, camera: director.camera))
        let mine = director.phase == .waiting
        return Color.clear
            .frame(width: 132, height: 132)
            .accessibilityElement()
            .accessibilityLabel(mine ? "掷" : "骰子")
            .accessibilityValue(value)
            .accessibilityAddTraits(mine ? .isButton : [])
            .accessibilityAction { if mine { director.throwByButton() } }
            .accessibilityHidden(director.phase == .dealing || director.phase == .clue)
            .accessibilitySortPriority(mine ? 2 : 0)
            .position(x: spot.x, y: spot.y - 50)
            .allowsHitTesting(false)
    }
    private var value: String {
        switch director.phase {
        case .waiting: director.input.lines.say + director.pieces.map { "，" + $0.spoken }.joined()
        case .rolling: "正在滚"
        default: director.shownReceipt.map { SRDuelLines.spoken($0) } ?? ""
        }
    }
}

/// 按钮那一格：认了和再掷、收进背包、出发。一次只有一件要做的事。
private struct SRDuelActions: View {
    @ObservedObject var director: SRDuelDirector

    var body: some View {
        if let receipt = director.shownReceipt, director.askLuck != nil, receipt.rerolls != nil {
            SRDuelDecisions(director: director, receipt: receipt)
        } else if let luck = director.askLuck {
            let part = SRDuelAskType.widths(director.camera.width)
            HStack(spacing: CGFloat(SRDuelAskType.gap)) {
                Button { director.acceptTapped() } label: {
                    SRDuelLabel(text: "认了", size: 16, weight: .medium, isBusy: director.isBusy, color: director.ink.ink)
                        .padding(.horizontal, CGFloat(SRDuelAskType.inset))
                        .frame(width: CGFloat(part.quit), height: CGFloat(SRDuelAskType.height))
                        .background(SRDuelAskType.plate.fill(Color(duel: director.ink.panel)))
                }
                .buttonStyle(SRDuelPress())
                .disabled(director.isBusy)
                SRDuelStarButton(director: director, luck: luck, width: CGFloat(part.again))
            }
            // 比平常那一格高出来的往上伸，上面的东西不跟着挪。
            .padding(.top, CGFloat(54 - SRDuelAskType.height))
            // 高是定死的：字再大就从按钮里顶出去了。
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        } else if director.paper?.isMine == true {
            wide("收进背包") { director.keepClue() }
        } else if let deal = director.deal {
            // 按下去马上没了；没交成再还回来。
            if director.phase == .dealing, !director.isBusy {
                // 东西都停住了它才浮上来。
                if deal.canGo { wide("出发") { director.setOff() }.modifier(SRDuelRise()) } else { Color.clear.frame(height: 54).allowsHitTesting(false) }
            } else {
                SRDuelWaiting(isBusy: director.isBusy, color: director.ink.ink)
            }
        } else {
            Color.clear.frame(height: 54).allowsHitTesting(false)
        }
    }

    private func wide(_ title: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            SRDuelLabel(text: title, size: 17, weight: .semibold, isBusy: false, color: director.ink.bg)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Capsule().fill(Color(duel: director.ink.ink)))
        }
        .buttonStyle(SRDuelPress())
        .scaleEffect(pulse)
    }

    /// 「收进背包」自己鼓一下。
    private var pulse: CGFloat {
        guard director.deal == nil, let t = director.hint else { return 1 }
        return CGFloat(1 + 0.03 * max(0, sin(t / SRDuelLayout.hintLength * 2 * .pi)))
    }
}

/// 从下面浮上来一点，0.3 秒。
private struct SRDuelRise: ViewModifier {
    @State private var isUp = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.opacity(isUp || reduceMotion ? 1 : 0).offset(y: isUp || reduceMotion ? 0 : 14)
            .animation(reduceMotion ? nil : .timingCurve(0.2, 0.8, 0.3, 1, duration: 0.3), value: isUp)
            .onAppear { isUp = true }
    }
}

/// 「出发」交出去以后空出来的那一格。平常一眨眼就过；网慢得看得出来了才亮三个点，免得像卡住。
private struct SRDuelWaiting: View {
    let isBusy: Bool, color: String
    @State private var isLate = false

    var body: some View {
        SRDuelLabel(text: "出发", size: 17, weight: .semibold, isBusy: true, color: color)
            .frame(maxWidth: .infinity, minHeight: 54)
            .opacity(isBusy && isLate ? 1 : 0)
            .allowsHitTesting(false)
            .task {
                try? await Task.sleep(for: .milliseconds(600))
                if !Task.isCancelled { isLate = true }
            }
    }
}

private struct SRDuelDecisions: View {
    @ObservedObject var director: SRDuelDirector
    let receipt: DGReceipt
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let row = size.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        row {
            action(receipt.needsBall ? "去摇球" : "再掷 ⚡︎ \(receipt.after.stamina)", primary: true) {
                if receipt.needsBall { director.recoverTapped() } else { director.rerollTapped() }
            }
            .accessibilityLabel(receipt.needsBall ? "没有体力了，去摇球" : "再掷，花 1 点体力，还有 \(receipt.after.stamina) 点")
            if receipt.offersPoint {
                action("+1 ★ \(receipt.after.luck)", perform: director.addPointTapped)
                    .accessibilityLabel("花 1 点幸运加 1，还有 \(receipt.after.luck) 点")
            }
            action("认了", perform: director.acceptTapped)
        }
        .disabled(director.isBusy || director.recovering)
    }

    private func action(_ title: String, primary: Bool = false, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Text(title).font(.headline).monospacedDigit().minimumScaleFactor(0.75)
                .foregroundStyle(Color(duel: primary ? director.ink.bg : director.ink.ink))
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Color(duel: primary ? director.ink.ink : director.ink.panel), in: Capsule())
        }.buttonStyle(.plain)
    }
}

/// 「认了」和「再掷」那一排的尺寸，照网页 .is-ask 最后生效的那几条。
enum SRDuelAskType {
    static let height = 76.0, gap = 10.0, side = 24.0, inset = 6.0, word = 17.0, wordGap = 8.0, costGap = 7.0, starGap = 1.0, arrow = 8.0
    static var plate: RoundedRectangle { RoundedRectangle(cornerRadius: 26) }
    /// 左边占 1 份，右边占 2.2 份；网页是先扣掉「认了」两边的空再分，所以它实际宽一点。
    static func widths(_ screen: Double) -> (quit: Double, again: Double) {
        let one = max(0, screen - side * 2 - gap - inset * 2) / 3.2
        return (one + inset * 2, one * 2.2)
    }
    /// 四颗、五颗时小一号，375 宽才放得下。
    static func edge(_ luck: Int) -> Double { luck > 3 ? 17 : 20 }
    /// 第 i 颗实的星在屏幕哪里。平常用量到的，还没量到才用它。bottom 是按钮的下沿。
    static func star(_ i: Int, of luck: Int, width: Double, bottom: Double) -> CGRect {
        let part = widths(width), e = edge(luck), n = Double(luck), row = 2 * (n * e + (n - 1) * starGap) + 2 * costGap + arrow
        let x = side + part.quit + gap + (part.again - row) / 2 + Double(i) * (e + starGap)
        return CGRect(x: x, y: bottom - height + (height - word - wordGap - e) / 2 + word + wordGap, width: e, height: e)
    }
}

/// 再掷，写清要花什么：左边几颗实的，花完剩右边同样多的空位。
private struct SRDuelStarButton: View {
    @ObservedObject var director: SRDuelDirector
    let luck: Int, width: CGFloat
    /// 从它出来那一刻开始数，头一下总是从原来大小鼓起来。
    @State private var born = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion || director.isBusy)) { time in
            Button { director.rerollTapped() } label: {
                VStack(spacing: CGFloat(SRDuelAskType.wordGap)) {
                    SRDuelLabel(text: "再掷", size: CGFloat(SRDuelAskType.word), weight: .semibold, isBusy: false, color: director.ink.ink)
                    cost
                }
                .frame(width: width, height: CGFloat(SRDuelAskType.height))
                .background(SRDuelAskType.plate.fill(Color(duel: director.ink.panel)))
                // 不会动的时候用一圈亮边说「就是它」。
                .overlay { if reduceMotion { SRDuelAskType.plate.strokeBorder(Color(duel: SRDuelInk.luck), lineWidth: 3) } }
            }
            .buttonStyle(SRDuelPress())
            .accessibilityLabel("再掷一次，花光 \(luck) 颗幸运，剩 0 颗")
            .scaleEffect(reduceMotion ? 1 : Self.beat(max(0, time.date.timeIntervalSince(born))))
        }
        .opacity(director.isBusy ? 0.35 : 1)
        .disabled(director.isBusy)
    }

    private var cost: some View {
        let edge = CGFloat(SRDuelAskType.edge(luck)), ink = Color(duel: director.ink.ink)
        return HStack(spacing: CGFloat(SRDuelAskType.costGap)) {
            HStack(spacing: CGFloat(SRDuelAskType.starGap)) {
                ForEach(0..<max(1, luck), id: \.self) { i in
                    SRDuelStar().fill(Color(duel: SRDuelInk.luck)).frame(width: edge, height: edge)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(SRDuelSpace.name)) } action: { director.starFrames[i] = $0 }
                }
            }
            SRDuelToward().stroke(ink, style: StrokeStyle(lineWidth: 2.6 * 2 / 3, lineCap: .round, lineJoin: .round)).opacity(0.7)
                .frame(width: CGFloat(SRDuelAskType.arrow), height: 14)
            HStack(spacing: CGFloat(SRDuelAskType.starGap)) {
                ForEach(0..<max(1, luck), id: \.self) { _ in
                    SRDuelStar().stroke(ink, style: StrokeStyle(lineWidth: 1.7 * edge / 24, lineJoin: .round)).opacity(0.62).frame(width: edge, height: edge)
                }
            }
        }
    }

    /// 1.1 秒跳两下。
    static func beat(_ seconds: Double) -> CGFloat {
        let u = (seconds / 1.1).truncatingRemainder(dividingBy: 1), keys: [(Double, Double)] = [(0, 1), (0.12, 1.07), (0.24, 1), (0.36, 1.04), (0.48, 1), (1, 1)]
        let i = max(1, keys.firstIndex { $0.0 >= u } ?? 5), a = keys[i - 1], b = keys[i]
        return CGFloat(a.1 + (b.1 - a.1) * SRDuelLayout.ease((u - a.0) / (b.0 - a.0)))
    }
}

/// 「花完变成」那个尖角，网页画在 12 × 20 的格子里。
private struct SRDuelToward: Shape {
    func path(in rect: CGRect) -> Path {
        let k = min(rect.width / 12, rect.height / 20)
        var p = Path()
        p.addLines([(2, 3), (9, 10), (2, 17)].map { CGPoint(x: rect.midX + ($0.0 - 6) * k, y: rect.midY + ($0.1 - 10) * k) })
        return p
    }
}

/// 按钮上的字；交给服务器还没回来时换成三个点。
struct SRDuelLabel: View {
    let text: String, isBusy: Bool, color: String, weight: Font.Weight
    @ScaledMetric private var size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(text: String, size: CGFloat, weight: Font.Weight, isBusy: Bool, color: String) {
        self.text = text; self.weight = weight; self.isBusy = isBusy; self.color = color
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    var body: some View {
        Text(text).font(.system(size: size, weight: weight)).lineLimit(1).minimumScaleFactor(0.5).duelLine(size)
            .foregroundStyle(Color(duel: color))
            .opacity(isBusy ? 0 : 1)
            .overlay {
                if isBusy {
                    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { time in
                        HStack(spacing: 5) {
                            ForEach(0..<3, id: \.self) { i in
                                Circle().fill(Color(duel: color)).frame(width: 7, height: 7)
                                    .opacity(reduceMotion ? 0.8 : Self.wave(time.date.timeIntervalSinceReferenceDate, i))
                            }
                        }
                    }
                }
            }
            .accessibilityLabel(isBusy ? "\(text)，正在交" : text)
    }

    private static func wave(_ seconds: Double, _ i: Int) -> Double {
        let phase: Double = seconds.truncatingRemainder(dividingBy: 1) * 2 * .pi - Double(i) * 0.95
        return 0.55 + 0.45 * sin(phase)
    }
}

struct SRDuelPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.97 : 1).contentShape(Rectangle())
    }
}

/// 给故事那一页用：开掷时绕着底边倒下去成了地面，掷完再立起来。
struct SRDuelPage: ViewModifier {
    let isRolling: Bool, look: DGLook, camera: DGCamera, insets: EdgeInsets?
    @State private var progress: Double

    init(isRolling: Bool, look: DGLook, camera: DGCamera, insets: EdgeInsets? = nil) {
        self.isRolling = isRolling; self.look = look; self.camera = camera; self.insets = insets
        _progress = State(initialValue: isRolling ? 1 : 0)
    }
    func body(content: Content) -> some View {
        content.groundFold(progress, look: look, camera: camera, insets: insets)
            .onChange(of: isRolling) { _, on in
                withAnimation(.linear(duration: on ? SRGroundFold.fallDuration : SRGroundFold.riseDuration)) { progress = on ? 1 : 0 }
            }
    }
}
extension View {
    /// isRolling：这一场开着；导演叫 onFinish 的时候就可以换成 false。
    func duelPage(isRolling: Bool, look: DGLook, camera: DGCamera, insets: EdgeInsets? = nil) -> some View { modifier(SRDuelPage(isRolling: isRolling, look: look, camera: camera, insets: insets)) }
}

extension SRDuelDirector {
    /// 真骰子的画布、真宠物和导演用同一个镜头。
    func drive(_ stage: SRDieStage, pet: SRPetController? = nil) {
        stage.camera = camera; pet?.camera = camera
        onCamera = { [weak stage, weak pet] in stage?.camera = $0; pet?.camera = $0 }
    }
}
#endif
