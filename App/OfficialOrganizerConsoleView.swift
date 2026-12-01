import SwiftUI
import UIKit

/// Official activity V2 organizer console (`pages/activity/official-organizer`): publish / pause / resume.
/// Not a top-level page: it is pushed from the official event detail and from 我发布的 rows. Permission
/// truth is the server's `publish-check`; every command is idempotent through a stored request id, and
/// only the server receipt (never a later state read) says whether it applied.
@MainActor final class OfficialOrganizerConsoleModel: ObservableObject {
    enum Phase: Equatable { case loading, signedOut, denied(String?), error, ready }
    struct Intent: Codable, Equatable { var requestId: String; var action: String; var fields: [String: String] }
    enum Outcome: Equatable { case applied(OfficialOrganizerAction), rejected(String), cancelled, notConfirmed(OfficialOrganizerAction) }

    let eventID: Int
    private let access: any OfficialOrganizerAccess
    private let defaults: UserDefaults
    @Published var phase: Phase = .loading
    @Published var refreshing = false
    @Published var state: OfficialOrganizerEventState?
    @Published var check = OfficialOrganizerCheck(known: false, blockers: [], risks: [])
    @Published var pause: [String: OfficialOrganizerPauseEntry] = [:]
    @Published var resumeReason = ""
    @Published var formError: (OfficialOrganizerAction, OfficialOrganizerFormError)?
    @Published var intent: Intent?
    @Published var busy = false
    @Published var outcome: Outcome?
    @Published var unconfirmedMessage: String?
    /// Request id kept on the recovery card until the player confirms a terminal result.
    @Published var recoveryRequestID: String?
    /// True when the event-state read returned no event (page-ready empty phase).
    @Published var eventMissing = false
    private var loadSeq = 0

    init(eventID: Int, access: any OfficialOrganizerAccess, defaults: UserDefaults = .standard) {
        self.eventID = eventID; self.access = access; self.defaults = defaults
        for f in OfficialOrganizerRules.pauseFields { pause[f] = OfficialOrganizerPauseEntry() }
        intent = loadIntent()
        recoveryRequestID = intent?.requestId
    }
    var availability: [OfficialOrganizerAction: OfficialOrganizerAvailability] { OfficialOrganizerRules.availability(state) }
    /// pages/activity/official-organizer/index projection. Unknown facts are an em dash; a server 0 stays "0".
    var snapshot: OfficialOrganizerConsoleSnapshot {
        let load: OfficialOrganizerConsoleLoad
        switch phase {
        case .loading: load = .loading
        case .error: load = .failed
        case .denied, .signedOut: load = .denied
        case .ready: load = .allowed(check, eventMissing ? nil : state)
        }
        return OfficialOrganizerConsoleSnapshot.resolve(enabled: true, load: load)
    }
    var hasPendingIntent: Bool { intent != nil }
    var controlsLocked: Bool { busy || intent != nil || refreshing }

