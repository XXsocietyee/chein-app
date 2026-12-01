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
        cooldown.start(PlayKitMistakeCooldownSource.seconds(segment: raw, playKit: model.state?.playKit ?? .null))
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

    func body(content: Content) -> some View {
        content.cySheet(isPresented: $isPresented) { sheet }
    }

    @ViewBuilder private var messageText: some View {
        if let message {
            Text(message)
                .cyText(.body)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var sheet: some View {
        CYSheet(title, onClose: { isPresented = false }) {
            messageText
        } footer: {
            VStack(spacing: CYDS.Space.x2) {
                CYButton(confirmTitle, variant: destructive ? .destructive : .primary) {
                    isPresented = false
                    confirm()
                }
                .accessibilityIdentifier(confirmIdentifier)
                CYButton(cancelTitle, variant: .secondary) { isPresented = false }
                    .accessibilityIdentifier(confirmIdentifier + ".cancel")
            }
        }
    }
}
