import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 结局那句话占着整屏时是 true：顶栏、宠物先让开。放故事页的地方用 `onPreferenceChange` 接。
public struct StoryEndingQuiet: PreferenceKey {
    public static let defaultValue = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// 结局：先把那句话单独还给玩家，再接正文，最后几行一句一行。
public struct StoryEndingView: View {
    private let ending: StoryEnding, said: StorySaid?, roll: DieResult?, title: String?, onEvent: (StoryEvent) -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    @State private var carry: StoryEndingCarry
    @State private var gate = StoryEndingGate()
    @State private var scroller = StoryEndingScroller()
    @State private var isQuiet: Bool
    @State private var writtenAt: Date?
    @State private var bottomAt: Date?

    public init(ending: StoryEnding, said: StorySaid?, roll: DieResult?, onEvent: @escaping (StoryEvent) -> Void) {
        self.init(ending: ending, said: said, roll: roll, title: nil, onEvent: onEvent)
    }
    /// `title`：主题名，写进最后那行「收下《…》的纪念」。
    public init(ending: StoryEnding, said: StorySaid?, roll: DieResult?, title: String?, onEvent: @escaping (StoryEvent) -> Void) {
        self.ending = ending; self.said = said; self.roll = roll; self.title = title; self.onEvent = onEvent
        _carry = State(initialValue: StoryEndingCarry(hasSaid: said != nil, still: false))
        _isQuiet = State(initialValue: said != nil)
    }

