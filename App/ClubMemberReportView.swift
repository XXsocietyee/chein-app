import SwiftUI

/// Player path for `reportClubMember`: governance `mode=report` with a member target
/// (`pages/club/governance` title 成员举报). The fact is collected in the editable prompt,
/// then the same report command the governance form already sends.
@MainActor struct ClubMemberReportView: View {
    let target: ClubMemberReportTarget
    let identity: ClubReadIdentity
    let governance: ClubGovernanceContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @State private var phase: Phase = .loading
    @State private var generation: UInt64 = 0
    @State private var draft: ClubGovernanceFormDraft
    @State private var acting = false
    @State private var promptOpen = false
    @State private var reason = ""
    @State private var reasonError: String?
    @State private var toast: String?
    @State private var toastTone: CYToastTone = .success

    private var currentContext: ClubGovernanceReadContext {
        .init(operation: .members, scope: .init(clubID: target.clubID), identity: identity,
              viewerRevision: governance.viewerRevision, authorizationGeneration: governance.access.authorizationGeneration,
              accessIdentity: ObjectIdentifier(governance.access))
    }
    private var isCurrent: Bool {
        target.context == currentContext && identity == governance.access.identity && governance.access.isConfigured
    }
    /// `成员「名字」`, or just `成员` when the entry carried no name.
    private var targetLabel: String {
        let chinese = AppLanguage.interfaceIsChinese(locale)
        let typeText = ClubGovernanceEntryRoute.targetText(.member, chinese: chinese)
        guard let name = ClubGovernanceReportPort.displayName(target.displayName) else { return typeText }
        return chinese ? typeText + "「" + name + "」" : typeText + " \u{201C}" + name + "\u{201D}"
    }

