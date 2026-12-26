import SwiftUI
import CoreMotion

/// UG-09: saved help request ids survive a relaunch so "keep checking" resends the same id.
/// Holds only `owner|run|node|action|level -> requestId`; no hint content, answer or balance.
@MainActor final class PlayHelpDefaultsRequestStore: PlayHelpRequestStore {
    static let shared = PlayHelpDefaultsRequestStore()
    private static let key = "play-help-pending:v1"
    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    private var all: [String: String] { defaults.dictionary(forKey: Self.key) as? [String: String] ?? [:] }
    func requestID(for key: String) -> String? { all[key] }
    func remember(_ requestID: String, for key: String) -> Bool {
        var next = all; next[key] = requestID
        defaults.set(next, forKey: Self.key)
        return self.requestID(for: key) == requestID
    }
    func forget(_ key: String) {
        var next = all; next.removeValue(forKey: key)
        defaults.set(next, forKey: Self.key)
    }
}

/// UG-05…UG-09 centred hint dialog (mini-program play-help.wxml, a1-v3-21 "提示应该是弹窗"). Rows follow the
/// server layer list; the free counter, charges and score detail are server facts and never computed here.
@MainActor struct PlayHelpLadderPanel: View {
    @Environment(\.locale) private var locale
    @Bindable var model: PlayHelpLadderModel
    /// Team run: the shared pool section. Hidden unless the server reports an enabled pool.
    var teamPool: TeamPoolHintModel? = nil
    var approvedArtworkHosts: Set<String> = []
    /// Called after POOL_TRIM so the host can re-read the trimmed letter pool. Default does nothing.
    var onPoolTrimmed: () -> Void = {}
    /// Stage analytics codes. Nil until the play host passes the current node.
    var analyticsNodeID: Int? = nil
    var analyticsKit: String? = nil
    /// r17 #10: opens Maps to the stop. Nil hides the free "can't find the place" row.
    var openDirections: (() -> Void)? = nil
    let close: () -> Void
    @State private var confirmLevel: Int?
    @State private var confirmSkip = false
    /// MP wave2: a free hint charges first (shake or tap the orb), then is used.
    @State private var charge: PlayHintCharge?
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Name and state side by side; under each other at accessibility sizes.
    private func rowLayout(alignment: VerticalAlignment, spacing: CGFloat) -> AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
    }

    /// One read again. Requests that were sent and never settled stay on 继续核对.
    private func reload() {
        guard !model.busy else { return }
        Task { await model.load(); model.markSavedRequests() }
    }

    private var sheetStateKey: Int {
        if model.readFailed, model.rows.isEmpty, !model.enabled { return 0 }
        return 1
    }

    private var receiptStateKey: Int {
        if !model.receiptOpen { return 0 }
        if model.receiptUnavailable { return 1 }
        if model.receipt != nil { return 2 }
        return 3
    }

    /// Design hand-off r1 PL-15: the hint is a `fit` → `.medium` sheet titled 要点提示吗 (no longer a centred dialog).
    /// The free count is a tag; when the server did not send it, the tag reads "—" with the reason under it.
    var body: some View {
        // S2 Light Action Drawer (Moonly/Revolut style): clean header + free-count badge on one row,
        // ONE single dark card holding all hint tiers & receipt with 0.5pt hairlines, and borderless bottom actions.
        CYResizableSheet(kind: .hint, title: nil, showsCloseButton: false, onClose: close) {
            Group {
                if model.readFailed, model.rows.isEmpty, !model.enabled {
                    VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                        headerRow
                        CYStateView.offline(locale: locale) { reload() }
                            .accessibilityIdentifier("playHelp.offline")
                        CYScreenOfflineWriteBanner(
                            routes: ["/api/play/help/use", "/api/play/help/skip"],
                            session: offlineWriteSession.session
                        )
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("playHelp.panel")
                } else {
                    VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                        headerRow
                        if model.readFailed {
                            CYSectionFailure(offline: true) {
                                Text("cy.kit.offline.title")
                            } actions: {
                                Button("action.retry") { reload() }.disabled(model.busy)
                                    .accessibilityIdentifier("playHelp.offline.retry")
                            }
                            .accessibilityIdentifier("playHelp.offline")
                        }
                        // ONE single dark card container holding all hint tiers + score breakdown with 0.5pt hairlines.
                        VStack(spacing: 0) {
                            ForEach(model.rows) { row in
                                layerRow(row)
                                hairlineDivider
                            }
                            receiptRow
                        }
                        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                        PlayHintChargeSection(charge: $charge) { useCharged($0) }
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        if let teamPool, teamPool.isVisible { TeamPoolHintSection(model: teamPool) }
                        // r17 #10: "can't find the place" is free directions, kept apart from the paid ladder.
                        if model.directionAvailable, let openDirections { directionRow(openDirections) }
                        CYScreenOfflineWriteBanner(
                            routes: ["/api/play/help/use", "/api/play/help/skip"],
                            session: offlineWriteSession.session
                        )
                        if let notice = model.notice { noticeText(notice) }
                        if model.showsSkip || PlayStageAnalyticsGate.enabled {
                            VStack(spacing: CYDS.Space.x1) {
                                if model.showsSkip { skipRow }
                                if PlayStageAnalyticsGate.enabled { issueRow }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, CYDS.Space.x1)
                        }
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("playHelp.panel")
                }
            }
            .cyMotion(.smooth, value: sheetStateKey)
            .cyMotion(.smooth, value: charge?.level)
        }
        .onAppear {
            model.markSavedRequests()
            PlayStageAnalytics.track(analytics, .hintOpen, nodeID: analyticsNodeID, kit: analyticsKit)
        }
        .onChange(of: model.poolTrimGeneration) { _, _ in onPoolTrimmed() }
        .overlay {
            if let level = confirmLevel, let row = model.row(level) {
                CYModal(
                    title: appLocalized(String.LocalizationValue(stringLiteral: row.typeLabelKey), locale: locale),
                    // r17 #9: the price first when charged; the answer also says this stop scores 0.
                    message: row.confirmText(locale: locale),
                    cancelTitle: appLocalized("playHelp.cancel", locale: locale),
                    confirmTitle: appLocalized("playHelp.view", locale: locale),
                    confirmIdentifier: "playHelp.confirm",
                    cancelIdentifier: "playHelp.cancel",
                    onCancel: { confirmLevel = nil },
                    onConfirm: {
                        confirmLevel = nil
                        // r17 #9: a free ANSWER row confirmed its zero score; it still charges like every free unlock.
                        if row.state == .free, !row.pending {
                            charge = PlayHintCharge(row: row, challenge: row.hintChallenge ?? model.hintChallenge)
                            return
                        }
                        Task {
                            await SessionOfflineSyncModel.shared.performWriteOptIn(
                                environmentSession: offlineWriteSession.session,
                                routes: ["/api/play/help/use"]
                            ) {
                                await model.use(level)
                            }
                        }
                    }
                )
            }
        }
        .overlay {
            if confirmSkip {
                CYModal(
                    // MP play-help-panel.js:258: 跳过这一关 / 这一关记 0 分 / 跳过 (destructive).
                    title: appLocalized("playHelp.skip.title", locale: locale),
                    message: appLocalized("playHelp.skip.consequence", locale: locale),
                    cancelTitle: appLocalized("playHelp.cancel", locale: locale),
                    confirmTitle: appLocalized("playHelp.skip.confirm", locale: locale),
                    isDestructive: true,
                    confirmIdentifier: "playHelp.skip.confirm",
                    cancelIdentifier: "playHelp.skip.cancel",
                    onCancel: { confirmSkip = false },
                    onConfirm: {
                        confirmSkip = false
                        PlayStageAnalytics.track(analytics, .stageSkip, nodeID: analyticsNodeID, kit: analyticsKit)
                        Task {
                            await SessionOfflineSyncModel.shared.performWriteOptIn(
                                environmentSession: offlineWriteSession.session,
                                routes: ["/api/play/help/skip"]
                            ) {
                                await model.skip()
                            }
                        }
                    }
                )
            }
        }
    }

    private func layerRow(_ row: PlayHelpRow) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Button { tap(row) } label: {
                rowLayout(alignment: .top, spacing: CYSpacing.md).callAsFunction {
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        // MP play-help.wxss:86: a gated or unavailable row dims its name (`.is-off .tb-name`).
                        Text(LocalizedStringKey(row.typeLabelKey)).cyText(.body)
                            .foregroundStyle(row.state == .gated || row.state == .unavailable ? CYColor.textSecondary : CYColor.textPrimary)
                        // r17 #10 ladder v2: level and topic exactly as the server sends them (「去哪看 · 地点」).
                        if let tag = PlayServerText.shown(row.tag, locale: locale) { Text(verbatim: tag).cyText(.meta).foregroundStyle(CYColor.textSecondary).accessibilityIdentifier("playHelp.tag.\(row.level)") }
                        if let charged = row.chargedPoints, charged > 0 {
                            Group {
                                if let balance = row.balanceAfter { Text("playHelp.charged \(charged) \(balance)") }
                                else { Text("playHelp.chargedOnly \(charged)") }
                            }
                            .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                            .accessibilityIdentifier("playHelp.charged.\(row.level)")
                        }
                        if let problem = row.problem { problemText(problem).accessibilityIdentifier("playHelp.problem.\(row.level)") }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Group {
                        if model.busyLevel == row.level {
                            ProgressView()
                                .accessibilityLabel(Text("playHelp.sending"))
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        } else {
                            // MP play-help.wxss:90 + play-topbar.wxss:29: only free / review (and keep-checking) use the text colour;
                            // 「N 积分」 and the off states are muted.
                            actionText(row).cyText(.label)
                                .foregroundStyle(row.state == .free || row.state == .review || row.pending ? CYColor.textPrimary : CYColor.textSecondary)
                                .cyTextSwap(value: row.state)
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                    }
                    .cyMotion(.smooth, value: model.busyLevel == row.level)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // 重看 on a row whose content is already shown has nothing to show: not an enabled button.
            .disabled(!row.tappable || model.busy || Self.showsAlready(row))
            .accessibilityIdentifier("playHelp.row.\(row.level)")
            if let content = row.content {
                contentView(content, type: row.contentType ?? row.type, level: row.level)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .cyMotion(.smooth, value: row.content != nil)
        // QA-382 (MP play-help-panel.js:286 / play-help.wxml hl__p): unlocked text is shown at once, not under a cover;
        // VoiceOver reads it once, when it arrives.
        .onChange(of: row.content) { old, new in announceUnlocked(old: old, new: new, type: row.contentType ?? row.type) }
        .padding(.horizontal, CYSpacing.lg).padding(.vertical, CYSpacing.md)
    }

    private func announceUnlocked(old: String?, new: String?, type: String) {
        guard old == nil, let new, !new.isEmpty, type != "IMAGE" else { return }
        AccessibilityNotification.Announcement(new).post()
    }

    @ViewBuilder private func contentView(_ content: String, type: String, level: Int) -> some View {
        if type == "IMAGE" {
            PlayKitArtwork(source: content, approvedHosts: approvedArtworkHosts)
                .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                .accessibilityLabel(Text("playHelp.type.image"))
                .accessibilityIdentifier("playHelp.content.\(level)")
        } else {
            Text(verbatim: content)
                // MP play-help.wxml:15 / .wxss:87: every text layer at body size.
                .font(CYTypography.body)
                .foregroundStyle(CYColor.textPrimary).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("playHelp.content.\(level)")
        }
    }

    private func actionText(_ row: PlayHelpRow) -> Text {
        if row.pending { return Text("playHelp.keepChecking") }
        switch row.state {
        case .review: return Text("playHelp.review")
        case .gated: return Text("playHelp.gated")
        case .free: return row.arrivalFree ? Text("playHelp.arrivalFree") : Text("playHelp.free")
        case .cost: return Text("playHelp.cost \(row.cost)")
        case .unavailable: return Text("playHelp.unavailable")
        // r17 #9: server sentence (「先试一次或 60 秒后」); older servers never send `.locked`.
        case .locked: return PlayServerText.shown(row.lockText, locale: locale).map { Text(verbatim: $0) } ?? Text("playHelp.locked")
        }
    }

    private func problemText(_ problem: PlayHelpRow.Problem) -> some View {
        Group {
            switch problem {
            case .pending: Text("playHelp.pending")
            case .pendingNote(let message): PlayServerReason.sentence(message, locale: locale).map { Text(verbatim: $0) } ?? Text("playHelp.pending")
            case .insufficient: Text("playHelp.insufficient")
            case .refused(let message):
                if let message = PlayServerReason.sentence(message, locale: locale) { Text(verbatim: message) } else { Text("playHelp.refused") }
            }
        }
        // Waiting for the server is not an error.
        .cyText(.meta).foregroundStyle(Self.isWaiting(problem) ? CYColor.textSecondary : CYColor.dangerText)
    }

    nonisolated static func isWaiting(_ problem: PlayHelpRow.Problem) -> Bool {
        switch problem {
        case .pending, .pendingNote: return true
        case .insufficient, .refused: return false
        }
    }

    nonisolated static func isWaiting(_ notice: PlayHelpLadderModel.Notice) -> Bool {
        switch notice {
        case .pending, .pendingNote: return true
        case .storageUnavailable, .saveFailed, .refused: return false
        }
    }

    private var headerRow: some View {
        rowLayout(alignment: .center, spacing: CYDS.Space.x3).callAsFunction {
            Text("playHelp.title")
                .cyText(.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer(minLength: CYDS.Space.x2) }
            // MP play-help.wxml:9 / play-help-panel.js:7: 本局剩余免费 N 次 only when the server sent N > 0.
            if let left = model.freeLeft, left > 0 {
                CYStatusChip(verbatim: appLocalized("playHelp.freeLeft \(left)", locale: locale), tone: .neutral, systemImage: "gift")
                    .cyNumericRoll(Double(left))
                    .accessibilityIdentifier("playHelp.freeLeft")
            }
        }
    }

    private var hairlineDivider: some View {
        Rectangle()
            .fill(CYDS.Tone.hairline)
            .frame(height: 0.5)
            .padding(.leading, CYDS.Space.x4)
            .accessibilityHidden(true)
    }

    private func directionRow(_ open: @escaping () -> Void) -> some View {
        Button(action: open) {
            rowLayout(alignment: .center, spacing: CYSpacing.sm).callAsFunction {
                Label { Text("playHelp.direction") } icon: { Image(systemName: "location.north.circle") }
                    .cyText(.body).foregroundStyle(CYColor.textPrimary)
                if !typeSize.isAccessibilitySize { Spacer() }
                Text("playHelp.direction.free").cyText(.label).foregroundStyle(CYColor.textSecondary)
            }
            .padding(.horizontal, CYSpacing.lg).padding(.vertical, CYSpacing.md)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous).fill(CYColor.bgRaised))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("playHelp.direction")
    }

    private var skipRow: some View {
        Button {
            if model.skipPending {
                Task {
                    await SessionOfflineSyncModel.shared.performWriteOptIn(
                        environmentSession: offlineWriteSession.session,
                        routes: ["/api/play/help/skip"]
                    ) {
                        await model.skip()
                    }
                }
            } else { confirmSkip = true }
        } label: {
            HStack(spacing: CYDS.Space.x2) {
                Text("playHelp.skip")
                    .cyText(.bodyMedium)
                    .foregroundStyle(CYDS.Tone.danger)
                if model.skipPending {
                    Text("playHelp.keepChecking")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.busy)
        .accessibilityIdentifier("playHelp.skip")
    }

    private func noticeText(_ notice: PlayHelpLadderModel.Notice) -> some View {
        Group {
            switch notice {
            case .storageUnavailable: Text("playHelp.storageUnavailable")
            case .saveFailed: Text("playHelp.saveFailed")
            case .pending: Text("playHelp.pending")
            case .pendingNote(let message): PlayServerReason.sentence(message, locale: locale).map { Text(verbatim: $0) } ?? Text("playHelp.pending")
            case .refused(let message):
                if let message = PlayServerReason.sentence(message, locale: locale) { Text(verbatim: message) } else { Text("playHelp.skip.refused") }
            }
        }
        .cyText(.meta).foregroundStyle(Self.isWaiting(notice) ? CYDS.Tone.text2 : CYDS.Tone.danger)
        .accessibilityIdentifier("playHelp.notice")
    }

    private var receiptRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { Task { await model.toggleReceipt() } } label: {
                HStack {
                    Text("playHelp.receipt").cyText(.body).foregroundStyle(CYDS.Tone.text)
                    Spacer()
                    Image(systemName: "chevron.down").rotationEffect(.degrees(model.receiptOpen ? 180 : 0))
                        .cyMotion(.smooth, value: model.receiptOpen)
                        .foregroundStyle(CYDS.Tone.text3).accessibilityHidden(true)
                }
                .padding(.horizontal, CYDS.Space.x4).padding(.vertical, CYDS.Space.x3)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .cyHaptic(.selection, trigger: model.receiptOpen)
            .accessibilityValue(Text(model.receiptOpen ? "playHelp.expanded" : "playHelp.collapsed"))
            .accessibilityIdentifier("playHelp.receipt")
            if model.receiptOpen {
                Group {
                    if model.receiptUnavailable {
                        PlayHelpReceiptFailure(model: model)
                            .padding(.horizontal, CYDS.Space.x4).padding(.bottom, CYDS.Space.x3)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    } else if let lines = model.receipt {
                        PlayHelpReceiptLines(lines: lines).padding(.horizontal, CYDS.Space.x4).padding(.bottom, CYDS.Space.x3)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    } else {
                        CYSkeleton(variant: .row, label: "playHelp.receipt.loading")
                            .padding(.horizontal, CYDS.Space.x4).padding(.bottom, CYDS.Space.x3)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                            .accessibilityIdentifier("playHelp.receipt.loading")
                    }
                }
                .cyMotion(.smooth, value: receiptStateKey)
            }
        }
        .cyMotion(.smooth, value: model.receiptOpen)
    }

    /// MP CG-09-P2-6 这一站有问题: borderless text action at the bottom (zero grey box).
    private var issueRow: some View {
        PlayKitIssueReportMenu(nodeID: analyticsNodeID ?? model.identity.nodeID, kit: analyticsKit)
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.text3)
            .tint(CYDS.Tone.text3)
            .frame(maxWidth: .infinity, minHeight: 44)
    }

    /// 「重看」 on a row that already shows its content: nothing to send or show.
    nonisolated static func showsAlready(_ row: PlayHelpRow) -> Bool {
        row.state == .review && row.content != nil && !row.pending
    }

    private func tap(_ row: PlayHelpRow) {
        guard row.tappable, !model.busy else { return }
        // MP play-help-panel.js:268 (L02-078): 「重看」 on a row that already shows its content sends nothing.
        if Self.showsAlready(row) { return }
        // MP wave2 play-help-panel.js:274-281: every free first unlock charges first; a paid one confirms its cost.
        // r17 #9: the ANSWER level first confirms "this stop scores 0" (free) or its price (paid); a free one then charges.
        if row.state == .free, !row.pending, row.isAnswer { confirmLevel = row.level; return }
        if row.state == .free, !row.pending { charge = PlayHintCharge(row: row, challenge: row.hintChallenge ?? model.hintChallenge); return }
        if row.needsConfirmation { confirmLevel = row.level }
        else { Task { await model.use(row.level) } }
    }
    private func useCharged(_ level: Int) {
        Task {
            await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/play/help/use"]
            ) {
                await model.use(level)
            }
        }
    }

}

