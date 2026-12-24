#if canImport(UIKit)
import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 掷骰整场：骰子、宠物、地面、输赢、反馈都在里面，故事页盖上它就能玩。
///
/// 放法：故事那一页套 `.duelPage(isRolling:look:camera:)`，这个铺在它上面、铺满全屏；故事的底图留在最后面。
/// - onFinish：结果定了，故事那页可以立起来。只叫一次。
/// - onGone：全收干净了，可以把这个 View 拿掉。提前拿掉也行，等于中途离开，不会有人被挂住。
/// - 返回：左上角和左边缘都归这一场管，骰子滚着也在。没掷完叫 onBack（故事立起来，那颗小骰子留着，点它再开这一场就接着），然后照样 onGone。
struct SRRunScene: View {
    let pet: DGPet, look: DGLook, palette: DGPalette, kind: DGRollKind, need: Int, bonuses: [DGBonus], stats: DGStats
    let clue: String, lines: SRDuelLines?, server: any SRDuelServer, origin: CGRect?, known: DGReceipt?
    let shake: Int, hapticsEnabled: () -> Bool, picture: (String) -> Image?
    @Binding var isHolding: Bool
    let onLanded: (DGReceipt) -> Void, onFinish: (DGReceipt) -> Void, onGone: () -> Void, onBack: () -> Void
    let title: String, home: () -> CGRect?, onPet: (CGRect) -> Bool
    let split: DGStats?, onSplit: (DGStats) -> Void

    @State private var kit: SRRunKit?
    @State private var isFinished = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.srHushed) private var hushed
    @Environment(\.srEntrance) private var entrance

    /// - clue：开局赢了给看的线索，没有就空着。lines：发布者写的话，nil 用草稿。
    /// - origin：从故事里哪儿飞起来（整屏坐标，SRDieMarkButton 给的那个；结尾用 SRRunSetup.endOrigin）；nil 是从上面掉下来。
    /// - known：上次走到一半、服务器上已经有的这一掷。有就直接演结果，不再扔。
    /// - isHolding：拎着骰子，这时关掉左边缘返回。shake：摇一摇，外面每摇一次加一。picture：加成的小图。
    /// - title：左上角返回后面那几个字。home：按返回那一刻，故事里那颗小骰子在屏幕哪里；没有就只淡掉。
    /// - split：上次分到一半留下的分法。onSplit：每拨一格叫一次。
    /// - onPet：收场时台上那只在屏幕哪里。故事页有右下角那只就接过去、答 true，台上的马上不画；没有就跟着这一屏淡掉。
    /// - onLanded：飞回去的那颗落到字后面了，故事里那颗这时换成结果。
    init(pet: DGPet, look: DGLook, palette: DGPalette, kind: DGRollKind, need: Int, bonuses: [DGBonus] = [], stats: DGStats, clue: String = "",
         lines: SRDuelLines? = nil, server: any SRDuelServer, origin: CGRect? = nil, known: DGReceipt? = nil, isHolding: Binding<Bool>, shake: Int = 0,
         hapticsEnabled: @escaping () -> Bool = { true }, picture: @escaping (String) -> Image? = { _ in nil },
         onLanded: @escaping (DGReceipt) -> Void = { _ in }, title: String = "", home: @escaping () -> CGRect? = { nil }, onFinish: @escaping (DGReceipt) -> Void, onBack: @escaping () -> Void = {}, onPet: @escaping (CGRect) -> Bool = { _ in false },
         split: DGStats? = nil, onSplit: @escaping (DGStats) -> Void = { _ in }, onGone: @escaping () -> Void) {
        self.pet = pet; self.look = look; self.palette = palette; self.kind = kind; self.need = need; self.bonuses = bonuses; self.stats = stats
        self.clue = clue; self.lines = lines; self.server = server; self.origin = origin; self.known = known
        self.shake = shake; self.hapticsEnabled = hapticsEnabled; self.picture = picture; _isHolding = isHolding
        self.onLanded = onLanded; self.onFinish = onFinish; self.onGone = onGone
        self.title = title; self.home = home; self.onBack = onBack; self.onPet = onPet; self.split = split; self.onSplit = onSplit
    }

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                if let kit {
                    stage(kit).id(ObjectIdentifier(kit))
                    // 不套镜头：推近和震动的时候它不动。
                    SRRunBar(look: look, palette: palette, title: title, director: kit.director, isHolding: isHolding) { back(g) }.hushedOnEntrance()
                }
            }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear { build(g) }
                .onChange(of: g.size) { _, _ in build(g) }
                .onChange(of: hushed) { _, now in kit?.director.isCovered = now }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("掷骰，\(pet.name)掷了 \(need)")
                .onDisappear { kit?.close(); isFinished = isFinished || kit?.isFinished == true; kit = nil }
        }
    }

    /// 故事那页的 `.duelPage` 要和这一场用同一个镜头：整屏多大就传多大。
    static func camera(_ screen: CGSize) -> DGCamera { DGCamera(width: Double(screen.width), height: Double(screen.height)) }

    private func stage(_ kit: SRRunKit) -> some View {
        SRDuelStage(director: kit.director, isHolding: $isHolding, shake: shake, picture: picture) { scene in
            let ground = { (camera: DGCamera) in var seen = scene; seen.camera = camera; return SRWinGround(stage: kit.win, look: look, palette: palette, scene: seen) }
            if let entrance { StoryEntranceGround(lens: entrance, camera: scene.camera, ground: ground) } else { ground(scene.camera) }
        } win: { scene in
            SRWinLayer(stage: kit.win).id(scene.camera.height).winLens(kit.win)   // 它自己不看镜头变没变，转屏时重铺
        } pet: { scene in
            ZStack(alignment: .topLeading) {
                SRPetView(controller: kit.pet, top: 112).modifier(SRRunPetTurn(win: kit.win, pet: kit.pet)).winPetLight(kit.win)
                SRPetDyeLayer(dice: kit.dice, pet: kit.pet, win: kit.win, tone: kit.win.tone)
            }
            .winLens(kit.win).enters(entrance, scene.camera)
        } die: { scene in
            ZStack {
                SRDieLayer(stage: kit.dice, enabled: kit.director.canTouchDie, onHold: { kit.director.held($0) }, onToss: { kit.director.tossed() }, onMiss: { kit.director.tap() })
                SRWinFront(stage: kit.win).id(scene.camera.height)
            }
            .winLens(kit.win).enters(entrance, scene.camera)
            // 字不套镜头：推近的时候它不动。
            SRWinWordView(model: kit.verdict.word, look: look, palette: palette, width: scene.camera.width)
        }
    }

    private func back(_ g: GeometryProxy) {
        let edge = g.safeAreaInsets, at = g.frame(in: .global)
        kit?.director.retreat(to: home().map { (x: Double($0.midX - at.minX + edge.leading), y: Double($0.midY - at.minY + edge.top), width: Double($0.width)) })
    }

    /// 被别的页盖住再回来，会重新开一场：掷过的那一次服务器记着，再扔还是那张回执。
    private func build(_ g: GeometryProxy) {
        guard kit == nil, g.size.width > 0, g.size.height > 0 else { return }
        if isFinished { return onGone() }   // 结果早就交出去了，不再演第二遍
        let edge = g.safeAreaInsets, at = g.frame(in: .global)
        let screen = CGSize(width: g.size.width + edge.leading + edge.trailing, height: g.size.height + edge.top + edge.bottom)
        let from = origin.map { (x: Double($0.midX - at.minX + edge.leading), y: Double($0.midY - at.minY + edge.top), width: Double($0.width)) }
        kit = SRRunKit(self, screen: screen, corner: CGPoint(x: at.minX - edge.leading, y: at.minY - edge.top), origin: from, reduced: reduced)
        kit?.director.isCovered = hushed
        guard let entrance, let dice = kit?.dice else { return }
        dice.entrance = entrance.pose
        entrance.onMove = { [weak dice] in dice?.entrance = $0 }
    }
}

