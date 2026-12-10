import SwiftUI

struct MerchantBusinessEditorContext: Identifiable {
    let id = UUID()
    enum Kind {
        case note(MerchantCustomerID, corrects: Int?), tag([MerchantCustomerID]), aftercare(MerchantBusinessRecord)
        case review(MerchantBusinessRecord, MerchantReviewReplyAction), invite, role(MerchantBusinessRecord), removeOperator(MerchantBusinessRecord), revokeInvite(MerchantBusinessRecord)
    }
    let kind: Kind
    /// pq-merchant 12-10: the aftercare respond editor draws its own floating card (MP detail/index.wxml cy-sheet).
    var isAftercareResponse: Bool { if case .aftercare = kind { return true }; return false }
}
@MainActor struct MerchantBusinessEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.merchantAftercareEvidenceDependencies) private var evidenceDependencies
    let context: MerchantBusinessEditorContext
    let snapshot: MerchantBusinessSnapshot?
    var noteDrafts: MerchantCustomerNoteDraft? = nil
    var reviewInitialContent: String? = nil
    var aftercareInitialDraft: MerchantAftercareEvidenceDraft? = nil
    var aftercareEvidenceOwner: (() -> MerchantAftercareEvidenceOwner?)? = nil
    var onUnchangedRole: ((MerchantOperatorRoleNoChange) -> Bool)? = nil
    let onReview: (MerchantBusinessMutation) -> Void
    @State private var noteDraftContextID: UUID?
    @State private var confirmClearNote = false
    @State private var content = ""
    @State private var reviewContentContextID: UUID?
    @State private var aftercareDraftContextID: UUID?
    @State private var name = ""
    @State private var color = MerchantCustomerBatchTag.defaultColor
    @State private var role = ""
    @State private var decision: MerchantAftercareDecision = .agree
    @State private var evidence = ""
    @State private var issue: String?
    @State private var noteCorrectionCancelled = false
    @State private var confirmCancelCorrection = false
    @State private var pendingAftercareDecision: MerchantAftercareDecisionChange?
    @State private var evidenceFlow: MerchantAftercareEvidenceFlow?
    @State private var confirmAftercareDecision = false
    /// pq-merchant 12-10 (MP `respondStep`): 0 = form, 1 = confirm.
    @State private var aftercareStep = 0
    private var noteCorrectionID: Int? {
        guard !noteCorrectionCancelled, case .note(_, let correction) = context.kind else { return nil }
        return correction
    }
    private var primaryReviewKey: String {
        if case .aftercare = context.kind { return "merchant.business.aftercare.continue" }
        return "merchant.business.reviewDraft"
    }
    var body: some View {
        NavigationStack { editorDraftLifecycle }
    }

    @ViewBuilder private var editorForm: some View {
        if case .aftercare(let row) = context.kind {
            aftercareCard(row)
        } else {
            businessForm
        }
    }

    private var businessForm: some View {
            Form {
                Text("merchant.business.localDraft").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                switch context.kind {
                case .note(let customer, _):
                    Text(noteCorrectionID == nil ? "merchant.business.addNote" : "merchant.business.correctNote")
                        .cyText(.cardTitle).foregroundStyle(CYColor.textPrimary).accessibilityIdentifier("merchant.noteCorrection.mode")
                    LabeledContent("merchant.business.target", value: "customer:\(customer.rawValue)")
                    if let note = noteCorrectionID {
                        LabeledContent("merchant.business.field.correctsNoteId", value: String(note))
                        MerchantNoteCorrectionTargetSummary(customer: customer, noteID: note, snapshot: snapshot)
                        Text("merchant.noteCorrection.append").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                        Button("merchant.noteCorrection.cancel") { confirmCancelCorrection = true }
                            .accessibilityIdentifier("merchant.noteCorrection.cancel")
                    }
                    TextField("merchant.business.noteContent", text: $content, axis: .vertical).lineLimit(3...8).accessibilityIdentifier("merchant.business.editor.content")
                    if noteDrafts != nil {
                        Text("merchant.noteDraft.localBoundary").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                        Button("merchant.noteDraft.clear", role: .destructive) { confirmClearNote = true }
                            .disabled(content.isEmpty).accessibilityIdentifier("merchant.noteDraft.clear")
                    }
                case .tag:
                    TextField("merchant.business.tagName", text: $name).accessibilityIdentifier("merchant.business.editor.tagName")
                    // Parity customer-detail P1: a named colour choice, not a hex text field (wire value stays #RRGGBB).
                    Picker("merchant.business.tagColor", selection: $color) {
                        ForEach(MerchantTagColorChoice.all, id: \.hex) { choice in
                            Text(choice.titleKey).tag(choice.hex)
                        }
                        if !color.isEmpty, !MerchantTagColorChoice.all.contains(where: { $0.hex == color }) { Text(verbatim: color).tag(color) }
                    }
                case .aftercare:
                    // Drawn by `aftercareCard` (pq-merchant 12-10); this Form is never shown for a refund response.
                    EmptyView()
                case .review(_, let action):
                    if action == .delete { Text("merchant.business.deleteReplyWarning") }
                    else { TextField(action == .report ? "merchant.business.reportReason" : "merchant.business.replyContent", text: $content, axis: .vertical).lineLimit(3...8) }
                case .invite, .role:
                    Picker("merchant.business.role", selection: $role) {
                        Text("merchant.business.chooseRole").tag("")
                        ForEach(snapshot?.roles?.rows ?? []) { item in Text(item.fields.mbText("name") ?? item.id).tag(item.id) }
                    }
                    if let selected = snapshot?.roles?.rows.first(where: { $0.id == role }) {
                        MerchantOperatorRolePermissionSection(role: selected)
                    }
                    Text("merchant.business.rolesBoundary").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                case .removeOperator, .revokeInvite:
                    TextField("merchant.business.reason", text: $content, axis: .vertical).lineLimit(3...8)
                }
                if let issue { Text(LocalizedStringKey(issue)).foregroundStyle(CYColor.dangerText) }
                let unchangedRole = roleNoChange
                // MP aftercare/detail step 1 reads 继续; the other business editors keep 预览草稿.
                Button(LocalizedStringKey(unchangedRole != nil ? "merchant.done" : primaryReviewKey)) {
                    if let unchangedRole {
                        guard let current = roleNoChange,
                              current.editorID == unchangedRole.editorID,
                              case .role(let row) = context.kind, let snapshot,
                              unchangedRole.matches(editorID: context.id, record: row, selectedRole: role, document: snapshot.document),
                              onUnchangedRole?(unchangedRole) == true else { issue = "merchant.business.invalid"; return }
                        return
                    }
                    retireEvidenceFlow()
                    retireAftercareDecision()
                    MerchantBusinessLifecycleDiagnostics.record("reviewButton.entered", scene: scenePhase)
                    do {
                        let mutation = try makeMutation(); _ = try mutation.request(requestID: "validation-only")
                        MerchantBusinessLifecycleDiagnostics.record("reviewButton.validated", scene: scenePhase)
                        onReview(mutation)
                    } catch {
                        MerchantBusinessLifecycleDiagnostics.record("reviewButton.invalid", scene: scenePhase)
                        issue = "merchant.business.invalid"
                    }
                }.accessibilityIdentifier("merchant.business.editor.review")
            }
    }

    // MARK: - Aftercare respond card (pq-merchant 12-10)

    /// MP aftercare/detail/index.wxml `cy-sheet` (steps 2): step 0 is the form (说明 / 不同意的原因 with 0 / 500, and
    /// 审核凭证 when EVIDENCE is allowed); step 1 is the confirm (RESPONSE_FLOW consequence + 处理意见 / 说明 / 审核凭证).
    /// The nav title is formTitle / confirmTitle, 返回 shows on step 1, the footer is 继续 / submitText. The submit hands
    /// the frozen mutation to the page's existing review + confirm (gated write path unchanged).
    private func aftercareCard(_ row: MerchantBusinessRecord) -> some View {
        CYFloatingCard(LocalizedStringKey((aftercareStep == 0 ? "pqm.aftercare.respond.formTitle." : "pqm.aftercare.respond.confirmTitle.") + decision.rawValue)) {
            ScrollView {
                VStack(alignment: .leading, spacing: CYSpacing.md) {
                    aftercareStepHeader
                    aftercareAmountRow(row)
                    if aftercareStep == 0 { aftercareFormStep(row) } else { aftercareConfirmStep(row) }
                    if let issue {
                        Text(LocalizedStringKey(issue)).cyText(.meta).foregroundStyle(CYColor.dangerText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, CYSpacing.pageHorizontal)
                .padding(.bottom, CYSpacing.sm)
            }
            .scrollDismissesKeyboard(.interactively)
        } footer: {
            aftercareFooter
        }
        .accessibilityIdentifier("merchant.aftercareRespond.card")
    }

    /// 返回 (step 1 only) and the two step dots.
    private var aftercareStepHeader: some View {
        HStack(spacing: CYSpacing.sm) {
            if aftercareStep == 1 {
                CYGlassIconButton(systemImage: "arrow.left", label: "action.back") { aftercareStep = 0; issue = nil }
                    .accessibilityIdentifier("merchant.aftercareRespond.back")
            }
            Spacer(minLength: 0)
            HStack(spacing: CYSpacing.xs) {
                ForEach(0..<2, id: \.self) { index in
                    Capsule(style: .continuous)
                        .fill(index <= aftercareStep ? CYColor.textPrimary : CYColor.textTertiary)
                        .frame(width: index == aftercareStep ? 16 : 6, height: 6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("pqm.aftercare.respond.step \(aftercareStep + 1) \(2)"))
            .accessibilityIdentifier("merchant.aftercareRespond.steps")
        }
    }

    /// MP ac-sheet-amount: finance icon, the request title + activity, and the amount (muted when unknown).
    @ViewBuilder private func aftercareAmountRow(_ row: MerchantBusinessRecord) -> some View {
        let listRow = MerchantAftercareParity.ListRow(row)
        HStack(alignment: .center, spacing: CYSpacing.sm) {
            Image(systemName: "yensign.circle").imageScale(.large).foregroundStyle(CYColor.textSecondary).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                Text(verbatim: listRow?.title ?? "#\(row.id)").cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                if let activity = listRow?.activityTitle {
                    Text(verbatim: activity).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let amount = listRow?.amountDisplay {
                Text(verbatim: amount).cyText(.numericBody).monospacedDigit().foregroundStyle(CYColor.textPrimary)
            } else {
                Text(verbatim: MerchantOpsCopy.text("merchantOps.aftercare.amountPending")).cyText(.meta).foregroundStyle(CYColor.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func aftercareAllowsEvidence(_ row: MerchantBusinessRecord) -> Bool {
        (try? row.fields.mbStrings("allowedDecisions").contains(MerchantAftercareDecision.evidence.rawValue)) == true
    }

    @ViewBuilder private func aftercareFormStep(_ row: MerchantBusinessRecord) -> some View {
        Picker("merchant.business.decision", selection: Binding(get: { decision }, set: requestAftercareDecision)) {
            ForEach(MerchantAftercareDecision.allCases, id: \.self) { choice in
                if (try? row.fields.mbStrings("allowedDecisions").contains(choice.rawValue)) == true {
                    Text(LocalizedStringKey("merchant.business.state." + String(choice.rawValue))).tag(choice)
                }
            }
        }
        .accessibilityIdentifier("merchant.aftercareRespond.decision")
        // MP: 不同意的原因 * (REJECT) or 说明（选填）, counter n / 500, placeholder 写下可供平台审核的订单事实.
        CYField(label: appLocalized(decision == .reject ? "pqm.aftercare.respond.reasonLabel" : "pqm.aftercare.respond.noteLabel", locale: locale),
                placeholder: appLocalized("merchant.business.responseContent", locale: locale),
                text: $content, isRequired: decision == .reject, maxLength: 500, multiline: true)
            .accessibilityIdentifier("merchant.business.editor.content")
        if aftercareAllowsEvidence(row) || !evidence.isEmpty {
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                Text(LocalizedStringKey(decision == .evidence ? "pqm.aftercare.respond.evidenceLabel" : "pqm.aftercare.respond.evidenceOptional"))
                    .cyText(.label).foregroundStyle(CYColor.textSecondary)
                // Parity aftercare-detail P1: no raw storage-key field; evidence is added through 补充凭证 below.
                if !evidence.isEmpty {
                    Label("merchant.business.evidenceAttached", systemImage: "paperclip")
                        .cyText(.body).foregroundStyle(CYColor.textPrimary)
                        .accessibilityIdentifier("merchant.business.evidenceAttached")
                    let removalDraft = aftercareEvidenceDraft
                    let removalOwner = aftercareEvidenceOwner?()
                    Button("merchant.aftercareRemoveEvidence.remove", role: .destructive) {
                        guard scenePhase == .active, evidenceFlow == nil, pendingAftercareDecision == nil,
                              let removalOwner, removalOwner.isCurrent, removalOwner.editorID == context.id,
                              removalOwner.snapshot == snapshot, case .aftercare(let currentRow) = context.kind,
                              currentRow == row, removalOwner.snapshot.document.rows.contains(row),
                              aftercareEvidenceDraft == removalDraft else { return }
                        let cleared = removalDraft.removingEvidence()
                        evidence = cleared.evidence; issue = nil
                    }
                    .disabled(evidenceFlow != nil || pendingAftercareDecision != nil || removalOwner?.isCurrent != true)
                    .accessibilityIdentifier("merchant.aftercareRemoveEvidence.remove")
                    Text("merchant.aftercareRemoveEvidence.localOnly").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                } else {
                    Button("merchant.aftercareEvidence.open") { openAftercareEvidence(row) }
                        .buttonStyle(CYDSButtonStyle(kind: .secondary))
                        .disabled(evidenceDependencies == nil || pendingAftercareDecision != nil)
                        .accessibilityIdentifier("merchant.aftercareEvidence.open")
                }
            }
        }
    }

    @ViewBuilder private func aftercareConfirmStep(_ row: MerchantBusinessRecord) -> some View {
        Text(LocalizedStringKey("pqm.aftercare.respond.consequence." + decision.rawValue))
            .cyText(.body).foregroundStyle(CYColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("merchant.aftercareRespond.consequence")
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            LabeledContent("pqm.aftercare.respond.decisionRow") {
                Text(LocalizedStringKey("pqm.aftercare.respond.formTitle." + decision.rawValue))
            }
            let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
            LabeledContent("pqm.aftercare.respond.noteRow") {
                if trimmed.isEmpty { Text("pqm.aftercare.respond.notFilled") } else { Text(verbatim: trimmed).multilineTextAlignment(.trailing) }
            }
            if aftercareAllowsEvidence(row) {
                LabeledContent("pqm.aftercare.respond.evidenceRow") {
                    Text(LocalizedStringKey(evidence.isEmpty ? "pqm.aftercare.respond.evidenceNone" : "pqm.aftercare.respond.evidenceOne"))
                }
            }
        }
        .cyText(.body)
    }

    /// The draft's first blocking issue (Core `MerchantAftercareResponseDraft`, same order as the MP).
    private var aftercareDraftIssue: MerchantAftercareResponseIssue? {
        MerchantAftercareResponseDraft(decision: decision, content: content, evidenceKey: evidence.isEmpty ? nil : evidence).issue
    }

    @ViewBuilder private var aftercareFooter: some View {
        let blocked = aftercareDraftIssue
        VStack(spacing: CYSpacing.sm) {
            if let blocked, blocked != .reasonRequired || !content.isEmpty {
                Text(verbatim: MerchantOpsCopy.text(blocked.messageKey)).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            if aftercareStep == 0 {
                // MP goRespondConfirm: 继续 waits for a valid draft.
                Button {
                    retireEvidenceFlow()
                    retireAftercareDecision()
                    issue = nil
                    aftercareStep = 1
                } label: { Text("merchant.business.aftercare.continue") }
                .buttonStyle(CYDSButtonStyle(kind: .primary))
                .disabled(blocked != nil || evidenceFlow != nil)
                .accessibilityIdentifier("merchant.aftercareRespond.continue")
            } else {
                Button { submitAftercareForReview() } label: {
                    Text(LocalizedStringKey("pqm.aftercare.respond.submit." + decision.rawValue))
                }
                .buttonStyle(CYDSButtonStyle(kind: .primary))
                .disabled(blocked != nil)
                .accessibilityIdentifier("merchant.business.editor.review")
            }
        }
    }

    /// Step 1 submit: the same frozen-mutation hand-off as every business editor (`onReview`), so the page's review
    /// sheet and its gated confirm stay the only write path.
    private func submitAftercareForReview() {
        retireEvidenceFlow()
        retireAftercareDecision()
        MerchantBusinessLifecycleDiagnostics.record("reviewButton.entered", scene: scenePhase)
        do {
            let mutation = try makeMutation(); _ = try mutation.request(requestID: "validation-only")
            MerchantBusinessLifecycleDiagnostics.record("reviewButton.validated", scene: scenePhase)
            onReview(mutation)
        } catch {
            MerchantBusinessLifecycleDiagnostics.record("reviewButton.invalid", scene: scenePhase)
            issue = "merchant.business.invalid"
        }
    }

    private var editorDialogs: some View {
        editorForm
            .navigationTitle("merchant.business.localActions").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.cancel") { dismiss() } } }
            // The refund response card carries its own title, back and step dots.
            .toolbar(context.isAftercareResponse ? .hidden : .automatic, for: .navigationBar)
            .cyModalConfirm(
                isPresented: confirmCancelCorrection,
                title: appLocalized("merchant.noteCorrection.cancelTitle", locale: locale),
                message: appLocalized("merchant.noteCorrection.cancelBody", locale: locale),
                cancelTitle: appLocalized("merchant.noteCorrection.keep", locale: locale),
                confirmTitle: appLocalized("merchant.noteCorrection.confirmCancel", locale: locale),
                isDestructive: true,
                confirmIdentifier: "merchant.noteCorrection.confirmCancel",
                onCancel: { confirmCancelCorrection = false },
                onConfirm: {
                    confirmCancelCorrection = false
                    noteCorrectionCancelled = true; content = ""; issue = nil
                }
            )
            .cyModalConfirm(
                isPresented: confirmAftercareDecision && pendingAftercareDecision != nil,
                title: appLocalized("merchant.aftercareDecision.changeTitle", locale: locale),
                message: appLocalized("merchant.aftercareDecision.changeBody", locale: locale),
                cancelTitle: appLocalized("merchant.aftercareDecision.keep", locale: locale),
                confirmTitle: appLocalized("merchant.aftercareDecision.discard", locale: locale),
                isDestructive: true,
                confirmIdentifier: "merchant.aftercareDecision.discard",
                onCancel: {
                    confirmAftercareDecision = false
                    retireAftercareDecision()
                },
                onConfirm: {
                    confirmAftercareDecision = false
                    if let change = pendingAftercareDecision {
                        applyAftercareDecision(change)
                    }
                }
            )
    }

    private var editorDecisionLifecycle: some View {
        editorDialogs
            .onChange(of: confirmAftercareDecision) { _, showing in if !showing { pendingAftercareDecision = nil } }
            .onChange(of: context.id) { _, _ in retireAftercareDecision() }
            .onChange(of: snapshot) { _, _ in retireAftercareDecision() }
            .onChange(of: decision) { _, _ in retireAftercareDecision() }
            .onChange(of: content) { _, _ in retireAftercareDecision() }
            .onChange(of: evidence) { _, _ in retireAftercareDecision() }
            .onDisappear { retireAftercareDecision() }
    }

    private var editorEvidencePresentation: some View {
        editorDecisionLifecycle
            .cySheet(item: $evidenceFlow, onDismiss: { retireEvidenceFlow() }) { flow in
                MerchantAftercareEvidenceSheet(model: flow)
                    .cyDomainSheet(detents: [.half, .full])
                    .themeDomain(.merchant)
            }
            .onChange(of: context.id) { _, _ in retireEvidenceFlow() }
            .onChange(of: snapshot) { _, _ in retireEvidenceFlow() }
            .onChange(of: aftercareEvidenceDraft) { _, _ in retireEvidenceFlow() }
            .onChange(of: confirmAftercareDecision) { _, showing in if showing { retireEvidenceFlow() } }
    }

    private var editorDraftLifecycle: some View {
        editorEvidencePresentation
            .cyModalConfirm(
                isPresented: confirmClearNote,
                title: appLocalized("merchant.noteDraft.clearTitle", locale: locale),
                message: appLocalized("merchant.noteDraft.clearBody", locale: locale),
                cancelTitle: appLocalized("action.cancel", locale: locale),
                confirmTitle: appLocalized("merchant.noteDraft.clear", locale: locale),
                isDestructive: true,
                onCancel: { confirmClearNote = false },
                onConfirm: {
                    confirmClearNote = false
                    guard noteDrafts?.value(for: context.id) != nil else { return }
                    content = ""; issue = nil
                    saveNoteDraft()
                }
            )
            .onChange(of: content) { _, _ in saveNoteDraft() }
            .onChange(of: noteCorrectionCancelled) { _, _ in saveNoteDraft() }
            .onDisappear { saveNoteDraft(); noteDrafts?.close(editorID: context.id) }
            .onAppear { initializeEditorStateOnAppear(); initializeNoteDraft() }
    }
    private func initializeNoteDraft() {
        guard noteDraftContextID != context.id, case .note = context.kind,
              let value = noteDrafts?.value(for: context.id) else { return }
        noteDraftContextID = context.id
        content = value.content; noteCorrectionCancelled = value.correctionCancelled
    }
    private func saveNoteDraft() {
        guard noteDraftContextID == context.id, case .note = context.kind else { return }
        noteDrafts?.update(editorID: context.id, content: content, correctionCancelled: noteCorrectionCancelled)
    }
    private func initializeEditorStateOnAppear() {
        if case .aftercare(let row) = context.kind, aftercareDraftContextID != context.id {
            aftercareDraftContextID = context.id
            aftercareStep = 0
            if let initial = aftercareInitialDraft {
                decision = initial.decision; content = initial.content; evidence = initial.evidence
            } else {
            let allowedDecisions: [String]? = try? row.fields.mbStrings("allowedDecisions")
            if let first = allowedDecisions?.first,
               let value = MerchantAftercareDecision(rawValue: first) { decision = value }
            }
        }
        if case .role(let row) = context.kind { role = row.fields.mbText("roleCode") ?? "" }
        initializeReviewContent()
    }
    private func initializeReviewContent() {
        guard reviewContentContextID != context.id, case .review(let row, let action) = context.kind else { return }
        reviewContentContextID = context.id
        content = reviewInitialContent ?? (action == .update ? row.fields.mbText("merchantReply") ?? "" : "")
    }
    private var aftercareEvidenceDraft: MerchantAftercareEvidenceDraft {
        .init(decision: decision, content: content, evidence: evidence)
    }
    private func openAftercareEvidence(_ row: MerchantBusinessRecord) {
        guard evidenceFlow == nil, pendingAftercareDecision == nil, let evidenceDependencies,
              let owner = aftercareEvidenceOwner?(), owner.editorID == context.id, owner.snapshot == snapshot,
              owner.snapshot.document.rows.contains(row) else { return }
        let original = aftercareEvidenceDraft
        evidenceFlow = MerchantAftercareEvidenceFlow(owner: owner, dependencies: evidenceDependencies, original: original,
            currentDraft: {
                guard context.id == owner.editorID, snapshot == owner.snapshot, pendingAftercareDecision == nil,
                      case .aftercare(let current) = context.kind, current == row else { return nil }
                return aftercareEvidenceDraft
            }, applyKey: { key in evidence = key; issue = nil })
    }
    private func retireEvidenceFlow() { evidenceFlow?.retire(); evidenceFlow = nil }
    private func requestAftercareDecision(_ proposed: MerchantAftercareDecision) {
        guard proposed != decision else { return }
        retireAftercareDecision()
        guard let change = MerchantAftercareDecisionChange(context: context, snapshot: snapshot, decision: decision,
                                                          proposed: proposed, content: content, evidence: evidence) else { return }
        pendingAftercareDecision = change
        if change.requiresDiscardConfirmation { confirmAftercareDecision = true }
        else { applyAftercareDecision(change) }
    }
    private func applyAftercareDecision(_ change: MerchantAftercareDecisionChange) {
        guard pendingAftercareDecision?.id == change.id,
              change.matches(context: context, snapshot: snapshot, decision: decision, content: content, evidence: evidence) else {
            retireAftercareDecision(); return
        }
        decision = change.proposed; content = ""; issue = nil
        retireAftercareDecision()
    }
    private func retireAftercareDecision() { pendingAftercareDecision = nil; confirmAftercareDecision = false }
    private var roleNoChange: MerchantOperatorRoleNoChange? {
        guard case .role(let row) = context.kind, let snapshot else { return nil }
        return .init(editorID: context.id, record: row, selectedRole: role, document: snapshot.document)
    }
    private func makeMutation() throws -> MerchantBusinessMutation {
        func id(_ row: MerchantBusinessRecord) throws -> Int { guard let id = Int(row.id), id > 0 else { throw MerchantBusinessFailure.invalid }; return id }
        switch context.kind {
        case .note(let customer, let corrects): return .addNote(customer: customer, content: content, correctsNoteID: noteCorrectionCancelled ? nil : corrects)
        case .tag(let ids):
            if ids.count == 1 { return .assignTag(customer: ids[0], name: name, color: color) }
            return .batchTag(customers: ids, name: name, color: color)
        case .aftercare(let row): return .aftercare(refund: try .init(id(row)), decision: decision, content: content, evidenceKey: evidence.isEmpty ? nil : evidence)
        case .review(let row, let action): return .review(id: try .init(id(row)), version: try row.fields.mbInt("version"), action: action, content: content)
        case .invite: return .inviteOperator(role: role)
        case .role(let row): return .operatorRole(id: try .init(id(row)), version: try row.fields.mbInt("version"), role: role)
        case .removeOperator(let row): return .removeOperator(id: try .init(id(row)), version: try row.fields.mbInt("version"), reason: content)
        case .revokeInvite(let row): return .revokeInvite(id: try .init(id(row)), version: try row.fields.mbInt("version"), reason: content)
        }
    }
}

/// A local decision-change proposal. It never edits evidence or prepares a request.
struct MerchantAftercareDecisionChange: Identifiable {
    let id = UUID()
    let proposed: MerchantAftercareDecision
    private let contextID: UUID
    private let snapshot: MerchantBusinessSnapshot
    private let row: MerchantBusinessRecord
    private let decision: MerchantAftercareDecision
    private let content: String
    private let evidence: String
    var requiresDiscardConfirmation: Bool { !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    init?(context: MerchantBusinessEditorContext, snapshot: MerchantBusinessSnapshot?, decision: MerchantAftercareDecision,
          proposed: MerchantAftercareDecision, content: String, evidence: String) {
        guard proposed != decision, case .aftercare(let row) = context.kind,
              let snapshot, case .refund(let refund) = snapshot.document.query,
              row.kind == .refund, row.id == String(refund.rawValue), snapshot.document.rows.contains(row),
              (try? row.fields.mbStrings("allowedDecisions").contains(proposed.rawValue)) == true else { return nil }
        self.proposed = proposed; contextID = context.id; self.snapshot = snapshot; self.row = row
        self.decision = decision; self.content = content; self.evidence = evidence
    }
    func matches(context: MerchantBusinessEditorContext, snapshot: MerchantBusinessSnapshot?, decision: MerchantAftercareDecision,
                 content: String, evidence: String) -> Bool {
        guard context.id == contextID, case .aftercare(let row) = context.kind else { return false }
        return row == self.row && snapshot == self.snapshot && decision == self.decision
            && content.utf8.elementsEqual(self.content.utf8) && evidence.utf8.elementsEqual(self.evidence.utf8)
    }
}
@MainActor struct MerchantBusinessReviewSheet: View {
    let review: MerchantBusinessConfirmation
    let canExecute: Bool
    let isSynthetic: Bool
    let busy: Bool
    let issue: String?
    let cancel: () -> Void
    let confirm: () -> Void
    var editDraft: (() -> Void)? = nil
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(LocalizedStringKey(review.mutation.titleKey)).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                    if case .addNote(let customer, _, let correction) = review.mutation, let note = correction {
                        MerchantNoteCorrectionTargetSummary(customer: customer, noteID: note, snapshot: review.baseline)
                        Text("merchant.noteCorrection.append").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                    }
                    if case .json(let fields) = review.request.body {
                        ForEach(fields.keys.sorted().filter { $0 != "id" && !$0.hasSuffix("Id") && !$0.hasSuffix("Ids") && !$0.hasSuffix("ID") }, id: \.self) { key in
                            if let value = fields[key], value.array == nil, value.object == nil { MerchantBusinessField(key: key, value: value) }
                            if let values = fields[key]?.array { LabeledContent(LocalizedStringKey("merchant.business.field." + String(key)), value: values.compactMap(\.numberText).joined(separator: ", ")) }
                        }
                    }
                }
                if let issue { Text(LocalizedStringKey(issue)).cyText(.meta).foregroundStyle(CYColor.dangerText) }
                if canExecute {
                    if isSynthetic { Text("merchant.business.synthetic").cyText(.caption).foregroundStyle(CYColor.textSecondary) }
                    CYPillButton(isSynthetic ? "merchant.business.confirmSynthetic" : "merchant.business.confirmProduction", style: .primary, action: confirm)
                        .listRowBackground(Color.clear)
                        .disabled(busy).accessibilityIdentifier("merchant.business.confirm")
                } else { Text("merchant.business.disabled").cyText(.meta).foregroundStyle(CYColor.textSecondary).accessibilityIdentifier("merchant.business.dispatchDisabled") }
                if let editDraft {
                    Button("merchant.reviewDraftReturn.edit", action: editDraft).disabled(busy)
                        .buttonStyle(CYPillButtonStyle(style: .secondary))
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("merchant.reviewDraftReturn.edit")
                        .accessibilityHint(Text("merchant.reviewDraftReturn.hint"))
                }
                Button("action.cancel", action: cancel).disabled(busy).accessibilityIdentifier("merchant.business.cancelReview")
            }
            .scrollContentBackground(.hidden)
            .cyDomainScreen(.merchant)
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(busy)
        }
    }
}

private struct MerchantNoteCorrectionTargetSummary: View {
    let customer: MerchantCustomerID
    let noteID: Int
    let snapshot: MerchantBusinessSnapshot?
    private var summary: String? {
        guard let snapshot, snapshot.document.query == .customer(customer) else { return nil }
        return snapshot.document.rows.first {
            $0.kind == .timeline && ["NOTE", "NOTE_CORRECTION"].contains($0.fields.mbText("type") ?? "") && $0.fields["noteId"]?.integer == noteID
        }?.fields.mbText("description")
    }
    var body: some View {
        if let summary, !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            LabeledContent("merchant.noteCorrection.originalSummary", value: summary)
                .font(.subheadline).accessibilityIdentifier("merchant.noteCorrection.targetSummary")
        }
    }
}

/// Preset tag colours for 客户 tags; the wire palette lives in Core (`MerchantTagColorPalette`).
struct MerchantTagColorChoice {
    let hex: String
    let titleKey: LocalizedStringKey
    static let all: [MerchantTagColorChoice] = MerchantTagColorPalette.entries.map { .init(hex: $0.hex, titleKey: LocalizedStringKey($0.titleKey)) }
}
