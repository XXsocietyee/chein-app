import SwiftUI

/// Owns the whole contextual read/choice/report lifetime; writes remain in the original coordinator.
@MainActor final class ClubActivityReportFlow: ObservableObject {
    let source: ClubActivityReportSource
    let reader: any ClubReading
    let access: any ClubGovernanceAccess
    private let sourceIsCurrent: () -> Bool
    private let namespace: String
    private let readerID: ObjectIdentifier
    @Published private(set) var choices: [ClubActivityReportChoice] = []
    @Published private(set) var target: ClubActivityReportTarget?
    @Published private(set) var loading = false
    @Published private(set) var failure: ClubGovernanceFailure?
    private var active = true
    private var generation: UInt64 = 0
    init(source: ClubActivityReportSource, reader: any ClubReading, access: any ClubGovernanceAccess,
         sourceIsCurrent: @escaping () -> Bool) {
        self.source = source; self.reader = reader; self.access = access; self.sourceIsCurrent = sourceIsCurrent
        namespace = access.storageNamespace; readerID = ObjectIdentifier(reader)
    }
    var isCurrent: Bool {
        active && sourceIsCurrent() && reader.isClubConfigured && access.isConfigured &&
        source.context.identity == reader.clubIdentity && source.context.identity == access.identity &&
        source.context.accessIdentity == ObjectIdentifier(access) && readerID == ObjectIdentifier(reader) &&
        source.context.authorizationGeneration == access.authorizationGeneration && namespace == access.storageNamespace
    }
    func close() { active = false; generation &+= 1; choices = []; target = nil; loading = false; failure = nil }
    private func readCurrent(_ revision: UInt64) async throws -> [ClubActivityReportChoice] {
        func check() throws {
            guard isCurrent, generation == revision, !Task.isCancelled else { throw CancellationError() }
        }
        try check()
        let club = try await reader.clubDetail(id: source.context.scope.clubID ?? 0, isCurrent: { [self] in
            isCurrent && generation == revision && !Task.isCancelled
        })
        try check()
        guard club.id == source.context.scope.clubID, club.canSeeMembers else { throw ClubGovernanceFailure.forbidden }
        // Re-read list membership and author as well as the public topic response.
        let topics = try await access.read(.topics, scope: source.context.scope, options: [:], check: check)
        try check()
        guard source.matches(club: club, snapshot: topics) else { throw ClubGovernanceFailure.targetChanged }
        let topic = try await access.read(.topicOverview, scope: source.scope, options: [:], check: check)
        try check()
        let rows = try source.activities(topic)
        try check()
        // MP listGroupCodeActivities drops self-host shells; reportTopicActivity keeps viewerCanReport !== false.
        let listed = topic.value["activityList"].array ?? []
        return rows.filter { choice in
            guard let activity = listed.first(where: { $0["id"].int == choice.id }) else { return false }
            return activity["selfHostShell"].bool != true && activity["viewerCanReport"].bool != false
        }
    }
    func load() async {
        guard isCurrent, !loading, target == nil else { return }
        generation &+= 1; let revision = generation; loading = true; choices = []; failure = nil
        defer { if generation == revision { loading = false } }
        do {
            let rows = try await readCurrent(revision)
            guard isCurrent, generation == revision else { return }
            choices = rows
            if rows.count == 1 { target = .init(source: source, choice: rows[0], choices: rows) }
        } catch { fail(error, revision: revision) }
    }
    func select(_ choice: ClubActivityReportChoice) async {
        guard isCurrent, !loading, target == nil, choices.contains(choice), choices.filter({ $0.id == choice.id }).count == 1 else { return }
        generation &+= 1; let revision = generation; loading = true; choices = []; failure = nil
        defer { if generation == revision { loading = false } }
        do {
            let rows = try await readCurrent(revision)
            guard isCurrent, generation == revision else { return }
            guard let selected = rows.first(where: { $0.id == choice.id }) else { throw ClubGovernanceFailure.targetChanged }
            choices = rows; target = .init(source: source, choice: selected, choices: rows)
        } catch { fail(error, revision: revision) }
    }
    /// Called before each original review and confirmation. A failed read never grants permission.
    func validate(_ expected: ClubActivityReportTarget) async throws {
        guard isCurrent, !loading, target == expected else { throw ClubGovernanceFailure.targetChanged }
        generation &+= 1; let revision = generation; loading = true
        defer { if generation == revision { loading = false } }
        do {
            let rows = try await readCurrent(revision)
            guard isCurrent, generation == revision, target == expected,
                  rows.filter({ $0.id == expected.choice.id }).count == 1,
                  rows.first(where: { $0.id == expected.choice.id }) == expected.choice else { throw ClubGovernanceFailure.targetChanged }
            choices = rows; failure = nil
        } catch {
            fail(error, revision: revision)
            throw error
        }
    }
    private func fail(_ error: Error, revision: UInt64) {
        guard active, generation == revision else { return }
        choices = []; failure = error as? ClubGovernanceFailure ?? .targetChanged
        // Keep immutable report draft on transient preflight failure; it cannot submit until revalidation succeeds.
        if !isCurrent { close() }
    }
}

