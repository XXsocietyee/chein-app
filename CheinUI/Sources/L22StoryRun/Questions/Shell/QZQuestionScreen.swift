import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 一道题，盖在故事页上，不是新页面。铺满全屏；返回按钮仍是故事页自己的。
///
/// 按返回先给 `returning`，收到 `host.returned` 后再把 `shown` 改成 false。
/// 换一道题用 `.id(question.id)`。`pet`、`feel` 两个插槽由 app-dice 组的 `SRPetVisitView`、`SRFeelOverlay` 填。
public struct QZQuestionScreen<PetSlot: View, FeelSlot: View>: View {
    private let question: QZQuestion, scope: String, look: Look, palette: Palette, pet: Pet
    private let shown: Bool, returning: Bool, hearts: Int?, missedBefore: Bool, passed: QZVerdict?, answer: QZPayload?, judge: QZJudge?
    private let topInset: Double?, reducedMotion: Bool?
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    private let outbox: any QZOutbox, host: QZQuestionHost
    private let font: (Double, Font.Weight) -> Font
    private let petSlot: (QZPetVisit, Bool) -> PetSlot, feelSlot: (QZShellFeel) -> FeelSlot
    @State private var model: QZQuestionModel?

    /// - scope: 账号加这一局，存没送到的答案用，换号换局读不到别人的。
    /// - hearts: 现在还剩几颗心（服务器给的），没有生命这回事就给 nil。
    /// - passed、answer: 打开之前服务器就说做完了，直接看回应。
    /// - judge: 连线、分类、排序、选字，服务器已经判到哪了（`run.judge`）。
    /// - glyphs、sentenceEnd: 保留故事宿主的接口。题页过渡只用渐隐。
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
        self.topInset = topInset; self.reducedMotion = reducedMotion; self.outbox = outbox; self.host = host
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
                                    reduced: systemReduced || reducedMotion == true, host: host, font: font, petSlot: petSlot, feelSlot: feelSlot)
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
        .animation(systemReduced || reducedMotion == true ? nil : .easeOut(duration: 0.18), value: shown)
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

private struct QZQuestionStage<PetSlot: View, FeelSlot: View>: View {
    let model: QZQuestionModel, layout: QZShellLayout, look: Look, palette: Palette, pet: Pet
    let shown: Bool, returning: Bool, hearts: Int?, reduced: Bool, host: QZQuestionHost
    let font: (Double, Font.Weight) -> Font
    let petSlot: (QZPetVisit, Bool) -> PetSlot, feelSlot: (QZShellFeel) -> FeelSlot
    @Environment(\.dynamicTypeSize) private var size

    #if canImport(UIKit)
    @Environment(\.showRunPet) private var showRunPet
    @State private var contentEdge = Double.infinity
    @State private var controlsEdge = 0.0
    #endif

    private var shell: QZShell { model.shell }
    private var q: QZQuestion { shell.question }
    private var skin: Skin { .of(look, palette) }
    private var dotPage: QZChoiceDotPage? {
        QZShell.isCovered(q, look) ? .of(skin, 0) : nil
    }
    private var pageInk: RGBA { dotPage?.ink ?? skin.ink }
    private var retry: Bool { shell.phase == .unsent || shell.finalState == .unsent }
    private var sending: Bool { shell.phase == .sending || shell.finalState == .sending }
    private var wrong: Bool { shell.verdict?.outcome == .wrong || shell.isLost }
    private var errorID: String? { model.board.firstError(q, verdict: shell.verdict) }
    private var feedback: String {
        if !model.notice.isEmpty { return model.notice }
        if retry { return "没收到回执" }
        if shell.phase.isOver { return shell.closing }
        return shell.message?.text ?? ""
    }

