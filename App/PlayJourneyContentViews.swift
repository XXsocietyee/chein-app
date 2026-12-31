import SwiftUI

/// Optional node augmentation: probe errors render nothing and never replace task controls.
@MainActor struct PlayJourneyCheckView: View {
    @Bindable var model: JourneyCheckCoordinator
    let nodeDone: Bool
    var body: some View {
        Group {
            JourneyRoleViewSection(model: model.roleContent)
            journeyProblem
        }
    }
    @ViewBuilder private var journeyProblem: some View {
        // r17 L15: while the meeting point is still gathering the station's check stays closed (no reopen either).
        if model.visible, !model.waitingForTeam, let problem = model.problem {
            journeyCheckSection(problem)
        } else if model.problem != nil && !model.nodeDone && !model.waitingForTeam {
            Button("journey.check.title") { model.reopen() }.accessibilityIdentifier("journey.check.reopen")
        }
    }
    private func journeyCheckSection(_ problem: JourneyCheckProblem) -> some View {
        Section {
            journeyCheckStack(problem)
                .padding(CYSpacing.xl)
                .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYRadius.sheet, style: .continuous))
                .modifier(JourneyCheckHaptics(dice: model.receipt?.dice ?? [], success: model.receipt?.success))
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16)).listRowBackground(Color.clear)
        }
    }
    private func journeyCheckStack(_ problem: JourneyCheckProblem) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
                        HStack(spacing: CYSpacing.sm) {
                            Image(systemName: "dice.fill").font(.title3).foregroundStyle(CYColor.textSecondary)
                            Text("journey.check.title").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                        }.accessibilityHidden(true)
                        Text(verbatim: problem.skill).cyText(.display).foregroundStyle(CYColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("journey.check.stage")
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: CYSpacing.sm) { checkChips(problem) }
                            VStack(alignment: .leading, spacing: CYSpacing.sm) { checkChips(problem) }
                        }
                        CYDiceTierStrip(tier: problem.tier)
                        DiceD20CanvasView(
                            values: model.receipt?.dice ?? [],
                            kept: model.receipt?.kept,
                            rollMode: problem.advantage ? "advantage" : (problem.disadvantage ? "disadvantage" : "normal"),
                            rolling: model.acting && model.receipt == nil
                        ).frame(maxWidth: .infinity)
                        if let receipt = model.receipt, let dc = receipt.dc, let total = receipt.total {
                            JourneyCheckDCTrack(total: total, dc: dc, success: receipt.success)
                        }
                        modifiers(problem.mods)
                        if let receipt = model.receipt {
                            if receipt.settled, let success = receipt.success {
                                // Settle screen headline (mini-program journey-check): over the line or not, in words and icon.
                                Label(success ? "journey.settled.passed" : "journey.settled.missed",
                                      systemImage: success ? "checkmark.seal.fill" : "xmark.seal")
                                    .cyText(.sectionTitle)
                                    .foregroundStyle(success ? CYColor.successText : CYColor.warningText)
                                    .frame(maxWidth: .infinity)
                                    .accessibilityIdentifier("journey.check.settledVerdict")
                            }
                            resultCard(receipt)
                            modifiers(receipt.mods)
                            if receipt.exhausted { Text("journey.exhausted").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                            if receipt.settled {
                                if !receipt.text.isEmpty { Text(verbatim: receipt.text).cyText(.body).foregroundStyle(CYColor.textSecondary) }
                                if !receipt.failCostLabel.isEmpty { LabeledContent("journey.cost") { Text(verbatim: receipt.failCostLabel) } }
                            }
                        }
                        if let issue = model.issue { Text(verbatim: issue).foregroundStyle(CYColor.dangerText).accessibilityIdentifier("journey.check.error") }
                        if model.unknown {
                            Text("journey.unknown")
                            CYPillButton("journey.recover") { try? model.prepare(.settle, recoverUnknown: true) }
                                .disabled(!model.canRecover).accessibilityIdentifier("journey.check.recover")
                        } else if model.receipt == nil {
                            // Mini-program 「按住摇骰，松手掷出」; a tap or a phone shake also rolls.
                            CYHoldToRollButton(busy: model.acting) {
                                UIKitHapticsDriver.ensureInstalled()
                                HapticsService.shared.play(.diceRoll)
                                try? model.prepare(.roll)
                            }
                                .disabled(model.acting || !model.available)
                                .cyOnShake(enabled: !model.acting && model.available) {
                                    UIKitHapticsDriver.ensureInstalled()
                                    HapticsService.shared.play(.diceRoll)
                                    try? model.prepare(.roll)
                                }
                        }
                        else if model.receipt?.settled == false {
                            if model.receipt?.canReroll == true { action(.reroll, style: .secondary) }
                            action(.settle)
                        }
                        if model.acting { ProgressView("journey.working") }
                        if !model.available { Text("journey.disabled") }
                        Button("journey.close") { model.close() }.cyText(.label).foregroundStyle(CYColor.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 44).accessibilityIdentifier("journey.check.close")
                    }
    }

