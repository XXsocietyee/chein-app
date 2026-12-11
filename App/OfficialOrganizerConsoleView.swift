import SwiftUI
import UIKit

/// vf 12-11: MP literals for pages/activity/official-organizer (rpx → pt = rpx × screen width / 750) and the one MP
/// surface no CYDS token carries: `--cy-bg-card` (.oo-card) on the black page.
fileprivate enum OfficialOrganizerMP {
    @MainActor static func rpx(_ v: CGFloat) -> CGFloat { v * UIScreen.main.bounds.width / 750 }
    static var surface: Color { Color.white.opacity(0.04) }
}

/// Official activity V2 organizer console (`pages/activity/official-organizer`): publish / pause / resume.
/// Not a top-level page: it is pushed from the official event detail and from 我发布的 rows. Permission
/// truth is the server's `publish-check`; every command is idempotent through a stored request id, and
/// only the server receipt (never a later state read) says whether it applied.
@MainActor final class OfficialOrganizerConsoleModel: ObservableObject {
    enum Phase: Equatable { case loading, signedOut, denied(String?), error, ready }
    struct Intent: Codable, Equatable { var requestId: String; var action: String; var fields: [String: String] }
    enum Outcome: Equatable { case applied(OfficialOrganizerAction, String), rejected(String), cancelled, notConfirmed(OfficialOrganizerAction) }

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
    /// A refresh failed after a snapshot was already on screen. The view toasts and clears this.
    @Published var staleSnapshotNotice = false
    /// The request this page just sent is still in flight, so the recovery card stays hidden.
    @Published var freshSubmit = false
    /// The signed-in account changed during a read. The error sub is 账号状态已变化，请重新加载.
    @Published var accountChanged = false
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
        let capturedAccount = access.accountID
        if capturedAccount == nil {
            // k60-states #110: a signed-out player gets the sign-in state, not the organizer denial.
            state = nil; accountChanged = false; phase = .signedOut; return
        }
        if hadSnapshot { refreshing = true } else { phase = .loading }
        defer { if seq == loadSeq { refreshing = false } }
        // pages/activity/official-organizer/index.js `_sameAccount`: a changed account drops the snapshot.
        // The access protocol exposes account id only; a token-only change stays in OfficialOrganizerHTTPAccess.
        func accountStillMatches() -> Bool {
            guard access.accountID == capturedAccount else {
                state = nil; accountChanged = true; phase = .error
                return false
            }
            return true
        }
        do {
            switch try await access.publishCheck(eventID: eventID) {
            case .denied(let message):
                guard seq == loadSeq, accountStillMatches() else { return }
                state = nil; accountChanged = false; phase = .denied(message); return
            case .allowed(let result):
                guard seq == loadSeq, accountStillMatches() else { return }
                check = result
            }
            let s = try await access.eventState(eventID: eventID)
            guard seq == loadSeq, accountStillMatches() else { return }
            eventMissing = s == nil
            state = s ?? OfficialOrganizerEventState(status: nil, control: nil)
            phase = .ready
            accountChanged = false
            staleSnapshotNotice = false
        } catch is CancellationError {
        } catch OfficialOrganizerFailure.unauthorized {
            guard seq == loadSeq else { return }
            if !accountStillMatches() { return }
            state = nil; accountChanged = false; phase = .signedOut
        } catch {
            guard seq == loadSeq else { return }
            if !accountStillMatches() { return }
            accountChanged = false
            // pages/activity/official-organizer/index.js: a later read that fails keeps the snapshot and toasts.
            if hadSnapshot { staleSnapshotNotice = true }
            else { phase = .error }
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
        freshSubmit = true
        await send(.submit)
        freshSubmit = false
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
            outcome = .applied(action, receipt.message)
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
    @State private var staleToast: String?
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
                    if model.accountChanged {
                        Text(verbatim: locale.pick("账号状态已变化，请重新加载", "The account changed. Load it again."))
                    } else {
                        Text("activityR3.official.organizer.errorDetail")
                    }
                } actions: { CYStateActions {
                    Button { Task { await model.load() } } label: { Text("action.retry") }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                } }
                    .accessibilityIdentifier("official.organizer.error")
            case .ready: content
            }
        }
        // MP cy-page-title 主办控制台: a large left title above every phase (std-refs CYLargeTitleHeader).
        .cyLargeTitle("official.organizer.title")
        .task { await model.load() }
        .refreshable { await model.load() }
        // MP cy-danger-confirm (dc-schedule / dc-pause / dc-resume) → v3 §7 tier 1 floating dialog.
        .cyFloatingDialog(isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } })) {
            if let action = confirming {
                CYFloatingDialog(
                    systemImage: confirmSymbol(action),
                    verbatimTitle: confirmTitle(for: action),
                    verbatimMessage: ([confirmMessage(action)] + confirmConsequences(for: action).map(\.text)).joined(separator: "\n"),
                    verbatimPrimary: confirmButton(action),
                    verbatimSecondary: appLocalized("action.cancel", locale: locale),
                    onPrimary: {
                        confirming = nil
                        Task { await model.start(action) }
                    },
                    onSecondary: { confirming = nil })
            }
        }
        .modifier(OfficialOrganizerOutcomeHaptics(outcome: model.outcome))
        .onChange(of: model.staleSnapshotNotice) { _, show in
            guard show else { return }
            staleToast = locale.pick("网络没连上，显示上次读到的状态", "The network didn't connect. Showing the last status we read.")
            model.staleSnapshotNotice = false
        }
        .cyToast(verbatimMessage: $staleToast)
    }

    /// MP official-organizer/index.wxml:30-91 top to bottom: recovery card, sync line, head card, result, 发布活动,
    /// 暂停与恢复, attendance. vf 12-11 (index.wxss): flat black page, 32 rpx sides, .oo-card 24 rpx apart, .oo-sec
    /// titles outside their cards, a 96 rpx .oo-bottom.
    private var content: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x3) {
                // MP order: the command-recovery card sits at the top of the page, above the head card.
                if model.hasPendingIntent, !(model.freshSubmit && model.busy) { recoverySection }
                // PC-C-7-3: say why controls are locked while the platform record is re-read (MP oo-sync line:
                // min-height --cy-btn-h, --cy-font-caption in --cy-text-secondary).
                if model.refreshing {
                    Text("official.organizer.refreshing")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: OfficialOrganizerMP.rpx(88), alignment: .leading)
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityIdentifier("official.organizer.refreshing")
                }
                headerSection
                snapshotSection
                if let o = model.outcome { outcomeSection(o) }
                publishSection
                // PC-C-7-2: only the form that applies (MP wx:if view.paused): paused → resume, running → pause.
                if model.state?.control == .paused { resumeSection } else { pauseSection }
                CYGroupedSectionCard {
                    OfficialAttendanceSectionView(eventID: model.eventID, activityID: 0, organizer: true)
                }
            }
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, OfficialOrganizerMP.rpx(96))
            // The identifier sits on the contained stack (a ScrollView's identifier is not exposed on iOS 27).
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("official.organizer.content")
        }
        .background(CYDS.Tone.bg)
        .scrollDismissesKeyboard(.interactively)
    }

    /// .oo-card: padding --cy-space-4, radius --cy-radius-lg, fill --cy-bg-card; lines 16 rpx apart (.oo-meta margin).
    private func organizerCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) { content() }
            .padding(CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(OfficialOrganizerMP.surface, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .padding(.horizontal, CYDS.Space.pageX)
    }
    /// .oo-sec (--cy-font-body 800, --cy-text-title; 48 rpx above, 16 rpx below) over its .oo-card.
    private func organizerSection<Content: View>(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(title)
                .cyText(.body, weight: .heavy)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityAddTraits(.isHeader)
            organizerCard(content)
        }
        .padding(.top, CYDS.Space.x3)
    }
    /// .oo-meta / .oo-item (--cy-font-label, line-height 1.5, --cy-text-secondary).
    private func metaLine(_ text: Text) -> some View {
        text
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.text3)
            .fixedSize(horizontal: false, vertical: true)
    }
    /// MP cy-inline-error: glyph, title (--cy-type-body 600, text-primary), sub (--cy-type-caption, text-secondary),
    /// inset --cy-space-2 / --cy-space-3, min-height --cy-btn-h, radius --cy-radius-md on the kind's soft fill.
    private func inlineError<Sub: View>(systemImage: String, tint: Color, fill: Color, title: Text,
                                        @ViewBuilder sub: () -> Sub) -> some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                title
                    .cyText(.body, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                sub()
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, CYDS.Space.x2)
        .padding(.horizontal, CYDS.Space.x3)
        .frame(minHeight: OfficialOrganizerMP.rpx(88))
        .background(fill, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
    }

    private var headerSection: some View {
        organizerCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                // MP oo-head: title with the control badge on one row (stacked when it doesn't fit), then 生命周期.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: CYDS.Space.x2) {
                        headerTitle
                        Spacer(minLength: CYDS.Space.x2)
                        controlBadge
                    }
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        headerTitle
                        controlBadge
                    }
                }
                metaLine(Text("activityR3.official.organizer.lifecycle")
                    + Text(LocalizedStringKey(OfficialPublishedPresentation.ownerStatusKey(model.state?.status))))
                // R7-PC-C7-2 (MP index.wxml:38-39): 暂停原因 while paused; 最近恢复说明 while running.
                if model.state?.control == .paused {
                    if let r = model.state?.pausedReason, !r.isEmpty {
                        metaLine(Text(verbatim: appLocalized("activityR3.official.organizer.pausedReasonPrefix", locale: locale) + r))
                    }
                } else if let n = model.state?.resumeNote, !n.isEmpty {
                    metaLine(Text(verbatim: appLocalized("activityR3.official.organizer.resumeNotePrefix", locale: locale) + n))
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("official.organizer.header")
        }
        .padding(.top, CYDS.Space.x2)
    }
    private var headerTitle: some View {
        Text(verbatim: model.state?.title.isEmpty == false ? model.state!.title : appLocalized("activityR3.official.organizer.untitled", locale: locale))
            .cyText(.cardTitle, weight: .bold)
            .foregroundStyle(CYDS.Tone.text)
            .fixedSize(horizontal: false, vertical: true)
    }
    /// MP cy-badge: warning tone while paused, neutral otherwise (v3 §4 status chip).
    private var controlBadge: some View {
        CYStatusChip(verbatim: controlText, tone: model.state?.control == .paused ? .warning : .neutral)
            // An unread control state is drawn as "—"; VoiceOver says "Unknown" instead of "dash".
            .accessibilityLabel(model.state?.control == nil ? Text("growth.unknownValue") : Text(verbatim: controlText))
    }
    /// Page-model empty / unknown notice. R3: the blocker/risk count line is gone (the MP lists them in 发布活动).
    @ViewBuilder private var snapshotSection: some View {
        let snapshot = model.snapshot
        if snapshot.state == .empty {
            organizerCard {
                metaLine(Text("official.organizer.emptyNotice"))
                    .accessibilityIdentifier(snapshot.accessibilityIdentifier ?? "")
            }
        } else if snapshot.state == .unknown {
            organizerCard {
                metaLine(Text("official.organizer.unknownNotice"))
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

    /// MP `oo-result`: the success box (.oo-result-ok: --cy-space-3 inset, --cy-radius-lg, success soft fill, title
    /// --cy-font-body 700 in success, 原请求号 below), or cy-inline-error kind="data" with 知道了.
    @ViewBuilder private func outcomeSection(_ outcome: OfficialOrganizerConsoleModel.Outcome) -> some View {
        Group {
            switch outcome {
            case .applied(let action, let message):
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: appliedTitle(action, message: message))
                        .cyText(.body, weight: .bold)
                        .foregroundStyle(CYColor.successText)
                        .fixedSize(horizontal: false, vertical: true)
                    outcomeFooter
                }
                .padding(CYDS.Space.x3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CYColor.successSoft, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            case .notConfirmed(let a):
                inlineError(systemImage: "exclamationmark.triangle.fill", tint: CYColor.warningText, fill: CYColor.warningSoft,
                            title: Text(verbatim: String(format: appLocalized("activityR3.official.organizer.result.notConfirmed %@", locale: locale), actionName(a)))) {
                    outcomeFooter
                }
            case .rejected(let message):
                inlineError(systemImage: "info.circle", tint: CYColor.infoText, fill: CYColor.infoSoft,
                            title: Text(verbatim: message.isEmpty ? appLocalized("activityR3.official.organizer.result.rejected", locale: locale) : c.tr(message))) {
                    outcomeFooter
                }
            case .cancelled:
                inlineError(systemImage: "info.circle", tint: CYColor.infoText, fill: CYColor.infoSoft,
                            title: Text(verbatim: appLocalized("activityR3.official.organizer.result.cancelled", locale: locale))) {
                    outcomeFooter
                }
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("official.organizer.result")
    }
    /// 原请求号 + 复制请求号, then the acknowledge action, under every result.
    @ViewBuilder private var outcomeFooter: some View {
        if let id = model.recoveryRequestID { requestIDRow(id, showsIdentifier: true) }
        Button { model.acknowledgeRecovery() } label: {
            Text(verbatim: appLocalized("activityR3.official.organizer.recovery.acknowledge", locale: locale))
        }
        .buttonStyle(.cy(.secondary))
        .accessibilityIdentifier("official.organizer.recovery.acknowledge")
    }

    private var recoverySection: some View {
        organizerCard {
            Text(verbatim: recoveryLabel)
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityAddTraits(.isHeader)
            // team-event-command.js default message. The request id is not printed; only 复制请求号.
            Text(verbatim: locale.pick(
                "原请求结果待确认；输入已保留，请查询或按原请求重试",
                "The original request is still unconfirmed. What you entered is kept. Query it, or retry that same request."))
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            if let id = model.intent?.requestId ?? model.recoveryRequestID { requestIDRow(id, showsIdentifier: false) }
            Button { Task { await model.send(.query) } } label: {
                Text(verbatim: appLocalized("activityR3.official.organizer.recovery.query", locale: locale))
            }
            .buttonStyle(.cy(.secondary))
            Button { Task { await model.send(.submit) } } label: {
                Text(verbatim: appLocalized("activityR3.official.organizer.recovery.retry", locale: locale))
            }
            .buttonStyle(.cy(.secondary))
            Button(role: .destructive) { Task { await model.send(.cancel) } } label: {
                Text(verbatim: appLocalized("activityR3.official.organizer.recovery.cancel", locale: locale))
            }
            .buttonStyle(.cy(.destructive))
            Text(appLocalized("activityR3.official.organizer.recovery.cancelNote", locale: locale))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .disabled(model.busy)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("official.organizer.recovery")
    }

    /// Pending card: copy only (PG-086). Result card: `原请求号：` plus the id.
    @ViewBuilder private func requestIDRow(_ id: String, showsIdentifier: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            if showsIdentifier {
                Text(verbatim: locale.pick("原请求号：\(id)", "Original request ID: \(id)"))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text3)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("official.organizer.recovery.request")
            }
            Button {
                UIPasteboard.general.setItems([["public.utf8-plain-text": id]],
                                              options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
            } label: {
                Text(verbatim: appLocalized("activityR3.official.organizer.recovery.copy", locale: locale))
                    .frame(minHeight: 44)
            }
            .buttonStyle(.cy(.text, fullWidth: false))
            .accessibilityIdentifier("official.organizer.recovery.copy")
        }
    }

    private var publishSection: some View {
        organizerSection(LocalizedStringKey("activityR3.official.organizer.action.schedule")) {
            // MP oo-card: intro, then the check result (passed, or 未通过 + blockers), then 风险 lines.
            metaLine(Text("activityR3.official.organizer.publishIntro"))
            if !model.check.known {
                metaLine(Text("activityR3.official.organizer.checkUnknown"))
            } else if model.check.pass {
                metaLine(Text(verbatim: appLocalized("activityR3.official.organizer.checkPassed", locale: locale)))
            } else {
                metaLine(Text("activityR3.official.organizer.checkFailed"))
            }
            ForEach(Array(model.check.blockers.enumerated()), id: \.offset) { _, text in
                // .oo-item--block: --cy-color-status-danger.
                Text(verbatim: text)
                    .cyText(.meta)
                    .foregroundStyle(CYColor.dangerText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(model.check.risks.enumerated()), id: \.offset) { _, text in
                metaLine(Text("activityR3.official.organizer.risk \(text)"))
            }
            hintText(.schedule)
            actionButton(.schedule)
        }
    }

    private var pauseSection: some View {
        organizerSection("activityR3.official.organizer.pauseResumeHeader") {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                ForEach(OfficialOrganizerRules.pauseFields, id: \.self) { field in pauseField(field) }
            }
            formErrorText(.pause)
            hintText(.pause)
            actionButton(.pause)
        }
    }
    private var resumeSection: some View {
        organizerSection("activityR3.official.organizer.pauseResumeHeader") {
            // MP official-organizer/index.wxml:71 cy-field label 风险处理说明 (required) above the textarea.
            CYField(label: appLocalized("activityR3.official.organizer.resume.label", locale: locale),
                    placeholder: appLocalized("activityR3.official.organizer.resume.placeholder", locale: locale),
                    text: Binding(get: { model.resumeReason }, set: { model.resumeReason = $0 }),
                    isRequired: true, maxLength: Self.fieldLimit, multiline: true,
                    isDisabled: model.controlsLocked)
                .accessibilityIdentifier("official.organizer.resume.reason")
            counter(model.resumeReason)
            formErrorText(.resume)
            hintText(.resume)
            actionButton(.resume)
        }
    }

    /// MP `oo-pause`: the field label, its preset chips (one tap picks, a second tap clears), then the extra text.
    private func pauseField(_ field: String) -> some View {
        let presets = OfficialOrganizerRules.pausePresets[field] ?? []
        let binding = Binding(get: { model.pause[field] ?? OfficialOrganizerPauseEntry() }, set: { model.pause[field] = $0 })
        let selected = binding.wrappedValue.preset
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            // .oo-pause-label: --cy-font-label 700 in --cy-text-title.
            Text(verbatim: fieldLabel(field))
                .cyText(.meta, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            // .oo-chips: wrapping, gap --cy-space-2 (not a sideways scroller).
            TemplateChipFlow(spacing: CYDS.Space.x2) {
                ForEach(Array(presets.enumerated()), id: \.offset) { i, zh in
                    CYFilterChip(verbatim: presetLabel(field, i, zh), systemImage: "", isSelected: selected == zh) {
                        binding.wrappedValue.preset = selected == zh ? "" : zh
                    }
                }
            }
            CYField(label: "",
                    placeholder: appLocalized("activityR3.official.organizer.pause.extraPlaceholder", locale: locale),
                    text: Binding(get: { binding.wrappedValue.extra }, set: { binding.wrappedValue.extra = $0 }),
                    maxLength: Self.fieldLimit, multiline: true,
                    isDisabled: model.controlsLocked)
            counter(binding.wrappedValue.extra)
        }
        .disabled(model.controlsLocked)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("official.organizer.pause.\(field)")
    }

    /// MP `show-count`: n/200 under the field.
    private func counter(_ text: String) -> some View {
        Text(verbatim: "\(text.count)/\(Self.fieldLimit)")
            .cyText(.caption)
            .monospacedDigit()
            .foregroundStyle(CYDS.Tone.text3)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityLabel(Text("official.organizer.counter \(text.count) \(Self.fieldLimit)"))
    }
    private func actionButton(_ action: OfficialOrganizerAction) -> some View {
        Button {
            if model.canStart(action), model.validate(action) { confirming = action }
        } label: {
            Text(actionName(action)).frame(maxWidth: .infinity)
        }
        .modifier(OfficialOrganizerActionButtonStyle(action: action, busy: model.busy))
        .disabled(!model.canStart(action))
        // .oo-btn: margin-top --cy-space-3 (the card's 16 rpx line gap + 8 rpx).
        .padding(.top, CYDS.Space.x1)
        .accessibilityIdentifier("official.organizer.\(action.rawValue)")
    }
    @ViewBuilder private func hintText(_ action: OfficialOrganizerAction) -> some View {
        if let hint = model.availability[action]?.hint {
            // .oo-hint: --cy-font-label in --cy-text-tertiary.
            Text(hintCopy(hint))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    @ViewBuilder private func formErrorText(_ action: OfficialOrganizerAction) -> some View {
        if let (a, e) = model.formError, a == action {
            // MP cy-inline-error kind="error" title="还不能提交" + the rule that failed.
            inlineError(systemImage: "exclamationmark.circle", tint: CYColor.dangerText, fill: CYColor.dangerSoft,
                        title: Text("activityR3.official.organizer.formErrorTitle")) {
                Text(formErrorCopy(e))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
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
    /// Result title is the server receipt. An empty receipt falls back to the existing applied sentence.
    private func appliedTitle(_ action: OfficialOrganizerAction, message: String) -> String {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? appliedText(action) : trimmed
    }
    /// Recovery card label: the action name, or 原操作 when the stored action is not one of the three.
    private var recoveryLabel: String {
        guard let raw = model.intent?.action, let action = OfficialOrganizerAction(rawValue: raw) else {
            return locale.pick("原操作", "Original action")
        }
        return actionName(action)
    }
    private func confirmTitle(for action: OfficialOrganizerAction) -> String {
        let name = model.state?.title.isEmpty == false ? model.state!.title : appLocalized("activityR3.official.organizer.untitled", locale: locale)
        switch action {
        case .schedule: return locale.pick("发布「\(name)」？", "Publish “\(name)”?")
        case .pause: return locale.pick("暂停「\(name)」？", "Pause “\(name)”?")
        case .resume: return locale.pick("恢复「\(name)」？", "Resume “\(name)”?")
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
                CYConfirmConsequence(systemImage: "megaphone", text: locale.pick(
                    "填写的通知策略不会自动群发，状态记为「待执行」，需要按策略另行通知",
                    "The notice plan is not sent automatically. It is marked pending and has to be sent separately.")),
                CYConfirmConsequence(systemImage: "clock", text: locale.pick(
                    "恢复前平台会重新检查主办、履约覆盖和时间窗口；到结束时间仍未恢复会直接转入待结算",
                    "Before resuming, the platform rechecks the organizer, fulfillment coverage, and the time window. If it is still paused at the end time, it goes straight to settlement."))
            ]
        case .resume:
            return [
                CYConfirmConsequence(systemImage: "checkmark.shield", text: locale.pick(
                    "恢复后活动按当前时间回到对应阶段(已排期/报名中/进行中)",
                    "After resuming, the event returns to the stage that matches the current time (scheduled, registration, or live).")),
                CYConfirmConsequence(systemImage: "hourglass", text: appLocalized("official.organizer.resume.c2", locale: locale))
            ]
        }
    }
    private func confirmButton(_ a: OfficialOrganizerAction) -> String { actionName(a) }
    private func confirmSymbol(_ a: OfficialOrganizerAction) -> String {
        switch a {
        case .schedule: return "calendar.badge.checkmark"
        case .pause: return "pause.circle"
        case .resume: return "play.circle"
        }
    }
    private func confirmMessage(_ a: OfficialOrganizerAction) -> String {
        switch a {
        case .schedule: return appLocalized("official.organizer.schedule.body", locale: locale)
        case .pause: return appLocalized("official.organizer.pause.body", locale: locale)
        case .resume: return appLocalized("official.organizer.resume.body", locale: locale)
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
                // MP official-detail `.od-section.od-section--divided`: a full-width surface section (28 / 26 rpx
                // inset, the system hairline on top), `.od-heading` (--cy-type-card-title 800), `.od-copy` (--cy-type-body,
                // text-secondary), then the `.od-organizer-entry` pill (--cy-btn-h, 20 rpx above, no glyph).
                VStack(alignment: .leading, spacing: 0) {
                    Text("official.organizer.title")
                        .cyText(.cardTitle, weight: .heavy)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text("activityR3.official.detail.organizerEntry.copy")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, OfficialOrganizerMP.rpx(18 + 14))
                    NavigationLink {
                        OfficialOrganizerConsoleView(eventID: eventID, access: access)
                    } label: {
                        Text("activityR3.official.detail.organizerEntry.open")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.secondary))
                    .padding(.top, OfficialOrganizerMP.rpx(20))
                    .accessibilityIdentifier("official.organizer.entry.\(eventID)")
                }
                .padding(.vertical, OfficialOrganizerMP.rpx(28))
                .padding(.horizontal, OfficialOrganizerMP.rpx(26))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(OfficialOrganizerMP.surface)
                .overlay(alignment: .top) { Divider() }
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


/// v3 §5: 发布活动 is the one white primary; 暂停活动 is the MP `variant="danger"` destructive capsule; 恢复活动 is the
/// stroked secondary. A command in flight shows the spinner inside the button at the same size.
private struct OfficialOrganizerActionButtonStyle: ViewModifier {
    let action: OfficialOrganizerAction
    let busy: Bool
    @ViewBuilder func body(content: Content) -> some View {
        switch action {
        case .schedule: content.buttonStyle(.cy(.primary, isLoading: busy))
        case .pause: content.buttonStyle(.cy(.destructive, isLoading: busy))
        case .resume: content.buttonStyle(.cy(.secondary, isLoading: busy))
        }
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
