import CheinDesign
import SRCore
import SRStory
import SwiftUI

/// 右上角的生命、体力、幸运。变的那一个自己动一下，下面冒出变了多少；只剩一颗心时心一直跳；减弱动态时不跳，外框是红的。
struct StoryVitalsView: View {
    let vitals: RunStats
    let layout: StoryBarLayout
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.accessibilityReduceTransparency) private var solid
    @State private var flash = StoryVitalsFlash()

    private var last: Bool { StoryVitalsTint.lastHeart(vitals) }

    var body: some View {
        HStack(spacing: layout.spacing) {
            ForEach(StatKind.allCases, id: \.self) { item($0) }
        }
        .padding(.horizontal, layout.padding)
        .fixedSize()
        .frame(minHeight: StoryBarLayout.vitalsHeight)
        .background(skin.ground.opacity(solid ? 1 : 0.62), in: Capsule())
        .overlay { if last, still { Capsule().strokeBorder(Color(StoryVitalsTint.life), lineWidth: 1.5) } }
        .frame(minHeight: StoryBarLayout.hit)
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

    private func item(_ vital: StatKind) -> some View {
        let shown = flash[vital]
        // 减弱动态：变的那个加粗，另外两个暗下去。
        let quiet = still && !flash.isEmpty && shown == nil
        return HStack(spacing: layout.glyphSpacing) {
            glyph(vital)
            number(vital, heavy: shown != nil)
        }
        .padding(.leading, StoryBarLayout.cellLead)
        .padding(.trailing, StoryBarLayout.cellTrail)
        .frame(minHeight: StoryBarLayout.cellHeight)
        .background(skin.mute.opacity(0.18), in: Capsule())
        .overlay(alignment: .bottom) { gauge(vital).padding(.horizontal, 8).padding(.bottom, 3) }
        .fixedSize()
        .animation(still ? nil : CheinMotion.pop, value: vitals)
        .modifier(StoryVitalBump(serial: shown?.serial ?? 0, up: (shown?.change.delta ?? 0) > 0, still: still))
        .opacity(quiet ? 0.4 : 1)
        .overlay(alignment: .bottom) {
            if let shown { StoryVitalFloat(change: shown.change, size: layout.fontSize, still: still).id(shown.serial).offset(y: chipDrop) }
        }
        .task(id: shown?.serial) {
            guard let serial = shown?.serial else { return }
            try? await Task.sleep(for: .seconds(StoryVitalsFlash.hold(still: still)))
            guard !Task.isCancelled else { return }
            flash.expire(vital, serial: serial)
        }
    }

    /// 数字下面一道细线：还剩几成。
    private func gauge(_ vital: StatKind) -> some View {
        Capsule()
            .fill(skin.mute.opacity(0.35))
            .overlay(alignment: .leading) {
                GeometryReader { box in
                    Capsule().fill(skin.mute)
                        .frame(width: box.size.width * StoryVitalsTint.share(vital, vitals))
                        .animation(still ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.5), value: vitals)
                }
            }
            .frame(height: 2)
    }

    /// 落在顶栏下沿外面，不盖住数字，也不往灵动岛那边去。
    private var chipDrop: CGFloat { layout.fontSize + 18 }

    private func number(_ vital: StatKind, heavy: Bool) -> some View {
        let value = vitals[vital], low = StoryVitalsTint.low(vital, vitals)
        return Text("\(value)")
            .font(.system(size: layout.fontSize, weight: still && heavy ? .black : .heavy).monospacedDigit())
            .foregroundStyle(low ? Color(StoryVitalsTint.life) : skin.ink)
            .contentTransition(still ? .identity : .numericText(value: Double(value)))
    }

    /// nil：没有了，画空心。
    private func tint(_ vital: StatKind) -> Color? {
        guard vitals[vital] > 0 else { return nil }
        switch vital {
        case .hp: return Color(StoryVitalsTint.life)
        case .sta: return Color(StoryVitalsTint.sta)
        case .luck: return skin.base.glow.luckyFace(vitals.luck).map { Color($0) }
        }
    }

    @ViewBuilder private func glyph(_ vital: StatKind) -> some View {
        let shape = StoryVitalGlyph(vital: vital), color = tint(vital)
        let gold = vital == .luck && StoryVitalsTint.isGold(vitals.luck)
        let mark = shape.fill(color ?? .clear)
            // 浅色主题里黄和金看不清，描一道墨边；空心时只剩这一道。
            .overlay(shape.stroke(color == nil ? skin.inkSoft : skin.ink.opacity(skin.isLight ? 0.55 : 0), lineWidth: color == nil ? 1.4 : 1))
            .shadow(color: gold ? Color(StoryVitalsTint.gold(skin.base)).opacity(0.8) : .clear, radius: gold ? 4 : 0)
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
}

