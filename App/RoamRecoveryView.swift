import SwiftUI
import Observation

/// Player recovery for the live roam page (`pages/roam/index` `recoverRoam`).
/// The failure card is always 上次漫游需要确认, the recoveryError sentence, and 确认漫游记录.
/// 继续漫游 is the intro start card, not this screen. A successful ACTIVE confirm clears the card.
/// The settle card is separate: 漫游结果需要确认, the failure sentence or 结果未保存，请重试, and 确认漫游结果.
/// 继续本次探索 appears only with the unstarted settle sentence.
@MainActor struct RoamRecoveryView: View {
    let reader: any RoamExperienceReading
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @State private var presentation: RoamRecoveryPresentation
    init(reader: any RoamExperienceReading) {
        self.reader = reader; _presentation = State(initialValue: RoamRecoveryPresentation(reader: reader))
    }
    var body: some View {
        let confirm = presentation.confirmAction()
        let resume = presentation.continueAction()
        List {
            Section {
                RoamExperienceNotice(offline: reader.isOfflineExample)
                if reader.identity == nil || presentation.coordinator.error as? APIError == .unauthorized {
                    RoamExperienceIssue(error: APIError.unauthorized)
                } else if presentation.coordinator.phase == .finished || presentation.notice == .incomplete {
                    if presentation.notice == .incomplete { incompleteLine }
                    finishedFacts
                } else if presentation.notice == .active {
                    if !reader.isConfigured { Text("roam.notConfigured") }
                } else {
                    cardTitle
                    detailText
                    confirmButton(confirm)
                    if presentation.canContinueUnstarted { continueButton(resume) }
                    if !reader.isConfigured { Text("roam.notConfigured") }
                }
            }
            Section {
                if presentation.loading { CYSkeleton(label: "roam.loading") }
                else { outcome }
            }.accessibilityIdentifier("roam.experience.recovery.result")
        }.cyGroupedSurface()
            .navigationTitle(LocalizedStringKey(presentation.navigationTitleKey))
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { presentation.setForeground(scenePhase == .active); presentation.setVisible(true) }
            .onChange(of: scenePhase) { _, value in presentation.setForeground(value == .active) }
            .onChange(of: presentation.readScope) { _, _ in presentation.reset() }
            .onChange(of: reader.identity) { _, _ in presentation.reset() }
            .onDisappear { presentation.setVisible(false) }
            // Same as the hub (73a06a74f): iOS 27 only exposes a screen-level identifier on an accessibility container.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("roam.experience.recovery")
        .cyDomainScreen(.player)
    }

    @ViewBuilder private var cardTitle: some View {
        if presentation.showsSettleCard {
            Label("roam.live.recoveryTitle", systemImage: "exclamationmark.circle")
        } else {
            Label("roam.w208.recovery.needsCheck", systemImage: "exclamationmark.circle")
        }
    }

