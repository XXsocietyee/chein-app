import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 一道题，盖在故事页上，不是新页面。铺满全屏；返回按钮仍是故事页自己的。
///
/// 按返回先给 `returning`，字收回故事以后它叫 `host.returned`，那时再把 `shown` 改成 false。别拿掉这个视图：题没做完，摆好的东西就还在。
/// 换一道题用 `.id(question.id)`。`pet`、`feel` 两个插槽由 app-dice 组的 `SRPetVisitView`、`SRFeelOverlay` 填。
public struct QZQuestionScreen<PetSlot: View, FeelSlot: View>: View {
    private let question: QZQuestion, scope: String, look: Look, palette: Palette, pet: Pet
    private let shown: Bool, returning: Bool, hearts: Int?, missedBefore: Bool, passed: QZVerdict?, answer: QZPayload?, judge: QZJudge?
    private let glyphs: [QZGlyph], sentenceEnd: CGPoint?, topInset: Double?, reducedMotion: Bool?
    private let outbox: any QZOutbox, host: QZQuestionHost
    private let font: (Double, Font.Weight) -> Font
    private let petSlot: (QZPetVisit, Bool) -> PetSlot, feelSlot: (QZShellFeel) -> FeelSlot
    @State private var model: QZQuestionModel?

    /// - scope: 账号加这一局，存没送到的答案用，换号换局读不到别人的。
    /// - hearts: 现在还剩几颗心（服务器给的），没有生命这回事就给 nil。
    /// - passed、answer: 打开之前服务器就说做完了，直接看回应。
    /// - judge: 连线、分类、排序、选字，服务器已经判到哪了（`run.judge`）。
    /// - glyphs: 正在读的那几行字（`QZGlyph.collect`）；没有就给空，从 `sentenceEnd` 展开。
    /// - topInset: 状态栏或灵动岛的高度；故事页有导航栏、安全区偏大时才要给。
    /// - reducedMotion: 不给就跟系统的「减弱动态效果」。
    /// - petVisit: 第二个参数是现在该不该说话。
    public init(question: QZQuestion, scope: String, look: Look, palette: Palette, pet: Pet, shown: Bool = true, returning: Bool = false, hearts: Int? = nil,
                missedBefore: Bool = false, passed: QZVerdict? = nil, answer: QZPayload? = nil, judge: QZJudge? = nil,
                glyphs: [QZGlyph] = [], sentenceEnd: CGPoint? = nil, topInset: Double? = nil, reducedMotion: Bool? = nil,
                outbox: any QZOutbox, host: QZQuestionHost, font: ((Double, Font.Weight) -> Font)? = nil,
                @ViewBuilder petVisit: @escaping (QZPetVisit, Bool) -> PetSlot, @ViewBuilder feel: @escaping (QZShellFeel) -> FeelSlot) {
        self.question = question; self.scope = scope; self.look = look; self.palette = palette; self.pet = pet
        self.shown = shown; self.returning = returning; self.hearts = hearts; self.missedBefore = missedBefore; self.passed = passed; self.answer = answer; self.judge = judge
        self.glyphs = glyphs; self.sentenceEnd = sentenceEnd; self.topInset = topInset; self.reducedMotion = reducedMotion; self.outbox = outbox; self.host = host
        SkinFont.prepare()
        self.font = font ?? { size, weight in SkinFont.body(look, size, weight: weight) }
        petSlot = petVisit; feelSlot = feel
    }

    public var body: some View {
        GeometryReader { geo in
            let inset = geo.safeAreaInsets
            let layout = QZShellLayout(width: geo.size.width, height: geo.size.height + inset.top + inset.bottom,
                                       safeTop: topInset ?? Double(inset.top), safeBottom: inset.bottom)
            ZStack(alignment: .topLeading) {
                if let model {
                    QZQuestionStage(model: model, layout: layout, look: look, palette: palette, pet: pet, shown: shown, returning: returning, hearts: hearts,
                                    glyphs: glyphs, sentenceEnd: sentenceEnd, reducedMotion: reducedMotion, host: host, font: font, petSlot: petSlot, feelSlot: feelSlot)
                }
            }
            .environment(\.qzStoryScope, scope)
            .frame(width: layout.width, height: layout.height, alignment: .topLeading)
            .offset(y: -inset.top)
        }
        .ignoresSafeArea(.keyboard)
        .opacity(shown ? 1 : 0)
        .allowsHitTesting(shown)
        .accessibilityHidden(!shown)
        // 再点开时马上就在：字要从故事的原处接着动，不能跟着整层淡进来
        .animation(shown ? nil : .easeOut(duration: QZShellTime.leave), value: shown)
        .onAppear {
            guard model == nil else { return }
            model = QZQuestionModel(question: question, scope: scope, missedBefore: missedBefore, passed: passed, answer: answer, judge: judge, outbox: outbox, host: host)
        }
    }
}

