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
                .modifier(StoryStopEntrance(landed: landed, reduced: reduceMotion))
                .onAppear {
                    guard !landed else { return }
                    withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.6, dampingFraction: 0.78)) { landed = true }
                }
                .alert(StoryStopCopy.notYet.text(lang), isPresented: $asking) {
                    Button(StoryStopCopy.keepWalking.text(lang), role: .cancel) {}
                    Button(StoryStopCopy.alreadyHere.text(lang)) { assured = true; onOpen() }
                } message: {
                    Text(stop.name)
                }
        }
    }

    // MARK: 版式

    private func card(_ face: StoryStopFace) -> some View {
        let layout = StoryStopLayout(width: width, scale: scale, hasMap: map != nil)
        let stacked = layout.stacks(action: action(face) ?? status(face), aside: StoryStopCopy.way.text(lang))
        return ZStack(alignment: .top) {
            if let map { strip(map) }
            VStack(spacing: 0) {
                if let area = layout.mapArea { mapButton(area) }
                Button { open(face) } label: { words(face, layout: layout, stacked: stacked) }
                    .buttonStyle(.cheinCard)
                    .disabled(!face.canOpen)
                    .accessibilityLabel(Text(spoken(face)))
                    .overlay(alignment: stacked ? .bottomLeading : .bottomTrailing) { way }
            }
        }
        .background { surface }
        .clipShape(shape)
        .overlay { edge(face) }
        .shadow(color: .black.opacity(look.shadow > 0 ? 0.3 : 0), radius: look.shadow, y: look.shadow * 0.7)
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
                        .mask(LinearGradient(colors: [.clear, .black], startPoint: UnitPoint(x: 0.5, y: 0.35), endPoint: .bottom))
                }
            }
            .mask(LinearGradient(colors: [.black, .clear], startPoint: UnitPoint(x: 0.5, y: 0.35), endPoint: UnitPoint(x: 0.5, y: 0.95)))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func mapButton(_ area: CGRect) -> some View {
        Button(action: onMap) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: area.height)
                .overlay(alignment: .topTrailing) {
                    Label(StoryStopCopy.map.text(lang), systemImage: "map")
                        .font(.system(.caption, weight: .bold))
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.black.opacity(0.72), in: Capsule())
                        .padding(10)
                }
        }
        .buttonStyle(.cheinRow)
        .accessibilityLabel(Text(StoryStopCopy.map.text(lang) + "，" + stop.name))
    }

    private func words(_ face: StoryStopFace, layout: StoryStopLayout, stacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        if face.kind == .arrived { Image(systemName: face.symbol).accessibilityHidden(true) }
                        Text(kicker(face))
                    }
                    .font(.system(.caption, weight: .semibold))
                    .foregroundStyle(face.kind == .arrived ? skin.ink : skin.inkSoft)
                    Text(stop.name)
                        .font(.system(.title3, weight: .bold))
                        .foregroundStyle(face.kind == .locked ? skin.inkSoft : skin.ink)
                    if let address = detail.address, !address.isEmpty {
                        Text(address).font(.system(.footnote)).foregroundStyle(skin.inkSoft)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let object = detail.object, layout.showsObjectBeside {
                    object.resizable().scaledToFit().frame(width: 64, height: 64).accessibilityHidden(true)
                }
            }
            if face.kind == .failed { note(face).padding(.top, 10) }
            Group {
                if stacked {
                    VStack(alignment: .leading, spacing: 4) { step(face); wayLabel.hidden() }
                } else {
                    HStack(spacing: 12) { step(face); Spacer(minLength: 0); wayLabel.hidden() }
                }
            }
            .padding(.top, 8)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, layout.bodyPadding)
        .padding(.horizontal, StoryStopLayout.inset)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, minHeight: StoryStopLayout.minimumHit, alignment: .leading)
    }

    /// 「怎么走」在「到了」旁边，有自己的一块；底下留了同样大的空，不会压到字。
    private var way: some View {
        Button(action: onMap) { wayLabel }
            .buttonStyle(.cheinRow)
            .padding(.horizontal, StoryStopLayout.inset)
            .padding(.bottom, 14)
    }

    private var wayLabel: some View {
        Text(StoryStopCopy.way.text(lang))
            .font(.system(.subheadline, weight: .semibold))
            .underline()
            .foregroundStyle(skin.inkSoft)
            .frame(minWidth: StoryStopLayout.minimumHit, minHeight: StoryStopLayout.minimumHit)
    }

    // MARK: 当前该做的事

    @ViewBuilder private func step(_ face: StoryStopFace) -> some View {
        if let action = action(face) {
            Text(action)
                .font(.system(.subheadline, weight: .bold))
                .foregroundStyle(tooFar(face) ? skin.ink : skin.ground)
                .padding(.horizontal, 18)
                .padding(.vertical, 9)
                .frame(minHeight: 38)
                .background(tooFar(face) ? skin.ink.opacity(0.18) : skin.ink, in: pill)
                .modifier(StoryStopNudge(active: face.demonstrates(cued: cued) && !asking, reduced: reduceMotion, ink: skin.ink, shape: pill))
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
        .font(.system(.subheadline, weight: face.weight == .quiet ? .regular : .semibold))
        .foregroundStyle(face.weight == .quiet ? skin.inkSoft : skin.ink)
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
            if let shownDistance, !tooFar(face) { parts.append(shownDistance) }
        }
        return parts.joined(separator: " · ")
    }

    private func spoken(_ face: StoryStopFace) -> String {
        var parts = [kicker(face), stop.name]
        if let address = detail.address, !address.isEmpty { parts.append(address) }
        if face.kind != .open && face.kind != .arrived { parts.append(status(face)) }
        if let action = action(face) { parts.append(action) }
        return parts.joined(separator: lang == .en ? ", " : "，")
    }

    // MARK: 主题

    private var look: StoryStopSurface { .of(skin.look) }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: look.radius, style: .continuous) }
    private var pill: RoundedRectangle { RoundedRectangle(cornerRadius: 19, style: .continuous) }

    private var surface: some View {
        ZStack {
            skin.ground.opacity(reduceTransparency ? 1 : look.ground)
            skin.ink.opacity(look.wash)
        }
    }

    /// 当前要去的一站边线更粗更亮：减弱动态时就靠这一条分。
    @ViewBuilder private func edge(_ face: StoryStopFace) -> some View {
        let lit = face.demonstrates(cued: cued)
        switch look.edge {
        case .accent: shape.strokeBorder(skin.accent.opacity(lit ? 0.9 : 0.35), lineWidth: lit ? 1.5 : 1)
        case .hairline: shape.strokeBorder(skin.ink.opacity(lit ? 0.55 : 0.14), lineWidth: lit ? 1.5 : 0.5)
        case .none: shape.strokeBorder(skin.ink.opacity(lit ? 0.5 : 0), lineWidth: lit ? 1.5 : 0)
        }
    }
}

