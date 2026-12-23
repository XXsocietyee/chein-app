import CheinDesign
import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 出发前先听宠物说两句：一张卡，上面一个气泡一个字一个字出来，下面是它自己。
/// 气泡说完留着，直到点「出发」、点叉、或点卡外面。
struct StoryGreetCard: View {
    let pet: Pet
    let words: CheinCopy
    let onStart: () -> Void, onClose: () -> Void

    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var typeScale: CGFloat = 1
    @State private var store = PetSheetStore()
    @State private var start = Date.now
    @State private var opened = false
    @State private var closing = false
    @State private var talking = false
    @State private var finished = false
    @State private var hopped = false

    private var name: String { lang == .en ? pet.rawValue.capitalized : pet.name }
    private var line: String { words.text(lang).replacingOccurrences(of: "{pet}", with: name) }
    private var leading: Bool { skin.look == .cyber }
    private var glass: Bool { skin.look == .stardust || skin.look == .survival }
    private var radius: CGFloat {
        switch skin.look {
        case .stardust: 34
        case .survival: 30
        case .cyber: 16
        case .paper: 0
        }
    }

    var body: some View {
        ZStack {
            StoryPaint.dark.opacity(dim)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { leave(onClose) }  // 验收放行 S11：铺满整屏  // 验收放行 S16：点卡外面收起，卡上有「出发」这个主按钮
                .accessibilityHidden(true)
            card
                .frame(maxWidth: 330, maxHeight: 564)
                .padding(24)
                .scaleEffect(opened || reduceMotion ? 1 : 0.86)
                .offset(y: opened || reduceMotion ? 0 : 16)
        }
        .opacity(opened && !closing ? 1 : 0)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { leave(onClose) }
        .accessibilityIdentifier("story.greet")
        .task { await play() }
        .onDisappear { store.leave() }
    }

    private var dim: Double {
        switch skin.look {
        case .stardust: 0.22
        case .survival: 0.18
        case .paper: 0.38
        case .cyber: 0.5
        }
    }

    private var card: some View {
        VStack(alignment: leading ? .leading : .center, spacing: 0) {
            Text(CheinCopy(zh: "出发前", en: "Before you go").text(lang))
                .font(.system(size: typeScale * 12, weight: .bold))
                .tracking(leading ? 1.6 : 2.4)
                .foregroundStyle(leading ? skin.ground : skin.mute)
                .padding(.horizontal, leading ? 8 : 0)
                .padding(.vertical, leading ? 4 : 0)
                .background { if leading { RoundedRectangle(cornerRadius: 6).fill(skin.accent) } }
                .padding(.horizontal, leading ? 0 : 36)
            Text(name)
                .font(.system(size: typeScale * 22, weight: skin.look == .paper || leading ? .bold : .semibold))
                .foregroundStyle(skin.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 10)
                .padding(.bottom, 10)
            ScrollView {
                VStack(spacing: 14) {
                    bubble
                    figure.frame(maxWidth: 240)
                }
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            go.padding(.top, 16)
        }
        .multilineTextAlignment(leading ? .leading : .center)
        .padding(.top, 26)
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .background { surface }
        .overlay(alignment: .topTrailing) { close }
    }

    @ViewBuilder private var surface: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if glass {
            shape.fill(.ultraThinMaterial)
                .overlay { shape.fill(skin.ground.opacity(0.5)) }
                .overlay { shape.strokeBorder(skin.ink.opacity(0.22), lineWidth: 1) }
                .environment(\.colorScheme, skin.isLight ? .light : .dark)
        } else {
            shape.fill(Color(skin.base.card))
                .overlay(alignment: .leading) { if leading { skin.accent.frame(width: 7) } }
                .clipShape(shape)
                .shadow(color: StoryPaint.dark.opacity(0.4), radius: 30, y: 20)
        }
    }

    // MARK: 气泡

    private var bubbleFill: Color { leading ? skin.ground : StoryPaint.light.opacity(0.94) }
    private var bubbleInk: Color { leading ? Color(skin.base.accent2) : StoryPaint.dark.opacity(0.92) }
    private var bubbleRadius: CGFloat {
        switch skin.look {
        case .stardust, .paper: 20
        case .survival: 8
        case .cyber: 0
        }
    }

