#if canImport(UIKit)
import CheinDesign
import SRCore
import SwiftUI

/// 护照：飞进来、掀开、连翻，停下来等「盖章」；按了接着盖章、清点，再停下来归手翻，按「回到票夹」合上，书退到票的背后就叫 onDone。
struct SRPassportView: View {
    let look: Look
    weak var feel: DGFeelSink?
    let onDone: () -> Void
    @StateObject private var show: SRPassportShow
    @State private var isGone = false
    @GestureState private var isTouching = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase

    init(content: SRPassportContent, look: Look, feel: DGFeelSink? = nil, onDone: @escaping () -> Void) {
        self.look = look; self.feel = feel; self.onDone = onDone
        _show = StateObject(wrappedValue: SRPassportShow(content: content, look: look))
    }

    var body: some View {
        if let kit = SRPassportKit.shared {
            GeometryReader { box in
                ZStack(alignment: .top) {
                    Color.black
                    if show.isStill || !reduced {
                        SRPassportMetal(kit: kit, show: show).opacity(show.isReady ? 1 : 0)
                            .animation(reduced || show.isSeen ? .linear(duration: 0.4) : nil, value: show.isReady)
                    }
                    SRPassportHeading(show: show)
                    hands
                    if let lens = show.lens { SRPassportLens(lens: lens, screen: box.size, reduced: reduced) { show.lens = nil; show.lifted = nil }.id(lens.index) }
                    SRPassportButton(title: "盖章", isOn: show.isReady && show.gate.isHeld) { show.stamp() }
                        .position(x: box.size.width / 2, y: box.size.height - 57)
                    SRPassportButton(title: "回到票夹", isOn: show.isReady && show.isResting && show.lens == nil && !isGone) { leave() }
                        .position(x: box.size.width / 2, y: box.size.height - 57)
                }
            }
            .ignoresSafeArea()
            .opacity(isGone ? 0 : 1)
            .onAppear { show.isStill = reduced; show.feel = feel; show.onDone = onDone; show.start() }
            .onDisappear { show.pause() }
            .onChange(of: phase) { _, now in now == .active ? show.start() : show.pause() }
        } else {
            SRPassportFlat(content: show.content, look: look, onDone: onDone)
        }
    }

    private func leave() {
        guard show.mayLeave else { return }
        guard show.isStill else { return show.leave() }
        withAnimation(.linear(duration: 0.4)) { isGone = true } completion: { onDone() }
    }

    private var hands: some View {
        Color.clear.contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).updating($isTouching) { _, on, _ in on = true }.onChanged(show.touch).onEnded(show.release))
            .onChange(of: isTouching) { _, on in if !on { show.cancel() } }
            .accessibilityElement()
            .accessibilityLabel("护照，第 \(show.page + 1) 页，共 \(SRPassportHand.spreads.count) 页")
            .accessibilityValue(show.content.spoken(page: show.page))
            .accessibilityAdjustableAction { show.turn($0 == .increment ? 1 : -1) }
            .accessibilityAction(named: "上一页") { show.turn(-1) }
            .accessibilityAction(named: "下一页") { show.turn(1) }
            .accessibilityActions { ForEach(show.here.filter { !show.name($0).isEmpty }, id: \.self) { i in Button(show.name(i)) { show.open(i) } } }
            .accessibilityHidden(!show.isResting || show.lens != nil)
    }
}

/// 停在第几毫秒的那一刻，逐帧截图比对用。
struct SRPassportFrame: View {
    @StateObject private var show: SRPassportShow
    init(content: SRPassportContent, look: Look, ms: Double) { _show = StateObject(wrappedValue: SRPassportShow(content: content, look: look, fixed: ms)) }
    var body: some View {
        ZStack(alignment: .top) {
            Color.black
            if let kit = SRPassportKit.shared { SRPassportMetal(kit: kit, show: show) }
            SRPassportHeading(show: show)
        }
        .ignoresSafeArea()
    }
}

/// 书上面那一行：地点和日期。
private struct SRPassportHeading: View {
    @ObservedObject var show: SRPassportShow
    var body: some View {
        HStack(spacing: 12) { ForEach(show.heading.words, id: \.self) { Text($0) } }
            .font(.cheinFigure(21, weight: .semibold, relativeTo: .body)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity).padding(.horizontal, 20).padding(.top, max(0, show.script?.camera.title ?? 0))
            .opacity(show.isReady ? show.heading.opacity : 0).allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct SRPassportButton: View {
    let title: String, isOn: Bool, action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.cheinFigure(16, weight: .bold, relativeTo: .body)).tracking(2).foregroundStyle(Color(white: 17 / 255))
                .frame(width: 239, height: 54).background(.white, in: Capsule())
        }
        .buttonStyle(.storyPress).opacity(isOn ? 1 : 0).allowsHitTesting(isOn).accessibilityHidden(!isOn)
        .animation(.easeInOut(duration: 0.25), value: isOn)
    }
}

