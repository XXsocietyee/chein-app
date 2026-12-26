import SwiftUI

@MainActor struct PlayPreferenceView: View {
    @Bindable var model: PlayPreferenceCoordinator
    var onFinished: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var useExisting = true
    @State private var selectedTagID = 0
    @State private var review: PlayPreferenceReview?
    @State private var confirm = false
    @State private var tagConfirm = false
    @State private var tagSheetShow = false
    @State private var correctedValue = ""
    @State private var error: PlayExperienceError?
    /// Mini-program shows one calibration question at a time; a server tiebreak jumps to the new last step.
    @State private var stepIndex = 0
    @State private var pickFirst = false
    /// A finished read with no steps, no earlier choice to reuse and no result: nothing to ask.
    static func nothingToAsk(_ model: PlayPreferenceCoordinator) -> Bool {
        model.phase == "ready" && model.steps.isEmpty && model.inheritedTags.isEmpty && model.submission == nil
    }

    @ViewBuilder var body: some View {
        if !model.hasCurrentReadLifetime { Text("playMode.recoveryBlocked") }
        else { currentContent }
    }
    private var currentContent: some View {
        List {
            Section {
                PlayReadPhaseRow(phase: model.phase)
                if let issue = model.issue ?? error { PlayExperienceIssueView(issue: issue) }
                // mp-states r3 (MP cy-inline-error · 重试): the retry sits with the failure, not as a loose row at the list end.
                // An expired session keeps the issue's own 登录 action instead.
                if (model.phase == "failed" && model.issue != .unauthorized) || model.phase == "idle" {
                    Button("action.retry", systemImage: "arrow.clockwise") { Task { await model.load() } }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("playx.preference.retry")
                }
                if model.phase == "unknown" {
                    Text("playx.unknown.body")
                    CYPillButton("playx.reconcile", style: .secondary) { Task { await model.load() } }.listRowBackground(Color.clear)
                    if model.canRetryExact { Button("playx.retryExact") { Task { await model.retryExact() } } }
                }
            }
            if let submission = model.submission, !submission.needsTiebreak {
                Section("playx.preference.result") {
                    if let title = submission.evaluation["title"].text { Text(verbatim: title).cyText(.cardTitle) }
                    if let body = submission.evaluation["body"].text { Text(verbatim: body) }
                    if let next = submission.evaluation["nextStep"].text, !next.isEmpty { Text(verbatim: next) }
                    if let days = submission.evaluation["nextStepDays"].tolerantInteger { LabeledContent("playx.preference.days") { Text(verbatim: String(days)) } }
                }
                PlayRewardSection(reward: submission.progress)
                // Without the purpose and the recipient there is nothing to agree to, so nothing is asked.
                if let tag = model.pendingTag, tag.status == 1 || submission.canDiscloseTag {
                    // MP index.wxml `.pref-consent`: 保存为我的主题标签？ · value · purpose · 传给：… · 保存后仍可在完局页随时撤回。
                    Section("playx.preference.saveTagAsk") {
                        Text(verbatim: tag.value).cyText(.cardTitle)
                        if let purpose = submission.disclosure["purpose"].text { Text(verbatim: purpose).cyText(.bodyCompact) }
                        if let recipient = submission.disclosure["recipientLabel"].text { Text("playx.preference.sendTo \(recipient)").cyText(.bodyCompact) }
                        if submission.disclosure["revocable"].bool == true { Text("playx.preference.revocable").cyText(.meta).foregroundStyle(.secondary) }
                        if tag.status == 1 { CYStatusChip("playx.preference.confirmedShort", systemImage: "checkmark.seal") }
                        else { Button("playx.preference.saveTag") { correctedValue = ""; tagConfirm = true }.disabled(model.phase != "completed") }
                        if submission.canDiscloseTag, submission.availableTagValues.count >= 2 {
                            // G8 tools_popups #24 (MP index.wxml:1328): one entry 结果不准？改一下标签档位 opens 改成哪个结果;
                            // the option sheet is the only path (no second inline picker).
                            Button {
                                tagSheetShow = true
                            } label: {
                                Text("playx.preference.correctAsk")
                            }
                            .disabled(model.phase != "completed")
                            .accessibilityIdentifier("playx.preference.tagSheetButton")
                        }
                    }
                }
            } else if model.phase == "completed" { Section { Text("playx.preference.completedNoResult") } }
            else if !model.steps.isEmpty || !model.inheritedTags.isEmpty {
                if !model.inheritedTags.isEmpty && useExisting {
                    // MP `.pref-inherit`: 已沿用上一站选择 / 沿用你确认过的条件 / 沿用，直接生成本站建议 / 情况变了，现场重新答.
                    Section("playx.preference.inheritEyebrow") {
                        Text("playx.preference.inheritTitle").cyText(.cardTitle)
                        Picker("playx.preference.tag", selection: $selectedTagID) {
                            Text("playx.choose").tag(0)
                            ForEach(model.inheritedTags) { tag in Text(verbatim: tag.value).tag(tag.id) }
                        }
                        Button("playx.preference.reuseGenerate") { prepare(reuse: selectedTagID) }.disabled(selectedTagID <= 0 || model.phase != "ready")
                        if !model.steps.isEmpty { Button("playx.preference.answerAgain") { useExisting = false }.disabled(model.phase != "ready") }
                    }
                } else {
                    let index = min(stepIndex, max(0, model.steps.count - 1))
                    if model.steps.indices.contains(index) {
                        let step = model.steps[index]
                        Section {
                            // Mini-program calibration header: "装机校准 i / n", question, then option cards.
                            Text("playx.preference.stepCount \(index + 1) \(model.steps.count)")
                                .cyText(.meta).monospacedDigit().foregroundStyle(.secondary)
                                .accessibilityLabel(Text("playx.preference.stepCount.a11y \(index + 1) \(model.steps.count)"))
                            Text(verbatim: step.title).cyText(.cardTitle)
                            if step.type == "discard" { Text("playx.preference.discard").cyText(.meta).foregroundStyle(.secondary) }
                            VStack(spacing: CYSpacing.sm) {
                                ForEach(step.options) { option in
                                    let on = model.choices[step.id] == option.id
                                    Button { model.select(stepID: step.id, optionID: option.id); pickFirst = false } label: {
                                        HStack {
                                            Text(verbatim: option.text).cyText(.body).foregroundStyle(Color.primary)
                                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                            Spacer(minLength: CYSpacing.sm)
                                            if on { Image(systemName: "checkmark.circle").accessibilityHidden(true) }
                                        }
                                        .padding(.horizontal, CYSpacing.lg).padding(.vertical, CYSpacing.sm).frame(minHeight: 52)
                                        .background(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous).fill(on ? CYColor.bgRaised : Color.clear))
                                        .overlay(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous).strokeBorder(on ? Color.primary.opacity(0.8) : CYNight.glassEdgeTop))
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityAddTraits(on ? .isSelected : [])
                                    .accessibilityIdentifier("playx.preference.option.\(step.id).\(option.id)")
                                }
                            }
                            .disabled(model.phase != "ready")
                            .accessibilityIdentifier("playx.preference.step.\(step.id)")
                            if pickFirst {
                                Text("playx.preference.pickFirst").cyText(.meta).foregroundStyle(CYColor.dangerText)
                                    .accessibilityIdentifier("playx.preference.pickFirst")
                            }
                        }
                        .id(step.id)
                        let last = index >= model.steps.count - 1
                        CYPillButton(last ? "playx.preference.generate" : "playx.preference.next") {
                            guard model.choices[step.id] != nil else { pickFirst = true; return }
                            pickFirst = false
                            if last { prepare(reuse: nil) } else { stepIndex = index + 1 }
                        }
                        .listRowBackground(Color.clear).disabled(model.phase != "ready")
                        .accessibilityIdentifier(last ? "playx.preference.review" : "playx.preference.next")
                    }
                }
            }
            if model.phase == "completed" { CYPillButton("playx.preference.done") { dismiss() }.listRowBackground(Color.clear) }
        }.cyGroupedSurface().privacySensitive().navigationTitle("playx.preference.title").navigationBarTitleDisplayMode(.inline).accessibilityIdentifier("playx.preference.view")
            .task { await model.load() }
            // No steps from the server: there is no questionnaire to draw; back to the stop, where its row is gone too.
            .onChange(of: Self.nothingToAsk(model)) { _, empty in if empty { dismiss() } }
            .onChange(of: model.steps.count) { old, new in
                // A tiebreak step appended by the server is answered next; a reload starts over.
                stepIndex = new > old && old > 0 ? new - 1 : min(stepIndex, max(0, new - 1))
                pickFirst = false
            }
            .cyModalConfirm(
                isPresented: confirm,
                title: appLocalized("playx.review", locale: locale),
                message: appLocalized(String.LocalizationValue(stringLiteral: review?.reusedTagCode == nil ? "playx.preference.submitNotice" : "playx.preference.reuseNotice"), locale: locale),
                cancelTitle: appLocalized("playx.cancel", locale: locale),
                confirmTitle: appLocalized("playx.submit", locale: locale),
                onCancel: { confirm = false; model.cancelReview(); review = nil },
                onConfirm: {
                    confirm = false
                    if let review { Task { await model.submit(review); self.review = nil; useExisting = false } }
                }
            )
            .cyModalConfirm(
                isPresented: tagConfirm,
                title: appLocalized("playx.preference.tag", locale: locale),
                message: tagConfirmMessage,
                cancelTitle: appLocalized("playx.cancel", locale: locale),
                confirmTitle: appLocalized("playx.submit", locale: locale),
                onCancel: { tagConfirm = false },
                onConfirm: {
                    tagConfirm = false
                    Task { await model.writeTag(correctedValue: correctedValue.isEmpty ? nil : correctedValue) }
                }
            )
            .cyOptionSheetDialog(isPresented: $tagSheetShow) {
                CYOptionSheet(
                    title: PlayCloseCopy.text("改成哪个结果", "Select outcome tag", locale),
                    items: (model.submission?.availableTagValues ?? []).map {
                        CYOptionSheetItem(id: $0, title: $0)
                    },
                    selectedID: correctedValue.isEmpty ? nil : correctedValue,
                    closeIdentifier: "playx.preference.tagSheet.close",
                    onSelect: { value in
                        tagSheetShow = false
                        // The current value is no correction: nothing to review.
                        guard value != model.pendingTag?.value else { return }
                        correctedValue = value
                        tagConfirm = true
                    },
                    onClose: { tagSheetShow = false }
                )
                .cyDomainSheet(detents: [.half])
            }
            .onDisappear { model.cancelReview(); review = nil; onFinished() }
    }
    /// What is saved, for what and to whom: the value the player picked, else the one on screen.
    private var tagConfirmMessage: String {
        guard let value = correctedValue.isEmpty ? model.pendingTag?.value : correctedValue,
              let disclosure = model.submission?.disclosure,
              let recipient = disclosure["recipientLabel"].text, let purpose = disclosure["purpose"].text else { return "" }
        return [value, purpose, appLocalized("playx.preference.sendTo \(recipient)", locale: locale)].joined(separator: "\n")
    }
    private func prepare(reuse: Int?) {
        do { review = try model.review(reuseTagID: reuse); confirm = true; error = nil }
        catch { self.error = .invalidAction }
    }
}

