import SwiftUI

private struct ClubProfileDraftFlowKey: EnvironmentKey {
    static let defaultValue: ClubProfileLocalDraftFlow? = nil
}
extension EnvironmentValues {
    var clubProfileDraftFlow: ClubProfileLocalDraftFlow? {
        get { self[ClubProfileDraftFlowKey.self] }
        set { self[ClubProfileDraftFlowKey.self] = newValue }
    }
}

/// CLB-r11-edit-01 (MP edit/index.js:23-30 onDissolved): the edit page's pop, called by the dissolve form 0.5 s after
/// the acknowledged dissolve. Nil outside the edit page.
struct ClubDissolvedReturn {
    let leave: @MainActor () -> Void
    /// mp-club r3 pass 10 (MP utils/danger-actions.js `club.dissolve` title 解散「name」？): the club name for the confirm.
    var clubName: String? = nil
    /// mp-club r3 pass 17 (MP danger-actions `club.dissolve.alt`): 改为转让主理人 inside the dissolve confirm opens 成员治理.
    var transferInstead: (() -> Void)? = nil
}
private struct ClubDissolvedReturnKey: EnvironmentKey {
    static let defaultValue: ClubDissolvedReturn? = nil
}
extension EnvironmentValues {
    var clubDissolvedReturn: ClubDissolvedReturn? {
        get { self[ClubDissolvedReturnKey.self] }
        set { self[ClubDissolvedReturnKey.self] = newValue }
    }
}

/// Session host owns access/coordinator and passes a published identity. This additive
/// entry can be mounted on ClubHome (.create) and ClubDetail (.club(id)).
struct ClubOperationsEntryButton: View {
    let target: ClubOperationsTarget
    let identity: ClubReadIdentity?
    let access: any ClubOperationsAccess
    let coordinator: ClubOperationsCoordinator
    /// Mini-program club/create redirects non-hosts to club/apply; the host supplies the
    /// existing host-status/become-leader governance read when it has one.
    var hostApplication: ClubGovernanceContext? = nil
    var onConfirmedReturn: ((ClubProfileConfirmedReturn) -> Void)? = nil
    var onWelcomeConfirmedReturn: ((ClubWelcomeNoteConfirmedReturn) -> Void)? = nil
    @State private var visit: ClubProfileDraftVisit?
    @State private var lastVisit: ClubProfileDraftVisit?
    @State private var pendingReturn: ClubProfileConfirmedReturn?
    @State private var pendingWelcomeReturn: ClubWelcomeNoteConfirmedReturn?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var entryTypeSize
    @Environment(\.rootSignIn) private var rootSignIn
    /// mp-states r3 (MP create wxml:20 · 登录): the root sign-in sheet cannot open over this sheet, so 登录 inside it
    /// closes the create / manage sheet first and opens the sign-in sheet once it is gone.
    private var sheetSignIn: RootSignIn {
        guard rootSignIn.isAvailable else { return rootSignIn }
        let signIn = rootSignIn
        let close = $visit
        return RootSignIn { resume in
            close.wrappedValue = nil
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                signIn(then: resume)
            }
        }
    }
    var body: some View {
        Button {
            guard visit == nil else { return }
            let next = ClubProfileDraftVisit(); next.bind(target: target, identity: identity, access: access)
            pendingReturn = nil; pendingWelcomeReturn = nil; lastVisit = next; visit = next
        } label: {
            Label(target == .create ? "club.ops.create" : "club.ops.manage", systemImage: target == .create ? "plus.circle" : "slider.horizontal.3")
                .labelStyle(.titleAndIcon)
                .lineLimit(entryTypeSize.isAccessibilitySize ? nil : 1)
        }
            .accessibilityIdentifier("club.ops." + (target == .create ? "openCreate" : "openManage"))
            .cySheet(item: $visit, onDismiss: {
                guard visit == nil else { return }
                defer { pendingReturn = nil; pendingWelcomeReturn = nil; lastVisit = nil }
                guard let lastVisit, scenePhase == .active,
                      lastVisit.matches(target: target, identity: identity, access: access) else { return }
                if let result = pendingReturn, result.identity == identity, target == .club(result.clubID) {
                    onConfirmedReturn?(result)
                }
                if let result = pendingWelcomeReturn, result.matches(target: target, identity: identity, access: access) {
                    onWelcomeConfirmedReturn?(result)
                }
            }) { opened in Group {
                NavigationStack {
                    ClubOperationsWorkspaceView(target: target, identity: identity, access: access, coordinator: coordinator,
                        hostApplication: hostApplication, onConfirmedChange: { result in
                            guard visit?.id == opened.id, lastVisit?.id == opened.id,
                                  opened.matches(target: target, identity: identity, access: access), result.identity == identity else { return }
                            pendingReturn = result
                        }, onWelcomeConfirmedChange: { result in
                            guard visit?.id == opened.id, lastVisit?.id == opened.id,
                                  opened.matches(target: target, identity: identity, access: access),
                                  result.matches(target: target, identity: identity, access: access) else { return }
                            pendingWelcomeReturn = result
                        })
                }.id(opened.id)
                .environment(\.rootSignIn, sheetSignIn)
            }.cySheet(detents: [.large])
            }
            .onChange(of: identity) { _, _ in visit?.retire(); lastVisit?.retire(); pendingReturn = nil; pendingWelcomeReturn = nil; visit = nil }
            .onChange(of: ObjectIdentifier(access)) { _, _ in visit?.retire(); lastVisit?.retire(); pendingReturn = nil; pendingWelcomeReturn = nil; visit = nil }
    }
}

