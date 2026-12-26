import SwiftUI
import CheinDesign

/// View-local PII disappears with the form; the injected coordinator retains only the
/// operation lock/readback needed to prevent a dismissed request from being sent twice.
/// An UNKNOWN create retains its immutable retry payload only in this form lifetime.
@MainActor
final class ParticipantFormModel: ObservableObject {
    let reader: any ProfileReading
    let coordinator: ParticipantMutationCoordinator
    let id: Int?
    @Published var draft = ParticipantFormDraft()
    @Published private(set) var loading = true
    @Published private(set) var loaded = false
    @Published private(set) var issue: ParticipantScreenIssue?
    /// addressinfo.js getAddressInfo, only when opening an existing participant.
    @Published private(set) var openFailure: ParticipantAddressOpenFailure?
    @Published private(set) var operation: ParticipantMutationState = .idle
    @Published private(set) var readback: ParticipantReadbackState = .idle
    @Published var showConfirmation = false
    @Published private(set) var validationReview = ProfileParticipantValidationReview()
    private(set) var confirmationSummary = ""
    private(set) var confirmation: ParticipantConfirmation?
    @Published private(set) var originalCreateRetry: ParticipantOriginalCreateRetry?
    private var loadedIdentity: ProfileReadIdentity?
    private var generation: UInt64 = 0
    private var originalRetryIsActive = true
    /// mp-states r3: MP addressinfo.wxml:44 titles a rejected save 参与人信息没有保存 · 重试保存; a rejected delete keeps the shared title.
    @Published private(set) var lastMutationIsDelete = false
    /// ui-3 review 12-24 (#5): whether the form's root is on screen. Plain on purpose (no redraw): root `onAppear`
    /// sets it, root `onDisappear` clears it. A pop shows the root before the popped list disappears.
    var rootShown = false
    /// True after `disappear()` until the next `load()`, so a second clean-up is skipped.
    private(set) var hasLeft = false

