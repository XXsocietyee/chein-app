import SwiftUI

/// Builds missing-item diagnostics for `CYPublishStatusBar` directly from `ActivityPublishingWizard.blockingField`.
enum ActivityPublishingStatusHelper {
    static func issues(for draft: ActivityPublishDraft, locale: Locale) -> [CYPublishValidationIssue] {
        let copy = ActivityPublishingWizardValidationPresentation(locale: locale)
        return (0..<ActivityPublishingWizard.steps.count).compactMap { stepIndex in
            guard let field = ActivityPublishingWizard.blockingField(stepIndex, draft) else { return nil }
            return CYPublishValidationIssue(
                id: "step-\(stepIndex)-\(field)",
                stepIndex: stepIndex,
                message: copy.message(for: field)
            )
        }
    }
}

/// Template 10/11/12 Merchant Light header combining `CYPublishStatusBar` (what is configured, what is missing,
/// whether it is saved, jump-to-step) with step dots from `pages/publish/activity`.
@MainActor struct ActivityPublishingWizardChrome: View {
    let step: Int
    let block: String?
    var issues: [CYPublishValidationIssue] = []
    var saveState: CYPublishSaveState = .unsavedChanges
    var isSubmittingReview: Bool = false
    var onSelectStep: ((Int) -> Void)? = nil
    var onSubmitReview: (() -> Void)? = nil

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private static let fieldOwned: Set<String> = ["name", "addressName", "startDate", "endDate", "categoryIds",
        "description", "imgUrl", "templateId", "collaborators", "ticket"]
    private static let ticketPrefixes = ["ticketName", "ticketPrice", "ticketStock", "ticketStart", "ticketEnd"]
    private var unownedBlock: String? {
        guard let block, !Self.fieldOwned.contains(block),
              !Self.ticketPrefixes.contains(where: { block.hasPrefix($0) }) else { return nil }
        return block
    }
    private var copy: CoreLoopCopy { CoreLoopCopy(locale: locale) }

    /// Design hand-off r1 CF-58 / CF-19 / CF-22: step progress under the nav (a visited step is tappable), one save
    /// status line, and no second primary or large in-content title. Errors stay inline under their fields; the one
    /// primary is the bottom bar's 下一步 / 发布.
    /// The MP step bar has no Apple control: closest is a `ProgressView` plus plain borderless step buttons.
    var body: some View {
        let current = ActivityPublishingWizard.clamp(step)
        let items = ActivityPublishingWizard.progress(current)
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            // vf 12-11 (MP publish/activity index.wxml:24-29, index.wxss `.step-dots`): one row of step dots under the
            // title — a 12rpx dot (done / current: primary text colour; todo: strong border) + the step name in caption,
            // the current one 600; 16rpx between steps, left-aligned. A visited step stays tappable to jump back.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
                : AnyLayout(HStackLayout(spacing: CYDS.Space.x2))
            layout {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Button { if index < current { onSelectStep?(index) } } label: {
                        HStack(spacing: CYDS.Space.x1) {
                            Circle()
                                .fill(item.state == "todo" ? CYDS.Tone.text3.opacity(0.5) : CYDS.Tone.text)
                                .frame(width: VFTP.rpx(12), height: VFTP.rpx(12))
                                .accessibilityHidden(true)
                            Text(Self.titleKey(item.key))
                                .cyText(.caption, weight: item.state == "current" ? .semibold : .regular)
                                .foregroundStyle(item.state == "current" ? CYDS.Tone.text : CYDS.Tone.text3)
                        }
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(index >= current)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("publishModes.activity.wizard.progress." + item.key)
                    .accessibilityAddTraits(item.state == "current" ? .isSelected : [])
                }
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
            }
            HStack(spacing: CYDS.Space.x2) {
                Label { EditorKitText.text(chipState.key) } icon: { Image(systemName: chipState.symbol) }
                    .cyText(.caption)
                    .foregroundStyle(chipState.usesErrorColour ? CYColor.dangerText : CYDS.Tone.text3)
                    .accessibilityIdentifier("editorKit.saveChip")
                if let chipDetail {
                    chipDetail.cyText(.caption).foregroundStyle(CYDS.Tone.text3).lineLimit(1)
                }
                Spacer(minLength: 0)
                if let onRetry = retryAction {
                    Button(action: onRetry) { EditorKitText.text("editorKit.retry") }
                        .buttonStyle(.cy(.text, fullWidth: false))
                        .accessibilityIdentifier("publishModes.activity.wizard.saveRetry")
                }
            }
            if let unownedBlock {
                Text(verbatim: ActivityPublishingWizardValidationPresentation(locale: locale).message(for: unownedBlock))
                    .font(.footnote)
                    .foregroundStyle(CYColor.dangerText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("publishModes.activity.wizard.validation")
            }
        }
        .padding(.bottom, CYDS.Space.x3)
        .accessibilityIdentifier("publishModes.activity.wizard.step." + String(current))
    }
    private var chipState: EditorSaveState {
        switch saveState {
        case .savedDraft: return .saved
        case .unsavedChanges: return .unsaved
        case .saveFailed: return .failed
        }
    }
    private var retryAction: (() -> Void)? {
        if case .saveFailed(_, let onRetry) = saveState { return onRetry }
        return nil
    }
    private var chipDetail: Text? {
        switch saveState {
        case .savedDraft(let updatedAt): return Text(verbatim: updatedAt)
        case .unsavedChanges: return nil
        case .saveFailed(let reason, _): return Text(verbatim: reason)
        }
    }
    private static func titleKey(_ key: String) -> LocalizedStringKey {
        switch key {
        case "basic": return "publishModes.wizard.step.basic"
        case "content": return "publishModes.wizard.step.content"
        case "ticket": return "publishModes.wizard.step.ticket"
        default: return LocalizedStringKey(key)
        }
    }
}