    private var key: String { "cy-official-organizer-v1:\(access.accountID ?? 0):\(eventID)" }
    private func loadIntent() -> Intent? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Intent.self, from: $0) }
    }
    private func saveIntent(_ value: Intent?) {
        intent = value
        if let value, let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
        else { defaults.removeObject(forKey: key) }
    }

    func load() async {
        loadSeq += 1; let seq = loadSeq
        let hadSnapshot = phase == .ready
        if access.accountID == nil {
            // k60-states #110: a signed-out player gets the sign-in state, not the organizer denial.
            state = nil; phase = .signedOut; return
        }
        if hadSnapshot { refreshing = true } else { phase = .loading }
        defer { if seq == loadSeq { refreshing = false } }
        do {
            switch try await access.publishCheck(eventID: eventID) {
            case .denied(let message):
                guard seq == loadSeq else { return }
                state = nil; phase = .denied(message); return
            case .allowed(let result):
                guard seq == loadSeq else { return }
                check = result
            }
            let s = try await access.eventState(eventID: eventID)
            guard seq == loadSeq else { return }
            eventMissing = s == nil
            state = s ?? OfficialOrganizerEventState(status: nil, control: nil)
            phase = .ready
        } catch is CancellationError {
        } catch OfficialOrganizerFailure.unauthorized {
            guard seq == loadSeq else { return }
            state = nil; phase = .signedOut
        } catch {
            guard seq == loadSeq else { return }
            if !hadSnapshot { phase = .error }
        }
    }

    func validate(_ action: OfficialOrganizerAction) -> Bool {
        let error: OfficialOrganizerFormError?
        switch action {
        case .pause: error = OfficialOrganizerRules.validatePause(pause)
        case .resume: error = OfficialOrganizerRules.validateResume(reason: resumeReason)
        case .schedule: error = nil
        }
        formError = error.map { (action, $0) }
        return error == nil
    }
    func canStart(_ action: OfficialOrganizerAction) -> Bool {
        guard phase == .ready, !controlsLocked, availability[action]?.enabled == true else { return false }
        return action != .schedule || check.pass
    }

    /// Persists the exact intent before the first dispatch so a lost reply is queried, never re-created.
    func start(_ action: OfficialOrganizerAction) async {
        guard canStart(action), validate(action) else { return }
        outcome = nil; unconfirmedMessage = nil
        let fields = OfficialOrganizerRules.payload(action, pause: pause, resumeReason: resumeReason)
        let requestID = OfficialOrganizerCommand.newRequestID()
        recoveryRequestID = requestID
        saveIntent(Intent(requestId: requestID, action: action.rawValue, fields: fields))
        await send(.submit)
    }
    /// Terminal card (`APPLIED` / `REJECTED` / `CANCELLED`, and a read-back that still disagrees).
    /// An unknown request stays; only the result card goes away.
    func acknowledgeRecovery() {
        outcome = nil
        if intent == nil { recoveryRequestID = nil }
    }
    func send(_ mode: OfficialOrganizerCommandMode) async {
        guard let intent, let action = OfficialOrganizerAction(rawValue: intent.action), !busy else { return }
        busy = true; defer { busy = false }
        recoveryRequestID = intent.requestId
        let command = OfficialOrganizerCommand(eventID: eventID, action: action, requestId: intent.requestId, fields: intent.fields)
        let receipt = try? await access.command(command, mode: mode)
        guard let receipt else {
            unconfirmedMessage = "unknown"   // outcome unknown: keep the intent, never claim success or rollback
            return
        }
        unconfirmedMessage = nil
        switch receipt.state {
        case .applied:
            outcome = .applied(action)
            saveIntent(nil)
            clearForm(action)
            await load()
            if let state, !OfficialOrganizerRules.readBackMatches(action, state) { outcome = .notConfirmed(action) }
        case .rejected: outcome = .rejected(receipt.message); saveIntent(nil)
        case .cancelled: outcome = .cancelled; saveIntent(nil)
        }
    }
    private func clearForm(_ action: OfficialOrganizerAction) {
        switch action {
        case .pause: for f in OfficialOrganizerRules.pauseFields { pause[f] = OfficialOrganizerPauseEntry() }
        case .resume: resumeReason = ""
        case .schedule: break
        }
    }
}

struct OfficialOrganizerConsoleView: View {
    @StateObject private var model: OfficialOrganizerConsoleModel
    @Environment(\.locale) private var locale
    @State private var confirming: OfficialOrganizerAction?
    private var c: CoreLoopCopy { CoreLoopCopy(locale: locale) }
    @Environment(\.dismiss) private var dismissConsole
    @Environment(\.rootSignIn) private var rootSignIn
    /// MP `cy-field maxlength="200" show-count` on every organizer text field (R7-PC-C7-1).
    private static let fieldLimit = 200

    init(eventID: Int, access: any OfficialOrganizerAccess) {
        _model = StateObject(wrappedValue: OfficialOrganizerConsoleModel(eventID: eventID, access: access))
    }