    init(target: ClubMemberReportTarget, identity: ClubReadIdentity, governance: ClubGovernanceContext) {
        self.target = target
        self.identity = identity
        self.governance = governance
        _draft = State(initialValue: ClubGovernanceFormDraft(operation: .report, scope: target.scope, seed: target.seed))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                switch phase {
                case .loading:
                    CYSkeleton(variant: .row, label: "club.loading")
                        .accessibilityIdentifier("club.gov.loading")
                        .padding(.horizontal)
                        .padding(.top, 12)
                case .denied:
                    unavailable(title: ClubOpsGovernanceCopy.text("clubOpsGov.denied.title"),
                                symbol: "lock",
                                detail: nil,
                                action: ClubOpsGovernanceCopy.text("clubOpsGov.back"),
                                identifier: "club.memberReport.denied") { dismiss() }
                case .offline:
                    unavailable(title: Text("club.topic.director.network"),
                                symbol: "exclamationmark.triangle",
                                detail: Text(verbatim: locale.pick("网络没有连上", "Not connected")),
                                action: ClubOpsGovernanceCopy.text("clubOpsGov.retry"),
                                identifier: "club.memberReport.offline") { Task { await reload() } }
                case .failed(let detail):
                    unavailable(title: ClubOpsGovernanceCopy.text("clubOpsGov.failed"),
                                symbol: "exclamationmark.triangle",
                                detail: Text(verbatim: detail),
                                action: ClubOpsGovernanceCopy.text("clubOpsGov.retry"),
                                identifier: "club.memberReport.failed") { Task { await reload() } }
                case .signedOut:
                    signedOutGate
                case .ready(let cases):
                    ready(cases)
                }
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(Text("clubOpsGov.caseType.REPORT_MEMBER", tableName: "ClubOpsGovernance"))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await reload() }
        .task { await reload() }
        .onChange(of: isCurrent) { _, current in
            if !current { promptOpen = false; closeStale() }
        }
        .onChange(of: currentContext) { _, _ in
            if !isCurrent { promptOpen = false; closeStale() }
        }
        .onChange(of: reason) { _, _ in reasonError = nil }
        .onDisappear { governance.coordinator.cancelReview() }
        .cyModalOverlay(isPresented: promptOpen) { prompt }
        .cyToast(verbatimMessage: $toast, tone: toastTone)
        .accessibilityIdentifier("club.memberReport.screen")
    }

    private var prompt: some View {
        CYPromptModal(
            title: locale.pick("举报这位成员", "Report this member"),
            message: targetLabel,
            text: $reason,
            placeholder: locale.pick("说明具体事实（必填）", "Describe the specific facts (required)"),
            validationMessage: reasonError,
            cancelTitle: locale.pick("取消", "Cancel"),
            confirmTitle: locale.pick("提交平台", "Submit to the platform"),
            isConfirmLoading: acting,
            onCancel: { promptOpen = false; reasonError = nil },
            onConfirm: confirmPrompt
        )
    }

    private func ready(_ cases: ClubOpsCaseList) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("clubOpsGov.report.title", tableName: "ClubOpsGovernance")
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: locale.pick("举报目标", "Report target"))
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: targetLabel)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                guard !acting else { return }
                reason = ""
                reasonError = nil
                promptOpen = true
            } label: {
                Text("club.gov.action.report")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, fullWidth: true, busy: acting))
            .disabled(acting)
            .padding(.top, 12)
            .accessibilityIdentifier("club.gov.action.report")
            Text("club.gov.cases")
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            if cases.rows.isEmpty {
                ClubOpsGovernanceCopy.text("clubOpsGov.cases.empty")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("clubOpsGov.cases.empty")
            } else {
                ForEach(cases.rows) { row in caseRow(row) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("club.memberReport.target")
    }

    private func caseRow(_ row: ClubOpsCaseRow) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                ClubOpsCaseSection.type(row.kind)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if let reason = row.reason {
                    Text(verbatim: reason)
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("clubOpsGov.submittedAt \(ClubOpsGovernanceCopy.time(row.submittedAt, locale: locale))", tableName: "ClubOpsGovernance")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let decision = row.decisionReason {
                    Text("clubOpsGov.decision \(decision)", tableName: "ClubOpsGovernance")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            ClubOpsGovernanceCopy.text("clubOpsGov.caseStatus." + row.status.rawValue)
                .font(.footnote)
                .foregroundStyle(row.status == .pending ? CYColor.warningText : Color.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("clubOpsGov.case.\(row.id)")
    }

    private func unavailable(title: Text, symbol: String, detail: Text?, action: Text, identifier: String, perform: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label { title } icon: { Image(systemName: symbol) }
        } description: {
            if let detail { detail }
        } actions: {
            CYStateActions {
                Button(action: perform) { action }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
            }
        }
        .accessibilityIdentifier(identifier)
    }

    private func confirmPrompt() {
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            reasonError = catalog("clubOpsGov.reasonRequired.report", table: "ClubOpsGovernance")
            return
        }
        promptOpen = false
        reasonError = nil
        Task { await submit(trimmed) }
    }

    private func reload() async {
        guard isCurrent else { closeStale(); return }
        generation &+= 1
        let revision = generation
        promptOpen = false
        phase = .loading
        let accessSnapshot: ClubGovernanceSnapshot
        do {
            accessSnapshot = try await governance.access.read(.access, scope: target.scope, options: [:])
        } catch {
            guard stillCurrent(revision) else { return }
            phase = accessFailure(error)
            return
        }
        guard stillCurrent(revision) else { return }
        guard accessSnapshot.permissions?.active == true, accessSnapshot.permissions?.clubID == target.clubID else {
            phase = .denied
            return
        }
        do {
            let snapshot = try await governance.access.read(.cases, scope: target.scope, options: [:])
            guard stillCurrent(revision) else { return }
            phase = .ready(try ClubOpsCaseList(snapshot: snapshot))
        } catch {
            guard stillCurrent(revision) else { return }
            phase = readFailure(error, fallback: locale.pick("治理工单暂时不可用", "Governance cases are temporarily unavailable"))
        }
    }

    private func submit(_ reason: String) async {
        guard isCurrent, !acting else { return }
        acting = true
        defer { acting = false }
        let command: ClubGovernanceCommand
        do {
            var next = draft
            next.text["reason"] = reason
            command = try next.command()
            draft = next
        } catch {
            showToast(locale.pick("提交失败", "Couldn't submit"), tone: .warning)
            return
        }
        do {
            let review = try await governance.coordinator.prepare(command)
            guard isCurrent else { governance.coordinator.cancelReview(); return }
            _ = try await governance.coordinator.confirm(review)
            guard isCurrent else { return }
            resetDraft()
            showToast(catalog("clubOpsGov.success.case", table: "ClubOpsGovernance"), tone: .success)
            await reload()
        } catch {
            guard isCurrent else { return }
            if (error as? ClubGovernanceFailure) == .signedOut { promptOpen = false; phase = .signedOut; return }
            if settlesRequestID(error) { resetDraft() }
            if isOffline(error) {
                showToast(catalog("couponManagement.network"), tone: .warning)
            } else if let message = (error as? ClubGovernanceFailure)?.message, !message.isEmpty {
                showToast(message, tone: .warning)
            } else {
                showToast(locale.pick("提交失败", "Couldn't submit"), tone: .warning)
            }
        }
    }

    private func accessFailure(_ error: Error) -> Phase {
        if isOffline(error) { return .offline }
        if let failure = error as? ClubGovernanceFailure {
            switch failure {
            case .signedOut: return .signedOut
            case .forbidden, .targetChanged, .malformed: return .denied
            default: break
            }
        }
        return readFailure(error, fallback: locale.pick("治理权限暂时不可用", "Governance permission is temporarily unavailable"))
    }

    private func readFailure(_ error: Error, fallback: String) -> Phase {
        if isOffline(error) { return .offline }
        if (error as? ClubGovernanceFailure) == .signedOut { return .signedOut }
        if let message = (error as? ClubGovernanceFailure)?.message, !message.isEmpty { return .failed(message) }
        return .failed(fallback)
    }

    /// `cy-access-gate kind=login`: 登录后查看, and 登录 when a sign-in sheet or the 我的 tab exists.
    private var signedOutGate: some View {
        ContentUnavailableView {
            Label {
                Text("nearby.mine.signInTitle")
            } icon: {
                Image(systemName: "person.crop.circle.badge.exclamationmark")
            }
        } actions: {
            if let signIn = signedOutAction {
                CYStateActions {
                    CYStateActionButton(style: .primary, action: signIn) { Text("mp.common.signIn") }
                        .accessibilityIdentifier("club.memberReport.signedOut.action")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("club.memberReport.signedOut")
    }

    private var signedOutAction: (() -> Void)? {
        if rootSignIn.isAvailable {
            let signIn = rootSignIn
            return { signIn { Task { await self.reload() } } }
        }
        if rootTabSwitch.isAvailable {
            let tabs = rootTabSwitch
            return { tabs(.mine) }
        }
        return nil
    }

    private func catalog(_ key: String, table: String? = nil) -> String {
        let value = String.LocalizationValue(stringLiteral: key)
        if let table {
            return String(localized: LocalizedStringResource(value, table: table, locale: locale))
        }
        return appLocalized(value, locale: locale)
    }

    private func isOffline(_ error: Error) -> Bool {
        if error is CancellationError { return false }
        if (error as? URLError)?.code == .cancelled { return false }
        if ClubOpsNetworkFailureClassifier.classify(error) == .network { return true }
        if let failure = error as? ClubGovernanceFailure, ClubOpsNetworkFailureClassifier.kind(failure) == .network { return true }
        return false
    }

    /// A definite server answer retires the request id. A dropped connection keeps it for the retry.
    private func settlesRequestID(_ error: Error) -> Bool {
        if isOffline(error) { return false }
        guard let failure = error as? ClubGovernanceFailure else { return false }
        switch failure {
        case .busy, .staleReview, .outcomeLocked, .notConfigured, .signedOut: return false
        case .unknown(nil): return false
        default: return true
        }
    }

    private func resetDraft() {
        draft = ClubGovernanceFormDraft(operation: .report, scope: target.scope, seed: target.seed)
    }

    private func stillCurrent(_ revision: UInt64) -> Bool {
        guard isCurrent, generation == revision, !Task.isCancelled else {
            if !isCurrent { closeStale() }
            return false
        }
        return true
    }

    private func showToast(_ text: String, tone: CYToastTone) {
        toastTone = tone
        toast = text
    }

    private func closeStale() {
        governance.coordinator.cancelReview()
        dismiss()
    }

    private enum Phase: Equatable {
        case loading
        case denied
        case offline
        case failed(String)
        case signedOut
        case ready(ClubOpsCaseList)
    }
}
