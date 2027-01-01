import SwiftUI

/// 等服务器回话。满 400 毫秒才出来：多半没到就回了，不闪一下。占的是回应那一行的位置，题不动。
struct QZWaitDots: View {
    let ink: Color, isStill: Bool
    @State private var isShown = false
    static let after = 400

    var body: some View {
        TimelineView(.animation(paused: isStill || !isShown)) { at in
            let t = at.date.timeIntervalSinceReferenceDate
            HStack(spacing: 7) {
                ForEach(0..<3, id: \.self) { i in
                    let wave = isStill ? 0.5 : 0.5 + 0.5 * sin((t / 1.1 - Double(i) * 0.16) * 2 * .pi)
                    Circle().fill(ink).frame(width: 5, height: 5).opacity(0.3 + 0.6 * wave)
                }
            }
        }
        .opacity(isShown ? 1 : 0)
        .task {
            try? await Task.sleep(for: .milliseconds(Self.after))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { isShown = true }
        }
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel("正在等")
        .accessibilityHidden(!isShown)
    }
}
