import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 选图：手指贴着图看，镜片在手指上方打开；绕着一张图画一圈，圈合上就交。没有按钮。
/// 坐标从屏幕左上角算，和 `QZContext` 的 top、bottom 一致。
public struct QZImageView: View {
    public static let petCue: QZPetCue = QZImagePet.cue
    /// 答错时宠物站哪：图底下空多少就露多少。
    @MainActor public static func petSpot(_ question: QZQuestion, _ context: QZContext, height: Double) -> QZPetSpot {
        guard case let .image(items) = question.body else { return QZPetSpot() }
        return QZImagePet.petSpot(QZImageLayout(ratios: items.map { QZImageShelf.ratio($0) ?? 4.0 / 3 }, context: context), screen: height)
    }

    private let question: QZQuestion, phase: QZSession.Phase, given: QZContext, onEvent: (QZEvent) -> Void
    @Environment(\.feelIsDice) private var isDice
    /// 外壳给的，加上这一局开没开掷骰。
    private var context: QZContext { var c = given; c.isDice = c.isDice || isDice; return c }
    @State private var model = QZImageModel()
    @State private var hasEnded = false
    @GestureState private var isPressing = false
    @Environment(\.qzQuestionReady) private var ready
    @Environment(\.displayScale) private var displayScale

    public init(question: QZQuestion, phase: QZSession.Phase, context: QZContext, onEvent: @escaping (QZEvent) -> Void) {
        self.question = question; self.phase = phase; given = context; self.onEvent = onEvent
    }

    public var body: some View {
        GeometryReader { geo in
            let height = Double(geo.size.height)
            ZStack(alignment: .topLeading) {
                Color.clear
                if model.isReady {
                    TimelineView(.animation(minimumInterval: model.isQuiet ? 0.1 : nil, paused: model.isSettled)) { timeline in
                        QZImageLive(model: model, context: context, height: height, pixel: 1 / max(1, Double(displayScale)))
                            .onChange(of: timeline.date) { _, now in send(model.tick(now)) }
                    }
                    .allowsHitTesting(false)
                    ForEach(model.gaps) { QZImageGapView(gap: $0, context: context) }
                    hand
                    voices
                }
            }
            .onAppear { model.prepare(question, context, height: height) }
            .onChange(of: QZImageModel.Key(context, height: height)) { model.prepare(question, context, height: height) }
        }
        .onAppear(perform: open)
        .onChange(of: phase) { sync() }
        .onChange(of: context.refusals) { sync() }
        .onChange(of: model.isReady) { sync(); if model.isReady { ready?() } }
        .task {
            // 图还在下也算准备好：等满 2.5 秒就先摆占位，点得动、能重试，不能当成坏了
            try? await Task.sleep(for: .seconds(2.6))
            if !Task.isCancelled, isDownloading { ready?() }
        }
        .onChange(of: isPressing) { _, on in
            // 手势被系统收走时没有 onEnded：当作没画
            if !on, model.isTouching { send(model.up(cancelled: true)) }
        }
        .onDisappear { if model.isTouching { send(model.up(cancelled: true)) } }
    }

    private func open() {
        sync()
        // 打开就已经做完了，没有收尾可演
        if phase.isOver, !hasEnded { hasEnded = true; onEvent(.settled) }
    }
    private var isDownloading: Bool {
        guard case let .image(items) = question.body else { return false }
        return items.contains { if case .waiting = QZImageShelf.now($0) { true } else { false } }
    }
    private func sync() { send(model.sync(phase: phase, refusals: context.refusals)) }
    private func send(_ events: [QZEvent]) { for event in events { onEvent(event) } }

    // MARK: 手