@MainActor struct ClubActivityReportView: View {
    @ObservedObject var flow: ClubActivityReportFlow
    let coordinator: ClubGovernanceCoordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @State private var cases: ClubOpsCaseList?
    @State private var pageFailure: ClubGovernanceFailure?
    @State private var pageLoading = false
    @State private var pageGeneration: UInt64 = 0
    @State private var submitting = false
    @State private var reportDraft: ClubGovernanceFormDraft?
    @State private var factOpen = false
    @State private var factDraft = ""
    @State private var factError = false
    @State private var restoreFact = false
    @State private var toastText: String?
    @State private var toastTone: CYToastTone = .info
    @State private var loadStarted = false
    var body: some View {
        Group {
            if !flow.isCurrent { changedScreen }
            else if let target = flow.target { targetScreen(target) }
            else { unresolvedScreen }
        }
        // std-refs 12-10: Liquid Dark canvas behind the report lists (scroll ground hidden).
        .socialLiquidCanvas()
        // Report mode sets pageTitle to 活动 + 举报 before the form is ready, including missing-param.
        .navigationTitle(Text("clubOpsGov.caseType.REPORT_ACTIVITY", tableName: "ClubOpsGovernance"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) {
            Button { dismiss() } label: { Text("clubOpsGov.back", tableName: "ClubOpsGovernance") }
        } }
        .task { loadStarted = true; await flow.load() }
        .task(id: flow.target?.id) { if let target = flow.target { await loadCases(target) } }
        .onChange(of: flow.isCurrent) { _, current in if !current { close() } }
        .onChange(of: scenePhase) { _, phase in if phase != .active { close() } }
        .onChange(of: factOpen) { _, open in
            guard !open, restoreFact else { return }
            restoreFact = false
            factError = true
            factOpen = true
        }
        .onDisappear { flow.close(); coordinator.cancelReview() }
        .interactiveDismissDisabled(submitting)
        .cyToast(verbatimMessage: $toastText, tone: toastTone)
        .cyDialogSheet(Text("club.activityReport.dialogTitle"), isPresented: $factOpen, titleVisibility: .visible) {
            Button("club.activityReport.submitToPlatform") {
                let reason = factDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                guard ClubGovernanceReportPort.reasonIsValid(reason), let target = flow.target else {
                    restoreFact = true
                    return
                }
                factError = false
                Task { await submit(reason, target: target) }
            }
            .disabled(submitting)
            Button("action.cancel", role: .cancel) { factDraft = ""; factError = false }
        } message: {
            VStack(alignment: .leading, spacing: 4) {
                if let target = flow.target {
                    Text(verbatim: reportLabel(target.choice))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                TextField("", text: $factDraft, prompt: Text("club.activityReport.factPrompt"))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if factError {
                    Text("clubOpsGov.reasonRequired.report", tableName: "ClubOpsGovernance")
                        .font(.footnote)
                }
            }
        }
        .accessibilityIdentifier("club.activityReport.flow")
        .themeDomain(.player)
    }
    private var changedScreen: some View {
        ContentUnavailableView {
            Label("club.gov.changed", systemImage: "arrow.triangle.2.circlepath")
        }
    }
    /// Governance `mode=report` + `targetType=ACTIVITY` for one activity the card already chose.
    private func targetScreen(_ target: ClubActivityReportTarget) -> some View {
        Group {
            if let pageFailure {
                List { Section { failureBody(pageFailure, retry: { Task { await loadCases(target) } }) } }
            } else if cases == nil {
                List { CYSkeleton(variant: .row, label: "club.loading").listRowBackground(Color.clear) }
            } else {
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("club.activityReport.targetLabel")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text(verbatim: reportLabel(target.choice))
                                .font(.headline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("club.activityReport.target")
                        Button {
                            factDraft = ""
                            factError = false
                            restoreFact = false
                            factOpen = true
                        } label: { Text("club.gov.action.report") }
                            .disabled(submitting || pageLoading || flow.loading)
                            .buttonStyle(.cy(.primary, fullWidth: false))
                            .accessibilityIdentifier("club.activityReport.submit")
                    } header: { Text("clubOpsGov.report.title", tableName: "ClubOpsGovernance") }
                    Section {
                        if cases?.rows.isEmpty != false {
                            Text("clubOpsGov.cases.empty", tableName: "ClubOpsGovernance")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .accessibilityIdentifier("club.activityReport.cases.empty")
                        }
                        if let cases {
                            ForEach(cases.rows) { row in caseRow(row) }
                        }
                    } header: { Text("club.gov.cases") }
                }
            }
        }
    }
    /// No `targetId` is the live `missing-param` empty state. The session list stays on the activity card.
    private var unresolvedScreen: some View {
        List {
            if !loadStarted || (flow.loading && flow.failure == nil) {
                CYSkeleton(variant: .row, label: "club.loading").listRowBackground(Color.clear)
            } else if let failure = flow.failure {
                Section {
                    if failure == .signedOut || failure == .forbidden || ClubOpsNetworkFailureClassifier.kind(failure) == .network {
                        failureBody(failure, retry: { Task { await flow.load() } })
                    } else if failure == .targetChanged || failure == .staleReview {
                        ContentUnavailableView {
                            Label("club.gov.changed", systemImage: "arrow.triangle.2.circlepath")
                        } actions: { CYStateActions {
                            Button { dismiss() } label: { Text("clubOpsGov.back", tableName: "ClubOpsGovernance") }
                                .buttonStyle(.cy(.secondary, fullWidth: false))
                        } }
                    } else {
                        failureBody(failure, retry: { Task { await flow.load() } })
                    }
                }
            } else {
                Section { missingTarget }
            }
        }
    }
    /// `cy-empty kind=missing-param`: title 链接已失效, cta 返回.
    private var missingTarget: some View {
        ContentUnavailableView {
            Label("mp.common.linkExpired", systemImage: "link")
        } actions: { CYStateActions {
            Button { dismiss() } label: { Text("clubOpsGov.back", tableName: "ClubOpsGovernance") }
                .buttonStyle(.cy(.secondary, fullWidth: false))
        } }
        .accessibilityIdentifier("club.activityReport.missing")
    }
    @ViewBuilder private func failureBody(_ failure: ClubGovernanceFailure, retry: @escaping () -> Void) -> some View {
        if failure == .signedOut {
            // cy-access-gate kind=login: title 登录后查看, button 登录.
            ContentUnavailableView {
                Label("nearby.mine.signInTitle", systemImage: "person.crop.circle")
            } actions: { CYStateActions {
                if let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                    Button("auth.signIn", action: signIn).buttonStyle(.cy(.primary, fullWidth: false))
                }
            } }
        } else if failure == .forbidden {
            ContentUnavailableView {
                Label { Text("clubOpsGov.denied.title", tableName: "ClubOpsGovernance") } icon: { Image(systemName: "lock") }
            } actions: { CYStateActions {
                Button { dismiss() } label: { Text("clubOpsGov.back", tableName: "ClubOpsGovernance") }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
            } }
        } else if ClubOpsNetworkFailureClassifier.kind(failure) == .network {
            ContentUnavailableView {
                Label { Text("club.activityReport.networkTitle") } icon: { Image(systemName: "exclamationmark.triangle") }
            } description: {
                Text("club.activityReport.networkDetail")
            } actions: { CYStateActions {
                Button(action: retry) { Text("clubOpsGov.retry", tableName: "ClubOpsGovernance") }
                    .buttonStyle(.cy(.primary, fullWidth: false))
            } }
        } else {
            ContentUnavailableView {
                Label { Text("clubOpsGov.failed", tableName: "ClubOpsGovernance") } icon: { Image(systemName: "exclamationmark.triangle") }
            } description: {
                failure.message.map { Text(verbatim: $0) } ?? Text("club.activityReport.casesUnavailable")
            } actions: { CYStateActions {
                Button(action: retry) { Text("clubOpsGov.retry", tableName: "ClubOpsGovernance") }
                    .buttonStyle(.cy(.primary, fullWidth: false))
            } }
        }
    }
    private func caseRow(_ row: ClubOpsCaseRow) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                caseType(row.kind).font(.headline)
                if let reason = row.reason {
                    Text(verbatim: reason).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                }
                Text("clubOpsGov.submittedAt \(caseTime(row.submittedAt))", tableName: "ClubOpsGovernance")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let decision = row.decisionReason {
                    Text("clubOpsGov.decision \(decision)", tableName: "ClubOpsGovernance")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            Text(LocalizedStringKey("clubOpsGov.caseStatus." + row.status.rawValue), tableName: "ClubOpsGovernance")
                .font(.subheadline)
                .foregroundStyle(row.status == .pending ? CYColor.warningText : Color.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("club.activityReport.case.\(row.id)")
    }
    private func caseType(_ kind: ClubOpsCaseKind) -> Text {
        switch kind {
        case .appeal: return Text("clubOpsGov.caseType.APPEAL", tableName: "ClubOpsGovernance")
        case .report(let target): return ClubOpsGovernanceCopy.text("clubOpsGov.caseType.REPORT_" + target)
        }
    }
    private func caseTime(_ value: String?) -> String {
        if let value, !value.isEmpty { return value }
        return String(localized: LocalizedStringResource("clubOpsGov.timeUnknown", table: "ClubOpsGovernance", locale: locale))
    }
    /// MP `entryName` + `reportTargetLabel`: 活动「name」, or 活动 when the name is empty.
    /// The name is trimmed, whitespace-collapsed, and at most 40 characters. The session date is not part of it.
    private func reportLabel(_ choice: ClubActivityReportChoice) -> String {
        let chinese = AppLanguage.interfaceIsChinese(locale)
        let type = ClubGovernanceEntryRoute.targetText(.activity, chinese: chinese)
        let name = ClubGovernanceEntryRoute.displayName(choice.name)
        guard !name.isEmpty else { return type }
        return type + (chinese ? "" : " ") + appQuoted(name, locale: locale)
    }
    private func loadCases(_ target: ClubActivityReportTarget) async {
        guard flow.isCurrent, flow.target == target else { return }
        pageGeneration &+= 1
        let revision = pageGeneration
        pageLoading = true
        pageFailure = nil
        cases = nil
        defer { if pageGeneration == revision { pageLoading = false } }
        do {
            let snapshot = try await flow.access.read(.cases, scope: target.scope, options: [:])
            guard flow.isCurrent, flow.target == target, pageGeneration == revision else { return }
            cases = try ClubOpsCaseList(snapshot: snapshot)
        } catch {
            guard flow.isCurrent, pageGeneration == revision else { return }
            pageFailure = error as? ClubGovernanceFailure ?? .unknown(message: nil)
            cases = nil
        }
    }
    private func submit(_ reason: String, target: ClubActivityReportTarget) async {
        guard flow.isCurrent, flow.target == target, !submitting, ClubGovernanceReportPort.reasonIsValid(reason) else { return }
        submitting = true
        defer { submitting = false }
        do {
            try await flow.validate(target)
            guard flow.isCurrent, flow.target == target else { return }
            var draft = reportDraft ?? ClubGovernanceFormDraft(operation: .report, scope: target.scope, seed: target.seed)
            if draft.scope != target.scope || draft.anchors["targetId"]?.int != target.choice.id {
                draft = ClubGovernanceFormDraft(operation: .report, scope: target.scope, seed: target.seed)
            }
            draft.text["reason"] = reason
            reportDraft = draft
            let review = try await coordinator.prepare(try draft.command())
            guard flow.isCurrent, flow.target == target else { coordinator.cancelReview(); return }
            try await flow.validate(target)
            guard coordinator.canDispatch(review.command) else { throw ClubGovernanceFailure.notConfigured }
            _ = try await coordinator.confirm(review)
            guard flow.isCurrent, flow.target == target else { return }
            reportDraft = nil
            factDraft = ""
            toastTone = .success
            toastText = String(localized: LocalizedStringResource("clubOpsGov.success.case", table: "ClubOpsGovernance", locale: locale))
            await loadCases(target)
        } catch {
            coordinator.cancelReview()
            guard flow.isCurrent else { return }
            // A dropped network keeps the same request id; any answered refusal starts a new one.
            if (error as? ClubGovernanceFailure).map({ ClubOpsNetworkFailureClassifier.kind($0) == .network }) != true {
                reportDraft = nil
            }
            if let failure = error as? ClubGovernanceFailure, failure == .signedOut {
                pageFailure = .signedOut
                cases = nil
                return
            }
            toastTone = .warning
            toastText = submitFailureText(error)
        }
    }
    private func submitFailureText(_ error: Error) -> String {
        guard let failure = error as? ClubGovernanceFailure else {
            return appLocalized("club.activityReport.submitFailed", locale: locale)
        }
        if ClubOpsNetworkFailureClassifier.kind(failure) == .network {
            return appLocalized("club.activityReport.submitNetwork", locale: locale)
        }
        if let message = failure.message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
            return message
        }
        return appLocalized("club.activityReport.submitFailed", locale: locale)
    }
    private func close() { flow.close(); coordinator.cancelReview(); dismiss() }
}

