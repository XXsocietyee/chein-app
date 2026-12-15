import SwiftUI
import CheinDesign

// Chapter card lift + 3D flip (proto pages/topic-template/flip.js) and the theme-entry
// "welcome" chapter deck (proto native.js `tt.welcome`, used by topic-preview through zz-opt.js).

struct L17TplCastMember: Identifiable {
    let id: String
    var name: CheinCopy
    var symbol: String
}

enum L17TplStory {
    static let cast: [L17TplCastMember] = [
        L17TplCastMember(id: "c1", name: L17Copy("钟表匠老周", "Watchmaker Lao Zhou"), symbol: "clock"),
        L17TplCastMember(id: "c2", name: L17Copy("林小姐", "Ms. Lin"), symbol: "newspaper"),
        L17TplCastMember(id: "c3", name: L17Copy("邮差阿福", "Postman A-Fu"), symbol: "envelope")
    ]

    /// "第一章 · 门牌上的年份" → ("第一章", "门牌上的年份"); English "Chapter 1 · …" the same way.
    static func split(_ title: CheinCopy) -> (key: CheinCopy, name: CheinCopy) {
        func pair(_ text: String) -> (String, String) {
            let bits = text.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
            if bits.count >= 2 { return (bits[0], bits[1]) }
            return (text, text)
        }
        let zh = pair(title.zh)
        let en = pair(title.en)
        return (L17Copy(zh.0, en.0), L17Copy(zh.1, en.1))
    }

    static func minutes(_ chapter: L17Chapter) -> Int {
        chapter.nodes.reduce(0) { $0 + $1.minutes }
    }

    static func symbol(_ chapter: L17Chapter) -> String {
        chapter.nodes.first?.symbol ?? "book.closed"
    }
}

