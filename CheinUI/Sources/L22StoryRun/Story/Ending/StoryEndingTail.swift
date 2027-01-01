import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 结局的底：和故事页同一套背景，跟着往下读慢慢走。只重画这一层。
@MainActor @Observable
final class StoryEndingDrift {
    var offset = 0.0
}

struct StoryEndingBackdrop: View {
    let drift: StoryEndingDrift, still: Bool, dice: Bool
    @Environment(\.storySkin) private var skin
    var body: some View {
        SkinBackdrop(skin: skin.base, reducedMotion: still, place: BackdropPlace(chapter: 2, scrolled: still ? 0 : drift.offset, credited: false, city: dice ? .flat : .street))
    }
}

/// 字后面的影子，和正文同一份数：星尘、末世、城市压住背景，纸本没有。
struct StoryEndingShade: ViewModifier {
    @Environment(\.storySkin) private var skin
    func body(content: Content) -> some View {
        let shades = StoryTextShade.layers(look: skin.look, pal: skin.pal)
        content.modifier(StoryOneShade(shade: shades.first)).modifier(StoryOneShade(shade: shades.dropFirst().first)).modifier(StoryOneShade(shade: shades.dropFirst(2).first))
    }
}

/// 正文、标题、结局共用的一层影子；没有就什么都不加。
struct StoryOneShade: ViewModifier {
    let shade: StoryTextShade?
    func body(content: Content) -> some View {
        content.shadow(color: shade.map { Color($0.color) } ?? .clear, radius: shade?.radius ?? 0, y: shade?.y ?? 0)
    }
}

/// 结局的名字：上面一行小字「结局」，下面是名字。没有那句话在前头时自己浮出来。
struct StoryEndingHeading: View {
    let name: String, enters: Bool, still: Bool
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .title2) private var size: CGFloat = 24
    @ScaledMetric(relativeTo: .caption) private var small: CGFloat = 12
    @State private var shown = false

    var body: some View {
        let hidden = enters && !still && !shown
        VStack(alignment: .leading, spacing: 10) {
            Text(StoryEndingCopy.ending.text(lang)).font(skin.title(small, weight: .bold)).tracking(small * 0.24).foregroundStyle(skin.accent)
            Text(verbatim: name).font(skin.title(size, weight: .bold)).foregroundStyle(skin.ink).fixedSize(horizontal: false, vertical: true)
        }
        .modifier(StoryEndingShade())
        .padding(.top, 26).padding(.bottom, 34)
        .opacity(hidden ? 0 : 1).offset(y: hidden ? 10 : 0).blur(radius: hidden ? 8 : 0)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .onAppear {
            guard hidden else { return }
            withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.1)) { shown = true }  // 验收放行 S09：减弱动态由 StoryEndingView 传进来（still），这时不会走到这里
        }
    }
}

/// 最后几行里的一句。露出四成才开始显字，快慢和正文读到时一样；点一下全部出来。
struct StoryEndingTailRow: View {
    let text: String, size: Double, lead: Double, centered: Bool, still: Bool
    /// 演过没有，按它记。
    let key: String
    let die: DieResult?, dieSize: Double
    @Environment(\.storySkin) private var skin
    @Environment(\.storyRevealScope) private var scope
    @State private var width: CGFloat = 330
    @State private var measured = false
    @State private var inSight = false
    @State private var phase = Phase.waiting

    private enum Phase: Equatable { case waiting, writing(since: Date, StoryTextTimeline), done }
    private var id: String { scope + "\u{1F}" + key }
    private var shown: Phase {
        if still || (phase == .waiting && StoryRevealLedger.shared.texts.hasPlayed(id)) { return .done }
        return phase
    }
    private var writing: Bool { if case .writing = shown { true } else { false } }

    private var plan: StoryTextPlan {
        let measure = StoryInkType.measure(skin.bodyFont)
        let rows = StoryInkLayout.rows(text, fontSize: size, width: width * 0.98, trailing: die == nil ? 0 : dieSize + 8, measure: measure)
        return StoryEndingLine.plan(rows: rows, tracking: tracking, lineHeight: size * lead) { StoryCardWords.isWide($0) ? size : measure($0, size) }
    }
    private var tracking: Double { size * StoryTextMetrics(look: skin.look, pal: skin.pal).tracking }

