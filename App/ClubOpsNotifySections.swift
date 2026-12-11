import SwiftUI

/// Mini-program pages/club/notify audience rows: label + `N 人` when the count is a number.
/// `index.js` sets `countText` to `''` for anything that is not a number, and the row omits it (`wx:if`). Never 0.
struct ClubOpsNotifyAudienceRows: View {
    let rows: [ClubOpsNotifyAudienceRow]
    var body: some View {
        // vf 12-11 (MP notify .row): body title, `.row-count` caption tertiary, 26rpx rows split by a hairline.
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Divider() }
                HStack(spacing: ClubMP.rpx(20)) {
                    Text(LocalizedStringKey("club.gov.choice." + row.id))
                        .cyText(.body)
                        .foregroundStyle(CYColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let count = row.count {
                        ClubOpsJoinNotifyCopy.people(count)
                            .cyText(.caption, monospacedDigit: true)
                            .foregroundStyle(CYColor.textTertiary)
                    }
                }
                .padding(.vertical, ClubMP.rpx(26))
                .accessibilityIdentifier("clubOpsJN.notify.audience." + row.id)
            }
        }
    }
}

/// Title (1–80) and content (1–1000) with the mini-program labels and placeholders, one field per row.
/// `validDraft()` paints each problem under its own field (wxml field-err). Both can show. The command validation is unchanged.
struct ClubOpsNotifyContentFields: View {
    @Binding var title: String
    @Binding var content: String
    var body: some View {
        // vf 12-11 (MP notify .field-label / .field-input / .field-textarea): label 12rpx over the field; fields are
        // 84rpx (input) / 240rpx (textarea) high, 20rpx padding, 1rpx border-card, radius-sm, bg-subtle; error space-1 under.
        VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
            label("clubOpsJN.notify.field.title")
            TextField(text: $title) { Text("clubOpsJN.notify.placeholder.title", tableName: "ClubOpsJoinNotify") }
                .submitLabel(.next)
                .modifier(ClubMPFieldChrome.notify(multiline: false))
                .accessibilityIdentifier("club.gov.input.title")
            if showsIssue(.title) { issue("clubOpsJN.notify.issue.title") }
        }
        VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
            label("clubOpsJN.notify.field.content")
            TextField(text: $content, axis: .vertical) { Text("clubOpsJN.notify.placeholder.content", tableName: "ClubOpsJoinNotify") }
                .lineLimit(5...8)
                .modifier(ClubMPFieldChrome.notify(multiline: true))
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
        ClubOpsJoinNotifyCopy.text(key).cyText(.caption).foregroundStyle(CYColor.dangerText)
            .accessibilityIdentifier(key)
    }
    private func label(_ key: String) -> some View {
        // MP .field-label: label size 600, `--cy-text-secondary` (= tertiary); `.form-required` * danger, space-1 apart.
        HStack(spacing: CYDS.Space.x1) {
            ClubOpsJoinNotifyCopy.text(key)
            Text(verbatim: "*").foregroundStyle(CYColor.dangerText).accessibilityHidden(true)
        }
        .cyText(.label, weight: .semibold)
        .foregroundStyle(CYColor.textTertiary)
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

/// vf 12-11: mini-program input chrome for the club ops pages that draw their own `<input>` / `<textarea>` (customer
/// detail `.cd-input` / `.cd-textarea`, notify `.field-input` / `.field-textarea`). Fixed fill, no focus ring (the MP
/// fields have none); the optional hairline is the MP 1rpx `border-card`. The system `TextField` stays the input.
struct ClubMPFieldChrome: ViewModifier {
    let minHeight: CGFloat
    let horizontal: CGFloat
    let vertical: CGFloat
    let radius: CGFloat
    let fill: Color
    var border: Color? = nil
    var multiline = false
    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .cyText(.body)
            .foregroundStyle(CYColor.textPrimary)
            .padding(.horizontal, horizontal)
            .padding(.vertical, vertical)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: multiline ? .topLeading : .leading)
            .background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                if let border {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(border, lineWidth: max(CYDS.Size.hairline, ClubMP.rpx(1)))
                }
            }
    }
    /// MP notify `.field-input` (84rpx) / `.field-textarea` (240rpx): 20rpx padding, radius-sm, `--cy-bg-subtle`, border-card.
    static func notify(multiline: Bool) -> ClubMPFieldChrome {
        ClubMPFieldChrome(minHeight: ClubMP.rpx(multiline ? 240 : 84), horizontal: ClubMP.rpx(20),
                          vertical: multiline ? ClubMP.rpx(20) : 0, radius: ClubMP.rpx(16),
                          fill: CYColor.textPrimary.opacity(0.04), border: CYColor.borderSubtle, multiline: multiline)
    }
}

