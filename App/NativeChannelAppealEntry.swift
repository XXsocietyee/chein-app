import SwiftUI

@MainActor struct NativeChannelAppealEntry: View {
    @Bindable var flow: NativeChannelAppealFlow
    @State private var explanation = ""
    @State private var retryConfirmation = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    private var explanationCount: Int { explanation.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count }
    private var validExplanation: Bool { explanationCount > 0 && explanationCount <= 500 }
    private var reading: Bool { flow.state == .loading || flow.state == .submitting || flow.readingCurrent }
    private var hasAvailableOperation: Bool { flow.canSubmit || flow.canSupplement || flow.canWithdraw }
    private func tableText(_ key: String) -> String {
        Bundle.main.localizedString(forKey: key, value: nil, table: "NativeChannelAppealDetails")
    }
    private var explanationErrorMessage: String? {
        explanationCount > 500 ? tableText("input.tooLong") : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if flow.isCurrent {
                    progressSection
                    if flow.journalUnavailable {
                        appealCard {
                            Label { Text("recovery.journalUnavailable", tableName: "NativeChannelAppealDetails") } icon: { Image(systemName: "externaldrive.badge.exclamationmark") }
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.danger)
                                .accessibilityIdentifier("channel.appeal.journalUnavailable")
                        }
                    }
                    if flow.hasPending {
                        pendingSection
                    } else if flow.state == .reviewing {
                        reviewingSection
                    } else if hasAvailableOperation {
                        inputSection
                        secondaryOperationButtons
                    }
                    actionFactsSection
                    appealDetailsSection
                } else if flow.state == .idle {
                    CYGroupedSectionCard {
                        CYSkeleton(variant: .row, labelText: Text("progress.reading", tableName: "NativeChannelAppealDetails"))
                    }
                } else {
                    CYGroupedSectionCard {
                        RouteUnavailableState(identifier: "channel.appeal.unavailable", title: Text("session.unavailable", tableName: "NativeChannelAppealDetails"))
                    }
                }
            }
            .padding(.vertical, CYDS.Space.x4)
        }
        .scrollDismissesKeyboard(.interactively)
        .socialLiquidCanvas()
        .cyFloatingPrimary {
            floatingPrimaryAction
        }
        .themeDomain(.player)
        .preferredColorScheme(.dark)
        .cyTransparentEdgeNav()
        .cyText(.body)
        .foregroundStyle(CYDS.Tone.text)
        .navigationTitle(Text("entry.title", tableName: "NativeChannelAppealDetails"))
        .navigationBarTitleDisplayMode(.inline)
        // Pull to refresh replaces the refresh row; the same read-only refresh runs.
        .refreshable { if flow.isCurrent, !reading { await flow.refresh() } }
        .accessibilityAction(named: Text("refresh.action", tableName: "NativeChannelAppealDetails")) { if flow.isCurrent, !reading { Task { await flow.refresh() } } }
        .task { await flow.activate() }
        .onDisappear { retryConfirmation = false; flow.deactivate() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await flow.activate() } }
            else { retryConfirmation = false; flow.deactivate() }
        }
        // Liquid Dark (std-refs §7): the non-destructive retry confirm is the tier-1 floating dialog.
        .cyFloatingDialog(isPresented: $retryConfirmation) {
            CYFloatingDialog(
                systemImage: "arrow.clockwise",
                verbatimTitle: appealText("retry.confirmation"),
                verbatimPrimary: appealText("retry.confirm"),
                verbatimSecondary: appealText("action.cancel"),
                onPrimary: {
                    retryConfirmation = false
                    Task { await flow.retryOriginal() }
                },
                onSecondary: { retryConfirmation = false }
            )
        }
        .privacySensitive()
    }

    /// Copy from the appeal table in the app's chosen language (the floating dialog takes resolved strings).
    private func appealText(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(key), table: "NativeChannelAppealDetails", locale: locale))
    }

    @ViewBuilder private var floatingPrimaryAction: some View {
        if flow.isCurrent && !flow.hasPending {
            if flow.state == .reviewing {
                Button { Task { await flow.confirm() } } label: {
                    Text("review.confirm", tableName: "NativeChannelAppealDetails").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary, fullWidth: true))
            } else if hasAvailableOperation {
                if flow.canSubmit {
                    Button { _ = flow.prepare(.submit, text: explanation) } label: {
                        Text("action.submit", tableName: "NativeChannelAppealDetails").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary, fullWidth: true))
                    .disabled(!validExplanation)
                }
            }
        }
    }

    private var pendingSection: some View {
        appealCard {
            Label { Text("recovery.pending", tableName: "NativeChannelAppealDetails") } icon: { Image(systemName: "clock.arrow.circlepath") }
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
            Text("recovery.explanation", tableName: "NativeChannelAppealDetails")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
            if let requestID = flow.requestID {
                LabeledContent { Text(verbatim: requestID).textSelection(.enabled) } label: { Text("recovery.requestID", tableName: "NativeChannelAppealDetails") }
            }
            if flow.canRecover {
                Button { Task { await flow.refresh() } } label: {
                    Text("recovery.readOriginal", tableName: "NativeChannelAppealDetails").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary, fullWidth: true))
            }
            if flow.canRetry {
                Button { retryConfirmation = true } label: {
                    Text("recovery.reviewRetry", tableName: "NativeChannelAppealDetails").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary, fullWidth: true))
            }
        } header: {
            Text("recovery.title", tableName: "NativeChannelAppealDetails")
        }
    }

    private var reviewingSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            appealCard {
                Text(LocalizedStringKey(NativeChannelAppealPresentation.operationTitleKey(flow.reviewedOperation)), tableName: "NativeChannelAppealDetails")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Text(verbatim: flow.reviewedText)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .textSelection(.enabled)
            } header: {
                Text("review.title", tableName: "NativeChannelAppealDetails")
            }
            Button(role: .cancel) { flow.cancelReview() } label: {
                Text("action.cancel", tableName: "NativeChannelAppealDetails").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.secondary, fullWidth: true))
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("input.title", tableName: "NativeChannelAppealDetails")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x1)
            CYRevolutTextArea(
                label: tableText("input.title"),
                text: $explanation,
                placeholder: tableText("input.placeholder"),
                errorMessage: explanationErrorMessage,
                minHeight: 132
            )
            .accessibilityHint(Text("input.placeholder", tableName: "NativeChannelAppealDetails"))
            .accessibilityIdentifier("channel.appeal.explanation")
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            if explanationCount > 500 {
                                Text("input.tooLong", tableName: "NativeChannelAppealDetails")
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.danger)
                            }
                HStack {
                    Text("input.limit", tableName: "NativeChannelAppealDetails")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                    Spacer(minLength: CYDS.Space.x2)
                    Text(verbatim: "\(explanationCount)/500")
                        .cyText(.caption)
                        .monospacedDigit()
                        .foregroundStyle(explanationCount > 500 ? CYDS.Tone.danger : CYDS.Tone.text3)
                }
                Text("input.explanation", tableName: "NativeChannelAppealDetails")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                if explanationCount == 0 {
                    Text("input.required", tableName: "NativeChannelAppealDetails")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                }
            }
            .padding(.horizontal, CYDS.Space.x1)
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    @ViewBuilder private var secondaryOperationButtons: some View {
        if flow.canSupplement || flow.canWithdraw {
            VStack(spacing: CYDS.Space.x3) {
                if flow.canSupplement {
                    Button { _ = flow.prepare(.evidence, text: explanation) } label: {
                        Text("action.evidence", tableName: "NativeChannelAppealDetails").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.secondary, fullWidth: true))
                    .disabled(!validExplanation)
                }
                if flow.canWithdraw {
                    Button(role: .destructive) { _ = flow.prepare(.withdraw, text: explanation) } label: {
                        Text("action.withdraw", tableName: "NativeChannelAppealDetails").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.destructive, fullWidth: true))
                    .disabled(!validExplanation)
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }

    private var progressSection: some View {
        appealCard {
            if !flow.appealStatus.isEmpty {
                Text(LocalizedStringKey(NativeChannelAppealPresentation.statusTitleKey(flow.appealStatus)), tableName: "NativeChannelAppealDetails")
                    .cyText(.cardTitle).accessibilityAddTraits(.isHeader)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityIdentifier("channel.appeal.currentStatus")
                LabeledContent { Text(verbatim: flow.appealStatus).textSelection(.enabled) } label: { Text("progress.serverStatus", tableName: "NativeChannelAppealDetails") }
            }
            if reading {
                HStack(alignment: .top, spacing: CYDS.Space.x3) {
                    ProgressView()
                    Text(flow.state == .submitting ? "progress.submitting" : "progress.reading", tableName: "NativeChannelAppealDetails")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                }.accessibilityElement(children: .combine)
            }
            LabeledContent { Text(verbatim: flow.notice.actionID).textSelection(.enabled) } label: { Text("progress.actionID", tableName: "NativeChannelAppealDetails") }
            if !flow.actionReason.isEmpty { Text(verbatim: flow.actionReason) }
            if !flow.deadline.isEmpty { LabeledContent { Text(verbatim: flow.deadline) } label: { Text("progress.deadline", tableName: "NativeChannelAppealDetails") } }
            if !flow.decisionReason.isEmpty { Text(verbatim: flow.decisionReason).textSelection(.enabled) }
            if flow.state == .applied {
                Label { Text("result.confirmed", tableName: "NativeChannelAppealDetails") } icon: { Image(systemName: "checkmark.circle") }
                    .foregroundStyle(CYDS.Tone.success)
                Text("result.acceptedNotReversed", tableName: "NativeChannelAppealDetails").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                Text("result.currentSeparate", tableName: "NativeChannelAppealDetails").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
            }
            if flow.currentReadFailed {
                Text("progress.currentReadFailed", tableName: "NativeChannelAppealDetails")
                    .foregroundStyle(CYDS.Tone.danger)
            }
            if flow.locatorUnavailable {
                Text("locator.unavailable", tableName: "NativeChannelAppealDetails").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
            }
            if flow.state == .unavailable {
                Text("source.unavailable", tableName: "NativeChannelAppealDetails")
                    .foregroundStyle(CYDS.Tone.text2)
            }
            if ["UPHELD", "REVERSED", "WITHDRAWN"].contains(flow.appealStatus) {
                Text("status.closed", tableName: "NativeChannelAppealDetails").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
            }
            Text("refresh.readOnly", tableName: "NativeChannelAppealDetails").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
        } header: {
            Text("progress.title", tableName: "NativeChannelAppealDetails")
        }
    }

    @ViewBuilder private var appealDetailsSection: some View {
        if let details = flow.appealDetails {
            appealCard {
                originalFact("reason", details.reason)
                originalFact("submittedAt", details.submittedAt)
                originalFact("decidedAt", details.decidedAt)
                originalFact("withdrawnAt", details.withdrawnAt)
                originalFact("dueAt", details.dueAt)
                originalFact("slaDueAt", details.slaDueAt)
                if [details.reason, details.submittedAt, details.decidedAt, details.withdrawnAt, details.dueAt, details.slaDueAt].contains(where: { $0 == nil }) {
                    Text("unknown", tableName: "NativeChannelAppealDetails").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                }
            } header: {
                Text("facts", tableName: "NativeChannelAppealDetails")
            }
            appealCard {
                if let count = details.evidenceCount {
                    LabeledContent { Text(verbatim: String(count)) } label: { Text("evidenceCount", tableName: "NativeChannelAppealDetails") }
                }
                ForEach(details.evidence) { item in
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text(item.supplement ? "supplement" : "originalEvidence", tableName: "NativeChannelAppealDetails")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                        if let text = item.text { Text(verbatim: text).textSelection(.enabled) }
                        if !item.messageIDs.isEmpty {
                            LabeledContent { Text(verbatim: String(item.messageIDs.count)) } label: { Text("messageReferences", tableName: "NativeChannelAppealDetails") }
                        }
                        if let count = item.attachmentCount {
                            LabeledContent { Text(verbatim: String(count)) } label: { Text("attachmentReferences", tableName: "NativeChannelAppealDetails") }
                        }
                        if !item.messageIDs.isEmpty || item.attachmentCount != nil {
                            Text("attachmentsNotOpened", tableName: "NativeChannelAppealDetails").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                        }
                        if item.text == nil && item.messageIDs.isEmpty && item.attachmentCount == nil {
                            Text(verbatim: "—").accessibilityHidden(true)
                            Text("unsupportedEvidence", tableName: "NativeChannelAppealDetails").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                }
                if details.evidenceUnavailable { Text("evidenceUnavailable", tableName: "NativeChannelAppealDetails") }
                if details.evidence.isEmpty && !details.evidenceUnavailable { Text("noTextEvidence", tableName: "NativeChannelAppealDetails").foregroundStyle(CYDS.Tone.text2) }
            } header: {
                Text("materials", tableName: "NativeChannelAppealDetails")
            }
            appealCard {
                ForEach(details.timeline) { item in
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        if let event = item.event { Text(verbatim: event).cyText(.bodyMedium) }
                        LabeledContent { Text(verbatim: item.at ?? "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: item.at)) } label: { Text("eventAt", tableName: "NativeChannelAppealDetails") }
                            .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                        if let reason = item.reason { Text(verbatim: reason) }
                    }
                }
                if details.timelineUnavailable { Text("timelineUnavailable", tableName: "NativeChannelAppealDetails") }
                else if details.timeline.isEmpty { Text("noTimeline", tableName: "NativeChannelAppealDetails").foregroundStyle(CYDS.Tone.text2) }
            } header: {
                Text("timeline", tableName: "NativeChannelAppealDetails")
            }
        }
    }

    private func originalFact(_ key: String, _ value: String?) -> some View {
        LabeledContent {
            Text(verbatim: value ?? "—").textSelection(.enabled).accessibilityLabel(PageTemplateVoiceOver.spoken(optional: value))
        } label: { Text(LocalizedStringKey(key), tableName: "NativeChannelAppealDetails") }
    }

    @ViewBuilder private var actionFactsSection: some View {
        if let facts = flow.actionFacts {
            appealCard {
                fact("channel.actionFacts.type", facts.type)
                fact("channel.actionFacts.status", facts.status)
                fact("channel.actionFacts.reasonCode", facts.reasonCode)
                fact("channel.actionFacts.scopeType", facts.scopeType)
                fact("channel.actionFacts.scopeID", facts.scopeID)
                fact("channel.actionFacts.startsAt", facts.startsAt)
                fact("channel.actionFacts.expiresAt", facts.expiresAt)
                fact("channel.actionFacts.durationSeconds", facts.durationSeconds.map { String($0) })
                Text("channel.actionFacts.noTrustedCountdown", tableName: "NativeChannelAppealDetails").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                if [facts.type, facts.status, facts.reasonCode, facts.scopeType, facts.scopeID, facts.startsAt, facts.expiresAt].contains(where: { $0 == nil }) || facts.durationSeconds == nil {
                    Text("channel.actionFacts.unknown", tableName: "NativeChannelAppealDetails").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                }
            } header: {
                Text("channel.actionFacts.title", tableName: "NativeChannelAppealDetails")
            }
        } else if flow.actionFactsUnavailable {
            appealCard {
                Text("channel.actionFacts.unavailable", tableName: "NativeChannelAppealDetails")
            } header: {
                Text("channel.actionFacts.title", tableName: "NativeChannelAppealDetails")
            }
        }
    }

    private func fact(_ key: String, _ value: String?) -> some View {
        LabeledContent {
            Text(verbatim: value ?? "—").textSelection(.enabled).accessibilityLabel(PageTemplateVoiceOver.spoken(optional: value))
        } label: { Text(LocalizedStringKey(key), tableName: "NativeChannelAppealDetails") }
    }

    private func appealCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private func appealCard<Content: View, Header: View>(
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Header
    ) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            header()
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x1)
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }
}

// Presentation keys only. Server values and request identity are never translated.
@MainActor enum NativeChannelAppealPresentation {
    static func operationTitleKey(_ operation: NativeChannelAppealFlow.Operation?) -> String {
        switch operation {
        case .submit: "operation.submit"
        case .evidence: "operation.evidence"
        case .withdraw: "operation.withdraw"
        case nil: "operation.original"
        }
    }
    static func statusTitleKey(_ status: String) -> String {
        switch status {
        case "PENDING": "status.PENDING"
        case "REVIEWING": "status.REVIEWING"
        case "UPHELD": "status.UPHELD"
        case "REVERSED": "status.REVERSED"
        case "WITHDRAWN": "status.WITHDRAWN"
        default: "status.unknown"
        }
    }
}