    var body: some View {
        let plan = self.plan, now = shown, side: HorizontalAlignment = centered ? .center : .leading
        TimelineView(.animation(paused: !writing)) { clock in
            VStack(alignment: side, spacing: 0) {
                ForEach(plan.lines.indices, id: \.self) { row in
                    HStack(spacing: 8) {
                        line(row, plan, now, clock.date)
                        if row == plan.lines.count - 1, let die {
                            StoryDie(roll: die, size: dieSize).padding(.vertical, -8)
                                .opacity(now == .done ? 1 : 0).animation(still ? nil : .easeOut(duration: 0.4), value: now == .done)
                        }
                    }
                    .frame(height: plan.lineHeight)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: side, vertical: .center))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { new in
            if new > 0 { if measured, abs(new - width) > 0.5 { finish() }; width = new; measured = true; begin() }
        }
        .onGeometryChange(for: Bool.self) { proxy in
            guard let bounds = proxy.bounds(of: .scrollView) else { return true }
            return StoryTextFlow.appears(top: Double(-bounds.minY), height: Double(proxy.size.height), viewport: Double(bounds.height))
        } action: { inSight = $0; begin() }
        .onChange(of: StoryRevealLedger.shared.rush) { finish() }
        .onChange(of: size) { finish() }
        .task(id: writing) {
            guard case let .writing(since, timeline) = phase else { return }
            let left = timeline.total - Date.now.timeIntervalSince(since)
            if left > 0 { try? await Task.sleep(for: .seconds(left)) }
            if !Task.isCancelled { finish() }
        }
        .onDisappear { finish() }
    }

    private func begin() {
        guard phase == .waiting, inSight, measured else { return }
        let ledger = StoryRevealLedger.shared
        guard ledger.texts.play(id), !still else { phase = .done; return }
        let plan = self.plan, now = Date.now, paper = skin.look == .paper
        let timeline = StoryTextTimeline(look: skin.look, plan: plan, speed: StoryTextPace.reading.speed(look: skin.look, count: plan.chars.count),
                                         wait: paper ? ledger.texts.wait(now: now.timeIntervalSinceReferenceDate) : 0)
        // 纸本只有一支笔，下一句等这一句写完。
        if paper { ledger.texts.write(until: now.timeIntervalSinceReferenceDate + timeline.total - StoryTextTimeline.dryTime) }
        phase = .writing(since: now, timeline)
    }

    private func finish() {
        guard case .writing = phase else { return }
        phase = .done
    }

    /// 四套主题四种出法：对焦、手写、凝出来、一个一个敲。
    @ViewBuilder private func line(_ row: Int, _ plan: StoryTextPlan, _ phase: Phase, _ date: Date) -> some View {
        let chars = plan.chars[plan.lines[row].range]
        switch phase {
        case .done: words(AttributedString(String(chars)))
        case .waiting: words(AttributedString(String(chars))).opacity(0)
        case let .writing(since, timeline):
            let t = date.timeIntervalSince(since)
            switch timeline.look {
            case .stardust:
                let k = timeline.focus(line: row, at: t)
                words(AttributedString(String(chars))).opacity(k).blur(radius: StoryTextTimeline.focusBlur * (1 - k))
            case .paper:
                words(AttributedString(String(chars))).mask(alignment: .leading) {
                    Rectangle().padding(.vertical, -8).scaleEffect(x: timeline.written(line: row, at: t), anchor: .leading)
                }
            case .survival, .cyber:
                words(faded(chars) { timeline.shown(char: $0, at: t) }).blur(radius: timeline.mist(at: t))
            }
        }
    }

    private func words(_ text: AttributedString) -> some View {
        Text(text).font(skin.fixedBody(size)).tracking(tracking).foregroundStyle(skin.ink).lineLimit(1).fixedSize().modifier(StoryEndingShade())
    }

    private func faded(_ chars: ArraySlice<Character>, _ seen: (Int) -> Double) -> AttributedString {
        var out = AttributedString()
        for i in chars.indices {
            var one = AttributedString(String(chars[i]))
            one.foregroundColor = skin.ink.opacity(seen(i))
            out.append(one)
        }
        return out
    }
}
