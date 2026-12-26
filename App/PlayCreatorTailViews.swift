import SwiftUI
import UIKit

/// WP-02 play/creator tail: leader chapter release with its receipt and the station release (pages/play),
/// the original-run guard appeal (pages/play guard-appeal.js), the author's audit record and appeal
/// (subpackageA/pages/myproject) and the share-edition empty reason (pages/club/detail).
private let tailTable = "PlayCreatorTail"
private func tailText(_ key: String) -> String { String(localized: String.LocalizationValue(key), table: tailTable) }

// MARK: - leader chapter + station release (pages/play)

/// `leadUnlock` and `leadReleaseStation`. Shown to the leader of a started team; the leader capability decides
/// whether the buttons are enabled. An unknown chapter outcome turns the button into a receipt read.
@MainActor struct PlayLeadChapterTools: View {
    @Bindable var model: PlayExperienceCoordinator
    let lead: PlayLeadProgress
    let context: PlayInteractionContext?
    @State private var confirmUnlock = false
    @State private var releasing: PlayLeadProgress.SkipRequest?
    @Environment(\.locale) private var locale

    var body: some View {
        let pending = model.pendingUnlock
        Group {
            if pending?.receiptOnly == true {
                CYPillButton("lead.unlock.check", style: .secondary, systemImage: "arrow.clockwise", tableName: tailTable) {
                    Task { await model.unlockChapter(context: context) }
                }
                .disabled(model.leadToolBusy)
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("playx.lead.unlock.check")
            } else if !lead.directorRun {
                CYPillButton("lead.unlock", style: .secondary, systemImage: "lock.open", tableName: tailTable) {
                    if pending != nil { Task { await model.unlockChapter(context: context) } } else { confirmUnlock = true }
                }
                .disabled(model.leadToolBusy || model.phase == .submitting || !lead.allArrived)
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("playx.lead.unlock-chapter")
            }
            if let notice = model.leadNotice { noticeRow(notice) }
            if !lead.skipRequests.isEmpty {
                Text("lead.release.title", tableName: tailTable).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                ForEach(lead.skipRequests) { request in
                    Button { releasing = request } label: {
                        CYListRow(verbatim: releaseLabel(request), trailing: .chevron) { CYRowIcon(systemImage: "figure.walk.departure") }
                    }
                    .disabled(model.leadToolBusy)
                    .accessibilityIdentifier("playx.lead.release.\(request.memberID).\(request.nodeID)")
                }
            }
        }
        .cyConfirmAlert(isPresented: $confirmUnlock) {
            CYConfirmSheet(title: tailText("lead.unlock.confirm.title"), message: tailText("lead.unlock.confirm.body"),
                           confirmTitle: tailText("lead.unlock.confirm.action"), confirmIdentifier: "playx.lead.unlock.confirm") {
                Task { await model.unlockChapter(context: context) }
            }
        }
        .cyConfirmAlert(item: $releasing) { request in
            CYConfirmSheet(title: tailText("lead.release.confirm.title"),
                           message: String(format: tailText("lead.release.confirm.body"), memberName(request), stationName(request)),
                           confirmTitle: tailText("lead.release.confirm.action"), confirmIdentifier: "playx.lead.release.confirm") {
                Task { await model.releaseStation(request, context: context) }
            }
        }
    }

    @ViewBuilder private func noticeRow(_ notice: PlayExperienceCoordinator.LeadNotice) -> some View {
        switch notice {
        case .server(let message):
            if let line = PlayServerReason.sentence(message, locale: locale) { Text(verbatim: line) } else { Text("lead.notice.retryLater", tableName: tailTable) }
        case .unlockApplied: Text("lead.notice.unlockApplied", tableName: tailTable)
        case .unlockPending: Text("lead.notice.unlockPending", tableName: tailTable).accessibilityIdentifier("playx.lead.unlock.pending")
        case .noNextChapter: Text("lead.notice.noNextChapter", tableName: tailTable)
        case .released: Text("lead.notice.released", tableName: tailTable)
        case .releaseNotSent: Text("lead.notice.releaseNotSent", tableName: tailTable)
        case .unlockNotExecuted:
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                Text("lead.notice.unlockNotExecuted", tableName: tailTable).fixedSize(horizontal: false, vertical: true)
                CYPillButton("lead.unlock.endIntent", style: .tertiary, tableName: tailTable) { model.endUnlockIntent() }
                    .accessibilityIdentifier("playx.lead.unlock.endIntent")
            }
        }
    }

    private func memberName(_ request: PlayLeadProgress.SkipRequest) -> String { request.nickname ?? tailText("lead.release.member") }
    private func stationName(_ request: PlayLeadProgress.SkipRequest) -> String {
        model.snapshot?.visibleNodes.first { $0.id == request.nodeID }?.name.flatMap { $0.isEmpty ? nil : $0 } ?? tailText("lead.release.station")
    }
    private func releaseLabel(_ request: PlayLeadProgress.SkipRequest) -> String {
        String(format: tailText("lead.release.row"), memberName(request), stationName(request))
    }
}