public extension QZQuestionScreen where PetSlot == EmptyView, FeelSlot == EmptyView {
    /// 打开之前先问：这份题面，这个画面收不收得下。收不下就用现有的画面。
    nonisolated static func canStart(_ question: QZQuestion, look: Look) -> Bool { QZShell.canStart(question, look: look) }
}

private struct QZQuestionStage<PetSlot: View, FeelSlot: View>: View {
    let model: QZQuestionModel, layout: QZShellLayout, look: Look, palette: Palette, pet: Pet, shown: Bool, returning: Bool, hearts: Int?
    let glyphs: [QZGlyph], sentenceEnd: CGPoint?, reducedMotion: Bool?, host: QZQuestionHost
    let font: (Double, Font.Weight) -> Font
    let petSlot: (QZPetVisit, Bool) -> PetSlot, feelSlot: (QZShellFeel) -> FeelSlot
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @Environment(\.qzStoryScope) private var storyScope
    @Environment(\.storyNetBacks) private var netBacks

    /// 系统字号放大了多少，乘 100。
    @ScaledMetric(relativeTo: .body) private var hundred: Double = 100
    /// 题面整块多高，上下补的都算。
    @State private var titleHeight: Double = 0
    @State private var titleShown = false
    /// 分类题太满，题面换成 16.5 号。换了就不换回来，免得来回跳（网页也是加上就不拿掉）。
    @State private var isTitleTight = false
    /// 题面底下那句话现在多高。
    @State private var messageHeight: Double = 0
    /// 题整块让到哪了；手还按着时不动。
    @State private var yielded = QZShellYield()
    /// 缩的时候绕哪一条横线。
    @State private var yieldTop: Double = 0
    @GestureState private var isPressing = false
    @State private var veiled = false
    @State private var bodyShown = false
    @State private var backAt: Date?
    @State private var vanished = false
    @Environment(\.feelIsDice) private var isDice
    @State private var unfold: Double = 0
    @State private var itemHeight: Double = 0
    @State private var replyHeight: Double = 0
    @State private var lifted = false
    @State private var replyShown = false
    @State private var flight: QZShellLayout.Reading?
    @State private var ending = false

    private var shell: QZShell { model.shell }
    private var reduced: Bool { reducedMotion ?? systemReduced }
    private var context: QZContext {
        var c = QZContext(look: look, palette: palette, pet: pet, reduced: reduced, width: layout.width,
                          top: isCovered ? layout.questionTop : layout.questionBottom(box: titleHeight, scale: textScale, type: titleType), bottom: layout.bodyBottom + QZShellLayout.slack(shell.question.body.kind, isDot: isCovered))
        c.refusals = shell.refusals; c.lastPick = shell.lastPick; c.isDice = isDice
        return c
    }
    private var textScale: Double { hundred / 100 }
    private var titleType: QZShellType { isTitleTight ? .tightTitle : .title }
    /// 剧情选择的标题比别的题面粗一档，和网页一样（600，别的 500）。
    private var titleWeight: Font.Weight { shell.question.body.kind == .story ? .semibold : .medium }

    /// 题面底下现在写着的那句话多高；「再交一次」也占这一处，各题本来就给它留着地方。
    private var wordsHeight: Double { isCovered || shell.phase == .unsent || shell.feedback(model.now).isEmpty ? 0 : messageHeight }
    private struct YieldStep: Equatable { var message: Double, isWrong: Bool, top: Double, isHeld: Bool }
    private var yieldStep: YieldStep {
        YieldStep(message: wordsHeight, isWrong: shell.message?.tone == .wrong, top: context.top, isHeld: (isPressing || shell.isDragging) && !shell.phase.isOver)
    }

    /// 话出来了、没了、手抬起来了：看看题该让到哪。下一步一来，这一步就作废。
    private func follow(_ step: YieldStep) async {
        var goal = QZShellYield()
        let box = shell.stage == .live ? QZQuestionPlace.box(shell.question, context, screen: layout.height, message: step.message, isWrong: step.isWrong) : nil
        if let box { goal = .target(box, asked: step.top, message: step.message, screen: layout.height) }
        model.yields(to: goal, box: box)
        guard let wait = QZShellYield.wait(from: yielded, to: goal, isHeld: step.isHeld) else { return }
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        guard !Task.isCancelled else { return }
        if let box, goal.scale < 1 { yieldTop = box.top }
        ease(.timingCurve(0.2, 0.8, 0.4, 1, duration: QZShellYield.seconds)) { yielded = goal }
    }

