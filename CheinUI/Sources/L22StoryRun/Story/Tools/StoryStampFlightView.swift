import CheinDesign
import SRStory
import SwiftUI

public extension View {
    /// 走完一站，那一枚从屏幕中间落下，再缩进背包。盖在故事页上，每读回一份就和上一份比。
    /// `bag`：背包按钮（App 里是右上角的菜单）的中心，用这个视图自己的坐标；不给就飞向右上角顶栏那一排。
    func storyStampFlights(_ read: StoryToolsRead?, paused: Bool = false, bag: CGPoint? = nil) -> some View {
        modifier(StoryStampFlights(read: read, paused: paused, bag: bag))
    }
}

private struct StoryStampFlights: ViewModifier {
    let read: StoryToolsRead?, paused: Bool, bag: CGPoint?
    @State private var gains = StoryStampGains()
    func body(content: Content) -> some View {
        content
            .overlay {
                if !paused, let stamp = gains.showing {
                    GeometryReader { geo in
                        let to = bag ?? CGPoint(x: geo.size.width - 38, y: 26)
                        StoryStampFlightView(stamp: stamp, dx: to.x - geo.size.width / 2, dy: to.y - geo.size.height / 2) { gains.next() }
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
    let stamp: StoryStamp, dx: Double, dy: Double, onDone: () -> Void
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var began: Date?

    var body: some View {
        TimelineView(.animation(paused: began == nil || reduceMotion)) { clock in
            let t = began.map { clock.date.timeIntervalSince($0) }
            let pose = self.pose(t)
            StoryStampView(stamp: stamp)
                .scaleEffect(1.8 * pose.scale)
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
        if let stamp = StoryStamp.all(StoryToolsSample.read()).first { StoryStampFlightView(stamp: stamp, dx: 157, dy: -396) {} }
    }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(StorySkin.preview.ground).environment(\.storySkin, .preview)
}
#endif
