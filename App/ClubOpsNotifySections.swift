import SwiftUI

/// Mini-program pages/club/notify audience rows: label + `N 人` when the count is a number.
/// `index.js` sets `countText` to `''` for anything that is not a number, and the row omits it (`wx:if`). Never 0.
struct ClubOpsNotifyAudienceRows: View {
    let rows: [ClubOpsNotifyAudienceRow]
    var body: some View {
        ForEach(rows) { row in
            HStack {
                Text(LocalizedStringKey("club.gov.choice." + row.id))
                Spacer()
                if let count = row.count {
                    ClubOpsJoinNotifyCopy.people(count).monospacedDigit().foregroundStyle(CYColor.textTertiary)
                }
            }.accessibilityIdentifier("clubOpsJN.notify.audience." + row.id)
        }
    }
}

/// Title (1–80) and content (1–1000) with the mini-program labels and placeholders, one field per row.
/// `validDraft()` paints each problem under its own field (wxml field-err). Both can show. The command validation is unchanged.
struct ClubOpsNotifyContentFields: View {
    @Binding var title: String
    @Binding var content: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            label("clubOpsJN.notify.field.title")
            TextField(text: $title) { Text("clubOpsJN.notify.placeholder.title", tableName: "ClubOpsJoinNotify") }
                .submitLabel(.next)
                .modifier(ClubPP2FieldChrome())
                .accessibilityIdentifier("club.gov.input.title")
            if showsIssue(.title) { issue("clubOpsJN.notify.issue.title") }
        }
        VStack(alignment: .leading, spacing: 4) {
            label("clubOpsJN.notify.field.content")
            TextField(text: $content, axis: .vertical) { Text("clubOpsJN.notify.placeholder.content", tableName: "ClubOpsJoinNotify") }
                .lineLimit(3...8)
                .modifier(ClubPP2FieldChrome(multiline: true))
                .accessibilityIdentifier("club.gov.input.content")
            if showsIssue(.content) { issue("clubOpsJN.notify.issue.content") }
        }
    }
    private var started: Bool { !title.isEmpty || !content.isEmpty }
    private func showsIssue(_ issue: ClubOpsNotifyPresentation.DraftIssue) -> Bool {
        guard started else { return false }
        let titleTrimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let contentTrimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        switch issue {
        case .title:
            return titleTrimmed.isEmpty || titleTrimmed.utf16.count > ClubOpsNotifyPresentation.titleLimit
        case .content:
            return contentTrimmed.isEmpty || contentTrimmed.utf16.count > ClubOpsNotifyPresentation.contentLimit
        }
    }
    private func issue(_ key: String) -> some View {
        ClubOpsJoinNotifyCopy.text(key).font(.footnote).foregroundStyle(CYColor.dangerText)
            .accessibilityIdentifier(key)
    }
    private func label(_ key: String) -> some View {
        HStack(spacing: 2) {
            ClubOpsJoinNotifyCopy.text(key)
            Text(verbatim: "*").foregroundStyle(CYColor.dangerText).accessibilityHidden(true)
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
}

/// Liquid Dark input chrome for the club ops text fields (std-refs §3): a raised 52 pt field whose fill brightens on
/// focus. Focus is shown by fill, never a border. The system `TextField` (and its identifier) stays the input.
struct ClubPP2FieldChrome: ViewModifier {
    let multiline: Bool
    @FocusState private var focused: Bool
    init(multiline: Bool = false) { self.multiline = multiline }
    func body(content: Content) -> some View {
        content
            .focused($focused)
            .textFieldStyle(.plain)
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3)
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.button, alignment: multiline ? .topLeading : .leading)
            .background(focused ? CYDS.Tone.fieldFocused : CYDS.Tone.raised,
                        in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
    }
}

/// Preview card (wxml preview-card): `N 人`, and 该分群暂无成员 beside a literal 0. No second title.
struct ClubOpsNotifyPreviewSummary: View {
    let value: ClubGovernanceValue
    var body: some View {
        let recipient = ClubNotifyPage.previewRecipient(value)
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            if let count = recipient.literal {
                ClubOpsJoinNotifyCopy.people(count)
                    .cyText(.numericTitle, weight: .black)
                    .foregroundStyle(CYColor.brand)
                if count == 0 {
                    ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.preview.empty")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text(verbatim: recipient.displayText)
                    .cyText(.numericTitle, weight: .black)
                    .monospacedDigit()
                    .foregroundStyle(CYColor.brand)
                    .accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil))
            }
        }
        .padding(CYDS.Space.x3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .accessibilityIdentifier("clubOpsJN.notify.preview")
    }
}

/// CU-C-135 delivery card: status, total, delivered, pending (derived) and failed.
/// The live card paints `|| 0` for a missing count (unit test: 没有这个数也要显示 0).
struct ClubOpsNotifyCampaignRows: View {
    let campaign: ClubOpsNotifyCampaign
    /// Send/retry outcome line in place of the mini-program toast; nil for a plain status read.
    var outcome: ClubGovernanceMutation? = nil
    /// Page projection. A known literal wins. A missing count falls through to the campaign number, which is 0.
    var delivery: ClubNotifyDeliveryPage? = nil
    var body: some View {
        if let key = outcomeKey { ClubOpsJoinNotifyCopy.text(key).font(.headline).accessibilityIdentifier("clubOpsJN.notify.outcome") }
        LabeledContent {
            ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.phase." + campaign.phase.rawValue)
                .foregroundStyle(CYColor.textTertiary)
        } label: { ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.status.label") }
            .accessibilityIdentifier("clubOpsJN.notify.phase")
        row("clubOpsJN.notify.total", campaign.totalCount, projected: delivery?.total, tint: CYColor.textPrimary)
        row("clubOpsJN.notify.success", campaign.successCount, projected: delivery?.success, tint: CYColor.successText)
        LabeledContent {
            Text(delivery?.pending?.literal ?? campaign.pendingCount, format: .number)
                .monospacedDigit()
                .foregroundStyle(CYColor.textTertiary)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.pending")
                if campaign.processing { ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.processing").font(.footnote).foregroundStyle(.secondary) }
            }
        }.accessibilityIdentifier("clubOpsJN.notify.pending")
        row("clubOpsJN.notify.failed", campaign.failedCount, projected: delivery?.failed, tint: CYColor.dangerText)
    }
    private var outcomeKey: String? {
        switch outcome {
        case .sendNotification?:
            switch campaign.phase {
            case .completed: return "clubOpsJN.notify.sent.completed"
            case .partialFailed: return "clubOpsJN.notify.sent.partialFailed"
            case .delivering: return "clubOpsJN.notify.sent.delivering"
            }
        case .retryNotification?: return campaign.failedCount > 0 ? "clubOpsJN.notify.retried.stillFailed" : "clubOpsJN.notify.retried.done"
        default: return nil
        }
    }
    @ViewBuilder private func row(_ key: String, _ value: Int, projected: ClubNotifyCount? = nil, tint: Color) -> some View {
        LabeledContent {
            Text(projected?.literal ?? value, format: .number).monospacedDigit().foregroundStyle(tint)
        } label: { ClubOpsJoinNotifyCopy.text(key) }
            .accessibilityIdentifier(key)
    }
}