    private var bubble: some View {
        // 先按整句占好地方，字出来的时候下面不跳。
        speech(line).hidden()
            .overlay(alignment: .top) {
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || finished)) { frame in
                    let count = reduceMotion || finished ? line.count : StoryGreetPace.shown(line, at: frame.date.timeIntervalSince(start))
                    speech(String(line.prefix(count)))
                }
                .opacity(talking || reduceMotion ? 1 : 0)
                .scaleEffect(talking || reduceMotion ? 1 : 0.97)
                .offset(y: talking || reduceMotion ? 0 : 8)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(line))
    }

    private func speech(_ text: String) -> some View {
        Text(text.isEmpty ? " " : text)
            .font(.system(size: typeScale * 15, weight: .medium))
            .lineSpacing(6.8)
            .foregroundStyle(bubbleInk)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: leading ? .leading : .center)
            .padding(.horizontal, 16)
            .padding(.vertical, 17)
            .background(bubbleFill, in: RoundedRectangle(cornerRadius: bubbleRadius))
            .overlay(alignment: .bottom) { StoryBubbleTail().fill(bubbleFill).frame(width: 18, height: 9).offset(y: 9) }
            .padding(.bottom, 9)
    }

    // MARK: 宠物和按钮

    private var figure: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { frame in
            PetPicture(store: store, sheet: PetSheet(pet, talking && !finished ? .talk : .idle, .stage),
                       seconds: max(0, frame.date.timeIntervalSince(start)), reduced: reduceMotion)
        }
        .offset(y: hopped ? -18 : 0)
        .accessibilityHidden(true)
    }

    private var go: some View {
        let shape = RoundedRectangle(cornerRadius: glass ? 25 : leading ? 10 : 2)
        return Button { leave(onStart) } label: {  // 验收放行 S16：卡上只有这一个主按钮
            Text(CheinCopy(zh: "出发", en: "Start").text(lang))
                .font(.system(size: typeScale * 14, weight: .bold))
                .tracking(skin.look == .paper ? 3.4 : 0.8)
                .foregroundStyle(glass ? StoryPaint.dark.opacity(0.92) : skin.ground)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(glass ? StoryPaint.light : skin.accent, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(CheinPressStyle(.pill, haptic: false))
        .accessibilityIdentifier("story.greet.start")
    }

    private var close: some View {
        Button { leave(onClose) } label: {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .semibold))  // 验收放行 S10：32 点圆里的叉，旁边有整块的点按区
                .foregroundStyle(skin.ink)
                .frame(width: 32, height: 32)
                .background(skin.ink.opacity(0.12), in: RoundedRectangle(cornerRadius: leading ? 10 : 16))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(CheinPressStyle(.pill, haptic: false))
        .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
        .padding(6)
    }

    // MARK: 节奏

    private func play() async {
        start = .now
        store.load(PetSheet(pet, .idle, .stage))
        store.load(PetSheet(pet, .talk, .stage))
        if reduceMotion { opened = true; finished = true; return }
        withAnimation(.timingCurve(0.2, 0.9, 0.25, 1.2, duration: 0.5)) { opened = true }
        guard await wait(StoryGreetPace.wait) else { return }
        withAnimation(.timingCurve(0.2, 0.9, 0.25, 1.2, duration: 0.3)) { talking = true }
        guard await wait(StoryGreetPace.end(line) - StoryGreetPace.wait) else { return }
        finished = true
        withAnimation(.easeOut(duration: 0.2)) { hopped = true }
        guard await wait(0.2) else { return }
        withAnimation(.bouncy(duration: 0.5)) { hopped = false }
    }

    private func wait(_ seconds: Double) async -> Bool {
        do { try await Task.sleep(for: .seconds(seconds)); return true } catch { return false }
    }

    /// 只走一次；淡完再告诉外面。
    private func leave(_ then: @escaping () -> Void) {
        guard !closing else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { closing = true }
        Task {
            if !reduceMotion { _ = await wait(0.25) }
            then()
        }
    }
}

/// 气泡下面的小尖角。
private struct StoryBubbleTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines([CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.midX, y: rect.maxY)])
        path.closeSubpath()
        return path
    }
}