/// Typed haptic conditions. Untyped `old, next` closures in the check card were a type-check hot spot.
private struct JourneyCheckHaptics: ViewModifier {
    let dice: [Int]
    let success: Bool?
    func body(content: Content) -> some View {
        content
            .cyHapticEvent(.diceLand, trigger: dice, where: Self.landed)
            .cyHapticEvent(.rewardOrMedal, trigger: success, where: Self.rewarded)
            .cyHapticEvent(.warning, trigger: success, where: Self.missed)
    }
    private static func landed(_ old: [Int], _ next: [Int]) -> Bool { !next.isEmpty && old != next }
    private static func rewarded(_ old: Bool?, _ next: Bool?) -> Bool { next == true }
    private static func missed(_ old: Bool?, _ next: Bool?) -> Bool { next == false }
}
    /// Big total against the pass line, with icon + words so colour is never the only signal.
    private func resultCard(_ receipt: JourneyCheckReceipt) -> some View {
        let tone = receipt.success == true ? CYColor.successText : receipt.success == false ? CYColor.warningText : CYColor.textSecondary
        return VStack(spacing: CYSpacing.xs) {
            if let success = receipt.success {
                Label(success ? "journey.success" : "journey.failure", systemImage: success ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .cyText(.cardTitle).foregroundStyle(tone)
            }
            if let total = receipt.total {
                Text(verbatim: String(total)).cyText(.data2XL).monospacedDigit()
                    .foregroundStyle(CYColor.textPrimary)
            }
            HStack(spacing: CYSpacing.md) {
                number("journey.kept", receipt.kept); number("journey.dc", receipt.dc)
            }.cyText(.meta).foregroundStyle(CYColor.textSecondary)
            if let natKey = JourneyCheckNatTag.key(receipt.nat) { Text(natKey).cyText(.meta) }
            HStack(spacing: CYSpacing.md) { number("journey.hp", receipt.hp); number("journey.luck", receipt.luck) }
                .cyText(.meta).foregroundStyle(CYColor.textSecondary)
        }.frame(maxWidth: .infinity).padding(CYSpacing.lg)
            .background(CYColor.bgPage, in: RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).stroke(tone.opacity(0.5), lineWidth: 1))
            .accessibilityElement(children: .contain)
    }
    private func action(_ action: JourneyCheckAction, style: CYPillStyle = .primary) -> some View {
        CYPillButton(LocalizedStringKey("journey." + action.rawValue), style: style) { try? model.prepare(action) }
            .disabled(model.acting || !model.available).accessibilityIdentifier("journey.check." + action.rawValue)
    }
    @ViewBuilder private func number(_ key: LocalizedStringKey, _ value: Int?) -> some View {
        if let value { HStack(spacing: 4) { Text(key); Text(verbatim: String(value)).monospacedDigit().fontWeight(.semibold) } }
    }
    @ViewBuilder private func checkChips(_ problem: JourneyCheckProblem) -> some View {
        if let lit = JourneyCheckTier(raw: problem.tier) {
            // Three difficulty tiers with the author's choice lit; the exact line comes from the receipt's DC.
            // At accessibility sizes the three capsules no longer fit one row; they stack instead of clipping.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CYSpacing.xxs) { tierCapsules(lit) }
                VStack(alignment: .leading, spacing: CYSpacing.xxs) { tierCapsules(lit) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("journey.tier.label") + Text(verbatim: " ") + Text(LocalizedStringKey("journey.tier." + lit.rawValue)))
        } else {
            CYStatusChip(verbatim: problem.tier)
        }
        if problem.advantage { CYStatusChip("journey.advantage", tone: .success, systemImage: "plus.circle") }
        if problem.disadvantage { CYStatusChip("journey.disadvantage", tone: .warning, systemImage: "minus.circle") }
    }
    private func tierCapsules(_ lit: JourneyCheckTier) -> some View {
        ForEach(JourneyCheckTier.allCases, id: \.self) { tier in
            Text(LocalizedStringKey("journey.tier." + tier.rawValue))
                .cyText(.label)
                .padding(.horizontal, CYSpacing.md).frame(minHeight: 32)
                .foregroundStyle(tier == lit ? CYColor.bgPage : CYColor.textSecondary)
                .background(tier == lit ? CYColor.textPrimary : CYColor.textTertiary.opacity(0.15), in: Capsule())
        }
    }
    private func modifiers(_ mods: [JourneyCheckMod]) -> some View {
        ForEach(Array(mods.enumerated()), id: \.offset) { _, mod in
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                Image(systemName: mod.active ? "checkmark.circle.fill" : "circle").foregroundStyle(mod.active ? CYColor.successText : CYColor.textTertiary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: mod.label).cyText(.bodyCompact).foregroundStyle(CYColor.textPrimary)
                    Text(mod.active ? "journey.active" : "journey.inactive").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                }
                Spacer(minLength: 0)
                if let value = mod.value { Text(verbatim: value >= 0 ? "+\(value)" : "\(value)").cyText(.label).monospacedDigit() }
            }.accessibilityElement(children: .combine)
        }
    }
}
/// Difficulty tier names the server uses; anything else keeps the raw chip.
enum JourneyCheckTier: String, CaseIterable {
    case easy, medium, hard
    init?(raw: String) {
        switch raw.lowercased() {
        case "easy", "simple": self = .easy
        case "medium", "normal", "standard": self = .medium
        case "hard", "difficult": self = .hard
        default: return nil
        }
    }
}

