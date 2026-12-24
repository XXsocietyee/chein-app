import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 选择题的竹简：几句话叠成一张，推上面、推下面把别的压扁，压到只剩一句再松手就是选它，全部重量落在它身上等结果。
/// 坐标从屏幕左上角算，和 `QZContext` 的 top、bottom 一致。
public struct QZChoiceBambooView: View {
    private let question: QZQuestion, phase: QZSession.Phase, given: QZContext, onEvent: (QZEvent) -> Void
    @Environment(\.feelIsDice) private var isDice
    /// 外壳给的，加上这一局开没开掷骰。
    private var context: QZContext { var c = given; c.isDice = c.isDice || isDice; return c }
    @State private var model: QZChoiceBambooModel?
    @Environment(\.qzQuestionReady) private var ready
    /// 外壳写在题面底下的提示：竹简要给它让地方。
    @Environment(\.qzChoiceDotStory) private var story
    /// 换了这些就重新摆：哪道题、多大的屏、提示占几行。
    private struct Job: Equatable { let id: String, body: QZBody, hint: String, look: Look, reduced: Bool, width: Double, top: Double, bottom: Double }
    private var job: Job {
        Job(id: question.id, body: question.body, hint: story.hint, look: context.look, reduced: context.reduced, width: context.width, top: context.top, bottom: context.bottom)
    }

    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {
        self.question = question; self.phase = phase; given = context; self.onEvent = onEvent
    }

    public static let petCue: QZPetCue = QZChoiceBambooPet.cue
    /// 答错时宠物站哪。
    public static func petSpot(question: QZQuestion, context: QZContext) -> QZPetSpot { QZChoiceBambooPet.spot }

    /// 站住以后那一张的上沿：外壳从这里接过成品，不跳。要看选了哪一句。
    static func keepsakeTop(question: QZQuestion, answer: QZPayload, context: QZContext) -> Double? {
        QZChoiceBambooKeepsake.finished(question, answer, context).map { $0.stack.top - QZChoiceBambooCrop.margin(context.look) }
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false)
            if let model { QZChoiceBambooBench(model: model, context: context) }
        }
        .onAppear(perform: open)
        .task(id: job) {
            open()
            if case let .choice(items) = question.body { QZChoiceBambooFace.note(hint: story.hint, items.map(\.text), context) }
            await model?.prepare(context)
            if model?.map != nil { ready?() }
        }
        .onChange(of: phase) { _, value in model?.update(value) }
        .onChange(of: context.refusals) { _, value in model?.refused(value) }
        .onDisappear { model?.letAllGo() }
    }

    private func open() {
        // 六句是材料画得下的上限，也是编辑器允许的上限
        if let old = model, !QZChoiceAgain.isAnother(old.question, question) { return }
        guard case let .choice(items) = question.body, (1...6).contains(items.count) else { return }
        let made = QZChoiceBambooModel(question: question, items: items, phase: phase, context: context)
        made.send = onEvent
        model = made
    }
}

private struct QZChoiceBambooBench: View {
    let model: QZChoiceBambooModel, context: QZContext

    var body: some View {
        if let map = model.map {
            ZStack(alignment: .topLeading) {
                TimelineView(.animation(minimumInterval: model.isQuiet ? 0.1 : 1.0 / 60, paused: model.isStill)) { timeline in
                    QZChoiceBambooScene(model: model, context: context)
                        .onChange(of: timeline.date) { _, now in model.tick(now) }
                }
                .allowsHitTesting(false)
                voices
                QZChoiceBambooTouch(model: model, origin: map.origin)
                    .frame(width: map.width, height: map.height)
                    .offset(y: map.origin)
                    .allowsHitTesting(!model.isUnsent)
                    .accessibilityHidden(true)
            }
        }
    }

    /// 每一句一个元素，念它的字和现在怎样；双击就是选它。
    private var voices: some View {
        ForEach(model.voices) { voice in
            Color.clear
                .frame(width: context.width - 24, height: max(44, voice.height))
                .accessibilityElement()
                .accessibilityLabel(voice.label)
                .accessibilityValue(voice.value)
                .accessibilityAddTraits(traits(voice))
                .accessibilityAction { model.choose(voice.index) }
                .accessibilitySortPriority(Double(model.voices.count - voice.index))
                .offset(x: 12, y: voice.top)
        }
    }

    private func traits(_ voice: QZChoiceBambooVoiceItem) -> AccessibilityTraits {
        if voice.isSelected { return [.isButton, .isSelected] }
        return voice.canChoose ? .isButton : .isStaticText
    }
}

/// 只有这一层每一帧重画。
private struct QZChoiceBambooScene: View {
    let model: QZChoiceBambooModel, context: QZContext

    var body: some View {
        if let bench = model.bench {
            let skin = Skin.of(bench.art.look, context.palette), map = bench.art.map
            ZStack(alignment: .topLeading) {
                // 没送到：还压着，颜色退掉，一看就知道没走
                QZChoiceBambooSheet(art: bench.art, skin: skin, values: bench.frame.values(bench.stack, layout: bench.layout, map: map, light: skin.isLight))
                    .saturation(model.isUnsent ? 0.1 : 1)
                    .opacity(model.isUnsent ? 0.55 : 1)
                    .offset(y: map.origin)
                replies(bench, skin)
                if bench.reduced, bench.stack.stage == .free, bench.stack.progress == 0 { guide(bench.stack, map.width, skin) }
            }
        }
    }