/// 分数明细 did not load: the reason and 重试, which closes and opens the detail, so it is the same read again.
@MainActor struct PlayHelpReceiptFailure: View {
    let model: PlayHelpLadderModel
    var body: some View {
        CYSectionFailure(offline: true) {
            Text("playHelp.receipt.unavailable")
        } actions: {
            Button("action.retry") {
                Task {
                    guard model.receiptOpen, model.receiptUnavailable else { return }
                    await model.toggleReceipt()
                    await model.toggleReceipt()
                }
            }
            .accessibilityIdentifier("playHelp.receipt.retry")
        }
        .accessibilityIdentifier("playHelp.receipt.unavailable")
    }
}

/// UG-07 rows: event on the left, change on the right. Solve score and points stay on separate rows;
/// not-scored never shows 0, and a missing level list says the detail is still to come.
@MainActor struct PlayHelpReceiptLines: View {
    let lines: [PlayHelpReceiptLine]
    @Environment(\.dynamicTypeSize) private var typeSize
    private var lineLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            ForEach(lines) { line in
                lineLayout {
                    label(line).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    if !typeSize.isAccessibilitySize { Spacer(minLength: CYSpacing.md) }
                    value(line).cyText(.label).foregroundStyle(CYColor.textPrimary).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("playHelp.receipt." + line.id)
            }
        }
    }

    private func label(_ line: PlayHelpReceiptLine) -> Text {
        switch line {
        case .skipped, .revealed: return Text("playHelp.receipt.question")
        case .notScored: return Text("playHelp.receipt.score")
        case .baseScore: return Text("playHelp.receipt.base")
        case .bonus: return Text("playHelp.receipt.bonus")
        case .helpDeduction: return Text("playHelp.receipt.helpDeduction")
        case .skipDeduction: return Text("playHelp.receipt.skipDeduction")
        case .wrongDeduction: return Text("playHelp.receipt.wrongDeduction")
        case .netScore: return Text("playHelp.receipt.net")
        case .pointsCharged: return Text("playHelp.receipt.points")
        case .level(let level, let type, _, _):
            let key = "playHelp.type." + (PlayHelpProjection.renderable.contains(type) ? type.lowercased() : type == "SKIP" ? "skip" : "other")
            return Text("playHelp.receipt.level \(level)") + Text(verbatim: " · ") + Text(LocalizedStringKey(key))
        case .detailMissing: return Text("playHelp.receipt.detail")
        }
    }

    private func value(_ line: PlayHelpReceiptLine) -> Text {
        switch line {
        case .skipped: return Text("playHelp.receipt.skippedValue")
        case .revealed: return Text("playHelp.receipt.revealedValue")
        case .notScored: return Text("playHelp.receipt.notScored")
        case .baseScore(let value), .netScore(let value): return Text(verbatim: String(value))
        case .bonus(let value): return Text(verbatim: "+" + String(value))
        case .helpDeduction(let value), .skipDeduction(let value), .wrongDeduction(let value): return Text(verbatim: "-" + String(value))
        case .pointsCharged(let value): return Text("playHelp.points \(value)")
        case .level(_, _, let free, let points):
            if free { return Text("playHelp.free") }
            if let points { return Text("playHelp.points \(points)") }
            return Text(verbatim: "")
        case .detailMissing: return Text("playHelp.receipt.detailMissing")
        }
    }
}

