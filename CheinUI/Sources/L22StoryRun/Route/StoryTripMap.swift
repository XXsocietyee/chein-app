#if canImport(UIKit)
import SRSkins
import SRStory
import SwiftUI

/// 复用路线图草稿的布局和四套笔触。只标这趟走过的站，不画玩家当前的位置。
struct StoryTripMap: View {
    let trip: StoryTrip
    @Environment(\.storySkin) private var skin
    @Environment(\.dynamicTypeSize) private var type

    private var stops: [SRRouteStop] {
        trip.stamps.map { stamp in
            let point = trip.positions[stamp.id]
            return SRRouteStop(id: stamp.id, name: stamp.name, latitude: point?.latitude,
                               longitude: point?.longitude, isDone: true, hasRoll: false)
        }
    }

    var body: some View {
        let ink = SRRouteInk(look: skin.look, isEnd: true, accent: skin.base.accent)
        GeometryReader { box in
            let plan = SRRouteMap(stops: stops, width: box.size.width, height: box.size.height, top: 24)
            Canvas { context, _ in
                ink.line(context, plan.path, unit: 3.9, near: 0)
                for (index, stop) in plan.order.enumerated() {
                    if let point = plan.spots[stop] { ink.stop(context, at: point, lit: 1, index: index, near: 0) }
                }
                for name in plan.names + plan.listed {
                    var c = context
                    c.addFilter(.shadow(color: ink.halo, radius: 2))
                    let x = (name.box.left + name.box.right) / 2, y = (name.box.top + name.box.bottom) / 2
                    for (i, line) in name.lines.enumerated() {
                        let offset = (Double(i) - Double(name.lines.count - 1) / 2) * name.size * SRRouteMap.lineHeight
                        c.draw(Text(verbatim: line).font(.system(size: name.size, weight: .bold)).foregroundStyle(ink.text),
                               at: CGPoint(x: x, y: y + offset))
                    }
                }
            }
            .accessibilityHidden(true)
        }
        .frame(height: max(460, CGFloat(stops.count) * 36))
        .background(ink.ground, in: RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: trip.stamps.map(\.name).joined(separator: "，")))
        if type.isAccessibilitySize {
            ForEach(trip.stamps) { stamp in Text(verbatim: stamp.name).accessibilityHidden(true) }
        }
    }
}
#endif