    /// 分类：这一轮的句子排下来太挤，题面就缩小。
    private func checkTitle() {
        guard !isTitleTight, titleHeight > 0, let l = QZQuestionPlace.sorting(shell.question, context), QZShellType.isTooFull(l) else { return }
        isTitleTight = true
    }
    private var ink: Color { Color(context.skin.ink) }
    /// 圆形句号：整屏归它画，题面、回应、提示的字都不在外壳这里。
    private var isCovered: Bool { QZShell.isCovered(shell.question, look) }
    /// 句号那一屏现在的底色和字色；别的题、做完以后都是 nil。
    private var page: QZBarColors? {
        guard isCovered, shell.stage == .live, let k = model.tint.page else { return nil }
        return QZBarColors(k == 0 ? QZChoiceDotView.page(context) : .of(context.skin, k))
    }
    private var bar: QZBarColors? { shown && !returning ? page : nil }
    /// 盖在题上面的几样用的字色、底色。
    private var topInk: Color { page.map { Color($0.ink) } ?? ink }
    private var topGround: Color { Color(page?.ground ?? context.skin.ground) }
    private var hasTable: Bool { shell.question.table != nil }
    /// 题的画面自己摆不回去的，才用成品顶着。
    private var showsRestored: Bool { shell.isRestored && isWaiting && !QZShell.putsBack(shell.question.body.kind) }
    private var readied: (@MainActor @Sendable () -> Void)? {
        let model = self.model
        return { [weak model] in model?.ready() }
    }
    /// 提示那句：句号自己写在题面下面。
    private var dotStory: QZChoiceDotStory {
        QZChoiceDotStory(glyphs: glyphs, end: sentenceEnd, hint: shell.message?.tone == .hint ? shell.messageText(model.now) : "")
    }
    private var isReading: Bool { shell.stage == .reading || shell.stage == .landing || shell.stage == .closed }
    private var isWaiting: Bool { shell.phase == .unsent || shell.phase == .sending }

    var body: some View {
        ZStack(alignment: .topLeading) {
            veil
            ZStack(alignment: .topLeading) {
                if !isReading { live.transition(.opacity) }
            }
            .frame(width: layout.width, height: layout.height, alignment: .topLeading)
            .clipShape(QZUnfoldShape(center: unfoldFrom, radius: unfold))
            if let backAt {
                QZShellEnterView(enter: entrance, start: backAt, context: context, font: font, isReturning: true)
            } else if let start = model.entranceStart {
                QZShellEnterView(enter: entrance, start: start, context: context, font: font)
            }
            if isReading { reading }
            petLayer
            feelLayer
        }
        .frame(width: layout.width, height: layout.height, alignment: .topLeading)
        .animation(reduced ? nil : .easeOut(duration: 0.25), value: isReading)
        .onAppear(perform: open)
        // 题面量好高度以后才知道题摆在哪
        .task(id: context) { if shell.stage == .entering, titleHeight > 0 { await QZQuestionWarm.draw(shell.question, context, scope: storyScope) } }
        .onChange(of: shell.stage) { _, stage in stageChanged(stage) }
        .onChange(of: shown) { _, on in
            guard on else { model.leave(); host.hideStory(.none); return }
            if shell.stage != .landing, shell.stage != .closed { reopen() }
        }
        .onChange(of: returning) { _, on in if on { goBack() } }
        // 收起来的那道不替他交：等他再点开
        .onChange(of: netBacks) { if shown, !returning { model.netBack() } }
        .onChange(of: hearts) { _, value in model.hearts = value }
        .onChange(of: context) { _, value in model.context = value }
        .onChange(of: layout) { _, value in model.layout = value }
        .onChange(of: bar) { _, value in host.barColors(value) }
        .onChange(of: shell.isRestored) { model.watchReady() }
        .onChange(of: titleHeight, initial: true) { checkTitle() }
        .onChange(of: shell.question.rounds) { checkTitle() }
        .onChange(of: storyLines, initial: true) { _, value in model.storyLines = value }
        .onDisappear {
            model.leave(); host.hideStory(.none)
            if bar != nil { host.barColors(nil) }
        }
    }

    // MARK: 打开

    private var entrance: QZEnter {
        var avoid: Set<String> = []
        if case let .spell(_, pool) = shell.question.body { avoid = Set(pool) }
        return QZEnter(kind: shell.question.body.kind, glyphs: glyphs, questionBottom: context.top, width: layout.width, height: layout.height, avoid: avoid)
    }
    private var unfoldFrom: CGPoint { sentenceEnd ?? CGPoint(x: layout.width / 2, y: layout.height * 0.6) }

    private func open() {
        model.host = host; model.hearts = hearts; model.context = context; model.layout = layout
        if shown, shell.stage != .landing, shell.stage != .closed { host.hideStory(.all) }
        veiled = true
        let plays = QZEnter.plays(shell.question.body.kind, look, glyphs: glyphs, reduced: reduced, hasTable: hasTable) && shell.stage == .entering
        unfold = far
        if plays || isCovered { bodyShown = true } else { ease(fadeIn) { bodyShown = true } }
        model.begin(plays: plays)
        if isCovered { model.cover(skips: reduced || shell.isRestored) }
        stageChanged(shell.stage)
    }