/// Front / back faces driven by the animated angle, so the face swaps exactly at 90°.
private struct L17TplFlipFaces<Front: View, Back: View>: View, Animatable {
    var angle: Double
    var crossfade: Bool
    let front: Front
    let back: Back

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        ZStack {
            front
                .opacity(angle < 90 ? 1 : 0)
            back
                .rotation3DEffect(.degrees(crossfade ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                .opacity(angle < 90 ? 0 : 1)
        }
        .rotation3DEffect(.degrees(crossfade ? 0 : angle), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
    }
}

/// The lifted chapter card. Present it in an overlay with `index` set; it grows from a small card,
/// flips 180° in 3D and shows the chapter: cover, title, synopsis, characters, stations, 开始这一章.
/// ✕ or the scrim flips it back down.
struct L17TplFlipCard: View {
    let chapters: [L17Chapter]
    let index: Int
    let onClose: () -> Void
    let onStart: () -> Void

    @State private var open = false
    @State private var closeTick = 0
    @State private var liftTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang

    private var chapter: L17Chapter { chapters[min(max(index, 0), max(chapters.count - 1, 0))] }

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(CheinColor.ground.opacity(0.5))
                .opacity(open ? 1 : 0)
                .ignoresSafeArea()
                .onTapGesture { close(then: onClose) }
                .accessibilityLabel(Text(L17Copy("收起章节卡", "Collapse chapter card").text(lang)))
                .accessibilityAddTraits(.isButton)
            L17TplFlipFaces(angle: open ? 180 : 0, crossfade: reduceMotion, front: front, back: back)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .shadow(color: CheinColor.ground.opacity(0.6), radius: CheinSpace.sectionTop, y: CheinSpace.titleToContent)
                .scaleEffect(open ? 1 : 0.42)
                .opacity(open || !reduceMotion ? 1 : 0)
                .padding(.horizontal, L17Metric.stack + 2)
                .padding(.top, CheinSpace.rowHeight)
                .padding(.bottom, CheinSpace.sectionTop + L17Metric.tight)
        }
        .onAppear {
            liftTick += 1
            withAnimation(reduceMotion ? CheinMotion.glass : CheinMotion.pop) { open = true }
        }
        .cheinHaptic(.medium, trigger: liftTick)
        .cheinHaptic(.light, trigger: closeTick)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var front: some View {
        ZStack(alignment: .bottomLeading) {
            L17Mark(symbol: L17TplStory.symbol(chapter), picture: chapter.cover)
            LinearGradient(colors: [.clear, CheinColor.ground.opacity(0.8)], startPoint: .center, endPoint: .bottom)
            L17Text(L17TplStory.split(chapter.title).key, style: .subhead, weight: .semibold)
                .padding(L17Metric.stack + 2)
        }
    }

    private var back: some View {
        let parts = L17TplStory.split(chapter.title)
        let mins = L17TplStory.minutes(chapter)
        return VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                L17Mark(symbol: L17TplStory.symbol(chapter), picture: chapter.cover)
                LinearGradient(colors: [CheinColor.ground.opacity(0.1), CheinColor.surface.opacity(0.95)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: L17Metric.tight / 2) {
                    L17Text(parts.key, style: .caption, weight: .semibold, color: CheinColor.warning)
                        .tracking(1)
                    L17Text(parts.name, style: .title2, weight: .bold)
                }
                .padding(.horizontal, L17Metric.inset + 2)
                .padding(.bottom, L17Metric.stack + 2)
            }
            .frame(height: CheinSpace.rowHeight * 3 + L17Metric.stack)
            .overlay(alignment: .topTrailing) {
                CheinGlassClose { close(then: onClose) }
                    .padding(L17Metric.stack)
                    .accessibilityLabel(Text(L17Copy("收起章节卡", "Collapse chapter card").text(lang)))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L17Text(L17Copy("\(chapter.nodes.count) 个节点 · 约 \(mins) 分钟", "\(chapter.nodes.count) stops · about \(mins) min"), style: .footnote, color: CheinColor.textTertiary)
                        .padding(.bottom, L17Metric.stack - 2)
                        .l17TplRise(0.35)
                    L17Text(chapter.story, style: .body, color: CheinColor.textSecondary)
                        .padding(.bottom, L17Metric.inset + 2)
                        .l17TplRise(0.4)
                    L17Text(L17Copy("人物", "Characters"), style: .footnote, weight: .semibold, color: CheinColor.textTertiary)
                        .padding(.bottom, L17Metric.stack - 2)
                        .l17TplRise(0.45)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: L17Metric.stack + 2) {
                            ForEach(L17TplStory.cast) { member in
                                VStack(spacing: L17Metric.tight / 2) {
                                    L17Mark(symbol: member.symbol, picture: L17Pic.face(member.id))
                                        .frame(width: CheinSpace.titleToContent * 2 + 4, height: CheinSpace.titleToContent * 2 + 4)
                                        .clipShape(Circle())
                                    L17Text(member.name, style: .caption, color: CheinColor.textSecondary, alignment: .center)
                                }
                                .frame(width: CheinSpace.rowHeight + 2)
                            }
                        }
                    }
                    .padding(.bottom, L17Metric.inset + 2)
                    .l17TplRise(0.5)
                    L17Text(L17Copy("站点", "Stops"), style: .footnote, weight: .semibold, color: CheinColor.textTertiary)
                        .padding(.bottom, L17Metric.stack - 2)
                        .l17TplRise(0.55)
                    ForEach(Array(chapter.nodes.enumerated()), id: \.element.id) { offset, node in
                        VStack(spacing: 0) {
                            CheinColor.secondaryFill.frame(height: 0.5)
                            HStack(spacing: L17Metric.stack - 2) {
                                L17Text(L17Copy("\(offset + 1)", "\(offset + 1)"), style: .caption, weight: .heavy, color: CheinColor.primaryText, alignment: .center)
                                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                    .background(CheinColor.warning, in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    L17Text(node.name, style: .subhead, weight: .semibold)
                                    L17Text(
                                        L17Copy("\(node.address.zh) · 约 \(node.minutes) 分钟 · \(node.game.zh)", "\(node.address.en) · about \(node.minutes) min · \(node.game.en)"),
                                        style: .caption,
                                        color: CheinColor.textTertiary
                                    )
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, L17Metric.stack - 2)
                        }
                        .l17TplRise(0.6 + Double(offset) * 0.05)
                    }
                }
                .padding(.horizontal, L17Metric.inset + 2)
                .padding(.vertical, L17Metric.stack + 2)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            L17TplBusyButton(title: L17Copy("开始这一章", "Start this chapter")) {
                close(then: onStart)
            }
            .padding(.horizontal, L17Metric.inset + 2)
            .padding(.bottom, L17Metric.inset + 2)
        }
        .background(.ultraThinMaterial)
        .background(CheinColor.surface.opacity(0.9))
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
    }

    private func close(then done: @escaping () -> Void) {
        closeTick += 1
        withAnimation(reduceMotion ? CheinMotion.glass : CheinMotion.sheet, completionCriteria: .logicallyComplete) {
            open = false
        } completion: {
            done()
        }
    }
}

/// The theme-entry deck: stacked chapter cards (front, two peeking behind), a tap or a sideways swipe sends the
/// front card down and the next one forward with a spring; long-press lifts and flips the front card.
struct L17TplWelcomeDeck: View {
    let chapters: [L17Chapter]
    @Binding var current: Int
    let onLift: (Int) -> Void

    @State private var outgoing: Int?
    @State private var swapTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang

    @ScaledMetric(relativeTo: .title3) private var cardHeight = L17Metric.hero + CheinSpace.cta