/// 1-20 track with the DC marker and the total filled up to it (mini-program `.jc__track`).
/// Colour is never the only signal: the result card states success in words.
/// mp-journey r3 (MP playkit-journey-check `index.js:34` `natTag`): the server code CRIT / FUMBLE reads as
/// 天然 20 / 天然 1 · 手滑了; any other code shows nothing (never the raw enum).
enum JourneyCheckNatTag {
    static func key(_ nat: String) -> LocalizedStringKey? {
        switch nat.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() {
        case "CRIT": return "journey.nat.crit"
        case "FUMBLE": return "journey.nat.fumble"
        default: return nil
        }
    }
}

struct JourneyCheckDCTrack: View {
    let total: Int
    let dc: Int
    let success: Bool?
    @QuestifyReduceMotion private var reduceMotion
    @State private var filled = false
    private func fraction(_ value: Int) -> CGFloat { CGFloat(min(max(value, 0), 20)) / 20 }
    var body: some View {
        VStack(spacing: CYSpacing.xxs) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(CYNight.glassFill)
                    Capsule().fill(success == false ? CYColor.warningText : CYNight.verify)
                        .frame(width: proxy.size.width * (filled ? fraction(total) : 0))
                    Rectangle().fill(CYColor.textPrimary).frame(width: 2, height: 18)
                        .offset(x: proxy.size.width * fraction(dc) - 1)
                }
            }
            .frame(height: 10)
            HStack {
                ForEach([1, 5, 10, 15, 20], id: \.self) { tick in
                    Text(verbatim: String(tick)).cyText(.micro).monospacedDigit().foregroundStyle(CYColor.textTertiary)
                    if tick != 20 { Spacer(minLength: 0) }
                }
            }
        }
        .padding(.vertical, CYSpacing.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("journey.track \(total) \(dc)"))
        .onAppear { withAnimation(reduceMotion ? nil : CYMotion.smooth) { filled = true } }
    }
}

