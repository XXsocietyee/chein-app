import SwiftUI

/// MP `cy-play-stage` 限时条: 「限时」 + a draining bar + 「Ns」, counted down to the server `deadlineAt`
/// (`limitLeft = ceil((deadlineAt − now) / 1000)`, the same phone-clock reading the MP uses). At zero it reads
/// 时间到; the server still judges the timeout — the bar never submits or fails the round itself.
@MainActor struct NativeGameLimitBar: View {
    /// Server deadline in epoch milliseconds.
    let deadlineAt: Int64
    /// Seconds left when the bar first appeared: the full bar (MP `limitSeconds` at mount).
    @State private var total: Int?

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
                    .tint(remaining <= 5 ? CYColor.dangerText : Color.accentColor)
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
