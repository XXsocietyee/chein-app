import SwiftUI

// Mini-program `subpackageA/pages/video-bounty/index` (creator video bounty, author side).
// Tabs "my submissions" / "plays and accruals"; the submit form shows only when the page was opened from an ops campaign
// link (campaignKey + topicId). Accruals are record-only: payout stays OFF and is never written as withdrawable.

enum VideoBountyTab: String, CaseIterable, Identifiable, Hashable { case submissions, accruals; var id: String { rawValue } }

enum VideoBountyPlatform: String, CaseIterable, Identifiable, Hashable {
    case tiktok, reels, youtube
    var id: String { rawValue }
    /// Brand names stay verbatim in every language.
    var label: String {
        switch self {
        case .tiktok: "TikTok"
        case .reels: "Instagram Reels"
        case .youtube: "YouTube"
        }
    }
}

/// Server `statusLabel`; anything else maps to `.unknown` in the binding.
enum VideoBountyStatus: String, Equatable {
    case submitted = "SUBMITTED", underReview = "UNDER_REVIEW", approved = "APPROVED", rejected = "REJECTED"
    case revoked = "REVOKED", appealing = "APPEALING", cancelled = "CANCELLED", unknown = "UNKNOWN"

    var label: LocalizedStringKey {
        switch self {
        case .submitted: "mp.vb.status.submitted"
        case .underReview: "mp.vb.status.underReview"
        case .approved: "mp.vb.status.approved"
        case .rejected: "mp.vb.status.rejected"
        case .revoked: "mp.vb.status.revoked"
        case .appealing: "mp.vb.status.appealing"
        case .cancelled: "mp.vb.status.cancelled"
        case .unknown: "mp.vb.status.unknown"
        }
    }
}

struct VideoBountySubmissionRow: Identifiable, Equatable {
    let id: String
    let platform: VideoBountyPlatform?
    let sourceURL: String?
    let status: VideoBountyStatus
    /// Review note, only for REJECTED.
    let reviewNote: String?
    /// Counting window end, only for APPROVED (already formatted, e.g. "2026.11.30").
    let windowEndText: String?
    let canAppeal: Bool
    let canCancel: Bool
}

struct VideoBountyAccrualRow: Identifiable, Equatable {
    let id: String
    /// Formatted payable amount ("¥12.30" / "USD 3.00"); nil renders an em dash, never 0.
    let amountText: String?
    let views: Int?
    let groupViews: Int?
}

enum VideoBountyFormField: Equatable { case platform, sourceURL }

struct VideoBountyState: Equatable {
    var submissions: MPLoad<[VideoBountySubmissionRow]> = .loading
    var accruals: MPLoad<[VideoBountyAccrualRow]> = .loading
    var submitting = false
    /// Field-level error (platform missing / link missing), already localized by the binding or nil.
    var fieldError: (field: VideoBountyFormField, text: String)? = nil
    /// Reason-code sentence from a refused submit, or the "result pending" sentence after a network loss.
    var submitError: String? = nil
    /// Bumps after a successful submit so the view can clear the form and switch tabs.
    var submitRevision = 0
    /// PC-D-7-1: no session token. The page shows one sign-in gate (MP cy-access-gate kind=login), not two 读取失败.
    var signedOut = false

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.submissions == rhs.submissions && lhs.accruals == rhs.accruals && lhs.submitting == rhs.submitting
            && lhs.fieldError?.field == rhs.fieldError?.field && lhs.fieldError?.text == rhs.fieldError?.text
            && lhs.submitError == rhs.submitError && lhs.submitRevision == rhs.submitRevision
            && lhs.signedOut == rhs.signedOut
    }
}

/// Implemented by `VideoBountySessionModel`: `/api/video-bounty/submission/mine`, `/accrual/mine`, submit, appeal, cancel.
/// R9-PC-D7-2: MP subpackageA/pages/video-bounty/index.wxml has no attribution block, so the binding has no attribution reads.
@MainActor protocol VideoBountyBinding: AnyObject, Observable {
    var state: VideoBountyState { get }
    func load()
    func submit(campaignKey: String, topicID: String, platform: VideoBountyPlatform?, sourceURL: String, originGroupKey: String)
    func appeal(submissionID: String, note: String)
    func cancel(submissionID: String)
}