/// MP wave2 play-help.wxml:27-36 「充能解锁提示」: tap the orb or shake the phone; light haptic per charge, medium at
/// 100 %, then the free hint is used. 取消 stops it. Reduce Motion keeps the orb's fill but drops its pulse.
@MainActor struct PlayHintChargeSection: View {
    @Binding var charge: PlayHintCharge?
    let onFull: (Int) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shake = PlayHintShakeMonitor()
    @State private var tick = 0
    /// MP play-help.wxss:113 `rgba(229,194,122,…)`.
    private static let gold = CYThemeLookColors.hintOrb.swiftUIColor
    var body: some View {
        if let current = charge {
            VStack(spacing: CYSpacing.md) {
                Text(verbatim: appLocalized("playHelp.charge.title \(appLocalized(String.LocalizationValue(current.typeLabelKey), locale: locale))", locale: locale))
                    .cyText(.label).foregroundStyle(CYColor.textPrimary)
                Button { add() } label: {
                    // MP play-help.wxss:113-114: a 156rpx (78pt) gold orb, .12 fill with a .55 hairline ring and a
                    // radial gold core (.72 → .18) inset 5pt, scaled 0.35 + 0.65p.
                    ZStack {
                        Circle().fill(Self.gold.opacity(0.12))
                            .overlay(Circle().stroke(Self.gold.opacity(0.55), lineWidth: 1))
                            .frame(width: 78, height: 78)
                        Circle()
                            .fill(RadialGradient(colors: [Self.gold.opacity(0.72), Self.gold.opacity(0.18)],
                                                 center: .center, startRadius: 0, endRadius: 34))
                            .frame(width: 68, height: 68)
                            .scaleEffect(0.35 + 0.65 * Double(current.progress) / 100)
                            .animation(reduceMotion ? nil : CYMotion.smooth, value: current.progress)
                        Text(verbatim: "\(current.progress)%").cyText(.label).foregroundStyle(CYColor.textPrimary)
                            .cyNumericRoll(Double(current.progress))
                    }
                    .frame(minWidth: 88, minHeight: 88)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: appLocalized("playHelp.charge.orb \(current.progress)", locale: locale)))
                .accessibilityIdentifier("playHelp.charge.orb")
                Text(verbatim: current.prompt ?? appLocalized("playHelp.charge.prompt \(current.targetTaps)", locale: locale))
                    .cyText(.meta).foregroundStyle(CYColor.textSecondary).multilineTextAlignment(.center)
                Button { stop() } label: { Text("playHelp.charge.cancel").frame(minWidth: 88, minHeight: 44).contentShape(Rectangle()) }
                    .accessibilityIdentifier("playHelp.charge.cancel")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, CYSpacing.md)
            .cyHaptic(.impactLight, trigger: tick)
            .onAppear { shake.start { add() } }
            .onDisappear { shake.stop() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("playHelp.charge")
        }
    }
    private func add() {
        guard var current = charge else { return }
        let full = current.tap()
        if full {
            // The section is gone in the same update, so the last tap is played here and not from its trigger.
            CYHaptics.impactMedium.play()
            shake.stop(); charge = nil
            onFull(current.level)
        } else {
            tick += 1
            charge = current
        }
    }
    private func stop() { shake.stop(); charge = nil }
}