    var body: some View {
        Group {
            switch model.phase {
            case .loading:
                // MP cy-state-shell kind="loading" title="正在确认主办身份": say what is loading.
                CYSkeleton(variant: .detail, label: "activityR3.official.organizer.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier("official.organizer.loading")
            case .signedOut:
                ContentUnavailableView {
                    Label { Text("activityR3.official.organizer.signedOutTitle") } icon: { Image(systemName: "person.crop.circle") }
                } description: {
                    Text("activityR3.official.organizer.signedOutDetail")
                } actions: { CYStateActions {
                    if rootSignIn.isAvailable {
                        Button { rootSignIn() } label: { Text("action.goSignIn") }
                            .buttonStyle(.cy(.primary, fullWidth: false))
                            .accessibilityIdentifier("official.organizer.signIn")
                    }
                    Button { Task { await model.load() } } label: { Text("action.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                } }
                    .accessibilityIdentifier("official.organizer.signedOut")
            case .denied(let reason):
                // R7-PC-C7-2 (MP official-organizer/index.wxml:26 primary="返回").
                ContentUnavailableView {
                    Label { Text("activityR3.official.organizer.deniedTitle") } icon: { Image(systemName: "lock") }
                } description: {
                    if let reason { Text(verbatim: c.tr(reason)) } else { Text("activityR3.official.organizer.deniedDefault") }
                } actions: { CYStateActions {
                    Button { dismissConsole() } label: { Text("action.back") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                } }
                    .accessibilityIdentifier("official.organizer.denied")
            case .error:
                ContentUnavailableView {
                    Label { Text("activityR3.official.organizer.errorTitle") } icon: { Image(systemName: "exclamationmark.triangle") }
                } description: {
                    Text("activityR3.official.organizer.errorDetail")
                } actions: { CYStateActions {
                    Button { Task { await model.load() } } label: { Text("action.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                } }
                    .accessibilityIdentifier("official.organizer.error")
            case .ready: content
            }
        }
        .navigationTitle(Text("official.organizer.title"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load() }
        .refreshable { await model.load() }
        .confirmationDialog(confirming.map { confirmTitle(for: $0) } ?? "",
                            isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } }),
                            titleVisibility: .visible, presenting: confirming) { action in
            Button(role: action == .schedule || action == .pause ? .destructive : nil) {
                confirming = nil
                Task { await model.start(action) }
            } label: { Text(verbatim: confirmButton(action)) }
            Button(role: .cancel) { confirming = nil } label: { Text(verbatim: appLocalized("action.cancel", locale: locale)) }
        } message: { action in
            Text(verbatim: ([confirmMessage(action)] + confirmConsequences(for: action).map(\.text)).joined(separator: "\n"))
        }
        .modifier(OfficialOrganizerOutcomeHaptics(outcome: model.outcome))
    }

    private var content: some View {
        List {
            // MP order: the command-recovery card sits at the top of the page, above the head card.
            if model.hasPendingIntent { recoverySection }
            // PC-C-7-3: say why controls are locked while the platform record is re-read (MP oo-sync line).
            if model.refreshing {
                Label("official.organizer.refreshing", systemImage: "arrow.triangle.2.circlepath")
                    .font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("official.organizer.refreshing")
            }
            headerSection
            snapshotSection
            if let o = model.outcome { outcomeSection(o) }
            publishSection
            // PC-C-7-2: only the form that applies (MP wx:if view.paused): paused → resume, running → pause.
            if model.state?.control == .paused { resumeSection } else { pauseSection }
            OfficialAttendanceSectionView(eventID: model.eventID, activityID: 0, organizer: true)
        }
        .accessibilityIdentifier("official.organizer.content")
    }

    private var headerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                // MP oo-head: title with the control badge on one row (stacked when it doesn't fit), then 生命周期.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        headerTitle
                        Spacer(minLength: 8)
                        controlBadge
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        headerTitle
                        controlBadge
                    }
                }
                (Text("activityR3.official.organizer.lifecycle")
                    + Text(LocalizedStringKey(OfficialPublishedPresentation.ownerStatusKey(model.state?.status))))
                    .font(.subheadline).foregroundStyle(.secondary)
                // R7-PC-C7-2 (MP index.wxml:38-39): 暂停原因 while paused; 最近恢复说明 while running.
                if model.state?.control == .paused {
                    if let r = model.state?.pausedReason, !r.isEmpty {
                        Text(verbatim: appLocalized("activityR3.official.organizer.pausedReasonPrefix", locale: locale) + r).font(.footnote)
                    }
                } else if let n = model.state?.resumeNote, !n.isEmpty {
                    Text(verbatim: appLocalized("activityR3.official.organizer.resumeNotePrefix", locale: locale) + n).font(.footnote)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("official.organizer.header")
        }
    }
    private var headerTitle: some View {
        Text(verbatim: model.state?.title.isEmpty == false ? model.state!.title : appLocalized("activityR3.official.organizer.untitled", locale: locale))
            .font(.headline)
            .fixedSize(horizontal: false, vertical: true)
    }
    /// MP cy-badge: warning tone while paused, neutral otherwise.
    private var controlBadge: some View {
        Text(verbatim: controlText)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(model.state?.control == .paused ? CYColor.warningText : Color.secondary)
            // An unread control state is drawn as "—"; VoiceOver says "Unknown" instead of "dash".
            .accessibilityLabel(model.state?.control == nil ? Text("growth.unknownValue") : Text(verbatim: controlText))
    }
    /// Page-model empty / unknown notice. R3: the blocker/risk count line is gone (the MP lists them in 发布活动).
    @ViewBuilder private var snapshotSection: some View {
        let snapshot = model.snapshot
        if snapshot.state == .empty {
            Section {
                Label("official.organizer.emptyNotice", systemImage: "tray")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier(snapshot.accessibilityIdentifier ?? "")
            }
        } else if snapshot.state == .unknown {
            Section {
                Label("official.organizer.unknownNotice", systemImage: "questionmark.circle")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier(snapshot.accessibilityIdentifier ?? "")
            }
        }
    }
    private var controlText: String {
        switch model.state?.control {
        case .normal: return appLocalized("activityR3.official.organizer.control.normal", locale: locale)
        case .paused: return appLocalized("activityR3.official.organizer.control.paused", locale: locale)
        case nil: return "—"
        }
    }

    @ViewBuilder private func outcomeSection(_ outcome: OfficialOrganizerConsoleModel.Outcome) -> some View {
        Section {
            switch outcome {
            case .applied(let a):
                Label(appliedText(a), systemImage: "checkmark.circle.fill").foregroundStyle(CYColor.successText)
            case .notConfirmed(let a):
                Label(String(format: appLocalized("activityR3.official.organizer.result.notConfirmed %@", locale: locale), actionName(a)),
                      systemImage: "exclamationmark.triangle.fill").foregroundStyle(CYColor.warningText)
            case .rejected(let message):
                Label(message.isEmpty ? appLocalized("activityR3.official.organizer.result.rejected", locale: locale) : c.tr(message),
                      systemImage: "xmark.octagon.fill").foregroundStyle(CYColor.dangerText)
            case .cancelled:
                Label(appLocalized("activityR3.official.organizer.result.cancelled", locale: locale), systemImage: "minus.circle")
            }
            if let id = model.recoveryRequestID { requestIDRow(id) }
            Button(appLocalized("activityR3.official.organizer.recovery.acknowledge", locale: locale)) { model.acknowledgeRecovery() }.frame(minHeight: 44)
                .accessibilityIdentifier("official.organizer.recovery.acknowledge")
        }
        .accessibilityIdentifier("official.organizer.result")
    }

    private var recoverySection: some View {
        Section {
            Text(appLocalized("activityR3.official.organizer.recovery.intro", locale: locale))
                .font(.subheadline)
            if let id = model.intent?.requestId ?? model.recoveryRequestID { requestIDRow(id) }
            if model.unconfirmedMessage != nil {
                Text(appLocalized("activityR3.official.organizer.recovery.unconfirmed", locale: locale)).font(.subheadline).foregroundStyle(.secondary)
            }
            Button(appLocalized("activityR3.official.organizer.recovery.query", locale: locale)) { Task { await model.send(.query) } }.frame(minHeight: 44)
            Button(appLocalized("activityR3.official.organizer.recovery.retry", locale: locale)) { Task { await model.send(.submit) } }.frame(minHeight: 44)
            Button(appLocalized("activityR3.official.organizer.recovery.cancel", locale: locale), role: .destructive) { Task { await model.send(.cancel) } }.frame(minHeight: 44)
            Text(appLocalized("activityR3.official.organizer.recovery.cancelNote", locale: locale))
                .font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } header: { Text(appLocalized("activityR3.official.organizer.recovery.header", locale: locale)) }
        .disabled(model.busy)
        .accessibilityIdentifier("official.organizer.recovery")
    }

    /// The kept request id, and a local-only copy. Shown for an unknown request and a terminal result.
    @ViewBuilder private func requestIDRow(_ id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: id)
                .font(.footnote.monospaced())
                .textSelection(.enabled)
                .accessibilityIdentifier("official.organizer.recovery.request")
            Button {
                UIPasteboard.general.setItems([["public.utf8-plain-text": id]],
                                              options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
            } label: {
                Text(verbatim: appLocalized("activityR3.official.organizer.recovery.copy", locale: locale)).frame(maxWidth: .infinity, minHeight: 44)
            }
            .accessibilityIdentifier("official.organizer.recovery.copy")
        }
    }

    private var publishSection: some View {
        Section {
            // MP oo-card: intro, then the check result (passed, or 未通过 + blockers), then 风险 lines.
            Text("activityR3.official.organizer.publishIntro").font(.subheadline).foregroundStyle(.secondary)
            if !model.check.known {
                Label("activityR3.official.organizer.checkUnknown", systemImage: "questionmark.circle")
                    .foregroundStyle(.secondary)
            } else if model.check.pass {
                Label(appLocalized("activityR3.official.organizer.checkPassed", locale: locale), systemImage: "checkmark.seal").foregroundStyle(CYColor.successText)
            } else {
                Text("activityR3.official.organizer.checkFailed").font(.subheadline)
            }
            ForEach(Array(model.check.blockers.enumerated()), id: \.offset) { _, text in
                Label(text, systemImage: "xmark.circle").foregroundStyle(CYColor.dangerText)
            }
            ForEach(Array(model.check.risks.enumerated()), id: \.offset) { _, text in
                Label { Text("activityR3.official.organizer.risk \(text)") } icon: { Image(systemName: "exclamationmark.triangle") }
                    .foregroundStyle(CYColor.warningText)
            }
            hintText(.schedule)
            actionButton(.schedule)
        } header: { Text(appLocalized("activityR3.official.organizer.action.schedule", locale: locale)) }
    }

    private var pauseSection: some View {
        Section {
            ForEach(OfficialOrganizerRules.pauseFields, id: \.self) { field in pauseField(field) }
            formErrorText(.pause)
            hintText(.pause)
            actionButton(.pause)
        } header: { Text("activityR3.official.organizer.pauseResumeHeader") }
    }
    private var resumeSection: some View {
        Section {
            // MP official-organizer/index.wxml:71 cy-field label 风险处理说明 (required) above the textarea.
            HStack(spacing: 2) {
                Text("activityR3.official.organizer.resume.label").font(.subheadline.weight(.semibold))
                Text(verbatim: "*").foregroundStyle(CYColor.dangerText).accessibilityHidden(true)
            }.accessibilityHidden(true)
            TextField(appLocalized("activityR3.official.organizer.resume.placeholder", locale: locale),
                      text: Binding(get: { model.resumeReason }, set: { model.resumeReason = String($0.prefix(Self.fieldLimit)) }), axis: .vertical)
                .lineLimit(2...5).disabled(model.controlsLocked)
                .accessibilityLabel(appLocalized("activityR3.official.organizer.resume.label", locale: locale))
                .accessibilityIdentifier("official.organizer.resume.reason")
            counter(model.resumeReason)
            formErrorText(.resume)
            hintText(.resume)
            actionButton(.resume)
        } header: { Text("activityR3.official.organizer.pauseResumeHeader") }
    }

    private func pauseField(_ field: String) -> some View {
        let presets = OfficialOrganizerRules.pausePresets[field] ?? []
        let binding = Binding(get: { model.pause[field] ?? OfficialOrganizerPauseEntry() }, set: { model.pause[field] = $0 })
        return VStack(alignment: .leading, spacing: 6) {
            // R7-PC-C7-1 (MP index.wxml:71 `oo-chips`, one tap picks a preset, a second clears it): the Apple control is a
            // menu Picker whose "—" row clears the preset.
            Picker(selection: Binding(get: { binding.wrappedValue.preset }, set: { binding.wrappedValue.preset = $0 })) {
                Text(verbatim: appLocalized("activityR3.official.organizer.preset.none", locale: locale)).tag("")
                ForEach(Array(presets.enumerated()), id: \.offset) { i, zh in
                    Text(verbatim: presetLabel(field, i, zh)).tag(zh)
                }
            } label: {
                Text(verbatim: fieldLabel(field))
            }
            .pickerStyle(.menu)
            TextField(appLocalized("activityR3.official.organizer.pause.extraPlaceholder", locale: locale),
                      text: Binding(get: { binding.wrappedValue.extra }, set: { binding.wrappedValue.extra = String($0.prefix(Self.fieldLimit)) }),
                      axis: .vertical)
                .lineLimit(1...4)
                .accessibilityLabel(fieldLabel(field))
            counter(binding.wrappedValue.extra)
        }
        .disabled(model.controlsLocked)
        .accessibilityIdentifier("official.organizer.pause.\(field)")
    }

    /// MP `show-count`: n/200 under the field.
    private func counter(_ text: String) -> some View {
        Text(verbatim: "\(text.count)/\(Self.fieldLimit)")
            .font(.caption).monospacedDigit().foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityLabel(Text("official.organizer.counter \(text.count) \(Self.fieldLimit)"))
    }
    private func actionButton(_ action: OfficialOrganizerAction) -> some View {
        Button {
            if model.canStart(action), model.validate(action) { confirming = action }
        } label: {
            HStack { if model.busy { ProgressView() }; Text(actionName(action)).frame(maxWidth: .infinity) }
        }
        .modifier(OfficialOrganizerActionButtonStyle(prominent: action == .schedule))
        .disabled(!model.canStart(action))
        .accessibilityIdentifier("official.organizer.\(action.rawValue)")
    }
    @ViewBuilder private func hintText(_ action: OfficialOrganizerAction) -> some View {
        if let hint = model.availability[action]?.hint {
            Text(hintCopy(hint)).font(.footnote).foregroundStyle(.secondary)
        }
    }
    @ViewBuilder private func formErrorText(_ action: OfficialOrganizerAction) -> some View {
        if let (a, e) = model.formError, a == action {
            // MP cy-inline-error title="还不能提交" + the rule that failed.
            VStack(alignment: .leading, spacing: 2) {
                Text("activityR3.official.organizer.formErrorTitle").font(.footnote.weight(.semibold))
                Text(formErrorCopy(e)).font(.footnote)
            }
            .foregroundStyle(CYColor.dangerText)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("official.organizer.formError")
        }
    }

    // MARK: copy
    private func actionName(_ a: OfficialOrganizerAction) -> String {
        switch a {
        case .schedule: return appLocalized("activityR3.official.organizer.action.schedule", locale: locale)
        case .pause: return appLocalized("activityR3.official.organizer.action.pause", locale: locale)
        case .resume: return appLocalized("activityR3.official.organizer.action.resume", locale: locale)
        }
    }
    private func appliedText(_ a: OfficialOrganizerAction) -> String {
        switch a {
        case .schedule: return appLocalized("activityR3.official.organizer.applied.schedule", locale: locale)
        case .pause: return appLocalized("activityR3.official.organizer.applied.pause", locale: locale)
        case .resume: return appLocalized("activityR3.official.organizer.applied.resume", locale: locale)
        }
    }
    private func confirmTitle(for action: OfficialOrganizerAction) -> String {
        let name = model.state?.title.isEmpty == false ? model.state!.title : appLocalized("activityR3.official.organizer.thisEvent", locale: locale)
        switch action {
        case .schedule: return String(format: appLocalized("activityR3.official.organizer.confirm.schedule %@", locale: locale), name)
        case .pause: return String(format: appLocalized("activityR3.official.organizer.confirm.pause %@", locale: locale), name)
        case .resume: return String(format: appLocalized("activityR3.official.organizer.confirm.resume %@", locale: locale), name)
        }
    }
    private func confirmConsequences(for action: OfficialOrganizerAction) -> [CYConfirmConsequence] {
        switch action {
        case .schedule:
            return [
                CYConfirmConsequence(systemImage: "calendar.badge.clock", text: appLocalized("official.organizer.schedule.c1", locale: locale)),
                CYConfirmConsequence(systemImage: "arrow.uturn.backward.circle", text: appLocalized("official.organizer.schedule.c2", locale: locale)),
                CYConfirmConsequence(systemImage: "exclamationmark.triangle", text: appLocalized("official.organizer.schedule.c3", locale: locale))
            ]
        case .pause:
            return [
                CYConfirmConsequence(systemImage: "person.crop.circle.badge.xmark", text: appLocalized("official.organizer.pause.c1", locale: locale)),
                CYConfirmConsequence(systemImage: "megaphone", text: appLocalized("official.organizer.pause.c2", locale: locale)),
                CYConfirmConsequence(systemImage: "clock", text: appLocalized("official.organizer.pause.c3", locale: locale))
            ]
        case .resume:
            return [
                CYConfirmConsequence(systemImage: "checkmark.shield", text: appLocalized("official.organizer.resume.c1", locale: locale)),
                CYConfirmConsequence(systemImage: "hourglass", text: appLocalized("official.organizer.resume.c2", locale: locale))
            ]
        }
    }
    private func confirmButton(_ a: OfficialOrganizerAction) -> String { actionName(a) }
    private func confirmMessage(_ a: OfficialOrganizerAction) -> String {
        switch a {
        case .schedule: return appLocalized("activityR3.official.organizer.confirmMessage.schedule", locale: locale)
        case .pause: return appLocalized("activityR3.official.organizer.confirmMessage.pause", locale: locale)
        case .resume: return appLocalized("activityR3.official.organizer.confirmMessage.resume", locale: locale)
        }
    }
    private func hintCopy(_ h: OfficialOrganizerHint) -> String {
        switch h {
        case .stateUnknown: return appLocalized("activityR3.official.organizer.hint.stateUnknown", locale: locale)
        case .alreadyPublished: return appLocalized("activityR3.official.organizer.hint.alreadyPublished", locale: locale)
        case .alreadyPaused: return appLocalized("activityR3.official.organizer.hint.alreadyPaused", locale: locale)
        case .notPaused: return appLocalized("activityR3.official.organizer.hint.notPaused", locale: locale)
        case .publishFirst: return appLocalized("activityR3.official.organizer.hint.publishFirst", locale: locale)
        case .ended: return appLocalized("activityR3.official.organizer.hint.ended", locale: locale)
        case .controlUnknown: return appLocalized("activityR3.official.organizer.hint.controlUnknown", locale: locale)
        }
    }
    private func formErrorCopy(_ e: OfficialOrganizerFormError) -> String {
        switch e {
        case .pauseIncomplete: return appLocalized("activityR3.official.organizer.form.pauseIncomplete", locale: locale)
        case .pauseTooLong: return String(format: appLocalized("activityR3.official.organizer.form.pauseTooLong %lld", locale: locale), OfficialOrganizerRules.planLimit)
        case .resumeMissing: return appLocalized("activityR3.official.organizer.form.resumeMissing", locale: locale)
        case .resumeTooLong: return String(format: appLocalized("activityR3.official.organizer.form.resumeTooLong %lld", locale: locale), OfficialOrganizerRules.reasonLimit)
        case .unknownAction: return appLocalized("activityR3.official.organizer.form.unknownAction", locale: locale)
        }
    }
    private func fieldLabel(_ f: String) -> String {
        switch f {
        case "reason": return appLocalized("activityR3.official.organizer.field.reason", locale: locale)
        case "impactScope": return appLocalized("activityR3.official.organizer.field.impactScope", locale: locale)
        case "alternativePlan": return appLocalized("activityR3.official.organizer.field.alternativePlan", locale: locale)
        default: return appLocalized("activityR3.official.organizer.field.notificationPlan", locale: locale)
        }
    }
    private func presetLabel(_ field: String, _ index: Int, _ zh: String) -> String {
        guard !c.isChinese else { return zh }
        let en: [String: [String]] = [
            "reason": ["Weather or safety", "Venue or partner merchant unavailable", "Event content or tasks need fixing"],
            "impactScope": ["All registered players", "Some nodes or tasks", "Players who haven't registered"],
            "alternativePlan": ["Continue as planned after resuming", "Rescheduled; time to be announced", "No alternative; closed until resumed"],
            "notificationPlan": ["In-app notice to all registered players", "Host will post an announcement", "Minor impact; no separate notice"],
        ]
        return en[field]?[index] ?? zh
    }
}

/// Entry row shown only when the server's `publish-check` lets this account manage the event
/// (the mini-program shows the organizer entry in detail and 我发布的 only then).
struct OfficialOrganizerEntryRow: View {
    let eventID: Int
    let access: (any OfficialOrganizerAccess)?
    /// MP official-detail: the entry is its own 主办控制台 section with an explanation and an 打开主办控制台 action.
    var detailSection = false
    @State private var allowed = false
    @Environment(\.locale) private var locale
    var body: some View {
        Group {
            if allowed, let access, detailSection {
                Section {
                    Text("activityR3.official.detail.organizerEntry.copy")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    NavigationLink {
                        OfficialOrganizerConsoleView(eventID: eventID, access: access)
                    } label: {
                        Label("activityR3.official.detail.organizerEntry.open", systemImage: "slider.horizontal.3")
                            .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("official.organizer.entry.\(eventID)")
                } header: {
                    Text("official.organizer.title")
                }
            } else if allowed, let access {
                NavigationLink {
                    OfficialOrganizerConsoleView(eventID: eventID, access: access)
                } label: {
                    Label(CoreLoopCopy(locale: locale).t("主办控制台", "Organizer console"), systemImage: "slider.horizontal.3")
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("official.organizer.entry.\(eventID)")
            }
        }
        .task(id: eventID) {
            guard let access, access.enabled else { allowed = false; return }
            if case .allowed? = try? await access.publishCheck(eventID: eventID) { allowed = true } else { allowed = false }
        }
    }
}

/// Source `goRoam` jump (`pages/activity/official-detail/index.js`) for `.roamArrival` / `.roamLight` CTAs.
@MainActor struct OfficialDetailRoamJumpSection: View {
    let event: OfficialEvent
    let cta: OfficialDetailCTA
    var onOpenRoam: ((Int, String?) -> Void)? = nil
    @Environment(\.rootTabSwitch) private var rootTabSwitch

    private var canJumpToRoam: Bool {
        (cta == .roamArrival || cta == .roamLight) && (onOpenRoam != nil || rootTabSwitch.isAvailable)
    }

    var body: some View {
        if canJumpToRoam {
            Section {
                Button {
                    if let onOpenRoam {
                        onOpenRoam(event.id, nil)
                    } else if rootTabSwitch.isAvailable {
                        // ROAM-r11-1: carry the event into the live roam (MP goRoam `?eventId=&missionCode=`).
                        RoamOfficialEventHandoff.shared.hand(eventID: event.id, missionCode: nil)
                        rootTabSwitch(.roam)
                    }
                } label: {
                    Label {
                        Text(LocalizedStringKey(cta.key))
                    } icon: {
                        Image(systemName: "map.fill")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("official.detail.cta.roam")
            }
        }
    }
}

/// Source `onTapMission` Roam jump (`pages/activity/official-detail/index.js`) for signed-in `.verify` missions.
@MainActor struct OfficialMissionRoamJumpButton: View {
    let event: OfficialEvent
    let missionIndex: Int
    let action: OfficialDetailMissionAction
    var onOpenRoam: ((Int, String?) -> Void)? = nil
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.locale) private var locale

    private var canVerifyInRoam: Bool {
        event.signed == true && !event.paused && action == .verify && (onOpenRoam != nil || rootTabSwitch.isAvailable)
    }

    var body: some View {
        if canVerifyInRoam {
            Button {
                let code = event.missions.indices.contains(missionIndex) ? event.missions[missionIndex].code : nil
                if let onOpenRoam {
                    onOpenRoam(event.id, code)
                } else if rootTabSwitch.isAvailable {
                    // ROAM-r11-1: carry the event and mission into the live roam (MP goRoam).
                    RoamOfficialEventHandoff.shared.hand(eventID: event.id, missionCode: code)
                    rootTabSwitch(.roam)
                }
            } label: {
                Label(
                    CoreLoopCopy(locale: locale).t("去漫游完成", "Verify in Roam"),
                    systemImage: "location.magnifyingglass"
                )
                .font(.body.weight(.medium))
                .frame(minHeight: 44)
            }
            .accessibilityIdentifier("official.mission.roam.\(missionIndex)")
        }
    }
}


/// 发布活动 is the one prominent button; pause / resume are bordered.
private struct OfficialOrganizerActionButtonStyle: ViewModifier {
    let prominent: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if prominent { content.buttonStyle(.cy(.primary)) }
        else { content.buttonStyle(.cy(.secondary)) }
    }
}

extension OfficialOrganizerAction: @retroactive Identifiable {
    public var id: String { rawValue }
}

/// Next round item 2: publish / pause / resume receipts were silent. `.success` when the server applies the
/// command, `.warning` when it refuses it; cancelled and unknown stay silent (typed static conditions).
struct OfficialOrganizerOutcomeHaptics: ViewModifier {
    enum Kind: Equatable { case silent, applied, refused }
    let outcome: OfficialOrganizerConsoleModel.Outcome?
    private var kind: Kind {
        switch outcome {
        case .applied?, .notConfirmed?: return .applied
        case .rejected?: return .refused
        default: return .silent
        }
    }
    func body(content: Content) -> some View {
        content
            .cyHaptic(.success, trigger: kind, where: Self.applied)
            .cyHaptic(.warning, trigger: kind, where: Self.refused)
    }
    private static func applied(_ old: Kind, _ new: Kind) -> Bool { old != new && new == .applied }
    private static func refused(_ old: Kind, _ new: Kind) -> Bool { old != new && new == .refused }
}