/// 变了多少：绿的「+1」、红的「−1」，往上飘着淡掉。减弱动态时停在那里。
private struct StoryVitalFloat: View {
    let change: StoryVitalChange, size: CGFloat, still: Bool
    @Environment(\.storySkin) private var skin
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: still)) { frame in
            let move = StoryVitalMove.float(still ? 0.2 : frame.date.timeIntervalSince(start) / StoryVitalsFlash.hold(still: false))
            Text(change.label)
                .font(.system(size: size * 0.87, weight: .heavy).monospacedDigit())  // 验收放行 S10：size 是顶栏按系统字号放大过的
                .foregroundStyle(Color(change.delta > 0 ? StoryVitalsTint.up : StoryVitalsTint.down))
                .shadow(color: skin.ground.opacity(0.8), radius: 3)
                .fixedSize()
                .offset(y: size * 0.87 * CGFloat(1.5 - move.rise))
                .opacity(move.opacity)
        }
        .allowsHitTesting(false)
    }
}

/// 网页的弹一下：多了一下子胀到 1.18，少了缩到 0.86，再晃几下回来。
private struct StoryVitalBump: ViewModifier {
    let serial: Int, up: Bool, still: Bool

    func body(content: Content) -> some View {
        if still {
            content
        } else {
            // 收起时序号回到 0，也会触发一次：那一次不动。
            let kick = StoryVitalMove.kick(up: up), from = serial == 0 ? CGSize(width: 1, height: 1) : CGSize(width: kick.x, height: kick.y)
            content.keyframeAnimator(initialValue: CGSize(width: 1, height: 1), trigger: serial) { view, size in
                view.scaleEffect(size)
            } keyframes: { _ in
                MoveKeyframe(from)
                SpringKeyframe(CGSize(width: 1, height: 1), duration: StoryVitalMove.settle,
                               spring: Spring(mass: 1, stiffness: StoryVitalMove.stiffness, damping: StoryVitalMove.damping))
            }
        }
    }
}

/// 心、闪电、星，照网页 STAT_IC 的 24×24 路径。
struct StoryVitalGlyph: Shape {
    let vital: StatKind

    func path(in rect: CGRect) -> Path {
        var path = Path()
        switch vital {
        case .hp:
            path.move(to: CGPoint(x: 12, y: 20.5))
            path.addCurve(to: CGPoint(x: 4.5, y: 10.3), control1: CGPoint(x: 12, y: 20.5), control2: CGPoint(x: 4.5, y: 15.9))
            path.addArc(center: CGPoint(x: 8.797, y: 10.469), radius: 4.3, startAngle: .degrees(182.25), endAngle: .degrees(318.15), clockwise: false)
            path.addArc(center: CGPoint(x: 15.203, y: 10.469), radius: 4.3, startAngle: .degrees(221.85), endAngle: .degrees(357.75), clockwise: false)
            path.addCurve(to: CGPoint(x: 12, y: 20.5), control1: CGPoint(x: 19.5, y: 15.9), control2: CGPoint(x: 12, y: 20.5))
        case .sta:
            path.addLines([(13.5, 2.5), (5, 13.5), (10.5, 13.5), (9.5, 21.5), (19, 10), (13, 10)].map { CGPoint(x: $0.0, y: $0.1) })
        case .luck:
            path.addLines([(12, 3), (14.4, 8.6), (20.5, 9.2), (15.9, 13.2), (17.3, 19.2), (12, 16), (6.7, 19.2), (8.1, 13.2), (3.5, 9.2), (9.6, 8.6)].map { CGPoint(x: $0.0, y: $0.1) })
        }
        path.closeSubpath()
        let size = min(rect.width, rect.height) / 24
        return path.applying(CGAffineTransform(translationX: rect.midX - 12 * size, y: rect.midY - 12 * size).scaledBy(x: size, y: size))
    }
}