    private var hand: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .updating($isPressing) { _, state, _ in state = true }
                    .onChanged { value in
                        if model.isTouching {
                            send(model.move(value.steady))
                        } else {
                            send(model.down(value.startLocation))
                        }
                    }
                    .onEnded { value in
                        send(model.up(cancelled: false))
                        if hypot(value.translation.width, value.translation.height) < 10 { model.tapped(value.location) }
                    }
            )
            .allowsHitTesting(phase.canTouch)
            .accessibilityHidden(true)
    }

    // MARK: 旁白

    /// 一张图一个元素，点两下就圈它；没下来的多一个「重新下载」。
    private var voices: some View {
        ForEach(model.voices) { voice in
            Color.clear
                .frame(width: max(44, voice.frame.width), height: max(44, voice.frame.height))
                .contentShape(Rectangle())
                .accessibilityElement()
                .accessibilityLabel(voice.label)
                .accessibilityValue(state(voice))
                .accessibilityAddTraits(voice.isPicked ? [.isButton, .isImage, .isSelected] : [.isButton, .isImage])
                .accessibilityAction { send(model.choose(voice.id)) }
                .accessibilityActions {
                    if model.gaps.contains(where: { $0.id == voice.id && $0.isFailed }) {
                        Button("重新下载") { model.retry(voice.id) }
                    }
                }
                .accessibilitySortPriority(Double(100 - voice.id))
                .offset(x: voice.frame.x, y: voice.frame.y)
                .allowsHitTesting(false)
        }
    }
    private func state(_ voice: QZImageDesk.Voice) -> String {
        guard let gap = model.gaps.first(where: { $0.id == voice.id }) else { return voice.value }
        let picture = gap.isFailed ? "图没下来" : "图还在下"
        return voice.value.isEmpty ? picture : voice.value + "，" + picture
    }
}

/// 只有这一层每一帧重画。
private struct QZImageLive: View {
    let model: QZImageModel, context: QZContext, height: Double, pixel: Double

    var body: some View {
        let _ = model.frame
        if let desk = model.desk, let atlas = model.atlas, let sheet = model.sheet {
            QZImageCanvas(sheet: sheet, atlas: atlas.image, scene: desk.scene(tones: atlas.tones, map: atlas.map, height: height, pixel: pixel),
                          skin: context.skin, width: context.width, height: height)
        }
    }
}

/// 图还没下来的那一格：在等就一明一暗；没下来就是一个转圈的箭头，点一下重试。
private struct QZImageGapView: View {
    let gap: QZImageModel.Gap, context: QZContext
    @State private var isDim = false

    var body: some View {
        let ink = Color(context.skin.ink)
        ZStack {
            Rectangle().fill(Color(context.skin.ground).opacity(gap.isFailed ? 0.55 : isDim ? 0.25 : 0.6))
            Rectangle().strokeBorder(ink.opacity(0.4), lineWidth: 1)
            if gap.isFailed {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: min(28, gap.frame.height * 0.5), weight: .semibold))
                    .foregroundStyle(ink)
            }
        }
        .frame(width: gap.frame.width, height: gap.frame.height)
        .rotationEffect(.radians(gap.tilt))
        .offset(x: gap.frame.x, y: gap.frame.y)
        .animation(context.reduced || gap.isFailed ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: isDim)
        .onAppear { if !context.reduced { isDim = true } }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 做完以后留在故事里的那一张：图和玩家自己画的圈，四边化开。静态。
public struct QZImageKeepsake: View {
    private let questionID: String, index: Int, items: [QZItem], context: QZContext
    @State private var art: QZImageStillArt?
    @Environment(\.displayScale) private var displayScale

    public init(question: QZQuestion, answer: QZPayload, context: QZContext) {
        self.context = context; questionID = question.id
        if case let .image(all) = question.body, case let .pick(i, optionID) = answer, all.indices.contains(i), all[i].id == optionID {
            items = all; index = i
        } else {
            items = []; index = 0
        }
    }

    /// 本机没记着那一笔（换了手机、没送到就重进）：照着那张图自己走一圈。
    private var traced: QZImageLoop {
        if let loop = QZImageLoops.find(questionID, option: items[index].id) { return loop }
        let layout = QZImageLayout(ratios: items.map { QZImageShelf.ratio($0) ?? 4.0 / 3 }, context: context), photo = layout.photos[index]
        return QZImageLoop(optionID: items[index].id, index: index, photo: photo, stroke: QZLoop.around(photo, index, look: context.look))
    }