    /// 盖得住整屏的半径。
    private var far: Double { QZEnter.unfold(QZEnter.unfoldTime, from: QZPoint(unfoldFrom.x, unfoldFrom.y), width: layout.width, height: layout.height) + 40 }
    private var fadeIn: Animation { .easeOut(duration: QZShellTime.fade).delay(QZShellTime.fadeDelay) }

    /// 收起来过，又点开：和第一次进来一样，字从故事里变成题，做过的都在。
    private func reopen() {
        host.hideStory(.all)
        backAt = nil; veiled = true; ending = false; vanished = false
        guard shell.stage == .live else { bodyShown = true; titleShown = true; unfold = far; return }
        if isCovered {
            bodyShown = true
            ease(fadeIn) { titleShown = true }
            guard !reduced else { unfold = far; return }
            unfold = 2
            withAnimation(.timingCurve(0.215, 0.61, 0.355, 1, duration: QZEnter.unfoldTime)) { unfold = far }
        } else if QZEnter.plays(shell.question.body.kind, look, glyphs: glyphs, reduced: reduced, hasTable: hasTable) {
            bodyShown = false; titleShown = false
            model.replay { ease(.easeOut(duration: QZShellTime.fade)) { bodyShown = true }; ease(fadeIn) { titleShown = true } }
        } else {
            bodyShown = false; titleShown = false
            ease(fadeIn) { bodyShown = true; titleShown = true }
        }
    }