/// Loading as a placeholder, and only the states a player has to know about: "ready" and "not started" say nothing,
/// and a failure has its own line.
struct PlayReadPhaseRow: View {
    let phase: String
    static func isSilent(_ phase: String) -> Bool { ["idle", "ready", "reviewing", "failed"].contains(phase) }
    var body: some View {
        if phase == "loading" { CYSkeleton(label: "playx.loading") }
        else if !Self.isSilent(phase) { PlayRuntimePhaseText(phase: phase) }
    }
}

@MainActor struct PlayOperatingSummaryView: View {
    @Bindable var model: PlayOperatingSummaryCoordinator
    @State private var sourceIsCurrent: @MainActor () -> Bool
    init(model: PlayOperatingSummaryCoordinator, sourceIsCurrent: @escaping @MainActor () -> Bool = { false }) {
        self.model = model
        // Preserve the entry read fence for this destination lifetime, even if the host rebuilds.
        _sourceIsCurrent = State(initialValue: sourceIsCurrent)
    }
    @StateObject private var presentation = PlayOperatingSummaryPresentation()
    @State private var confirm = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    private struct ReadID: Equatable { let active: Bool; let current: Bool }
    var body: some View {
        Group {
            if scenePhase != .active { Color.clear }
            else if !sourceIsCurrent() { PlayExperienceIssueView(issue: .staleSession) }
            else { currentContent }
        }
        .privacySensitive().navigationTitle("playx.os.title").navigationBarTitleDisplayMode(.inline).accessibilityIdentifier("playx.os.view")
        .task(id: ReadID(active: scenePhase == .active, current: sourceIsCurrent())) {
            guard scenePhase == .active, sourceIsCurrent() else { presentation.retire(); return }
            presentation.activate()
            await presentation.load(model: model, current: sourceIsCurrent)
        }
        .onDisappear { confirm = false; presentation.retire() }
        .onChange(of: scenePhase) { _, next in
            if next != .active { confirm = false; presentation.retire() }
        }
        .onChange(of: sourceIsCurrent()) { _, current in
            if !current { confirm = false; presentation.retire() }
        }
        .onChange(of: presentation.review) { _, value in if value == nil { confirm = false } }
        .onChange(of: model.phase) { _, phase in
            if phase != "ready" { confirm = false; presentation.cancelRevocation() }
        }
        .cyModalConfirm(
            isPresented: confirm,
            title: appLocalized("playx.os.revoke", locale: locale),
            message: appLocalized("playx.os.revokeNotice", locale: locale),
            cancelTitle: appLocalized("playx.cancel", locale: locale),
            confirmTitle: appLocalized("playx.os.revoke", locale: locale),
            isDestructive: true,
            onCancel: { confirm = false; presentation.cancelRevocation() },
            onConfirm: {
                confirm = false
                if let review = presentation.review {
                    Task { await presentation.revoke(review, model: model, current: sourceIsCurrent) }
                }
            }
        )
    }
    private var currentContent: some View {
        List {
            Section {
                Text("playx.os.private").cyText(.meta).accessibilityIdentifier("playx.os.private")
                if presentation.loading { CYSkeleton(label: "playx.loading") } else { PlayReadPhaseRow(phase: model.phase) }
                if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
                CYPillButton("playx.refresh", style: .secondary) {
                    Task { await presentation.load(model: model, current: sourceIsCurrent) }
                }.listRowBackground(Color.clear).disabled(presentation.loading || model.phase == "submitting")
                if !model.unresolvedTagIDs.isEmpty { Text("playx.unknown.body") }
            }
            if let summary = presentation.displayedSummary(model: model, current: sourceIsCurrent) {
                if let edition = summary.edition { Section { Text(verbatim: edition) } }
                if summary.isEmpty { CYEmptyState(systemImage: "tag", "playx.os.empty").listRowBackground(Color.clear) }
                if !summary.tags.isEmpty {
                    Section("playx.os.tags") {
                        ForEach(summary.tags) { tag in
                            VStack(alignment: .leading) {
                                Text(verbatim: tag.value).accessibilityIdentifier("playx.os.tag.\(tag.id)")
                                if tag.revoked { Text("playx.os.revoked").cyText(.meta) }
                                else { Button("playx.os.revoke", role: .destructive) {
                                        presentation.prepareRevocation(tagID: tag.id, model: model, current: sourceIsCurrent)
                                        confirm = presentation.review != nil
                                    }.disabled(model.phase != "ready")
                                     .disabled(presentation.loading || !model.unresolvedTagIDs.isEmpty)
                                }
                            }
                        }
                    }
                }
                ForEach(Array(summary.cards.enumerated()), id: \.offset) { _, card in
                    Section { if !card.title.isEmpty { Text(verbatim: card.title).cyText(.cardTitle) }; if !card.body.isEmpty { Text(verbatim: card.body) } }
                }
                if !summary.anchors.isEmpty {
                    Section("playx.os.anchors") {
                        PlayPreferenceOriginalAnchorMap(anchors: summary.anchors)
                        ForEach(Array(summary.anchors.enumerated()), id: \.offset) { _, anchor in
                            if anchor.name.isEmpty { Text("playRoute.unnamedStop") } else { Text(verbatim: anchor.name) }
                        }
                    }
                }
                if !summary.actions7Days.isEmpty { Section("playx.os.week") { ForEach(Array(summary.actions7Days.enumerated()), id: \.offset) { _, action in Text(verbatim: action) } } }
                if !summary.actions30Days.isEmpty { Section("playx.os.month") { ForEach(Array(summary.actions30Days.enumerated()), id: \.offset) { _, action in Text(verbatim: action) } } }
            }
        }.cyGroupedSurface()
    }
}
