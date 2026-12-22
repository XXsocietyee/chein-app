import SwiftUI

/// The list owns the exact source row and reader scope. Public detail data is never
/// converted into an owner scope or an editable draft.
@MainActor final class ProjectOwnedContentNavigation: ObservableObject {
    struct Selection: Identifiable, Hashable {
        nonisolated let id = UUID()
        let project: CreatorContentProject
        let scope: UUID
        /// Captured once at open; closing only clears the selection and never rewrites
        /// the row, so a return lets the list re-read instead of mutating local state.
        let decision: MyProjectStateNavigationDecision
        let merchantScopeAccess: MyProjectMerchantScopeAccess
        nonisolated static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
        nonisolated func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }
    @Published private(set) var selection: Selection?
    func open(_ project: CreatorContentProject, scope: UUID, reader: any CreatorContentReading,
              merchantScopeAccess: MyProjectMerchantScopeAccess = .init(), canEditActivity: Bool = true) {
        guard reader.scope == scope, reader.isAuthenticated else { return }
        let decision = MyProjectStateNavigation.decision(project: project, readerScope: scope,
            canEditActivity: canEditActivity, merchantScopeAccess: merchantScopeAccess)
        selection = .init(project: project, scope: scope, decision: decision, merchantScopeAccess: merchantScopeAccess)
    }
    /// fix-1128b-social #27: the row menu's 编辑 sets a prepared selection.
    func show(_ value: Selection) { selection = value }
    func close(_ original: Selection) {
        guard selection?.id == original.id, selection?.scope == original.scope else { return }
        selection = nil
    }
    func retire(scope: UUID) { if let value = selection, value.scope == scope { close(value) } }
    func presentation(_ original: Selection?) -> Binding<Selection?> {
        Binding(get: { self.selection?.id == original?.id ? self.selection : nil }, set: { next in
            guard next == nil, let original else { return }; self.close(original)
        })
    }
}
@MainActor struct ProjectOwnedContentBrowser: View {
    let reader: any CreatorContentReading
    let revision: UInt64
    let makeEditor: (ProjectEditRemoteTarget) -> ProjectEditCoordinator?
    let detail: (CreatorContentDestination) -> AnyView
    /// MP myproject `onCardTap`: `_pendingChapterInvite` (join cards store it as `projectTypeText` 受邀)
    /// opens `merchantinfo?id=` (chapter browse). Nil keeps the ordinary detail destination.
    var pendingChapterInviteDetail: ((Int) -> AnyView)? = nil
    var editorContextID: String? = nil
    var publisherClient: PublisherLifecycleHTTP? = nil
    var publisherHost: ((PublishedResource) -> AnyView)? = nil
    /// `AppSession.activityEditingController(id:)`. Nil leaves the activity route unavailable.
    var makeActivityEditor: ((Int) -> ActivityEditingController?)? = nil
    var makeActivityCover: (() -> ActivityCoverService?)? = nil
    var publishingEpoch: UUID? = nil
    var activityGrants: ActivityEditingGrants = .init()
    /// Nil omits `scope` on `api/project/my`. `MERCHANT` is the store entry.
    var entryScope: String? = nil
    /// From access/me `merchant:project:manage`. False keeps the merchant entry browse-only.
    var canManageProjects: Bool = false
    var initialType: String = "topic"
    @StateObject private var navigation = ProjectOwnedContentNavigation()
    @Environment(\.myProjectMerchantScopeAccess) private var merchantScopeAccess
    @Environment(\.locale) private var locale
    @State private var listRefreshGeneration: UInt64 = 0
    @State private var listRefresh: MyProjectListRefreshRequest?
    @State private var cancellingTopic: PublishedResource?
    /// MP `editActivity`: a sold activity stays on this page. The line is the mini-program toast.
    @State private var soldEditToast: String?
    var body: some View {
        let presented = navigation.selection
        CreatorContentProjectsView(reader: reader, entryScope: entryScope, canManageProjects: canManageProjects, initialType: initialType, onOpenProject: { project, scope, _ in
            navigation.open(project, scope: scope, reader: reader,
                merchantScopeAccess: MyProjectMerchantScopeExclusiveAdapter.access(entryScope: entryScope, canManageProjects: canManageProjects))
        }, onOpen: { _ in }, listRefresh: listRefresh)
        .environment(\.myProjectTopicCancel, publisherHost == nil ? nil : { id in
            cancellingTopic = try? PublishedResource(kind: .topic, value: id)
        })
        .environment(\.myProjectActivityEdit, activityEditEntry)
        .navigationDestination(item: $cancellingTopic) { resource in
            if let publisherHost { publisherHost(resource) }
        }
        .navigationDestination(item: navigation.presentation(presented)) { value in
            if reader.scope == value.scope, reader.isAuthenticated {
                switch value.decision {
                case .ownerTopicEditor(let target):
                    ProjectRemoteEditorDestination(target: target, reader: reader, revision: revision,
                        makeEditor: makeEditor, editorContextID: editorContextID, publisherClient: publisherClient, publisherHost: publisherHost)
                        .accessibilityIdentifier("myProject.state.topicEditor")
                case .activityEditor(let request):
                    MyProjectActivityEditorDestination(request: request, authenticated: reader.isAuthenticated,
                        currentScope: reader.scope, publishingEpoch: publishingEpoch,
                        browseOnly: value.merchantScopeAccess.isBrowseOnly || liveAccess.isBrowseOnly, grants: activityGrants,
                        makeEditor: makeActivityEditor, makeCover: makeActivityCover,
                        onAcknowledged: acceptSave, onRevoke: { revoke(request) })
                case .detail(let destination):
                    // merchant-join-projects.js sets `_pendingChapterInvite` on the same card that
                    // onCardTap sends to merchantinfo?id= (chapter browse), not ?topicId= (project home).
                    if let topicID = ProjectOwnedPendingChapterInvite.topicID(value.project), let pendingChapterInviteDetail {
                        pendingChapterInviteDetail(topicID)
                            .accessibilityIdentifier("myProject.state.pendingInvite")
                    } else {
                        detail(destination)
                            .accessibilityIdentifier("myProject.state.detail")
                            .toolbar {
                                // Browse-only merchant scope never gets an edit entry; other
                                // detail rows keep the existing owner-bound edit link.
                                if !value.merchantScopeAccess.isBrowseOnly, !liveAccess.isBrowseOnly,
                                   let target = ProjectEditRemoteTarget(project: value.project, readerScope: value.scope) {
                                    NavigationLink {
                                        ProjectRemoteEditorDestination(target: target, reader: reader, revision: revision,
                                            makeEditor: makeEditor, editorContextID: editorContextID, publisherClient: publisherClient, publisherHost: publisherHost)
                                    } label: { Text("projectRemote.edit") }
                                        .accessibilityIdentifier("projectRemote.edit")
                                }
                            }
                    }
                case .unavailable:
                    ProjectRemoteUnavailableState(signedOut: false)
                }
            } else { ProjectRemoteUnavailableState(signedOut: !reader.isAuthenticated) }
        }
        .onChange(of: reader.scope) { original, _ in navigation.retire(scope: original) }
        .onChange(of: liveAccess) { _, access in if access.isBrowseOnly { navigation.retire(scope: reader.scope) } }
        .cyToast(verbatimMessage: $soldEditToast)
    }
    /// fix-1128b-social #27: 编辑 in the activity row menu when the session can build an editor with live grants.
    /// MP `editActivity` (myproject index.js): signupCount > 0 stays on this page and toasts. The 编辑 row still shows.
    private var activityEditEntry: ((CreatorContentProject) -> Void)? {
        guard makeActivityEditor != nil, activityGrants.read != nil, activityGrants.update != nil, !liveAccess.isBrowseOnly else { return nil }
        return { project in
            if project.bizType == "activity", project.signupCount > 0 {
                soldEditToast = locale.pick("已有人买票，不能再改这场活动", "Someone already bought a ticket, so this activity can't be changed.")
                return
            }
            navigation.openActivityEditor(project, scope: reader.scope, reader: reader, merchantScopeAccess: liveAccess)
        }
    }
    private var liveAccess: MyProjectMerchantScopeAccess {
        MyProjectMerchantScopeExclusiveAdapter.access(entryScope: entryScope, canManageProjects: canManageProjects)
    }
    private func acceptSave(_ token: MyProjectActivityEditorReturnToken) {
        let generation = listRefreshGeneration &+ 1
        guard let refresh = MyProjectActivityEditorPolicy.refreshRequest(token: token, status: "acknowledged",
            currentScope: reader.scope, authenticated: reader.isAuthenticated, generation: generation) else { return }
        listRefreshGeneration = generation
        listRefresh = refresh
        if let selection = navigation.selection, selection.scope == token.readerScope { navigation.close(selection) }
    }
    private func revoke(_ request: MyProjectActivityEditorRequest) {
        guard let selection = navigation.selection, selection.scope == request.readerScope,
              selection.decision == .activityEditor(request) else { return }
        navigation.close(selection)
    }
}
@MainActor struct ProjectRemoteEditorDestination: View {
    let target: ProjectEditRemoteTarget
    let reader: any CreatorContentReading
    let revision: UInt64
    let makeEditor: (ProjectEditRemoteTarget) -> ProjectEditCoordinator?
    var editorContextID: String? = nil
    var publisherClient: PublisherLifecycleHTTP? = nil
    var publisherHost: ((PublishedResource) -> AnyView)? = nil
    var body: some View {
        if reader.scope == target.readerScope, reader.isAuthenticated, let coordinator = makeEditor(target) {
            ProjectEditView(coordinator: coordinator, sessionRevision: revision,
                publisherClient: publisherClient, publisherHost: publisherHost).id(editorContextID.map { target.id + ":" + $0 } ?? target.id)
        } else { ProjectRemoteUnavailableState(signedOut: !reader.isAuthenticated) }
    }
}
/// k60-states 296: the stale / signed-out 项目编辑 host was a dead end (no action). Signed out offers 登录; a stale
/// selection offers 返回 when the page was pushed or presented, so the player gets back to 我的项目.
@MainActor private struct ProjectRemoteUnavailableState: View {
    let signedOut: Bool
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    var body: some View {
        ContentUnavailableView {
            if signedOut {
                Label("projectRemote.signedOut", systemImage: "person.crop.circle")
            } else {
                Label("projectRemote.stale", systemImage: "exclamationmark.arrow.triangle.2.circlepath")
            }
        } actions: { CYStateActions {
            if signedOut, let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                Button("mp.common.signIn", action: signIn)
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier("projectRemote.signIn")
            } else if isPresented {
                Button("action.back") { dismiss() }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("projectRemote.stale.back")
            }
        } }
        .accessibilityIdentifier("projectRemote.stale")
    }
}
/// Join cards from `merchant-join-projects.js` mark a pending chapter invite with `projectTypeText` 受邀
/// (`_pendingChapterInvite`). `onCardTap` then opens `merchantinfo?id=`, including when the date label is 已结束.
private enum ProjectOwnedPendingChapterInvite {
    static func topicID(_ project: CreatorContentProject) -> Int? {
        guard project.bizType == "topic", project.ownerType == "merchant",
              project.projectTypeText == CreatorContentProject.pendingChapterInviteTypeText,
              project.sourceID > 0 else { return nil }
        return project.sourceID
    }
}