/// The accelerometer half of the charge (MP `wx.onAccelerometerChange` at the UI interval): ≥ 1.85 g, ≥ 260 ms apart.
@MainActor final class PlayHintShakeMonitor {
    private let manager = CMMotionManager()
    private var last: TimeInterval?
    func start(_ onShake: @escaping @MainActor () -> Void) {
        guard manager.isAccelerometerAvailable, !manager.isAccelerometerActive else { return }
        manager.accelerometerUpdateInterval = 1.0 / 30
        last = nil
        manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let a = data?.acceleration else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                let now = ProcessInfo.processInfo.systemUptime
                guard PlayHintCharge.acceptsShake(x: a.x, y: a.y, z: a.z, now: now, last: self.last) else { return }
                self.last = now
                onShake()
            }
        }
    }
    func stop() { if manager.isAccelerometerActive { manager.stopAccelerometerUpdates() } }
}

extension PlayHelpRow {
    /// First-unlock confirm text, shared by the play ladder and the native game hint sheet.
    func confirmText(locale: Locale) -> String {
        switch confirmMessage {
        case .free: return appLocalized("playHelp.confirm.free", locale: locale)
        case .cost(let points): return appLocalized("playHelp.confirm.cost \(points)", locale: locale)
        case .answer: return appLocalized("playHelp.confirm.answer", locale: locale)
        case .answerCost(let points): return appLocalized("playHelp.confirm.answerCost \(points)", locale: locale)
        }
    }
}