/// Stable calendar ownership, separate from lazy rows and from sheet-cover visibility.
@MainActor final class ClubActivityReportPresentation: ObservableObject {
    struct Host: Equatable {
        let context: ClubGovernanceReadContext
        let readerID: ObjectIdentifier?
        let club: ClubRecord?
    }
    struct Item: Identifiable {
        let id: UUID
        let host: Host
        let flow: ClubActivityReportFlow
    }
    struct ReadTicket {
        let id: UUID
        let host: Host
        let revision: UInt64
    }
    @Published private(set) var presented: Item?
    @Published private(set) var requested = false
    private(set) var visible = false
    private var active = false
    private var bound: Host?
    private var pendingReturn: Host?
    private var revision: UInt64 = 0
    private var scheduledRead: UUID?
    @discardableResult func bind(_ host: Host, active: Bool) -> Bool {
        guard bound != host || self.active != active else { return false }
        let cancelled = cancel()
        bound = host; self.active = active
        return cancelled
    }
    @discardableResult func appear(_ host: Host, active: Bool) -> Bool {
        let cancelled = bind(host, active: active); visible = true
        return cancelled
    }
    func disappear() {
        visible = false; revision &+= 1; scheduledRead = nil
        // A sheet can cover this parent. Keep its exact item until dismissal,
        // but no hidden parent is allowed to consume a return or start a read.
    }
    func canOpen(_ host: Host) -> Bool {
        visible && active && bound == host && presented == nil && pendingReturn == nil && scheduledRead == nil
    }
    func open(_ flow: ClubActivityReportFlow, host: Host) -> Bool {
        guard canOpen(host) else { flow.close(); return false }
        presented = .init(id: flow.source.id, host: host, flow: flow); requested = true
        return true
    }
    func isPresenting(_ sourceID: UUID, host: Host) -> Bool {
        active && bound == host && presented?.id == sourceID && requested
    }
    func isCurrent(_ item: Item) -> Bool {
        isPresenting(item.id, host: item.host) && item.flow.isCurrent
    }
    func requestDismiss(_ id: UUID) {
        guard let item = presented, item.id == id else { return }
        requested = false; item.flow.close()
    }
    /// The caller may cancel the matching review only when this returns true.
    @discardableResult func dismissed(_ id: UUID) -> Bool {
        guard let item = presented, item.id == id else { return false }
        item.flow.close(); presented = nil; requested = false
        pendingReturn = active && bound == item.host ? item.host : nil
        return true
    }
    @discardableResult func cancel() -> Bool {
        let hadItem = presented != nil
        presented?.flow.close(); presented = nil; requested = false; pendingReturn = nil
        revision &+= 1; scheduledRead = nil
        return hadItem
    }
    var hasPendingReturn: Bool { pendingReturn != nil }
    func beginRead(_ host: Host, returning: Bool = false) -> ReadTicket? {
        guard visible, active, bound == host, presented == nil, scheduledRead == nil,
              !returning || pendingReturn == host else { return nil }
        pendingReturn = nil
        let ticket = ReadTicket(id: UUID(), host: host, revision: revision)
        scheduledRead = ticket.id; return ticket
    }
    func canRead(_ ticket: ReadTicket) -> Bool {
        visible && active && bound == ticket.host && revision == ticket.revision && scheduledRead == ticket.id && presented == nil
    }
    func endRead(_ ticket: ReadTicket) { if scheduledRead == ticket.id { scheduledRead = nil } }
}

/// An onDismiss callback always carries the concrete item UUID, never an initial nil capture.
@MainActor struct ClubActivityReportSheetOwner: View {
    let item: ClubActivityReportPresentation.Item
    @ObservedObject var presentation: ClubActivityReportPresentation
    let coordinator: ClubGovernanceCoordinator
    let dismissed: (UUID) -> Void
    var presentationBinding: Binding<Bool> {
        Binding(get: { presentation.isCurrent(item) }, set: { shown in
            if !shown { presentation.requestDismiss(item.id) }
        })
    }
    var body: some View {
        Color.clear.cySheet(isPresented: presentationBinding, onDismiss: { dismissed(item.id) }) { Group {
            NavigationStack { ClubActivityReportView(flow: item.flow, coordinator: coordinator) }
        }.cySheet(detents: [.large])
        }
    }
}