    private var still: Bool { reduceMotion || voiceOver }
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    public var body: some View {
        GeometryReader { page in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let said { solo(said, page.size) }
                    story(page.size)
                    way
                }
                .background(StoryEndingProbe(scroller: scroller))
            }
            .scrollIndicators(.hidden)
            .simultaneousGesture(TapGesture().onEnded { change { $0.tap() } })
            .onAppear { listen(page.size.height) }
            .onChange(of: page.size.height) { listen(page.size.height) }
        }
        .background(skin.ground.ignoresSafeArea())
        .preference(key: StoryEndingQuiet.self, value: isQuiet)
        .task {
            if still { carry = StoryEndingCarry(hasSaid: said != nil, still: true); return }
            guard carry.phase == .waiting, (try? await Task.sleep(for: .seconds(StoryEndingCarry.lead))) != nil else { return }
            change { $0.beginWriting() }
        }
        .onChange(of: carry.isWritten) { if carry.isWritten { writtenAt = .now } }
        .onDisappear { scroller.stop() }
    }

    private func change(_ edit: (inout StoryEndingCarry) -> Void) {
        var next = carry
        edit(&next)
        if next != carry { carry = next }
    }

    // MARK: 滚动

    private func listen(_ height: CGFloat) {
        scroller.onPress = { gate.press(at: now); change { $0.touch() } }
        scroller.onMove = { offset, below, dragging in
            change { $0.scrolled(to: offset) }
            let quiet = said != nil && offset < height * 0.39
            if quiet != isQuiet { isQuiet = quiet }
            if below < 40, bottomAt == nil { bottomAt = .now }
            if gate.moved(below: below, dragging: dragging, at: now) { leave() }
        }
        scroller.onTick = { offset, limit, touching in
            if touching { change { $0.touch() } }
            var next = carry
            let to = next.offset(at: now, current: offset, target: min(limit, height * 0.75))
            if next != carry { carry = next }
            if case .resting = next.phase { return nil }
            if to == nil || next.phase == .over { scroller.stop() }
            return to
        }
    }

    private func leave() {
        scroller.stop()
        onEvent(.feel("light"))
        onEvent(.openCard)
    }

    // MARK: 那句话

    private func solo(_ said: StorySaid, _ page: CGSize) -> some View {
        let waiting = carry.phase == .waiting && !still, calm = reduceMotion
        let width: CGFloat = min(440, page.width * 0.81) // 原型 390 宽里占 316
        return StoryInkView(solo: said, maxSize: 50, minSize: 24, cut: ending.perfect == false, live: !waiting && !still, hurry: carry.hurry) {
            change { $0.wrote(at: now) }
            scroller.start() // 不用带的时候，第一下就会自己停
        }
        .opacity(waiting ? 0 : 1)
        .frame(width: width, height: page.height * 0.42)
        .frame(maxWidth: .infinity)
        .frame(height: page.height * (still ? 0.76 : 1))
        .overlay(alignment: .bottom) { hint.padding(.bottom, 26) }
        .visualEffect { content, proxy in
            let y: CGFloat = max(0, -proxy.frame(in: .scrollView).minY)
            let seen: Double = min(1, max(0, 1 - Double(y - 40) / 400))
            return content.offset(y: calm ? 0 : y * 0.32).opacity(seen)
        }
    }

    /// 写完以后，底下一个往下的小箭头：自己动一下，五秒没动再动一下。
    @ViewBuilder private var hint: some View {
        if carry.isWritten {
            StoryEndingNudge(since: writtenAt) { Image(systemName: "chevron.compact.down").font(.title.weight(.semibold)).foregroundStyle(skin.ink) }
                .accessibilityHidden(true)
                .transition(.opacity)
        }
    }

    // MARK: 正文与最后几行

    private func story(_ page: CGSize) -> some View {
        let lastText = ending.blocks.lastIndex { if case .text = $0.kind { true } else { false } }
        return VStack(alignment: .leading, spacing: 0) {
            Text(ending.name).font(.title.weight(.bold)).foregroundStyle(skin.ink)
                .padding(.top, 26).padding(.bottom, 28)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(ending.blocks.enumerated()), id: \.element.id) { index, block in
                switch block.kind {
                case .text(let text):
                    let all = StoryEndingText.paragraphs(text), isLast = index == lastText
                    ForEach(Array((isLast ? Array(all.dropLast()) : all).enumerated()), id: \.offset) { StoryEchoParagraph(text: $0.element) }
                    if isLast, let final = all.last { tail(StoryEndingText.tail(final), page) }
                case .image(let url, let alt, let aspect):
                    StoryEndingImage(url: url, alt: alt, aspect: aspect).padding(.bottom, 26)
                case .stop(let stop): StoryStopMark(stop: stop).padding(.bottom, 24)
                case .side(let side): StorySideRow(side: side) { onEvent(.openSide(side.id)) }
                case .roll, .rollEntry: EmptyView() // 结尾那颗由 `roll` 给，跟在最后一句后面
                }
            }
        }
        .padding(.horizontal, 30)
    }

    @ViewBuilder private func tail(_ tail: StoryEndingText.Tail, _ page: CGSize) -> some View {
        let shape = StoryEndingShape(perfect: ending.perfect, tail: tail), dieSize = 38 * unit
        if !tail.head.isEmpty { StoryEchoParagraph(text: tail.head) }
        VStack(spacing: 0) {
            ForEach(Array(tail.rows.enumerated()), id: \.offset) { index, row in
                let isLast = index == tail.rows.count - 1, size = shape.size(index) * unit, die = isLast ? roll : nil
                StoryLines(text: row, size: size, trailing: die == nil ? 0 : dieSize + 8, alignment: shape.centered ? .center : .leading, spacing: size * (isLast ? 0.4 : 0.5)) { line, isEnd in
                    HStack(spacing: 8) {
                        Text(line).font(skin.fixedBody(size)).foregroundStyle(skin.ink).fixedSize()
                        if isEnd, let die { StoryEndingDie(roll: die).frame(width: dieSize, height: dieSize).padding(.vertical, -8) }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row + (die.map { "，" + StoryEndingCopy.rolled($0).text(lang) } ?? ""))
                .padding(.bottom, shape.gap(after: index))
            }
        }
        .padding(.top, 60).padding(.bottom, 80)
        .frame(minHeight: page.height * 0.72)
    }

    // MARK: 去看纪念卡

    private var way: some View {
        let calm = reduceMotion
        return Button { if gate.open() { leave() } } label: {
            StoryEndingNudge(since: bottomAt, up: true) {
                Text(StoryEndingCopy.keep(title).text(lang)).font(.title2.weight(.bold)).foregroundStyle(skin.ink).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 30).padding(.bottom, 72)
        .scrollTransition(.interactive, axis: .vertical) { content, phase in
            content.opacity(1 - min(1, abs(phase.value)) * 0.9).offset(y: calm ? 0 : max(0, phase.value) * 46)
        }
    }
}

enum StoryEndingCopy {
    static func keep(_ title: String?) -> CheinCopy {
        title.map { CheinCopy(zh: "收下《\($0)》的纪念", en: "Keep a memento of \($0)") } ?? CheinCopy(zh: "收下这份纪念", en: "Keep this memento")
    }
    static func rolled(_ roll: DieResult) -> CheinCopy {
        CheinCopy(zh: "掷出 \(roll.shown)，\(roll.ok ? "过了" : "没过")", en: "Rolled \(roll.shown), \(roll.ok ? "passed" : "missed")")
    }
}

/// 该做的那件事自己动一下，五秒没动再动一下。减弱动态时不动。
private struct StoryEndingNudge<Content: View>: View {
    let since: Date?
    var up = false
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOver = false

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || since == nil || isOver)) { clock in
            content.offset(y: shift(at: clock.date))
        }
        .task(id: since) {
            guard since != nil, (try? await Task.sleep(for: .seconds(StorySideDemo.total))) != nil else { return }
            isOver = true
        }
    }

    private func shift(at date: Date) -> CGFloat {
        guard !reduceMotion, let since else { return 0 }
        return StorySideDemo.frame(at: date.timeIntervalSince(since)).arrow * (up ? -1.4 : 1.4)
    }
}

