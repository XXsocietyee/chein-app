import SwiftUI

@MainActor struct MemberReportProgressDetailView: View {
    let selection: MemberReportProgressSelection
    @ObservedObject var session: AppSession
    /// Round 4 (MP report-detail goMine, index.js:165-170): opened from 我的举报, so 查看我的全部举报 goes back
    /// instead of stacking a second list.
    var returnsToList = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scene
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var flow: MemberReportProgressCoordinator?
    @State private var owner: MemberReportProgressPresentation?
    @State private var visible = false
    /// Survives the detail reload that clears `flow.detail`. An unconfirmed appeal keeps the id written before the first send.
    @State private var appealRetention = ReportAppealRetention()
    /// MP `load` keeps a ready page (`keep`) while a refresh is in flight. The coordinator clears `detail` for that read.
    @State private var kept: MemberReportProgressRecord?
    @State private var keptReason: String?
    @State private var refreshToast: LocalizedStringKey?
    /// MP `rd-card__head`: title on the left, stage tag at the end; the tag drops under the title at accessibility sizes.
    private var headLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
    }
    var body: some View {
        let rendered = readIntent()
        // Liquid Dark: grouped cards on the canvas instead of an inset-grouped list.
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x6) {
                // PLY-29-5: the title is the bar's inline title; pull-to-refresh replaces the 刷新 pill.
                if let flow, flow.detailRecord != nil {
                    if let record = displayedRecord(flow) {
                        let stage = normalizedStage(record.stage)
                        // Source report-detail head card: 「对象举报 · 原因」 with the stage tag on the right, then the hint,
                        // 提交于, ETA, and the privacy line. 提交于 is omitted when the time does not format.
                        CYGroupedCard {
                            VStack(alignment: .leading, spacing: 6) {
                                headLayout {
                                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                                        Text(verbatim: copy("report.target.\(record.targetKey)"))
                                        Text(verbatim: "·").accessibilityHidden(true)
                                        Text(verbatim: reasonText(flow: flow, record: record))
                                    }
                                    .font(.headline)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    stageChip(stage)
                                }
                                // PLY-29-3: mini-program stage hint (report-common STAGES[].hint); an unrecognised
                                // stage reads 状态暂时无法识别，请稍后刷新 as in MP normalizeReport.
                                Text(verbatim: copy(stageHintKey(stage)))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let submitted = record.createTime?.display() {
                                    HStack(spacing: 4) {
                                        Text("u9cde.report.submittedAt")
                                        Text(verbatim: submitted).monospacedDigit()
                                    }
                                    .font(.subheadline)
                                    .foregroundStyle(CYColor.textTertiary)
                                }
                                // Round 4: MP head-card ETA line 「预计 … 前给出结论」 while the stage is not RESOLVED/CLOSED.
                                if stage != "RESOLVED" && stage != "CLOSED", let eta = record.estimatedResolveAt?.display() {
                                    Text("report.eta \(eta)", tableName: "MemberReportProgress")
                                        .font(.subheadline)
                                        .foregroundStyle(CYColor.textTertiary)
                                }
                                // MP head card ends with the privacy line (wxml privacyText), above 处理结论.
                                // Liquid Dark: spacing, not a divider, sets it apart inside the card.
                                if record.anonymityPolicy == "SUBJECT_HIDDEN" {
                                    memberReportProgressText("report.privacy.source")
                                        .font(.footnote).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .padding(.top, CYDS.Space.x2)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("report.detail.head")
                        }
                        if let summary = trimmed(record.decisionSummary) {
                            groupBlock("u9cde.report.decision") {
                                Text(verbatim: summary).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if let description = trimmed(record.description) {
                            groupBlock("u9cde.report.yourNote") {
                                Text(verbatim: description)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        groupBlock("u9cde.report.progress") {
                            if let timeline = record.timeline, !timeline.isEmpty {
                                ForEach(Array(timeline.enumerated()), id: \.offset) { index, event in
                                    timelineRow(event, index: index, count: timeline.count, stage: record.stage)
                                }
                            } else {
                                Text("u9cde.report.progressEmpty")
                                    .font(.body)
                                    .foregroundStyle(CYColor.textTertiary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("report.timeline.empty")
                            }
                        }
                        // mp-mine r3: MP report-detail puts 提交申诉 / 申诉已受理 after the timeline (wxml appealable / appealing).
                        if stage == "APPEALED" {
                            memberReportProgressText("report.appealed.note")
                                .font(.footnote)
                                .foregroundStyle(CYDS.Tone.text2)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, CYDS.Space.x1)
                                .accessibilityIdentifier("report.detail.appealed")
                        }
                        if keepsAppeal(flow), let client = session.playerCapabilityClient() {
                            CYGroupedCard {
                                ReportAppealSection(reportID: Int(record.id), client: client,
                                                    stageLabel: { CommunityTrustPlayerService.stageLabels[$0] },
                                                    readBack: { load(readIntent()) },
                                                    retention: $appealRetention)
                            }
                        }
                        // R7-MEM-29-1: MP report-detail 查看我的全部举报 is inside the ready page, centered.
                        Group {
                            if returnsToList {
                                Button { dismiss() } label: { allReportsLabel }
                            } else {
                                NavigationLink { SquareReportProgressView(session: session) } label: { allReportsLabel }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("report.progress.detail.allReports")
                    } else if let failure = flow.failure {
                        failureState(failure, rendered: rendered)
                    } else {
                        // k60 #130 (P42): first read is the page skeleton (MP cy-skeleton type feed-card, count 2).
                        CYSkeleton(variant: .feedCard, label: "cy.state.loading")
                            .accessibilityIdentifier("report.detail.loading")
                    }
                } else {
                    // mp-states r3: reader unavailable — one state view with a title, the reason as description.
                    CYEmptyState(systemImage: "lock", "report.unavailable.title", tableName: "MemberReportProgress",
                                 detail: "report.error.disabled")
                        .accessibilityIdentifier("report.detail.unavailable")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x3)
        }
        .cyLiquidCanvas()
        .cyPushedChrome(domain: .player)
        .navigationTitle(memberReportProgressText("report.detail.title")).navigationBarTitleDisplayMode(.inline)
        .cyRefreshable {
            guard let (original, intent) = readIntent(), original.accepts(intent) else { return }
            let hadRecord = original.detail != nil || kept != nil
            await original.loadDetail(intent: intent)
            // MP onPullDownRefresh: a failed refresh over a ready page toasts and keeps the record.
            if hadRecord, original.detail == nil, original.failure != nil {
                refreshToast = "profile.refreshFailed"
            }
        }
        .cyToast(message: $refreshToast, tone: .warning)
        .privacySensitive()
        .accessibilityIdentifier("report.progress.detail")
        .onAppear { visible = true; start() }
        .onDisappear { visible = false; retire() }
        .onChange(of: scene) { _, phase in retire(); if phase == .active { start() } }
        .onChange(of: session.memberReportProgressIdentity) { _, _ in retire() }
        .onChange(of: selection.reader.isCurrent) { _, valid in if !valid { retire() } }
        .onChange(of: flow?.detail) { _, detail in if detail != nil { remember(flow) } }
        .onChange(of: reasonStamp) { _, _ in if flow?.detail != nil { remember(flow) } }
        .cyDomainScreen(.player)
        .cyPlainPlayer()
    }
    private static let knownStages: Set<String> = ["SUBMITTED", "TRIAGED", "INVESTIGATING", "RESOLVED", "CLOSED", "APPEALED"]
    /// MP `STAGES[].tone` → cy-tag: blue info, warning clock, done is the neutral close mark, unknown is mono.
    @ViewBuilder
    private func stageChip(_ stage: String) -> some View {
        switch stage {
        case "SUBMITTED", "TRIAGED":
            CYStatusChip(verbatim: copy("report.stage.\(stage)"), tone: .info, systemImage: "info.circle").singleLine()
        case "INVESTIGATING", "APPEALED":
            CYStatusChip(verbatim: copy("report.stage.\(stage)"), tone: .warning, systemImage: "clock").singleLine()
        case "RESOLVED", "CLOSED":
            CYStatusChip(verbatim: copy("report.stage.\(stage)"), tone: .neutral, systemImage: "xmark").singleLine()
        default:
            CYStatusChip(verbatim: copy("report.stage.UNKNOWN"), tone: .neutral).singleLine()
        }
    }
    /// MP `normalizeReport` uppercases `stage` before the label, tone, and hint lookup.
    private func normalizedStage(_ stage: String) -> String {
        let code = stage.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return Self.knownStages.contains(code) ? code : "UNKNOWN"
    }
    private func stageHintKey(_ stage: String) -> String {
        Self.knownStages.contains(stage) ? "report.stageHint.\(stage)" : "report.stageHint.UNKNOWN"
    }
    /// MP report-common `eventTitle`: 举报已提交 / 已提交申诉, else 进入「stage」, else 进度更新.
    /// An empty destination stage is 进度更新. An unrecognised stage is 进入「—」.
    private func timelineTitle(_ event: MemberReportProgressEvent) -> String {
        let type = event.eventType.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if type == "SUBMITTED" || type == "APPEALED" { return copy("report.timeline.\(type)") }
        let to = event.toStage?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        guard !to.isEmpty else { return copy("report.timeline.event") }
        let label = Self.knownStages.contains(to) ? copy("report.stage.\(to)") : "—"
        return String(format: copy("report.timeline.entered"), label)
    }
    /// MP `timelineNodes`: the last step is doing until the report is RESOLVED or CLOSED; otherwise every step is done.
    /// Time and the public note share one meta line, and a missing time or note is left off.
    private func timelineMeta(time: String?, note: String?) -> String? {
        if let time, let note { return "\(time) · \(note)" }
        return time ?? note
    }
    private func timelineRow(_ event: MemberReportProgressEvent, index: Int, count: Int, stage: String) -> some View {
        let code = stage.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let doing = index == count - 1 && code != "RESOLVED" && code != "CLOSED"
        let meta = timelineMeta(time: event.createTime?.display(), note: trimmed(event.publicNote))
        return CYTimelineItem(first: index == 0, last: index == count - 1, symbol: "circle.fill",
                              tint: doing ? CYColor.infoText : CYColor.successText) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: timelineTitle(event))
                if let meta {
                    Text(verbatim: meta)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
    private func fact(_ title: String, value: String? = nil, systemImage: String) -> some View {
        LabeledContent {
            if let value { Text(verbatim: shown(value)).monospacedDigit() }
        } label: {
            Label(shown(title), systemImage: systemImage)
        }
    }
    /// Caption (13 pt medium text2) over one grouped card, the inset-grouped section it replaces.
    private func groupBlock<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        let rows = content()
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(title)
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x1)
                .accessibilityAddTraits(.isHeader)
            CYGroupedCard { rows }
        }
    }
    private var allReportsLabel: some View {
        Text("member.report.viewAllMine")
            .font(.body)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .frame(minHeight: CYSpacing.minTouchTarget)
    }

    /// The record on screen. A refresh clears `flow.detail`; the last ready record stays up, as MP `keep` does.
    private func displayedRecord(_ flow: MemberReportProgressCoordinator) -> MemberReportProgressRecord? {
        if let detail = flow.detail { return detail }
        guard let kept, flow.busy || flow.failure != nil else { return nil }
        return kept
    }
    private func remember(_ flow: MemberReportProgressCoordinator?) {
        guard let flow, let detail = flow.detail else { return }
        kept = detail
        if let label = trimmed(flow.reasonLabel(for: detail)) { keptReason = label }
    }
    private var reasonStamp: String {
        guard let flow, let detail = flow.detail else { return "" }
        return "\(detail.id)#\(detail.version)#\(detail.stage)#\(flow.reasonLabel(for: detail) ?? "")"
    }
    private func reasonText(flow: MemberReportProgressCoordinator, record: MemberReportProgressRecord) -> String {
        if let label = trimmed(flow.reasonLabel(for: record)) { return label }
        if let keptReason = trimmed(keptReason) { return keptReason }
        return copy("report.reason.fallback")
    }
    /// Appeal stays mounted while a reload clears `detail`, so the id written before the send is not dropped.
    /// `APPEALED` on the following read is the case moving on; any other unread or still-open stage keeps the attempt.
    private func keepsAppeal(_ flow: MemberReportProgressCoordinator) -> Bool {
        let stage = displayedRecord(flow).map { normalizedStage($0.stage) }
        if !appealRetention.requestID.isEmpty, appealRetention.result == nil {
            return stage != "APPEALED"
        }
        guard let stage else { return false }
        return CommunityTrustPlayerService.appealableStages.contains(stage)
    }
    private func copy(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: key), table: "MemberReportProgress", locale: locale))
    }
    private func failureKey(_ failure: MemberReportProgressFailure) -> String { "report.error.\(failure)" }
    /// mp-states r3: MP report-detail — no-permission 暂时不能查看这条举报 · 仅举报人可查看 (no action);
    /// data error 举报进度加载失败 · errorSub · 重试. A failed refresh over a shown record toasts instead.
    @ViewBuilder
    private func failureState(_ failure: MemberReportProgressFailure,
                              rendered: (MemberReportProgressCoordinator, MemberReportProgressIntent)?) -> some View {
        if failure == .denied {
            ContentUnavailableView {
                Label {
                    Text("report.detail.denied.title", tableName: "MemberReportProgress")
                } icon: {
                    Image(systemName: "lock")
                }
            } description: {
                Text("report.detail.denied.reason", tableName: "MemberReportProgress")
            }
            .accessibilityIdentifier("report.detail.denied")
        } else {
            ContentUnavailableView {
                Label {
                    Text("report.detail.error.title", tableName: "MemberReportProgress")
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            } description: {
                if let message = flow?.reader.failureMessage {
                    Text(verbatim: message)
                } else {
                    Text(LocalizedStringKey(failureKey(failure)), tableName: "MemberReportProgress")
                }
            } actions: { CYStateActions {
                // pp10: MP cy-state-shell `primary="重试"` — the state's one white primary (§5).
                Button { load(rendered) } label: { Text("report.retry", tableName: "MemberReportProgress") }
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier("report.detail.retry")
            } }
            .accessibilityIdentifier("report.detail.error")
        }
    }
    /// Blank server copy is unknown. Numeric ids, versions and evidence counts stay as written, including 0.
    private func shown(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "—" : trimmed
    }
    /// MP `text()`: whitespace-only copy is absent, not an em dash. The live page hides that row.
    private func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
    private func start() {
        guard visible, scene == .active else { return }; retire()
        guard selection.reader.isCurrent else { return }
        let value = selection.reader.makeCoordinator(); flow = value; owner = value.beginDetail(selection.record); load(readIntent())
    }
    private func readIntent() -> (MemberReportProgressCoordinator, MemberReportProgressIntent)? {
        guard visible, scene == .active, let flow, let owner, let intent = flow.capture(owner) else { return nil }
        return (flow, intent)
    }
    private func load(_ read: (MemberReportProgressCoordinator, MemberReportProgressIntent)?) {
        guard let (original, intent) = read, original.accepts(intent) else { return }
        Task { await original.loadDetail(intent: intent) }
    }
    private func retire() {
        if let owner { flow?.end(owner) }
        flow = nil
        owner = nil
        kept = nil
        keptReason = nil
    }
}

/// `subpackageMember/report-detail/index?reportId=` for the page router (PLY-29-1). Finds the report in the owner's
/// own `reports/mine` read, then shows the same detail screen. Signed out, not this account's report, or a failed read
/// each show one state with a way out.
@MainActor struct MemberReportProgressDeepLinkScreen: View {
    let reportID: Int64
    @ObservedObject var session: AppSession
    @State private var selection: MemberReportProgressSelection?
    @State private var phase: Phase = .loading
    @State private var showsSignIn = false
    /// Server `msg` from a failed lookup. Empty keeps the failed state without a subtitle.
    @State private var loadFailureMessage: String?
    private enum Phase: Equatable { case loading, ready, notFound, failed, signedOut }

    var body: some View {
        Group {
            if phase == .ready, let selection {
                MemberReportProgressDetailView(selection: selection, session: session)
            } else {
                state
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .cyPushedChrome(domain: .player)
                    .navigationTitle(memberReportProgressText("report.detail.title")).navigationBarTitleDisplayMode(.inline)
                    .cyDomainScreen(.player)
            }
        }
        .task(id: session.memberReportProgressIdentity) { await resolve() }
        .cySheet(isPresented: $showsSignIn, onDismiss: { Task { await resolve() } }) { Group { LoginView(intent: .player).environmentObject(session) }.presentationDetents([.large]).presentationDragIndicator(.visible) }
    }

    @ViewBuilder private var state: some View {
        switch phase {
        case .loading, .ready:
            ScrollView {
                CYSkeleton(variant: .feedCard, label: "cy.state.loading")
                    .padding(.horizontal)
            }
            .accessibilityIdentifier("report.detail.pageLoading")
        case .signedOut:
            ContentUnavailableView {
                Label {
                    Text("report.signIn.title", tableName: "MemberReportProgress")
                } icon: {
                    Image(systemName: "person.crop.circle")
                }
            } description: {
                EmptyView()
            } actions: { CYStateActions {
                Button { showsSignIn = true } label: { Text("report.signIn.action", tableName: "MemberReportProgress") }
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier("report.detail.signIn")
            } }
        case .notFound:
            // MP 403 no-permission: 暂时不能查看这条举报 / 仅举报人可查看, no action.
            ContentUnavailableView {
                Label {
                    Text("report.detail.denied.title", tableName: "MemberReportProgress")
                } icon: {
                    Image(systemName: "lock")
                }
            } description: {
                Text("report.detail.denied.reason", tableName: "MemberReportProgress")
            }
            .accessibilityIdentifier("report.detail.notFound")
        case .failed:
            ContentUnavailableView {
                Label {
                    Text("report.detail.failed", tableName: "MemberReportProgress")
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            } description: {
                if let loadFailureMessage {
                    Text(verbatim: loadFailureMessage)
                } else {
                    EmptyView()
                }
            } actions: { CYStateActions {
                Button { Task { await resolve() } } label: { Text("report.retry", tableName: "MemberReportProgress") }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
            } }
        }
    }

    private func resolve() async {
        selection = nil
        loadFailureMessage = nil
        guard session.account != nil else { phase = .signedOut; return }
        guard let reader = session.makeMemberReportProgressReader() else { phase = .notFound; return }
        phase = .loading
        do {
            let found = try await MemberReportProgressSelection.owned(reportID: reportID, reader: reader)
            selection = found
            phase = found == nil ? .notFound : .ready
        } catch is CancellationError {
            return
        } catch {
            loadFailureMessage = reader.failureMessage
            phase = .failed
        }
    }
}
