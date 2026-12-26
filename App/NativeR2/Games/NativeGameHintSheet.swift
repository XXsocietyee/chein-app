import SwiftUI

/// The hint ladder as a native `List` sheet (`.medium` / `.large`), opened from the game toolbar.
/// Same server facts and writes as `PlayHelpLadderPanel`: rows in the author's order, the free
/// count and charges come from the server, each paid or free use is confirmed first, skip is
/// destructive and confirmed. Only the UI is new.
@MainActor struct NativeGameHintSheet: View {
    @Bindable var model: PlayHelpLadderModel
    var teamPool: TeamPoolHintModel? = nil
    var approvedArtworkHosts: Set<String> = []
    var onPoolTrimmed: () -> Void = {}
    var analyticsNodeID: Int? = nil
    var analyticsKit: String? = nil
    let close: () -> Void
    @State private var confirmLevel: Int?
    @State private var confirmSkip = false
    /// MP wave2: a free hint charges first (shake or tap the orb), then is used.
    @State private var charge: PlayHintCharge?
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            List {
                if model.readFailed {
                    Section {
                        CYSectionFailure(offline: true) {
                            Text("cy.kit.offline.title")
                        } actions: {
                            Button("action.retry") {
                                guard !model.busy else { return }
                                Task { await model.load(); model.markSavedRequests() }
                            }
                            .disabled(model.busy)
                            .accessibilityIdentifier("playHelp.offline.retry")
                        }
                        .accessibilityIdentifier("playHelp.offline")
                    }
                }
                // MP play-help order: 本局剩余免费 N 次 · layer rows · notice · 分数明细 · 跳过，继续剧情 · 这一站有问题.
                if !model.rows.isEmpty {
                    Section {
                        ForEach(model.rows) { row in layerRow(row) }
                    } header: {
                        freeLeftFooter.textCase(nil)
                    }
                } else {
                    Section { EmptyView() } header: { freeLeftFooter.textCase(nil) }
                }
                // MP wave2 play-help.wxml:27-36: the charge sits right under the layer rows.
                if charge != nil {
                    Section { PlayHintChargeSection(charge: $charge) { use($0) } }
                }
                if let teamPool, teamPool.isVisible {
                    Section { TeamPoolHintSection(model: teamPool) }
                }
                if let notice = model.notice {
                    Section {
                        Label { noticeText(notice) } icon: { Image(systemName: PlayHelpLadderPanel.isWaiting(notice) ? "clock" : "exclamationmark.triangle") }
                            .foregroundStyle(PlayHelpLadderPanel.isWaiting(notice) ? CYColor.textSecondary : CYColor.dangerText)
                            .accessibilityIdentifier("playHelp.notice")
                    }
                }
                receiptSection
                if model.showsSkip { skipSection }
                if PlayStageAnalyticsGate.enabled {
                    Section { PlayKitIssueReportMenu(nodeID: analyticsNodeID, kit: analyticsKit) }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(Text("playHelp.title")) // MP play-help.wxml:8
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("nativeGames.done", action: close).accessibilityIdentifier("playHelp.close")
                }
            }
            // Liquid Dark: the hint-cost confirm is the tier-1 floating dialog (std-refs §7).
            .cyRevolutConfirmModal(
                isPresented: confirmLevelShown,
                title: confirmTitle,
                message: confirmMessage,
                primaryTitle: appLocalized("playHelp.view", locale: locale),
                secondaryTitle: appLocalized("playHelp.cancel", locale: locale),
                onPrimary: {
                    let level = confirmLevel
                    confirmLevel = nil
                    guard let level, let row = model.row(level) else { return }
                    // r17 #9: a free ANSWER row confirmed its zero score; it still charges like every free unlock.
                    if row.state == .free, !row.pending { startCharge(row) } else { use(level) }
                },
                onSecondary: { confirmLevel = nil }
            )
            .confirmationDialog(Text("playHelp.skip.title"), isPresented: $confirmSkip, titleVisibility: .visible) {
                Button("playHelp.skip.confirm", role: .destructive) {
                    confirmSkip = false
                    PlayStageAnalytics.track(analytics, .stageSkip, nodeID: analyticsNodeID, kit: analyticsKit)
                    skip()
                }
                .accessibilityIdentifier("playHelp.skip.confirm")
                Button("playHelp.cancel", role: .cancel) { confirmSkip = false }
                    .accessibilityIdentifier("playHelp.skip.cancel")
            } message: {
                Text("playHelp.skip.consequence")
            }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("playHelp.panel")
        .onAppear {
            model.markSavedRequests()
            PlayStageAnalytics.track(analytics, .hintOpen, nodeID: analyticsNodeID, kit: analyticsKit)
        }
        .onChange(of: model.poolTrimGeneration) { _, _ in onPoolTrimmed() }
    }

    private var confirmLevelShown: Binding<Bool> {
        Binding(get: { confirmLevel != nil }, set: { if !$0 { confirmLevel = nil } })
    }

    private var confirmTitle: String {
        guard let level = confirmLevel, let row = model.row(level) else { return appLocalized("nativeGames.hint", locale: locale) }
        return appLocalized(String.LocalizationValue(row.typeLabelKey), locale: locale)
    }

    private var confirmMessage: String {
        guard let level = confirmLevel, let row = model.row(level) else { return "" }
        // r17 #9: the price first when charged; the answer also says this stop scores 0.
        return row.confirmText(locale: locale)
    }

    @ViewBuilder private var freeLeftFooter: some View {
        // MP play-help-panel.js:7: no count from the server shows nothing (unknown is not 0).
        if let left = model.freeLeft, left > 0 {
            Text("playHelp.freeLeft \(left)").accessibilityIdentifier("playHelp.freeLeft")
        }
    }

    private func layerRow(_ row: PlayHelpRow) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { tap(row) } label: {
                LabeledContent {
                    if model.busyLevel == row.level {
                        ProgressView().accessibilityLabel(Text("playHelp.sending"))
                    } else {
                        actionText(row)
                    }
                } label: {
                    Text(LocalizedStringKey(row.typeLabelKey)).foregroundStyle(.primary)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // 重看 on a row whose content is already shown has nothing to show: not an enabled button.
            .disabled(!row.tappable || model.busy || PlayHelpLadderPanel.showsAlready(row))
            .accessibilityIdentifier("playHelp.row.\(row.level)")
            // The facts and the unlocked text stay outside the button, so a disabled row does not dim them.
            Group {
                // r17 #10 ladder v2: level and topic as the server sends them, on a Chinese page.
                if let tag = PlayServerText.shown(row.tag, locale: locale) { Text(verbatim: tag).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("playHelp.tag.\(row.level)") }
                if let content = row.content { contentView(content, type: row.contentType ?? row.type, level: row.level) }
                if let charged = row.chargedPoints, charged > 0 {
                    Group {
                        if let balance = row.balanceAfter { Text("playHelp.charged \(charged) \(balance)") }
                        else { Text("playHelp.chargedOnly \(charged)") }
                    }
                    .font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("playHelp.charged.\(row.level)")
                }
                if let problem = row.problem {
                    problemText(problem).font(.footnote)
                        .foregroundStyle(PlayHelpLadderPanel.isWaiting(problem) ? CYColor.textSecondary : CYColor.dangerText)
                        .accessibilityIdentifier("playHelp.problem.\(row.level)")
                }
            }
        }
        // As on the stop page: VoiceOver reads an unlocked text once, when it arrives.
        .onChange(of: row.content) { old, new in
            guard old == nil, let new, !new.isEmpty, (row.contentType ?? row.type) != "IMAGE" else { return }
            AccessibilityNotification.Announcement(new).post()
        }
    }

    @ViewBuilder private func contentView(_ content: String, type: String, level: Int) -> some View {
        if type == "IMAGE" {
            PlayKitArtwork(source: content, approvedHosts: approvedArtworkHosts)
                .accessibilityLabel(Text("playHelp.type.image"))
                .accessibilityIdentifier("playHelp.content.\(level)")
        } else {
            Text(verbatim: content)
                .font(type == "LETTER" || type == "DIGIT" ? .title.bold() : .body)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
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

    @ViewBuilder private func problemText(_ problem: PlayHelpRow.Problem) -> some View {
        switch problem {
        case .pending: Text("playHelp.pending")
        case .pendingNote(let message): PlayServerReason.sentence(message, locale: locale).map { Text(verbatim: $0) } ?? Text("playHelp.pending")
        case .insufficient: Text("playHelp.insufficient")
        case .refused(let message):
            if let message = PlayServerReason.sentence(message, locale: locale) { Text(verbatim: message) } else { Text("playHelp.refused") }
        }
    }

    @ViewBuilder private func noticeText(_ notice: PlayHelpLadderModel.Notice) -> some View {
        switch notice {
        case .storageUnavailable: Text("playHelp.storageUnavailable")
        case .saveFailed: Text("playHelp.saveFailed")
        case .pending: Text("playHelp.pending")
        case .pendingNote(let message): PlayServerReason.sentence(message, locale: locale).map { Text(verbatim: $0) } ?? Text("playHelp.pending")
        case .refused(let message):
            if let message = PlayServerReason.sentence(message, locale: locale) { Text(verbatim: message) } else { Text("playHelp.skip.refused") }
        }
    }

    private var skipSection: some View {
        Section {
            Button(role: .destructive) {
                if model.skipPending { skip() } else { confirmSkip = true }
            } label: {
                LabeledContent {
                    if model.skipPending { Text("playHelp.keepChecking") }
                } label: {
                    Text("playHelp.skip").foregroundStyle(CYColor.dangerText)
                }
            }
            .disabled(model.busy)
            .accessibilityIdentifier("playHelp.skip")
        }
    }

    private var receiptSection: some View {
        Section {
            DisclosureGroup(isExpanded: Binding(get: { model.receiptOpen }, set: { _ in Task { await model.toggleReceipt() } })) {
                if model.receiptUnavailable {
                    PlayHelpReceiptFailure(model: model)
                } else if let lines = model.receipt {
                    PlayHelpReceiptLines(lines: lines)
                } else {
                    CYLoadingState("playHelp.receipt.loading")
                }
            } label: {
                Text("playHelp.receipt")
            }
            .accessibilityIdentifier("playHelp.receipt")
        }
    }

    private func tap(_ row: PlayHelpRow) {
        guard row.tappable, !model.busy else { return }
        // MP play-help-panel.js:268 (L02-078): 「重看」 on a row that already shows its content sends nothing.
        if PlayHelpLadderPanel.showsAlready(row) { return }
        // r17 #9, as on the stop page: the answer first says "this stop scores 0", also when it is free.
        if row.state == .free, !row.pending, row.isAnswer { confirmLevel = row.level; return }
        // MP wave2 play-help-panel.js:274-281: a free first unlock charges first; a paid one confirms its cost.
        if row.state == .free, !row.pending { startCharge(row); return }
        if row.needsConfirmation { confirmLevel = row.level } else { Task { await model.use(row.level) } }
    }

    private func startCharge(_ row: PlayHelpRow) {
        charge = PlayHintCharge(row: row, challenge: row.hintChallenge ?? model.hintChallenge)
    }

    private func use(_ level: Int) {
        Task {
            await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/play/help/use"]
            ) {
                await model.use(level)
            }
        }
    }

    private func skip() {
        Task {
            await SessionOfflineSyncModel.shared.performWriteOptIn(
                environmentSession: offlineWriteSession.session,
                routes: ["/api/play/help/skip"]
            ) {
                await model.skip()
            }
        }
    }
}