/// Preview card (wxml preview-card): `N 人`, and 该分群暂无成员 beside a literal 0. No second title.
struct ClubOpsNotifyPreviewSummary: View {
    let value: ClubGovernanceValue
    var body: some View {
        let recipient = ClubNotifyPage.previewRecipient(value)
        // vf 12-11 (MP .preview-card): 20rpx padding, 12rpx gap, radius-sm, `--cy-bg-subtle`; `.preview-count` card-title
        // (32rpx) 900 brand; `.preview-note` caption, `--cy-text-secondary` (= tertiary).
        HStack(alignment: .center, spacing: ClubMP.rpx(12)) {
            if let count = recipient.literal {
                ClubOpsJoinNotifyCopy.people(count)
                    .cyText(.cardTitle, weight: .black, monospacedDigit: true)
                    .foregroundStyle(CYColor.brand)
                if count == 0 {
                    ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.preview.empty")
                        .cyText(.caption)
                        .foregroundStyle(CYColor.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Text(verbatim: recipient.displayText)
                    .cyText(.cardTitle, weight: .black, monospacedDigit: true)
                    .foregroundStyle(CYColor.brand)
                    .accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil))
            }
        }
        .padding(ClubMP.rpx(20))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYColor.textPrimary.opacity(0.04), in: RoundedRectangle(cornerRadius: ClubMP.rpx(16), style: .continuous))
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
        if let key = outcomeKey {
            ClubOpsJoinNotifyCopy.text(key).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                .accessibilityIdentifier("clubOpsJN.notify.outcome")
        }
        // vf 12-11 (MP notify 投递状态 .ds-card): five `.row`s, 26rpx vertical padding, hairline between rows;
        // `.row-title` body primary, `.row-value` label (tertiary / primary / success / danger).
        VStack(alignment: .leading, spacing: 0) {
            line {
                ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.phase." + campaign.phase.rawValue)
                    .cyText(.label, weight: .regular)
                    .foregroundStyle(CYColor.textTertiary)
            } label: { ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.status.label") }
                .accessibilityIdentifier("clubOpsJN.notify.phase")
            Divider()
            row("clubOpsJN.notify.total", campaign.totalCount, projected: delivery?.total, tint: CYColor.textPrimary)
            Divider()
            row("clubOpsJN.notify.success", campaign.successCount, projected: delivery?.success, tint: CYColor.successText)
            Divider()
            line {
                Text(delivery?.pending?.literal ?? campaign.pendingCount, format: .number)
                    .cyText(.label, weight: .regular, monospacedDigit: true)
                    .foregroundStyle(CYColor.textTertiary)
            } label: {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.pending")
                    if campaign.processing {
                        ClubOpsJoinNotifyCopy.text("clubOpsJN.notify.processing")
                            .cyText(.caption)
                            .foregroundStyle(CYColor.textTertiary)
                    }
                }
            }.accessibilityIdentifier("clubOpsJN.notify.pending")
            Divider()
            row("clubOpsJN.notify.failed", campaign.failedCount, projected: delivery?.failed, tint: CYColor.dangerText)
        }
    }
    /// MP `.row`: title column (`.row-text`, flex 1) and the value pinned to the trailing edge, 20rpx apart.
    private func line<Value: View, Title: View>(@ViewBuilder _ value: () -> Value, @ViewBuilder label: () -> Title) -> some View {
        HStack(alignment: .center, spacing: ClubMP.rpx(20)) {
            label()
                .cyText(.body)
                .foregroundStyle(CYColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            value()
        }
        .padding(.vertical, ClubMP.rpx(26))
        .accessibilityElement(children: .combine)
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
        line {
            Text(projected?.literal ?? value, format: .number)
                .cyText(.label, weight: .regular, monospacedDigit: true)
                .foregroundStyle(tint)
        } label: { ClubOpsJoinNotifyCopy.text(key) }
            .accessibilityIdentifier(key)
    }
}