// MARK: - original-run guard appeal (pages/play)

/// games-1223 #4: the appeal's state and loader. The section draws no row until the server answers, and inside a List
/// such a view never runs its `.task` or presents its sheet, so both live on a stable host (`PlayGuardAppealHosting`).
/// Eligibility, the submitted state and the decision still come only from the server via `PlayGuardAppealFlow`.
@MainActor @Observable final class PlayGuardAppealHost {
    var flow: PlayGuardAppealFlow?
    var composing = false
    var reason = ""
    /// The account and play `flow` was made for. An empty flow has no entry to tell its owner, so the host remembers it.
    @ObservationIgnored private var flowKey: LoadKey?

    struct LoadKey: Hashable { let account: Int?; let scope: String; let reference: PlayGuardAppealReference? }
    static func sessionKey(_ scope: PlaySessionScope) -> String { (scope.fields.keys.first ?? "scope") + ":" + String(scope.id) }
    static func loadKey(service: PlayerGapService?, scope: PlaySessionScope, reference: PlayGuardAppealReference?) -> LoadKey {
        .init(account: service?.accountID, scope: sessionKey(scope), reference: reference)
    }

    func load(service: PlayerGapService?, scope: PlaySessionScope, reference: PlayGuardAppealReference?,
              store: PlayCreatorTailDefaultsStore? = nil) async {
        guard let service else { flow = nil; flowKey = nil; return }
        let key = Self.loadKey(service: service, scope: scope, reference: nil)
        if flow == nil || flowKey != key {
            flowKey = key
            flow = PlayGuardAppealFlow(service: service, store: store ?? PlayCreatorTailDefaultsStore(), session: Self.sessionKey(scope))
        }
        if let reference { flow?.reference(reference) }
        await flow?.read()
    }
}

/// The loader and the compose sheet of `PlayGuardAppealSection`, on a container that is always there (the stop's
/// List, or the punch sheet's stack). Submit closes the sheet first, and the flow refuses a second submit.
@MainActor struct PlayGuardAppealHosting: ViewModifier {
    let host: PlayGuardAppealHost
    let scope: PlaySessionScope
    let reference: PlayGuardAppealReference?
    @Environment(\.playerGapService) private var service

    func body(content: Content) -> some View {
        @Bindable var host = host
        return content
            .task(id: PlayGuardAppealHost.loadKey(service: service, scope: scope, reference: reference)) {
                await host.load(service: service, scope: scope, reference: reference)
            }
            .cySheet(isPresented: $host.composing) { Group { compose }.cySheet(detents: [.large]) }
    }

    private var compose: some View {
        @Bindable var host = host
        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    CYGroupedCard {
                        TextField(tailText("guard.compose.placeholder"), text: $host.reason, axis: .vertical)
                            .lineLimit(4...10)
                            .accessibilityIdentifier("play.guard.reason")
                    }
                    Text("guard.compose.footer", tableName: tailTable).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .scrollDismissesKeyboard(.interactively)
            .cyLiquidCanvas()
            .navigationTitle(Text("guard.compose.title", tableName: tailTable))
            .navigationBarTitleDisplayMode(.inline)
            .cyBottomCTA {
                Button {
                    let text = host.reason; host.composing = false
                    Task { await host.flow?.submit(reason: text) }
                } label: { Text("guard.compose.submit", tableName: tailTable) }
                .buttonStyle(CYDSButtonStyle(kind: .primary))
                .disabled(!CreatorAuditTimeline.reasonValid(host.reason) || host.flow?.canSubmit != true)
                .accessibilityIdentifier("play.guard.submit")
            }
        }
        .cySheet()
    }
}

