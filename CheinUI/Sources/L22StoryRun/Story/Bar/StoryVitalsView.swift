import CheinDesign
import SwiftUI

extension Color {
    static func storyBar(_ hex: Int) -> Color {
        Color(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1)
    }
}

/// 右上角的生命、体力、幸运。变的那一个自己动一下，下面冒出变了多少；只剩一颗心时心一直跳、外框一直是红的。
struct StoryVitalsView: View {
    let vitals: StoryVitals
    let layout: StoryBarLayout
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var flash = StoryVitalsFlash()

    private var last: Bool { StoryVitalsTint.lastHeart(vitals) }

    var body: some View {
        HStack(spacing: layout.spacing) {
            ForEach(StoryVital.allCases, id: \.self) { item($0) }
        }
        .padding(.horizontal, layout.padding)
        .fixedSize()
        .frame(minWidth: StoryBarLayout.hit, minHeight: StoryBarLayout.hit)
        .modifier(StoryBarGlass(shape: Capsule(), edge: last ? .storyBar(StoryVitalsTint.life) : nil))
        .onChange(of: vitals) { old, new in changed(StoryVitalChange.between(old, new)) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(StoryVitalsSpeech.whole(vitals, english: lang == .en)))
        #if os(iOS)
        .accessibilityShowsLargeContentViewer { Text(StoryVitalsSpeech.whole(vitals, english: lang == .en)) }
        #endif
        .accessibilityIdentifier("story.bar.vitals")
    }

    private func changed(_ changes: [StoryVitalChange]) {
        guard !changes.isEmpty else { return }
        withAnimation(still ? nil : CheinMotion.pop) { flash.take(changes) }
        AccessibilityNotification.Announcement(StoryVitalsSpeech.changes(changes, english: lang == .en)).post()
    }

    private func item(_ vital: StoryVital) -> some View {
        let shown = flash[vital]
        // 减弱动态：变的那个加粗，另外两个暗下去。
        let quiet = still && !flash.isEmpty && shown == nil
        return HStack(spacing: layout.glyphSpacing) {
            glyph(vital)
            number(vital, heavy: shown != nil)
        }
        .padding(.bottom, 4)
        .overlay(alignment: .bottom) { gauge(vital) }
        .fixedSize()
        .animation(still ? nil : CheinMotion.pop, value: vitals)
        .modifier(StoryVitalBump(serial: shown?.serial ?? 0, up: (shown?.change.delta ?? 0) > 0, still: still))
        .opacity(quiet ? 0.4 : 1)
        .overlay(alignment: .bottom) {
            if let shown { chip(shown.change).offset(y: chipDrop) }
        }
        .task(id: shown?.serial) {
            guard let serial = shown?.serial else { return }
            try? await Task.sleep(for: .seconds(StoryVitalsFlash.hold(still: still)))
            guard !Task.isCancelled else { return }
            withAnimation(still ? nil : .easeOut(duration: 0.3)) { flash.expire(vital, serial: serial) }
        }
    }

    /// 数字下面一道细线：还剩几成。
    private func gauge(_ vital: StoryVital) -> some View {
        Capsule()
            .fill(skin.ink.opacity(0.2))
            .overlay(alignment: .leading) {
                GeometryReader { box in
                    Capsule().fill(tint(vital) ?? .clear)
                        .frame(width: box.size.width * StoryVitalsTint.share(vital, vitals))
                }
            }
            .frame(height: 2)
    }

    /// 落在顶栏下沿外面，不盖住数字，也不往灵动岛那边去。
    private var chipDrop: CGFloat { layout.fontSize + 22 }

    private func number(_ vital: StoryVital, heavy: Bool) -> some View {
        let value = vital.value(in: vitals), low = StoryVitalsTint.low(vital, vitals)
        return Text("\(value)")
            .font(.system(size: layout.fontSize, weight: heavy || low ? .heavy : .semibold, design: .rounded).monospacedDigit())
            .foregroundStyle(low ? Color.storyBar(StoryVitalsTint.life) : skin.ink)
            .contentTransition(still ? .identity : .numericText(value: Double(value)))
    }

    /// nil：没有了，画空心。
    private func tint(_ vital: StoryVital) -> Color? {
        guard vital.value(in: vitals) > 0 else { return nil }
        switch vital {
        case .hp: return .storyBar(StoryVitalsTint.life)
        case .stamina: return .storyBar(StoryVitalsTint.stamina)
        case .luck: return StoryVitalsTint.luck(vitals.luck, look: skin.look).map { .storyBar($0) }
        }
    }

