import SRQuestions
import SwiftUI

extension View {
    /// 宠物站定以后身子多做的那一下：跳、压扁、翻面、帮着拽。贴在宠物的图上，气泡不跟着动。
    func qzPetMove(_ visit: QZPetVisit, reduced: Bool) -> some View { modifier(QZPetMoving(visit: visit, reduced: reduced)) }
}

private struct QZPetMoving: ViewModifier {
    let visit: QZPetVisit, reduced: Bool
    @State private var since = Date()
    @State private var isOver = false

    /// 换动作不算换一趟。
    private struct Trip: Equatable { var side: QZPetVisit.Entrance, line: String, move: QZPetVisit.Move }
    private var trip: Trip { Trip(side: visit.entrance, line: visit.line, move: visit.move) }
    private var kind: SRPetFlourish.Kind {
        switch visit.move {
        case .none: .none
        case .hops: .hops
        case .press: .press
        case .spin(let clockwise): .spin(clockwise: clockwise)
        case .tug: .tug
        }
    }
    private var isStill: Bool { reduced || isOver || visit.move == .none }
    private var seconds: Double { visit.moveAt + max(SRPetFlourish.length(kind, first: true), SRPetFlourish.tugAfter + SRPetFlourish.tugFor) + 0.1 }

    func body(content: Content) -> some View {
        TimelineView(.animation(paused: isStill)) { now in
            let t = isStill ? -1 : now.date.timeIntervalSince(since) - visit.moveAt, p = SRPetFlourish.at(t, kind, first: true)
            content
                .scaleEffect(x: p.scaleX * (p.isFlipped ? -1 : 1), y: p.scaleY, anchor: UnitPoint(x: 0.5, y: 0.96))
                .rotationEffect(.degrees(p.degrees))
                .offset(x: p.x, y: -lift(t, p))
        }
        .onChange(of: trip) { _, _ in since = Date(); isOver = false }
        .task(id: trip) {
            guard !reduced, visit.move != .none else { return }
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { isOver = true }
        }
    }

    /// 第一下跳 34，落地再跳 20，站在「继续」右边时 10 和 6；选择的第一下是压扁以后弹起来。
    private func lift(_ t: Double, _ p: SRPetFlourish) -> Double {
        func hop(_ t: Double, _ height: Double) -> Double { t > 0 && t < 0.52 ? sin(t / 0.52 * .pi) * height : 0 }
        return switch visit.move {
        case .hops, .spin: hop(t, visit.asideButton ? 10 : 34) + hop(t - 0.62, visit.asideButton ? 6 : 20)
        case .press: p.y * (visit.asideButton ? 0.3 : 1) + hop(t - 0.62, visit.asideButton ? 6 : 20)
        case .none, .tug: 0
        }
    }
}
