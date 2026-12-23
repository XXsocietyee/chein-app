import CheinDesign
import SRStory
import SwiftUI

public extension View {
    /// 走完一站，那一枚从屏幕中间落下，再缩进背包。盖在故事页上，每读回一份就和上一份比。
    /// `bag`：背包按钮（App 里是右上角的菜单）的中心，用这个视图自己的坐标；不给就飞向顶栏的菜单按钮。
    /// `onLanded`：落进去了。主机拿它让背包按钮弹一下，见 `storyBagBump`。
    func storyStampFlights(_ read: StoryToolsRead?, paused: Bool = false, bag: CGPoint? = nil, onLanded: @escaping () -> Void = {}) -> some View {
        modifier(StoryStampFlights(read: read, paused: paused, bag: bag, onLanded: onLanded))
    }

    /// 挂在背包按钮上：`landed` 每加一，就从 1.25 倍弹回来。减弱动态时不动。
    func storyBagBump(_ landed: Int) -> some View { modifier(StoryBagBump(landed: landed)) }
}

private struct StoryBagBump: ViewModifier {
    let landed: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 1.0, trigger: landed) { view, scale in view.scaleEffect(scale) } keyframes: { _ in
            MoveKeyframe(reduceMotion ? 1.0 : 1.25)
            SpringKeyframe(1.0, duration: 1.2, spring: Spring(mass: 1, stiffness: 260, damping: 9))
        }
    }
}

private struct StoryBagLandedKey: EnvironmentKey { static let defaultValue = 0 }
extension EnvironmentValues {
    /// 飞进背包几件了。菜单按钮看它弹一下。
    var storyBagLanded: Int {
        get { self[StoryBagLandedKey.self] }
        set { self[StoryBagLandedKey.self] = newValue }
    }
}

/// 背包收在菜单里，所以飞向菜单按钮。
struct StoryBagSpotKey: PreferenceKey {
    static let defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = value ?? nextValue() }
}

private struct StoryStampFlights: ViewModifier {
    let read: StoryToolsRead?, paused: Bool, bag: CGPoint?, onLanded: () -> Void
    @State private var gains = StoryStampGains()
    @State private var landed = 0
    /// 菜单按钮在屏幕上的框，它自己报上来的。
    @State private var spot: CGRect?
    func body(content: Content) -> some View {
        content
            .environment(\.storyBagLanded, landed)
            .onPreferenceChange(StoryBagSpotKey.self) { spot = $0 }
            .overlay {
                if !paused, let stamp = gains.showing {
                    GeometryReader { geo in
                        let corner = geo.frame(in: .global).origin
                        let to = bag ?? spot.map { CGPoint(x: $0.midX - corner.x, y: $0.midY - corner.y) } ?? CGPoint(x: geo.size.width - 38, y: 26)
                        StoryStampFlightView(stamp: stamp, topic: read?.topic ?? "", dx: to.x - geo.size.width / 2, dy: to.y - geo.size.height / 2) { gains.next(); landed += 1; onLanded() }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .id(stamp.id)
                    .allowsHitTesting(false)
                }
            }
            .onChange(of: read, initial: true) { if let read { gains.take(read) } }
    }
}

private struct StoryStampFlightView: View {
    let stamp: StoryStamp, topic: String, dx: Double, dy: Double, onDone: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var began: Date?

    var body: some View {
        TimelineView(.animation(paused: began == nil || reduceMotion)) { clock in
            let t = began.map { clock.date.timeIntervalSince($0) }
            let pose = self.pose(t)
            StoryStampView(stamp: stamp, isBig: true, marked: reduceMotion ? 99 : max(0, (t ?? 0) - StoryStampFlight.mark), topic: topic)
                .scaleEffect(pose.scale)
                .rotationEffect(.degrees(pose.turn))
                .offset(x: pose.x, y: pose.y)
                .opacity(pose.opacity)
        }
        .accessibilityHidden(true)
        .task {
            guard (try? await Task.sleep(for: .seconds(StoryStampFlight.wait))) != nil else { return }
            AccessibilityNotification.Announcement(StoryToolsCopy.stamps(skin.look).text(lang) + "，" + stamp.name).post()
            began = .now
            guard (try? await Task.sleep(for: .seconds(reduceMotion ? StoryStampFlight.still : StoryStampFlight.end))) != nil else { return }
            onDone()
        }
    }

    private func pose(_ t: Double?) -> StoryStampFlight.Pose {
        guard let t else { return StoryStampFlight.Pose(opacity: 0) }
        return reduceMotion ? StoryStampFlight.Pose() : StoryStampFlight.pose(at: t, dx: dx, dy: dy)
    }
}

#if DEBUG
#Preview("走完一站，飞进背包") {
    ZStack {
        if let stamp = StoryStamp.all(StoryToolsSample.read()).first { StoryStampFlightView(stamp: stamp, topic: "最后一件失物", dx: 157, dy: -396) {} }
    }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(StorySkin.preview.ground).environment(\.storySkin, .preview)
}
#endif
