import SwiftUI

/// CLB-customer-detail-04 (MP pages/club/customer-detail/index.wxml:83-118): 编辑 replaces the 标签与备注
/// card in place. Editing retitles the section 编辑标签与备注, with 取消 beside it. 保存 sends the reviewed
/// saveCustomer command. A failure keeps the draft, shows 标签与备注没保存成功, and offers 重试保存.
/// An unknown outcome stays journal-locked (Core/ClubGovernanceCoordinator.swift `isLocked`), so 保存 is not
/// offered again for that draft.
@MainActor struct ClubCustomerInlineEditor: View {
    let value: ClubGovernanceValue
    let scope: ClubGovernanceScope
    let identity: ClubReadIdentity?
    let coordinator: ClubGovernanceCoordinator
    /// The read-only tags and remark rows; the editor card replaces them while a draft is open (MP wxml:89 vs 100).
    let display: AnyView
    let onSaved: () -> Void
    @State private var draft: ClubGovernanceFormDraft?
    @State private var saving = false
    @State private var failure: ClubGovernanceFailure?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHeading
            if draft != nil {
                editingCard
            } else {
                display
                HStack {
                    Spacer(minLength: CYDS.Space.x3)
                    editButton
                }
                .padding(.top, CYDS.Space.x2)
            }
        }
    }

    @ViewBuilder private var sectionHeading: some View {
        // MP wxml:83-87: the section title becomes 编辑标签与备注, and 取消 (aria 取消编辑标签与备注) sits at the trailing edge.
        if draft != nil {
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                Text("club.gov.action.saveCustomer")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: CYDS.Space.x2)
                Button { draft = nil; failure = nil } label: {
                    Text("clubR11.customer.cancelEdit")
                }
                .buttonStyle(.cy(.text, fullWidth: false))
                .disabled(saving)
                .accessibilityLabel(Text("clubR11.customer.cancelEditA11y"))
                .accessibilityIdentifier("club.gov.customer.cancelEdit")
            }
            .padding(.top, CYDS.Space.x6)
            .padding(.bottom, CYDS.Space.x2)
        } else {
            ClubOpsCustomerHeading("clubOps.customer.tagsAndRemark")
                .padding(.top, CYDS.Space.x6)
                .padding(.bottom, CYDS.Space.x2)
        }
    }

    /// MP wxml:95-96: 编辑 sits with the read-only card. Visible word 编辑, aria 编辑标签与备注.
    private var editButton: some View {
        Button { start() } label: {
            Text("clubR3b.customer.edit")
        }
        // An inline row action (std-refs §5): the dark secondary capsule; 保存 is the editor's one white primary.
        .buttonStyle(.cy(.secondary, fullWidth: false))
        .accessibilityLabel(Text("club.gov.action.saveCustomer"))
        .accessibilityIdentifier("club.gov.customer.edit")
    }

    /// MP wxml:100-118: the elevated card that replaces 标签与备注. Fields, then the inline error, then 保存.
    private var editingCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            ClubOpsCustomerTagRemarkEditor(tagsText: textBinding("tags"), remark: textBinding("remark"))
                .disabled(saving)
            if let failure { failureRows(failure) }
            if !locked {
                Button { Task { await save() } } label: {
                    Text("clubR3b.customer.save")
                }
                .buttonStyle(.cy(.primary, busy: saving))
                .disabled(saving)
                .accessibilityIdentifier("club.gov.customer.save")
            }
        }
        .padding(.vertical, CYDS.Space.x3)
        .padding(.horizontal, CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    /// MP wxml:115: cy-inline-error title 标签与备注没保存成功, the server sentence, action 重试保存.
    @ViewBuilder private func failureRows(_ failure: ClubGovernanceFailure) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text("clubR3b.customer.saveFailed")
                .cyText(.label)
                .foregroundStyle(CYColor.dangerText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("club.gov.formError")
            if let message = failure.message {
                Text(verbatim: message)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            } else if locked {
                Text("club.gov.unknown")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("clubR3b.customer.saveFailedRetry")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !locked {
                Button { Task { await save() } } label: {
                    Text("clubR3b.customer.retrySave")
                }
                .buttonStyle(.cy(.text, fullWidth: false))
                .disabled(saving || identity == nil)
                .accessibilityIdentifier("club.gov.customer.retrySave")
            }
        }
    }

    private var locked: Bool {
        guard let identity, let command = try? draft?.command() else { return false }
        return coordinator.isLocked(command, identity: identity)
    }

    private func textBinding(_ key: String) -> Binding<String> {
        Binding(get: { draft?.text[key] ?? "" }, set: { next in draft?.text[key] = next; failure = nil })
    }

    private func start() {
        draft = ClubGovernanceFormDraft(operation: .saveCustomer, scope: scope, seed: ["remark": value["remark"], "tags": value["tags"]])
        failure = nil
    }

    private func save() async {
        guard !saving, let current = draft else { return }
        saving = true; failure = nil
        defer { saving = false }
        do {
            let review = try await coordinator.prepare(try current.command())
            _ = try await coordinator.confirm(review)
            draft = nil
            onSaved()
        } catch {
            failure = error as? ClubGovernanceFailure ?? .unknown(message: nil)
        }
    }
}
