import SRCore
import SRStory
import SwiftUI
import CheinDesign

/// 正文里还没做完的一站：小地图、站名、距离、当前该做的事。做完以后什么都不画，由 `StoryStopMark` 接手。
/// 上面那块打开地图，其余打开这一站；地图和距离都从外面来，这里不定位、不发请求。
public struct StoryStopCard: View {
    private let stop: StoryStop
    private let distance: String?
    private let map: AnyView?
    private let cued: Bool
    private let onOpen: () -> Void
    private let onMap: () -> Void

    @Environment(\.storySkin) private var skin
    @Environment(\.storyStopDetail) private var detail
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.storyStill) private var still
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    @State private var width: CGFloat = 342
    @State private var gate = StoryTapGate()
    @State private var asking = false
    /// 玩家说过「我已经到了」，这张卡不再问第二次。
    @State private var assured = false
    @State private var landed = false

    public init(stop: StoryStop, distance: String?, map: AnyView?, cued: Bool, onOpen: @escaping () -> Void, onMap: @escaping () -> Void) {
        self.stop = stop; self.distance = distance; self.map = map; self.cued = cued; self.onOpen = onOpen; self.onMap = onMap
    }

    public var body: some View {
        if let face = StoryStopFace(state: stop.state, delivery: detail.delivery) {
            card(face)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                .modifier(StoryStopEntrance(landed: landed || still, reduced: reduceMotion))
                .padding(.horizontal, -StoryStopLayout(width: width, scale: scale, hasMap: map != nil).outset)
                .padding(.bottom, 10) // 网页后面空 40，页面自己留了 30
                .onGeometryChange(for: Bool.self) { proxy in
                    guard let view = proxy.bounds(of: .scrollView) else { return true }
                    return StoryStopEntry.begins(top: -view.minY, height: proxy.size.height, viewport: view.height)
                } action: { if $0 { landed = true } }
                .alert(StoryStopCopy.notYet.text(lang), isPresented: $asking) {
                    Button(StoryStopCopy.keepWalking.text(lang), role: .cancel) {}
                    Button(StoryStopCopy.alreadyHere.text(lang)) { assured = true; onOpen() }  // 验收放行 S11：系统弹窗里的按钮
                } message: {
                    Text(stop.name)
                }
        }
    }

    // MARK: 版式

    private func card(_ face: StoryStopFace) -> some View {
        let layout = StoryStopLayout(width: width, scale: scale, hasMap: map != nil)
        // 物件图占掉右边一条，剩下的宽度里再看放不放得下。
        let taken = detail.object != nil && layout.showsObjectBeside ? StoryStopLayout.textClear - StoryStopLayout.inset : 0
        let stacked = StoryStopLayout(width: width - taken, scale: scale, hasMap: map != nil).stacks(action: action(face) ?? status(face), aside: StoryStopCopy.way.text(lang))
        return ZStack(alignment: .top) {
            if let map { strip(map) }
            VStack(spacing: 0) {
                if let area = layout.mapArea { mapButton(area) }
                Button { open(face) } label: { words(face, layout: layout, stacked: stacked) }
                    .buttonStyle(.storyCard)
                    // 等着的时候也按得动、会震，只是 `open` 不再发
                    .disabled(face.weight == .quiet)
                    .accessibilityLabel(Text(spoken(face)))
                    .overlay(alignment: stacked ? .bottomLeading : .bottomTrailing) { way }
            }
        }
        .background { surface }
        .clipShape(shape)
        .overlay { edge(face) }
        .shadow(color: paint.shadow.map { Color($0) } ?? .clear, radius: paint.shadowRadius, y: paint.shadowY)
        .animation(.easeOut(duration: reduceMotion ? 0.15 : 0.3), value: face)
        .accessibilityElement(children: .contain)
    }

    /// 小地图只是画，点按归上面那块按钮；下沿化进卡片底色里。
    private func strip(_ map: AnyView) -> some View {
        map
            .frame(maxWidth: .infinity)
            .frame(height: StoryStopLayout.mapHeight)
            .clipped()
            .overlay {
                if !reduceTransparency {
                    Rectangle().fill(.ultraThinMaterial)
                        .mask(LinearGradient(colors: [.clear, .black], startPoint: UnitPoint(x: 0.5, y: 0.3), endPoint: .bottom))
                }
            }
            .overlay { LinearGradient(colors: [Color(paint.fade).opacity(0), Color(paint.fade)], startPoint: UnitPoint(x: 0.5, y: 0.37), endPoint: .bottom) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func mapButton(_ area: CGRect) -> some View {
        Button(action: onMap) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: area.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(StoryClearPress(shape: Rectangle()))
        .accessibilityLabel(Text(StoryStopCopy.map.text(lang) + "，" + stop.name))
    }

    private func words(_ face: StoryStopFace, layout: StoryStopLayout, stacked: Bool) -> some View {
        let hasObject = detail.object != nil && layout.showsObjectBeside
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                if face.kind == .arrived { Image(systemName: face.symbol).accessibilityHidden(true) }
                Text(kicker(face)).tracking(0.96 * scale)
            }
            .font(StorySkin.ui(12 * scale, .semibold))
            .foregroundStyle(face.kind == .arrived ? title : quiet)
            .frame(minHeight: 16.8 * scale)
            Text(stop.name)
                .font(StorySkin.ui(19 * scale, .bold))
                .foregroundStyle(face.kind == .locked ? quiet : title)
                .frame(minHeight: 25.6 * scale)
                .padding(.top, 6)
            if let address = detail.address, !address.isEmpty {
                Text(address).font(StorySkin.ui(12.5 * scale)).foregroundStyle(quiet).frame(minHeight: 18.8 * scale).padding(.top, 4)
            }
            if face.kind == .failed { note(face).padding(.top, 10) }
            Group {
                if stacked {
                    VStack(alignment: .leading, spacing: 4) { step(face); wayLabel.hidden() }
                } else {
                    HStack(spacing: 12) { step(face); Spacer(minLength: 0); wayLabel.hidden() }
                }
            }
            .padding(.top, 8) // 按钮看得见的高 36，点按区 44：上下各让 4
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, layout.bodyPadding)
        .padding(.leading, StoryStopLayout.inset)
        .padding(.trailing, hasObject ? StoryStopLayout.textClear : StoryStopLayout.inset)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, minHeight: StoryStopLayout.minimumHit, alignment: .leading)
        .overlay(alignment: .trailing) {
            if hasObject, let object = detail.object {
                object.resizable().scaledToFit().frame(width: StoryStopLayout.objectSize, height: StoryStopLayout.objectSize)
                    .padding(.trailing, StoryStopLayout.objectInset).accessibilityHidden(true)
            }
        }
    }

    /// 「怎么走」在「到了」旁边，有自己的一块；底下留了同样大的空，不会压到字。
    private var way: some View {
        Button(action: onMap) { wayLabel }
            .buttonStyle(.storyPress)
            .padding(.leading, StoryStopLayout.inset)
            .padding(.trailing, detail.object != nil && StoryStopLayout(width: width, scale: scale, hasMap: map != nil).showsObjectBeside ? StoryStopLayout.textClear : StoryStopLayout.inset)
            .padding(.bottom, 14)
    }

    private var wayLabel: some View {
        Text(StoryStopCopy.way.text(lang))
            .font(StorySkin.ui(13.5 * scale, .semibold))
            .underline()
            .foregroundStyle(Color(skin.base.mute))
            .padding(.horizontal, 6)
            .frame(minWidth: StoryStopLayout.minimumHit, minHeight: StoryStopLayout.minimumHit)
    }

    // MARK: 当前该做的事

    @ViewBuilder private func step(_ face: StoryStopFace) -> some View {
        if let action = action(face) {
            Text(action)
                .font(StorySkin.ui(13.5 * scale, .bold))
                .foregroundStyle(tooFar(face) ? skin.ink : skin.ground)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(minHeight: 36)
                .background(tooFar(face) ? Color(StoryStopPaint.far) : skin.ink, in: pill)
                .storyCue(active: face.demonstrates(cued: cued) && !asking, kind: .tap)
                .frame(minHeight: StoryStopLayout.minimumHit)
        } else {
            note(face).frame(minHeight: StoryStopLayout.minimumHit)
        }
    }

    private func note(_ face: StoryStopFace) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if face.kind == .checking && !reduceMotion {
                ProgressView().controlSize(.small).tint(skin.ink)
            } else {
                Image(systemName: face.symbol).accessibilityHidden(true)
            }
            Text(status(face))
        }
        .font(StorySkin.ui(13.5 * scale, face.weight == .quiet ? .medium : .semibold))
        .foregroundStyle(face.weight == .quiet ? quiet : title)
    }

    private func open(_ face: StoryStopFace) {
        guard face.canOpen, gate.pass(at: ProcessInfo.processInfo.systemUptime) else { return }
        if tooFar(face) { asking = true } else { onOpen() }
    }

    private func tooFar(_ face: StoryStopFace) -> Bool { face.kind == .open && detail.isFar && !assured && shownDistance != nil }
    private var shownDistance: String? { distance.flatMap { $0.isEmpty ? nil : $0 } }

    // MARK: 字

    private func action(_ face: StoryStopFace) -> String? {
        switch face.kind {
        case .open:
            if tooFar(face), let shownDistance { return StoryStopCopy.left(shownDistance).text(lang) }
            return StoryStopCopy.here.text(lang)
        case .arrived: return StoryStopCopy.start.text(lang)
        case .failed: return StoryStopCopy.retry.text(lang)
        case .locked, .checking, .waiting: return nil
        }
    }

    private func status(_ face: StoryStopFace) -> String {
        switch face.kind {
        case .locked: return face.reason ?? StoryStopCopy.locked.text(lang)
        case .open: return StoryStopCopy.next.text(lang)
        case .arrived: return StoryStopCopy.arrived.text(lang)
        case .checking: return StoryStopCopy.checking.text(lang)
        case .waiting: return StoryStopCopy.waiting.text(lang)
        case .failed: return face.reason ?? StoryStopCopy.failed.text(lang)
        }
    }

    private func kicker(_ face: StoryStopFace) -> String {
        var parts: [String] = []
        switch face.kind {
        case .locked: parts.append(StoryStopCopy.locked.text(lang))
        case .arrived: parts.append(StoryStopCopy.arrived.text(lang))
        default: parts.append(StoryStopCopy.next.text(lang))
        }
        if let n = detail.number { parts.append(StoryStopCopy.number(n).text(lang)) }
        if face.kind == .open {
            if let walk = detail.walk, !walk.isEmpty { parts.append(walk) }
        }
        return parts.joined(separator: " · ")
    }

    private func spoken(_ face: StoryStopFace) -> String {
        var parts = [kicker(face), stop.name]
        if let address = detail.address, !address.isEmpty { parts.append(address) }
        // 走近了卡上不再写距离，旁白照念。
        if face.kind == .open, !tooFar(face), let shownDistance { parts.append(shownDistance) }
        if face.kind != .open && face.kind != .arrived { parts.append(status(face)) }
        if let action = action(face) { parts.append(action) }
        return parts.joined(separator: lang == .en ? ", " : "，")
    }

    // MARK: 主题

    private var look: StoryStopSurface { .of(skin.look) }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: look.radius, style: .continuous) }
    private var pill: RoundedRectangle { RoundedRectangle(cornerRadius: 18, style: .continuous) }

    private var paint: StoryStopPaint { StoryStopPaint(skin.base) }
    private var title: Color { Color(paint.title) }
    private var quiet: Color { Color(paint.quiet) }

    private var surface: some View {
        ZStack {
            if reduceTransparency { skin.ground }
            Color(paint.fill)
            if let wash = paint.wash { Color(wash) }
        }
    }

    /// 平时只有浅色纸本有一圈细边。减弱动态时没有示范动作，当前要去的一站靠一圈亮边认出来。
    @ViewBuilder private func edge(_ face: StoryStopFace) -> some View {
        if reduceMotion, face.demonstrates(cued: cued) {
            shape.strokeBorder(title.opacity(0.55), lineWidth: 1.5)
        } else if let line = paint.hairline {
            shape.strokeBorder(Color(line), lineWidth: 0.5)
        }
    }
}

/// 卡片进场：从下面翻上来一点。减弱动态时只淡入。
private struct StoryStopEntrance: ViewModifier {
    let landed: Bool, reduced: Bool
    func body(content: Content) -> some View {
        let there = landed || reduced, c = StoryStopEntry.curve
        content
            .opacity(landed ? 1 : 0)
            .animation(.timingCurve(0.25, 0.1, 0.25, 1, duration: reduced ? 0.2 : StoryStopEntry.fade), value: landed)
            .scaleEffect(there ? 1 : StoryStopEntry.scale)
            .rotation3DEffect(.degrees(there ? 0 : StoryStopEntry.angle), axis: (x: 1, y: 0, z: 0), perspective: 0.4)
            .offset(y: there ? 0 : StoryStopEntry.rise)
            .animation(reduced ? nil : .timingCurve(c.0, c.1, c.2, c.3, duration: StoryStopEntry.duration), value: landed)
    }
}