    init(id: Int?, reader: any ProfileReading, coordinator: ParticipantMutationCoordinator) {
        self.id = id; self.reader = reader; self.coordinator = coordinator
    }
    var canSave: Bool {
        canMutate && draft.validation == nil
    }
    var canMutate: Bool { loaded && coordinator.canPrepare && loadedIdentity == coordinator.identity }
    var busy: Bool { operation == .submitting || readback == .loading }
    var hasCurrentProjection: Bool { loadedIdentity != nil && reader.identity == loadedIdentity && coordinator.identity == loadedIdentity }
    var canReadBack: Bool { reader.isConfigured && loadedIdentity != nil && reader.identity == loadedIdentity && reader.identity == coordinator.identity }
    var showsOwnedUnknown: Bool {
        guard reader.identity != nil, reader.identity == coordinator.identity else { return false }
        if case .outcomeUnknown = coordinator.state { return true }; return false
    }
    var canReviewForSave: Bool {
        canMutate && !busy && reader.isConfigured && coordinator.isConfigured
            && loadedIdentity != nil && reader.identity == loadedIdentity
    }
    var validationIssue: ProfileParticipantValidationField? {
        guard canReviewForSave else { return nil }
        return validationReview.issue(in: draft)
    }
    /// Invalid input only reveals local feedback. Valid input uses the original
    /// confirmation, never dispatching a mutation from this action.
    func reviewForSave() -> ProfileParticipantValidationField? {
        guard canReviewForSave else { return nil }
        let field = validationReview.request(in: draft)
        if field == nil { prepareSave() }
        return field
    }
    func sync() {
        if let originalCreateRetry, originalCreateRetry.identity != coordinator.identity { self.originalCreateRetry = nil }
        coordinator.synchronizeSession()
        operation = coordinator.state; readback = coordinator.readbackState
    }
    func load() async {
        coordinator.leaveScreen(confirmation: confirmation ?? originalCreateRetry?.confirmation)
        confirmation = nil; originalCreateRetry = nil; confirmationSummary = ""; showConfirmation = false
        generation &+= 1
        hasLeft = false
        let stamp = generation
        loaded = false; loading = true; issue = nil; openFailure = nil; draft = ParticipantFormDraft()
        validationReview = ProfileParticipantValidationReview()
        loadedIdentity = nil; sync()
        // A withdrawn write/read grant must not hide a still-owned original UNKNOWN.
        if showsOwnedUnknown { loadedIdentity = reader.identity; loading = false; return }
        guard reader.isConfigured, coordinator.isConfigured else { loading = false; return }
        guard let identity = reader.identity, identity == coordinator.identity else { loading = false; return }
        loadedIdentity = identity
        if case .outcomeUnknown = operation { loading = false; return }
        defer { if stamp == generation { loading = false } }
        do {
            let value: ParticipantFormDraft
            if let id {
                let detail = try await reader.profileParticipant(id: id)
                guard detail.id == id else { throw APIError.malformedResponse }
                value = ParticipantFormDraft(detail: detail)
            } else { value = ParticipantFormDraft() }
            guard stamp == generation, !Task.isCancelled, reader.identity == identity,
                  coordinator.identity == identity else { return }
            draft = value; loadedIdentity = identity; loaded = true
        } catch {
            guard stamp == generation, !Task.isCancelled, reader.identity == identity,
                  coordinator.identity == identity else { return }
            if id != nil { openFailure = ParticipantAddressOpenFailure(readError: error) }
            issue = ParticipantScreenIssue(error)
        }
    }
    func prepareSave() {
        guard canSave, let identity = loadedIdentity else { return }
        do {
            confirmation = try coordinator.prepare(.save(draft), expectedIdentity: identity)
            lastMutationIsDelete = false
            originalCreateRetry = confirmation.flatMap(ParticipantOriginalCreateRetry.init(confirmation:))
            confirmationSummary = draft.fullName.trimmingCharacters(in: .whitespacesAndNewlines)
                + "\n" + draft.mobilePhone.trimmingCharacters(in: .whitespacesAndNewlines)
            showConfirmation = true; issue = nil; sync()
        } catch { issue = ParticipantScreenIssue(error) }
    }
    func prepareDelete() {
        guard canMutate, let id, let identity = loadedIdentity else { return }
        do {
            confirmation = try coordinator.prepare(.delete(id: id), expectedIdentity: identity)
            lastMutationIsDelete = true
            confirmationSummary = draft.fullName + "\n" + draft.mobilePhone
            showConfirmation = true; issue = nil; sync()
        } catch { issue = ParticipantScreenIssue(error) }
    }
    /// r9 A6-02: MP addressinfo.wxml:49 `saveAddress` saves on tap with no modal, so a prepared save is
    /// committed straight away by the view; only delete keeps its confirm.
    var pendingIsSave: Bool {
        guard let confirmation else { return false }
        if case .save = confirmation.mutation { return true }
        return false
    }
    func cancelConfirmation() {
        if let confirmation { coordinator.cancelConfirmation(confirmation) }
        confirmation = nil; originalCreateRetry = nil; confirmationSummary = ""; showConfirmation = false; sync()
    }
    func confirmMutation() async -> Bool {
        guard let confirmation else { return false }
        let stamp = generation
        showConfirmation = false; operation = .submitting
        let result: ParticipantCoordinatorAction
        if case .save = confirmation.mutation {
            result = await SessionOfflineSyncModel.shared.performWriteOptIn(
                routes: ["/api/user/address/action"]
            ) {
                await coordinator.confirm(confirmation)
            }
        } else {
            result = await coordinator.confirm(confirmation)
        }
        guard generation == stamp, loadedIdentity == confirmation.identity,
              reader.identity == confirmation.identity, coordinator.identity == confirmation.identity else { return false }
        self.confirmation = nil; confirmationSummary = ""; sync()
        if case .outcomeUnknown = operation {} else { originalCreateRetry = nil }
        issue = ParticipantScreenIssue.feedback(for: result)
        return result == .applied && operation == .succeeded
    }
    var ownsOriginalCreateRetry: Bool {
        guard id == nil, let originalCreateRetry, loadedIdentity == originalCreateRetry.identity,
              reader.identity == originalCreateRetry.identity,
              coordinator.identity == originalCreateRetry.identity else { return false }
        return true
    }
    var canRetryOriginalCreate: Bool {
        guard originalRetryIsActive, ownsOriginalCreateRetry, !busy, let originalCreateRetry else { return false }
        return coordinator.canRetryOriginalCreate(originalCreateRetry)
    }
    func retryOriginalCreate() async -> Bool {
        guard canRetryOriginalCreate, let original = originalCreateRetry else { return false }
        let stamp = generation
        operation = .submitting; issue = nil
        let result = await coordinator.retryOriginalCreate(original)
        guard generation == stamp, ownsOriginalCreateRetry, originalCreateRetry == original else { return false }
        sync()
        issue = ParticipantScreenIssue.feedback(for: result)
        if result == .applied, operation == .succeeded,
           original.accepts(coordinator.savedParticipant) {
            originalCreateRetry = nil; return true
        }
        return false
    }
    /// Backgrounding retires callbacks, not the same-page immutable retry payload.
    /// No automatic resend occurs on foregrounding.
    func resumeOriginalCreateRetry() { originalRetryIsActive = true }
    func suspendOriginalCreateRetry() {
        originalRetryIsActive = false
        guard let original = originalCreateRetry else { return }
        generation &+= 1
        coordinator.leaveScreen(confirmation: original.confirmation)
        showConfirmation = false
        if let confirmation { coordinator.cancelConfirmation(confirmation) }
        confirmation = nil; confirmationSummary = ""; sync()
        if case .outcomeUnknown = operation {} else { originalCreateRetry = nil }
    }
    func readBack() async {
        guard canReadBack, let identity = loadedIdentity else { return }
        let stamp = generation
        readback = .loading; issue = nil
        let result = await coordinator.readBackUncertainOutcome()
        guard generation == stamp, loadedIdentity == identity,
              reader.identity == identity, coordinator.identity == identity else { return }
        sync()
        // A form opened while the lock was on is still empty: it loads now that the lock is gone.
        // Without the write grant there is no form to load, and the rows just read stay until the page is left.
        if !loaded, !showsOwnedUnknown, reader.isConfigured, coordinator.isConfigured { await load(); return }
        issue = ParticipantScreenIssue.feedback(for: result)
    }
    func disappear() {
        hasLeft = true
        generation &+= 1
        coordinator.leaveScreen(confirmation: confirmation ?? originalCreateRetry?.confirmation)
        originalCreateRetry = nil
        if let loadedIdentity { coordinator.discardReadback(expectedIdentity: loadedIdentity) }
        confirmation = nil; confirmationSummary = ""; showConfirmation = false
        draft = ParticipantFormDraft(); loaded = false; loadedIdentity = nil
        readback = .idle; issue = nil
        validationReview = ProfileParticipantValidationReview()
    }
}