@MainActor struct SessionCreatorProjectsView: View {
    @ObservedObject var session: AppSession
    /// Personal account entry leaves this nil. The merchant entry passes `MERCHANT`.
    var entryScope: String? = nil
    /// MP myproject `type=` link: the tab the page starts on (`topic`, `activity` or `template`).
    var initialType: String = "topic"
    @State private var canManageProjects = false
    @State private var showsReceivedApplies = false
    /// Merchant list scope is a merchant-center entry. Release keeps the personal list.
    private var releasedEntryScope: String? {
        if entryScope == "MERCHANT", !PlayerLaunch.merchantCenterEnabled { return nil }
        return entryScope
    }
    var body: some View {
        ProjectOwnedContentBrowser(reader: session.creatorContentReader, revision: session.sessionRevision,
            makeEditor: { session.projectEditor(target: $0) }, detail: { destination in
                switch destination {
                // R7-PC-B2-4, MP myproject onCardTap: 我发布的 topics open the project home (merchantinfo?topicId=, the
                // host view), not the player ticket page. K12: merchantinfo is hidden in Release; the player topic opens.
                // A pending chapter invite is `pendingChapterInviteDetail` (merchantinfo?id=), not this branch.
                case .topic(let id):
                    if PlayerLaunch.merchantCenterEnabled {
                        return AnyView(MerchantContentDocumentView(service: session.merchantContentService, query: .project(topicID: id), focusedTopicID: id)
                            .merchantProjectHostDestinations(session: session)
                            .toolbar {
                                TopicCreatorToolsToolbar(session: session, topicID: id, entryScope: releasedEntryScope)
                                AuthorFunnelToolbarLink(topicID: id, entryScope: releasedEntryScope) // r17-L16 §5 node funnel
                            })
                    }
                    return AnyView(SessionTopicDetailView(id: id, session: session))
                case .activity(let id): return AnyView(ActivityDetailView(id: id, reader: session)
                    .toolbar { MyProjectActivityDetailWriteToolbar(session: session, activityID: id) })
                case .playTemplate(let id): return AnyView(DiscoveryTemplateDetailView(id: id, reader: session,
                    authoringFactory: { session.templateAuthoringEditor(adopting: $0) }, authoringRevision: session.sessionRevision, authoringCompletion: session.templateAuthoringCompletionContext).id(session.templateAuthoringViewIdentity))
                }
            }, pendingChapterInviteDetail: { id in
                // Same bare-id route as merchantinfo?id=: chapter browse, not the project home.
                if PlayerLaunch.merchantCenterEnabled {
                    return AnyView(MerchantContentDocumentView(service: session.merchantContentService, query: .chapters(topicID: id)))
                }
                return AnyView(SessionTopicDetailView(id: id, session: session))
            }, editorContextID: session.projectEditorContextID, publisherClient: session.publisherLifecycleContext?.client,
            publisherHost: { AnyView(SessionPublisherLifecycleView(session: session, resource: $0)) },
            makeActivityEditor: { session.activityEditingController(id: $0) },
            makeActivityCover: { session.makeActivityCoverService() },
            publishingEpoch: session.publishingSession?.epoch,
            activityGrants: session.activityEditingGrants(),
            entryScope: releasedEntryScope, canManageProjects: canManageProjects, initialType: initialType)
            .environment(\.myProjectTemplateShelf, MyProjectTemplateShelfHost { session.myProjectTemplateShelf(header: $0) })
            .environment(\.myProjectPublishEntry, session.myProjectPublishEntry())
            // Lane G: received coop applications (协作邀请) are hidden in Release; nil hides 查看申请.
            .environment(\.myProjectReceivedApplies, PlayerLaunch.merchantCenterEnabled ? { showsReceivedApplies = true } : nil)
            .navigationDestination(isPresented: $showsReceivedApplies) {
                CooperationBrowserView(reader: session.cooperationReader, peerReader: session.cooperationFlowReader,
                                       operationScope: releasedEntryScope, initialDirection: .received,
                                       topicDestination: { AnyView(SessionTopicDetailView(id: $0, session: session)) },
                                       embedsNavigationStack: false)
            }
            .id(session.creatorContentReader.scope)
            .task(id: "\(session.creatorContentReader.scope.uuidString)|\(releasedEntryScope ?? "")") { await loadManage() }
    }
    /// Merchant entry reads access/me. Failure or a missing project-manage grant stays browse-only.
    /// The personal entry does not call access/me and does not send `scope`.
    private func loadManage() async {
        guard (try? CreatorContentService.merchantWireScope(releasedEntryScope)) == "MERCHANT" else {
            canManageProjects = false
            return
        }
        let scope = session.creatorContentReader.scope
        canManageProjects = false
        let allowed = (try? await session.merchantAccess())?.allows(.projects) == true
        guard session.creatorContentReader.scope == scope else { return }
        canManageProjects = allowed
    }
}

extension View {
    /// R7-PC-B2-3: the merchantinfo project view reached outside the merchant hub (the MP deep link, 我的项目 topic rows)
    /// gets the same host supply / offer-withdrawal destinations `MerchantHomeView` injects, so those rows are not dead.
    @MainActor func merchantProjectHostDestinations(session: AppSession) -> some View {
        let flowReader = session.cooperationFlowReader
        let contentService = session.merchantContentService
        let executor = session.offerWithdrawalExecutor
        return self
            .environment(\.merchantContentSupplyDestination, { source in
                AnyView(MerchantCooperationSupplyView(source: source, reader: flowReader))
            })
            .environment(\.merchantOfferWithdrawalDestination, { source in
                AnyView(MerchantOfferWithdrawalHostView(source: source, reader: flowReader, contentService: contentService, executor: executor))
            })
            // R11-PC-B-3: free-explore 自己承接 (MP utils/fe-author-sale.js:117-128).
            .environment(\.topicSelfSupplyService, { session.makePlayerContentRound4Service() })
    }
}
