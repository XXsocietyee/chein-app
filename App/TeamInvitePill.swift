import SwiftUI
import UIKit

/// 队伍邀请码 pill (owner-approved prototype `promo/invite.*`, 2026-12-05). Collapsed: 队伍邀请码已生成 with a round
/// arrow. A tap folds the pill away (squashed, sheared up) and leaves the code row in its place, dotted inner border,
/// bold code, 复制; the 你的队伍邀请码 row pops out above it, squashes and settles. A tap on that row folds it back.
/// 复制 turns into ✓ 已复制 and reverts. Both rows' space is reserved from the start, so only transforms and opacity
/// move. Every step is a state change on a `CYMotion` token, so a new tap retargets the motion in flight.
/// Reduce Motion: no fold, squash or travel; the two states cross-fade.
@MainActor struct TeamInvitePill: View {
    let code: String
    @State private var open = false
    /// The label row: 0 hidden at the pill's top edge · 1 popped out · 2 squashed · 3 settled.
    @State private var labelPhase = 0
    @State private var copied = false
    @State private var copyTick = 0
    @State private var toggleTick = 0
    @State private var sequence: Task<Void, Never>?
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .subheadline) private var arrowSize: CGFloat = 36

    /// Prototype sizes: rows 56 tall with a 28 corner, a 36 label row, the dotted border 5 inside the code row.
    private enum Metric {
        static let row: CGFloat = 56
        static let corner: CGFloat = 28
        static let label: CGFloat = 36
        static let chip: CGFloat = 36
        static let dotInset: CGFloat = 5
    }

    var body: some View {
        VStack(spacing: 0) {
            // The label row takes room only while open: the page has 16 pt between cards and the row is 36 pt tall, so
            // a reserved slot read as a hole above the closed pill. Opening grows it on the same spring as the fold.
            labelRow
                .frame(height: open ? nil : 0, alignment: .bottom)
                .animation(open ? CYMotion.token(.smooth, reduceMotion: reduceMotion) : delayed(.smooth, CYMotion.Delay.line), value: open)
            ZStack {
                codeRow
                pill
            }
        }
        .frame(maxWidth: .infinity)
        .cyFeedback(.select, trigger: toggleTick)
        .cyFeedback(.success, trigger: copyTick)
        .task(id: copyTick) {
            guard copyTick > 0 else { return }
            try? await Task.sleep(for: .seconds(CYMotion.Duration.toast))
            guard !Task.isCancelled else { return }
            CYMotion.animate(.snappy, reduceMotion: reduceMotion) { copied = false }
        }
        .onDisappear { sequence?.cancel() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("team.invitePill")
    }

    // MARK: Pill

    private var pill: some View {
        Button { setOpen(true) } label: {
            HStack(spacing: CYDS.Space.x3) {
                Text("team.invitePill.ready")
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.down")
                    .cyText(.label, weight: .bold)
                    .foregroundStyle(CYDS.Tone.onAccent)
                    .frame(width: arrowSize, height: arrowSize)
                    .background(CYDS.Tone.accent, in: Circle())
                    .accessibilityHidden(true)
            }
            .padding(.leading, CYDS.Space.x5)
            .padding(.trailing, CYDS.Space.x2)
            .padding(.vertical, CYDS.Space.x2)
            .frame(maxWidth: .infinity, minHeight: Metric.row)
            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
        }
        .buttonStyle(.cyPressable)
        // Opening: squashed and sheared up on `exit` (it leaves, so no overshoot). Closing: it springs back on `smooth`
        // a beat after the label row starts to go.
        .modifier(InvitePillFold(progress: !reduceMotion && open ? 1 : 0))
        .animation(open ? CYMotion.token(.exit, reduceMotion: reduceMotion) : delayed(.smooth, CYMotion.Delay.line), value: open)
        .opacity(open ? 0 : 1)
        .animation(open ? CYMotion.token(.exit, reduceMotion: reduceMotion) : delayed(.press, CYMotion.Delay.line), value: open)
        .allowsHitTesting(!open)
        .accessibilityValue(Text("team.invitePill.collapsed"))
        .accessibilityHint(Text("team.invitePill.showHint"))
        .accessibilityIdentifier("team.invitePill.expand")
        .accessibilityHidden(open)
    }

    // MARK: Label row (tap to fold back)

    private var labelRow: some View {
        Button { setOpen(false) } label: {
            Text("team.invitePill.label")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.vertical, CYDS.Space.x1)
                .frame(maxWidth: .infinity, minHeight: Metric.label)
                .background(CYDS.Tone.raised, in: Capsule())
                .scaleEffect(x: 1, y: labelScale, anchor: .bottom)
                .offset(y: labelOffset)
                .opacity(labelPhase == 0 ? 0 : 1)
                .padding(.horizontal, CYDS.Space.x2)
                .padding(.vertical, (CYDS.Size.touch - Metric.label) / 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(open)
        .accessibilityValue(Text("team.invitePill.expanded"))
        .accessibilityHint(Text("team.invitePill.hideHint"))
        .accessibilityIdentifier("team.invitePill.collapse")
        .accessibilityHidden(!open)
    }

    /// Prototype `.iv-label` beats (scaleY from the bottom edge): 0.12 hidden, 1.07 popped, 0.13 squashed, 1 settled.
    private var labelScale: CGFloat {
        if reduceMotion { return 1 }
        switch labelPhase {
        case 1: return 1.07
        case 2: return 0.13
        case 3: return 1
        default: return 0.12
        }
    }

    private var labelOffset: CGFloat {
        if reduceMotion { return 0 }
        switch labelPhase {
        case 1: return -3
        case 2: return 5
        case 3: return 0
        default: return CYMotion.Distance.base
        }
    }

    // MARK: Code row

    private var codeRow: some View {
        codeLayout {
            Text(verbatim: code)
                .cyText(.numericTitle, weight: .heavy)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
                .speechSpellsOutCharacters()
                .accessibilityLabel(Text("team.invitePill.codeLabel"))
                .accessibilityValue(Text(verbatim: code))
                .accessibilityIdentifier("team.invitePill.code")
            copyButton
        }
        .padding(.leading, CYDS.Space.x5)
        .padding(.trailing, CYDS.Space.x2)
        .padding(.vertical, CYDS.Space.x1)
        .frame(maxWidth: .infinity, minHeight: Metric.row, alignment: .leading)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: Metric.corner, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Metric.corner - Metric.dotInset, style: .continuous)
                .strokeBorder(CYDS.Tone.text.opacity(0.34), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.1, 4]))
                .padding(Metric.dotInset)
                .allowsHitTesting(false)
        }
        // Shows as the pill folds away; stays under the pill until it has sprung back over it.
        .opacity(open ? 1 : 0)
        .animation(open ? CYMotion.token(.enter, reduceMotion: reduceMotion) : delayed(.exit, CYMotion.Delay.afterEnter), value: open)
        .allowsHitTesting(open)
        .accessibilityHidden(!open)
    }

    private var codeLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x1))
            : AnyLayout(HStackLayout(spacing: CYDS.Space.x2))
    }

    private var copyButton: some View {
        Button(action: copy) {
            ZStack {
                // Both titles reserve the width, so the chip keeps its size while the text swaps.
                copyTitle(false).hidden()
                copyTitle(true).hidden()
                CYTextSwap(value: copied) { copyTitle($0) }
            }
            .cyText(.meta, weight: .bold)
            .foregroundStyle(copied ? CYDS.Tone.success : CYDS.Tone.onAccent)
            .padding(.horizontal, CYDS.Space.x4)
            .frame(minHeight: Metric.chip)
            .background(copied ? CYColor.successSoft : CYDS.Tone.accent, in: Capsule())
            .cyMotion(.smooth, value: copied)
            .padding(.vertical, (CYDS.Size.touch - Metric.chip) / 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .accessibilityLabel(Text(copied ? "team.invitePill.copied" : "team.invitePill.copy"))
        .accessibilityIdentifier("team.invitePill.copy")
    }

    private func copyTitle(_ done: Bool) -> some View {
        HStack(spacing: CYDS.Space.x1) {
            if done { Image(systemName: "checkmark").accessibilityHidden(true) }
            Text(done ? "team.invitePill.copied" : "team.invitePill.copy")
        }
        .lineLimit(1)
    }

    // MARK: Actions

    private func delayed(_ token: CYMotion.Token, _ delay: Double) -> Animation {
        let base = CYMotion.token(token, reduceMotion: reduceMotion)
        return reduceMotion ? base : base.delay(delay)
    }

    /// Prototype `ivSet`. A tap in flight cancels the remaining label beats and retargets every spring from where it is.
    private func setOpen(_ value: Bool) {
        guard value != open else { return }
        sequence?.cancel()
        sequence = nil
        open = value
        toggleTick += 1
        guard value else {
            CYMotion.animate(.exit, reduceMotion: reduceMotion) { labelPhase = 0 }
            CYMotion.animate(.snappy, reduceMotion: reduceMotion) { copied = false }
            return
        }
        if reduceMotion {
            CYMotion.animate(.enter, reduceMotion: true) { labelPhase = 3 }
            return
        }
        // Beats from the reference clip: pops out as the pill finishes folding, squashes, then settles with the one
        // bounce of `morph` (an entrance may overshoot).
        sequence = Task { @MainActor in
            try? await Task.sleep(for: .seconds(CYMotion.Delay.line))
            guard !Task.isCancelled else { return }
            CYMotion.animate(.press, reduceMotion: false) { labelPhase = 1 }
            try? await Task.sleep(for: .seconds(CYMotion.Duration.instant))
            guard !Task.isCancelled else { return }
            CYMotion.animate(.press, reduceMotion: false) { labelPhase = 2 }
            try? await Task.sleep(for: .seconds(CYMotion.Duration.quick))
            guard !Task.isCancelled else { return }
            CYMotion.animate(.morph, reduceMotion: false) { labelPhase = 3 }
        }
    }

    private func copy() {
        guard open else { return }
        LocalPasteboard.copy(code)
        CYMotion.animate(.snappy, reduceMotion: reduceMotion) { copied = true }
        copyTick += 1
        UIAccessibility.post(notification: .announcement,
                             argument: appLocalized("team.invitePill.copiedAnnouncement", locale: locale))
    }
}

/// The pill's fold (prototype `.iv-box.is-open .iv-pill`): from its top edge, squashed to 14 % of its height, sheared
/// 18° and lifted 3 pt. One animatable progress, so the fold and its return are one interruptible value.
private struct InvitePillFold: GeometryEffect {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let scaleY = 1 - 0.86 * progress
        let shear = CGAffineTransform(a: 1, b: 0, c: tan(-18 * .pi / 180 * progress), d: 1, tx: 0, ty: 0)
        // Applied right to left: move the top-centre anchor to the origin, shear, squash, lift, move back.
        var transform = CGAffineTransform(translationX: size.width / 2, y: -3 * progress)
        transform = transform.scaledBy(x: 1, y: scaleY)
        transform = shear.concatenating(transform)
        transform = transform.translatedBy(x: -size.width / 2, y: 0)
        return ProjectionTransform(transform)
    }
}