@MainActor
struct ParticipantFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    /// Set by the kit guard (`cheinDirtyGuard`) when the presenter wraps this form in one: × asks first while dirty.
    @Environment(\.cheinRequestDismiss) private var requestDismiss
    @StateObject private var model: ParticipantFormModel
    @FocusState private var focusedField: ProfileParticipantValidationField?
    let onSaved: () -> Void
    let onCreated: (ProfileParticipant, ProfileReadIdentity) -> Void
    @State private var savedTick = 0
    /// r9 A6-01b: MP addressinfo.wxml:29-30 — when the account has a bound phone and this participant has no
    /// valid number of its own (`ownPhone`), the phone row shows that bound number read-only.
    let boundPhoneLoader: (() async -> String?)?
    @State private var boundPhone: ProfileParticipantPhone?
    @State private var ownPhone = false
    /// Native audit 1224 #4: the presenter's guard flag. True only while the draft differs from what was loaded
    /// (the blank form, or the bound phone) and nothing has been saved, so an untouched form closes without asking.
    let isDirty: Binding<Bool>?
    @State private var baseline: ParticipantFormDraft?
    /// #5: the sign-up's form pushes the +86 list inside its own `NavigationStack`; other hosts keep today's way.
    let pushesCountryList: Bool
    @State private var countryRequest: PhoneCountryPushRequest?

    /// addressinfo.js validateForm: empty name, empty phone, and a non-empty invalid phone are different sentences.
    private func addressInfoFieldErrorKey(_ field: ProfileParticipantValidationField) -> String {
        switch field {
        case .name:
            return "participant.form.field.name"
        case .phone:
            let phone = model.draft.mobilePhone.trimmingCharacters(in: .whitespacesAndNewlines)
            return phone.isEmpty ? "participant.form.field.phoneEmpty" : "participant.form.field.phoneInvalid"
        }
    }

    private func validationMessage(for field: ProfileParticipantValidationField) -> String? {
        guard model.validationIssue == field else { return nil }
        return appLocalized(String.LocalizationValue(stringLiteral: addressInfoFieldErrorKey(field)), locale: locale)
    }

    init(id: Int? = nil, reader: any ProfileReading, coordinator: ParticipantMutationCoordinator,
         onSaved: @escaping () -> Void = {},
         onCreated: @escaping (ProfileParticipant, ProfileReadIdentity) -> Void = { _, _ in },
         boundPhoneLoader: (() async -> String?)? = nil,
         isDirty: Binding<Bool>? = nil,
         pushesCountryList: Bool = false) {
        _model = StateObject(wrappedValue: ParticipantFormModel(id: id, reader: reader, coordinator: coordinator))
        self.onSaved = onSaved; self.onCreated = onCreated; self.boundPhoneLoader = boundPhoneLoader
        self.isDirty = isDirty
        self.pushesCountryList = pushesCountryList
    }

    /// Typed input that a swipe down or × would lose (#4). Pure, so the rule is pinned by a contract check.
    static func hasUnsavedInput(draft: ParticipantFormDraft, baseline: ParticipantFormDraft?, saved: Bool) -> Bool {
        guard let baseline, !saved else { return false }
        return draft != baseline
    }

    /// ui-3 review 12-24 (#5 follow-up): the root disappears while the +86 list is pushed; that is not a close.
    static func cleansUpOnDisappear(listOpen: Bool) -> Bool { !listOpen }

    /// The pushed list left. It closes the form only when the root did not come back and nothing cleaned up yet:
    /// back or edge swipe (flag set or cleared) shows the root first; a sheet closed over the open list does not.
    static func listLeavingClosesForm(rootShown: Bool, cleanedUp: Bool) -> Bool { !rootShown && !cleanedUp }

    /// Only hosts that push the list skip a reload, and only for a form already loaded for the current account.
    static func keepsLoadedForm(pushesCountryList: Bool, loaded: Bool, current: Bool) -> Bool {
        pushesCountryList && loaded && current
    }

    private func reportDirty() {
        guard let isDirty else { return }
        let value = Self.hasUnsavedInput(draft: model.draft, baseline: baseline, saved: savedTick > 0)
        if isDirty.wrappedValue != value { isDirty.wrappedValue = value }
    }

    /// Typed separately so the field call type-checks: nil keeps the field's own sheet.
    private var countryPusher: ((PhoneCountryPushRequest) -> Void)? {
        guard pushesCountryList else { return nil }
        let push: (PhoneCountryPushRequest) -> Void = { request in countryRequest = request }
        return push
    }

    /// MP addressinfo.js:59-72 `loadBoundPhone` + :107 `ownPhone`: a valid bound phone fills the form and
    /// locks the row, unless the participant being edited already carries its own valid number.
    /// Returns the number it put into the draft (nil when it put none), so the form's starting point takes it over.
    @discardableResult
    private func loadBoundPhone() async -> String? {
        guard model.loaded, boundPhone == nil, let boundPhoneLoader else { return nil }
        let own = model.id != nil && ProfileParticipantPhone(source: model.draft.mobilePhone) != nil
        guard let raw = await boundPhoneLoader(), let phone = ProfileParticipantPhone(source: raw) else { return nil }
        ownPhone = own
        boundPhone = phone
        if !own { model.draft.mobilePhone = phone.text; return phone.text }
        return nil
    }

    /// ui-3 review 12-24 (#4): the starting point is the loaded draft; the bound-phone read afterwards changes only the
    /// phone in it, so a name typed while that read runs still counts as unsaved.
    static func baselineAfterBoundPhone(_ baseline: ParticipantFormDraft?, boundPhone: String?) -> ParticipantFormDraft? {
        guard var value = baseline, let boundPhone else { return baseline }
        value.mobilePhone = boundPhone
        return value
    }

    /// The form that the lock kept empty starts here, as after its first load.
    private func readBack() async {
        let wasLoaded = model.loaded
        await model.readBack()
        guard !wasLoaded, model.loaded else { return }
        baseline = model.draft; reportDirty()
        let filled = await loadBoundPhone()
        baseline = Self.baselineAfterBoundPhone(baseline, boundPhone: filled); reportDirty()
    }

    /// r9 A6-02: the alert stays only for a non-save (delete) confirmation.
    private var deleteConfirmationShown: Binding<Bool> {
        Binding(get: { model.showConfirmation && !model.pendingIsSave },
                set: { model.showConfirmation = $0 })
    }

    /// MP addressinfo.wxml:45 重试保存 → `saveAddress`: the same review + save as the toolbar 保存.
    private func retrySaveAction() {
        focusedField = model.reviewForSave()
        if focusedField == nil, model.pendingIsSave { Task { await commitMutation() } }
    }

    /// Typed separately so the form type-checks: a rejected delete keeps the shared title (no 重试保存).
    private var saveRetryAction: (() -> Void)? {
        if model.lastMutationIsDelete { return nil }
        let retry: () -> Void = { retrySaveAction() }
        return retry
    }

    @MainActor private func commitMutation() async {
        if await model.confirmMutation() {
            if let row = model.coordinator.savedParticipant, let identity = model.coordinator.identity { onCreated(row, identity) }
            savedTick += 1
            // addressinfo.js toast duration and leave timer are both 1500ms.
            try? await Task.sleep(for: .milliseconds(1500))
            onSaved(); dismiss()
        }
    }

    /// The editing form, split out of `body` so it type-checks in reasonable time.
    @ViewBuilder private var editForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    CYRevolutField(
                        label: appLocalized("profile.participants.name", locale: locale),
                        text: $model.draft.fullName,
                        placeholder: appLocalized("participant.form.namePrompt", locale: locale),
                        errorMessage: validationMessage(for: .name)
                    )
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.next)
                    .focused($focusedField, equals: .name)
                    .onSubmit { focusedField = .phone }
                    .accessibilityIdentifier("participant.form.name")
                    .accessibilityHint(Text("participant.form.required"))

                    if let boundPhone, !ownPhone {
                        // MP `<input type="number" disabled value="{{boundPhone}}">`: the same capsule, read-only
                        // (floating label 手机号 over the bound number, dimmed like every disabled Liquid field).
                        CYRevolutField(
                            label: appLocalized("profile.participants.phone", locale: locale),
                            text: .constant(boundPhone.text)
                        )
                        .disabled(true)
                        .accessibilityIdentifier("participant.form.phone.bound")
                    } else {
                        // US launch r1: +86 / +1 picker; the draft keeps the server value (China bare digits, US E.164).
                        PhoneCountryField(
                            "profile.participants.phone",
                            wire: $model.draft.mobilePhone,
                            prompt: Text("participant.form.phonePrompt"),
                            identifier: "participant.form.phone",
                            focus: $focusedField,
                            equals: .phone,
                            errorMessage: validationMessage(for: .phone),
                            pushCountry: countryPusher
                        )
                        .submitLabel(.done)
                        .onSubmit {
                            focusedField = model.reviewForSave()
                            if focusedField == nil, model.pendingIsSave { Task { await commitMutation() } }
                        }
                    }

                    if let field = model.validationIssue {
                        Text(LocalizedStringKey(addressInfoFieldErrorKey(field)))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.danger)
                            .padding(.horizontal, CYDS.Space.x1)
                            .accessibilityIdentifier("profile.participantValidation.issue." + field.rawValue)
                    }
                }
                .disabled(model.operation.preventsNewMutation)

                if let issue = model.issue {
                    ParticipantIssueText(issue: issue)
                        .cyText(.bodyCompact)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CYDS.Space.x4)
                        .background(CYDS.Liquid.fieldError, in: RoundedRectangle(cornerRadius: CYLiquid.cardRadius, style: .continuous))
                }
                if model.operation == .submitting || savedTick > 0 {
                    // addressinfo.wxml progress: title 正在保存参与人信息 / 参与人信息已保存, sub 请勿离开本页.
                    // The saved title matches participant.form.savedToast. The saving title did not.
                    ParticipantSaveStatus(succeeded: savedTick > 0 && model.operation != .submitting)
                }
                CYScreenOfflineWriteBanner(
                    routes: ["/api/user/address/action"],
                    session: offlineWriteSession.session
                )
                ParticipantOperationSections(state: model.operation, readback: model.readback, canReadAgain: model.canReadBack, actionIssue: model.issue,
                                             saveRetry: saveRetryAction, hidesSubmittingProgress: true) {
                    Task { await readBack() }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x8)
        }
        .scrollDismissesKeyboard(.interactively)
        // MP addressinfo: cy-page-title 参与人信息 (subtitle="") — the Liquid large left title.
        .cyLargeTitle("profile.participants.title")
        // MP cy-footer-bar: one white primary pinned 16 pt above the safe area / keyboard; spinner while saving.
        .cyBottomCTA {
            Button {
                focusedField = model.reviewForSave()
                // r9 A6-02: MP addressinfo.wxml:49 saves on tap (progress → success), no confirm.
                if focusedField == nil, model.pendingIsSave { Task { await commitMutation() } }
            } label: {
                // The footer stays 保存参与人信息. Saving words are the progress title, not this button.
                Text(LocalizedStringKey(model.draft.validation == nil ? "participant.form.save" : "profile.participantValidation.check"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, fullWidth: true, isLoading: model.operation == .submitting))
            .disabled(!model.canReviewForSave)
            .accessibilityIdentifier("participant.form.save")
        }
    }

    /// mp-states r3 (MP global 登录): the root sign-in sheet cannot open over this sheet, so this sheet closes
    /// first and the root sheet opens once the dismissal has finished.
    private func signInFromSheet() {
        let signIn = rootSignIn
        model.disappear()
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            signIn()
        }
    }

    var body: some View {
        Group {
            if model.reader.identity == nil || model.coordinator.identity == nil {
                // addressinfo includes the same login gate: 登录后查看, no subtitle, 登录.
                ContentUnavailableView {
                    Label("nearby.mine.signInTitle", systemImage: "person.crop.circle.badge.exclamationmark")
                } actions: { CYStateActions {
                    if rootSignIn.isAvailable {
                        // The state's one action (CYStateActionButton), not a second screen primary.
                        CYStateActionButton(style: .primary, action: { signInFromSheet() }) { Text("mp.common.signIn") }
                            .accessibilityIdentifier("participantForm.signIn")
                    }
                } }
            } else if model.showsOwnedUnknown {
                ScrollView {
                    VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                        ParticipantOriginalCreateRetrySection(model: model) {
                            if let row = model.coordinator.savedParticipant, let identity = model.coordinator.identity { onCreated(row, identity) }
                            onSaved(); dismiss()
                        }
                        ParticipantOperationSections(state: model.coordinator.state, readback: model.coordinator.readbackState, canReadAgain: model.canReadBack, actionIssue: model.issue) {
                            Task { await readBack() }
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x4)
                    .padding(.bottom, CYDS.Space.x8)
                }
            } else if !model.reader.isConfigured || !model.coordinator.isConfigured {
                ContentUnavailableView {
                    Label("profile.unavailable", systemImage: "network.slash")
                } description: {
                    Text("auth.notConfigured")
                }
            } else if model.ownsOriginalCreateRetry && model.operation == .submitting {
                ScrollView {
                    VStack(spacing: CYDS.Space.x4) {
                        ParticipantSaveStatus(succeeded: false)
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x4)
                }
            } else if model.loading || (model.loaded && !model.hasCurrentProjection) {
                ScrollView {
                    VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                        CYSkeleton(variant: .formSection, label: "participant.form.loadingFirst") // k60 #96, P42; MP loading-label 正在读取参与人信息
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x4)
                }
                .accessibilityIdentifier("participant.form.loading")
            } else if !model.loaded {
                if let failure = model.openFailure {
                    ParticipantAddressOpenFailureView(failure: failure) { Task { await model.load() } }
                } else {
                    ParticipantLoadFailureView(issue: model.issue) { Task { await model.load() } }
                }
            } else {
                editForm
            }
        }
        .cyLiquidCanvas()
        .cyPushedChrome(domain: .player)
        .appNavigationTitle(key: "profile.participants.title") // MP addressinfo.json: 参与人信息 for add and edit alike
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    // #4: inside the kit guard × asks 放弃修改 / 继续编辑 while dirty; elsewhere it closes as before.
                    if let requestDismiss { requestDismiss() } else { model.disappear(); dismiss() }
                } label: {
                    Image(systemName: "xmark").accessibilityLabel(Text("action.cancel"))
                }
                .disabled(model.busy).accessibilityIdentifier("participant.form.cancel")
            }
        }
        .interactiveDismissDisabled(model.busy)
        // #5: on the body, which is always drawn (not inside the form's conditions).
        // ui-3 review 12-24: `item:` gives the page its own request while it slides away.
        .navigationDestination(item: $countryRequest) { request in
            PhoneCountryPickPage(request: request)
                // ui-3 review 12-24: decided by whether the root came back, not by the flag. A pop (row, back,
                // edge swipe) shows the root first; a sheet closed over the open list never shows it again.
                .onDisappear {
                    guard Self.listLeavingClosesForm(rootShown: model.rootShown, cleanedUp: model.hasLeft) else { return }
                    self.countryRequest = nil
                    model.disappear()
                }
        }
        // Native audit 1224 #20: through HapticsService, so 设置 › 触感反馈 off is obeyed.
        .cyHaptic(.success, trigger: savedTick)
        .cyDialogSheet("participant.form.confirmSave", isPresented: deleteConfirmationShown) {
            Button("participant.form.save") {
                Task { await commitMutation() }
            }
            Button("action.cancel", role: .cancel) { model.cancelConfirmation() }
        } message: {
            Text("participant.form.confirmSaveHint") + Text(verbatim: "\n\(model.confirmationSummary)")
        }
        .task(id: model.reader.identity) {
            // ui-3 review 12-24: coming back from the pushed +86 list re-runs this task; a form already loaded for
            // this account keeps its draft, validation, bound phone and dirty flag. An account change reloads.
            if Self.keepsLoadedForm(pushesCountryList: pushesCountryList, loaded: model.loaded,
                                    current: model.hasCurrentProjection) { return }
            baseline = nil; reportDirty()
            await model.load()
            baseline = model.loaded ? model.draft : nil; reportDirty()
            let filled = await loadBoundPhone()
            baseline = Self.baselineAfterBoundPhone(baseline, boundPhone: filled); reportDirty()
        }
        .onChange(of: model.draft) { _, _ in reportDirty() }
        .onChange(of: savedTick) { _, _ in reportDirty() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { model.resumeOriginalCreateRetry() }
            else { model.suspendOriginalCreateRetry() }
        }
        // ui-3 review 12-24: pushing the +86 list hides this root without closing the form; clean up only on a
        // real close (×, swipe down, saved, sign-in from the sheet).
        .onAppear { model.rootShown = true }
        .onDisappear {
            model.rootShown = false
            if Self.cleansUpOnDisappear(listOpen: countryRequest != nil) { model.disappear() }
        }
    }
}