/// 图的占位，集成时换成 A2-c 的 `StoryImageView`。
private struct StoryEndingImage: View {
    let url: URL?, alt: String, aspect: Double
    @Environment(\.storySkin) private var skin
    var body: some View {
        skin.inkSoft.opacity(0.18)
            .aspectRatio(aspect > 0 ? aspect : 1.5, contentMode: .fit)
            .overlay { AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { skin.ground.opacity(0) } }
            .clipped()
            .accessibilityElement(children: .ignore).accessibilityLabel(alt).accessibilityAddTraits(.isImage)
    }
}

/// 骰子的占位，集成时换成骰子组的。过了是实心，没过只有边，幸运多一圈。数字只照服务器给的写。
private struct StoryEndingDie: View {
    let roll: DieResult
    @Environment(\.storySkin) private var skin
    var body: some View {
        GeometryReader { box in
            let side = min(box.size.width, box.size.height)
            ZStack {
                if roll.ok { StoryEndingHex().fill(skin.accent) }
                StoryEndingHex().stroke(roll.ok ? skin.accent : skin.ink.opacity(0.6), lineWidth: 1.5)
                if roll.lucky { StoryEndingHex().stroke(skin.ground, lineWidth: 1.5).scaleEffect(0.82) }
                Text("\(roll.shown)").font(.system(size: side * 0.4, weight: .bold)).foregroundStyle(roll.ok ? skin.ground : skin.ink)
            }
        }
    }
}

private struct StoryEndingHex: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (index, at) in [(0.5, 0.04), (0.91, 0.27), (0.91, 0.73), (0.5, 0.96), (0.09, 0.73), (0.09, 0.27)].enumerated() {
            let point = CGPoint(x: rect.minX + rect.width * at.0, y: rect.minY + rect.height * at.1)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - 预览

private enum StoryEndingSample {
    static let said = StorySaid(text: "把门留着，等她自己来拿", after: "你没有锁门。", fontSize: 26, dwell: [0, 2, 9, 1, 0, 5])
    static func ending(_ perfect: Bool?) -> StoryEnding {
        let won = "七点五十，有人推门进来，头发还是湿的。\n她把带子放进去，按了一下。里面说：「听得见。」你们谁也没有说话。窗外的船笛，响了一声。"
        let lost = "八点，车来了，她还没到。\n你把录音机放在台阶上。底下压着登记簿，翻在她那一页。车开出去很远。后窗里，那盏灯还亮着。"
        return StoryEnding(id: "sample", name: "她自己来拿", blocks: [StoryBlock(id: "t", kind: .text(perfect == false ? lost : won))], perfect: perfect)
    }
}

#Preview("结局 · 圆满") {
    StoryEndingView(ending: StoryEndingSample.ending(true), said: StoryEndingSample.said, roll: DieResult(shown: 24, need: 22, ok: true, lucky: false), title: "最后一件失物") { _ in }
        .environment(\.storySkin, .echoPreview(.stardust))
}
#Preview("结局 · 遗憾") {
    StoryEndingView(ending: StoryEndingSample.ending(false), said: StoryEndingSample.said, roll: DieResult(shown: 13, need: 22, ok: false, lucky: false), title: "最后一件失物") { _ in }
        .environment(\.storySkin, .echoPreview(.paper))
}
#Preview("结局 · 没有掷骰") {
    StoryEndingView(ending: StoryEndingSample.ending(nil), said: StoryEndingSample.said, roll: nil, title: "最后一件失物") { _ in }
        .environment(\.storySkin, .echoPreview(.survival))
}
#Preview("结局 · 没写过话") {
    StoryEndingView(ending: StoryEndingSample.ending(true), said: nil, roll: DieResult(shown: 20, need: 22, ok: true, lucky: true), title: "最后一件失物") { _ in }
        .environment(\.storySkin, .echoPreview(.cyber))
}
#Preview("结局 · 最大字号") {
    StoryEndingView(ending: StoryEndingSample.ending(false), said: StoryEndingSample.said, roll: DieResult(shown: 13, need: 22, ok: false, lucky: false), title: "最后一件失物") { _ in }
        .environment(\.storySkin, .echoPreview(.paper)).environment(\.dynamicTypeSize, .accessibility5)
}