    /// 没做完就按返回：题收回成故事里那几句。已经做完的，等于点了「继续」。
    private func goBack() {
        if shell.canContinue { model.proceed(); return }
        model.leave(); model.petLeaves(); model.stopEntrance()
        ease(.easeOut(duration: QZReturn.titleFade)) { titleShown = false }
        let away: Double
        if isCovered, !reduced {
            // 整屏的那个圆缩回句尾那个句号，故事在圆外面露出来
            host.hideStory(.none)
            withAnimation(.timingCurve(0.645, 0.045, 0.355, 1, duration: QZReturn.seconds)) { unfold = 0 }
            away = QZReturn.seconds
        } else {
            veiled = false
            ease(.easeOut(duration: QZReturn.bodyFade)) { bodyShown = false }
            if shell.stage != .reading, QZEnter.plays(shell.question.body.kind, look, glyphs: glyphs, reduced: reduced, hasTable: hasTable) {
                backAt = Date()
                away = QZReturn.seconds
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(QZReturn.storyAt))
                    if backAt != nil { host.hideStory(.words) }
                }
            } else {
                ending = true
                ease(.easeOut(duration: QZShellTime.endFade)) { vanished = true }
                host.hideStory(.none)
                away = reduced ? 0 : QZShellTime.fade
            }
        }
        Task { @MainActor in
            if away > 0 { try? await Task.sleep(for: .seconds(away)) }
            guard returning else { return }
            // 同一帧：故事里的字回来，飞着的字收掉
            host.hideStory(.none)
            backAt = nil
            host.returned()
        }
    }

    private func stageChanged(_ stage: QZShell.Stage) {
        switch stage {
        case .live:
            model.watchReady()
            ease(.easeOut(duration: QZShellTime.fade).delay(QZShellTime.fadeDelay)) { titleShown = true }
        case .reading: replyShown = true
        case .landing: land()
        case .entering, .closed: break
        }
    }

    private func ease(_ animation: Animation, _ change: () -> Void) {
        if reduced { change() } else { withAnimation(animation, change) }
    }

    /// 城市和末世的底压一层，另两套让背景透出来。
    private var veil: some View {
        let ground = Color(context.skin.ground)
        let share: Double = look == .cyber ? 0.88 : look == .survival ? (context.skin.isLight ? 0.65 : 0.6) : 0
        return ground.opacity(veiled && !ending ? share : 0)
            .contentShape(Rectangle())
            .animation(reduced ? nil : .easeOut(duration: ending ? QZShellTime.endFade : QZShellTime.leave), value: veiled && !ending)
            .accessibilityHidden(true)
    }

    // MARK: 做题

    private var live: some View {
        let cooling = shell.cooling(model.now) > 0
        return ZStack(alignment: .topLeading) {
            // 冷却时题会变淡，底下垫着它自己的底色，不透出后面的故事
            if let page { Color(page.ground).allowsHitTesting(false).accessibilityHidden(true) }
            if shell.stage != .entering {
                Group {
                    if showsRestored, let answer = shell.answer {
                        // 杀掉重进：题的画面不知道玩家摆过什么，先把交过的那份淡淡摆着
                        QZKeepsake(question: shell.answered, answer: answer, context: context)
                            .frame(width: layout.width)
                            .saturation(0)
                            .opacity(0.6)
                            .frame(width: layout.width, height: max(0, layout.bodyBottom - context.top))
                            .clipped()
                            .offset(y: context.top)
                    } else {
                        QZQuestionBody(question: shell.question, phase: shell.phase, context: context) { model.handle($0) }
                            .environment(\.qzChoiceDotStory, dotStory)
                            .environment(\.qzMessageHeight, wordsHeight)
                            .environment(\.qzStoryHint, shell.storyHint(model.now))
                            .environment(\.qzQuestionReady, readied)
                            .environment(\.qzTableResend, { model.resend() })
                            .frame(width: layout.width, height: layout.height, alignment: .topLeading)
                            // 只看手还在不在，不抢题自己的手势
                            .simultaneousGesture(DragGesture(minimumDistance: 0).updating($isPressing) { _, state, _ in state = true })
                            .scaleEffect(yielded.scale, anchor: UnitPoint(x: 0.5, y: yieldTop / max(1, layout.height)))
                            .offset(y: yielded.y)
                            .task(id: yieldStep) { await follow(yieldStep) }
                    }
                }
                .opacity(bodyShown ? cooling ? 0.45 : 1 : 0)
                .animation(reduced ? nil : .easeOut(duration: 0.4).delay(cooling ? 1 : 0), value: cooling)
                .allowsHitTesting(!cooling && bodyShown && !returning)
            }
            if shell.phase == .unsent {
                Color.clear.contentShape(Rectangle()).onTapGesture { model.resend() }
                    .frame(width: layout.width, height: max(0, layout.height - layout.questionTop))
                    .offset(y: layout.questionTop)
                    .accessibilityHidden(true)
            }
            if shell.phase == .unsent, shell.question.isMulti { again }
            if !isCovered { title }
            feedback
            if shell.question.canHint { hintButton }
            if let left = shell.secondsLeft(model.now) { countdown(left) }
            petTip
        }
        .frame(width: layout.width, height: layout.height, alignment: .topLeading)
    }

    /// 多选没送到：交的按钮还在原处，换成「重试」，题面底下就不再放一个（q-shell/index.wxml 的 st.off && !go）。
    private var again: some View {
        QZChoiceGo(text: "重试", look: look, ground: page?.ink ?? context.skin.deep, ink: page?.ground ?? context.skin.ground, width: layout.width) { model.resend() }
            .accessibilityLabel("没送到，再交一次")
            .offset(x: QZShellLayout.side, y: layout.buttonTop)
    }

    private var title: some View {
        // 网页写 500，手机上就是 .medium。Mac 画图会自己加粗，别拿没关加粗的图来调（见 mac-draw/shader/drive.swift 的 fonts）
        QZShellText(text: titleType.rows(shell.question.title, width: layout.width - QZShellLayout.side * 2, scale: textScale).joined(separator: "\n"), type: titleType, scale: textScale, font: font(titleType.size, titleWeight))
            .minimumScaleFactor(0.6)
            .foregroundStyle(ink)
            .background(GeometryReader { g in Color.clear.preference(key: QZTitleHeight.self, value: g.size.height) })
            .frame(width: layout.width - QZShellLayout.side * 2, alignment: .topLeading)
            .frame(maxHeight: layout.questionMaxHeight, alignment: .topLeading)
            .offset(x: QZShellLayout.side, y: layout.questionTop)
            .opacity(titleShown ? 1 : 0)
            // 选图圈对了，图要推近，题面先让开
            .opacity(isFramed ? 0 : 1)
            .animation(reduced ? nil : .easeInOut(duration: 0.4).delay(0.5), value: isFramed)
            .allowsHitTesting(false)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHidden(shell.question.title.isEmpty)
            .onPreferenceChange(QZTitleHeight.self) { titleHeight = shell.question.title.isEmpty ? 0 : $0 }
    }

    private var isFramed: Bool { if case .right = shell.phase { shell.question.body.kind == .image } else { false } }

    private func wording(_ tone: QZShell.Message.Tone) -> Color {
        switch tone {
        case .wrong: Color(context.skin.textWrong)
        case .right: Color(context.skin.textRight)
        case .hint: Color(context.skin.textHint)
        case .plain: ink.opacity(0.86)
        }
    }
    /// 题面底下那一两行：回应、提示；没送到时是重交；冷却时上面一条线越来越短。
    private var feedback: some View {
        let y = isCovered ? layout.coverRetryY : context.top + QZShellLayout.messageGap, wide = layout.width - QZShellLayout.side * 2
        let lineY = isCovered ? layout.coverLineY - y : -6
        let text = shell.feedback(model.now), tone = shell.message?.tone ?? .plain
        return ZStack(alignment: .topLeading) {
            // 证据表自己的按钮写着「重试」，多选的在底下另有一个，这里不再摆
            if shell.phase == .unsent, hasTable || shell.question.isMulti { EmptyView() } else if shell.phase == .unsent {
                Button { model.resend() } label: {
                    Label("再交一次", systemImage: "arrow.clockwise")
                        .font(font(16, .semibold))
                        .foregroundStyle(topInk)
                        .padding(.horizontal, 16)
                        .frame(height: QZShellLayout.messageHeight)
                        .background(topGround.opacity(0.7), in: Capsule())
                        .overlay(Capsule().strokeBorder(topInk, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                }
                .buttonStyle(.storyPress)
                .modifier(QZBreathing(on: !reduced))
                .accessibilityLabel("没送到，再交一次")
                // 句号的题面占满了，这个放到「提示」那一行的右边
                .frame(width: wide, alignment: isCovered ? .trailing : .leading)
            } else if !text.isEmpty, !isCovered {
                // 答错那句网页也写 500，和题面同一条规则
                QZShellText(text: text, type: .message, scale: textScale, font: font(QZShellType.message.size, .medium))
                    .foregroundStyle(wording(tone))
                    // 有几行写几行，题往下让；长得离谱才缩小
                    .minimumScaleFactor(0.7)
                    .background(GeometryReader { g in Color.clear.preference(key: QZMessageHeight.self, value: g.size.height) })
                    .frame(width: wide, alignment: .topLeading)
                    .frame(maxHeight: layout.height * 0.3, alignment: .topLeading)
                    .allowsHitTesting(false)
            } else if shell.phase == .sending {
                QZWaitDots(ink: topInk, isStill: reduced).frame(width: wide, height: QZShellType.message.size * QZShellType.message.leading, alignment: isCovered ? .trailing : .leading)
            }
            if shell.cooling(model.now) > 0 {
                TimelineView(.animation) { _ in
                    Capsule().fill(topInk)
                        .frame(width: wide * shell.coolingShare(QZQuestionModel.clock()), height: 2)
                }
                .frame(width: wide, height: 2, alignment: .leading)
                .offset(y: lineY)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel("还要等 \(Int(shell.cooling(model.now).rounded(.up))) 秒")
            }
        }
        .opacity(titleShown ? 1 : 0)
        .onPreferenceChange(QZMessageHeight.self) { messageHeight = $0 }
        .offset(x: QZShellLayout.side, y: y)
    }

    /// 限时：和「提示」同一行，靠右。
    private func countdown(_ left: Int) -> some View {
        QZShellText(text: "限时 \(left)s", type: .hint, scale: textScale, font: font(QZShellType.hint.size, .medium))
            .monospacedDigit().foregroundStyle(topInk)
            .frame(width: layout.width - QZShellLayout.side, height: 44, alignment: .trailing)
            .opacity(titleShown ? 1 : 0)
            .offset(y: layout.hintY)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel("还剩 \(left) 秒")
    }

    /// 做对那一下「提示」就没了，不等回应出来（spell、sorting、竹简的 .won）。句号没有这一条，留到回应那一页。
    private var isWon: Bool { !isCovered && !hasTable && [.spell, .sorting, .choice].contains(shell.question.body.kind) && shell.session.phase.isOver }

    private var hintButton: some View {
        Button { model.handle(.hint) } label: {
            QZShellText(text: "提示", type: .hint, scale: textScale, font: font(QZShellType.hint.size, .medium)).foregroundStyle(topInk).padding(.horizontal, 10).frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(StoryWaitPress())
        .disabled(!shell.canHint)
        .opacity(titleShown ? 1 : 0)
        .opacity(model.isHintOpen && !isWon ? 1 : 0)
        .animation(reduced ? nil : .easeOut(duration: 0.25), value: model.isHintOpen)
        .offset(x: layout.hintX, y: layout.hintY)
    }

    /// 排序太满时，有线索的那句话在「提示」右下。
    private var petTip: some View {
        ZStack(alignment: .topLeading) {
            if let visit = model.visit, visit.besideHint, model.petSpeaks {
                QZPetTip(text: visit.line, scale: min(1.3, textScale)) { model.petTapped() }
                    .transition(.scale(scale: 0.9, anchor: .leading).combined(with: .offset(x: -10)).combined(with: .opacity))
            }
        }
        .offset(x: layout.hintX + 50, y: layout.hintY + 24)
        .animation(reduced ? nil : .easeOut(duration: 0.26), value: model.petSpeaks)
    }

    // MARK: 看回应

    private var replies: [String] { QZShellTime.replyLines(shell.closing) }
    private var item: QZRect {
        QZRect(x: 0, y: QZKeepsake.top(question: shell.answered, answer: shell.answer, context: context, scope: model.scope) ?? context.top + max(0, (layout.bodyBottom - context.top - itemHeight) / 2), width: layout.width, height: itemHeight)
    }
    private var rest: QZShellLayout.Reading { layout.reading(item: item, replyHeight: replies.isEmpty ? 0 : replyHeight + QZShellType.replyGap,
                                                                       art: QZKeepsake.artWidth(question: shell.answered, answer: shell.answer, context: context)) }
    /// 剧情选择停好以后每一行字在哪，宠物据此找地方坐。
    private var storyLines: [QZRect] {
        guard shell.stage == .reading, shell.question.body.kind == .story else { return [] }
        let written = QZStoryEnd.keep(shell.answered, shell.answer, context, model.scope).map { QZShellPet.written($0, place: rest) } ?? []
        return written + QZShellPet.replies(replies, top: replyTop, room: replyRoom, layout: layout, scale: textScale)
    }
    private var replyTop: Double { shell.answer == nil ? layout.replyTopAlone : rest.replyTop }
    private var replyRoom: Double { max(0, layout.height - layout.replyBottomInset - replyTop) }
    private var place: QZShellLayout.Reading {
        flight ?? (lifted ? rest : QZShellLayout.Reading(x: item.x, y: item.y, scale: 1, replyTop: 0))
    }

    private var reading: some View {
        ZStack(alignment: .topLeading) {
            replyColumn
            proceedButton
            if let answer = shell.answer {
                QZKeepsake(question: shell.answered, answer: answer, context: context)
                    .frame(width: layout.width)
                    .fixedSize(horizontal: false, vertical: true)
                    .background(GeometryReader { g in Color.clear.preference(key: QZItemHeight.self, value: g.size.height) })
                    .onPreferenceChange(QZItemHeight.self) { measured($0) }
                    .scaleEffect(place.scale, anchor: .topLeading)
                    .offset(x: place.x, y: place.y)
                    .opacity(vanished ? 0 : 1)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: layout.width, height: layout.height, alignment: .topLeading)
    }

    private func measured(_ height: Double) {
        guard height > 0 else { return }
        itemHeight = height
        guard !lifted else { return }
        // 等一拍：先在原处出现，再往上走
        Task { @MainActor in ease(.timingCurve(0.3, 0.7, 0.2, 1, duration: QZShellTime.lift)) { lifted = true } }
    }

    private var replyColumn: some View {
        let top = replyTop, room = replyRoom
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: QZShellType.replyGap) {
                ForEach(Array(replies.enumerated()), id: \.offset) { index, line in
                    QZShellText(text: line, type: .reply, scale: textScale,
                                font: font(QZShellType.reply.size, index == 0 && replies.count > 1 && shell.question.body.kind == .story ? .semibold : .regular))
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(replyShown && !ending ? 1 : 0)
                        .animation(reduced ? nil : ending ? .easeOut(duration: QZShellTime.endFade)
                            : .easeOut(duration: QZShellTime.replyFade).delay(QZShellTime.replyDelay(index)), value: replyShown && !ending)
                }
            }
            .frame(width: layout.width - QZShellLayout.side * 2, alignment: .leading)
            .background(GeometryReader { g in Color.clear.preference(key: QZReplyHeight.self, value: g.size.height) })
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: layout.width - QZShellLayout.side * 2, height: room)
        .offset(x: QZShellLayout.side, y: top)
        .onPreferenceChange(QZReplyHeight.self) { height in
            replyHeight = height
            model.replyBottom = replies.isEmpty ? nil : top + min(room, height)
            model.textScale = textScale
        }
    }

    private var proceedButton: some View {
        let aside = model.petIsIn && (model.visit?.asideButton ?? false)
        let wide = layout.width - QZShellLayout.side - (aside ? QZShellLayout.buttonInsetForPet : QZShellLayout.side)
        let unsent = shell.finalState == .unsent
        return Button { if unsent { model.resend() } else { model.proceed() } } label: {
            Text(unsent ? "再交一次" : "继续").font(font(16, .semibold)).foregroundStyle(Color(context.skin.ground))
                .frame(width: wide, height: QZShellLayout.buttonHeight)
                .background(Color(context.skin.deep), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(unsent ? .storyPress : .storyPressSilent)  // 「继续」点了自己会震
        .opacity(replyShown && !ending ? (shell.finalState == .sending ? 0.35 : 1) : 0)
        .animation(reduced ? nil : ending ? .easeOut(duration: QZShellTime.endFade)
            : .easeOut(duration: QZShellTime.buttonFade).delay(QZShellTime.buttonDelay), value: replyShown && !ending)
        .animation(reduced ? nil : .timingCurve(0.3, 0.8, 0.3, 1, duration: 0.45), value: aside)
        .disabled(!(shell.canContinue || unsent))
        .offset(x: QZShellLayout.side, y: layout.buttonTop)
    }

    private func land() {
        Task { @MainActor in
            // 故事先停稳、量准，再在同一帧放它出来、退掉外壳、让成品起飞
            var mark: CGRect?
            if let answer = shell.answer {
                host.kept(answer)
                try? await Task.sleep(for: .milliseconds(30))
                mark = await host.slot()
            }
            host.hideStory(.none)
            ending = true
            if let mark, mark.width > 0 {
                let to = QZShellLayout.landing(item: item, on: QZRect(x: mark.minX, y: mark.minY, width: mark.width, height: mark.height))
                ease(.timingCurve(0.3, 0.7, 0.2, 1, duration: QZShellTime.flight)) { flight = to }
            } else {
                ease(.easeOut(duration: QZShellTime.endFade)) { vanished = true }
            }
            if !reduced { try? await Task.sleep(for: .seconds(QZShellTime.landed)) }
            model.landed()
        }
    }

    // MARK: 插槽

    @ViewBuilder private var petLayer: some View {
        if let visit = model.visit {
            // 选字的字块占着底下，答错时从右边滑进来（spell/pet.css）
            let slides = visit.entrance == .fromBelow && visit.kind == .spell
            let side = visit.entrance == .fromRight || slides, spot = visit.spot, inside = model.petIsIn
            let dx: Double = inside || !side ? 0 : (slides ? 260 : 190) * spot.scale
            let dy: Double = side ? 0 : (inside ? spot.sink : 170) * spot.scale
            petSlot(visit, model.petSpeaks)
                .onTapGesture { model.petTapped() }
                .accessibilityAction { model.petTapped() }
                .scaleEffect(spot.scale, anchor: .bottomTrailing)
                .offset(x: dx - spot.edge, y: dy - spot.bottom)
                .frame(width: layout.width, height: layout.height, alignment: .bottomTrailing)
                .animation(reduced ? nil : petMotion(side: side && !slides, slides: slides, inside: inside), value: inside)
                .allowsHitTesting(inside && visit.offersHint)
                .accessibilityHidden(!inside)
                .opacity(reduced && !inside ? 0 : 1)
        }
    }

    private func petMotion(side: Bool, slides: Bool, inside: Bool) -> Animation {
        if slides { return inside ? .timingCurve(0.3, 0.9, 0.4, 1, duration: 0.5) : .timingCurve(0.5, 0, 0.8, 0.6, duration: 0.45) }
        if side { return .linear(duration: shell.question.body.kind == .story ? 1.15 : 0.62) }
        return inside ? .timingCurve(0.2, 1.2, 0.4, 1, duration: 0.5) : .timingCurve(0.5, 0, 0.8, 0.6, duration: 0.42)
    }

    @ViewBuilder private var feelLayer: some View {
        if let feel = model.feelNow {
            feelSlot(feel).frame(width: layout.width, height: layout.height).allowsHitTesting(false)
        }
    }
}

/// 照网页的行高和字距排的一段字：先量这个字体自己一行多高、一个字多宽，再把差的补上。
struct QZShellText: View {
    let text: String, type: QZShellType, scale: Double, font: Font
    @State private var probe = CGSize.zero

    var body: some View {
        let gap = type.gap(natural: Double(probe.height), scale: scale)
        Text(text)
            .font(font)
            .kerning(type.kerning(width: Double(probe.width), scale: scale))
            .lineSpacing(gap)
            .padding(.vertical, gap / 2)
            .background {
                Text(QZShellType.probe).font(font).kerning(1).lineLimit(1).minimumScaleFactor(1).fixedSize()
                    .hidden()
                    .accessibilityHidden(true)
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { probe = $0 }
            }
    }
}

private struct QZTitleHeight: PreferenceKey {
    static let defaultValue: Double = 0
    static func reduce(value: inout Double, nextValue: () -> Double) { value = max(value, nextValue()) }
}
private struct QZMessageHeight: PreferenceKey {
    static let defaultValue: Double = 0
    static func reduce(value: inout Double, nextValue: () -> Double) { value = max(value, nextValue()) }
}
private struct QZItemHeight: PreferenceKey {
    static let defaultValue: Double = 0
    static func reduce(value: inout Double, nextValue: () -> Double) { value = max(value, nextValue()) }
}
private struct QZReplyHeight: PreferenceKey {
    static let defaultValue: Double = 0
    static func reduce(value: inout Double, nextValue: () -> Double) { value = max(value, nextValue()) }
}

/// 没送到：一明一暗，等玩家点。
private struct QZBreathing: ViewModifier {
    let on: Bool
    @State private var dim = false
    func body(content: Content) -> some View {
        content.opacity(dim ? 0.55 : 1)
            .animation(on ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true) : nil, value: dim)
            .onAppear { if on { dim = true } }
    }
}