extension View {
    /// Hosts `PlayGuardAppealSection`'s loader and sheet on this (always present) container.
    func playGuardAppealHost(_ host: PlayGuardAppealHost, scope: PlaySessionScope, reference: PlayGuardAppealReference?) -> some View {
        modifier(PlayGuardAppealHosting(host: host, scope: scope, reference: reference))
    }
}

/// The stop sheet line under an arrival the guard did not record. Eligibility, the submitted state and the
/// decision come only from the server; a pending submission offers a refresh, never a second submit.
/// Rows only: the container that shows it applies `.playGuardAppealHost` with the same host.
@MainActor struct PlayGuardAppealSection: View {
    let scope: PlaySessionScope
    let nodeID: Int
    /// The newest appealable refusal for this stop, if the run produced one.
    let reference: PlayGuardAppealReference?
    let host: PlayGuardAppealHost
    @Environment(\.playerGapService) private var service

    var body: some View {
        if let flow = host.flow, let entry = flow.entry, entry.reference.nodeID == String(nodeID) {
            Section { content(flow, entry) } header: { Text("guard.title", tableName: tailTable) }
        } else if host.flow?.storageFailed == true {
            Section { Text("guard.storageFailed", tableName: tailTable) } header: { Text("guard.title", tableName: tailTable) }
        }
        // No write service: nothing can be sent, so no section says the appeal is off.
    }

    @ViewBuilder private func content(_ flow: PlayGuardAppealFlow, _ entry: PlayGuardAppealFlow.Entry) -> some View {
        if entry.command != nil {
            if entry.state == .found {
                if entry.result?.canReverify == true {
                    Text("guard.accepted.reverify", tableName: tailTable).accessibilityIdentifier("play.guard.reverify")
                } else if Self.awaitsDecision(entry.result?.appealState) {
                    CYStatusChip(verbatim: tailText("guard.appealed"), tone: .info, systemImage: "checkmark.seal")
                        .accessibilityIdentifier("play.guard.appealed")
                }
                if let state = entry.result?.appealState { tailSpokenText(appealStateText(state)).cyText(.caption).foregroundStyle(CYColor.textSecondary) }
                if let decision = entry.result?.decisionReason, !decision.isEmpty { Text(verbatim: decision).cyText(.caption) }
            } else {
                Text("guard.unconfirmed", tableName: tailTable).accessibilityIdentifier("play.guard.unconfirmed")
                CYPillButton("guard.refresh", style: .secondary, systemImage: "arrow.clockwise", tableName: tailTable) { Task { await flow.read() } }
                    .disabled(flow.busy).listRowBackground(Color.clear)
                    .accessibilityIdentifier("play.guard.refresh")
            }
        } else if entry.eligibility?.canSubmit == true {
            Text("guard.notRecorded", tableName: tailTable)
            CYPillButton("guard.appeal", style: .secondary, systemImage: "text.bubble", tableName: tailTable) { host.reason = ""; host.composing = true }
                .disabled(!flow.canSubmit).listRowBackground(Color.clear)
                .accessibilityIdentifier("play.guard.appeal")
        } else if entry.eligibility != nil {
            Text("guard.readOnly", tableName: tailTable).foregroundStyle(CYColor.textSecondary)
        } else {
            Text(LocalizedStringKey(Self.readKey(entry.note)), tableName: tailTable)
            // A failed read and a changed record both read the server again.
            if entry.note == .readFailed || entry.note == .originMismatch {
                CYPillButton("guard.refresh", style: .secondary, systemImage: "arrow.clockwise", tableName: tailTable) { Task { await flow.read() } }
                    .disabled(flow.busy).listRowBackground(Color.clear)
            }
        }
        if let message = entry.serverMessage, entry.state != .found, !message.isEmpty {
            Text(verbatim: message).cyText(.caption).foregroundStyle(CYColor.textSecondary)
        }
    }

    /// 申诉已提交，等待处理 only while no decision is in: never beside 申诉未成立 or 申诉已撤回.
    nonisolated static func awaitsDecision(_ appealState: String?) -> Bool {
        guard let appealState else { return true }
        return appealState == "SUBMITTED" || appealState == "REVIEWING"
    }