private extension View {
    /// 从票夹进来的才有。这一场里有没有不会变。
    @ViewBuilder func enters(_ lens: StoryEntranceLens?, _ camera: DGCamera) -> some View { if let lens { modifier(StoryEntrancePose(lens: lens, camera: camera)) } else { self } }
}

/// 比出高下以后，宠物闻自己那颗、戳自己那颗，要朝着它。图只画了一个朝向，整层照着它站的地方翻过来；说着话时不翻，字会反。
private struct SRRunPetTurn: ViewModifier {
    @ObservedObject var win: SRWinStage
    @ObservedObject var pet: SRPetController
    func body(content: Content) -> some View {
        let turned = win.outside.petFlip && pet.bubble == nil && !pet.walk.isWalking
        content.scaleEffect(x: turned ? -1 : 1, y: 1, anchor: UnitPoint(x: pet.camera.project(pet.spot).x / max(1, pet.camera.width), y: 0.5))
            .opacity(pet.isHandedOver ? 0 : 1).animation(nil, value: pet.isHandedOver)
    }
}

/// 左上角的返回和题目，和故事那页的顶栏一个位置。这一场在，系统的边缘返回就归它，不会一下退出主题。
private struct SRRunBar: View {
    let look: DGLook, palette: DGPalette, title: String
    @ObservedObject var director: SRDuelDirector
    let isHolding: Bool, act: () -> Void

    var body: some View {
        HStack(spacing: StoryBarLayout.titleGap) {
            Button(action: act) {
                StoryBackMark(face: StoryBackFace(look: Look(rawValue: look.rawValue)!, palette: Palette(rawValue: palette.rawValue)!), ink: Color(duel: director.ink.ink)).padding(1).contentShape(Circle())
            }
            .buttonStyle(.storyPress)
            .accessibilityLabel("返回")
            .accessibilityIdentifier("nav.back")
            if !title.isEmpty { Text(title).font(.custom("PingFangSC-Semibold", fixedSize: 14.5)).lineLimit(1).duelTitleShadow(director.ink).accessibilityAddTraits(.isHeader) }
        }
        .foregroundStyle(Color(duel: director.ink.ink))
        .duelTopShade(director.ink, side: StoryBackFace.left - 1)
        // 看得见的返回钮是 42，点得到的是 44，两边各多 1
        .padding(.horizontal, StoryBackFace.left - 1)
        .padding(.top, StoryBackFace.top - 1)
        .opacity(director.isOut ? 0 : 1)
        .allowsHitTesting(!director.isOut)
        .navigationBarBackButtonHidden(true)
        .cheinSystemSwipeBack(false)
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: true) }
        #if os(iOS)
        .background(StoryEdgeSwipe(enabled: !isHolding && !director.isOut, onSwipe: act).frame(width: 0, height: 0).accessibilityHidden(true))
        #endif
    }
}
#endif