/// A List row is recycled while scrolling. Present reviews from the owning screen instead
/// of distributing one sheet modifier across the optional Group's lazy Section children.
@MainActor struct JourneyCheckReviewPresentation: ViewModifier {
    let model: JourneyCheckCoordinator?
    @ViewBuilder func body(content: Content) -> some View {
        // Native games own the same review on their full-screen check, never twice on the story.
        if let model, !NativeR2Flags.games { content.modifier(JourneyCheckReviewPresenter(model: model)) }
        else { content }
    }
}
@MainActor struct JourneyCheckReviewPresenter: ViewModifier {
    @Bindable var model: JourneyCheckCoordinator
    func body(content: Content) -> some View {
        content.cySheet(item: Binding(get: { model.review }, set: { if $0 == nil { model.cancelReview() } })) { review in Group {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        Text("journey.review").cyText(.label).foregroundStyle(CYDS.Tone.text2)
                        CYGroupedCard {
                            Text(LocalizedStringKey("journey." + review.action.rawValue))
                            if review.action == .reroll { Text("journey.reroll.cost") }
                            if review.action == .settle { Text("journey.settle.impact") }
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.vertical, CYDS.Space.x4)
                }
                .cyLiquidCanvas()
                .cyBottomCTA {
                    Button { Task { await model.confirm(review) } } label: { Text("journey.confirm") }
                        .buttonStyle(CYDSButtonStyle(kind: .primary))
                        .accessibilityIdentifier("journey.check.confirm")
                }
                .navigationTitle("journey.review").navigationBarTitleDisplayMode(.inline).privacySensitive()
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("journey.cancel", role: .cancel) { model.cancelReview() }
                                .accessibilityIdentifier("journey.check.cancelReview")
                        }
                    }
            }
        }.cySheet(detents: [.large]) }
    }
}
@MainActor struct PlayAmbientView: View {
    @Bindable var model: JourneyAmbientCoordinator
    var body: some View {
        // The companion line is the MP floating bubble (`PlayNavBubbleOverlay`), not a list row.
        if let egg = model.eggBubble {
            Section("journey.egg") {
                Text(verbatim: egg.text).accessibilityIdentifier("journey.egg.text")
                    .onAppear { AccessibilityNotification.Announcement(egg.text).post() }
                    // The bubble is the only thing here that runs out, so the one second timer lives as long as it does.
                    .task(id: egg.id) {
                        while !Task.isCancelled, model.eggBubble != nil {
                            model.tick(now: Date())
                            try? await Task.sleep(for: .seconds(1))
                        }
                    }
                if model.collected.contains(egg.id) { Text("journey.egg.collected") }
                Button("journey.close") { model.dismissBubble() }
            }.accessibilityIdentifier("journey.egg.bubble")
        }
    }
}

/// Follows the eggs of a run while its page is in front. It belongs on the page, not on `PlayAmbientView`: that view
/// draws nothing without a bubble, and SwiftUI runs no `.task` on a view that draws nothing. `source` comes from an
/// owner that already has the player's consent; nothing here asks for permission or starts a location manager.
@MainActor struct PlayAmbientTracking: ViewModifier {
    let model: JourneyAmbientCoordinator?
    let source: (any JourneyAmbientLocationSource)?
    /// The loaded run has at least one egg (`PlayNodesResult.eggs`).
    let hasEggs: Bool
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.task(id: hasEggs && scenePhase == .active) {
            guard hasEggs, scenePhase == .active, let model, let source else { return }
            await model.track(source: source)
        }
    }
}
