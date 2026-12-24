#if canImport(UIKit)
import CheinDesign
import SRCore
import SwiftUI

/// 护照：飞进来、掀开、连翻，停下来等「盖章」；按了接着盖章、清点，再停下来归手翻，按「回到票夹」合上，书退到票的背后就叫 onDone。
struct SRPassportView: View {
    let look: Look, content: SRPassportContent
    weak var feel: DGFeelSink?
    let onDone: () -> Void
    @StateObject private var show: SRPassportShow
    @State private var isGone = false
    @GestureState private var isTouching = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase

    init(content: SRPassportContent, look: Look, feel: DGFeelSink? = nil, onDone: @escaping () -> Void) {
        self.look = look; self.content = content; self.feel = feel; self.onDone = onDone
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
            .onChange(of: content.late) { _, _ in show.renew(content) }
        } else {
            SRPassportFlat(content: content, look: look, onDone: onDone)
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
            .accessibilityLabel("护照，第 \(show.page + 1) 页，共 \(show.book.turns.count) 页")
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

/// 拿不到显卡：平着的几页，点上半往前翻、下半往后翻。画好一跨页看一跨页，只留眼前的。
private struct SRPassportFlat: View {
    let content: SRPassportContent, look: Look, onDone: () -> Void
    @State private var page: Int?
    @State private var faces: [CGImage] = []
    private struct Wanted: Equatable { var page: Int, late: Int, width: Double }
    private var here: Int { page ?? content.book.turns.count - 1 }
    @Environment(\.displayScale) private var scale

    var body: some View {
        GeometryReader { box in
            let camera = SRPassportCamera(width: box.size.width, height: box.size.height)
            ZStack {
                Color.black
                VStack(spacing: 0) {
                    ForEach([0, 1], id: \.self) { half in
                        Group { if faces.count == 2 { Image(decorative: faces[half], scale: scale).resizable() } else { Color.clear } }
                            .frame(width: camera.width, height: camera.height).contentShape(Rectangle())
                            .onTapGesture { turn(half == 0 ? -1 : 1) }
                    }
                }
                .accessibilityElement().accessibilityLabel("护照，第 \(here + 1) 页，共 \(content.book.turns.count) 页").accessibilityValue(content.spoken(page: here))
                .accessibilityAdjustableAction { turn($0 == .increment ? 1 : -1) }
                SRPassportButton(title: "回到票夹", isOn: true, action: onDone).position(x: box.size.width / 2, y: box.size.height - 57)
            }
            .task(id: Wanted(page: here, late: content.late, width: camera.width)) {
                let content = self.content, look = self.look, scale = self.scale, spread = content.book.turns[here]
                let next = await Task.detached {
                    let art = SRPassportArtFor.make(look, content: content, page: CGSize(width: camera.width, height: camera.height), scale: scale), tally = Self.tally(content, art, camera, spread)
                    return [false, true].map { low -> CGImage in Self.lay(art.flat(content.book.face(spread, low: low)), low ? [] : tally, camera, scale) }
                }.value
                if !Task.isCancelled { faces = next }
            }
        }
        .ignoresSafeArea()
    }
    private func turn(_ way: Int) { withAnimation(.linear(duration: 0.2)) { page = min(content.book.turns.count - 1, max(0, here + way)) } }

    /// 会落下来的那几样，这里直接放在页上。
    private nonisolated static func tally(_ content: SRPassportContent, _ art: any SRPassportArt, _ camera: SRPassportCamera, _ spread: Int) -> [(thing: SRPassportThing, picture: CGImage)] {
        let named = Set(content.items.indices.filter { content.items[$0].picture == nil }), photos = min(2, content.stops.filter { $0.photo != nil }.count)
        let all = SRPassportLayout.front(photos: photos, stickerRatio: nil, width: camera.width)
            + SRPassportLayout.tally(stops: content.stops.count, hasImages: content.hasImages, clues: content.clues, items: content.items.count, named: named, dice: content.dice.count, width: camera.width, height: camera.height)
        return all.filter { $0.spread == spread }.compactMap { thing -> (thing: SRPassportThing, picture: CGImage)? in
            let size = CGSize(width: thing.width, height: thing.height), picture: CGImage?
            switch thing.kind {
            case .photo(let i): picture = art.photo(i, size)
            case .stop(let i): picture = art.stop(i, size)
            case .item(let i): picture = art.item(i, size)
            case .sticker: picture = nil
            }
            return picture.map { (thing: thing, picture: $0) }
        }
    }
    private nonisolated static func lay(_ page: CGImage, _ things: [(thing: SRPassportThing, picture: CGImage)], _ camera: SRPassportCamera, _ scale: CGFloat) -> CGImage {
        guard !things.isEmpty else { return page }
        let W = camera.width, H = camera.height
        return SRPassportSurvivalKit.picture(CGSize(width: W, height: H), scale) { x in
            SRPassportSurvivalKit.put(page, CGRect(x: 0, y: 0, width: W, height: H), in: x)
            for (thing, picture) in things {
                x.saveGState(); x.translateBy(x: thing.x + W / 2, y: H - thing.v); x.rotate(by: thing.turn * .pi / 180)
                SRPassportSurvivalKit.put(picture, CGRect(x: -thing.width / 2, y: -thing.height / 2, width: thing.width, height: thing.height), in: x); x.restoreGState()
            }
        }
    }
}

extension SRPassportContent {
    /// 这一页写了什么，读屏用。空的不念。
    func spoken(page: Int) -> String {
        let book = self.book, turns = book.turns, all: [String]
        if page < book.sealPage, turns.indices.contains(page) {
            let up = book.front[page * 2], low = book.front[page * 2 + 1]
            all = (up.isWide ? up.stops : up.stops + low.stops).flatMap { [name($0), stops[$0].day] }
        } else if page == book.sealPage {
            all = [title, city, date, number] + stops.map(\.name) + [kilometres.map { String(format: "走了 %.1f 公里", $0) } ?? ""]
        } else {
            all = (items.isEmpty ? stops.map(\.name) : items.map(\.name)) + [clue] + dice.map { "掷出 \($0)" } + [closing]
        }
        return all.filter { !$0.isEmpty }.joined(separator: "，")
    }
}
#endif