    private var count: Int { max(chapters.count, 1) }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                ForEach(Array(chapters.enumerated()), id: \.element.id) { offset, chapter in
                    card(chapter, at: offset)
                }
            }
            .frame(width: L17Metric.hero - CheinSpace.titleToContent, height: cardHeight)
            .contentShape(Rectangle())
            .onTapGesture { advance(1) }
            .onLongPressGesture(minimumDuration: 0.48) { onLift(current) }
            .simultaneousGesture(
                DragGesture(minimumDistance: CheinSpace.titleToContent)
                    .onEnded { value in
                        let dx = value.translation.width
                        guard abs(dx) > abs(value.translation.height), abs(dx) >= CheinSpace.sectionTop else { return }
                        advance(dx < 0 ? 1 : -1)
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L17Copy("章节卡，点按切换", "Chapter card, tap to switch").text(lang)))
            .accessibilityValue(Text(chapters.isEmpty ? "" : chapters[current % count].title.text(lang)))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { advance(1) }
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: advance(1)
                case .decrement: advance(-1)
                @unknown default: break
                }
            }
            .accessibilityAction(named: Text(L17Copy("展开章节卡", "Open chapter card").text(lang))) { onLift(current) }
            dots
        }
        .cheinHaptic(.selection, trigger: swapTick)
    }

    private var dots: some View {
        HStack(spacing: 0) {
            ForEach(chapters.indices, id: \.self) { dot in
                Button(action: { jump(to: dot) }) {
                    Capsule()
                        .fill(dot == current ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .frame(width: dot == current ? L17Metric.block - 4 : 7, height: 7)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17TplStory.split(chapters[dot].title).key.text(lang)))
                .accessibilityAddTraits(dot == current ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.pop, value: current)
    }

    private func card(_ chapter: L17Chapter, at offset: Int) -> some View {
        let depth = (offset - current + count) % count
        let leaving = outgoing == offset
        let parts = L17TplStory.split(chapter.title)
        // The deck translates the short title separately from the full chapter heading.
        let name = chapter.id == "ch1" ? "Year on the Door Plate" : parts.name.en
        let mins = L17TplStory.minutes(chapter)
        return ZStack {
            L17Mark(symbol: L17TplStory.symbol(chapter), picture: chapter.cover)
            VStack(spacing: L17Metric.tight / 2) {
                L17Text(parts.key, style: .caption, weight: .semibold, alignment: .center)
                    .tracking(lang == .en ? 0.5 : 2)
                    .opacity(0.85)
                L17Text(L17Copy(parts.name.zh, name.uppercased()), style: .title3, weight: .bold, alignment: .center)
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.inset)
            .padding(.bottom, CheinSpace.sectionTop)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [CheinColor.ground.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom))
            .frame(maxHeight: .infinity, alignment: .top)
            Rectangle()
                .fill(.ultraThinMaterial)
                .mask(LinearGradient(colors: [.clear, CheinColor.ground, CheinColor.ground], startPoint: .top, endPoint: .bottom))
                .frame(height: cardHeight * 0.46)
                .frame(maxHeight: .infinity, alignment: .bottom)
            HStack {
                L17Text(L17Copy("约 \(mins) 分钟 · \(chapter.nodes.count) 个节点", "About \(mins) min · \(chapter.nodes.count) stops"), style: .caption, weight: .medium)
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", style: .caption)
                    .frame(width: CheinSpace.titleToContent + 2, height: CheinSpace.titleToContent + 2)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            }
            .padding(.horizontal, L17Metric.stack + 2)
            .padding(.bottom, L17Metric.stack)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .overlay(CheinRadius.continuous(CheinRadius.l).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
        .shadow(color: CheinColor.ground.opacity(0.55), radius: CheinSpace.titleToContent, y: CheinSpace.titleToContent)
        .brightness(leaving ? 0 : shade(depth))
        .scaleEffect(leaving ? 0.94 : shrink(depth), anchor: .top)
        .rotation3DEffect(.degrees(leaving && !reduceMotion ? -18 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
        .offset(y: leaving ? CheinSpace.rowHeight + L17Metric.tight : lift(depth))
        .opacity(leaving ? 0 : fade(depth))
        .zIndex(leaving ? 6 : Double(5 - min(depth, 3)))
        .allowsHitTesting(false)
    }

    private func shrink(_ depth: Int) -> CGFloat {
        switch depth {
        case 0: return 1
        case 1: return 0.92
        case 2: return 0.84
        default: return 0.78
        }
    }

    private func lift(_ depth: Int) -> CGFloat {
        switch depth {
        case 0: return 0
        case 1: return -(L17Metric.block - 4)
        case 2: return -(CheinSpace.sectionTop + L17Metric.tight)
        default: return -(CheinSpace.fieldHeight - L17Metric.tight)
        }
    }

    private func fade(_ depth: Int) -> Double {
        switch depth {
        case 0: return 1
        case 1: return 0.85
        case 2: return 0.6
        default: return 0
        }
    }

    private func shade(_ depth: Int) -> Double {
        switch depth {
        case 0: return 0
        case 1: return -0.28
        case 2: return -0.45
        default: return -0.5
        }
    }

    private func advance(_ step: Int) {
        guard chapters.count > 1 else { return }
        go(to: ((current + step) % count + count) % count, send: step > 0)
    }

    private func jump(to target: Int) {
        guard target != current else { return }
        go(to: target, send: true)
    }

    private func go(to target: Int, send: Bool) {
        swapTick += 1
        if reduceMotion {
            current = target
            return
        }
        if send {
            let leaving = current
            withAnimation(CheinMotion.sheet) { outgoing = leaving }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 200_000_000)
                withAnimation(CheinMotion.pop) {
                    outgoing = nil
                    current = target
                }
            }
        } else {
            withAnimation(CheinMotion.pop) { current = target }
        }
    }
}
