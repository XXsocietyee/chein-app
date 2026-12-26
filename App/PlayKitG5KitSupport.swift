import SwiftUI

// G5-kits (docs/parity-g5/kits.md): wave2 mini-program kit rules wired into `PlayKitScreen`.
// MP: chengyinhub-xcx/pages/playkit/components/playkit-{qa,sort,match,classify,blindtaste,note,profile}.
extension PlayKitScreen {

    // MARK: Wrong-answer micro cooldown

    /// The accusation reads its own end screen; every other qa / sort / match / classify / blindTaste runs the cooldown.
    var cooldownApplies: Bool { PlayKitMistakeCooldownSource.kinds.contains(kind) && accusationProjection == nil }
    var cooldownBlocksSubmit: Bool { cooldownApplies && cooldown.active }

    /// Changes whenever the server reports a new attempt, verdict or pick.
    var cooldownSignal: String {
        "\(raw["attempts"].integer ?? -1)|\(raw["passed"].bool == true)|\(projection.complete)|\(raw["locked"].bool == true)|\(raw["selectedKey"].text ?? "")"
    }

    /// MP: start on a judged wrong answer (not passed, not finished); clear on a correct answer. blindTaste also
    /// clears once a key is committed or the kit locks.
    func observeCooldown() {
        guard cooldownApplies else { return }
        let attempts = raw["attempts"].integer
        let passed = raw["passed"].bool == true || raw["solved"].bool == true
        let finished = projection.complete || raw["finished"].bool == true
        let committed = kind == .blindTaste && (raw["locked"].bool == true || !(raw["selectedKey"].text ?? "").isEmpty)
        defer { cooldownSeenAttempts = attempts }
        if passed || committed { cooldown.clear(); return }
        guard PlayKitMistakeCooldownSource.isNewMistake(previousAttempts: cooldownSeenAttempts, attempts: attempts,
                                                        passed: passed, finished: finished) else { return }
        // MP playkit-qa: a question's wait grows with each mistake, 2 to 30 seconds.
        let base = PlayKitMistakeCooldownSource.seconds(segment: raw, playKit: model.state?.playKit ?? .null)
        cooldown.start(kind == .qa && base > 0 ? max(2, min(30, base * max(1, attempts ?? 1))) : base)
        // MP playkit-qa settle(): a wrong multi pick turns the ticked rows into the red wrong marks; nothing stays ticked.
        if qaMultiPick { selected = [] }
    }

    /// MP CTA while cooling down: `{N} 秒后重试` (qa, sort, match, classify) / `{N}s 后可重试` (blindTaste).
    var cooldownTitle: Text? {
        guard cooldownBlocksSubmit else { return nil }
        return kind == .blindTaste ? Text("playkit.cooldown.retryShort \(cooldown.left)") : Text("playkit.cooldown.retryIn \(cooldown.left)")
    }

    /// MP aria: `冷却中 {N} 秒`; blindTaste `{N} 秒后可确认`.
    var cooldownAccessibilityLabel: Text? {
        guard cooldownBlocksSubmit else { return nil }
        return kind == .blindTaste ? Text("playkit.cooldown.a11yConfirm \(cooldown.left)") : Text("playkit.cooldown.a11y \(cooldown.left)")
    }

    @ViewBuilder var cooldownNotice: some View {
        if cooldownBlocksSubmit {
            PlayKitCooldownNotice(clock: cooldown.clock, answer: kind == .qa || kind == .blindTaste)
        }
    }

    // MARK: qa multi pick 重新选择

    var qaMultiPick: Bool {
        kind == .qa && (raw["mode"].text ?? "").uppercased() == "PICK" && raw["multi"].bool == true && raw["judge"].bool != false
    }

    /// MP `_multiDismiss`: after a judged wrong multi pick that is not exhausted, the button reads 重新选择 until the
    /// player clears the wrong marks (the button) or starts ticking again.
    var qaMultiAwaitingReselect: Bool {
        guard qaMultiPick, accusationProjection == nil, !projection.complete, raw["passed"].bool != true,
              raw["finished"].bool != true, let attempts = raw["attempts"].integer, attempts > 0 else { return false }
        return qaMultiDismissedAttempts != attempts
    }

    /// 重新选择: clears the wrong marks and the line under the options; never resubmits the wrong answer.
    func qaMultiDismiss() {
        guard qaMultiAwaitingReselect else { return }
        qaMultiDismissedAttempts = raw["attempts"].integer
        selected = []
    }
}

// MARK: - G11: kit confirm sheet

/// G11: a kit confirm is the design-system sheet with its two buttons pinned at the bottom, not a system dialog
/// or alert. Prompts that open the camera or a picker stay system dialogs (a second presentation cannot start
/// while a sheet is closing).
struct PlayKitConfirmSheet: ViewModifier {
    @Binding var isPresented: Bool
    let title: LocalizedStringKey
    var message: LocalizedStringKey? = nil
    let confirmTitle: LocalizedStringKey
    let cancelTitle: LocalizedStringKey
    var destructive = false
    let confirmIdentifier: String
    let confirm: () -> Void

    /// Liquid Dark (std-refs §7): a non-destructive confirm is a floating dialog card over the whole screen
    /// (`.cyCardSheet` hosts it full-screen, so it works from any kit sub-view); a destructive one stays a system
    /// alert (v3 §7 keeps system alerts for destructive confirmations).
    @ViewBuilder
    func body(content: Content) -> some View {
        if destructive {
            content.alert(Text(title), isPresented: $isPresented) {
                Button(confirmTitle, role: .destructive) {
                    isPresented = false
                    confirm()
                }
                .accessibilityIdentifier(confirmIdentifier)
                Button(cancelTitle, role: .cancel) { isPresented = false }
                    .accessibilityIdentifier(confirmIdentifier + ".cancel")
            } message: {
                if let message { Text(message) }
            }
        } else {
            content.cyCardSheet(isPresented: $isPresented) { card }
        }
    }