@MainActor struct VideoBountyHost: View {
    let binding: any VideoBountyBinding
    let campaignKey: String?
    let topicID: String?

    var body: some View {
        VideoBountyView(
            state: binding.state,
            campaign: campaignKey.flatMap { key in topicID.map { (key, $0) } },
            onLoad: { binding.load() },
            onSubmit: { binding.submit(campaignKey: $0, topicID: $1, platform: $2, sourceURL: $3, originGroupKey: $4) },
            onAppeal: { binding.appeal(submissionID: $0, note: $1) },
            onCancel: { binding.cancel(submissionID: $0) }
        )
        .task { binding.load() }
    }
}

struct VideoBountyView: View {
    @Environment(\.locale) private var locale
    let state: VideoBountyState
    /// (campaignKey, topicId) from the ops link. Nil hides the submit form.
    let campaign: (String, String)?
    let onLoad: () -> Void
    let onSubmit: (String, String, VideoBountyPlatform?, String, String) -> Void
    let onAppeal: (String, String) -> Void
    let onCancel: (String) -> Void

    @State private var tab: VideoBountyTab = .submissions
    @State private var platform: VideoBountyPlatform?
    @State private var sourceURL = ""
    @State private var groupKey = ""
    @State private var appealTarget: VideoBountySubmissionRow?
    @State private var cancelTarget: VideoBountySubmissionRow?
    /// Field and submit errors stay in the binding. These flags only hide a sentence the page already cleared.
    @State private var hideFieldError = false
    @State private var hideSubmitError = false
    /// Which write is in flight, so the toast can use that write's sentence when it finishes.
    @State private var pendingWrite: VideoBountyWrite?
    @State private var toastMessage: String?
    /// What the lists last painted. A reload does not replace it with a skeleton; the page waits for the new read.
    @State private var paintedSubmissions: MPLoad<[VideoBountySubmissionRow]> = .loading
    @State private var paintedAccruals: MPLoad<[VideoBountyAccrualRow]> = .loading
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn

    // R9-PC-D7-1 (native r2): an inset-grouped List; the submit fields are Form-style Section rows
    // (MP subpackageA/pages/video-bounty/index.wxml:12-30: platform tabs, 视频页链接, 原视频分组, 提交投稿).
    var body: some View {
        List {
            if state.signedOut {
                // PC-D-7-1: a permission problem is not a retryable error; 登录 opens the sign-in sheet over this page (mp-states r3).
                ContentUnavailableView {
                    // cy-access-gate kind=login paints 登录后查看. The longer signed-out sentence is not on this page.
                    Label { Text("mp.vb.gate.login", tableName: "VideoBounty") } icon: { Image(systemName: "person.crop.circle") }
                        .accessibilityIdentifier("videoBounty.signedOut")
                } actions: { CYStateActions {
                    if let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                        primaryButton(action: signIn) { Text("mp.common.signIn") }
                            .accessibilityIdentifier("videoBounty.signIn")
                    }
                } }
                .listRowBackground(Color.clear)
            } else {
                if let campaign { form(campaign) }
                Section {
                    Picker("mp.vb.title", selection: $tab) {
                        Text("mp.vb.tab.submissions").tag(VideoBountyTab.submissions)
                        Text("mp.vb.tab.accruals").tag(VideoBountyTab.accruals)
                    }
                    .cyAdaptiveSegmented()
                    .labelsHidden()
                    .accessibilityIdentifier("videoBounty.tab")
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                Section {
                    switch tab {
                    case .submissions: submissions
                    case .accruals: accruals
                    }
                }
                // R7-PC-D7-1 MP-first: subpackageA/pages/video-bounty/index.wxml has no campaign-ID attribution block.
            }
        }
        .listStyle(.insetGrouped)
        // Liquid Dark: grouped rows float on the black canvas with its warm glow.
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .refreshable { onLoad() }
        .navigationTitle("mp.vb.title")
        .navigationBarTitleDisplayMode(.inline) // PC-D-7-2: pushed page, inline title
        .onChange(of: state.submissions, initial: true) { _, load in
            guard !state.signedOut else { return }
            if case .loading = load { return }
            paintedSubmissions = load
        }
        .onChange(of: state.accruals, initial: true) { _, load in
            guard !state.signedOut else { return }
            if case .loading = load { return }
            paintedAccruals = load
        }
        .onChange(of: state.signedOut) { _, signedOut in
            if signedOut {
                paintedSubmissions = .loading
                paintedAccruals = .loading
            }
        }
        .onChange(of: platform) { _, _ in hideFieldError = true }
        .onChange(of: state.submitting) { wasSubmitting, submitting in
            guard wasSubmitting, !submitting, let write = pendingWrite else { return }
            pendingWrite = nil
            if let error = state.submitError {
                // Submit failures stay under the form. Appeal and cancel failures are toasts.
                guard write != .submit else { return }
                hideSubmitError = true
                toastMessage = error
            } else {
                toastMessage = MemberPopupCopy.table(write.successKey, table: "VideoBounty", locale: locale)
            }
        }
        .onChange(of: state.submitRevision) { _, _ in
            platform = nil; sourceURL = ""; groupKey = ""; tab = .submissions
        }
        .cyToast(verbatimMessage: $toastMessage)
        .cySheet(item: $appealTarget) { target in
            VideoBountyAppealSheet(onSubmit: { note in
                pendingWrite = .appeal
                onAppeal(target.id, note)
                appealTarget = nil
            }, onClose: { appealTarget = nil })
        }
        .cyDialogSheet(Text("mp.vb.cancel.title"), isPresented: Binding(get: { cancelTarget != nil }, set: { if !$0 { cancelTarget = nil } }), titleVisibility: .visible) {
            Button("mp.vb.cancel.confirm", role: .destructive) {
                if let target = cancelTarget {
                    pendingWrite = .cancel
                    onCancel(target.id)
                }
            }
            Button("mp.vb.cancel.keep", role: .cancel) {}
        } message: { Text("mp.vb.cancel.message") }
    }