/// 揭起来放大看，再点放回原处。
private struct SRPassportLens: View {
    let lens: SRPassportShow.Lens, screen: CGSize, reduced: Bool, onClose: () -> Void
    @State private var isUp = false

    var body: some View {
        let ratio = lens.height / max(1, lens.width), w = min(screen.width * 0.8, screen.height * 0.5 / ratio)
        ZStack(alignment: .top) {
            Color(.sRGB, red: 3 / 255, green: 4 / 255, blue: 12 / 255).opacity(isUp ? 0.66 : 0)
            Image(decorative: lens.picture, scale: 1).resizable().interpolation(.high)
                .frame(width: isUp ? w : lens.width, height: isUp ? w * ratio : lens.height)
                .rotationEffect(.degrees(isUp ? 0 : lens.turn))
                .shadow(color: .black.opacity(isUp ? 0.4 : 0), radius: 24, y: 16)
                .position(x: isUp ? screen.width / 2 : lens.x, y: isUp ? screen.height * 0.41 : lens.y)
            VStack(spacing: 10) {
                Text(lens.name).font(.cheinFigure(26, weight: .semibold, relativeTo: .body))
                if !lens.note.isEmpty { Text(lens.note).font(.cheinFigure(16, weight: .regular, relativeTo: .body)) }
            }
            .foregroundStyle(.white).multilineTextAlignment(.center).padding(.horizontal, 24).padding(.top, screen.height * 0.8).opacity(isUp ? 1 : 0)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: close)
        .onAppear { withAnimation(move) { isUp = true } }
        .accessibilityElement(children: .ignore).accessibilityLabel([lens.name, lens.note].filter { !$0.isEmpty }.joined(separator: "，"))
        .accessibilityAddTraits([.isButton, .isModal]).accessibilityAction(.default, close).accessibilityAction(.escape, close)
    }
    private var move: Animation { reduced ? .linear(duration: 0.15) : .spring(response: 0.42, dampingFraction: 0.84) }
    private func close() {
        guard isUp else { return }
        withAnimation(move) { isUp = false } completion: { onClose() }
    }
}

/// 拿不到显卡：平着的两页，点上半、下半翻。
private struct SRPassportFlat: View {
    let content: SRPassportContent, look: Look, onDone: () -> Void
    @State private var page = 1
    @State private var faces: [CGImage] = []
    @Environment(\.displayScale) private var scale

    var body: some View {
        GeometryReader { box in
            let camera = SRPassportCamera(width: box.size.width, height: box.size.height)
            ZStack {
                Color.black
                VStack(spacing: 0) {
                    ForEach([0, 1], id: \.self) { half in
                        Group { if faces.count == 4 { Image(decorative: faces[page * 2 + half], scale: scale).resizable() } else { Color.clear } }
                            .frame(width: camera.width, height: camera.height).contentShape(Rectangle())
                            .onTapGesture { withAnimation(.linear(duration: 0.2)) { page = half } }
                    }
                }
                .accessibilityElement().accessibilityLabel("护照，第 \(page + 1) 页，共 2 页").accessibilityValue(content.spoken(page: page))
                .accessibilityAdjustableAction { page = $0 == .increment ? 1 : 0 }
                SRPassportButton(title: "回到票夹", isOn: true, action: onDone).position(x: box.size.width / 2, y: box.size.height - 57)
            }
            .task {
                let content = self.content, look = self.look, scale = self.scale
                faces = await Task.detached {
                    let art = SRPassportArtFor.make(look, content: content, page: CGSize(width: camera.width, height: camera.height), scale: scale)
                    return SRPassportHand.spreads.flatMap { spread in [false, true].map { low -> CGImage in
                        let sheet = art.sheet(SRPassportScript.face(spread, low: low, count: art.count))
                        return sheet.stamped ?? sheet.ink
                    } }
                }.value
            }
        }
        .ignoresSafeArea()
    }
}

extension SRPassportContent {
    /// 这一页写了什么，读屏用。空的不念。
    func spoken(page: Int) -> String {
        let all: [String]
        if page == 0 {
            all = [title, city, date, number] + stops.map(\.name) + [kilometres.map { String(format: "走了 %.1f 公里", $0) } ?? ""]
        } else {
            all = stops.map { [$0.name, $0.day].filter { !$0.isEmpty }.joined(separator: " ") } + items.map(\.name) + dice.map { "掷出 \($0)" } + [echo, ending]
        }
        return all.filter { !$0.isEmpty }.joined(separator: "，")
    }
}
#endif