    @ViewBuilder private var messageText: some View {
        if let message {
            Text(message)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CYDS.Space.x5)
        }
    }

    private var card: some View {
        CYFloatingCard(title) {
            messageText
        } footer: {
            VStack(spacing: CYDS.Space.x3) {
                Button {
                    isPresented = false
                    confirm()
                } label: {
                    Text(confirmTitle)
                }
                .buttonStyle(CYDSButtonStyle(kind: .primary))
                .accessibilityIdentifier(confirmIdentifier)
                Button {
                    isPresented = false
                } label: {
                    Text(cancelTitle)
                }
                .buttonStyle(CYDSButtonStyle(kind: .secondary))
                .accessibilityIdentifier(confirmIdentifier + ".cancel")
            }
        }
    }
}

/// Liquid Dark text field for play / roam inputs that cannot be `CYField` (multi-line `axis: .vertical`, kit
/// bindings with limits): a card-tone capsule (single line) or 24 pt card (multi-line) whose fill brightens on focus —
/// focus is shown by fill, never by a border (std-refs §3). Replaces the system rounded-border style.
struct PlayLiquidField: ViewModifier {
    var multiline = false
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .focused($focused)
            .foregroundStyle(CYDS.Tone.text)
            .tint(CYDS.Tone.link)
            .padding(.horizontal, CYDS.Space.x5)
            .padding(.vertical, multiline ? CYDS.Space.x4 : CYDS.Space.x2)
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.button, alignment: .leading)
            .background {
                if multiline {
                    RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
                        .fill(focused ? CYDS.Tone.raised : CYDS.Tone.card)
                } else {
                    Capsule(style: .continuous)
                        .fill(focused ? CYDS.Tone.raised : CYDS.Tone.card)
                }
            }
            .animation(CYMotion.Token.snappy.resolved(reduceMotion: reduceMotion), value: focused)
    }
}

extension View {
    /// See `PlayLiquidField`.
    func playLiquidField(multiline: Bool = false) -> some View {
        modifier(PlayLiquidField(multiline: multiline))
    }
}

// MARK: - The way on after a refusal or a failed load

/// The one button a kit shows when it cannot be played on: nothing here sends a new answer.
enum PlayKitWayOn: Equatable {
    /// The last answer's result is not known: 查看结果 asks for it.
    case check
    /// The server has no result for it: 重试 sends the same request once more.
    case sendAgain
    /// Refused, or the read failed with nothing waiting: 重新加载 reads the stop again.
    case reload

    static func of(phase: String, hasState: Bool, hasPending: Bool, startUnknown: Bool, recoveryRequired: Bool) -> PlayKitWayOn? {
        let waiting = hasPending || startUnknown || recoveryRequired
        switch phase {
        case "retryable": return .sendAgain
        case "unknown": return waiting || !hasState ? .check : .reload
        // Without a state the page's own start button is the way on.
        case "rejected", "idle", "disabled": return waiting || !hasState ? nil : .reload
        default: return nil
        }
    }

    @MainActor static func of(_ model: PlayAdvancedCoordinator) -> PlayKitWayOn? {
        guard model.isCurrent else { return nil }
        return of(phase: model.phase, hasState: model.state != nil, hasPending: model.pending != nil,
                  startUnknown: model.startOutcomeUnknown, recoveryRequired: model.modInstallationRecoveryRequired)
    }
}

/// `PlayKitWayOn` as a button; draws nothing while the kit can be played.
@MainActor struct PlayKitWayOnButton: View {
    let model: PlayAdvancedCoordinator
    let kit: String
    @Environment(\.offlineWriteSession) private var offlineWriteSession

    var body: some View {
        switch PlayKitWayOn.of(model) {
        case .some(.check):
            Button("playkit.reconcile") { send { await model.recover() } }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("playkit." + kit + ".reconcile")
        case .some(.sendAgain):
            Button("playkit.retryExact") { send { await model.retryExact() } }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("playkit." + kit + ".retryExact")
        case .some(.reload):
            Button("mp.common.reload") { Task { await model.refreshAuthoritative() } }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("playkit." + kit + ".reload")
        case .none:
            EmptyView()
        }
    }

    /// The same offline write opt-in as the pack's own buttons.
    private func send(_ operation: @escaping @MainActor () async -> Void) {
        Task {
            await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/play/advanced/action"]
            ) {
                await operation()
            }
        }
    }
}

/// Word guess, deduction and album draw outside `NativeGameShell`: the refusal, the busy line and the way on, above the kit.
@MainActor struct PlayKitSheetStatus: View {
    let model: PlayAdvancedCoordinator
    let kit: String

    var body: some View {
        let wayOn = PlayKitWayOn.of(model)
        let busy = model.phase == "submitting" || model.phase == "loading"
        if model.issue != nil || wayOn != nil || busy {
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
                if busy { ProgressView("playkit.sending") }
                if wayOn == .check || wayOn == .sendAgain {
                    Text("playkit.pendingBoundary").cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                }
                PlayKitWayOnButton(model: model, kit: kit)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            .padding(.top, CYSpacing.md)
            .accessibilityIdentifier("playkit." + kit + ".status")
        }
    }
}
