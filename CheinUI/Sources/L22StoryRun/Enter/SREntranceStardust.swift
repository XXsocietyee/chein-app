#if canImport(UIKit)
import SwiftUI

/// 星尘进场：票夹那一页被黑洞吸进去，人跟着掉进去，迎着阿蓬停在掷骰那一屏。
struct SREntranceStardust: SREntranceScene {
    static let length = SREntranceStardustPath.touch
    static func pose(at ms: Double, in size: CGSize) -> SREntrancePose { SREntranceStardustPath.pose(at: ms, in: size) }
    /// 着色器第一次编译会卡：票夹一打开就叫一次。
    static func warm() { Task.detached(priority: .userInitiated) { _ = SREntranceStardustKit.shared } }

    let input: SREntranceInput, ms: Double

    var body: some View {
        Group {
            if let kit = SREntranceStardustKit.shared { SREntranceStardustMetal(kit: kit, input: input, ms: ms) } else { SREntranceStardustPlain(input: input, ms: ms) }
        }
        .frame(width: input.size.width, height: input.size.height)
        .accessibilityHidden(true)
    }
}

/// 没有 Metal 时的画法：同一张时间表，整页拧着缩进洞里，再从灯那儿亮开。
private struct SREntranceStardustPlain: View {
    let input: SREntranceInput, ms: Double

    var body: some View {
        Canvas { context, size in
            guard ms < SREntranceStardustPath.touch else { return }
            let all = CGRect(origin: .zero, size: size), path = SREntranceStardustPath.self, hand = path.hand
            let shot = path.shot(at: ms), drop = path.drop(at: max(hand, ms), in: size), lamp = ms < hand ? path.hole(at: ms, ticket: CGPoint(x: input.ticket.midX, y: input.ticket.midY), in: size) : drop.lamp
            if ms < hand {
                context.fill(Path(all), with: .color(.black))
                var sheet = context
                sheet.translateBy(x: lamp.x, y: lamp.y)
                sheet.rotate(by: .radians(shot.twist))
                sheet.scaleBy(x: 1 - shot.eat, y: 1 - shot.eat)
                sheet.translateBy(x: -lamp.x, y: -lamp.y)
                sheet.opacity = 1 - path.smooth(2450, 2600, ms)
                sheet.draw(Image(decorative: input.page, scale: input.scale), in: all)
            } else {
                let wide = path.mix(drop.tall * 0.9, hypot(Double(size.width), Double(size.height)) * 2.2 * drop.scale, path.smooth(4500, 5100, drop.tempo))
                context.fill(Path(all), with: .radialGradient(Gradient(colors: [.clear, .black]), center: lamp, startRadius: wide * 0.6, endRadius: wide))
            }
            let r = 26 + drop.tall * 0.8, light = Color(red: 1, green: 0.42, blue: 0.08).opacity(ms < hand ? path.smooth(150, 700, ms) : 1 - drop.known)
            context.fill(Path(ellipseIn: CGRect(x: lamp.x - r, y: lamp.y - r, width: r * 2, height: r * 2)), with: .radialGradient(Gradient(colors: [light, .clear]), center: lamp, startRadius: 0, endRadius: r))
        }
    }
}
#endif