    /// A failed read says 加载失败 (with 刷新), never 正在查看….
    nonisolated static func readKey(_ note: PlayGuardAppealFlow.Note?) -> String {
        switch note {
        case .originMismatch?: return "guard.originMismatch"
        case .readFailed?: return "guard.readFailed"
        default: return "guard.reading"
        }
    }
}

/// `APPEAL_TEXT` of `audit-timeline.js`; an unknown state is a dash.
func appealStateText(_ state: String) -> String {
    CreatorAuditTimeline.appealStates.contains(state) ? tailText("appeal.state." + state) : "—"
}

/// a11y-dt r3 run 58: a bare "—" is shown as is but spoken "Unknown" / "未知", never "dash".
func tailSpokenText(_ value: String) -> Text {
    value == "—" ? Text(verbatim: value).accessibilityLabel(Text("growth.unknownValue")) : Text(verbatim: value)
}

// MARK: - author audit record + appeal (subpackageA/pages/myproject)

@MainActor struct CreatorAuditSheet: View {
    let target: CreatorAuditTarget
    let title: String
    @Environment(\.playerGapService) private var service
    @Environment(\.dismiss) private var dismiss
    @State private var flow: CreatorAuditAppealFlow?
    @State private var composing = false
    @State private var reason = ""
    @State private var picking = false

