import SwiftUI

/// A normal personal link using the existing, authenticated read composition. This
/// does not construct a service, issue a grant, or inherit cooperation write access.
@MainActor struct ProfileComplaintPreparationLink: View {
    @ObservedObject var session: AppSession
    /// Host hook (composition root, once the complaint report route is approved): return a submitter
    /// built from the gated `CoopFlowCoordinator`. nil (the default) keeps the honest "not available yet" state.
    @MainActor static var submitterFactory: (@MainActor (AppSession) -> (any ProfileComplaintSubmitting)?)?
    var body: some View {
        let _ = WP06ComplaintWrite.install()
        let revision = session.sessionRevision
        let owner = session.cooperationFlowReader.session
        NavigationLink {
            ProfileComplaintPreparationView(reader: session.cooperationFlowReader,
                isCurrent: { session.sessionRevision == revision && session.cooperationFlowReader.session == owner },
                submitter: Self.submitterFactory?(session))
                .id(revision)
        } label: { Label { Text("profile.complaint.title") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLcMegaphone) } }
            .accessibilityIdentifier("profile.complaint.open")
    }
}

/// `subpackageMember/complaint/index` for the page router (PLY-27-1): the same screen the 我的 row pushes.
@MainActor struct ProfileComplaintDeepLinkScreen: View {
    @ObservedObject var session: AppSession
    /// R7-MEM-27-1: the link can open this page signed out; 登录 presents the player sign-in, and the new
    /// session revision rebuilds (and so reloads) the page.
    @State private var showsSignIn = false
    var body: some View {
        let _ = WP06ComplaintWrite.install()
        let revision = session.sessionRevision
        let owner = session.cooperationFlowReader.session
        ProfileComplaintPreparationView(reader: session.cooperationFlowReader,
            isCurrent: { session.sessionRevision == revision && session.cooperationFlowReader.session == owner },
            submitter: ProfileComplaintPreparationLink.submitterFactory?(session),
            onSignIn: { showsSignIn = true })
            .id(revision)
            .cySheet(isPresented: $showsSignIn) {
                LoginView(intent: .player).environmentObject(session)
                    .cySheet(detents: [.large])
            }
    }
}