    // MARK: Form (ops link only)

    /// v3 §5: the page's one white primary — 登录 while signed out, otherwise 提交投稿 (never both on screen).
    private func primaryButton<Title: View>(action: @escaping () -> Void, @ViewBuilder label: () -> Title) -> some View {
        Button(action: action, label: label)
            .buttonStyle(.cy(.primary))
    }

    @ViewBuilder private func form(_ campaign: (String, String)) -> some View {
        Section {
            // Platform chips paint only TikTok / Instagram Reels / YouTube. 请选择平台 appears after a submit with none chosen.
            HStack(spacing: CYSpacing.sm) {
                ForEach(VideoBountyPlatform.allCases) { item in
                    Button {
                        platform = item
                    } label: {
                        Text(verbatim: item.label)
                            .cyText(.label)
                            .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    }
                    .buttonStyle(.cyPressable)
                    .foregroundStyle(platform == item ? CYColor.textPrimary : CYColor.textSecondary)
                    .accessibilityAddTraits(platform == item ? .isSelected : [])
                }
            }
            .accessibilityIdentifier("videoBounty.platform")
            TextField("mp.vb.form.url", text: $sourceURL)
                .textContentType(.URL).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                .submitLabel(.next)
                .onChange(of: sourceURL) { _, value in
                    if value.count > 512 { sourceURL = String(value.prefix(512)) }
                    // onUrl clears the field error and the submit error. The group field does not.
                    hideFieldError = true
                    hideSubmitError = true
                }
                .accessibilityIdentifier("videoBounty.form.url")
            TextField("mp.vb.form.group", text: $groupKey)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .submitLabel(.done)
                .onChange(of: groupKey) { _, value in if value.count > 64 { groupKey = String(value.prefix(64)) } }
                .accessibilityIdentifier("videoBounty.form.group")
        } footer: {
            // Validation in the section footer (native r2), same texts as the MP inline errors.
            if let text = visibleFieldError {
                Text(verbatim: text).foregroundStyle(CYColor.dangerText)
            }
            if let error = visibleSubmitError {
                Text(verbatim: error).foregroundStyle(CYColor.dangerText)
            }
        }
        Section {
            primaryButton {
                hideFieldError = false
                hideSubmitError = false
                let link = sourceURL.trimmingCharacters(in: .whitespacesAndNewlines)
                if platform != nil, !link.isEmpty { pendingWrite = .submit }
                onSubmit(campaign.0, campaign.1, platform, link, groupKey.trimmingCharacters(in: .whitespacesAndNewlines))
            } label: {
                HStack {
                    Text("mp.vb.form.submit")
                    if state.submitting { Spacer(); ProgressView() }
                }
                .frame(maxWidth: .infinity)
            }
            .disabled(state.submitting)
            .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            .accessibilityIdentifier("videoBounty.form.submit")
        }
    }