    var body: some View {
        NavigationStack {
            List {
                if let flow { content(flow) }
                else if service == nil { CYEmptyState(systemImage: "lock", "audit.unavailable", tableName: tailTable) }
                else { CYLoadingStateView(rows: 2).listRowBackground(Color.clear) }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(Text("audit.title", tableName: tailTable))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(tailText("audit.close")) { dismiss() } } }
        }
        .task(id: service?.accountID) {
            guard let service else { flow = nil; return }
            let next = CreatorAuditAppealFlow(service: service, store: PlayCreatorTailDefaultsStore(), target: target)
            flow = next
            await next?.loadTimeline()
        }
        .cySheet(isPresented: $composing) { Group { compose }.cySheet(detents: [.large]) }
        .cySheet(isPresented: $picking) { Group { imagePicker }.cySheet(detents: [.large]) }
    }

    @ViewBuilder private func content(_ flow: CreatorAuditAppealFlow) -> some View {
        if !title.isEmpty { Section { Text(verbatim: title).cyText(.cardTitle) } }
        switch flow.load {
        case .loading: CYLoadingStateView(rows: 2)
        case .failed(let message):
            Section {
                if let message, !message.isEmpty { Text(verbatim: message) } else { Text("audit.loadFailed", tableName: tailTable) }
                CYPillButton("audit.retry", style: .secondary, systemImage: "arrow.clockwise", tableName: tailTable) { Task { await flow.loadTimeline() } }
                    .listRowBackground(Color.clear).accessibilityIdentifier("myProject.audit.retry")
            }
        case .ready(let timeline):
            Section {
                if timeline.rows.isEmpty { Text("audit.empty", tableName: tailTable).foregroundStyle(CYColor.textSecondary) }
                ForEach(timeline.rows) { row in
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        Text(verbatim: rowLabel(row)).cyText(.body)
                        if !row.detail.isEmpty { Text(verbatim: row.detail).cyText(.caption).foregroundStyle(CYColor.textSecondary) }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: { Text("audit.records", tableName: tailTable) }
        }
        Section {
            if let state = flow.appealState {
                LabeledContent(tailText("audit.appeal")) { tailSpokenText(appealStateText(state)) }
                    .accessibilityIdentifier("myProject.audit.appealState")
            }
            if let note = flow.note { Text(verbatim: noteText(note)).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("myProject.audit.note") }
            if flow.offersRecovery {
                CYPillButton("audit.recover", style: .secondary, systemImage: "arrow.clockwise", tableName: tailTable) { Task { await flow.recover() } }
                    .listRowBackground(Color.clear).accessibilityIdentifier("myProject.audit.recover")
            }
            attachments(flow)
            if flow.offersAppeal {
                CYPillButton("audit.appeal.open", style: .secondary, systemImage: "text.bubble", tableName: tailTable) {
                    reason = flow.draft.reason; composing = true
                }
                .listRowBackground(Color.clear).accessibilityIdentifier("myProject.audit.appeal")
                Text("audit.appeal.once", tableName: tailTable).cyText(.caption).foregroundStyle(CYColor.textSecondary)
            }
        }
    }

    @ViewBuilder private func attachments(_ flow: CreatorAuditAppealFlow) -> some View {
        if flow.uploadingImages {
            Text("audit.attach.uploading", tableName: tailTable).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("myProject.audit.uploading")
        }
        if let problem = flow.imageProblem {
            tailSpokenText(imageProblemText(problem)).cyText(.caption).foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("myProject.audit.imageError")
            Button(action: { flow.dismissImageProblem() }) {
                Text("audit.attach.dismiss", tableName: tailTable)
            }
            .accessibilityIdentifier("myProject.audit.imageError.dismiss")
        }
        ForEach(Array(flow.draft.attachments.enumerated()), id: \.offset) { index, _ in
            if flow.offersAppeal {
                Button(action: { flow.removeImage(at: index) }) {
                    Text(verbatim: tailText("audit.attach.remove") + " " + String(index + 1))
                }
                .accessibilityIdentifier("myProject.audit.removeImage.\(index)")
            } else {
                Text(verbatim: tailText("audit.attach.item") + " " + String(index + 1))
                    .cyText(.body)
                    .accessibilityIdentifier("myProject.audit.image.\(index)")
            }
        }
        if flow.canAddImages {
            Button(action: { picking = true }) {
                CYListRow(verbatim: tailText("audit.attach.add"), meta: tailText("audit.attach.hint"), trailing: CYListRowTrailing.none) {
                    CYRowIcon(systemImage: "photo.badge.plus")
                }
            }
            .accessibilityIdentifier("myProject.audit.addImage")
        }
    }

    private var imagePicker: some View {
        AppealImagePicker(limit: max(flow?.imageSlots ?? 1, 1), onImages: { jpegs in
            picking = false
            guard !jpegs.isEmpty else { return }
            Task { await flow?.uploadImages(jpegs) }
        }, onFailure: {
            picking = false
            flow?.failImagePick()
        })
    }

    private var compose: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    CYGroupedCard {
                        TextField(tailText("audit.compose.placeholder"), text: $reason, axis: .vertical)
                            .lineLimit(4...12)
                            .accessibilityIdentifier("myProject.audit.reason")
                    }
                    Text("audit.compose.footer", tableName: tailTable).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .scrollDismissesKeyboard(.interactively)
            .cyLiquidCanvas()
            .navigationTitle(Text("audit.appeal", tableName: tailTable))
            .navigationBarTitleDisplayMode(.inline)
            .cyBottomCTA {
                Button {
                    let text = reason; composing = false
                    Task { await flow?.submit(reason: text) }
                } label: { Text("audit.compose.submit", tableName: tailTable) }
                .buttonStyle(CYDSButtonStyle(kind: .primary))
                .disabled(!CreatorAuditTimeline.reasonValid(reason) || flow?.offersAppeal != true)
                .accessibilityIdentifier("myProject.audit.submit")
            }
        }
        .cySheet()
    }

    private func rowLabel(_ row: CreatorAuditTimelineRow) -> String {
        let kind = tailText("audit.kind." + row.kind.rawValue)
        if let action = row.action { return kind + " · " + tailText("audit.action." + action) }
        let item = row.problemItemType.map { tailText("audit.item." + $0) } ?? tailText("audit.item.other")
        return kind + " · " + item + (row.problemItemID.map { " #" + $0 } ?? "") + tailText("audit.problem")
    }

    private func imageProblemText(_ problem: CreatorAppealImageProblem) -> String {
        switch problem {
        case .oversize: return tailText("audit.attach.oversize")
        case .missingAddress: return tailText("audit.attach.missing")
        case .pendingReview: return tailText("audit.attach.pending")
        case .rejected(let reason):
            let shown = reason.trimmingCharacters(in: .whitespacesAndNewlines)
            return shown.isEmpty ? tailText("audit.attach.rejected") : shown
        case .server(let message):
            let shown = message.trimmingCharacters(in: .whitespacesAndNewlines)
            return shown.isEmpty ? "—" : shown
        case .unknown: return "—"
        }
    }

    private func noteText(_ note: CreatorAuditAppealFlow.Note) -> String {
        switch note {
        case .pendingOnOpen: return tailText("audit.note.pendingOnOpen")
        case .legacyUnbound: return tailText("audit.note.legacyUnbound")
        case .recordIncomplete: return tailText("audit.note.recordIncomplete")
        case .unconfirmed: return tailText("audit.note.unconfirmed")
        case .readFailed: return tailText("audit.note.readFailed")
        case .submitted: return tailText("audit.note.submitted")
        case .confirmed(let id): return String(format: tailText("audit.note.confirmed"), id)
        case .networkPending: return tailText("audit.note.networkPending")
        case .server(let message): return message
        case .storageFailed: return tailText("audit.note.storageFailed")
        }
    }
}