    var body: some View {
        VStack(spacing: 12) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if !q.title.isEmpty {
                            Text(verbatim: q.title).font(q.body.kind == .choice && look.choiceStyle == .dot ? .largeTitle.bold() : font(23, .semibold)).accessibilityAddTraits(.isHeader)
                        }
                        if !q.lead.isEmpty { Text(verbatim: q.lead) }
                        if case let .story(step) = q.body, !shell.phase.isOver {
                            if !step.title.isEmpty { Text(verbatim: step.title).font(.title2.bold()).accessibilityAddTraits(.isHeader) }
                            if !step.text.isEmpty { Text(verbatim: step.text) }
                        }
                        response.id("qz.response")
                        if !shell.phase.isOver || q.body.kind != .story {
                            QZEditor(model: model, skin: skin, errorID: errorID)
                                .disabled(!shell.phase.canTouch)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                    #if canImport(UIKit)
                    .onGeometryChange(for: Double.self) { Double($0.frame(in: .named("qz.stage")).maxY) } action: { contentEdge = $0 }
                    #endif
                }
                .onChange(of: shell.phase) { _, phase in
                    if phase.isOver || wrong || retry {
                        proxy.scrollTo(errorID.map { "qz.item." + $0 } ?? "qz.response", anchor: .center)
                    }
                }
                .onChange(of: shell.hints) { _, _ in proxy.scrollTo("qz.response", anchor: .center) }
                .onChange(of: q.body) { _, _ in
                    if q.body.kind == .story { proxy.scrollTo("qz.response", anchor: .bottom) }
                }
            }
            bottom
                #if canImport(UIKit)
                .onGeometryChange(for: Double.self) { Double($0.frame(in: .named("qz.stage")).minY) } action: { controlsEdge = $0 }
                #endif
        }
        .padding(.horizontal, 20)
        .padding(.top, layout.safeTop + 4)
        .padding(.bottom, layout.buttonBottom)
        .frame(width: layout.width, height: layout.height)
        .coordinateSpace(name: "qz.stage")
        #if canImport(UIKit)
        .overlay {
            if shown, !returning, showRunPet == true, !size.isAccessibilitySize,
               let dock = SRPetDock(width: layout.width, screen: layout.height, textBottom: contentEdge, buttonTop: controlsEdge) {
                SRPetQuestionDock(dock: dock, who: DGPet(server: pet.rawValue), visit: visit, speaks: false, onHint: {})
            }
        }
        #endif
        .font(font(18, .regular))
        .foregroundStyle(Color(pageInk))
        .tint(Color(pageInk))
        .background {
            if let dotPage {
                Color(dotPage.ground).ignoresSafeArea()
            } else {
                SkinBackdrop(skin: skin, reducedMotion: true, place: BackdropPlace(credited: false, city: .flat), isPaused: true)
                    .overlay(Color(skin.veil))
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .overlay {
            if let feel = model.feelNow { feelSlot(feel).allowsHitTesting(false).accessibilityHidden(true) }
        }
        .onChange(of: shown, initial: true) { _, on in
            if on {
                host.barColors(dotPage.map { QZBarColors($0) })
                model.show(host, look: look)
            } else { model.leave() }
        }
        .onChange(of: returning) { _, back in
            guard back, shown else { return }
            if shell.canContinue { model.proceed() }
            else { model.leave(); host.returned() }
        }
        .onDisappear { model.leave() }
        .task(id: shown && (shell.heldUntil != nil || (shell.deadline != nil && !shell.phase.isOver) || shell.session.readyAt > model.now)) {
            guard shown, shell.heldUntil != nil || (shell.deadline != nil && !shell.phase.isOver) || shell.session.readyAt > model.now else { return }
            while !Task.isCancelled {
                if shell.deadline != nil || shell.session.readyAt > model.now { model.tick() }
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Spacer(minLength: 52)
            if let left = shell.secondsLeft(model.now) {
                Text("\(left)").monospacedDigit().accessibilityLabel("剩余 \(left) 秒")
            }
            if let hearts, !size.isAccessibilitySize {
                Label("\(hearts)", systemImage: "heart.fill").accessibilityLabel("剩余 \(hearts) 颗心")
            }
            if q.canHint && !shell.phase.isOver {
                Button { model.hint() } label: {
                    if shell.askingHint { ProgressView() }
                    else { Image(systemName: "lightbulb").frame(minWidth: 44, minHeight: 44) }
                }
                .disabled(!shell.canHint)
                .accessibilityLabel("提示")
            }
        }.frame(minHeight: 48)
    }

    private var visit: QZPetVisit? {
        let context = QZContext(look: look, palette: palette, pet: pet, reduced: true)
        let cue = QZQuestionPet.cue(q, context)
        if wrong {
            return QZShellPet.wrong(cue, spot: QZPetSpot(), pet: pet, hearts: hearts,
                                    misses: shell.session.misses, canHint: false, turn: 0)
        }
        guard shell.phase.isOver, q.body.kind != .story else { return nil }
        return QZShellPet.right(q.body.kind, cue, pet: pet, first: shell.session.firstTry,
                                replyBottom: nil, layout: layout, turn: 0, reduced: true)
    }

    @ViewBuilder private var response: some View {
        if !feedback.isEmpty || wrong || shell.phase.isOver {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    if wrong {
                        Label(shell.isLost ? "本题结束" : "答错了", systemImage: "xmark.circle.fill")
                            .foregroundStyle(Color(dotPage?.ink ?? skin.textWrong)).font(.headline)
                    } else if shell.phase.isOver && q.body.kind != .story {
                        Label("答对了", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Color(dotPage?.ink ?? skin.textRight)).font(.headline)
                    }
                    if !feedback.isEmpty {
                        Text(verbatim: feedback).foregroundStyle(Color(dotPage?.ink ?? (shell.message?.tone == .hint ? skin.textHint : skin.ink)))
                    }
                    if case let .order(_, word) = q.body, shell.phase.isOver, let word { Text(verbatim: word).font(.title.bold()) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                #if canImport(UIKit)
                let inline = showRunPet == nil
                #else
                let inline = true
                #endif
                if inline, let visit, !size.isAccessibilitySize {
                    petSlot(visit, false).scaleEffect(0.44).frame(width: 68, height: 72).clipped()
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .transition(.opacity)
        }
    }

    private var bottom: some View {
        let label = retry ? "重试" : shell.phase.isOver ? "继续" : "确认"
        let enabled = retry || (shell.phase.isOver ? shell.canContinue : model.canConfirm)
        let colors = QZBoardPaint.confirm(skin, active: enabled || sending)
        return Button {
            if retry { model.resend() }
            else if shell.phase.isOver { model.proceed() }
            else { model.confirm() }
        } label: {
            HStack {
                if sending { ProgressView().tint(Color(colors.ink)) }
                Text(label).font(.headline)
                if shell.cooling(model.now) > 0 {
                    Text("\(Int(shell.cooling(model.now).rounded(.up)))").monospacedDigit()
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.vertical, 4)
            .foregroundStyle(Color(colors.ink))
            .background(Color(colors.fill), in: Capsule())
        }
        .buttonStyle(QZConfirmStyle())
        .disabled(!enabled || sending || returning)
        .accessibilityIdentifier("play.question.confirm")
        .animation(reduced ? nil : .easeOut(duration: 0.16), value: enabled)
    }
}

private struct QZConfirmStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.86 : 1)
    }
}