    // MARK: Submissions

    @ViewBuilder private var submissions: some View {
        MPLoadSwitch(load: displayed(state.submissions, painted: paintedSubmissions), errorTitle: "mp.common.readFailed", identifier: "videoBounty.submissions", onRetry: onLoad) { rows in
            if rows.isEmpty {
                CYEmptyState(systemImage: "tray", "mp.vb.empty.submissions", messageIdentifier: "videoBounty.submissions.empty")
            } else {
                // R10-PC-D-N15: one List row per submission (MP subpackageA/pages/video-bounty/index.wxml list).
                ForEach(rows) { row in submissionRow(row) }
            }
        }
    }

    private func submissionRow(_ row: VideoBountySubmissionRow) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            // index.wxml paints one title: platform (or 视频) · status.
            submissionTitle(row)
                .cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let url = row.sourceURL, !url.isEmpty {
                Text(verbatim: url).cyText(.meta).foregroundStyle(CYColor.textSecondary).lineLimit(1).truncationMode(.middle)
                    .textSelection(.enabled)
            }
            if let end = row.windowEndText { Text("mp.vb.windowEnd \(end)").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
            if let note = row.reviewNote, !note.isEmpty { Text(verbatim: note).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
            // R7-PC-D7-1 MP-first: the MP submission row has no 成交归因 action.
            if row.canAppeal || row.canCancel {
                HStack(spacing: CYSpacing.lg) {
                    if row.canAppeal {
                        Button("mp.vb.appeal") { appealTarget = row }
                            .cyText(.label).frame(minHeight: CYSpacing.minTouchTarget)
                            .accessibilityIdentifier("videoBounty.appeal.\(row.id)")
                    }
                    if row.canCancel {
                        Button("mp.vb.cancel.confirm", role: .destructive) { cancelTarget = row }
                            .cyText(.label).foregroundStyle(CYColor.dangerText).frame(minHeight: CYSpacing.minTouchTarget)
                            .accessibilityIdentifier("videoBounty.cancel.\(row.id)")
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    // MARK: Accruals (record only)

    @ViewBuilder private var accruals: some View {
        MPLoadSwitch(load: displayed(state.accruals, painted: paintedAccruals), errorTitle: "mp.common.readFailed", identifier: "videoBounty.accruals", onRetry: onLoad) { rows in
            if rows.isEmpty {
                CYEmptyState(systemImage: "tray", "mp.vb.empty.accruals", messageIdentifier: "videoBounty.accruals.empty")
            } else {
                // Amount and the plays line on the left; each row paints 已记录（未开放兑付）. Payout stays off.
                ForEach(rows) { row in
                    LabeledContent {
                        Text("mp.vb.accrual.state", tableName: "VideoBounty")
                            .accessibilityIdentifier("videoBounty.payoutOff")
                    } label: {
                        VStack(alignment: .leading, spacing: CYSpacing.xs) {
                            Text(verbatim: paintedAmount(row.amountText))
                                .accessibilityLabel(row.amountText == nil ? Text("growth.unknownValue") : Text(verbatim: paintedAmount(row.amountText)))
                            Text("mp.vb.views \(MPText.orDash(row.views)) \(MPText.orDash(row.groupViews))")
                                .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                        }
                    }
                }
            }
        }
    }

    /// While a read is in flight, keep the skeleton, the rows, the empty line, or 读取失败 that is already painted.
    private func displayed<Row>(_ load: MPLoad<[Row]>, painted: MPLoad<[Row]>) -> MPLoad<[Row]> {
        if case .loading = load { return painted }
        return load
    }

    private var visibleFieldError: String? {
        guard !hideFieldError, let error = state.fieldError, error.field == .platform || error.field == .sourceURL else { return nil }
        return error.text
    }

    /// Appeal and cancel failures are toasts, so they do not also sit under the submit form.
    private var visibleSubmitError: String? {
        guard !hideSubmitError, pendingWrite != .appeal, pendingWrite != .cancel else { return nil }
        return state.submitError
    }

    private func submissionTitle(_ row: VideoBountySubmissionRow) -> Text {
        let status = Text(row.status.label)
        let separator = Text(verbatim: " · ")
        if let platform = row.platform { return Text(verbatim: platform.label) + separator + status }
        return Text("mp.vb.video") + separator + status
    }

    /// `video-bounty-view.js` accrualRow: `¥` or `CODE ` plus `money-format.js` decimalText. Unknown stays an em dash.
    private func paintedAmount(_ text: String?) -> String {
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return MPText.unknown }
        let painted = VideoBountyAmountPaint.display(text, locale: locale)
        return LocaleDisplay.yuanAmounts(in: painted, locale: locale)
    }
}

private enum VideoBountyWrite {
    case submit, appeal, cancel

    var successKey: String.LocalizationValue {
        switch self {
        case .submit: "mp.vb.toast.submitted"
        case .appeal: "mp.vb.toast.appealed"
        case .cancel: "mp.vb.toast.cancelled"
        }
    }
}

/// Trailing-zero trim from `chengyinhub-xcx/utils/money-format.js` `decimalText`, which this page's accrual row paints.
private enum VideoBountyAmountPaint {
    static func display(_ raw: String, locale: Locale) -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let yuan = LocaleDisplay.currencySymbol(currencyCode: "CNY", locale: locale)
        if text.hasPrefix(yuan) {
            let number = text.dropFirst(yuan.count).trimmingCharacters(in: .whitespaces)
            guard !number.isEmpty else { return text }
            return yuan + decimalText(String(number))
        }
        if let space = text.firstIndex(of: " ") {
            let code = String(text[..<space])
            let number = text[text.index(after: space)...].trimmingCharacters(in: .whitespaces)
            if !code.isEmpty, code.allSatisfy({ $0.isLetter && $0.isASCII }), !number.isEmpty {
                return code + " " + decimalText(String(number))
            }
        }
        return text
    }

    /// Whole yuan drops the fraction. A trailing zero drops one place. A real second digit stays.
    private static func decimalText(_ raw: String) -> String {
        let negative = raw.hasPrefix("-")
        let body = negative ? String(raw.dropFirst()) : raw
        guard body.range(of: #"^[0-9]+(?:\.[0-9]+)?$"#, options: .regularExpression) != nil else { return raw }
        let trimmed: String
        if let dot = body.firstIndex(of: ".") {
            var fraction = String(body[body.index(after: dot)...])
            while fraction.last == "0" { fraction.removeLast() }
            trimmed = fraction.isEmpty ? String(body[..<dot]) : String(body[..<dot]) + "." + fraction
        } else {
            trimmed = body
        }
        if negative, trimmed != "0" { return "-" + trimmed }
        return trimmed
    }
}

/// Appeal note (mini-program modal: editable, multiline, "explain why", required).
private struct VideoBountyAppealSheet: View {
    let onSubmit: (String) -> Void
    let onClose: () -> Void
    @State private var note = ""
    @State private var showsRequired = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            // R10-PC-D-N13: system Form on the system background; validation in the section footer.
            Form {
                Section {
                    TextField(text: $note, axis: .vertical) { Text("mp.vb.appeal.placeholder") }
                        .lineLimit(4...8)
                        .focused($focused)
                        .submitLabel(.done)
                        .onChange(of: note) { _, value in
                            showsRequired = false
                            // cy-modal-host textarea maxlength falls back to 140 when the page does not pass one.
                            if value.count > 140 { note = String(value.prefix(140)) }
                        }
                        .accessibilityIdentifier("videoBounty.appeal.note")
                } footer: {
                    if showsRequired { Text("mp.vb.appeal.required").foregroundStyle(CYColor.dangerText) }
                }
            }
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .navigationTitle(Text("mp.vb.appeal.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("action.cancel", action: onClose) }
                ToolbarItem(placement: .confirmationAction) {
                    CYTextPill("mp.vb.appeal.submit") {
                        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { showsRequired = true; return }
                        onSubmit(trimmed)
                    }
                    .accessibilityIdentifier("videoBounty.appeal.submit")
                }
            }
            .onAppear { focused = true }
        }
        .cySheet()
    }
}