// MARK: - share-edition empty reason (pages/club/detail)

/// `loadShareEditionEmptyReason` for an empty editions list. Compensation stays behind the money area switch:
/// where it is closed (production) only the generic "no editions yet" line shows, as when the reason is unknown.
@MainActor struct ClubEditionEmptyReasonView: View {
    let clubID: Int
    var reload: () -> Void = {}
    @Environment(\.playerGapService) private var service
    private enum Phase: Equatable { case loading, ready(ClubEditionEmptyReason), failed, closed }
    @State private var phase: Phase = .loading

    var body: some View {
        Group {
            switch phase {
            case .ready(let reason):
                CYEmptyState(systemImage: "square.stack", LocalizedStringKey("edition.empty." + reason.rawValue), tableName: tailTable,
                             detailVerbatim: reason == .noPermission || reason == .hasEditions ? tailText("edition.empty." + reason.rawValue + ".sub") : nil,
                             actionTitle: reason.offersRetry ? LocalizedStringKey(tailText("edition.empty.reload")) : nil, action: reason.offersRetry ? reload : nil)
            case .failed:
                CYEmptyState(systemImage: "square.stack", "edition.empty.generic", tableName: tailTable, detailVerbatim: tailText("edition.empty.unconfirmed"),
                             actionTitle: LocalizedStringKey(tailText("edition.empty.retry")), action: { Task { await read() } })
            case .loading:
                CYEmptyState(systemImage: "square.stack", "edition.empty.generic", tableName: tailTable, detailVerbatim: tailText("edition.empty.checking"))
            case .closed:
                CYEmptyState(systemImage: "square.stack", "edition.empty.generic", tableName: tailTable)
            }
        }
        .accessibilityIdentifier("club.editions.emptyReason")
        .task(id: clubID) { await read() }
    }

    private func read() async {
        guard let service, ReviewedAreaSwitch.moneyPayments(apiHost: service.baseURL.host) else { phase = .closed; return }
        phase = .loading
        let captured = clubID
        let reason = await service.editionEmptyReason(clubID: captured)
        guard captured == clubID else { return }
        phase = reason.map(Phase.ready) ?? .failed
    }
}

/// `chooseImage` count is the slots left under 6. The shared picker keeps pick order.
@MainActor private struct AppealImagePicker: UIViewControllerRepresentable {
    let limit: Int
    let onImages: ([Data]) -> Void
    let onFailure: () -> Void
    func makeUIViewController(context: Context) -> Host { Host(limit: limit, onImages: onImages, onFailure: onFailure) }
    func updateUIViewController(_ controller: Host, context: Context) {}

    @MainActor final class Host: UIViewController {
        private let limit: Int
        private let onImages: ([Data]) -> Void
        private let onFailure: () -> Void
        private var started = false
        private var picker: RetainedNativeImagePicker?
        init(limit: Int, onImages: @escaping ([Data]) -> Void, onFailure: @escaping () -> Void) {
            self.limit = limit
            self.onImages = onImages
            self.onFailure = onFailure
            super.init(nibName: nil, bundle: nil)
        }
        required init?(coder: NSCoder) { fatalError("init(coder:) unavailable") }
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard !started else { return }
            started = true
            let picker = RetainedNativeImagePicker(enabled: true, present: { [weak self] view in
                guard let self, self.presentedViewController == nil else { return false }
                self.present(view, animated: true)
                return true
            }, dismiss: { [weak self] in
                self?.presentedViewController?.dismiss(animated: true)
            })
            self.picker = picker
            let slots = limit
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    let images = try await picker.selectBatch(limit: slots)
                    self.onImages(images?.map(\.jpeg) ?? [])
                } catch {
                    self.onFailure()
                }
            }
        }
    }
}