    /// 成品在屏幕上的那一块。
    var place: QZRect? { items.indices.contains(index) ? QZImageStill.place(traced, context: context) : nil }

    public var body: some View {
        if items.indices.contains(index) {
            let item = items[index], art = self.art ?? QZImageStillArt.early(questionID, item.id, context), still = art?.still ?? QZImageStill(traced, context: context)
            ZStack(alignment: .topLeading) {
                if let art {
                    QZImageCanvas(sheet: art.sheet, atlas: art.atlas.image, scene: still.scene(tone: art.atlas.tones.first ?? QZImageTone(), map: art.atlas.map, skin: context.skin, pixel: 1 / max(1, Double(displayScale))),
                                  skin: context.skin, width: still.width, height: still.height)
                        .mask { edge(still.width, inset: still.inset, .leading, .trailing) }
                        .mask { edge(still.height, inset: 0, .top, .bottom) }
                }
            }
            .frame(width: still.width, height: still.height, alignment: .topLeading)
            .task(id: Key(context)) { await draw(item) }
            .onDisappear { QZImageStillArt.drop(questionID) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("圈出来的那一张，第 \(index + 1) 张" + (item.text.isEmpty ? "" : "，" + item.text))
            .accessibilityAddTraits(.isImage)
        }
    }

    private struct Key: Equatable {
        let look: Look, width: Double, top: Double, bottom: Double
        init(_ c: QZContext) { look = c.look; width = c.width; top = c.top; bottom = c.bottom }
    }

    /// 光晕四边化开，不留方框。
    private func edge(_ length: Double, inset: Double, _ from: UnitPoint, _ to: UnitPoint) -> some View {
        let a = inset / length, b = (inset + QZImageStill.fade) / length
        return LinearGradient(stops: [.init(color: .clear, location: a), .init(color: .black, location: b), .init(color: .black, location: 1 - b), .init(color: .clear, location: 1 - a)], startPoint: from, endPoint: to)
    }

    private func draw(_ item: QZItem) async {
        var picture = QZImageShelf.now(item)
        if case .waiting = picture { picture = await QZImageShelf.load(item) }
        guard !Task.isCancelled else { return }
        guard let made = await QZImageStillArt.make(traced, picture, context), !Task.isCancelled else { return }
        art = made
    }
}

/// 成品要的三样，画好就不变。
struct QZImageStillArt {
    let still: QZImageStill, atlas: QZImageAtlas, sheet: CGImage

    @MainActor static func make(_ loop: QZImageLoop, _ picture: QZImagePicture, _ context: QZContext) async -> QZImageStillArt? {
        let still = QZImageStill(loop, context: context), ratio = still.loop.halfWidth / still.loop.halfHeight
        guard let atlas = await QZImageAtlas.load([picture], ratios: [ratio], blank: QZImageScene.blank(context.skin), side: 1100), let sheet = QZImageSheet.picture(still.field) else { return nil }
        return QZImageStillArt(still: still, atlas: atlas, sheet: sheet)
    }

    /// 圈对的那一刻先把成品画好：收尾要演两秒多，演完换成成品时照片接着在，不空一下。只留一份，看完就放。
    @MainActor private static var ready: (question: String, option: String, context: QZContext, art: QZImageStillArt)?
    @MainActor static func prepare(_ loop: QZImageLoop, _ item: QZItem, question: String, context: QZContext) {
        Task {
            guard let art = await make(loop, QZImageShelf.now(item), context) else { return }
            ready = (question, item.id, context, art)
        }
    }
    @MainActor static func early(_ question: String, _ option: String, _ context: QZContext) -> QZImageStillArt? {
        guard let r = ready, r.question == question, r.option == option else { return nil }
        let a = r.context, b = context
        return a.look == b.look && a.palette == b.palette && a.width == b.width && a.top == b.top && a.bottom == b.bottom ? r.art : nil
    }
    @MainActor static func drop(_ question: String) { if ready?.question == question { ready = nil } }
}