    @ViewBuilder private var detailText: some View {
        if presentation.showsSettleCard {
            if let line = detailLine { failureLine(line) }
            else { Text("roam.live.recoveryHint").cyText(.meta).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        } else if let line = detailLine {
            failureLine(line)
        }
    }

    private func failureLine(_ line: String) -> some View {
        Text(verbatim: line).cyText(.meta).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private var incompleteLine: some View {
        Text(verbatim: locale.pick("已确认本次探索值；历史记录不完整，无法显示当次勋章与回顾", "Exploration points for this walk are confirmed. The history is incomplete, so this walk's medals and review can't be shown."))
            .cyText(.meta).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private var detailLine: String? {
        switch presentation.notice {
        case .pending, .active, .finished, .settleRetry: return nil
        case .localUnreadable:
            return locale.pick("本机漫游记录暂时无法读取，请重试确认", "The roam saved on this phone can't be read. Try confirming again.")
        case .missing:
            return locale.pick("原漫游记录未找到，请稍后重新确认", "The original roam record wasn't found. Confirm again later.")
        case .unconfirmed:
            return locale.pick("漫游状态暂时无法确认，请稍后重试；待确认记录仍保留", "The roam status can't be confirmed yet. The record waiting here is still kept.")
        case .linkIncomplete:
            return locale.pick("漫游关联响应不完整，请重新确认", "The roam link came back incomplete. Confirm again.")
        case .notFound:
            return locale.pick("原漫游记录未找到，请稍后重新确认", "The original roam record wasn't found. Confirm again later.")
        case .unstarted:
            return locale.pick("尚未产生已上报的探索格子，本次会话还未建立；本机记录已保留，可继续探索后再结束", "No reported tiles yet, so this session isn't open. The record on this phone is kept. You can keep exploring, then finish.")
        case .resultUnreadable:
            return locale.pick("本次结果暂时无法读取，请重新确认", "This result can't be read yet. Confirm again.")
        case .incomplete:
            return locale.pick("已确认本次探索值；历史记录不完整，无法显示当次勋章与回顾", "Exploration points for this walk are confirmed. The history is incomplete, so this walk's medals and review can't be shown.")
        case .network:
            return locale.pick("漫游状态暂时无法确认，请稍后重试；原会话记录仍保留", "The roam status can't be confirmed yet. The original session record is still kept.")
        }
    }

    @ViewBuilder private func confirmButton(_ confirm: @escaping () -> Void) -> some View {
        if presentation.showsSettleCard {
            CYButton("roam.live.recover", isLoading: presentation.loading, action: confirm)
                .disabled(!presentation.canConfirm)
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("roam.experience.recovery.check")
        } else {
            CYButton("roam.w208.recovery.check", isLoading: presentation.loading, action: confirm)
                .disabled(!presentation.canConfirm)
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("roam.experience.recovery.check")
        }
    }

    private func continueButton(_ resume: @escaping () -> Void) -> some View {
        CYButton(verbatim: locale.pick("继续本次探索", "Continue this explore"), variant: .secondary, action: resume)
            .disabled(presentation.loading)
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("roam.experience.recovery.continue")
    }

    @ViewBuilder private var outcome: some View {
        switch presentation.coordinator.phase {
        case .idle, .loading, .finished: EmptyView()
        case .active:
            CYStatusChip("roam.experience.sessionActive", tone: .info, systemImage: "figure.walk")
        case .incomplete, .notFound, .failed:
            EmptyView()
        }
    }

    @ViewBuilder private var finishedFacts: some View {
        if let result = presentation.coordinator.fact?.result {
            if let xp = result.totalXp { LabeledContent("roam.live.confirmedXP", value: String(xp)) }
            if let tiles = result.newTiles { LabeledContent("roam.experience.newTiles", value: String(tiles)) }
            if let places = result.newPois { LabeledContent("roam.experience.newPlaces", value: String(places)) }
            if let shops = result.sessionShops { LabeledContent("roam.experience.shops", value: String(shops)) }
            if let medal = result.medal, !medal.isEmpty { Label { Text(verbatim: medal) } icon: { Image(systemName: "medal") } }
            if let medal = result.shopMedal { Text(verbatim: medal.name) }
            if let story = result.routeStory, !story.isEmpty {
                Text("roam.live.story.title").cyText(.meta)
                Text(verbatim: story)
            }
        }
    }
}

/// Each explicit confirm belongs to one visible visit and the current reader scope.
/// `sessionID` stays for the existing explicit session lookup. The player screen does not show it.
@MainActor @Observable final class RoamRecoveryPresentation {
    enum Notice: Equatable {
        case pending, localUnreadable, missing, unconfirmed, linkIncomplete, notFound, unstarted
        case resultUnreadable, active, finished, incomplete, network, settleRetry
    }
    let reader: any RoamExperienceReading
    let coordinator: RoamRecoveryCoordinator
    var sessionID = "" { didSet { if oldValue != sessionID { reset() } } }
    private(set) var loading = false
    private(set) var visible = false
    private(set) var localStatus: RoamLocalWalkStatus = .unavailable
    private(set) var notice: Notice = .pending
    private(set) var canContinueUnstarted = false
    private var isPresented = false
    private var isForeground = true
    private var revision = UUID()
    private var task: Task<Void, Never>?
    init(reader: any RoamExperienceReading) {
        self.reader = reader; coordinator = RoamRecoveryCoordinator(reader: reader)
    }
    var readScope: UUID? { (reader as? RoamSessionFactReader)?.scope }
    var canRead: Bool {
        guard let id = Int(sessionID), id > 0, String(id) == sessionID else { return false }
        return visible && !loading && reader.identity != nil && reader.isConfigured
    }
    var canConfirm: Bool { visible && !loading && reader.identity != nil && reader.isConfigured }
    /// Settle card only after a finish-path failure. The unstarted sentence stays on that card.
    private(set) var settleContext = false
    var showsSettleCard: Bool {
        switch notice {
        case .unstarted, .settleRetry: return true
        case .resultUnreadable, .notFound, .localUnreadable, .missing, .unconfirmed, .linkIncomplete, .network:
            return settleContext
        case .pending, .active, .finished, .incomplete: return false
        }
    }
    var navigationTitleKey: String {
        if showsSettleCard { return "roam.live.recoveryTitle" }
        if notice == .finished || notice == .incomplete || notice == .active { return "roam.experience.session" }
        return "roam.w208.recovery.needsCheck"
    }
    func setVisible(_ value: Bool) {
        isPresented = value; updateVisibility()
    }
    func setForeground(_ value: Bool) {
        isForeground = value; updateVisibility()
    }
    private func updateVisibility() {
        let value = isPresented && isForeground
        guard visible != value else { return }
        visible = value; reset()
    }
    func reset() {
        revision = UUID(); task?.cancel(); task = nil
        loading = false; coordinator.reset()
        notice = .pending; canContinueUnstarted = false; settleContext = false
        refreshLocal()
    }
    private func refreshLocal() {
        guard visible, reader.identity != nil else { localStatus = .unavailable; return }
        do {
            let status = try reader.localWalkStatus()
            if status != .unavailable { localStatus = status; return }
        } catch {
            localStatus = .unavailable
            if notice == .pending { notice = .localUnreadable }
            return
        }
        // A session-fact reader has no journal. The live record is still the phone's roam journal.
        do {
            guard let record = try storedRecord() else { localStatus = .none; return }
            localStatus = record.finishRequested || record.pendingWrite == .finish ? .finishPending : .unfinished
        } catch {
            localStatus = .unavailable
            if notice == .pending { notice = .localUnreadable }
        }
    }
    func recoveryAction() -> () -> Void {
        let offered = revision, input = sessionID, identity = reader.identity, scope = readScope
        return { [weak self] in
            guard let self, self.revision == offered, self.sessionID == input,
                  self.reader.identity == identity, self.readScope == scope, self.canRead,
                  let id = Int(input) else { return }
            self.revision = UUID(); let operation = self.revision
            self.loading = true
            self.task = Task { [weak self] in
                guard let self, self.revision == operation else { return }
                guard self.visible, self.reader.identity == identity, self.readScope == scope,
                      self.reader.isConfigured, !Task.isCancelled else { self.reset(); return }
                await self.coordinator.recover(.sessionID(id))
                guard self.revision == operation else { return }
                guard self.visible, self.reader.identity == identity, self.readScope == scope,
                      self.reader.isConfigured, !Task.isCancelled else { self.reset(); return }
                self.loading = false; self.task = nil; self.revision = UUID()
            }
        }
    }
    /// `recoverRoam`: the stored client session key, otherwise the stored session id. Never a typed id.
    func confirmAction() -> () -> Void {
        let offered = revision, identity = reader.identity, scope = readScope
        return { [weak self] in
            guard let self, self.revision == offered, self.reader.identity == identity,
                  self.readScope == scope, self.canConfirm else { return }
            self.revision = UUID(); let operation = self.revision
            self.loading = true; self.canContinueUnstarted = false
            self.task = Task { [weak self] in
                guard let self, self.revision == operation else { return }
                guard self.stillCurrent(operation, identity, scope) else { self.reset(); return }
                let record: RoamLiveRecord?
                do { record = try self.storedRecord() }
                catch {
                    guard self.stillCurrent(operation, identity, scope) else { self.reset(); return }
                    self.notice = .localUnreadable; self.finish(operation); return
                }
                guard let record else {
                    guard self.stillCurrent(operation, identity, scope) else { self.reset(); return }
                    self.notice = .missing; self.finish(operation); return
                }
                await self.coordinator.recover(.clientSessionKey(record.clientSessionKey))
                if self.coordinator.phase == .failed, self.coordinator.error as? APIError == .notConfigured,
                   let id = record.sessionID, id > 0 {
                    guard self.stillCurrent(operation, identity, scope) else { self.reset(); return }
                    await self.coordinator.recover(.sessionID(id))
                }
                guard self.stillCurrent(operation, identity, scope) else { self.reset(); return }
                self.apply(record); self.finish(operation)
            }
        }
    }
    /// Settle action `continueUnstartedRoam` once the server has no session and the local record never opened one.
    func continueAction() -> () -> Void {
        let offered = revision, identity = reader.identity, scope = readScope
        return { [weak self] in
            guard let self, self.revision == offered, self.canContinueUnstarted, self.visible, !self.loading,
                  self.reader.identity == identity, self.readScope == scope else { return }
            self.revision = UUID(); let operation = self.revision
            do {
                guard let historyScope = identity?.scope else { return }
                let journal = RoamLiveJournal(storage: RoamHistoryKeychainStorage())
                guard let record = try journal.read(scope: historyScope), RoamLiveJournal.canContinueUnstarted(record) else {
                    self.canContinueUnstarted = false; self.notice = .localUnreadable; return
                }
                let snapshot = try journal.captureUnstarted(record)
                guard self.revision == operation, self.reader.identity == identity, self.readScope == scope else { self.reset(); return }
                _ = try journal.continueUnstarted(snapshot) {
                    self.revision == operation && self.reader.identity == identity && self.readScope == scope
                }
                guard self.revision == operation else { return }
                self.canContinueUnstarted = false; self.settleContext = false; self.notice = .pending
                self.coordinator.reset(); self.revision = UUID()
            } catch {
                guard self.revision == operation else { return }
                self.canContinueUnstarted = false; self.notice = .localUnreadable
            }
        }
    }
    private func storedRecord() throws -> RoamLiveRecord? {
        guard let scope = reader.identity?.scope else { throw APIError.unauthorized }
        return try RoamLiveJournal(storage: RoamHistoryKeychainStorage()).read(scope: scope)
    }
    private func apply(_ record: RoamLiveRecord) {
        canContinueUnstarted = false
        settleContext = record.finishRequested || record.pendingWrite == .finish
        switch coordinator.phase {
        case .active:
            // recoverRoam clears recoveryError and finish.settleErr, then continues the walk.
            notice = .active
        case .finished:
            notice = .finished
        case .incomplete:
            notice = coordinator.fact?.result?.totalXp == nil ? .resultUnreadable : .incomplete
        case .notFound:
            if RoamLiveJournal.canContinueUnstarted(record) {
                canContinueUnstarted = true; settleContext = true; notice = .unstarted
            } else { notice = .notFound }
        case .failed:
            if coordinator.error as? APIError == .unauthorized { notice = .pending }
            else if coordinator.error as? APIError == .malformedResponse { notice = .linkIncomplete }
            else if coordinator.error as? APIError == .notConfigured { notice = .unconfirmed }
            else { notice = .network }
        case .idle, .loading:
            notice = .unconfirmed
        }
    }
    private func stillCurrent(_ operation: UUID, _ identity: RoamExperienceIdentity?, _ scope: UUID?) -> Bool {
        revision == operation && visible && reader.identity == identity && readScope == scope
            && reader.isConfigured && !Task.isCancelled
    }
    private func finish(_ operation: UUID) {
        guard revision == operation else { return }
        loading = false; task = nil; revision = UUID()
    }
}