/// 卡片进场：从下面翻上来一点。减弱动态时只淡入。
private struct StoryStopEntrance: ViewModifier {
    let landed: Bool, reduced: Bool
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(landed || reduced ? 0 : 18), axis: (x: 1, y: 0, z: 0), perspective: 0.4)
            .scaleEffect(landed || reduced ? 1 : 0.96)
            .offset(y: landed || reduced ? 0 : 46)
            .opacity(landed ? 1 : 0)
    }
}

/// 按钮自己先动一下，五秒没动再来一次。只在本文件里用；A2-e 的 `storyCue` 到了之后可以换掉。
private struct StoryStopNudge: ViewModifier {
    let active: Bool, reduced: Bool, ink: Color, shape: RoundedRectangle
    @State private var pressed = false
    @State private var ring = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed ? 0.94 : 1)
            .overlay {
                if active && reduced {
                    shape.strokeBorder(ink, lineWidth: 2).padding(-5)
                } else if active {
                    shape.strokeBorder(ink.opacity(ring ? 0 : 0.7), lineWidth: 2)
                        .padding(ring ? -12 : 0)
                        .opacity(pressed || ring ? 1 : 0)
                }
            }
            .task(id: active && !reduced) {
                pressed = false; ring = false
                guard active && !reduced else { return }
                do {
                    try await Task.sleep(for: .seconds(StoryStopNudgeRhythm.lead))
                    while true {
                        withAnimation(.easeOut(duration: 0.18)) { pressed = true }
                        try await Task.sleep(for: .seconds(0.18))
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.6)) { pressed = false }
                        withAnimation(.easeOut(duration: StoryStopNudgeRhythm.beat - 0.18)) { ring = true }
                        try await Task.sleep(for: .seconds(StoryStopNudgeRhythm.beat - 0.18))
                        ring = false
                        try await Task.sleep(for: .seconds(StoryStopNudgeRhythm.idle))
                    }
                } catch { pressed = false; ring = false }
            }
    }
}
