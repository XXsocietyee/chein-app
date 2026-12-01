import SwiftUI

/// MP `cy-play-stage` 限时条: 「限时」 + a draining bar + 「Ns」, counted down to the server `deadlineAt`
/// (`limitLeft = ceil((deadlineAt − now) / 1000)`, the same phone-clock reading the MP uses). At zero it reads
/// 时间到; the server still judges the timeout — the bar never submits or fails the round itself.
@MainActor struct NativeGameLimitBar: View {
    /// Server deadline in epoch milliseconds.
    let deadlineAt: Int64
    /// Seconds left when the bar first appeared: the full bar (MP `limitSeconds` at mount).
    @State private var total: Int?
    /// G8-kits: MP `.st__limit-fill` is the skin ink on the soft track — no colour change near the end.
    @Environment(\.nativeGameSkin) private var skin

    private func left(at date: Date) -> Int {
        let millis = Double(deadlineAt) - date.timeIntervalSince1970 * 1000
        return max(0, Int((millis / 1000).rounded(.up)))
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = left(at: context.date)
            let full = max(1, total ?? remaining)
            HStack(spacing: CYSpacing.sm) {
                Text("playkit.limit.label").font(.footnote.weight(.semibold))
                ProgressView(value: Double(min(remaining, full)), total: Double(full))
                    .tint(skin?.ink.swiftUIColor ?? CYColor.brand)
                if remaining > 0 {
                    Text(verbatim: "\(remaining)s").font(.footnote).monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                } else {
                    Text("playVerdict.timeUp").font(.footnote.weight(.semibold)).foregroundStyle(CYColor.dangerText)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("playkit.limit.label"))
            .accessibilityValue(remaining > 0 ? Text("playkit.limit.secondsLeft \(remaining)") : Text("playVerdict.timeUp"))
        }
        .onAppear { if total == nil { total = left(at: Date()) } }
        .accessibilityIdentifier("playkit.limit")
    }
}

/// MP `cy-play-countin`: a timed kit opens with 3 → 2 → 1 (620 ms each, 260 ms fade) before play; Reduce Motion
/// skips it. Shown once per appearance; VoiceOver hears 「N 秒后开始」.
@MainActor struct NativeGameCountInOverlay: View {
    let active: Bool
    @State private var value: Int?
    @State private var played = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let value {
                Color.clear.cyGlass(in: Rectangle()).ignoresSafeArea()
                Text(verbatim: "\(value)")
                    .cyText(.dataXL)
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .accessibilityLabel(Text("playkit.countIn \(value)"))
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .allowsHitTesting(value != nil)
        .accessibilityIdentifier("playkit.countIn.overlay")
        .task(id: active) {
            guard active, !played, !reduceMotion else { return }
            played = true
            for step in [3, 2, 1] {
                value = step
                try? await Task.sleep(for: .milliseconds(620))
            }
            withAnimation(.easeOut(duration: 0.26)) { value = nil }
        }
    }
}
