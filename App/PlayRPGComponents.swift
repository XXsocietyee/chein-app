import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// MARK: - Shared Play / RPG components (design-system based)

/// Honest "not available yet" state for play writes that the city-node transport rejects.
/// It never claims success; it explains what stays on the device.
@available(macOS 14.0, *)
@MainActor struct PlayWriteUnavailableBanner: View {
    let surface: PlayWriteSurface

    var body: some View {
        let availability = PlayWriteAvailability.current(for: surface)
        CYCard(variant: .subtle, radius: CYRadius.sm, padding: CYSpacing.md) {
            HStack(alignment: .top, spacing: CYSpacing.md) {
                Image(systemName: "clock.badge.exclamationmark")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYColor.warningText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    Text(availability.title)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYColor.textPrimary)
                    Text(availability.message)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("play.write.unavailable.\(surface.rawValue)")
    }
}

/// Step checklist for a challenge (arrive, photo, answer).
@available(macOS 14.0, *)
@MainActor struct ChallengePOIChecklistView: View {
    let items: [ChallengePOIChecklistItem]
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            ForEach(items) { item in
                HStack(alignment: .top, spacing: CYSpacing.md) {
                    Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                        .cyText(.cardTitle)
                        .foregroundStyle(item.isDone ? CYColor.successText : CYColor.textTertiary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                        Text(item.title)
                            .cyText(.bodyMedium)
                            .foregroundStyle(CYColor.textPrimary)
                        Text(item.detail)
                            .cyText(.meta)
                            .foregroundStyle(CYColor.textTertiary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityValue(Text(verbatim: appLocalized(item.isDone ? "playRPG.checklist.done" : "playRPG.checklist.todo", locale: locale)))
            }
        }
    }
}

// MARK: - Dice roller sheet (practice rolls)

/// Practice D20 roller presented as a sheet with detents. Rolls are local only and never recorded on a character.
@available(macOS 14.0, *)
@MainActor struct DiceRollerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @State private var session = DiceRollerSession(seed: UInt64.random(in: 1...UInt64.max))
    @State private var mode: DiceCheckEngine.RollMode = .normal
    @State private var rolledMode: DiceCheckEngine.RollMode = .normal
    @State private var tier = "medium"
    @State private var skill = 0
    @State private var rolling = false
    @State private var animationStart: Date?
    @State private var rollTick = 0
    @State private var settleTask: Task<Void, Never>?

    private var shownReceipt: DiceJourneyCheckReceiptView? { rolling ? nil : session.receipt }
    private var canvasMode: DiceCheckEngine.RollMode { (session.receipt == nil && !rolling) ? mode : rolledMode }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYSpacing.lg) {
                    dieCard
                    controlsCard
                    if !session.history.isEmpty { historySection }
                    Text("diceRoller.localOnly")
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textTertiary)
                }
                .padding(.horizontal, CYSpacing.pageHorizontal)
                .padding(.vertical, CYSpacing.lg)
            }
            .background(CYColor.bgPage.ignoresSafeArea())
            .navigationTitle(Text("diceRoller.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Text("action.done") }
                        .frame(minHeight: CYSpacing.minTouchTarget)
                }
            }
        }
        .cySheet()
        .cyHaptic(.impactMedium, trigger: rollTick)
        .onDisappear { settleTask?.cancel() }
    }

    private var dieCard: some View {
        CYCard(variant: .elevated) {
            VStack(spacing: CYSpacing.md) {
                DiceD20CanvasView(
                    values: shownReceipt?.dice ?? [],
                    kept: shownReceipt?.kept,
                    rollMode: canvasMode.rawValue,
                    rolling: rolling,
                    animationStart: animationStart
                )
                if let receipt = shownReceipt {
                    (receipt.success == true ? Text("diceRoller.check.passed") : Text("diceRoller.check.failed"))
                        .cyText(.sectionTitle)
                        .foregroundStyle(receipt.success == true ? CYColor.successText : CYColor.dangerText)
                    DiceJourneyReceiptSummaryCard(receipt: receipt)
                } else {
                    (rolling ? Text("diceRoller.rolling") : Text("diceRoller.pickDifficulty"))
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .contain)
    }

    private var controlsCard: some View {
        CYCard {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Picker("diceRoller.mode", selection: $mode) {
                    Text("diceRoller.mode.normal").tag(DiceCheckEngine.RollMode.normal)
                    Text("diceRoller.mode.advantage").tag(DiceCheckEngine.RollMode.advantage)
                    Text("diceRoller.mode.disadvantage").tag(DiceCheckEngine.RollMode.disadvantage)
                }
                .cyAdaptiveSegmented()
                .disabled(rolling)

                Picker("diceRoller.difficulty", selection: $tier) {
                    ForEach(["easy", "medium", "hard"], id: \.self) { key in
                        Text(DiceJourneyCheckRules.tierLabel(key)).tag(key)
                    }
                }
                .pickerStyle(.menu)
                .frame(minHeight: CYSpacing.minTouchTarget)
                .disabled(rolling)

                Stepper(value: $skill, in: -5...10) {
                    Text("diceRoller.skillBonus \(Self.signed(skill))")
                        .cyText(.bodyMedium)
                        .foregroundStyle(CYColor.textPrimary)
                }
                .disabled(rolling)

                Button(action: roll) {
                    (session.receipt == nil ? Text("diceRoller.roll") : Text("diceRoller.rollAgain"))
                }
                .buttonStyle(.cyPrimary(fullWidth: true))
                .disabled(rolling)
                .accessibilityIdentifier("dice.roller.roll")
            }
        }
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            CYSectionHeader("diceRoller.recent")
            CYCard(variant: .subtle) {
                VStack(spacing: CYSpacing.sm) {
                    ForEach(session.history) { entry in
                        HStack {
                            Text("D20 \(entry.kept)")
                                .cyText(.numericBody)
                                .foregroundStyle(CYColor.textPrimary)
                            Spacer()
                            Text("diceRoller.history.total \(entry.total) \(entry.dc)")
                                .cyText(.meta)
                                .foregroundStyle(CYColor.textSecondary)
                            Image(systemName: entry.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(entry.success ? CYColor.successText : CYColor.dangerText)
                                .accessibilityHidden(true)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(Text(verbatim: appLocalized(entry.success ? "diceRoller.history.passed" : "diceRoller.history.failed", locale: locale)))
                    }
                }
            }
        }
    }

    private static func signed(_ value: Int) -> String {
        value >= 0 ? "+\(value)" : "\(value)"
    }

    private func roll() {
        guard !rolling else { return }
        rolledMode = mode
        session.roll(mode: mode, tier: tier, skillValue: skill)
        rollTick += 1
        settleTask?.cancel()
        if reduceMotion {
            animationStart = nil
            AccessibilityNotification.Announcement(session.announcement).post()
            return
        }
        rolling = true
        animationStart = Date()
        settleTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled else { return }
            rolling = false
            animationStart = Date()
            AccessibilityNotification.Announcement(session.announcement).post()
        }
    }
}

#if DEBUG
#Preview("Dice roller") {
    DiceRollerSheet()
}
#endif