private struct ProfileComplaintPresentationKey: Hashable {
    let reader: ObjectIdentifier
    let accountID: Int?
    let epoch: UInt64?
    @MainActor init(_ reader: any CoopFlowReading) {
        self.reader = ObjectIdentifier(reader); accountID = reader.session?.accountID; epoch = reader.session?.epoch
    }
}
@MainActor struct ProfileComplaintPreparationView: View {
    let reader: any CoopFlowReading
    let isCurrent: @MainActor () -> Bool
    /// nil = the report route is not approved in this build; the review screen then says so honestly.
    let submitter: (any ProfileComplaintSubmitting)?
    /// MP complaint/index.wxml:19-21 登录 on the signed-out read. Nil keeps the state without a button.
    var onSignIn: (() -> Void)? = nil
    @Environment(\.scenePhase) private var scenePhase
    /// MP complaint/index.js:42-47 reloads on onShow. The screen below retires (and wipes the draft) when the app goes
    /// to the background, so a return to the foreground rebuilds it with fresh reads instead of a dead 页面已关闭 state.
    @State private var resumeEpoch = 0
    @State private var wasBackgrounded = false
    init(reader: any CoopFlowReading, isCurrent: @escaping @MainActor () -> Bool) {
        self.reader = reader; self.isCurrent = isCurrent; submitter = nil
    }
    init(reader: any CoopFlowReading, isCurrent: @escaping @MainActor () -> Bool, submitter: (any ProfileComplaintSubmitting)?,
         onSignIn: (() -> Void)? = nil) {
        self.reader = reader; self.isCurrent = isCurrent; self.submitter = submitter; self.onSignIn = onSignIn
    }
    var body: some View {
        ProfileComplaintPreparationScreen(reader: reader, isCurrent: isCurrent, submitter: submitter, onSignIn: onSignIn)
            .id(ProfileComplaintPresentationKey(reader))
            .id(resumeEpoch)
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { wasBackgrounded = true }
                else if phase == .active, wasBackgrounded { wasBackgrounded = false; resumeEpoch &+= 1 }
            }
    }
}
@MainActor private struct ProfileComplaintPreparationScreen: View {
    let reader: any CoopFlowReading
    @State private var model: ProfileComplaintPreparationController
    @State private var progress: ProfileComplaintProgressController
    @State private var submittedToast: LocalizedStringKey?
    @State private var sending: ProfileComplaintSubmissionController
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @FocusState private var focused: Field?
    @State private var complaintPicker: ProfileComplaintPickerSheet?
    private enum Field: Hashable { case reason, contact }
    private let onSignIn: (() -> Void)?
    private var reasonErrorMessage: String? {
        guard let validation = model.validation else { return nil }
        switch validation {
        case .reasonShort, .reasonLong:
            return appLocalized(String.LocalizationValue(validation.titleKey), locale: locale)
        default:
            return nil
        }
    }
    private var contactErrorMessage: String? {
        guard model.validation == .contactLong else { return nil }
        return appLocalized(String.LocalizationValue(ProfileComplaintValidation.contactLong.titleKey), locale: locale)
    }
    private var complaintSubmitPhase: CYSubmitPhase {
        switch sending.state {
        case .sending: return .working
        case .succeeded: return .done
        case .failed: return .failed
        default: return .idle
        }
    }
    init(reader: any CoopFlowReading, isCurrent: @escaping @MainActor () -> Bool, submitter: (any ProfileComplaintSubmitting)?,
         onSignIn: (() -> Void)? = nil) {
        self.reader = reader
        self.onSignIn = onSignIn
        _model = State(initialValue: .init(reader: reader, isCurrent: isCurrent))
        _sending = State(initialValue: .init(submitter: submitter))
        _progress = State(initialValue: .init(reader: reader, isCurrent: isCurrent))
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                // PLY-27-2: the page title is the bar's inline title (投诉与建议). MP complaint/index.wxml:16 has only the
                // cy-page-title, no subtitle line, so the content starts with the form.
                if !model.contextMatches {
                    CYGroupedSectionCard {
                        Text("profile.complaint.retired").cyText(.body).foregroundStyle(CYDS.Tone.text2)
                            .accessibilityIdentifier("profile.complaint.retired")
                    }
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else if let review = model.review {
                    reviewSection(review)
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                } else {
                    if model.isLoading && model.topics == nil {
                        // Source copy: 正在加载可投诉的活动. k60 #128 (P42): the first read is the form's own skeleton.
                        CYGroupedSectionCard { CYSkeleton(variant: .formSection, label: "profile.complaint.loadingTopics").accessibilityIdentifier("profile.complaint.loading") }
                    } else if model.isLoading {
                        // Re-read above the kept topics: inline busy row (P10).
                        CYGroupedSectionCard {
                            ProgressView { Text("profile.complaint.loadingTopics").cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                                .frame(maxWidth: .infinity).accessibilityIdentifier("profile.complaint.loading")
                        }
                    }
                    if let issue = model.issue {
                        CYGroupedSectionCard {
                            // mp-states r3 (MP complaint wxml:19-31): 登录后发起投诉与查看进展 · 登录, or 可投诉活动加载失败 with the
                            // reason under it and 重试 — the one state pattern (ContentUnavailableView, one system button).
                            ContentUnavailableView {
                                Label { Text(LocalizedStringKey(complaintStateTitleKey(issue))).accessibilityIdentifier("profile.complaint.issueTitle") } icon: {
                                    Image(systemName: issue == .signIn ? "person.crop.circle.badge.exclamationmark" : issue == .denied ? "lock" : "exclamationmark.triangle")
                                }
                            } description: {
                                // index.wxml:31 sub="{{errorMsg}}". issueSourceSubtitle is the server msg, or
                                // 可投诉活动加载失败，请重试, or 网络异常，请重试 for a network failure.
                                if issue == .failed, let subtitle = model.issueSourceSubtitle {
                                    Text(verbatim: subtitle)
                                        .accessibilityIdentifier("profile.complaint.issue")
                                } else if issue == .signIn {
                                    // index.js:176 401 → _showReadLogin fallback 请重新登录 (wxml:19 sub).
                                    Text(verbatim: appLocalized("profile.complaint.signInAgain", locale: locale))
                                        .accessibilityIdentifier("profile.complaint.issue")
                                }
                            } actions: { CYStateActions {
                                if issue == .failed || issue == .denied {
                                    Button("action.retry") { Task { await model.load() } }
                                        .buttonStyle(.cy(.secondary))
                                        .disabled(model.isLoading).accessibilityIdentifier("profile.complaint.retry")
                                } else if issue == .signIn, let onSignIn {
                                    // Error-state CTA = the capsule secondary (std-refs 1685); 关闭 owns the primary.
                                    Button("auth.signIn", action: onSignIn)
                                        .buttonStyle(.cy(.secondary))
                                        .accessibilityIdentifier("profile.complaint.signIn")
                                }
                            } }
                        }
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                    if let topics = model.topics {
                        if topics.isEmpty && model.issue == nil && !model.isLoading {
                            CYGroupedSectionCard {
                                // Native restyle r1 (spec §3.5): empty source list as a ContentUnavailableView.
                                ContentUnavailableView {
                                    Label { Text("profile.complaint.sourceEmpty").accessibilityIdentifier("profile.complaint.empty") } icon: {
                                        Image(systemName: "tray")
                                    }
                                }
                            }
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        } else if !topics.isEmpty {
                            editor(topics).disabled(!model.canEdit)
                                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                        }
                    }
                    // K50 (MP complaint wxml:85 `cp-history wx:if="{{!readAccess}}"`): 我的处理进展 is hidden while the page
                    // asks to sign in or the identity is denied; a topics read failure still shows it.
                    if model.contextMatches && model.issue != .signIn && model.issue != .denied {
                        CYGroupedSectionCard {
                            ProfileComplaintProgressSection(model: progress)
                        }
                        .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                }
            }
            .padding(.vertical, CYDS.Space.x3)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.review != nil)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.isLoading)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.topics?.count ?? -1)
        }
        .cyLiquidCanvas()
        .cyFloatingPrimary {
            floatingComplaintAction
        }
        .cyPushedChrome(domain: .player)
        .cyPageTitle("profile.complaint.pageTitle")
        // PLY-27-2 / X12: pushed page keeps the system back only; pull-down refresh replaces the toolbar ↻.
        .refreshable {
            guard model.review == nil, model.contextMatches, !model.isLoading else { return }
            focused = nil
            await model.load()
            await progress.load()
        }
        .task { await model.load() }
        .task { await progress.load() }
        .onChange(of: reader.session) { _, _ in model.retire(); sending.reset() }
        .onChange(of: reader.session) { _, _ in progress.retire() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { focused = nil; model.retire() }
        }
        .onDisappear { model.retire() }
        .onDisappear { progress.retire() }
        .onChange(of: scenePhase) { _, phase in if phase == .background { progress.retire() } }
        .privacySensitive()
        // PLY-27-4: mini-program toasts 投诉已提交, refreshes 我的处理进展 and goes back after 1.2 s.
        .onChange(of: sending.state == .succeeded) { _, succeeded in
            guard succeeded else { return }
            submittedToast = "profile.complaint.submit.done"
            Task {
                await progress.load()
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard sending.state == .succeeded else { return }
                model.retire(); sending.reset(); dismiss()
            }
        }
        .cyToast(message: $submittedToast, tone: .success)
        .cySheet(item: $complaintPicker) { picker in
            complaintPickerSheet(picker)
                .cySheet(detents: [.medium, .large])
        }
    }
    private func selectedTopic(_ topics: [ProfileComplaintTopic]) -> ProfileComplaintTopic? {
        guard let id = model.draft.topicID else { return nil }
        return topics.first { $0.id == id }
    }
    /// MP cp-field: 13 pt top label (required mark `*`), then the raised capsule value row with a trailing arrow.
    private func complaintPickerRow(label: LocalizedStringKey, isRequired: Bool, value: Text, isPlaceholder: Bool,
                                    identifier: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x1) {
                Text(label).cyText(.label).foregroundStyle(CYDS.Tone.text2)
                if isRequired {
                    Text(verbatim: "*").cyText(.label).foregroundStyle(CYDS.Tone.danger).accessibilityHidden(true)
                }
            }
            Button(action: action) {
                HStack(spacing: CYDS.Space.x2) {
                    value
                        .cyText(.body)
                        .foregroundStyle(isPlaceholder ? CYDS.Tone.text2 : CYDS.Tone.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.right")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, CYDS.Space.x4)
                .padding(.vertical, CYDS.Space.x3)
                .frame(minHeight: CYDS.Size.button)
                .background(CYDS.Tone.raised, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(CYPressScaleStyle())
            .accessibilityLabel(Text(label))
            .accessibilityValue(value)
            .accessibilityIdentifier(identifier)
        }
    }
    /// The two MP cy-sheets (index.wxml:102-113): picking an option selects it and closes the sheet.
    @ViewBuilder private func complaintPickerSheet(_ picker: ProfileComplaintPickerSheet) -> some View {
        switch picker {
        case .topic: complaintTopicSheet
        case .kind: complaintKindSheet
        }
    }
    private var complaintTopicSheet: CYPickerSheet<Int> {
        var options: [(id: Int, title: String, detail: String?)] = []
        for topic in model.topics ?? [] {
            let name = topic.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            options.append((id: topic.id, title: name.isEmpty ? appLocalized("profile.complaint.unnamed", locale: locale) : name, detail: nil))
        }
        return CYPickerSheet<Int>(
            title: "profile.complaint.pickTopicTitle",
            options: options,
            selection: Binding<Int?>(
                get: { model.draft.topicID },
                set: { value in
                    guard let value else { return }
                    noteDraftEdit { $0.topicID = value }
                }),
            onClose: { complaintPicker = nil }
        )
    }
    /// 选择投诉类型: the MP sheet is a plain five-option radio list (no search), so it stays a short grouped list.
    /// 清除选择 keeps the type optional once one is picked.
    private var complaintKindSheet: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                Text("profile.complaint.pickKindTitle")
                    .cyText(.sheetTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                CYGroupedCard {
                    ForEach(ProfileComplaintKind.allCases) { kind in
                        complaintKindOption(Text(LocalizedStringKey(kind.titleKey)), isSelected: model.draft.kind == kind) {
                            noteDraftEdit { $0.kind = kind }
                            complaintPicker = nil
                        }
                        .accessibilityIdentifier("profile.complaint.kind.\(kind.rawValue)")
                    }
                    if model.draft.kind != nil {
                        complaintKindOption(Text("searchMap.clearSelection"), isSelected: false) {
                            noteDraftEdit { $0.kind = Optional<ProfileComplaintKind>.none }
                            complaintPicker = nil
                        }
                        .accessibilityIdentifier("profile.complaint.kind.none")
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x5)
            .padding(.bottom, CYDS.Space.x4)
        }
        .background(CYDS.Tone.card.ignoresSafeArea())
        .presentationBackground(CYDS.Tone.card)
        .preferredColorScheme(.dark)
    }
    private func complaintKindOption(_ title: Text, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CYDS.Space.x2) {
                title
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                if isSelected {
                    Image(systemName: "checkmark")
                        .cyText(.bodyCompact, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, CYDS.Space.x4)
            .frame(minHeight: CYLiquid.rowHeight)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                        .fill(CYDS.Tone.raised)
                        .padding(.horizontal, CYDS.Space.x2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(CYPressScaleStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    private func complaintStateTitleKey(_ issue: ProfileComplaintReadIssue) -> String {
        switch issue {
        case .signIn: return "profile.complaint.state.signIn"
        case .failed: return "profile.complaint.state.failed"
        case .unavailable: return issue.titleKey
        case .denied: return "profile.complaint.state.denied"
        }
    }
    @ViewBuilder private var floatingComplaintAction: some View {
        if model.contextMatches {
            if model.review != nil {
                if sending.state != .succeeded, sending.isConfigured {
                    CYSubmitButton(
                        LocalizedStringKey(sending.state == .sending ? "profile.complaint.submit.sending" : "profile.complaint.submit.action"),
                        doneTitle: "profile.complaint.submit.done",
                        phase: complaintSubmitPhase,
                        kind: .primary,
                        fullWidth: true
                    ) {
                        if let review = model.review {
                            Task { await sending.send(review: review, isCurrent: { model.contextMatches }) }
                        }
                    }
                    .disabled(!sending.canSend(review: model.review))
                    .accessibilityIdentifier("profile.complaint.submit.action")
                }
            } else if let topics = model.topics, !topics.isEmpty {
                // PLY-27-3: one primary 提交投诉 (complaint/index.wxml:75-76). A configured draft posts from this
                // form (index.js:297). With no writer, beginReview stays on the local review screen.
                CYSubmitButton(
                    LocalizedStringKey(sending.isConfigured ? "profile.complaint.submit.action" : "profile.complaint.review"),
                    doneTitle: "profile.complaint.submit.done",
                    phase: complaintSubmitPhase,
                    kind: .primary,
                    fullWidth: true
                ) {
                    prepareAndSubmit(topics)
                }
                // PLY-27-6: MP complaint/index.js:283-287 keeps 提交投诉 disabled until a topic is chosen and the reason
                // has 5 characters; over-limit text still reaches the inline message on tap.
                .disabled(!model.canEdit || {
                    let blocking = model.draft.validation(topics: topics)
                    return blocking == .topic || blocking == .reasonShort
                }())
                .accessibilityIdentifier("profile.complaint.review")
            }
        }
    }

    private func editor(_ topics: [ProfileComplaintTopic]) -> some View {
        Group {
            // MP complaint/index.wxml:39-61: 投诉活动* and 投诉类型 are top-labelled picker rows; each tap opens its
            // cy-sheet (选择投诉活动 / 选择投诉类型) — here the Liquid Dark picker sheet.
            CYGroupedSectionCard {
                complaintPickerRow(label: "profile.complaint.topic", isRequired: true,
                                   value: selectedTopic(topics).map { topicLabel($0) } ?? Text("profile.complaint.chooseTopicPrompt"),
                                   isPlaceholder: selectedTopic(topics) == nil, identifier: "profile.complaint.topic") {
                    focused = nil; complaintPicker = .topic
                }
                complaintPickerRow(label: "profile.complaint.kind", isRequired: false,
                                   value: model.draft.kind.map { Text(LocalizedStringKey($0.titleKey)) } ?? Text("profile.complaint.chooseKindPrompt"),
                                   isPlaceholder: model.draft.kind == nil, identifier: "profile.complaint.kind") {
                    focused = nil; complaintPicker = .kind
                }
            }
            CYRevolutTextArea(
                label: appLocalized("profile.complaint.reason", locale: locale) + " *",
                text: Binding(get: { model.draft.reason }, set: { value in noteDraftEdit { $0.reason = value } }),
                placeholder: appLocalized("profile.complaint.reasonPlaceholder", locale: locale),
                errorMessage: reasonErrorMessage,
                maxLength: 500,
                minHeight: 132
            )
            .focused($focused, equals: .reason)
            .accessibilityLabel(Text("profile.complaint.reason"))
            .accessibilityIdentifier("profile.complaint.reason")
            .padding(.horizontal, CYDS.Space.pageX)
            CYRevolutField(
                label: appLocalized("profile.complaint.contact", locale: locale),
                text: Binding(get: { model.draft.contact }, set: { value in noteDraftEdit { $0.contact = value } }),
                placeholder: appLocalized("profile.complaint.contactPlaceholder", locale: locale),
                errorMessage: contactErrorMessage
            )
            .focused($focused, equals: .contact)
            .textInputAutocapitalization(.never)
            .submitLabel(.done)
            .accessibilityLabel(Text("profile.complaint.contact"))
            .accessibilityIdentifier("profile.complaint.contact")
            .padding(.horizontal, CYDS.Space.pageX)
            if let validation = model.validation, validation == .topic {
                Text(LocalizedStringKey(validation.titleKey))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.danger)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("profile.complaint.validation")
            }
            if case .failed(let failure) = sending.state {
                // index.wxml:73-74 cy-inline-error title 投诉没有提交, sub submitError, action 重试. The form stays.
                CYSectionFailure(detail: submitFailureDetail(failure)) {
                    Text("profile.complaint.notSubmittedTitle")
                        .accessibilityIdentifier("profile.complaint.submit.failure")
                } actions: {
                    Button("action.retry") { prepareAndSubmit(topics) }
                        .accessibilityIdentifier("profile.complaint.submit.retry")
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("profile.complaint.submit.inline")
            }
        }
    }
    /// index.js:279-288 clears submitError when the activity, type, reason, or contact changes.
    private func noteDraftEdit(_ update: (inout ProfileComplaintDraft) -> Void) {
        model.change(update)
        if case .failed = sending.state { sending.reset() }
    }
    /// index.js:297 submit() posts from the form. Validation toasts stay inline here. No writer keeps the local review.
    private func prepareAndSubmit(_ topics: [ProfileComplaintTopic]) {
        focused = nil
        if !model.beginReview() {
            switch model.validation {
            case .reasonShort, .reasonLong: focused = .reason
            case .contactLong: focused = .contact
            default: break
            }
            return
        }
        guard sending.isConfigured, let review = model.review else { return }
        model.continueEditing()
        guard sending.canSend(review: review) else { return }
        Task { await sending.send(review: review, isCurrent: { model.contextMatches }) }
    }
    /// index.js:335 / :341 / :346: server msg, 提交失败，请重试, 登录状态已失效，请重新进入, or 网络异常，请重试.
    private func submitFailureDetail(_ failure: ProfileComplaintSubmitFailure) -> Text {
        switch failure {
        case .rejected(let message?):
            let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return Text(verbatim: trimmed) }
            return Text("profile.complaint.submit.rejected")
        case .rejected(nil):
            return Text("profile.complaint.submit.rejected")
        case .network:
            return Text("profile.complaint.submit.network")
        case .signIn:
            return Text("profile.complaint.submit.signIn")
        case .notAvailable:
            return Text("profile.complaint.submit.notAvailable")
        case .ambiguous:
            return Text("profile.complaint.submit.ambiguous")
        }
    }
    private func reviewSection(_ review: ProfileComplaintReview) -> some View {
        Group {
            CYGroupedSectionCard("profile.complaint.reviewTitle") {
                topicLabel(review.topic).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text)
                Text(verbatim: review.reason).cyText(.body).foregroundStyle(CYDS.Tone.text)
                    .accessibilityIdentifier("profile.complaint.reviewText")
                if sending.state == .succeeded {
                    Label("profile.complaint.submit.done", systemImage: "checkmark.circle.fill")
                        .cyText(.body)
                        .foregroundStyle(CYColor.successText)
                        .accessibilityIdentifier("profile.complaint.submit.done")
                } else if !sending.isConfigured {
                    Text("profile.complaint.notSubmitted").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("profile.complaint.notSubmitted")
                }
            }
            if case .failed(let failure) = sending.state {
                CYGroupedSectionCard {
                    Text("profile.complaint.notSubmittedTitle").cyText(.body).foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("profile.complaint.submit.failure")
                    submitFailureDetail(failure).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("profile.complaint.submit.serverMessage")
                }
            }
            VStack(spacing: CYDS.Space.x3) {
                if sending.state == .succeeded {
                    Button("action.close") { model.retire(); sending.reset(); dismiss() }
                        .buttonStyle(.cy(.primary))
                        .accessibilityIdentifier("profile.complaint.submit.close")
                } else {
                    Button { model.continueEditing() } label: {
                        Text("profile.complaint.continueEditing").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.secondary))
                    .disabled(sending.state == .sending)
                    .accessibilityIdentifier("profile.complaint.continueEditing")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }
    private func topicLabel(_ topic: ProfileComplaintTopic) -> Text {
        if let name = topic.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { return Text(verbatim: name) }
        return Text("profile.complaint.unnamed")
    }
}

/// complaint/index.js `pickerSheet`: which of the two option sheets is open.
private enum ProfileComplaintPickerSheet: String, Identifiable {
    case topic, kind
    var id: String { rawValue }
}
