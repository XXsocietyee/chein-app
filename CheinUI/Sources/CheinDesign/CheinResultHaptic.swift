import SwiftUI

// Kits lane (12-17) — Apple-feel finding 1: notification haptics only for the outcome of a multi-step process.
// HIG "Playing haptics": `.success` / `.warning` / `.error` belong to the result (saved, paid, joined, failed),
// never to the tap that started it. The tap itself gets `.selection` or a `.light` impact (CheinPressStyle).

/// The outcome a result haptic reports.
public enum CheinResultHaptic: String, Sendable, CaseIterable, Equatable {
    case success
    case warning
    case error

    /// The matching CheinHaptic (system notification feedback).
    public var haptic: CheinHaptic {
        switch self {
        case .success: return .success
        case .warning: return .warning
        case .error: return .error
        }
    }
}

extension View {
    /// Fires `.success` / `.warning` / `.error` when `result` changes to a non-nil outcome — never on the tap.
    /// Keep the value `nil` while idle / loading, then set it when the async work returns:
    /// `phase = nil; Task { phase = await save() ? .success : .error }` + `.cheinResultHaptic(result: phase)`.
    /// Repeating the same outcome needs a change in between (set `nil` when the next attempt starts).
    public func cheinResultHaptic(result: CheinResultHaptic?) -> some View {
        modifier(CheinResultHapticModifier<CheinResultHaptic?>(value: result, outcome: { $0 }))
    }

    /// Generic form for a lane's own load / submit state: `outcome` maps the value to a haptic (or `nil` for none,
    /// e.g. idle / loading). Fires only when `result` changes and the new value maps to an outcome.
    /// Example: `.cheinResultHaptic(result: submitState) { $0 == .sent ? .success : ($0 == .failed ? .error : nil) }`
    public func cheinResultHaptic<Value: Equatable>(
        result: Value,
        _ outcome: @escaping (Value) -> CheinResultHaptic?
    ) -> some View {
        modifier(CheinResultHapticModifier<Value>(value: result, outcome: outcome))
    }
}

private struct CheinResultHapticModifier<Value: Equatable>: ViewModifier {
    let value: Value
    let outcome: (Value) -> CheinResultHaptic?

    @State private var fired: Int = 0
    @State private var kind: CheinResultHaptic = .success

    func body(content: Content) -> some View {
        content
            .onChange(of: value) { _, newValue in
                if let next = outcome(newValue) {
                    kind = next
                    fired += 1
                }
            }
            .cheinHaptic(kind.haptic, trigger: fired)
    }
}

private struct CheinResultHapticDemo: View {
    @State private var phase: CheinResultHaptic? = nil
    @State private var isWorking: Bool = false
    let outcome: CheinResultHaptic

    var body: some View {
        VStack(spacing: 14) {
            Text(isWorking ? "Saving…" : (phase.map { $0.rawValue.capitalized } ?? "Idle"))
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            CheinButton("Save (\(outcome.rawValue) after 0.8 s)", haptic: .light) {
                phase = nil
                isWorking = true
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(800))
                    isWorking = false
                    phase = outcome
                }
            }
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity)
        .background(CheinColor.ground)
        .cheinResultHaptic(result: phase)
    }
}

#Preview("Result haptic · success") {
    CheinResultHapticDemo(outcome: .success)
}

#Preview("Result haptic · warning") {
    CheinResultHapticDemo(outcome: .warning)
}

#Preview("Result haptic · error") {
    CheinResultHapticDemo(outcome: .error)
}