struct ParticipantScreenIssue {
    let key: String
    let message: String?
    private(set) var tableName: String? = nil
    static func feedback(for action: ParticipantCoordinatorAction) -> ParticipantScreenIssue? {
        guard case .blocked(let reason) = action, reason != .readbackInProgress else { return nil }
        return ParticipantScreenIssue(reason)
    }
    init(_ error: Error) {
        let failure = error as? ProfileReadFailure
        if error as? APIError == .unauthorized || failure?.isUnauthorized == true {
            key = "auth.expired"; message = nil
        } else if let block = error as? ParticipantCoordinatorBlock {
            message = nil
            switch block {
            case .signedOut: key = "auth.expired"
            case .accountChanged: key = "participant.form.sessionChanged"
            case .unavailable: key = "participant.recovery.safetyUnavailable"; tableName = "ProfileParticipantRecovery"
            case .invalidForm: key = "participant.recovery.invalidForm"; tableName = "ProfileParticipantRecovery"
            case .pendingOperation: key = "participant.recovery.pendingOperation"; tableName = "ProfileParticipantRecovery"
            case .confirmationNoLongerValid: key = "participant.recovery.confirmationExpired"; tableName = "ProfileParticipantRecovery"
            case .cancelledBeforeDispatch: key = "participant.recovery.cancelledBeforeDispatch"; tableName = "ProfileParticipantRecovery"
            case .noUncertainOutcome: key = "participant.recovery.noUncertainOutcome"; tableName = "ProfileParticipantRecovery"
            case .readbackInProgress: key = "participant.recovery.readInProgress"; tableName = "ProfileParticipantRecovery"
            }
        } else {
            key = "profile.retryHint"
            message = failure?.message.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        }
    }
}