struct ClubOperationsWorkspaceView: View {
    let target: ClubOperationsTarget
    let identity: ClubReadIdentity?
    let access: any ClubOperationsAccess
    let coordinator: ClubOperationsCoordinator
    var hostApplication: ClubGovernanceContext? = nil
    var requestedTab: String? = ClubWorkspaceTab.manage.rawValue
    var onConfirmedChange: ((ClubProfileConfirmedReturn) -> Void)? = nil
    var onWelcomeConfirmedChange: ((ClubWelcomeNoteConfirmedReturn) -> Void)? = nil
    var onEnterClubManagement: ((ClubCreateToManageDestination) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @StateObject private var profileChoice = ClubProfileChoiceController()
    @StateObject private var profileMedia = ClubProfileMediaFlow()
    @StateObject private var profileDraft = ClubProfileLocalDraftFlow()
    @StateObject private var draftVisit = ClubProfileDraftVisit()
    @StateObject private var createStepBar = ClubCreateStepBar()
    @Environment(\.scenePhase) private var scenePhase
    @State private var snapshot: ClubOperationsSnapshot?
    @State private var transferInsteadShown = false
    /// pq-club (MP scene-club-edit wxml:207-234): 解散前待处理 is a pop-up sheet over the edit page, not a pushed page.
    @State private var dissolveSheetShown = false
    @State private var draft = ClubOperationsDraft()
    @State private var baseline = ClubOperationsDraft()
    @State private var state: ClubOperationsState = .idle
    @State private var review: ClubOperationsReview?
    @State private var loading = false
    /// MP create wxml:15: true only after the check has decided this account is not a host, while the page is still the loading shell and hostAutoOpen has not taken over.
    @State private var hostRedirecting = false
    @State private var errorKey: String?
    @State private var serverMessage: String?
    @State private var generation: UInt64 = 0
    @State private var welcomeReadGeneration: UInt64 = 0
    @State private var screenIdentity: ClubReadIdentity?
    @State private var showDiscard = false
    @State private var readbackUnavailable = false
    @State private var ownerID = UUID()
    @State private var artworkRevision = UUID()
    @State private var createReceiptIdentity: ClubReadIdentity?
    @State private var createReceiptClubID: Int?
    /// pp2 (MP create js:412 submissionReceipt): 名称 · 城市 as submitted; the readback resets the draft.
    @State private var createReceiptFacts: [String] = []
    @State private var readbackIdentity: ClubReadIdentity?
    @State private var enteredManageDestination: ClubCreateToManageDestination?
    @State private var lastSubmittedReview: ClubOperationsReview?
    @State private var lastReportedReturn: UUID?
    private struct WorkspaceKey: Equatable {
        let target: ClubOperationsTarget
        let identity: ClubReadIdentity?
        let accessID: ObjectIdentifier
        let namespace: String?
        let viewerRevision: UInt64?
    }
    private var workspaceKey: WorkspaceKey {
        let context = draftVisit.enabled ? access.profileDrafts : nil
        return .init(target: target, identity: identity, accessID: ObjectIdentifier(access), namespace: context?.namespace, viewerRevision: context?.viewerRevision)
    }
    private struct DraftObservation: Equatable {
        let bytes: Data?
        let logoReceipt: UUID?
        let coverReceipt: UUID?
    }
    private var draftObservation: DraftObservation {
        .init(bytes: ClubProfileLocalDraftForm(draft).contentIdentity, logoReceipt: draft.logoUpload?.id, coverReceipt: draft.coverUpload?.id)
    }
    private var dirty: Bool { !ClubProfileLocalDraftForm(draft).exactlyMatches(.init(baseline)) || draft != baseline }
    private var profileDraftEnabled: Bool { target != .create && draftVisit.enabled }
    private var profileDraftBlocked: Bool { profileDraftEnabled && (!draftVisit.matches(target: target, identity: identity, access: access) || profileDraft.blocksEditing) }
    private var originalBusy: Bool {
        switch state { case .preparing, .reviewing, .preflighting, .submitting: return true; default: return false }
    }
    private var submitPhase: CYSubmitPhase {
        switch state {
        case .preparing, .preflighting, .submitting: return .working
        case .acknowledged: return .done
        case .rejected, .notSent, .outcomeUnknown: return .failed
        default: return .idle
        }
    }
    private var title: LocalizedStringKey { target == .create ? "club.ops.create" : "club.ops.manage" }
    /// MP `--cy-color-status-danger-soft` (danger at 14 %) behind the 危险操作 card.
    private static let dangerSoft = CYDS.Tone.danger.opacity(0.14)
    static func makeCreateToManageFlow(
        access: any ClubOperationsAccess,
        snapshot: ClubOperationsSnapshot?,
        readbackUnavailable: Bool,
        createReceiptIdentity: ClubReadIdentity?,
        createReceiptClubID: Int?,
        currentIdentity: ClubReadIdentity?,
        readbackIdentity: ClubReadIdentity?,
        requestedTab: String?,
        enteredManageDestination: ClubCreateToManageDestination?
    ) -> ClubCreateToManageFlowState {
        let gate = ClubCreationGate(access: access)
        var ownedIDs = snapshot?.ownedClubIDs ?? []
        if let profileID = snapshot?.profile?.club.id, !ownedIDs.contains(profileID) {
            ownedIDs.append(profileID)
        }
        let readbackSucceeded = !readbackUnavailable && snapshot != nil && readbackIdentity != nil
        return ClubCreateToManageFlowState(
            gate: gate,
            receiptAccountId: createReceiptIdentity?.accountID,
            receiptClubId: createReceiptClubID,
            currentAccountId: currentIdentity?.accountID,
            readbackAccountId: readbackIdentity?.accountID,
            readbackOwnedClubIds: ownedIDs,
            readbackSucceeded: readbackSucceeded,
            readbackUnavailable: readbackUnavailable,
            requestedTab: requestedTab,
            enteredDestination: enteredManageDestination
        )
    }
    var createToManageFlow: ClubCreateToManageFlowState {
        Self.makeCreateToManageFlow(
            access: access,
            snapshot: snapshot,
            readbackUnavailable: readbackUnavailable,
            createReceiptIdentity: createReceiptIdentity,
            createReceiptClubID: createReceiptClubID,
            currentIdentity: identity,
            readbackIdentity: readbackIdentity,
            requestedTab: requestedTab,
            enteredManageDestination: enteredManageDestination
        )
    }
    /// CLB-r9-create-02: the create check answered and this account is not a host (MP `goApply` sets bootstrapState redirecting, then opens apply).
    private func sendsToHostApplication(_ value: ClubOperationsSnapshot) -> Bool {
        guard target == .create, !value.canCreate, value.accountRole != "club", hostApplication != nil else { return false }
        return ClubCreatePageModel.interpret(signedIn: identity != nil, configured: access.isConfigured, loading: false, gate: ClubCreationGate(access: access),
                                             snapshot: value, readback: .received(value), onPlayerFirstEntry: false).showsHostApplication
    }
    private var hostAutoOpenActive: Bool {
        guard !loading, let value = snapshot else { return false }
        return sendsToHostApplication(value)
    }
    var body: some View {
        Form {
            // vf 12-11 (MP edit wxml:7 cy-page-title 「编辑资料」): the edit page opens on its own L1 title (58 rpx, 800)
            // under the bare nav bar; the create wizard's nav bar carries no title (MP create wxml:6-10).
            if target != .create {
                Section {
                    Text(title)
                        .cyText(.pageTitle, weight: .heavy)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, ClubMP.rpx(40))
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                }
            }
            // MP create wxml:13-16: 正在确认创建资格 while the check runs. 正在前往主理人申请 once it is sending a non-host to apply.
            if loading || (target == .create && hostRedirecting) {
                if target == .create, hostRedirecting {
                    ProgressView { Text("club.ops.create.redirectingHost") }
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("club.ops.loading").listRowBackground(Color.clear)
                } else if target == .create, snapshot == nil {
                    // mp-club r3 pass 100 (P42): the first create check is the shared skeleton with the same words.
                    CYSkeleton(variant: .formSection, label: "club.ops.create.checking")
                        .accessibilityIdentifier("club.ops.loading").listRowBackground(Color.clear)
                } else if target == .create {
                    ProgressView { Text("club.ops.create.checking") }
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("club.ops.loading").listRowBackground(Color.clear)
                } else {
                    // mp-states r3 (MP scene-club-edit wxml:3): the edit read shows 正在读取俱乐部资料 in words.
                    CYSkeleton(variant: .formSection, label: "club.ops.edit.loading")
                        .accessibilityIdentifier("club.ops.loading").listRowBackground(Color.clear)
                }
            }
            // CLB-create-03 (MP create wxml:16-28): guest → 登录; a failed check → 重新检查.
            if identity == nil {
                // Round 4 copy (MP create wxml:20): the create page says 登录后创建俱乐部.
                ContentUnavailableView {
                    Label(LocalizedStringKey(target == .create ? "club.ops.create.signedOut" : "club.ops.signedOut"), systemImage: "person.crop.circle")
                } actions: { CYStateActions {
                    // mp-states r3: 登录 opens the root sign-in sheet over this page (it re-reads with the new identity);
                    // leaving for the 我的 tab is only the fallback when no root sign-in exists.
                    if rootSignIn.isAvailable || rootTabSwitch.isAvailable {
                        Button { if rootSignIn.isAvailable { rootSignIn() } else { dismiss(); rootTabSwitch(.mine) } } label: { Text("club.host.signIn.action") }
                            .buttonStyle(.cy(.primary))
                            .accessibilityIdentifier("club.host.signIn.action")
                    }
                } }.listRowBackground(Color.clear)
            }
            else if !access.isConfigured { Text("club.ops.unavailable") }
            if target != .create, errorKey == "club.ops.error.forbidden" {
                // CLB-edit-07 (MP scene-club-edit wxml:5): a dedicated 暂无编辑权限 state with 返回俱乐部.
                ContentUnavailableView {
                    Label { Text("club.ops.edit.noPermission").accessibilityIdentifier("club.ops.error") } icon: { Image(systemName: "lock") }
                } actions: { CYStateActions {
                    Button { dismiss() } label: { Text("club.ops.edit.backToClub") }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("club.ops.edit.backToClub")
                } }.listRowBackground(Color.clear)
            } else if let errorKey, target == .create, snapshot == nil {
                // Round 4 copy (MP create wxml:16-18): a failed create check is 创建资格未确认 + the reason + 重新检查.
                // CLB-r10-nat-create-04: shown as a `ContentUnavailableView`.
                ContentUnavailableView {
                    Label("club.ops.create.checkFailed", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(LocalizedStringKey(errorKey)).accessibilityIdentifier("club.ops.error")
                } actions: { CYStateActions {
                    // MP create wxml:18: primary 重新检查, secondary 返回上一页.
                    if !loading, identity != nil {
                        Button("club.ops.recheck") { Task { await load() } }
                            .buttonStyle(.cy(.primary))
                            .accessibilityIdentifier("club.ops.recheck")
                    }
                    Button("team.page.goBack") { dismiss() }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("clubCreate.checkFailed.back")
                } }.listRowBackground(Color.clear)
            } else if let errorKey, target != .create, snapshot == nil, errorKey == "club.ops.readFailed" {
                // mp-states r3 (MP scene-club-edit wxml:6): a failed edit read is one 编辑资料没能打开 state,
                // the server sentence (or the local fallback) as its description and 重新加载 inside.
                ContentUnavailableView {
                    Label("club.ops.edit.loadFailed", systemImage: "exclamationmark.triangle")
                } description: {
                    if let serverMessage { Text(verbatim: serverMessage).accessibilityIdentifier("club.ops.error") }
                    else { Text(LocalizedStringKey(errorKey)).accessibilityIdentifier("club.ops.error") }
                } actions: { CYStateActions {
                    if !loading, identity != nil {
                        Button("club.ops.edit.reload") { Task { await load() } }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityIdentifier("club.ops.recheck")
                    }
                } }.listRowBackground(Color.clear)
            } else if let errorKey {
                Text(LocalizedStringKey(errorKey)).accessibilityIdentifier("club.ops.error")
                if !loading, identity != nil {
                    Button("club.ops.recheck") { Task { await load() } }
                        .accessibilityIdentifier("club.ops.recheck")
                }
            }
            if let serverMessage, !(target != .create && snapshot == nil && errorKey == "club.ops.readFailed") {
                Text(verbatim: serverMessage).textSelection(.enabled)
            }
            if let snapshot, !(target == .create && isCreateOutcomeUnknown), !hostRedirecting, !createSucceeded { content(snapshot) }
            if target == .create, case .outcomeUnknown = state, !loading, scenePhase == .active, let identity, access.identity == identity, access.isConfigured, case .outcomeUnknown = coordinator.state(target: .create), case .received = coordinator.readback(target: .create) {
                let page = ClubCreatePageModel.interpret(signedIn: true, configured: true, loading: false, gate: ClubCreationGate(access: access), snapshot: nil, readback: coordinator.readback(target: .create), onPlayerFirstEntry: false)
                ClubCreateCurrentRecordSection(countText: page.recordCountText)
            }
            status
        }
        .scrollContentBackground(.hidden)
        // vf 12-11 (MP create wxss:5 / club-apply-form): flat --cy-bg-page ground, 32 rpx page gutter and 104 rpx form
        // rows (.frow); no ambient glow the mini-program lacks.
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .contentMargins(.horizontal, ClubMP.rpx(32), for: .scrollContent)
        .environment(\.defaultMinListRowHeight, ClubMP.rpx(104))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if target == .create, createStepBar.step != nil, snapshot?.canCreate == true, !createSucceeded {
                ClubCreateStepBarView(bar: createStepBar, submitting: loading, submitPhase: submitPhase)
                    .disabled(loading || state.locksForm || profileDraftBlocked)
            } else if target != .create, let value = snapshot, value.profile != nil {
                // CLB-edit-01 / CLB-edit-05 (fix-r8-club): MP scene-club-edit pins 保存修改 in the bottom bar
                // (wxml:161-170); a failed save replaces it with 保存失败 + 重新保存 / 继续编辑.
                // vf 12-11 (MP club-apply-form .bottom): 16 rpx over / 24 rpx under the button, page gutter, and the
                // page ground fading in over the top 30 % so the last card scrolls out under it.
                editSaveBar(value)
                    .padding(.horizontal, ClubMP.rpx(32))
                    .padding(.top, ClubMP.rpx(16))
                    .padding(.bottom, ClubMP.rpx(24))
                    .frame(maxWidth: .infinity)
                    .background {
                        LinearGradient(stops: [.init(color: CYDS.Tone.bg.opacity(0), location: 0), .init(color: CYDS.Tone.bg, location: 0.3)],
                                       startPoint: .top, endPoint: .bottom)
                            .ignoresSafeArea(edges: .bottom)
                    }
            }
        }
        .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .modifier(ClubOpsHiddenNavigationTitle())
        .animation(reduceMotion ? nil : CYMotion.fade, value: loading)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                // MP create index.js onBack: a wizard step returns to the previous step (step 1 returns to the intro).
                // The intro's back leaves, and a filled intro asks 放弃创建俱乐部？ first.
                if target == .create, let step = createStepBar.step, step > 0 {
                    Button("club.ops.create.previousStep") {
                        createStepBar.back()
                    }
                    .accessibilityIdentifier("club.ops.close")
                } else {
                    Button("club.ops.close") {
                        if dirty || state.locksForm { showDiscard = true } else { dismiss() }
                    }
                    .accessibilityIdentifier("club.ops.close")
                }
            }
            // CLB-r9-create-03 (MP create wxml:6-8): 「n / 4」 at the bar's trailing end while a wizard step shows.
            if target == .create, let step = createStepBar.step, (1...4).contains(step) {
                ToolbarItem(placement: .topBarTrailing) {
                    // vf 12-11 (MP .cc-stepcount): 24 rpx in text-secondary.
                    Text(verbatim: "\(step) / 4")
                        .cyText(.label)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityLabel(Text(verbatim: ClubPlayerCopy.progressLabel(step, locale: locale)))
                        .accessibilityIdentifier("club.create.stepCount")
                }
            }
        }
        .interactiveDismissDisabled(dirty || state.locksForm || (target == .create && (createStepBar.step ?? 0) > 0))
        .modifier(ClubCreateHostAutoOpen(active: hostAutoOpenActive, identity: identity, governance: hostApplication))
        .confirmationDialog(target == .create ? "club.ops.create.discardTitle" : "club.ops.discardTitle", isPresented: $showDiscard, titleVisibility: .visible) {
            if !profileDraftEnabled {
                Button(target == .create ? "club.ops.create.discard" : "club.ops.discard", role: .destructive) { dismiss() }
            } else {
                Button { if !draftVisit.matches(target: target, identity: identity, access: access) || preserveDraftBeforeLeaving() { dismiss() } } label: { Text("localDraft.keepAndClose", tableName: "ClubProfileLocalDraft") }
                if profileDraft.canDiscard && !originalBusy {
                    Button(role: .destructive) { if profileDraft.discard() { dismiss() } } label: { Text("localDraft.discardAndClose", tableName: "ClubProfileLocalDraft") }
                }
            }
            Button(target == .create ? "club.ops.create.keep" : "club.ops.keepEditing", role: .cancel) {}
        } message: {
            if !profileDraftEnabled { Text(target == .create ? "club.ops.create.discardMessage" : "club.ops.discardMessage") }
            else { Text("localDraft.closeMessage", tableName: "ClubProfileLocalDraft") }
        }
        .cySheet(item: $review, onDismiss: cancelReview) { pending in Group {
            NavigationStack {
                ClubOperationsReviewView(review: pending, canSubmit: coordinator.writeAvailability != .unverified, isExample: coordinator.writeAvailability == .syntheticOnly, onCancel: cancelReview) {
                    review = nil; state = .preflighting
                    Task { await confirm(pending) }
                }
            }.interactiveDismissDisabled(state == .preflighting || state == .submitting)
        }.cySheet(detents: [.large])
        }
        .background {
            if let session = profileChoice.session {
                ClubProfileChoicePresentationOwner(controller: profileChoice, session: session, draft: $draft,
                    context: profileChoiceContext, isCurrent: profileChoiceIsCurrent)
                    .id(session.id)
            }
        }
        .background(ClubProfileMediaOwnerAnchor(flow: profileMedia).frame(width: 0, height: 0))
        .onChange(of: artworkRevision) { _, _ in profileMedia.retire() }
        .onChange(of: identity) { _, _ in profileMedia.retire() }
        .onChange(of: profileChoiceContext) { _, _ in profileChoice.close() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { _ = preserveDraftBeforeLeaving(); if draftVisit.enabled { draftVisit.retire(); profileDraft.retire(); snapshot = nil; loading = false }; profileChoice.close(); profileMedia.retire() } }
        .onChange(of: draftObservation) { _, _ in
            guard profileDraftEnabled, draftVisit.matches(target: target, identity: identity, access: access),
                  screenIdentity == identity, access.identity == identity else { return }
            _ = profileDraft.persist(draft)
        }
        .task(id: workspaceKey) {
            if draftVisit.enabled {
                guard draftVisit.matches(target: target, identity: identity, access: access) else {
                    draftVisit.retire(); profileDraft.retire(); snapshot = nil; draft = .init(); baseline = .init()
                    generation &+= 1; cancelReview(); return
                }
            } else { draftVisit.bind(target: target, identity: identity, access: access) }
            profileDraft.retire(); lastSubmittedReview = nil; lastReportedReturn = nil
            generation &+= 1; cancelReview(); snapshot = nil; draft = .init(); baseline = .init()
            screenIdentity = identity; errorKey = nil; serverMessage = nil; readbackUnavailable = false
            readbackIdentity = nil; enteredManageDestination = nil
            if createReceiptIdentity == nil || createReceiptIdentity?.accountID == identity?.accountID {
                createReceiptIdentity = nil; createReceiptClubID = nil; createReceiptFacts = []
            }
            coordinator.synchronizeSession()
            state = coordinator.state(target: target); loading = false
            await load()
        }
        .onDisappear {
            _ = preserveDraftBeforeLeaving()
            profileChoice.close()
            generation &+= 1
            if let screenIdentity { coordinator.leaveScreen(target: target, expectedIdentity: screenIdentity, ownerID: ownerID) }
        }
    }
    private var profileChoiceContext: ClubProfileChoiceContext? {
        ClubProfileChoiceContext(target: target, identity: identity, access: access, profile: snapshot?.profile, sourceRevision: artworkRevision)
    }
    private func profileChoiceIsCurrent(_ expected: ClubProfileChoiceContext) -> Bool {
        scenePhase == .active && screenIdentity == identity && !loading && !state.locksForm && !profileDraftBlocked && review == nil &&
            expected.matches(target: target, identity: identity, access: access, profile: snapshot?.profile, sourceRevision: artworkRevision)
    }
    @ViewBuilder private func content(_ value: ClubOperationsSnapshot) -> some View {
        // mp-club r3 pass 18 (OWNER RULE): the MP edit page (scene-club-edit wxml) has no club head; the page title is
        // 编辑资料 and the form starts at 俱乐部形象 (头像 / 封面), so the cover · name · city · role row is gone.
        if target == .create && !value.canCreate {
            ClubCreateBlockedState(value: value, identity: identity, access: access, hostApplication: hostApplication) { dismiss() }
        } else {
            if profileDraftEnabled {
                ClubProfileDraftRecoverySection(flow: profileDraft, busy: loading || originalBusy || !draftVisit.matches(target: target, identity: identity, access: access), restore: {
                    guard draftVisit.matches(target: target, identity: identity, access: access) else { return }
                    if let restored = profileDraft.restore() { draft = restored }
                }, discard: {
                    guard draftVisit.matches(target: target, identity: identity, access: access) else { return }
                    if profileDraft.discard() { draft = baseline; snapshot = nil; Task { await load(discardingLocalInput: true) } }
                }, readFresh: { Task { await load() } }, useCurrentImages: {
                    guard draftVisit.matches(target: target, identity: identity, access: access) else { return }
                    draft.discardMedia(.logo, original: value.profile); draft.discardMedia(.cover, original: value.profile)
                })
            }
            // CLB-create-01: MP create step 3 carries a 16:9 cover and a 1:1 logo above the name. mp-club r3 pass 12
            // (MP create wxml:57-97): in the stepped flow it sits under the step header, so the form places it.
            let mediaEnabled = scenePhase == .active && !loading && !state.locksForm && !profileDraftBlocked && access.identity == identity
            let steppedCreate = target == .create && !ClubPlayerSurface.flatCreateForm
            if !steppedCreate {
                ClubProfileMediaSection(draft: $draft, snapshot: value, identity: identity, service: access.profileMedia,
                    flow: profileMedia, enabled: mediaEnabled)
            }
            ClubOperationsProfileForm(draft: $draft, isCreate: target == .create, isOwner: value.profile?.club.isOwner == true, joinPolicySupported: value.profile?.club.joinPolicySupported == true,
                choiceContext: profileChoiceContext, choiceIsCurrent: profileChoiceIsCurrent, choiceController: profileChoice,
                checkClubName: { await access.checkClubName($0) }, submitCreate: { Task { await prepare(.create(draft), confirmsInline: !ClubPlayerSurface.flatCreateForm) } },
                createNameTaken: createNameTakenMessage,
                createBar: steppedCreate ? createStepBar : nil,
                stepMedia: steppedCreate ? AnyView(ClubProfileMediaSection(draft: $draft, snapshot: value, identity: identity, service: access.profileMedia,
                    flow: profileMedia, enabled: mediaEnabled)) : nil)
                .disabled(loading || state.locksForm || profileDraftBlocked)
            if target == .create && ClubPlayerSurface.flatCreateForm {
                Section {
                    reviewProfileButton(value, inRow: true)
                        .disabled(loading || state.locksForm || profileDraftBlocked || (target != .create && !dirty) || (target == .create && ClubOperationsPort.missingCreateStep(clubType: draft.clubType, name: draft.name, city: draft.city) != nil))
                        .accessibilityIdentifier("club.ops.reviewProfile")
                }
            }
        }
        // pp2 (MP scene-club-edit order): 危险操作 follows 会员经营配置; the native-only welcome note, 开放设置 and
        // 俱乐部数据 rows the mini-program edit page lacks are kept after it.
        if ClubEditDissolveAccess.isAvailable(snapshot: value), let profile = value.profile, let governance = hostApplication {
            // Mini-program club/edit: owner-only dissolve. The blockers read gates the destructive step
            // and the transfer-owner alternative lives on the governance members list.
            Section {
                // pq-club (MP scene-club-edit wxml:146-156 + 207-234, danger-actions `club.dissolve`): 解散俱乐部 opens the
                // dissolve pop-up over the edit page — the 解散前待处理 blocker list with the three-part confirm — instead
                // of pushing a page. 改为转让主理人 (the confirm's lighter alternative) still opens 成员治理 inside it.
                // vf 12-11 (MP .danger-card, Figma 28:68): danger-soft card (radius 32 rpx, 28 rpx padding, 16 rpx gaps) with
                // the red 32 rpx / 600 title, the consequence in text-body and a full-width outlined danger pill (88 rpx).
                VStack(alignment: .leading, spacing: ClubMP.rpx(16)) {
                    Text("club.ops.dissolve").cyText(.cardTitle, weight: .semibold).foregroundStyle(CYDS.Tone.danger)
                        .accessibilityAddTraits(.isHeader)
                    Text("club.ops.dissolve.consequence").cyText(.label).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(role: .destructive) { dissolveSheetShown = true } label: {
                        Text("club.ops.dissolve")
                            .cyText(.label, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.danger)
                            .frame(maxWidth: .infinity, minHeight: ClubMP.rpx(88))
                            .overlay { Capsule().strokeBorder(CYDS.Tone.danger, lineWidth: ClubMP.rpx(2)) }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.cyPressable)
                    .disabled(loading || state.locksForm)
                    .opacity(loading || state.locksForm ? 0.4 : 1)
                    .accessibilityIdentifier("club.ops.dissolve")
                }
                .padding(ClubMP.rpx(28))
                .listRowBackground(Self.dangerSoft)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            } header: {
                // CLB-edit-02 (parity r2): MP 危险操作 section with its consequence beside the button.
                ClubEditSectionLabel(key: "club.ops.danger", danger: true)
            }
            .cyLayeredSheet(isPresented: $dissolveSheetShown, detents: [.medium, .large]) {
                NavigationStack {
                    ClubGovernanceReadView(operation: .dissolutionBlockers, scope: .init(clubID: profile.club.id), identity: identity,
                        access: governance.access, coordinator: governance.coordinator)
                        .environment(\.clubProfileDraftFlow, profileDraft)
                        .environment(\.clubDissolvedReturn, ClubDissolvedReturn(leave: { dissolveSheetShown = false; dismiss() }, clubName: profile.club.name,
                            transferInstead: { transferInsteadShown = true }))
                        // mp-club r3 pass 17 (MP scene-club-edit 危险操作 + danger-actions `club.dissolve.alt`, edit js:35-39
                        // goGovernance): 改为转让主理人 is the dissolve confirm's lighter alternative, not a permanent row here.
                        .navigationDestination(isPresented: $transferInsteadShown) {
                            ClubGovernanceReadView(operation: .bans, scope: .init(clubID: profile.club.id), identity: identity,
                                access: governance.access, coordinator: governance.coordinator)
                        }
                }
            }
        }
        if let profile = value.profile, profile.club.isOwner {
            ClubWelcomeNoteEntry(club: profile.club, identity: identity, access: access,
                enabled: scenePhase == .active && !loading && !state.locksForm, onConfirmed: { result in
                    guard scenePhase == .active, screenIdentity == identity,
                          result.matches(target: target, identity: identity, access: access) else { return }
                    onWelcomeConfirmedChange?(result)
                    Task { await refreshAfterWelcome(result) }
                })
            Section("club.ops.openSettings") {
                ForEach(ClubOpenSetting.allCases, id: \.rawValue) { setting in
                    if let enabled = profile.value(setting) {
                        Button {
                            Task { await prepare(.openSetting(setting, enabled: !enabled, previous: enabled)) }
                        } label: {
                            LabeledContent(LocalizedStringKey("club.ops." + setting.rawValue)) { Text(enabled ? "club.ops.enabled" : "club.ops.disabled") }
                        }
                        .disabled(loading || state.locksForm)
                        .accessibilityIdentifier("club.ops.setting." + setting.rawValue)
                    } else { LabeledContent(LocalizedStringKey("club.ops." + setting.rawValue)) { Text("club.ops.unknownValue") } }
                }
            }
            // CLB-edit-03 (fix-r8-club): the legacy 设为管理员 rows are gone; MP edit has none, and roles live on
            // governance 角色与权限.
        }
        if target != .create, let profile = value.profile {
            ClubEditFactsSection(clubID: profile.club.id, governanceAvailable: hostApplication != nil)
        }
        if access.writeAvailability == .unverified, !(target == .create && !value.canCreate) {
            Section { Text("club.ops.writeGated").accessibilityIdentifier("club.ops.writeGated") }
        }
    }
    /// CLB-edit-05: the last profile save was rejected; the bottom bar carries the failure until 继续编辑.
    private var editSaveFailed: Bool {
        guard target != .create, case .rejected = state, let last = lastSubmittedReview, case .update = last.command else { return false }
        return true
    }
    /// CLB-r10-nat-edit-02 (MP scene-club-edit save-failed): the bar stays the plain 保存修改 button; a rejected save is
    /// an alert with the server sentence, 重新保存 and 继续编辑 (cancel).
    private func editSaveBar(_ value: ClubOperationsSnapshot) -> some View {
        reviewProfileButton(value)
            .disabled(loading || state.locksForm || profileDraftBlocked || !dirty)
            .accessibilityIdentifier("club.ops.reviewProfile")
            .cyDialogSheet("clubR8b.edit.saveFailed", isPresented: editSaveFailedPresented) {
                Button("clubR8b.edit.saveAgain") {
                    state = .idle
                    saveProfile(value)
                }
                .disabled(loading || profileDraftBlocked)
                .accessibilityIdentifier("club.ops.edit.saveAgain")
                Button("club.ops.keepEditing", role: .cancel) { state = .idle }
                    .accessibilityIdentifier("club.ops.edit.keepEditing")
            } message: {
                if case .rejected(let failure) = state, let message = failure.message { Text(verbatim: message) }
            }
    }
    private var editSaveFailedPresented: Binding<Bool> {
        Binding(get: { editSaveFailed }, set: { presented in if !presented, editSaveFailed { state = .idle } })
    }
    private func saveProfile(_ value: ClubOperationsSnapshot) {
        let command: ClubOperationsCommand
        if let original = value.profile { command = .update(draft, original: original) }
        else { command = .create(draft) }
        // CLB-edit-05 (fix-r8-club): MP 保存修改 saves on the tap; the review sheet stays only when writes are unverified.
        Task { await prepare(command, confirmsInline: target != .create) }
    }
    @ViewBuilder private func reviewProfileButton(_ value: ClubOperationsSnapshot, titleKey: LocalizedStringKey? = nil, inRow: Bool = false) -> some View {
        let labelKey = titleKey ?? LocalizedStringKey(target == .create ? "club.ops.create" : "club.ops.reviewProfile")
        // A Form row action keeps the Settings look; the pinned bottom bar carries the one prominent button.
        if inRow {
            Button {
                saveProfile(value)
            } label: {
                Text(labelKey)
            }
        } else {
            CYSubmitButton(labelKey, doneTitle: "club.ops.acknowledged", phase: submitPhase, kind: .primary, fullWidth: true) {
                saveProfile(value)
            }
        }
    }
    @ViewBuilder private var status: some View {
        Section {
            switch state {
            case .preparing, .preflighting, .submitting:
                ProgressView("club.ops.checking")
            case .notSent: Text("club.ops.notSent").accessibilityIdentifier("club.ops.notSent")
            case .acknowledged(let receipt):
                // pp2 (MP create wxml:29-31): the create success state is its own title + 名称 · 城市 + CTA (below), not 已保存.
                if target != .create {
                    Text("club.ops.acknowledged").accessibilityIdentifier("club.ops.acknowledged")
                    if let message = receipt.message { Text(verbatim: message) }
                }
            case .rejected(let failure):
                if target == .create {
                    // CLB-r8-create-01 (fix-r8-club): MP create wxml:134-135 创建没有完成 + the reason + 重试. A taken
                    // name shows 去改名称 instead of 重试 (MP wxml:135, js:482 refreshStep(3)); the wizard stays put until tapped.
                    Text("clubR8b.create.failed").font(.headline).foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("club.ops.create.failed")
                    Text(verbatim: failure.message ?? appLocalized("clubR8b.create.failedHint", locale: locale))
                    if createNameTakenMessage == nil {
                        Button("clubR8b.retry") { Task { await prepare(.create(draft), confirmsInline: true) } }
                            .disabled(loading || identity == nil)
                            .accessibilityIdentifier("club.ops.create.retry")
                    } else {
                        // CLB-r8-create-01 (r9, MP create wxml:135 action 去改名称, js:482 refreshStep(3)).
                        Button("club.ops.create.editName") { createStepBar.editName() }
                            .accessibilityIdentifier("club.ops.create.editName")
                    }
                } else if !editSaveFailed {
                    Text("club.ops.rejected")
                    if let message = failure.message { Text(verbatim: message) }
                }
            case .outcomeUnknown: Text("club.ops.outcomeUnknown").accessibilityIdentifier("club.ops.outcomeUnknown")
            default: EmptyView()
            }
            if readbackUnavailable { Text("club.ops.readbackUnavailable") }
            if createToManageFlow.requiresReadbackRecovery(state: state, hasSnapshot: snapshot != nil) {
                Button { Task { await readBack() } } label: {
                    if target == .create { Text(verbatim: ClubPlayerCopy.confirmResult(locale)) }
                    else { Text("club.ops.readBack") }
                }
                .disabled(loading).accessibilityIdentifier("club.ops.readBack")
            }
            if snapshot == nil, identity != nil, access.isConfigured, !loading, profileDraftEnabled,
               !draftVisit.matches(target: target, identity: identity, access: access) {
                ClubOperationsVisitClosedRow { dismiss() }
            } else if snapshot == nil, identity != nil, access.isConfigured, !loading {
                Button("club.ops.retryRead") {
                    Task {
                        if profileDraftEnabled && lastSubmittedReview == nil {
                            // Restarted UNKNOWN may have only the original durable journal,
                            // not an in-memory coordinator record. This read never unlocks it.
                            await load()
                        } else if createToManageFlow.requiresReadbackRecovery(state: state, hasSnapshot: snapshot != nil) {
                            await readBack()
                        } else {
                            await load()
                        }
                    }
                }.accessibilityIdentifier("club.ops.retryRead")
            }
            if target == .create, shouldShowPostCreateManagementClosure {
                postCreateManagementClosure
            }
        }
    }
    private var createPendingReview: Bool {
        if case .acknowledged(let receipt) = state { return receipt.pendingReview == true }
        return false
    }
    private var shouldShowPostCreateManagementClosure: Bool {
        if case .acknowledged = state { return true }
        if case .notSent = state { return true }
        return createReceiptClubID != nil || readbackUnavailable
    }
    @ViewBuilder private var postCreateManagementClosure: some View {
        let flow = createToManageFlow
        // CLB-create-02 (MP create wxml:29-31): 俱乐部已创建, then 名称 · 城市; semantic type, no raw headline.
        // CLB-create-02 (MP create wxml:30, js:415): a resubmission (status 0) reads 已重新提交，等待审核.
        // pp2 (MP create wxml:29 cy-empty kind="success"): a confirmed create leads with the success mark over its title.
        // vf 12-11 (MP cy-empty size lg, kind success): a 64 rpx check glyph in text-secondary (240 × 180 rpx box), the
        // title at 36 rpx / 600, 名称 · 城市 at 28 rpx under it, then the auto-width solid 进入俱乐部管理 — all centred on
        // the page ground, not in a card.
        if createSucceeded, flow.canEnterManagement {
            Image(systemName: "checkmark")
                .font(.largeTitle)
                .foregroundStyle(CYDS.Tone.text3)
                .frame(maxWidth: .infinity, minHeight: ClubMP.rpx(180))
                .padding(.top, ClubMP.rpx(160))
                .accessibilityHidden(true)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        Text(LocalizedStringKey(flow.blockReason == nil && createPendingReview ? "club.ops.createdStatus.resubmitted" : Self.createStatusKey(flow.blockReason)))
            .cyText(createSucceeded ? .sectionTitle : (flow.canEnterManagement ? .cardTitle : .body))
            .foregroundStyle(flow.canEnterManagement ? CYDS.Tone.text : CYDS.Tone.text2)
            .frame(maxWidth: createSucceeded ? .infinity : nil, alignment: createSucceeded ? .center : .leading)
            .multilineTextAlignment(createSucceeded ? .center : .leading)
            .accessibilityIdentifier("clubCreateManage.status")
            .listRowBackground(createSucceeded ? Color.clear : nil)
            .listRowSeparator(createSucceeded ? .hidden : .automatic)
        let createdFacts = (createReceiptFacts.isEmpty ? [draft.name, draft.city] : createReceiptFacts).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        if flow.canEnterManagement, !createdFacts.isEmpty {
            Text(verbatim: createdFacts.joined(separator: " · "))
                .cyText(createSucceeded ? .body : .bodyCompact).foregroundStyle(CYDS.Tone.text3)
                .frame(maxWidth: createSucceeded ? .infinity : nil, alignment: createSucceeded ? .center : .leading)
                .multilineTextAlignment(createSucceeded ? .center : .leading)
                .accessibilityIdentifier("clubCreateManage.facts")
                .listRowBackground(createSucceeded ? Color.clear : nil)
                .listRowSeparator(createSucceeded ? .hidden : .automatic)
        }
        Button {
            if let destination = Self.performEnterClubManagement(
                access: access,
                snapshot: snapshot,
                readbackUnavailable: readbackUnavailable,
                createReceiptIdentity: createReceiptIdentity,
                createReceiptClubID: createReceiptClubID,
                currentIdentity: identity,
                readbackIdentity: readbackIdentity,
                requestedTab: requestedTab,
                enteredManageDestination: &enteredManageDestination
            ) {
                onEnterClubManagement?(destination)
            }
        } label: {
            Text(flow.validatedTab == .manage || !flow.canEnterManagement ? "club.ops.enterManagement" : "club.ops.enterDetail")
        }
        // pp2 (MP create wxml:31 cta 进入俱乐部管理): the success state's one primary; the wizard bar is gone by then.
        // vf 12-11 (MP .cy-empty-cta): auto width, centred, 24 rpx under the facts.
        .buttonStyle(.cy(createSucceeded ? .primary : .secondary, fullWidth: !createSucceeded))
        .frame(maxWidth: .infinity)
        .disabled(loading || !flow.canEnterManagement)
        .accessibilityIdentifier("clubCreateManage.enterManagement")
        .listRowBackground(createSucceeded ? Color.clear : nil)
        .listRowSeparator(createSucceeded ? .hidden : .automatic)
        if let destination = enteredManageDestination,
           flow.canEnterManagement,
           destination.accountId == identity?.accountID {
            if destination.opensManagementWorkspace {
                NavigationLink {
                    ClubOperationsWorkspaceView(
                        target: .club(destination.clubId),
                        identity: identity,
                        access: access,
                        coordinator: coordinator,
                        hostApplication: hostApplication
                    )
                } label: {
                    Text("club.ops.openManagement")
                }
                .accessibilityIdentifier("clubCreateManage.destination")
            } else {
                Text("club.ops.destinationDetail")
                    .accessibilityIdentifier("clubCreateManage.fallbackDestination")
            }
        }
    }
    /// Core's flow copy is bilingual engineering text; the screen shows one localized line per state.
    static func createStatusKey(_ reason: ClubCreateToManageBlockReason?) -> String {
        switch reason {
        case nil: return "club.ops.createdStatus.ready"
        case .gateBlocked: return "club.ops.createdStatus.closed"
        case .awaitingConfirmedReceipt: return "club.ops.createdStatus.confirming"
        case .accountMismatch: return "club.ops.createdStatus.accountChanged"
        case .readbackFailed, .clubIdMismatch: return "club.ops.createdStatus.unread"
        }
    }
    @MainActor private func refreshAfterWelcome(_ result: ClubWelcomeNoteConfirmedReturn) async {
        guard scenePhase == .active, screenIdentity == identity,
              result.matches(target: target, identity: identity, access: access) else { return }
        let run = generation
        welcomeReadGeneration &+= 1; let welcomeRun = welcomeReadGeneration
        do {
            let fresh = try await ClubWelcomeNoteCurrentReadback.read(result, access: access,
                current: { scenePhase == .active && generation == run && welcomeReadGeneration == welcomeRun && screenIdentity == identity })
            guard !Task.isCancelled, scenePhase == .active, generation == run, welcomeReadGeneration == welcomeRun,
                  result.matches(target: target, identity: identity, access: access), fresh.target == target else { return }
            readbackUnavailable = false
            // Update actual current facts without resetting an unrelated, unsaved profile draft.
            snapshot = fresh
            if profileDraftEnabled, let profile = fresh.profile { profileDraft.compareFresh(profile) }
        } catch {
            guard scenePhase == .active, generation == run, welcomeReadGeneration == welcomeRun,
                  result.matches(target: target, identity: identity, access: access) else { return }
            readbackUnavailable = true
        }
    }
    @MainActor private func load(discardingLocalInput: Bool = false) async {
        guard let identity, access.isConfigured, !loading else { return }
        if profileDraftEnabled {
            guard draftVisit.matches(target: target, identity: identity, access: access) else { return }
            if let lastSubmittedReview { profileDraft.receiveOriginalResult(coordinator.state(target: target), review: lastSubmittedReview) }
            if !discardingLocalInput, dirty, !profileDraft.hasPersisted(draft) {
                guard profileDraft.retryPersistence(draft) else { return }
            }
        }
        generation &+= 1; let run = generation
        loading = true; errorKey = nil; serverMessage = nil
        do {
            let result = try await access.snapshot(target: target)
            guard generation == run, access.identity == identity, !Task.isCancelled,
                  !profileDraftEnabled || draftVisit.matches(target: target, identity: identity, access: access) else { return }
            guard result.target == target else { throw ClubOperationsBlock.changed }
            artworkRevision = UUID(); snapshot = result; draft = result.profile.map(ClubOperationsDraft.init(profile:)) ?? .init(); baseline = draft
            // MP create index.js:194-198: retitle the loading shell, then let hostAutoOpen open apply. The shell stays up until that push is requested.
            if sendsToHostApplication(result) {
                hostRedirecting = true
                await Task.yield()
                guard generation == run, access.identity == identity, !Task.isCancelled,
                      !profileDraftEnabled || draftVisit.matches(target: target, identity: identity, access: access) else {
                    hostRedirecting = false
                    loading = false
                    return
                }
                loading = false; state = coordinator.state(target: target)
                await Task.yield()
                guard generation == run, access.identity == identity, !Task.isCancelled,
                      !profileDraftEnabled || draftVisit.matches(target: target, identity: identity, access: access) else {
                    hostRedirecting = false
                    return
                }
                hostRedirecting = false
            } else {
                loading = false; state = coordinator.state(target: target)
            }
            if let profile = result.profile, profileDraftEnabled {
                let reconciled = profileDraft.begin(profile: profile, context: draftVisit.context)
                if reconciled, let receiptID = profileDraft.reconciledReviewID { reportConfirmedReturn(identity: identity, clubID: profile.club.id, receiptID: receiptID) }
            }
        } catch {
            guard generation == run, access.identity == identity, !Task.isCancelled,
                  !profileDraftEnabled || draftVisit.matches(target: target, identity: identity, access: access) else { return }
            loading = false; show(error)
        }
    }
    /// CLB-create-06 (MP create wxml:142-144): the stepped wizard's 创建俱乐部 confirms in place (创建中…) with no
    /// review sheet. The reviewed command still runs (prepare, then confirm); an unverified write path keeps the sheet,
    /// which explains why it cannot be sent. The flat form (UI tests) keeps the review sheet.
    @MainActor private func prepare(_ command: ClubOperationsCommand, confirmsInline: Bool = false) async {
        guard let identity, !state.locksForm, !loading, access.identity == identity,
              !profileDraftEnabled || draftVisit.matches(target: target, identity: identity, access: access) else { return }
        if case .update(let value, let original) = command, profileDraftEnabled {
            guard profileDraft.persist(value) else { return }
            do { try profileDraft.verifyForReview(value, original: original) }
            catch { show(error); return }
        }
        generation &+= 1; let run = generation
        state = .preparing; errorKey = nil; serverMessage = nil
        do {
            if case .update(_, let original) = command, profileDraftEnabled {
                let fresh = try await access.snapshot(target: target)
                guard run == generation, access.identity == identity, profileDraft.isCurrent, !Task.isCancelled else { return }
                guard fresh.target == target, let profile = fresh.profile else { throw ClubOperationsBlock.changed }
                profileDraft.compareFresh(profile)
                guard ClubProfileLocalDraftBaseline(original).matches(profile), !profileDraft.blocksEditing else { throw ClubOperationsBlock.changed }
            }
            let pending = try await coordinator.prepare(command, target: target, expectedIdentity: identity, ownerID: ownerID)
            guard run == generation, access.identity == identity, !Task.isCancelled else { coordinator.cancel(pending); return }
            if confirmsInline, coordinator.writeAvailability != .unverified {
                state = .preflighting
                await confirm(pending)
                return
            }
            review = pending; state = coordinator.state(target: target)
        } catch {
            guard run == generation, access.identity == identity else { return }
            state = coordinator.state(target: target); show(error)
        }
    }
    private func cancelReview() {
        if let review { coordinator.cancel(review) }; review = nil
        state = coordinator.state(target: target)
    }
    @MainActor private func confirm(_ pending: ClubOperationsReview) async {
        if case .update = pending.command, profileDraftEnabled,
           (!draftVisit.matches(target: target, identity: identity, access: access) || !profileDraft.beginSubmission(pending)) {
            coordinator.cancel(pending); state = coordinator.state(target: target); return
        }
        lastSubmittedReview = pending
        let preservedDraft = draft, preservedBaseline = baseline
        generation &+= 1; let run = generation
        Self.performBeginConfirm(
            pending,
            target: target,
            snapshot: &snapshot,
            readbackUnavailable: &readbackUnavailable,
            createReceiptIdentity: &createReceiptIdentity,
            createReceiptClubID: &createReceiptClubID,
            readbackIdentity: &readbackIdentity,
            enteredManageDestination: &enteredManageDestination
        )
        await coordinator.confirm(pending, onOriginalResult: { result in
            if profileDraftEnabled { profileDraft.receiveOriginalResult(result, review: pending) }
        })
        guard run == generation, !Task.isCancelled,
              !profileDraftEnabled || draftVisit.matches(target: target, identity: identity, access: access) else { return }
        Self.performFinishConfirm(
            pending,
            target: target,
            identity: identity,
            access: access,
            coordinator: coordinator,
            snapshot: &snapshot,
            draft: &draft,
            baseline: &baseline,
            state: &state,
            readbackUnavailable: &readbackUnavailable,
            artworkRevision: &artworkRevision,
            createReceiptIdentity: &createReceiptIdentity,
            createReceiptClubID: &createReceiptClubID,
            readbackIdentity: &readbackIdentity
        )
        if target == .create, case .create(let submitted) = pending.command { createReceiptFacts = [submitted.name, submitted.city] }
        if profileDraftEnabled { finishProfileReadback(pending, preservedDraft: preservedDraft, preservedBaseline: preservedBaseline) }
    }
    private var isCreateOutcomeUnknown: Bool {
        if case .outcomeUnknown = state { return true }
        return false
    }
    /// pp2 (MP create wxml:29-31, submitState success): a confirmed create replaces the wizard with the success state only.
    private var createSucceeded: Bool {
        guard target == .create, case .acknowledged = state else { return false }
        return true
    }
    /// Create rejection that names a taken club name. The name field shows the message and 去改名称 takes the user back to
    /// the name step on tap (no auto-jump); the lock stays if the result is unknown.
    private var createNameTakenMessage: String? {
        guard target == .create, case .rejected(let failure) = state, ClubNameCheck.isTakenMessage(failure.message) else { return nil }
        return failure.message
    }
    @MainActor static func unknownCreateCurrentCount(target: ClubOperationsTarget, state: ClubOperationsState,
        identity: ClubReadIdentity?, access: any ClubOperationsAccess, coordinator: ClubOperationsCoordinator,
        loading: Bool, active: Bool) -> Int? {
        coordinator.synchronizeSession()
        guard target == .create, case .outcomeUnknown = state, !loading, active,
              let identity, access.identity == identity, access.isConfigured,
              case .outcomeUnknown = coordinator.state(target: target),
              case .received(let current) = coordinator.readback(target: target), current.target == target,
              current.ownedClubIDs.allSatisfy({ $0 > 0 }),
              Set(current.ownedClubIDs).count == current.ownedClubIDs.count else { return nil }
        return current.ownedClubIDs.count
    }

    @MainActor private func readBack() async {
        guard let identity, !loading else { return }
        guard !profileDraftEnabled || draftVisit.matches(target: target, identity: identity, access: access) else { return }
        let preservedDraft = draft, preservedBaseline = baseline
        generation &+= 1; let run = generation; loading = true
        await coordinator.readBack(target: target, ownerID: ownerID)
        guard run == generation, !Task.isCancelled,
              !profileDraftEnabled || draftVisit.matches(target: target, identity: identity, access: access) else { return }
        Self.performFinishReadBack(
            target: target,
            identity: identity,
            access: access,
            coordinator: coordinator,
            loading: &loading,
            snapshot: &snapshot,
            draft: &draft,
            baseline: &baseline,
            state: &state,
            readbackUnavailable: &readbackUnavailable,
            artworkRevision: &artworkRevision,
            createReceiptIdentity: &createReceiptIdentity,
            createReceiptClubID: &createReceiptClubID,
            readbackIdentity: &readbackIdentity
        )
        if profileDraftEnabled, let lastSubmittedReview { finishProfileReadback(lastSubmittedReview, preservedDraft: preservedDraft, preservedBaseline: preservedBaseline) }
    }
    private func preserveDraftBeforeLeaving() -> Bool {
        guard profileDraftEnabled, dirty else { return true }
        // A submission/UNKNOWN marker is already durable and must not be rewritten.
        if originalBusy || state.locksForm || profileDraft.blocksEditing { return profileDraft.hasPersisted(draft) }
        return profileDraft.persist(draft)
    }
    private func finishProfileReadback(_ pending: ClubOperationsReview, preservedDraft: ClubOperationsDraft, preservedBaseline: ClubOperationsDraft) {
        guard profileDraftEnabled, draftVisit.matches(target: target, identity: identity, access: access), pending.identity == identity, access.identity == identity, screenIdentity == identity,
              pending.target == target else { return }
        guard case .acknowledged = coordinator.state(target: target),
              case .received(let value) = coordinator.readback(target: target),
              value.target == target, let profile = value.profile else {
            // Rejection/UNKNOWN/no readback must never erase the user's input.
            if case .received(let value) = coordinator.readback(target: target), let profile = value.profile {
                profileDraft.observeUnconfirmedReadback(profile)
            }
            draft = preservedDraft; baseline = preservedBaseline; return
        }
        switch pending.command {
        case .update(let submitted, let original):
            let matches = ClubProfileLocalDraftBaseline(original).sameRole(profile) &&
                ClubProfileLocalDraftForm(submitted).submitted(against: original).matchesReadback(profile)
            profileDraft.receiveOriginalResult(coordinator.state(target: target), review: pending)
            let cleared = profileDraft.reconcile(profile)
            if !cleared { draft = preservedDraft; baseline = preservedBaseline }
            if matches { reportConfirmedReturn(identity: pending.identity, clubID: profile.club.id, receiptID: pending.id) }
        case .openSetting(let setting, let enabled, _):
            draft = preservedDraft; baseline = preservedBaseline
            profileDraft.compareFresh(profile)
            if profile.value(setting) == enabled { reportConfirmedReturn(identity: pending.identity, clubID: profile.club.id, receiptID: pending.id) }
        case .memberRole:
            draft = preservedDraft; baseline = preservedBaseline; profileDraft.compareFresh(profile)
        case .create: break
        }
    }
    private func reportConfirmedReturn(identity: ClubReadIdentity, clubID: Int, receiptID: UUID) {
        guard target == .club(clubID), self.identity == identity, access.identity == identity,
              screenIdentity == identity, lastReportedReturn != receiptID else { return }
        lastReportedReturn = receiptID
        onConfirmedChange?(.init(identity: identity, clubID: clubID, receiptID: receiptID))
    }
    @MainActor static func performBeginConfirm(
        _ pending: ClubOperationsReview,
        target: ClubOperationsTarget,
        snapshot: inout ClubOperationsSnapshot?,
        readbackUnavailable: inout Bool,
        createReceiptIdentity: inout ClubReadIdentity?,
        createReceiptClubID: inout Int?,
        readbackIdentity: inout ClubReadIdentity?,
        enteredManageDestination: inout ClubCreateToManageDestination?
    ) {
        snapshot = nil; readbackUnavailable = false; readbackIdentity = nil; enteredManageDestination = nil
        if target == .create { createReceiptIdentity = pending.identity; createReceiptClubID = nil }
    }
    @MainActor static func performFinishConfirm(
        _ pending: ClubOperationsReview,
        target: ClubOperationsTarget,
        identity: ClubReadIdentity?,
        access: any ClubOperationsAccess,
        coordinator: ClubOperationsCoordinator,
        snapshot: inout ClubOperationsSnapshot?,
        draft: inout ClubOperationsDraft,
        baseline: inout ClubOperationsDraft,
        state: inout ClubOperationsState,
        readbackUnavailable: inout Bool,
        artworkRevision: inout UUID,
        createReceiptIdentity: inout ClubReadIdentity?,
        createReceiptClubID: inout Int?,
        readbackIdentity: inout ClubReadIdentity?
    ) {
        guard access.identity == pending.identity else { return }
        state = coordinator.state(target: target)
        if target == .create, case .acknowledged(let receipt) = state {
            createReceiptIdentity = pending.identity
            createReceiptClubID = receipt.clubID
        }
        performAcceptReadback(
            target: target,
            identity: identity,
            access: access,
            coordinator: coordinator,
            snapshot: &snapshot,
            draft: &draft,
            baseline: &baseline,
            readbackUnavailable: &readbackUnavailable,
            artworkRevision: &artworkRevision,
            createReceiptIdentity: &createReceiptIdentity,
            createReceiptClubID: &createReceiptClubID,
            readbackIdentity: &readbackIdentity
        )
    }
    @MainActor static func performFinishReadBack(
        target: ClubOperationsTarget,
        identity: ClubReadIdentity,
        access: any ClubOperationsAccess,
        coordinator: ClubOperationsCoordinator,
        loading: inout Bool,
        snapshot: inout ClubOperationsSnapshot?,
        draft: inout ClubOperationsDraft,
        baseline: inout ClubOperationsDraft,
        state: inout ClubOperationsState,
        readbackUnavailable: inout Bool,
        artworkRevision: inout UUID,
        createReceiptIdentity: inout ClubReadIdentity?,
        createReceiptClubID: inout Int?,
        readbackIdentity: inout ClubReadIdentity?
    ) {
        guard access.identity == identity else { return }
        loading = false
        performAcceptReadback(
            target: target,
            identity: identity,
            access: access,
            coordinator: coordinator,
            snapshot: &snapshot,
            draft: &draft,
            baseline: &baseline,
            readbackUnavailable: &readbackUnavailable,
            artworkRevision: &artworkRevision,
            createReceiptIdentity: &createReceiptIdentity,
            createReceiptClubID: &createReceiptClubID,
            readbackIdentity: &readbackIdentity
        )
        state = coordinator.state(target: target)
    }
    @MainActor static func performAcceptReadback(
        target: ClubOperationsTarget,
        identity: ClubReadIdentity?,
        access: any ClubOperationsAccess,
        coordinator: ClubOperationsCoordinator,
        snapshot: inout ClubOperationsSnapshot?,
        draft: inout ClubOperationsDraft,
        baseline: inout ClubOperationsDraft,
        readbackUnavailable: inout Bool,
        artworkRevision: inout UUID,
        createReceiptIdentity: inout ClubReadIdentity?,
        createReceiptClubID: inout Int?,
        readbackIdentity: inout ClubReadIdentity?
    ) {
        switch coordinator.readback(target: target) {
        case .received(let value):
            artworkRevision = UUID(); snapshot = value; readbackUnavailable = false
            readbackIdentity = access.identity
            if case .acknowledged(let receipt) = coordinator.state(target: target) {
                if target == .create {
                    if createReceiptIdentity == nil { createReceiptIdentity = identity }
                    createReceiptClubID = receipt.clubID
                }
                draft = value.profile.map(ClubOperationsDraft.init(profile:)) ?? .init(); baseline = draft
            }
        case .unavailable:
            readbackUnavailable = true
            readbackIdentity = nil
        default: break
        }
    }
    @MainActor static func performEnterClubManagement(
        access: any ClubOperationsAccess,
        snapshot: ClubOperationsSnapshot?,
        readbackUnavailable: Bool,
        createReceiptIdentity: ClubReadIdentity?,
        createReceiptClubID: Int?,
        currentIdentity: ClubReadIdentity?,
        readbackIdentity: ClubReadIdentity?,
        requestedTab: String?,
        enteredManageDestination: inout ClubCreateToManageDestination?
    ) -> ClubCreateToManageDestination? {
        var nextFlow = makeCreateToManageFlow(
            access: access,
            snapshot: snapshot,
            readbackUnavailable: readbackUnavailable,
            createReceiptIdentity: createReceiptIdentity,
            createReceiptClubID: createReceiptClubID,
            currentIdentity: currentIdentity,
            readbackIdentity: readbackIdentity,
            requestedTab: requestedTab,
            enteredManageDestination: enteredManageDestination
        )
        guard let destination = nextFlow.enterClubManagement(requestedTab: requestedTab) else { return nil }
        enteredManageDestination = destination
        return destination
    }
    private func show(_ error: Error) {
        serverMessage = (error as? ClubReadFailure)?.message
        if let block = error as? ClubOperationsBlock { errorKey = "club.ops.error." + String(describing: block) }
        else if (error as? ClubReadFailure)?.isForbidden == true { errorKey = "club.ops.error.forbidden" }
        else { errorKey = "club.ops.readFailed" }
    }
}