/// Mini-program bottom bar: Cancel (step 0) or Back on the left, Next or Review as the one primary action.
/// The last step opens the existing review, not a second publish.
@MainActor struct ActivityPublishingWizardNavigation: View {
    let step: Int
    let enabled: Bool
    let onCancel: () -> Void
    let onBack: () -> Void
    let onNext: () -> Void
    let onReview: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View {
        let current = ActivityPublishingWizard.clamp(step)
        // vf 12-11 (MP `.fabu-btn .wrap`): a content-width secondary (取消 / 上一步, MP 170rpx) then the primary taking the rest, 16rpx apart.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CYDS.Space.x2))
            : AnyLayout(HStackLayout(spacing: CYDS.Space.x2))
        layout {
            secondary(current, fullWidth: dynamicTypeSize.isAccessibilitySize)
            primary(current)
        }
    }
    @ViewBuilder private func secondary(_ current: Int, fullWidth: Bool) -> some View {
        if current == 0 {
            Button(action: onCancel) { Text("publishModes.cancel").frame(maxWidth: fullWidth ? CGFloat.infinity : nil) }
                .buttonStyle(.cy(.secondary, .l, fullWidth: fullWidth))
                .disabled(!enabled)
                .accessibilityIdentifier("publishModes.activity.wizard.cancel")
        } else {
            Button(action: onBack) { Text("publishModes.wizard.back").frame(maxWidth: fullWidth ? CGFloat.infinity : nil) }
                .buttonStyle(.cy(.secondary, .l, fullWidth: fullWidth))
                .disabled(!enabled)
                .accessibilityIdentifier("publishModes.activity.wizard.back")
        }
    }
    /// The one white primary: Next on steps 0-1, Review on the last step.
    private func primary(_ current: Int) -> some View {
        let advances = current < ActivityPublishingWizard.steps.count - 1
        let title: LocalizedStringKey = advances ? "publishModes.wizard.next" : "publishModes.review"
        let identifier = "publishModes.activity.\(advances ? "wizard.next" : "review")"  // UI tests: …wizard.next / …review
        return Button(action: advances ? onNext : onReview) { Text(title).frame(maxWidth: .infinity) }
            .buttonStyle(.cy(.primary, .l))
            .disabled(!enabled)
            .accessibilityIdentifier(identifier)
    }
}

/// Step 2 pre-publish / edit review summary card matching `pages/publish/activity/index.wxml` (`发布前摘要` / `修改摘要`).
@MainActor struct ActivityPublishingReviewSummaryCard: View {
    let rawSummary: ActivityPublishingWizard.ReviewSummary
    var merchantHost: Bool = false
    @Environment(\.locale) private var locale
    private var copy: CoreLoopCopy { CoreLoopCopy(locale: locale) }
    private var summary: ActivityPublishingWizard.ReviewSummary { copy.reviewSummary(rawSummary) }
    init(summary: ActivityPublishingWizard.ReviewSummary, merchantHost: Bool = false) {
        self.rawSummary = summary
        self.merchantHost = merchantHost
    }
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // vf 12-11 (MP `.publish-review`): heading label-size 700 primary, body lines caption secondary.
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(verbatim: summary.heading)
                .cyText(.label, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityIdentifier("publishModes.activity.reviewSummary.heading")

            if merchantHost {
                Text(verbatim: copy.merchantFreeTicketOnlyNotice)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("publishModes.activity.reviewSummary.merchantFreeNotice")
            }

            summaryRow(label: copy.t("名称", "Name"), value: summary.nameText, id: "name")
            summaryRow(label: copy.t("时间", "Time"), value: summary.timeText, id: "time")
            summaryRow(label: copy.t("地点", "Place"), value: summary.addressText, id: "address")
            summaryRow(label: copy.t("关联模板", "Linked template"), value: summary.templateText, id: "template")
            if let ticketText = summary.ticketSummaryText {
                summaryRow(label: copy.t("票种", "Tickets"), value: ticketText, id: "tickets")
            }

            Text(verbatim: summary.visibilityNotice)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("publishModes.activity.reviewSummary.visibility")
        }
        .padding(.vertical, VFTP.rpx(20))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("publishModes.activity.reviewSummary")
    }

    @ViewBuilder
    private func summaryRow(label: String, value: String, id: String) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: label).cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                Text(verbatim: value).cyText(.caption).foregroundStyle(CYDS.Tone.text2).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier("publishModes.activity.reviewSummary.\(id)")
        } else {
            LabeledContent {
                Text(verbatim: value)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            } label: {
                Text(verbatim: label)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
            }
            .accessibilityIdentifier("publishModes.activity.reviewSummary.\(id)")
        }
    }
}