struct ParticipantIssueText: View {
    let issue: ParticipantScreenIssue
    var body: some View {
        if let message = issue.message { Text(verbatim: message).foregroundStyle(CYColor.dangerText) }
        else { Text(LocalizedStringKey(issue.key), tableName: issue.tableName).foregroundStyle(CYColor.dangerText) }
    }
}

/// addressinfo.js getAddressInfo (de13d8e3): request fail, a code-200 payload that cannot be used, or any other unsuccessful read.
enum ParticipantAddressOpenFailure: Equatable {
    case offline
    case incomplete
    case unavailable(String?)

    init(readError error: Error) {
        if error is URLError {
            self = .offline
        } else if error as? APIError == .malformedResponse {
            self = .incomplete
        } else if let failure = error as? ProfileReadFailure {
            let text = failure.message?.trimmingCharacters(in: .whitespacesAndNewlines)
            self = .unavailable(text?.isEmpty == false ? text : nil)
        } else {
            self = .unavailable(nil)
        }
    }
}

private struct ParticipantAddressOpenFailureView: View {
    let failure: ParticipantAddressOpenFailure
    let retry: () -> Void

    var body: some View {
        switch failure {
        case .offline:
            ContentUnavailableView {
                Label("participant.form.bootstrap.offline", systemImage: "exclamationmark.circle")
            } actions: { reload }
        case .incomplete:
            ContentUnavailableView {
                Label("participant.form.bootstrap.unavailable", systemImage: "exclamationmark.circle")
            } description: {
                Text("participant.form.bootstrap.incomplete")
            } actions: { reload }
        case .unavailable(let message):
            ContentUnavailableView {
                Label("participant.form.bootstrap.unavailable", systemImage: "exclamationmark.circle")
            } description: {
                if let message, !message.isEmpty { Text(verbatim: message) }
                else { Text("participant.form.bootstrap.failed") }
            } actions: { reload }
        }
    }

