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
    private let ending: StoryEnding, said: StorySaid?, roll: DieResult?, title: String?, take: String?, titleSpace: Namespace.ID?, onEvent: (StoryEvent) -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.storyStill) private var storyStill
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    @State private var carry: StoryEndingCarry
    @State private var gate = StoryEndingGate()
    @State private var scroller = StoryEndingScroller()
    @State private var drift = StoryEndingDrift()
    @State private var isQuiet: Bool
    @State private var writtenAt: Date?
    @State private var bottomAt: Date?
    private let retry: (() -> Void)?
    private let loading: Bool

    public init(ending: StoryEnding, said: StorySaid?, roll: DieResult?, onEvent: @escaping (StoryEvent) -> Void) {
        self.init(ending: ending, said: said, roll: roll, title: nil, onEvent: onEvent)
    }
    /// `title`：主题名，写进最后那行「收下《…》的纪念」。`take`：主题自己的那一行，给了就用它，和纪念卡顶上的大字是同一句。
    /// `titleSpace`：和纪念卡给同一个，那行字就自己走到卡的上面去。
    public init(ending: StoryEnding, said: StorySaid?, roll: DieResult?, title: String?, take: String? = nil, titleSpace: Namespace.ID? = nil,
                loading: Bool = false, retry: (() -> Void)? = nil, onEvent: @escaping (StoryEvent) -> Void) {
        self.retry = retry; self.loading = loading
        self.ending = ending; self.said = said; self.roll = roll; self.title = title; self.take = take; self.titleSpace = titleSpace; self.onEvent = onEvent
        _carry = State(initialValue: StoryEndingCarry(hasSaid: said != nil, still: false))
        _isQuiet = State(initialValue: said != nil)
    }

    private var still: Bool { reduceMotion || storyStill || voiceOver }
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    public var body: some View {
        GeometryReader { page in
            let layout = StoryEndingLayout(height: page.size.height)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let said { solo(said, page.size.width, layout) }
                    story(layout)
                    way(layout)
                }
                .background(StoryEndingProbe(scroller: scroller))
            }
            .scrollIndicators(.hidden)
            .storyTapFinishesText()
            .simultaneousGesture(TapGesture().onEnded { change { $0.tap() } })
            .onAppear { listen(page.size.height) }
            .onChange(of: page.size.height) { listen(page.size.height) }
        }
        .background { StoryEndingBackdrop(drift: drift, still: still, dice: roll != nil) }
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
        scroller.onPress = { change { $0.touch() } }
        scroller.onMove = { offset, below, _ in
            change { $0.scrolled(to: offset) }
            if abs(drift.offset - offset) >= 0.5 { drift.offset = offset }
            let quiet = said != nil && offset < StoryEndingLayout(height: height).quiet
            if quiet != isQuiet { isQuiet = quiet }
            if below < 40, bottomAt == nil { bottomAt = .now }
        }
        scroller.onTick = { offset, limit, touching in
            if touching { change { $0.touch() } }
            var next = carry
            let to = next.offset(at: now, current: offset, target: min(limit, height * 634 / 844))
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

    private func solo(_ said: StorySaid, _ pageWidth: Double, _ layout: StoryEndingLayout) -> some View {
        let waiting = carry.phase == .waiting && !still, calm = still
        let width: CGFloat = min(440, pageWidth * 0.81) // 原型 390 宽里占 316
        return StoryInkView(solo: said, maxSize: 50, minSize: 24, cut: ending.perfect == false, live: !waiting && !still, hurry: carry.hurry) {
            change { $0.wrote(at: now) }
            scroller.start() // 不用带的时候，第一下就会自己停
        }
        .opacity(waiting ? 0 : 1)
        .frame(width: width, height: layout.ink)
        .padding(.bottom, layout.lift)
        .frame(maxWidth: .infinity)
        .frame(height: layout.solo(still: still))
        .overlay(alignment: .bottom) { hint.padding(.bottom, 26) }
        .visualEffect { content, proxy in
            let y: CGFloat = max(0, -proxy.frame(in: .scrollView).minY)
            let seen: Double = min(1, max(0, 1 - Double(y - 40) / 400))
            return content.offset(y: calm ? 0 : y * 0.32).opacity(seen)
        }
    }

    /// 平时写完自己带着往下走，和网页一样什么都不放。玩家碰过、或者减弱动态不带的时候，底下给一个往下的小箭头：自己动一下，五秒没动再动一下。
    @ViewBuilder private var hint: some View {
        if carry.phase == .over && !still {
            StoryEndingNudge(since: writtenAt) { Image(systemName: "chevron.compact.down").font(.title.weight(.semibold)).foregroundStyle(skin.ink) }
                .accessibilityHidden(true)
                .transition(.opacity)
        }
    }

    // MARK: 正文与最后几行

    private func story(_ layout: StoryEndingLayout) -> some View {
        let lastText = ending.blocks.lastIndex { if case .text = $0.kind { true } else { false } }
        return VStack(alignment: .leading, spacing: 0) {
            StoryEndingHeading(name: StoryCardWords.endingName(ending.name.isEmpty && ending.blocks.isEmpty ? title ?? "" : ending.name),
                               enters: said == nil, still: still)
            if lastText == nil, let roll {
                StoryDie(roll: roll, size: 40 * unit)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(StoryEndingCopy.rolled(roll).text(lang)))
            }
            ForEach(Array(ending.blocks.enumerated()), id: \.element.id) { index, block in
                switch block.kind {
                case .text(let text):
                    let all = StoryEndingText.paragraphs(text), isLast = index == lastText
                    ForEach(Array((isLast ? Array(all.dropLast()) : all).enumerated()), id: \.offset) { StoryEchoParagraph(text: $0.element) }
                    if isLast, let final = all.last { tail(StoryEndingText.tail(final), layout) }
                case .image(let url, let alt, let aspect):
                    StoryImageView(url: url, alt: alt, aspect: aspect, revealKey: "\(ending.id)|\(block.id)")
                        .padding(.horizontal, -30).padding(.top, StoryImageView.above).padding(.bottom, StoryImageView.below)
                case .stop(let stop): StoryStopMark(stop: stop).padding(.bottom, 24)
                case .side(let side): StorySideRow(side: side) { onEvent(.openSide(side.id)) }
                case .roll, .rollEntry: EmptyView() // 结尾那颗由 `roll` 给，跟在最后一句后面
                }
            }
        }
        .padding(.horizontal, 30)
    }

    @ViewBuilder private func tail(_ tail: StoryEndingText.Tail, _ layout: StoryEndingLayout) -> some View {
        let shape = StoryEndingShape(perfect: ending.perfect, tail: tail)
        if !tail.head.isEmpty { StoryEchoParagraph(text: tail.head) }
        VStack(spacing: 0) {
            ForEach(Array(tail.rows.enumerated()), id: \.offset) { index, row in
                let die = index == tail.rows.count - 1 ? roll : nil
                StoryEndingTailRow(text: row, size: shape.size(index) * unit, lead: shape.lead(index), centered: shape.centered, still: still,
                                   key: "\(ending.id)|\(String(describing: ending.perfect))|\(index)|\(row)", die: die, dieSize: 40 * unit)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(row + (die.map { "，" + StoryEndingCopy.rolled($0).text(lang) } ?? ""))
                    .padding(.bottom, shape.gap(after: index))
            }
        }
        .padding(.bottom, shape.under)
        .frame(minHeight: layout.tail)
        .padding(.top, layout.tailAbove).padding(.bottom, layout.tailBelow)
    }

    // MARK: 去看纪念卡

    private func way(_ layout: StoryEndingLayout) -> some View {
        let calm = still
        return Button {
            if let retry { retry() } else if gate.open() { leave() }
        } label: {
            if loading {
                ProgressView().tint(skin.ink)
                    .frame(maxWidth: .infinity, minHeight: 44)
            } else if retry != nil {
                Text(lang == .en ? "Try again" : "再试一次").font(.headline).foregroundStyle(skin.ink)
                    .frame(maxWidth: .infinity, minHeight: 44)
            } else {
                StoryEndingNudge(since: calm ? nil : bottomAt, up: true) {
                    Text(verbatim: take ?? StoryEndingCopy.keep(title).text(lang)).font(.system(size: unit * 24, weight: .bold)).foregroundStyle(skin.ink)
                        .multilineTextAlignment(.center).modifier(StoryEndingShade())
                        .storyHeadingMove(StoryEndingCopy.moveID, in: calm ? nil : titleSpace)
                }
                .frame(maxWidth: .infinity, minHeight: StoryEndingLayout.keepHeight)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .disabled(loading)
        .frame(minHeight: 44)
        .padding(.horizontal, 30)
        .visualEffect { content, proxy in
            let p = layout.progress(top: Double(proxy.frame(in: .scrollView).minY))
            let below: Double = calm ? 0 : (1 - p) * StoryEndingLayout.rise
            return content.opacity(calm ? 1 : StoryEndingLayout.opacity(p)).offset(y: below)
        }
        .padding(.bottom, layout.keepBelow)
    }
}

enum StoryEndingCopy {
    static let ending = CheinCopy(zh: "结局", en: "Ending")
    /// 「收下纪念」走到纪念卡上面时，两边认的编号。
    static let moveID = "story-keepsake"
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