    /// 坏了的那句，原来的地方写着服务器给的回应。
    private func replies(_ bench: QZChoiceBambooModel.Bench, _ skin: Skin) -> some View {
        let size: Double = bench.layout.tight ? 12.5 : 14.5, gap: Double = bench.layout.tight ? 18 - 12.5 * 1.2 : 14.5 * 0.35
        return ForEach(bench.stack.slats.indices, id: \.self) { i in
            let slat = bench.stack.slats[i]
            if !slat.reply.isEmpty {
                Text(slat.reply)
                    .font(QZChoiceBambooFace.reply(bench.art.look, size))
                    .lineSpacing(CGFloat(gap))
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(Color(QZChoiceBambooInk(skin).reply))
                    .frame(width: context.width - 84, height: max(20, slat.extent - 10), alignment: .leading)
                    .opacity(bench.frame.replyOpacity(i, bench.stack))
                    .offset(x: 42, y: slat.home + 5)
                    .accessibilityHidden(true)
            }
        }
    }

    /// 减弱动态时的示范：两头各一道，由粗到细、由亮到暗地指向中间，静止的。
    private func guide(_ stack: QZChoiceBambooStack, _ width: Double, _ skin: Skin) -> some View {
        Canvas { c, _ in
            let x = width - 30, top = stack.top + 22, bottom = stack.bottom - 22, middle = (top + bottom) / 2
            guard bottom - top > 60 else { return }
            let ink = QZChoiceBambooInk(skin), color = Color(skin.look == .cyber ? ink.wire : skin.look == .stardust ? RGBA(0xffffff) : ink.deep)
            for (from, to) in [(top, middle - 10), (bottom, middle + 10)] {
                var path = Path()
                path.move(to: CGPoint(x: x - 8, y: from))
                path.addLine(to: CGPoint(x: x + 8, y: from))
                path.addLine(to: CGPoint(x: x + 1, y: to))
                path.addLine(to: CGPoint(x: x - 1, y: to))
                path.closeSubpath()
                c.fill(path, with: .linearGradient(Gradient(colors: [color.opacity(0.6), color.opacity(0.08)]), startPoint: CGPoint(x: x, y: from), endPoint: CGPoint(x: x, y: to)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// 做完以后留在故事里的那一张，静态：别的都压扁了，选的那句撑着。
public struct QZChoiceBambooKeepsake: View {
    private struct Need: Equatable { let map: QZChoiceBambooMap, look: Look }
    struct Finished { let stack: QZChoiceBambooStack, frame: QZChoiceBambooFrame, layout: QZChoiceBambooLayout, map: QZChoiceBambooMap }
    private let context: QZContext, done: Finished?, spoken: String
    @State private var art: QZChoiceBambooArt?

    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        self.context = context
        done = Self.finished(question, answer, context)
        var text = ""
        if case let .choice(items) = question.body, let index = Self.index(answer, items) { text = items[index].text }
        spoken = text
    }

    private static func index(_ answer: QZPayload, _ items: [QZItem]) -> Int? {
        guard case let .pick(index, id) = answer else { return nil }
        return items.indices.contains(index) && items[index].id == id ? index : items.firstIndex { $0.id == id }
    }

    static func finished(_ question: QZQuestion, _ answer: QZPayload, _ context: QZContext) -> Finished? {
        guard case let .choice(items) = question.body, (1...6).contains(items.count), let index = Self.index(answer, items) else { return nil }
        let texts = items.map(\.text), layout = QZChoiceBambooFace.layout(texts, context, hintLines: QZChoiceBambooFace.hintLines(question, texts))
        let stack = QZChoiceBambooStack.finished(index, layout: layout, look: context.look)
        return Finished(stack: stack, frame: QZChoiceBambooFrame(stack: stack), layout: layout, map: QZChoiceBambooMap(layout: layout, context: context, density: QZChoiceBambooArt.density))
    }

    public var body: some View {
        if let done {
            let margin = QZChoiceBambooCrop.margin(context.look), top = done.stack.top - margin - done.map.origin
            ZStack(alignment: .topLeading) {
                Color.clear
                if let art = art ?? QZChoiceBambooArt.cached(done.map, context.look) {
                    QZChoiceBambooSheet(art: art, skin: context.skin, values: done.frame.values(done.stack, layout: done.layout, map: done.map, light: context.skin.isLight))
                        .offset(y: -top)
                }
            }
            .frame(width: context.width, height: done.stack.bottom - done.stack.top + margin * 2, alignment: .topLeading)
            .clipped()
            .task(id: Need(map: done.map, look: context.look)) { art = await QZChoiceBambooArt.load(done.map, context.look) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isImage)
        } else {
            Color.clear.frame(height: 1)
        }
    }
}