    private var reload: some View {
        CYStateActions {
            Button("action.reload", action: retry)
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("participant.form.reload")
        }
    }
}

struct ParticipantLoadFailureView: View {
    let issue: ParticipantScreenIssue?
    let retry: () -> Void
    var body: some View {
        ContentUnavailableView {
            Label("profile.loadFailed", systemImage: "exclamationmark.circle")
        } description: {
            if let issue { ParticipantIssueText(issue: issue) }
            else { Text("participant.form.sessionChanged") }
        } actions: { CYStateActions {
            Button("action.retry", action: retry)
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("participant.form.reload")
        } }
    }
}

/// Used in both forms and detail actions. An uncertain write exposes readback, never a
/// general retry-save/delete button. Only the original-create form has a separate
/// explicitly scoped retry. Readback never turns uncertainty into success.
struct ParticipantOperationSections: View {
    let state: ParticipantMutationState
    let readback: ParticipantReadbackState
    var canReadAgain: Bool = true
    var actionIssue: ParticipantScreenIssue? = nil
    /// mp-states r3: set only by the add/edit form after a rejected save (MP addressinfo.wxml:44
    /// cy-inline-error 参与人信息没有保存 · sub saveError · 重试保存). Delete / detail flows pass nil.
    var saveRetry: (() -> Void)? = nil
    /// The add/edit form paints the page progress title itself. Delete keeps the generic submitting row.
    var hidesSubmittingProgress: Bool = false
    let readAgain: () -> Void
    var body: some View {
        switch state {
        case .submitting:
            if hidesSubmittingProgress {
                EmptyView()
            } else {
                Section { ProgressView("participant.form.saving") }
            }
        case .rejected(let failure) where saveRetry != nil:
            Section {
                ContentUnavailableView {
                    Label("participant.form.saveRejected", systemImage: "exclamationmark.triangle")
                } description: {
                    if let message = failure.message, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(verbatim: message)
                    } else { Text("participant.form.rejectedHint") }
                } actions: { CYStateActions {
                    Button("participant.form.retrySave") { saveRetry?() }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("participant.form.retrySave")
                } }
                .accessibilityIdentifier("participant.form.saveRejected")
                if let row = RequestReferenceRow(pathFragment: "/api/user/") { row }
            }
        case .rejected(let failure):
            Section("participant.form.rejected") {
                if let message = failure.message, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(verbatim: message)
                } else { Text("participant.form.rejectedHint") }
                if let row = RequestReferenceRow(pathFragment: "/api/user/") { row }
            }
        case .notSent:
            Section { Text("participant.form.notSent") }
        case .outcomeUnknown:
            Section("participant.form.unknown") {
                Text("participant.form.unknownHint")
                if let actionIssue { ParticipantIssueText(issue: actionIssue).accessibilityIdentifier("participant.recovery.actionIssue") }
                if let row = RequestReferenceRow(pathFragment: "/api/user/") { row }
                Button("participant.form.readBack", action: readAgain)
                        .disabled(!canReadAgain || readback == .loading).accessibilityIdentifier("participant.form.readBack")
                if !canReadAgain { Text("participant.recovery.readUnavailable", tableName: "ProfileParticipantRecovery") }
            }
            switch readback {
            case .loading:
                Section { ProgressView("profile.loading") }
            case .unavailable:
                Section { Text("participant.form.readBackFailed") }
            case .received(let result):
                Section("participant.form.readBackTitle") {
                    switch result {
                    case .list(let rows):
                        if rows.isEmpty { ContentUnavailableView("profile.participants.empty", systemImage: "person.text.rectangle") }
                        ForEach(rows) { row in ParticipantReadbackRow(row: row) }
                    case .detail(let row): ParticipantReadbackRow(row: row)
                    }
                    Text("participant.form.readBackHint").foregroundStyle(.secondary)
                }
            case .idle: EmptyView()
            }
        default: EmptyView()
        }
    }
}

/// addressinfo.wxml `cy-progress-status`: title switches with `saveSucceeded`, sub stays 请勿离开本页.
private struct ParticipantSaveStatus: View {
    let succeeded: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if succeeded {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(CYDS.Tone.success)
                } else {
                    ProgressView()
                }
                Group {
                    if succeeded { Text("participant.form.savedToast") }
                    else { Text("participant.form.savingStatus") }
                }
                .cyText(.bodyCompact)
                .foregroundStyle(succeeded ? CYDS.Tone.success : CYDS.Tone.text2)
            }
            Text("participant.form.stayOnPage")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYLiquid.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("participant.form." + (succeeded ? "saved" : "savingStatus"))
    }
}

private struct ParticipantReadbackRow: View {
    let row: ProfileParticipant
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: ProfileParticipantDisplay.text(row.fullName)).cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
            Text(verbatim: ProfileParticipantDisplay.text(row.mobilePhone)).cyText(.numericBody).monospacedDigit().foregroundStyle(CYColor.textSecondary)
            if !row.oneLineAddress.isEmpty { Text(verbatim: row.oneLineAddress).foregroundStyle(.secondary) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
        .accessibilityElement(children: .combine)
    }
}