private struct ClubOperationsProfileForm: View {
    @Binding var draft: ClubOperationsDraft
    let isCreate: Bool
    let isOwner: Bool
    let joinPolicySupported: Bool
    var choiceContext: ClubProfileChoiceContext? = nil
    var choiceIsCurrent: (ClubProfileChoiceContext) -> Bool = { _ in false }
    let choiceController: ClubProfileChoiceController
    var checkClubName: (String) async -> ClubNameCheck.Result = { _ in .unchecked }
    var submitCreate: () -> Void = {}
    var createNameTaken: String? = nil
    /// verify-r1 2.2: the stepped create flow publishes its 上一步 / 下一步 here; the page pins them in one bar.
    var createBar: ClubCreateStepBar? = nil
    /// Stepped create only: the cover / logo section, shown on step 3 between the step header and the name (MP order).
    var stepMedia: AnyView? = nil
    @Environment(\.locale) private var formLocale
    @QuestifyReduceMotion private var reduceMotion
    @State private var createStep = 0
    @State private var createChecking = false
    @State private var createCheckName: String?
    @State private var createCheckWantsAdvance = false
    @State private var nameCheckGeneration = 0
    @State private var createNameError: String?
    @State private var createTypeError: String?
    @State private var createCityError: String?
    @State private var createDirectionNote: String?
    @FocusState private var createNameFocused: Bool
    var body: some View {
        if isCreate { createSections } else { editSections }
    }
    /// Mini-program club/create steps, in order: 类型 → 活动方向 → 资料 → 城市.
    /// UI tests keep the flat form so the name field and review button are on screen immediately.
    @ViewBuilder private var createSections: some View {
        if ClubPlayerSurface.flatCreateForm { flatCreateSections } else { steppedCreateSections }
    }
    @ViewBuilder private var flatCreateSections: some View {
        // The page title (club.ops.create) is the navigation title; the type header names the first section.
        Section {
            Picker("club.ops.clubType", selection: $draft.clubType) {
                ForEach(ClubOperationsCatalog.types, id: \.self) { Text(LocalizedStringKey("club.ops.value." + $0)).tag($0) }
                if !draft.clubType.isEmpty, !ClubOperationsCatalog.types.contains(draft.clubType) { Text(verbatim: draft.clubType).tag(draft.clubType) }
            }.pickerStyle(.inline).labelsHidden().accessibilityIdentifier("club.ops.clubType")
        } header: { Text("club.ops.clubType") } footer: {
            if ClubOperationsPort.missingCreateStep(clubType: draft.clubType, name: "x", city: "x") == 1 { Text("club.ops.create.needType") }
        }
        Section {
            directionToggles
        } header: { Text("club.ops.directions") } footer: { Text("club.ops.directionsCount \(draft.activityPrefs.count)") }
        Section {
            field("name", text: $draft.name)
            field("description", text: $draft.description, axis: .vertical)
        } header: { Text("club.ops.profile") } footer: {
            VStack(alignment: .leading, spacing: 2) {
                if ClubOperationsPort.missingCreateStep(clubType: "x", name: draft.name, city: "x") == 3 { Text("club.ops.create.needName") }
                counterLabel("description", draft.description)
            }
        }
        Section {
            field("city", text: $draft.city)
            field("keywords", text: $draft.keywords)
            field("style", text: $draft.style)
        } header: { Text("club.ops.city") } footer: {
            if ClubOperationsPort.missingCreateStep(clubType: "x", name: "x", city: draft.city) == 4 { Text("club.ops.create.needCity") }
        }
    }
    @ViewBuilder private var steppedCreateSections: some View {
        if createStep == 0 {
            Section {
                // vf 12-11 (MP wizard-intro .intro__title): 58 rpx / 800 page title sitting low on the page, right above
                // the pinned 开始创建 (the intro's content is bottom-aligned in the mini-program).
                Text(verbatim: ClubPlayerCopy.createIntroTitle(formLocale))
                    .cyText(.pageTitle, weight: .heavy)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, ClubMP.rpx(28))
                    .containerRelativeFrame(.vertical, alignment: .bottomLeading) { length, _ in length * 0.6 }
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("club.player.create.intro")
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    // A Section's own onAppear does not fire inside a List; the row's does.
                    .onAppear { publishCreateBar() }
            }
            // mp-club r3 pass 12 (OWNER RULE, MP create wxml:34-37): the intro is the title and 开始创建 only; the
            // step checklist was a reference-app addition, so it is gone. 开始创建 stays on the pinned step bar.
        } else {
            // verify-r1 2.2 / N-08: the step header is the progress track and the step question (vf 12-11: the MP
            // segment track replaces the shared ring header; 已选 n / 3 moved under the step 2 pills, MP wxml:75).
            Section {
                VStack(alignment: .leading, spacing: 0) {
                    // vf 12-11 (MP create wxml:45-49 + wxss .cc-progress / .cc-seg): four 8 rpx pill segments 12 rpx
                    // apart, done and current white, the rest the secondary-action fill; 32 rpx over, 40 rpx under.
                    HStack(spacing: ClubMP.rpx(12)) {
                        ForEach(1...4, id: \.self) { index in
                            Capsule()
                                .fill(index <= createStep ? CYDS.Tone.text : Self.segmentIdle)
                                .frame(height: ClubMP.rpx(8))
                        }
                    }
                    .padding(.top, ClubMP.rpx(32))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: ClubPlayerCopy.progressLabel(createStep, locale: formLocale)))
                    .accessibilityIdentifier("club.player.create.progress")
                    // MP .cc-q.cy-h1: the step question at 58 rpx / 800, line height 1.25.
                    Text(verbatim: ClubPlayerCopy.createTitle(step: createStep, locale: formLocale))
                        .cyText(.pageTitle, weight: .heavy)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, ClubMP.rpx(40))
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("club.player.create.stepTitle")
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                .onAppear { publishCreateBar() }
            }
        }
        if createStep == 1 { createTypeSection }
        if createStep == 2 { createDirectionSection }
        if createStep == 3 {
            if let stepMedia { stepMedia }
            createProfileSection
        }
        if createStep == 4 { createCitySection }
        Section {
            // verify-r1 2.2 / N-08: 下一步 is pinned at the bottom of the page (the page's `ClubCreateStepBar`), so it
            // no longer jumps from 93% to 67% of the screen between steps. Without a bar host it stays inline.
            if createBar == nil {
                if createStep == 4 { createAdvanceButton.accessibilityIdentifier("club.ops.reviewProfile") }
                else { createAdvanceButton.accessibilityIdentifier("club.player.create.next") }
                if createStep > 1 {
                    Button { setCreateStep(createStep - 1) } label: {
                        Text(verbatim: ChannelCopy.text("上一步", "Back", locale: formLocale))
                    }
                    .accessibilityIdentifier("club.player.create.back")
                }
            }
        }
            .onAppear { publishCreateBar() }
            .onDisappear { createBar?.step = nil }
            .onChange(of: createStep) { _, _ in publishCreateBar() }
            .onChange(of: createChecking) { _, _ in publishCreateBar() }
            .onChange(of: createNameFocused) { _, focused in
                guard !focused, createStep == 3 else { return }
                Task { await runNameCheck(advance: false) }
            }
            .onChange(of: draft.name) { _, _ in
                createNameError = nil
                nameCheckGeneration += 1
                createChecking = false
                createCheckName = nil
                createCheckWantsAdvance = false
            }
            .onChange(of: draft.city) { _, _ in createCityError = nil }
            .onChange(of: draft.clubType) { _, _ in createTypeError = nil }
            // CLB-r8-create-01 (r9, MP create wxml:133-135): a taken name shows the inline 创建没有完成 block with
            // 去改名称; the wizard only goes back to the name step when the user taps it (no auto-jump).
            .onChange(of: createNameTaken) { _, message in
                guard let message else { return }
                createNameError = message
            }
            .onAppear {
                if let createNameTaken { createNameError = createNameTaken }
            }
    }
    @ViewBuilder private var createTypeSection: some View {
        // vf 12-11 (MP create wxml:52-62 + wxss .cc-opt): one glass card per type (40 rpx × 32 rpx padding, radius 24 rpx,
        // 24 rpx apart, 1 rpx subtle border); the chosen card turns white with black text and an inverted radio dot.
        Section {
            ForEach(Array(ClubOperationsCatalog.types.enumerated()), id: \.element) { index, value in
                // CLB-r7-C-04 MP-first: create/index.js:40 + wxml:68 show the type name only.
                typeOption(title: Text(LocalizedStringKey("club.ops.value." + value)),
                           isSelected: draft.clubType == value) {
                    draft.clubType = draft.clubType == value ? "" : value
                    createTypeError = nil
                }
                .accessibilityIdentifier(index == 0 ? "club.ops.clubType" : "club.player.create.type.\(index)")
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: ClubMP.rpx(24), trailing: 0))
            }
            if !draft.clubType.isEmpty, !ClubOperationsCatalog.types.contains(draft.clubType) {
                Text(verbatim: draft.clubType)
            }
        } footer: {
            // CLB-r10-nat-create-01: the field error is the Section footer (MP create wxml:70 field-error).
            if let createTypeError {
                fieldError(createTypeError)
                    .accessibilityIdentifier("club.player.create.typeError")
            }
        }
        .sensoryFeedback(.selection, trigger: draft.clubType)
    }
    @ViewBuilder private var createDirectionSection: some View {
        // vf 12-11 (MP create wxml:65-74 + wxss .cc-chips / .cc-chip): wrapping glass pills (88 rpx tall, 32 rpx side
        // padding, 24 rpx apart) with the tag icon; a chosen pill turns white with black text. At most 3; a fourth tap
        // only shows the limit note. 已选 n / 3 sits 32 rpx under the pills (MP .cc-count).
        Section {
            VStack(alignment: .leading, spacing: 0) {
                TemplateChipFlow(spacing: ClubMP.rpx(24)) {
                    ForEach(Array(ClubOperationsCatalog.directions.enumerated()), id: \.element) { index, value in
                        let selected = draft.activityPrefs.contains(value)
                        directionChip(value: value, isSelected: selected) {
                            if selected {
                                draft.activityPrefs.removeAll { $0 == value }
                                createDirectionNote = nil
                            } else if draft.activityPrefs.count >= 3 {
                                createDirectionNote = ClubPlayerCopy.directionLimit(formLocale)
                            } else {
                                draft.activityPrefs.append(value)
                                createDirectionNote = nil
                            }
                        }
                        .accessibilityIdentifier("club.player.create.direction.\(index)")
                    }
                }
                Text(verbatim: ClubPlayerCopy.directionCount(draft.activityPrefs.count, locale: formLocale))
                    .cyText(.label)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text3)
                    .contentTransition(.numericText())
                    .padding(.top, ClubMP.rpx(32))
                    .accessibilityIdentifier("club.player.create.directionCount")
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
        } footer: {
            // CLB-r10-nat-create-01: the 最多选 3 个 note is the Section footer.
            if let createDirectionNote {
                fieldError(createDirectionNote)
                    .accessibilityIdentifier("club.player.create.directionLimit")
            }
        }
        .sensoryFeedback(.selection, trigger: draft.activityPrefs)
    }
    /// MP `.cc-seg` idle fill (`--cy-color-action-secondary-bg`, white 8 %).
    private static let segmentIdle = CYDS.Tone.text.opacity(0.08)
    /// MP `--cy-bg-glass` (`rgba(28,28,30,.82)`) behind an unchosen type card / direction pill.
    private static let optionGlass = CYDS.Tone.card.opacity(0.82)
    /// MP `.cc-opt` / `.cc-radio`: the type name (28 rpx / 600) and a 40 rpx radio; chosen = white card, black text,
    /// black ring with a 16 rpx dot.
    private func typeOption(title: Text, isSelected: Bool, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: ClubMP.rpx(24), style: .continuous)
        return Button(action: action) {
            HStack(spacing: ClubMP.rpx(16)) {
                title
                    .cyText(.body, weight: .semibold)
                    .foregroundStyle(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack {
                    Circle().fill(isSelected ? Color.clear : Self.segmentIdle)
                    Circle().strokeBorder(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.hairline, lineWidth: ClubMP.rpx(2))
                    if isSelected {
                        Circle().fill(CYDS.Tone.onAccent).frame(width: ClubMP.rpx(16), height: ClubMP.rpx(16))
                    }
                }
                .frame(width: ClubMP.rpx(40), height: ClubMP.rpx(40))
                .accessibilityHidden(true)
            }
            .padding(.vertical, ClubMP.rpx(40))
            .padding(.horizontal, ClubMP.rpx(32))
            .background(isSelected ? CYDS.Tone.accent : Self.optionGlass, in: shape)
            .overlay { shape.strokeBorder(isSelected ? CYDS.Tone.accent : CYDS.Tone.hairline, lineWidth: ClubMP.rpx(1)) }
            .contentShape(shape)
        }
        .buttonStyle(.cyPressable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    /// MP `.cc-chip`: 32 rpx tag icon + name (28 rpx), text-body on glass; chosen = white pill, black text.
    private func directionChip(value: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: ClubMP.rpx(8)) {
                if let icon = ClubDirectionIcon.image(for: value) {
                    icon.resizable().renderingMode(.template).scaledToFit()
                        .frame(width: ClubMP.rpx(32), height: ClubMP.rpx(32))
                        .accessibilityHidden(true)
                }
                Text(LocalizedStringKey("club.ops.value." + value))
                    .cyText(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.text2)
            .padding(.horizontal, ClubMP.rpx(32))
            .padding(.vertical, ClubMP.rpx(20))
            .frame(minHeight: ClubMP.rpx(88))
            .background(isSelected ? CYDS.Tone.accent : Self.optionGlass, in: Capsule())
            .overlay { Capsule().strokeBorder(isSelected ? CYDS.Tone.accent : CYDS.Tone.hairline, lineWidth: ClubMP.rpx(1)) }
            .contentShape(Capsule())
        }
        .buttonStyle(.cyPressable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    /// Inline validation under a field (MP `.cc-field-err`: label size, danger red, 12 rpx under the input).
    private func fieldError(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.circle.fill")
            .cyText(.label)
            .foregroundStyle(CYColor.dangerText)
            .accessibilityElement(children: .combine)
    }
    /// vf 12-11 (MP create wxml:96-107 + wxss .cc-field): 俱乐部名称* and 一句话介绍（选填）as top-labelled raised inputs;
    /// the name check error sits right under the name (MP .cc-field-err).
    @ViewBuilder private var createProfileSection: some View {
        Section {
            createField("name", required: true, text: $draft.name, focus: $createNameFocused) {
                if let createNameError {
                    fieldError(createNameError)
                        .accessibilityIdentifier("club.player.create.nameError")
                }
            }
            createField("description", label: "club.ops.createDescription", text: $draft.description, axis: .vertical) {
                HStack {
                    Spacer(minLength: 0)
                    counterLabel("description", draft.description)
                        .cyText(.caption)
                        .monospacedDigit()
                }
            }
        }
    }
    /// vf 12-11 (MP create wxml:110-125): 城市*, 核心关键词（选填）and 风格/调性（选填）, 40 rpx apart.
    @ViewBuilder private var createCitySection: some View {
        Section {
            // HANDOFF-R1 MC-10: 城市 is a row that opens the city picker sheet, not a typed field. vf 12-11: drawn as an
            // MP input (96 rpx, radius 24 rpx, empty / filled fills).
            VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
                ClubCreateCityRow(city: $draft.city, currentCity: nil, hasError: createCityError != nil)
                    .cyText(.body)
                    .padding(.horizontal, ClubMP.rpx(28))
                    .frame(maxWidth: .infinity, minHeight: ClubMP.rpx(96))
                    .background(draft.city.isEmpty ? CYDS.Tone.card : CYDS.Tone.fieldFocused,
                                in: RoundedRectangle(cornerRadius: ClubMP.rpx(24), style: .continuous))
                    .accessibilityIdentifier("club.player.create.city")
                if let createCityError {
                    fieldError(createCityError)
                        .accessibilityIdentifier("club.player.create.cityError")
                }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: ClubMP.rpx(40), trailing: 0))
            createField("keywords", text: $draft.keywords) { EmptyView() }
            createField("style", text: $draft.style) { EmptyView() }
        }
    }
    /// MP `.cc-field`: label (24 rpx, text-secondary, red `*` when required) 12 rpx over a 96 rpx input (180 rpx for the
    /// text area), radius 24 rpx, 28 rpx side padding, `--cy-color-input-bg-empty` until typed, then `-filled`.
    private func createField<Below: View>(_ key: String, label: String? = nil, required: Bool = false, text: Binding<String>,
                                          axis: Axis = .horizontal, focus: FocusState<Bool>.Binding? = nil,
                                          @ViewBuilder below: () -> Below) -> some View {
        let labelKey = LocalizedStringKey(label ?? ("club.ops." + key))
        let multiline = axis == .vertical
        let input = TextField(labelKey, text: text, prompt: Text(LocalizedStringKey("club.ops.placeholder." + key)), axis: axis)
            .cyText(.body)
            .foregroundStyle(CYDS.Tone.text)
            .accessibilityLabel(Text(labelKey))
            .accessibilityHint(required ? Text("club.host.requiredHint") : Text(verbatim: ""))
            .accessibilityIdentifier("club.ops.field." + key)
        let requiredMark: Text = required ? Text(verbatim: "*").foregroundStyle(CYDS.Tone.danger) : Text(verbatim: "")
        return VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
            (Text(labelKey) + requiredMark)
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text3)
                .accessibilityHidden(true)
            Group {
                if let focus { input.focused(focus) } else { input }
            }
            .padding(.horizontal, ClubMP.rpx(28))
            .padding(.vertical, multiline ? ClubMP.rpx(24) : 0)
            .frame(maxWidth: .infinity, minHeight: ClubMP.rpx(multiline ? 180 : 96), alignment: multiline ? .topLeading : .leading)
            .background(text.wrappedValue.isEmpty ? CYDS.Tone.card : CYDS.Tone.fieldFocused,
                        in: RoundedRectangle(cornerRadius: ClubMP.rpx(24), style: .continuous))
            below()
        }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: ClubMP.rpx(40), trailing: 0))
    }
    private var createAdvanceButton: some View {
        Button(action: advanceCreate) {
            Group {
                if createChecking && createStep == 3 { Text(verbatim: ClubPlayerCopy.checkingName(formLocale)) }
                else if createStep == 0 { Text(verbatim: ClubPlayerCopy.createStart(formLocale)) }
                else if createStep == 4 { Text("club.ops.create") }
                else { Text(verbatim: ClubPlayerCopy.next(formLocale)) }
            }
        }
        .disabled(createChecking && createStep != 3)
    }
    private func publishCreateBar() {
        guard let createBar else { return }
        createBar.step = createStep
        createBar.checking = createChecking && createStep == 3
        createBar.primaryTitle = createChecking && createStep == 3 ? ClubPlayerCopy.checkingName(formLocale)
            : createStep == 0 ? ClubPlayerCopy.createStart(formLocale)
            : createStep == 4 ? appLocalized("club.ops.create", locale: formLocale)
            : ClubPlayerCopy.next(formLocale)
        createBar.backTitle = ChannelCopy.text("上一步", "Back", locale: formLocale)
        createBar.advance = { advanceCreate() }
        // MP create index.js:239-249: step 1 returns to the intro; later steps return one step.
        createBar.back = { setCreateStep(createStep <= 1 ? 0 : createStep - 1) }
        // CLB-r8-create-01 (r9, MP create js:481-483): 去改名称 → refreshStep(3).
        createBar.editName = { setCreateStep(3) }
    }
    private func setCreateStep(_ next: Int) {
        if reduceMotion { createStep = next } else { withAnimation(CYMotion.smooth) { createStep = next } }
    }
    private func advanceCreate() {
        switch createStep {
        case 0: setCreateStep(1)
        case 1:
            guard ClubCreateSteps.canAdvance(step: 1, clubType: draft.clubType, name: draft.name, nameBlocked: false, city: draft.city) else {
                createTypeError = ClubPlayerCopy.needType(formLocale)
                return
            }
            createTypeError = nil
            setCreateStep(2)
        case 2: setCreateStep(3)
        case 3:
            let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty {
                createNameError = ClubPlayerCopy.needName(formLocale)
                return
            }
            if createNameError != nil, !createChecking { return }
            Task { await runNameCheck(advance: true) }
        case 4:
            guard ClubCreateSteps.canAdvance(step: 4, clubType: draft.clubType, name: draft.name, nameBlocked: false, city: draft.city) else {
                createCityError = ClubPlayerCopy.needCity(formLocale)
                return
            }
            createCityError = nil
            submitCreate()
        default: break
        }
    }
    private func runNameCheck(advance: Bool) async {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard ClubNameCheck.shouldQuery(name) else {
            if advance { createNameError = ClubPlayerCopy.needName(formLocale) }
            return
        }
        if createChecking, createCheckName == name {
            if advance { createCheckWantsAdvance = true }
            return
        }
        let generation = nameCheckGeneration
        createChecking = true
        createCheckName = name
        createCheckWantsAdvance = advance
        let result = await checkClubName(name)
        guard generation == nameCheckGeneration, draft.name.trimmingCharacters(in: .whitespacesAndNewlines) == name else { return }
        let shouldAdvance = createCheckWantsAdvance
        createChecking = false
        createCheckName = nil
        createCheckWantsAdvance = false
        switch result {
        case .taken(let reason):
            createNameError = reason
        case .available, .unchecked:
            createNameError = nil
            if shouldAdvance, createStep == 3 { setCreateStep(4) }
        }
    }
    /// Mini-program cy-scene-club-edit order: 基础信息 → 俱乐部介绍 → 定位 → 会员经营配置.
    /// vf 12-11 (MP scene-club-edit + club-apply-form.wxss): sec-label headers (24 rpx, text-secondary) over bg-elevated cards
    /// (radius 32 rpx, 32 rpx side padding) of 104 rpx rows: label 32 rpx / 500 at the leading edge, the value 28 rpx in
    /// text-body at the trailing edge, red `*` on required labels (no footer note).
    @ViewBuilder private var editSections: some View {
        Section {
            // Round 4 copy (MP scene-club-edit wxml:50-72): the edit page has its own labels and placeholders
            // (名称* / 城市* / 关键词 / 风格, 俱乐部名称 / 所在城市 / 如：城市探索、解谜（选填）…), not the create wizard's.
            field("name", text: $draft.name, editCopy: true).modifier(ClubEditCardRow())
            field("city", text: $draft.city, editCopy: true).modifier(ClubEditCardRow())
            field("keywords", text: $draft.keywords, editCopy: true).modifier(ClubEditCardRow())
            field("style", text: $draft.style, editCopy: true).modifier(ClubEditCardRow())
        } header: { ClubEditSectionLabel(key: "club.ops.basics") }
        Section {
            field("description", text: $draft.description, axis: .vertical, editCopy: true).modifier(ClubEditCardRow())
            // MP wxml:79 .ta-count: 「n / 200」 inside the card, under the text area.
            HStack {
                Spacer(minLength: 0)
                counterLabel("description", draft.description).cyText(.label).monospacedDigit()
            }
            .modifier(ClubEditCardRow())
            .listRowSeparator(.hidden)
        } header: { ClubEditSectionLabel(key: "club.ops.introduction") }
        Section {
            ClubProfileChoiceControl(kind: .type, draft: $draft, context: choiceContext, isCurrent: choiceIsCurrent, controller: choiceController)
                .modifier(ClubEditCardRow())
            ClubProfileChoiceControl(kind: .directions, draft: $draft, context: choiceContext, isCurrent: choiceIsCurrent, controller: choiceController)
                .modifier(ClubEditCardRow())
        } header: { ClubEditSectionLabel(key: "club.ops.positioning") }
        if !isOwner {
            // Locked card instead of disabled toggles, echoing the current owner-only values.
            Section {
                // mp-club r3 pass 18 (MP scene-club-edit wxml:121-128): the locked card alone explains the admin
                // limit (title → 仅主理人可设置 → 当前：…); the old top-of-form admin note is not on the MP page.
                // vf 12-11 (MP .op-locked): title 28 rpx / 600 text-body, sub 22 rpx tertiary, 当前 22 rpx text-body,
                // 12 rpx apart, 24 × 28 rpx padding.
                VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
                    VStack(alignment: .leading, spacing: ClubMP.rpx(12)) {
                        Text("club.ops.locked.title").cyText(.body, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
                        Text("club.ops.locked.sub").cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                    }
                    .accessibilityElement(children: .combine)
                    lockedCurrent.cyText(.caption).foregroundStyle(CYDS.Tone.text2).accessibilityIdentifier("club.ops.locked.current")
                }
                .padding(.vertical, ClubMP.rpx(24))
                .padding(.horizontal, ClubMP.rpx(28))
                .listRowBackground(CYDS.Tone.card)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            } header: { ClubEditSectionLabel(key: "club.ops.signupSettings") }
        } else {
            Section {
                // HANDOFF-R1 MC-13: one neutral switch tint (owner Q-B). vf 12-11 (MP wxml:131-145): the switch rows carry
                // only their label (成员优先报名 / 入会需要审批), as the mini-program does.
                Toggle(isOn: $draft.prioritySignupEnabled) {
                    Text("club.ops.prioritySignup").cyText(.cardTitle, weight: .medium).foregroundStyle(CYDS.Tone.text)
                }
                .accessibilityIdentifier("club.ops.prioritySignup")
                .modifier(ClubEditCardRow())
                if joinPolicySupported {
                    Toggle(isOn: Binding(get: { draft.joinPolicy == 1 }, set: { draft.joinPolicy = $0 ? 1 : 0 })) {
                        Text("club.ops.joinReview").cyText(.cardTitle, weight: .medium).foregroundStyle(CYDS.Tone.text)
                    }
                    .accessibilityIdentifier("club.ops.joinPolicy")
                    .modifier(ClubEditCardRow())
                }
                LabeledContent {
                    // CLB-edit-08 (MP edit wxml:138): the quota reads with its unit 「个」. MP .operation-input: a 180 rpx
                    // right-aligned input, 10 rpx before the unit in text-body.
                    HStack(spacing: ClubMP.rpx(10)) {
                        field("quota", text: $draft.memberReservedQuota).keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing).frame(maxWidth: ClubMP.rpx(180))
                        Text("club.ops.quotaUnit").cyText(.body).foregroundStyle(CYDS.Tone.text2)
                    }
                } label: {
                    Text("club.ops.quota").cyText(.cardTitle, weight: .medium).foregroundStyle(CYDS.Tone.text)
                        .accessibilityIdentifier("clubQuota.visibleLabel")
                }
                .modifier(ClubEditCardRow())
            } header: { ClubEditSectionLabel(key: "club.ops.signupSettings") }
        }
    }
    @ViewBuilder private var directionToggles: some View {
        ForEach(ClubOperationsCatalog.directions, id: \.self) { value in
            Toggle(isOn: Binding(get: { draft.activityPrefs.contains(value) }, set: { enabled in
                if enabled { if draft.activityPrefs.count < 3 { draft.activityPrefs.append(value) } }
                else { draft.activityPrefs.removeAll { $0 == value } }
            })) { ClubDirectionLabel(value: value) }
            .disabled(!draft.activityPrefs.contains(value) && draft.activityPrefs.count >= 3)
        }
        if draft.activityPrefs.contains(where: { !ClubOperationsCatalog.directions.contains($0) }) {
            Text(verbatim: draft.activityPrefs.filter { !ClubOperationsCatalog.directions.contains($0) }.joined(separator: ", "))
        }
    }
    private var lockedCurrent: Text {
        let quota = Int(draft.memberReservedQuota)
        var text = Text("club.ops.locked.current") + Text(verbatim: " ")
            + Text(draft.prioritySignupEnabled ? "club.ops.locked.priority.on" : "club.ops.locked.priority.off")
        if joinPolicySupported {
            text = text + Text(verbatim: " · ") + Text(draft.joinPolicy == 1 ? "club.ops.locked.join.on" : "club.ops.locked.join.off")
        }
        let quotaText: Text = quota.map { Text("club.ops.locked.quota \($0)") } ?? Text(verbatim: ClubEditPage.unknownMark)
        return text + Text(verbatim: " · ") + quotaText
    }
    @ViewBuilder private func counterLabel(_ key: String, _ value: String) -> some View {
        if let counter = ClubOperationsPort.counter(value, field: key) {
            Text("club.ops.counter \(counter.used) \(counter.limit)")
                .foregroundStyle(counter.used > counter.limit ? CYColor.dangerText : Color.secondary)
                .accessibilityIdentifier("club.ops.counter." + key)
        }
    }
    /// CLB-create-05 / CLB-edit-04 (parity r2): a persistent label on the field, and the mini-program placeholder as
    /// the prompt, so the label does not vanish once typed.
    private static let placeholderKeys: Set<String> = ["name", "description", "city", "keywords", "style"]
    private func field(_ key: String, label: String? = nil, text: Binding<String>, axis: Axis = .horizontal,
                       focus: FocusState<Bool>.Binding? = nil, editCopy: Bool = false) -> some View {
        let labelKey = LocalizedStringKey(label ?? ((editCopy ? "club.ops.edit.label." : "club.ops.") + key))
        let promptKey = (editCopy ? "club.ops.edit.placeholder." : "club.ops.placeholder.") + key
        let input = TextField(labelKey, text: text,
                              prompt: Self.placeholderKeys.contains(key) ? Text(LocalizedStringKey(promptKey)) : nil,
                              axis: axis)
            // vf 12-11 (MP .fi): the value is 28 rpx in text-body, one step below the label.
            .cyText(.body)
            .foregroundStyle(editCopy ? CYDS.Tone.text2 : CYDS.Tone.text)
            .accessibilityLabel(Text(labelKey))
            .accessibilityHint(editCopy && (key == "name" || key == "city") ? Text("club.host.requiredHint") : Text(verbatim: ""))
            .accessibilityIdentifier("club.ops.field." + key)
        let editRequiredMark: Text = key == "name" || key == "city" ? Text(verbatim: "*").foregroundStyle(CYDS.Tone.danger) : Text(verbatim: "")
        // CLB-r10-nat-create-05: one-line fields are system-labelled rows (label leading, field trailing). vf 12-11: the
        // edit rows carry the MP red `*` again (VoiceOver hears 必填 as the hint); the flat create form keeps its footer note.
        return Group {
            if axis == .horizontal {
                LabeledContent {
                    if let focus { input.focused(focus) } else { input }
                } label: {
                    // vf 12-11 (MP .fl + .req): 32 rpx / 500 label, red `*` on 名称 / 城市.
                    if editCopy {
                        (Text(labelKey) + editRequiredMark)
                            .cyText(.cardTitle, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text)
                            .accessibilityHidden(true)
                    } else {
                        Text(labelKey).accessibilityHidden(true)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    // The edit page's 俱乐部介绍 is the section header (MP sec-label), so its field carries no second label.
                    // vf 12-11: its text area is ~150 pt tall like the MP textarea (wx default height).
                    if !(editCopy && key == "description") {
                        Text(labelKey)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    if let focus { input.focused(focus) } else { input }
                }
                .frame(minHeight: editCopy && key == "description" ? ClubMP.rpx(300) : nil, alignment: .topLeading)
            }
        }
    }
}

/// vf 12-11 (MP club-apply-form .card / .frow): a row of an edit card — bg-elevated ground, 32 rpx side padding, 1 rpx
/// subtle separators.
private struct ClubEditCardRow: ViewModifier {
    func body(content: Content) -> some View {
        content
            .listRowBackground(CYDS.Tone.card)
            .listRowInsets(EdgeInsets(top: ClubMP.rpx(4), leading: ClubMP.rpx(32), bottom: ClubMP.rpx(4), trailing: ClubMP.rpx(32)))
            .listRowSeparatorTint(CYDS.Tone.hairline)
    }
}

/// vf 12-11 (MP club-apply-form .sec-label): 24 rpx text-secondary label, 8 rpx in from the card edge, 14 rpx above it;
/// the 危险操作 label is danger red (MP .danger-label).
private struct ClubEditSectionLabel: View {
    let key: LocalizedStringKey
    var danger = false
    var body: some View {
        Text(key)
            .cyText(.label)
            .foregroundStyle(danger ? CYDS.Tone.danger : CYDS.Tone.text3)
            .textCase(nil)
            .padding(.leading, ClubMP.rpx(8))
            .padding(.bottom, ClubMP.rpx(14))
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
    }
}

/// Mini-program club/create no-permission and limit states (cy-state-shell, wxml:21-28): the title, the rule as its
/// description, then the one primary (前往申请 / 管理我的俱乐部) over the secondary 返回上一页.
private struct ClubCreateBlockedState: View {
    let value: ClubOperationsSnapshot
    let identity: ClubReadIdentity?
    let access: any ClubOperationsAccess
    let hostApplication: ClubGovernanceContext?
    let goBack: () -> Void
    var body: some View {
        ContentUnavailableView {
            Label(LocalizedStringKey(value.accountRole != "club" ? "club.ops.leaderRequired.title" : "club.ops.clubLimit.title"),
                  systemImage: value.accountRole != "club" ? "person.badge.plus" : "person.3")
        } description: {
            // MP create wxml:27: the limit state says 每位主理人最多创建 2 个俱乐部, not the live count.
            if value.accountRole != "club" { Text("club.ops.leaderRequired.apply") } else { Text("club.ops.clubLimit.rule") }
        } actions: { CYStateActions {
            Group {
                if value.accountRole == "club" {
                    // CLB-create-03 (MP create wxml:25-28, js:205 goManageClub): 管理我的俱乐部 opens the owner's club on
                    // its 管理 tab (one club → that id; otherwise the MP `owner=1` route resolves my club).
                    NavigationLink {
                        MPReviewedPageScreen(page: "pages/club/detail/index",
                                             query: value.ownedClubIDs.count == 1 ? ["id": String(value.ownedClubIDs[0]), "tab": "manage"]
                                                                                  : ["owner": "1", "tab": "manage"])
                    } label: {
                        Text("club.ops.clubLimit.manage")
                    }
                    .accessibilityIdentifier("club.ops.clubLimit.manage")
                }
                if value.accountRole != "club", let hostApplication {
                    if ClubCreatePageModel.interpret(signedIn: identity != nil, configured: access.isConfigured, loading: false, gate: ClubCreationGate(access: access), snapshot: value, readback: .received(value), onPlayerFirstEntry: false).showsHostApplication { ClubCreateHostApplicationLink(identity: identity, governance: hostApplication) }
                }
            }
            .buttonStyle(.cy(.primary))
            // mp-club r3 (MP create wxml:23, 27): both states end with the quiet secondary 返回上一页.
            Button("team.page.goBack", action: goBack)
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("clubCreate.back")
        } }.listRowBackground(Color.clear)
    }
}

@MainActor final class ClubCreateWorkspaceDriver {
    let target: ClubOperationsTarget
    let access: any ClubOperationsAccess
    let coordinator: ClubOperationsCoordinator
    var identity: ClubReadIdentity?
    var requestedTab: String?
    private(set) var snapshot: ClubOperationsSnapshot?
    private(set) var draft = ClubOperationsDraft()
    private(set) var baseline = ClubOperationsDraft()
    private(set) var state: ClubOperationsState = .idle
    private(set) var loading = false
    private(set) var readbackUnavailable = false
    private(set) var artworkRevision = UUID()
    private(set) var createReceiptIdentity: ClubReadIdentity?
    private(set) var createReceiptClubID: Int?
    private(set) var readbackIdentity: ClubReadIdentity?
    private(set) var enteredManageDestination: ClubCreateToManageDestination?
    let ownerID = UUID()

    init(
        target: ClubOperationsTarget = .create,
        identity: ClubReadIdentity?,
        access: any ClubOperationsAccess,
        coordinator: ClubOperationsCoordinator,
        requestedTab: String? = ClubWorkspaceTab.manage.rawValue
    ) {
        self.target = target
        self.identity = identity
        self.access = access
        self.coordinator = coordinator
        self.requestedTab = requestedTab
    }

    var createToManageFlow: ClubCreateToManageFlowState {
        ClubOperationsWorkspaceView.makeCreateToManageFlow(
            access: access,
            snapshot: snapshot,
            readbackUnavailable: readbackUnavailable,
            createReceiptIdentity: createReceiptIdentity,
            createReceiptClubID: createReceiptClubID,
            currentIdentity: identity,
            readbackIdentity: readbackIdentity,
            requestedTab: requestedTab,
            enteredManageDestination: enteredManageDestination
        )
    }

    func load() async throws {
        guard let identity, access.isConfigured else { return }
        let result = try await access.snapshot(target: target)
        guard access.identity == identity, result.target == target else { throw ClubOperationsBlock.changed }
        snapshot = result
        state = coordinator.state(target: target)
    }

    func prepare(_ command: ClubOperationsCommand) async throws -> ClubOperationsReview {
        guard let identity else { throw APIError.unauthorized }
        let pending = try await coordinator.prepare(command, target: target, expectedIdentity: identity, ownerID: ownerID)
        state = coordinator.state(target: target)
        return pending
    }

    func confirm(_ pending: ClubOperationsReview) async {
        ClubOperationsWorkspaceView.performBeginConfirm(
            pending,
            target: target,
            snapshot: &snapshot,
            readbackUnavailable: &readbackUnavailable,
            createReceiptIdentity: &createReceiptIdentity,
            createReceiptClubID: &createReceiptClubID,
            readbackIdentity: &readbackIdentity,
            enteredManageDestination: &enteredManageDestination
        )
        await coordinator.confirm(pending)
        guard !Task.isCancelled else { return }
        ClubOperationsWorkspaceView.performFinishConfirm(
            pending,
            target: target,
            identity: identity,
            access: access,
            coordinator: coordinator,
            snapshot: &snapshot,
            draft: &draft,
            baseline: &baseline,
            state: &state,
            readbackUnavailable: &readbackUnavailable,
            artworkRevision: &artworkRevision,
            createReceiptIdentity: &createReceiptIdentity,
            createReceiptClubID: &createReceiptClubID,
            readbackIdentity: &readbackIdentity
        )
    }

    func readBack() async {
        guard let identity else { return }
        loading = true
        await coordinator.readBack(target: target, ownerID: ownerID)
        guard !Task.isCancelled else { return }
        ClubOperationsWorkspaceView.performFinishReadBack(
            target: target,
            identity: identity,
            access: access,
            coordinator: coordinator,
            loading: &loading,
            snapshot: &snapshot,
            draft: &draft,
            baseline: &baseline,
            state: &state,
            readbackUnavailable: &readbackUnavailable,
            artworkRevision: &artworkRevision,
            createReceiptIdentity: &createReceiptIdentity,
            createReceiptClubID: &createReceiptClubID,
            readbackIdentity: &readbackIdentity
        )
    }

    func acceptReadback() {
        ClubOperationsWorkspaceView.performAcceptReadback(
            target: target,
            identity: identity,
            access: access,
            coordinator: coordinator,
            snapshot: &snapshot,
            draft: &draft,
            baseline: &baseline,
            readbackUnavailable: &readbackUnavailable,
            artworkRevision: &artworkRevision,
            createReceiptIdentity: &createReceiptIdentity,
            createReceiptClubID: &createReceiptClubID,
            readbackIdentity: &readbackIdentity
        )
    }

    @discardableResult
    func enterClubManagement(requestedTab overrideTab: String? = nil) -> ClubCreateToManageDestination? {
        ClubOperationsWorkspaceView.performEnterClubManagement(
            access: access,
            snapshot: snapshot,
            readbackUnavailable: readbackUnavailable,
            createReceiptIdentity: createReceiptIdentity,
            createReceiptClubID: createReceiptClubID,
            currentIdentity: identity,
            readbackIdentity: readbackIdentity,
            requestedTab: overrideTab ?? requestedTab,
            enteredManageDestination: &enteredManageDestination
        )
    }
}

/// verify-r1 2.2 / N-08 (Figma 204:24591): the create wizard's 上一步 / 下一步, pinned in one bar at the bottom of the page.
/// The step state stays in the profile form; it publishes the titles and actions here.
@MainActor final class ClubCreateStepBar: ObservableObject {
    @Published var step: Int?
    @Published var checking = false
    @Published var primaryTitle = ""
    @Published var backTitle = ""
    var advance: () -> Void = {}
    var back: () -> Void = {}
    var editName: () -> Void = {}
}

struct ClubCreateStepBarView: View {
    @ObservedObject var bar: ClubCreateStepBar
    /// MP create wxml:141: the last step's button reads 创建中… while the create is in flight.
    var submitting = false
    var submitPhase: CYSubmitPhase = .idle
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ViewBuilder private var primary: some View {
        if bar.step == 4 {
            let phase: CYSubmitPhase = submitting ? .working : submitPhase
            CYSubmitButton(LocalizedStringKey(bar.primaryTitle), doneTitle: "club.ops.acknowledged", phase: phase, kind: .primary, fullWidth: true) {
                bar.advance()
            }
            .disabled(bar.checking)
        } else {
            Button { bar.advance() } label: {
                Text(verbatim: bar.primaryTitle).frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .disabled(bar.checking)
        }
    }

    var body: some View {
        // MP create wxml:139-143: the bottom bar is only the primary button. Back is the nav chevron.
        (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CYDS.Space.x3)) : AnyLayout(HStackLayout(spacing: CYDS.Space.x3))) {
            if bar.step == 4 {
                primary.accessibilityIdentifier("club.ops.reviewProfile")
            } else {
                primary.accessibilityIdentifier("club.player.create.next")
            }
        }
        // vf 12-11 (MP create wxss .cc-bottom): 20 rpx over / 24 rpx under the button, page gutter, on the card ground.
        .padding(.horizontal, ClubMP.rpx(32))
        .padding(.top, ClubMP.rpx(20))
        .padding(.bottom, ClubMP.rpx(24))
        .frame(maxWidth: .infinity)
        .background(CYDS.Tone.bg.ignoresSafeArea(edges: .bottom))
    }
}

/// vf 12-11 (MP create / edit `cy-nav-bar` without a title): the bar keeps only back and the step count; the edit
/// page's 编辑资料 is its in-page L1 title. iOS 17 keeps the inline title.
private struct ClubOpsHiddenNavigationTitle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.toolbar(removing: .title)
        } else {
            content
        }
    }
}

/// mp-club r3 (OWNER GOAL P0, dead control): leaving the app retires the edit visit on purpose (the typed draft is kept
/// on this device), and a retired visit never reads or writes again. Retry used to stay on screen and do nothing; this
/// row says why and closes the sheet, and reopening 编辑资料 restores the kept draft.
struct ClubOperationsVisitClosedRow: View {
    let close: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text("club.ops.visitClosed")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: close) {
                Text("club.ops.visitClosed.reopen").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("clubOps.visitClosed.close")
        }
        .accessibilityIdentifier("clubOps.visitClosed")
    }
}