    @ViewBuilder private func glyph(_ vital: StoryVital) -> some View {
        let shape = StoryVitalGlyph(vital: vital), color = tint(vital)
        let gold = vital == .luck && StoryVitalsTint.isGold(vitals.luck)
        let mark = shape.fill(color ?? .clear)
            // 浅色主题里黄和金看不清，描一道墨边；空心时只剩这一道。
            .overlay(shape.stroke(color == nil ? skin.inkSoft : skin.ink.opacity(skin.isLight ? 0.55 : 0), lineWidth: color == nil ? 1.4 : 1))
            .shadow(color: gold ? .storyBar(StoryVitalsTint.gold(skin.look)).opacity(0.8) : .clear, radius: gold ? 4 : 0)
            .frame(width: layout.glyphSize, height: layout.glyphSize)
        if vital == .hp, last, !still {
            mark.keyframeAnimator(initialValue: 1.0, repeating: true) { view, size in
                view.scaleEffect(size)
            } keyframes: { _ in
                CubicKeyframe(StoryVitalsTint.heartbeat[0].scale, duration: StoryVitalsTint.heartbeat[0].seconds)
                CubicKeyframe(StoryVitalsTint.heartbeat[1].scale, duration: StoryVitalsTint.heartbeat[1].seconds)
                CubicKeyframe(StoryVitalsTint.heartbeat[2].scale, duration: StoryVitalsTint.heartbeat[2].seconds)
                CubicKeyframe(StoryVitalsTint.heartbeat[3].scale, duration: StoryVitalsTint.heartbeat[3].seconds)
                LinearKeyframe(StoryVitalsTint.heartbeat[4].scale, duration: StoryVitalsTint.heartbeat[4].seconds)
            }
        } else {
            mark
        }
    }

    /// 「−1」从数字里掉下去，「+1」从下面升上来。
    private func chip(_ change: StoryVitalChange) -> some View {
        let up = change.delta > 0
        return HStack(spacing: 2) {
            StoryVitalGlyph(vital: change.vital).fill(Color.black).frame(width: layout.glyphSize * 0.7, height: layout.glyphSize * 0.7)
            Text(change.label).font(.system(size: layout.fontSize * 0.9, weight: .heavy, design: .rounded).monospacedDigit()).foregroundStyle(Color.black)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Color.storyBar(up ? StoryVitalsTint.up : StoryVitalsTint.down), in: Capsule())
        .fixedSize()
        .transition(still ? .identity : .asymmetric(
            insertion: .offset(y: up ? 16 : -16).combined(with: .opacity),
            removal: .offset(y: up ? -14 : 18).combined(with: .opacity)))
        .allowsHitTesting(false)
    }
}

/// 网页的弹一下：多了先胀到 1.18，少了先缩到 0.86，再弹回来。
private struct StoryVitalBump: ViewModifier {
    let serial: Int, up: Bool, still: Bool

    func body(content: Content) -> some View {
        if still {
            content
        } else {
            content.keyframeAnimator(initialValue: 1.0, trigger: serial) { view, size in
                view.scaleEffect(size)
            } keyframes: { _ in
                // 收起时序号回到 0，也会触发一次：那一次不动。
                CubicKeyframe(serial == 0 ? 1.0 : (up ? 1.18 : 0.86), duration: 0.1)
                SpringKeyframe(1.0, duration: 0.5, spring: .bouncy)
            }
        }
    }
}

/// 心、闪电、星，照网页 STAT_IC 的 24×24 路径。
struct StoryVitalGlyph: Shape {
    let vital: StoryVital

    func path(in rect: CGRect) -> Path {
        var path = Path()
        switch vital {
        case .hp:
            path.move(to: CGPoint(x: 12, y: 20.5))
            path.addCurve(to: CGPoint(x: 4.5, y: 10.3), control1: CGPoint(x: 12, y: 20.5), control2: CGPoint(x: 4.5, y: 15.9))
            path.addArc(center: CGPoint(x: 8.797, y: 10.469), radius: 4.3, startAngle: .degrees(182.25), endAngle: .degrees(318.15), clockwise: false)
            path.addArc(center: CGPoint(x: 15.203, y: 10.469), radius: 4.3, startAngle: .degrees(221.85), endAngle: .degrees(357.75), clockwise: false)
            path.addCurve(to: CGPoint(x: 12, y: 20.5), control1: CGPoint(x: 19.5, y: 15.9), control2: CGPoint(x: 12, y: 20.5))
        case .stamina:
            path.addLines([(13.5, 2.5), (5, 13.5), (10.5, 13.5), (9.5, 21.5), (19, 10), (13, 10)].map { CGPoint(x: $0.0, y: $0.1) })
        case .luck:
            path.addLines([(12, 3), (14.4, 8.6), (20.5, 9.2), (15.9, 13.2), (17.3, 19.2), (12, 16), (6.7, 19.2), (8.1, 13.2), (3.5, 9.2), (9.6, 8.6)].map { CGPoint(x: $0.0, y: $0.1) })
        }
        path.closeSubpath()
        let size = min(rect.width, rect.height) / 24
        return path.applying(CGAffineTransform(translationX: rect.midX - 12 * size, y: rect.midY - 12 * size).scaledBy(x: size, y: size))
    }
}
