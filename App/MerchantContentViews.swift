import SwiftUI

@MainActor struct MerchantContentHomeView: View {
    let service: any MerchantContentServing
    var topicID: Int? = nil
    @Environment(\.merchantCityNodeHubDestination) private var cityNodeHub
    private var routes: [MerchantContentQuery] {
        var routes: [MerchantContentQuery] = [.recruiting, .projects, .applications, .chapterInvitations, .registrations(filter: 0), .city, .gameEntries]
        if let topicID, topicID > 0 { routes.insert(.chapters(topicID: topicID), at: 0) }
        return routes
    }
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                MerchantContentBoundary()
                NavigationLink { MerchantOfferWithdrawalRecoveryEntry() } label: {
                    Label("原供给撤回结果", systemImage: "clock.arrow.circlepath")
                }.accessibilityIdentifier("merchant.offerWithdrawal.originalRecovery")
                ForEach(Array(routes.enumerated()), id: \.element.id) { index, query in
                    NavigationLink {
                        // Source citynode/index; without a host destination keep the generic document.
                        if query == .city, let cityNodeHub { cityNodeHub() } else { MerchantContentDocumentView(service: service, query: query) }
                    } label: {
                        CYPhotoCard(aspectRatio: 16 / 9) {
                            (index.isMultiple(of: 2) ? MPAsset.BannerCover.routeCityCover : MPAsset.BannerCover.feNight)
                                .resizable()
                                .scaledToFill()
                                .clipped()
                        } caption: {
                            Text(LocalizedStringKey("merchant.content." + query.key))
                                .cyText(.sheetTitle)
                            Text("merchant.content.entryHint")
                                .cyText(.bodyCompact)
                                .opacity(0.85)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("merchant.content.entry." + query.key)
                    .accessibilityLabel(Text("merchant.content." + query.key))
                    .accessibilityHint(Text("merchant.content.entryHint"))
                }
            }.padding(CYSpacing.pageHorizontal)
        }
        .cyDomainPageBackground()
        .themeDomain(.merchant)
        .appNavigationTitle("merchant.content.title").navigationBarTitleDisplayMode(.inline)
    }
}
@MainActor final class MerchantContentViewModel: ObservableObject {
    let coordinator: MerchantContentCoordinator
    @Published var revision = 0
    private let projectEntryIsCurrent: (() -> Bool)?
    private let focusedTopicID: Int?
    private let focusedMerchantID: Int?
    private var rejectedProjectProjection = false
    init(service: any MerchantContentServing, query: MerchantContentQuery, focusedTopicID: Int? = nil, focusedMerchantID: Int? = nil, projectEntryIsCurrent: (() -> Bool)? = nil) {
        coordinator = .init(service: service, query: query); self.projectEntryIsCurrent = projectEntryIsCurrent
        self.focusedTopicID = focusedTopicID; self.focusedMerchantID = focusedMerchantID
    }
    // A guarded list entry owns the entire document, including recovery/status controls.
    // Other existing document callers retain their original coordinator behavior.
    var projectPresentationIsCurrent: Bool {
        guard projectEntryIsCurrent != nil else { return true }
        guard projectEntryIsCurrent?() == true, !rejectedProjectProjection else { return false }
        guard let snapshot = coordinator.snapshot else { return true }
        return snapshot.scope == coordinator.service.scope && MerchantProjectWorkspacePresentation.matches(snapshot: snapshot, topicID: focusedTopicID, merchantID: focusedMerchantID)
    }
    var projectActionsAreCurrent: Bool {
        guard projectEntryIsCurrent != nil else { return true }
        return projectPresentationIsCurrent && coordinator.isCurrent && coordinator.snapshot != nil
    }
    func load() async {
        guard projectEntryIsCurrent?() != false else { return }
        rejectedProjectProjection = false
        revision += 1; await coordinator.load()
        if projectEntryIsCurrent?() == false { coordinator.invalidate() }
        else if !projectPresentationIsCurrent {
            rejectedProjectProjection = true
            // Only retire the rejected local projection. Never reconcile or remove a journal record.
            coordinator.invalidate()
        }
        revision += 1
    }
    func prepare(_ c: MerchantContentCommand) { guard projectActionsAreCurrent else { return }; coordinator.prepare(c); revision += 1 }
    func cancel() { coordinator.cancelReview(); revision += 1 }
    func confirm(_ r: MerchantContentReview) async { guard projectActionsAreCurrent else { return }; revision += 1; await coordinator.confirm(r); revision += 1 }
    func reconcile() async { guard projectActionsAreCurrent else { return }; revision += 1; await coordinator.reconcile(); revision += 1 }
    func reconcileChapterInvitation() async { guard projectActionsAreCurrent else { return }; revision += 1; await coordinator.reconcileChapterInvitation(); revision += 1 }
    func retryStation() async { guard projectActionsAreCurrent else { return }; revision += 1; await coordinator.retryStation(); revision += 1 }
    func suspend() { coordinator.suspend(); revision += 1 }
    func invalidate() { coordinator.invalidate(); revision += 1 }
}
struct MerchantContentBoundary: View {
    var body: some View { Label("merchant.content.disabled", systemImage: "lock.shield").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("merchant.content.boundary") }
}
@MainActor struct MerchantContentDocumentView: View {
    @Environment(\.locale) private var locale
    @Environment(\.merchantCouponManagementDestination) private var couponManagementDestination
    let participantsFactory: MerchantProjectParticipantsReadFactory?
    let readOnlyProject: Bool
    let service: any MerchantContentServing
    let query: MerchantContentQuery
    let focusedTopicID: Int?
    let focusedMerchantID: Int?
    let projectEntryIsCurrent: (() -> Bool)?
    @StateObject private var model: MerchantContentViewModel
    /// pq-merchant 12-10: MP merchantinfo drawers, rules toggle and join registration detail for `.project`.
    @StateObject private var workspace = MerchantInfoWorkspace()
    init(service: any MerchantContentServing, query: MerchantContentQuery, focusedTopicID: Int? = nil, focusedMerchantID: Int? = nil, projectEntryIsCurrent: (() -> Bool)? = nil, readOnlyProject: Bool = false, participantsFactory: MerchantProjectParticipantsReadFactory? = nil) {
        self.participantsFactory = participantsFactory
        self.readOnlyProject = readOnlyProject
        self.service = service; self.query = query; self.focusedTopicID = focusedTopicID; self.focusedMerchantID = focusedMerchantID
        self.projectEntryIsCurrent = projectEntryIsCurrent
        _model = StateObject(wrappedValue: .init(service: service, query: query, focusedTopicID: focusedTopicID, focusedMerchantID: focusedMerchantID, projectEntryIsCurrent: projectEntryIsCurrent))
    }
    private var c: MerchantContentCoordinator { model.coordinator }
    /// The current `api/project/home` projection (MP merchantinfo), nil for every other query.
    private var projectValue: MerchantContentValue? {
        guard case .project = query, model.projectPresentationIsCurrent, c.isCurrent, let snapshot = c.snapshot else { return nil }
        return snapshot.value
    }
    private var projectTopicID: Int? {
        if case .project(let id) = query { return id }
        return nil
    }
    var body: some View {
        Group {
            if case .project = query { projectPage } else { listPage }
        }
        .appNavigationTitle(key: "merchant.content." + query.key).navigationBarTitleDisplayMode(.inline)
        .task(id: service.scope) { await model.load() }
        .refreshable {
            await model.load()
            if let id = projectValue?["join"]["registration"]["id"].integer, id > 0, projectValue?["host"].object == nil {
                // pq-last: a switched station refreshes its own registration (MP switchStation keeps regId).
                await workspace.reloadJoinDetail(service: service, registrationID: workspace.activeStationID ?? id)
            }
        }
        // Clearing the source rows here would remove the pushed NavigationLink's owner.
        // Scope changes still invalidate via load(), and isCurrent rejects stale display data.
        .onDisappear { model.suspend() }
        .cySheet(item: Binding(get: { c.isCurrent && model.projectActionsAreCurrent ? c.review : nil }, set: { if $0 == nil { model.cancel() } })) { value in Group { MerchantContentReviewView(model: model, review: value) }.presentationDetents([.large]).presentationDragIndicator(.visible) }
        // pq-merchant 12-10: MP merchantinfo drawers (俱乐部 / 招商 / 客户 / 更多 / 二维码 / 分润明细 / 供给角色) and the
        // bottom bar (rules line over the one primary). Both exist only for the project workspace.
        .modifier(MerchantInfoDrawerHost(service: service, model: model, workspace: workspace, value: projectValue, topicID: projectTopicID))
        .safeAreaInset(edge: .bottom) {
            if let projectValue, !readOnlyProject {
                MerchantInfoBottomBar(service: service, workspace: workspace, value: projectValue)
            }
        }
    }
    /// R10-PC-B-N9: every non-project query is a system inset-grouped List; each block is its own row or Section.
    private var listPage: some View {
        List {
            if !model.projectPresentationIsCurrent { Text("merchant.projectWorkspace.changed") }
            else {
            Section { MerchantContentStatus(model: model, allowsRecovery: !readOnlyProject) }
            if c.isCurrent, let snapshot = c.snapshot {
                if query == .recruiting, let focusedMerchantID, snapshot.access.merchantID != focusedMerchantID {
                    Text("merchantMarketing.stale").accessibilityIdentifier("merchant.insightNavigation.storeChanged")
                } else { content(snapshot) }
            } else if c.busy { ProgressView().frame(maxWidth: .infinity).accessibilityLabel(Text("merchant.loading")) }
            }
        }
        .listStyle(.insetGrouped)
    }
    /// vf 12-11: MP merchantinfo (project-host / project-join) is a flat `--cy-bg-page` page — hero cover under an
    /// overlay nav bar with no title, then `.sec` blocks of white cards — so the project workspace scrolls a stack.
    private var projectPage: some View {
        let heroFirst = projectValue != nil
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !model.projectPresentationIsCurrent {
                    Text("merchant.projectWorkspace.changed")
                        .cyText(.bodyCompact)
                        .padding(.horizontal, MerchantInfoPageMetrics.pageX)
                        .padding(.top, CYDS.Space.x4)
                } else {
                    // The hero owns the top edge; recovery / retry controls follow the page instead.
                    if !heroFirst { projectStatus }
                    if c.isCurrent, let snapshot = c.snapshot { content(snapshot) }
                    else if c.busy { ProgressView().frame(maxWidth: .infinity).accessibilityLabel(Text("merchant.loading")) }
                    if heroFirst { projectStatus }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, MerchantInfoPageMetrics.footPad)
        }
        .ignoresSafeArea(edges: heroFirst ? .top : [])
        .cyDomainPageBackground()
        .toolbarBackground(heroFirst ? .hidden : .automatic, for: .navigationBar)
        .modifier(MerchantInfoHiddenBarTitle())
    }
    /// `MerchantContentStatus` outside a List: the MP grey secondary capsule for its recovery / retry buttons.
    private var projectStatus: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            MerchantContentStatus(model: model, allowsRecovery: !readOnlyProject)
        }
        .buttonStyle(.cy(.secondary))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, MerchantInfoPageMetrics.pageX)
        .padding(.top, CYDS.Space.x4)
    }
    @ViewBuilder private func content(_ s: MerchantContentSnapshot) -> some View {
        switch query {
        case .recruiting:
            // Source marketing-home, available only after fresh marketing:read access.
            if let couponManagementDestination {
                NavigationLink { couponManagementDestination() } label: { Label("couponManagement.title", systemImage: "ticket") }
                    .accessibilityIdentifier("couponManagement.marketing.entry")
            }
            let focus = MerchantInsightRecruitingFocus(rows: s.rows, topicID: focusedTopicID)
            if focus.unavailable { Text("merchant.insightNavigation.notLoaded").font(.footnote).accessibilityIdentifier("merchant.insightNavigation.notLoaded") }
            MerchantContentRows(service: service, model: model, rows: focus.rows, kind: .query(query), focusedTopicID: focus.matchedID)
        case .chapters(let topic): MerchantContentRecruitView(service: service, snapshot: s, topicID: topic).buttonStyle(.plain)
        case .project(let topic): MerchantContentProjectView(service: service, model: model, workspace: workspace, value: s.value, topicID: topic, readOnly: readOnlyProject, participantsDestination: participantsDestination(s))
        case .city:
            let quota = MerchantCityQuota(catalog: s.value)
            MerchantCityQuotaSummary(quota: quota, canRetry: !c.busy && !c.locked && c.review == nil) {
                Task {
                    guard c.isCurrent, !c.busy, !c.locked, c.review == nil,
                          c.snapshot == s, c.snapshot?.observedAt == s.observedAt else { return }
                    await model.load()
                }
            }
            NavigationLink("merchant.content.placement") { MerchantContentEditView(service: service, query: .cityPlacement, kind: .placement) }
                .disabled(!quota.canPlace || c.busy || c.locked)
                .accessibilityIdentifier("merchant.cityQuota.placement")
            NavigationLink("merchant.content.claimable") { MerchantContentClaimSearch(service: service) }
            // Mini-program citynode lists applications before nodes.
            Text("merchant.content.cityApplications").font(.headline)
            MerchantContentRows(service: service, model: model, rows: s.value["applications"].array ?? [], kind: .cityApplication)
            MerchantContentRows(service: service, model: model, rows: s.value["nodes"].array ?? [], kind: .city)
        case .registration(let id):
            MerchantContentFields(value: s.value, names: ["topicName", "nodeName", "chapterName", "status", "auditStatus", "reason", "addressName", "address", "activityDesc", "limitNum", "startDate", "endDate", "cooperateDate"], registrationStatus: true)
            if MerchantRegistrationEditEligibility.allows(status: s.value["status"].integer, auditStatus: s.value["auditStatus"].integer) {
                NavigationLink("merchant.content.edit") { MerchantContentEditView(service: service, query: query, kind: .registrationEdit(id)) }.accessibilityIdentifier("merchant.content.edit")
            }
            if [0, 1, 2].contains(s.value["status"].integer ?? -1), s.value["auditStatus"].integer.map({ $0 != 1 }) == true { Button("merchant.content.cancelRegistration", role: .destructive) { model.prepare(.cancelRegistration(id: id)) } }
        case .players:
            if let hint = s.value["contactHint"].text { Text(verbatim: hint).font(.footnote).accessibilityIdentifier("merchant.content.contactHint") }
            MerchantContentFields(value: s.value["summary"], names: ["paidCount", "arrivedCount", "pendingCount", "refundedCount"])
            if readOnlyProject, let contacted = s.value["summary"]["contactedCount"].integer {
                LabeledContent(locale.language.languageCode?.identifier == "zh" ? "已联系" : "Contacted", value: String(contacted))
            }
            MerchantContentRows(service: service, model: model, rows: s.rows, kind: .player)
        case .npc(let node):
            if s.value == .null { Text("merchant.content.npcUnconfigured") }
            MerchantContentFields(value: s.value, names: ["name", "avatar", "greeting", "voiceStatus"])
            NavigationLink("merchant.content.saveNPC") { MerchantContentEditView(service: service, query: query, kind: .npc(node)) }
            NavigationLink("merchant.content.voice") { MerchantContentDocumentView(service: service, query: .voice(nodeID: node)) }
            NavigationLink("merchant.content.enrollVoice") { MerchantContentEditView(service: service, query: .npc(nodeID: node), kind: .voice(node)) }
        case .voice: MerchantContentFields(value: s.value, names: ["voiceStatus", "voiceSample"])
        case .game: MerchantContentStationView(service: service, snapshot: s).buttonStyle(.plain)
        case .poster: MerchantContentCodeView(snapshot: s)
        case .liveCode: MerchantStationLiveCodeView(owner: model, snapshot: s).id(s.observedAt)
        case .cityPlacement, .nodeAuthoring: EmptyView()
        default:
            if case .registrations = query { MerchantContentRegistrationFilters(service: service) }
            MerchantContentRows(service: service, model: model, rows: s.rows, kind: .query(query))
            if let total = s.value["total"].integer, total > s.rows.count { Text("merchant.content.firstPageOnly").font(.footnote) }
        }
    }
    private func participantsDestination(_ snapshot: MerchantContentSnapshot) -> (() -> AnyView)? {
        guard readOnlyProject, let factory = participantsFactory, let topicID = focusedTopicID, let merchantID = focusedMerchantID,
              model.projectPresentationIsCurrent, c.isCurrent, snapshot.query == .project(topicID: topicID),
              snapshot.access.merchantID == merchantID, MerchantOrdinaryParticipantsProjection.allowsHost(snapshot.value) else { return nil }
        return {
            AnyView(MerchantProjectParticipantsReadHost(factory: factory, topicID: topicID, merchantID: merchantID, parentSnapshot: snapshot, isCurrent: {
                model.projectPresentationIsCurrent && c.isCurrent && c.snapshot == snapshot && c.snapshot?.observedAt == snapshot.observedAt
            }))
        }
    }

}
@MainActor struct MerchantContentStatus: View {
    @ObservedObject var model: MerchantContentViewModel
    @State private var confirmsRetry = false
    @Environment(\.locale) private var locale
    var allowsRecovery = true
    var allowsReload = true
    var reload: (() async -> Void)? = nil
    var body: some View {
        let c = model.coordinator
        if c.loadedScope == c.service.scope {
            if let message = c.serverMessage { Text(verbatim: message).accessibilityIdentifier("merchant.content.serverMessage") }
            if let issue = c.issue { Text(LocalizedStringKey(issue)).font(.footnote).accessibilityIdentifier("merchant.content.issue") }
            if c.locked && allowsRecovery {
                Button("merchant.content.reconcile") { Task { await model.reconcile() } }.disabled(c.busy)
                Button("merchant.content.retryOriginal") { confirmsRetry = true }.disabled(c.busy || !c.service.permitsWrites)
                    .confirmationDialog(Text("merchant.content.retryOriginalWarning"), isPresented: $confirmsRetry, titleVisibility: .visible) {
                        Button("merchant.content.retryOriginal", role: .destructive) { Task { await model.retryStation() } }
                    }
            }
        }
        // Retry only where there is something to recover from, not under a page that loaded.
        if !c.busy && allowsReload && (c.issue != nil || c.serverMessage != nil || c.snapshot == nil) { Button("action.retry") { Task {
            if let reload { await reload() } else { await model.load() }
        } }.accessibilityIdentifier("merchant.content.reload") }
    }
}
struct MerchantContentFields: View {
    let value: MerchantContentValue
    let names: [String]
    /// `status` is a registration (承接报名) status here, so it reads with the MP words; elsewhere it stays raw.
    var registrationStatus = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(names, id: \.self) { name in
                if let text = value[name].display, !text.isEmpty {
                    // R7-PC-B2-5: MP merchantinfo enum copy (termsModeLabel, registration status) instead of raw wire values.
                    let copy = MerchantContentEnumCopy.key(field: name, raw: text, registrationStatus: registrationStatus)
                    LabeledContent(LocalizedStringKey("merchant.content.field." + name)) {
                        if let copy { Text(LocalizedStringKey(copy)) } else { Text(verbatim: text).textSelection(.enabled) }
                    }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text(LocalizedStringKey("merchant.content.field." + name)))
                        .accessibilityValue(copy.map { Text(LocalizedStringKey($0)) } ?? Text(verbatim: text))
                        .accessibilityIdentifier("merchant.content.readField." + name)
                }
            }
        }.font(.subheadline)
    }
}
/// MP merchantinfo.js:59-63 `termsModeLabel` and :2424-2425 registration status words. Unknown values keep the raw text.
enum MerchantContentEnumCopy {
    static func key(field: String, raw: String, registrationStatus: Bool) -> String? {
        switch (field, raw) {
        case ("termsMode", "PERK"), ("termsMode", "REVSHARE"), ("termsMode", "TRAFFIC"): return "merchant.content.enum.termsMode." + raw
        case ("status", "0"), ("status", "1"), ("status", "2"): return registrationStatus ? "merchant.content.enum.status." + raw : nil
        default: return nil
        }
    }
}
@MainActor private struct MerchantContentRegistrationFilters: View {
    let service: any MerchantContentServing
    var body: some View {
        Menu("merchant.content.filter") {
            ForEach(0..<5) { filter in NavigationLink { MerchantContentDocumentView(service: service, query: .registrations(filter: filter)) } label: { Text(LocalizedStringKey("merchant.content.filter." + String(filter))) } }
        }
    }
}
@MainActor private struct MerchantContentClaimSearch: View {
    let service: any MerchantContentServing
    @State private var keyword = ""
    var body: some View {
        Form {
            TextField("merchant.content.search", text: $keyword)
            NavigationLink("merchant.content.search") { MerchantContentDocumentView(service: service, query: .claimable(keyword: keyword)) }
        }.appNavigationTitle("merchant.content.claimable").navigationBarTitleDisplayMode(.inline)
    }
}
@MainActor struct MerchantContentRows: View {
    enum Kind { case query(MerchantContentQuery), city, cityApplication, player }
    let service: any MerchantContentServing
    @ObservedObject var model: MerchantContentViewModel
    let rows: [MerchantContentValue]
    let kind: Kind
    var focusedTopicID: Int? = nil
    @Environment(\.merchantGameNodeDestination) private var gameNodeDestination
    @Environment(\.merchantChapterReplacementContext) private var replacementContext
    private var rowNamespace: String {
        switch kind { case .city: return "city"; case .cityApplication: return "cityApplication"; case .player: return "player"; case .query(let query): return query.key }
    }
    var body: some View {
        // Keep each row collection in its own concrete identity scope. City nodes and
        // city applications otherwise flatten two offset-zero rows into one lazy parent.
        VStack(alignment: .leading, spacing: CYSpacing.lg) {
            if rows.isEmpty { ContentUnavailableView("merchant.content.empty", systemImage: "tray") }
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    if case .query(.recruiting) = kind, let focusedTopicID, row["id"].integer == focusedTopicID {
                        Label("merchant.insightNavigation.located", systemImage: "scope")
                            .cyText(.meta, weight: .medium)
                            .accessibilityIdentifier("merchant.insightNavigation.located." + String(focusedTopicID))
                    }
                    Text(verbatim: row["merchantName"].text ?? row["name"].text ?? row["title"].text ?? row["topicName"].text ?? row["activityName"].text ?? row["poiName"].text ?? "—").cyText(.cardTitle)
                        .accessibilityAddTraits(.isHeader)
                    MerchantContentFields(value: row, names: fields)
                    actions(row)
                }
                .cyDomainCard()
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("merchant.content.row." + rowNamespace + "." + String(index))
            }
        }.id(rowNamespace)
        // R10-PC-B-N9: inside the List this stack is one row; plain keeps each row action its own tap target.
        .buttonStyle(.plain)
    }
    private var fields: [String] {
        switch kind {
        case .player: return ["ticketName", "state", "phone"]
        case .city: return ["address", "status", "templateTitle"]
        case .cityApplication: return ["auditStatus", "status", "auditReason", "rejectReason", "applicationType"]
        case .query(let query):
            switch query { case .recruiting: return ["merchantSignUpEndDate"]
            case .upcoming: return ["startTime", "clubName", "paidCount", "teamStatus", "arrivalStart", "arrivalEnd"]
            case .applications, .chapterInvitations, .ownerApplications: return ["chapterName", "status", "source", "message", "auditRemark", "circleSupplyCheckedAt"]
            case .pendingNodes, .chapterNodes: return ["address", "nodeAuditStatus", "nodeAuditReason"]
            default: return ["chapterName", "stateText", "status", "reason", "address", "startAt", "endAt", "stationCount"] }
        }
    }
    @ViewBuilder private func actions(_ row: MerchantContentValue) -> some View {
        switch kind {
        case .player: EmptyView()
        case .city:
            if let id = row["poiId"].integer ?? row["id"].integer, id > 0 {
                if let status = row["status"].integer, [0, 1].contains(status) { Button { model.prepare(.cityStatus(poiID: id, online: status != 1)) } label: { Text(LocalizedStringKey(status == 1 ? "merchant.content.offline" : "merchant.content.online")) } }
            }
        case .cityApplication:
            if let snapshot = model.coordinator.snapshot,
               let target = MerchantCityClaimWithdrawal(row: row, snapshot: snapshot) {
                Button("merchant.content.cancelClaim", role: .destructive) {
                    guard model.coordinator.isCurrent, model.coordinator.snapshot == snapshot,
                          model.coordinator.snapshot?.observedAt == snapshot.observedAt else { return }
                    model.prepare(.cancelClaim(poiID: target.poiID))
                }.disabled(model.coordinator.busy || model.coordinator.locked || model.coordinator.review != nil)
                    .accessibilityIdentifier("merchant.cityClaim.withdraw." + String(target.poiID))
            } else if row["applicationType"].integer == 2, row["auditStatus"].integer == 0 {
                Text("merchant.cityClaim.unavailable").font(.footnote).accessibilityIdentifier("merchant.content.claimIDMissing")
            }
        case .query(let query): queryActions(row, query: query)
        }
    }
    @ViewBuilder private func queryActions(_ row: MerchantContentValue, query: MerchantContentQuery) -> some View {
        switch query {
        case .recruiting: if let id = row["id"].integer, id > 0 { link(.chapters(topicID: id), key: "chapters") }
        case .projects:
            if row["bizType"].text == "topic", let id = row["id"].integer, id > 0 { link(.project(topicID: id), key: "project") }
        case .chapterInvitations, .applications:
            if case .applications = query, let topic = row["topicId"].integer, topic > 0 { link(.chapters(topicID: topic), key: "chapters") }
            if let id = row["id"].integer, id > 0, let invitation = try? MerchantChapterInvitation(row: row), invitation.canRespond {
                NavigationLink { MerchantChapterInvitationDetailView(service: service, applicationID: id) { Task { await model.load() } } } label: { Text("merchantChapterInvitation.openDetail") }
                    .accessibilityIdentifier("merchantChapterInvitation.open." + String(id))
            }
            if case .applications = query {
                if let id = row["id"].integer, row["status"].integer == 0, row["source"].integer == 0 { Button("merchant.content.withdraw", role: .destructive) { model.prepare(.withdraw(applicationID: id)) }.accessibilityIdentifier("merchant.content.withdraw") }
                if let chapter = row["chapterId"].integer, [0, 1].contains(row["status"].integer ?? -1) {
                    NavigationLink("merchant.content.submitNode") { MerchantContentEditView(service: service, query: .nodeAuthoring(chapterID: chapter), kind: .chapterNode(chapter)) }
                    Text("merchant.content.supplyBoundary").font(.footnote)
                }
            }
        case .registrations: if let id = row["id"].integer, id > 0 { link(.registration(id: id), key: "registration") }
        case .chapterNodes:
            if let id = row["id"].integer, id > 0 { link(.npc(nodeID: id), key: "npc"); if row["nodeAuditStatus"].integer == 1 { link(.poster(nodeID: id), key: "poster") } }
        case .ownerApplications:
            // G2-wp-money (MP merchantinfo.js:2216-2218): 审核 only for a merchant's own request (source != 1); the
            // publisher's pending invitation (source 1) offers 撤回邀请 instead, while that write is approved.
            if let id = row["id"].integer, row["status"].integer == 0, row["source"].integer != 1 {
                NavigationLink("merchant.content.auditApplication") { MerchantContentEditView(service: service, query: query, kind: .auditApplication(id)) }
            }
            if let id = row["id"].integer, id > 0, row["status"].integer == 0, row["source"].integer == 1,
               service.permits(.revokeInvitation(applicationID: id, scope: nil)) {
                Button("merchant.content.revokeInvitation.action", role: .destructive) { model.prepare(.revokeInvitation(applicationID: id, scope: nil)) }
                    .disabled(model.coordinator.busy || model.coordinator.locked || model.coordinator.review != nil)
                    .accessibilityIdentifier("merchant.content.revokeInvitation." + String(id))
            }
        case .pendingNodes:
            if let id = row["id"].integer, id > 0 { NavigationLink("merchant.content.auditNode") { MerchantContentEditView(service: service, query: query, kind: .auditNode(id)) } }
        case .invitable(let topic):
            // No bare ordinary invite: replacement invites go through the C9 flow only
            // when a host-supplied replacement context exists; otherwise no send is offered.
            if let replacementContext {
                NavigationLink {
                    ChapterReplacementInvitationEntry(context: replacementContext, topicID: topic,
                        merchantAccess: model.coordinator.snapshot?.access)
                        .onDisappear { Task { await model.load() } }
                } label: { Text("merchant.content.invite") }
                .accessibilityIdentifier("merchant.chapterReplacement.open")
            }
            Text("merchant.content.inviteWarning").font(.footnote)
        case .claimable:
            if let poi = row["poiId"].integer ?? row["id"].integer, poi > 0 { Button("merchant.content.claim") { model.prepare(.claim(poiID: poi)) } }
        case .gameEntries: if let id = row["activityId"].integer, id > 0 {
            // Source game-node page when the host registers it; the generic station document otherwise.
            if let gameNodeDestination {
                NavigationLink { gameNodeDestination(service, .station(activityID: id)) } label: { Text(LocalizedStringKey("merchant.content.game")) }.accessibilityIdentifier("merchant.content.open.game")
            } else { link(.game(activityID: id), key: "game") }
        }
        default: EmptyView()
        }
    }
    private func link(_ query: MerchantContentQuery, key: String) -> some View {
        NavigationLink { MerchantContentDocumentView(service: service, query: query) } label: { Text(LocalizedStringKey("merchant.content." + key)) }.accessibilityIdentifier("merchant.content.open." + key)
    }
}

@MainActor struct MerchantContentRecruitView: View {
    let service: any MerchantContentServing
    let snapshot: MerchantContentSnapshot
    let topicID: Int
    /// pq-merchant 12-10: MP browse view `browseTabs` — 0 详情 (name, 节点介绍, 主题介绍 / 活动内容), 1 任务向导.
    @State private var browseTab = 0
    var body: some View {
        // MP browse order: cover → stat bar → 详情 / 任务向导 tabs → the apply targets below.
        CYPhotoCard(aspectRatio: 16 / 9) {
            MerchantTopicRemoteImage(url: MerchantInfoFacts.firstImage(snapshot.value["topic"]["imgUrl"]) ?? MerchantInfoFacts.firstImage(snapshot.value["topic"]["imgArr"]))
        } caption: {
            (snapshot.value["topic"]["productType"].integer == 2 ? Text("mp.library.kind.free") : Text("mp.library.kind.city")).cyText(.meta, weight: .medium)
        }
        .listRowInsets(EdgeInsets())
        .accessibilityIdentifier("pqm.merchantinfo.browse.cover")
        if let message = snapshot.value["message"].text { Text(verbatim: message) }
        let wire2Facts = MerchantTopicDetailFacts(topic: snapshot.value["topic"])
        MerchantTopicStatBarView(cells: wire2Facts.statBar)
        CYSegmented([CYSegment(0, "pqm.merchantinfo.browse.detail"), CYSegment(1, "pqm.merchantinfo.browse.guide")], selection: $browseTab)
            .accessibilityIdentifier("pqm.merchantinfo.browse.tabs")
        if browseTab == 0 {
            Text(verbatim: snapshot.value["topic"]["name"].text ?? "—").font(.title2)
            MerchantTopicTemplateShelfView(templates: wire2Facts.nodeTemplates)
            MerchantTopicIntroSection(intro: MerchantTopicIntro(topic: snapshot.value["topic"]), topicName: snapshot.value["topic"]["name"].text)
        } else if wire2Facts.chapters.isEmpty {
            CYEmptyState(systemImage: "map", "merchant.content.noTaskGuide")
        } else {
            MerchantTopicGuideChaptersView(chapters: wire2Facts.chapters)
        }
        if snapshot.value["mode"].text == "chapters" {
            let rows = snapshot.value["chapters"].array ?? []
            if rows.isEmpty { Text("merchant.content.noChapters") }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                VStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: row["name"].text ?? "—").font(.headline)
                    MerchantContentFields(value: row, names: ["description", "category", "required"])
                    MerchantContentFields(value: row["recruitStatus"], names: ["termsMode", "perkMinValue", "allowedValidationMethods", "maxNodeXp", "maxMerchant", "remainingMerchantCount", "state"])
                    if row["recruitStatus"]["remainingMerchantCount"] == .null { Text("merchant.content.unlimitedSlots").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                    if let id = row["id"].integer, id > 0 { NavigationLink("merchant.content.apply") { MerchantContentEditView(service: service, query: snapshot.query, kind: .apply(id)) }.accessibilityIdentifier("merchant.content.apply") }
                }.cyDomainCard()
            }
        } else if snapshot.value["mode"].text == "registration" {
            if snapshot.value["registered"].flag == true { Text("merchant.content.alreadyRegistered") }
            else {
                if snapshot.value["registered"].flag == nil { Text("merchant.content.registrationUnknown") }
                let chapters = snapshot.value["topic"]["chaptersList"].array ?? []
                let nodes = chapters.flatMap { $0["nodes"].array ?? [] }
                // R7-PC-B3-3: the 承接标的 lines (stop, then route · chapter), as the MP passes nodeName/topicName/chapterName.
                let chapterNames: [Int: String] = Dictionary(chapters.flatMap { chapter in
                    (chapter["nodes"].array ?? []).compactMap { node in node["id"].integer.map { ($0, chapter["name"].text ?? "") } }
                }, uniquingKeysWith: { first, _ in first })
                let routeName = snapshot.value["topic"]["name"].text ?? ""
                // G2 pages-ops (merchantinfo.wxml:299): a route without chapters shows 暂无任务向导.
                if chapters.isEmpty { CYEmptyState(systemImage: "map", "merchant.content.noTaskGuide") }
                ForEach(Array(nodes.enumerated()), id: \.offset) { _, node in
                    if let id = node["id"].integer, id > 0 {
                        let route = [routeName, chapterNames[id] ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
                        let target = [node["name"].text ?? "", route].filter { !$0.isEmpty }
                        NavigationLink { MerchantContentEditView(service: service, query: snapshot.query, kind: .registrationCreate(topicID: topicID, nodeID: id),
                                                                 applyTarget: target.isEmpty ? nil : target) } label: {
                            VStack(alignment: .leading) { Text(verbatim: node["name"].text ?? "—"); Text("merchant.content.register").font(.caption) }
                        }
                    }
                }
            }
        }
        if snapshot.value["mode"].text == "chapters" { MerchantContentRecruitSupplyView(service: service, topicID: topicID, chapters: snapshot.value["chapters"].array ?? []) }
        NavigationLink("merchant.content.applications") { MerchantContentDocumentView(service: service, query: .applications) }
        NavigationLink("merchant.content.nodes") { MerchantContentDocumentView(service: service, query: .chapterNodes(topicID: topicID)) }
        NavigationLink("merchant.content.upcoming") { MerchantContentDocumentView(service: service, query: .upcoming(topicID: topicID)) }
    }
}
@MainActor struct MerchantContentProjectView: View {
    let service: any MerchantContentServing
    @ObservedObject var model: MerchantContentViewModel
    /// pq-merchant 12-10: MP merchantinfo drawers / join registration detail, owned by the document.
    @ObservedObject var workspace: MerchantInfoWorkspace
    let value: MerchantContentValue
    let topicID: Int?
    var readOnly = false
    @Environment(\.merchantGameNodeDestination) private var gameNodeDestination
    var participantsDestination: (() -> AnyView)? = nil
    @Environment(\.locale) private var locale
    @Environment(\.cyPalette) private var palette
    private var facts: MerchantInfoFacts { MerchantInfoFacts(value: value) }
    private var routeTopicID: Int? { topicID ?? value["topic"]["id"].integer }
    private var financeAction: (() -> Void)? { readOnly ? nil : { workspace.open(.finance) } }
    private var ledgerAction: (() -> Void)? { readOnly ? nil : { workspace.open(.ledger) } }
    private var settleTitle: LocalizedStringKey? { readOnly ? nil : "pqm.merchantinfo.sales.settle" }
    private var ledgerTitle: LocalizedStringKey? { readOnly ? nil : "pqm.merchantinfo.ledger" }
    var body: some View {
        // pq-merchant 12-10: sections follow MP merchantinfo — project-host (hero → head → 关系入口 → 售卖 → 核销 → 主题 →
        // 30天供给复核 → 进度) or project-join (pages in MerchantContentParitySections.swift); drawers and the bottom bar
        // are presented by the document (MerchantInfoDrawerHost / MerchantInfoBottomBar).
        // vf 12-11: MP `.sec` blocks (title outside, white `.card` / `.metric` / `.tcard` / `.pg` inside) on the flat page.
        VStack(alignment: .leading, spacing: 0) {
        // Host and participant are independent source projections; both can be present.
        if value["host"].object != nil {
            MerchantInfoHero(imageURL: facts.coverURL, statusKey: hostStatusKey, tone: hostStatusTone)
            // pp7: MP project-host order — head (name · 开放时间 · 主办 · 已售), relation entries, 售卖, 核销, 30天供给复核.
            hostHead
            if readOnly {
                if let participantsDestination {
                    MerchantInfoSec("merchant.content.hosting") {
                        NavigationLink { participantsDestination() } label: { MerchantInfoCardLink { Text("merchant.content.players") } }
                            .buttonStyle(CYLiquidPressStyle())
                            .accessibilityIdentifier("merchant.project.participants.read")
                    }
                }
            } else {
                // MP `.qa`: 俱乐部 / 商家 / 客户 / 二维码 / 更多 open the drawers; the old relation links live in 招商 / 客户.
                MerchantInfoQuickActionGrid(items: facts.hostQuickActions) { workspace.tap($0) }
            }
            // MP 售卖 `.metrics`: 已售份数 · 已招节点 · 合作俱乐部 (merchant host only).
            MerchantInfoSec("pp7.merchantInfo.sales", actionTitle: settleTitle, action: financeAction, carded: false) {
                MerchantInfoMetricCells(cells: salesCells)
            }
            // MP showVerify: 核销 (待核销 / 已核销) once the topic is on sale (lifecycle 3–6).
            if let lifecycle = value["topic"]["lifecycle"].integer, (3...6).contains(lifecycle) {
                MerchantInfoSec("pp7.merchantInfo.verify", actionTitle: ledgerTitle, action: ledgerAction, carded: false) {
                    MerchantInfoMetricCells(cells: [
                        .init(id: "verifyPending", title: "pp7.merchantInfo.verify.pending", value: number(max(0, hostPaidCount - hostArrivedCount))),
                        .init(id: "verifyDone", title: "pp7.merchantInfo.verify.done", value: number(hostArrivedCount)),
                    ])
                }
            }
            // MP 主题 `.tcard`: cover, name, structure, 打开剧情与玩法 (the existing topic guide read).
            MerchantInfoSec("pqm.merchantinfo.topic", carded: false) {
                let card = MerchantInfoTopicCard(name: value["topic"]["name"].text, structure: topicStructure, imageURL: facts.coverURL)
                if let id = routeTopicID, id > 0 {
                    NavigationLink { MerchantContentDocumentView(service: service, query: .chapters(topicID: id)) } label: { card }
                        .buttonStyle(CYLiquidPressStyle())
                        .accessibilityIdentifier("pqm.merchantinfo.topicCard")
                } else { card }
            }
            if !(value["topic"]["circleThemeCode"].text ?? "").isEmpty {
                // MP 30天供给复核: `.sec-action` review time, `.sec-empty` note, then two secondary buttons (no card).
                MerchantInfoSec("parityB.circle.review", trailing: value["topic"]["circleReviewedAt"].display.map { Text(verbatim: $0) }, carded: false) {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        Text("pp7.merchantInfo.circleReview.note")
                            .cyText(.caption)
                            .foregroundStyle(palette.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !readOnly, let topicID {
                            Button("parityB.circle.pick") { workspace.open(.circle) }
                                .buttonStyle(.cy(.secondary))
                                .accessibilityIdentifier("pqm.merchantinfo.circle.pick")
                            Button("pqm.merchantinfo.circle.confirmReviewed") { model.prepare(.reviewCircle(topicID: topicID, scope: "MERCHANT")) }
                                .buttonStyle(.cy(.secondary))
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("merchant.content.readField.circleReviewedAt")
                }
            }
            // MP 进度 (走查 v2 R04/R16): done / current / to-do steps; each current sub-item opens its drawer.
            let steps = facts.hostSteps
            if !steps.isEmpty {
                MerchantInfoProgressCard(title: "pqm.merchantinfo.progress",
                                         trailing: Text(facts.kindKey) + Text(verbatim: " · ") + Text("myProject.role.host"),
                                         items: steps, actionsEnabled: !readOnly, standalone: true) { workspace.open($0) }
            }
        }
        if value["join"].object != nil {
            // MP project-join (only when this account is not the host): hero, head, 未通过原因, 关系入口, 核销,
            // 承接的章节, 这一站玩什么, 主题, 进度.
            if value["host"].object == nil {
                MerchantInfoJoinSections(service: service, workspace: workspace, value: value, topicID: topicID, readOnly: readOnly)
            }
            // R7-PC-B2-2, MP merchantinfo.js:3092-3104: 联系主办 = `coop/contact {id: hostInviteId}` → the returned chat. It goes
            // through the reviewed coop preview (`coopFlowPreviewWrite` + `coopConversationDestination`), never a raw write.
            // MP `.contact-host`: a 96rpx white pill right under 进度.
            if !readOnly, let inviteID = value["join"]["hostInviteId"].integer ?? value["join"]["coopInvite"]["inviteId"].integer, inviteID > 0 {
                NavigationLink { CoopFlowRequestPreview(operation: .contact(inviteID: inviteID)) } label: {
                    Label("merchant.content.contactHost", systemImage: "message")
                        .cyText(.bodyCompact, weight: .semibold)
                        .foregroundStyle(palette.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: MerchantInfoPageMetrics.contactHeight)
                        .background(palette.bgElevated, in: Capsule(style: .continuous))
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(CYLiquidPressStyle())
                .accessibilityIdentifier("merchant.content.contactHost")
                .padding(.horizontal, MerchantInfoPageMetrics.pageX)
                .padding(.top, CYDS.Space.x3)
            }
            MerchantInfoSec("merchant.content.joining") {
                MerchantContentFields(value: value["join"]["registration"], names: ["addressName", "status", "auditStatus"], registrationStatus: true)
                if !readOnly {
                    NavigationLink { MerchantContentDocumentView(service: service, query: .registrations(filter: 0)) } label: {
                        MerchantInfoCardLink { Text("merchant.content.registrations") }
                    }
                    .buttonStyle(CYLiquidPressStyle())
                }
                // Source merchantinfo 更多 rows (这一站怎么接待 / 暂停接待) open game-node through the topic's sessions. With the MP
                // 更多 drawer on the page they live there; a host-and-join account (no join quick actions) keeps them here.
                if !readOnly, value["host"].object != nil, let topicID, let gameNodeDestination {
                    NavigationLink { gameNodeDestination(service, .entries(topicID: topicID, focusPause: false)) } label: {
                        MerchantInfoCardLink { MerchantGameNodeCopy.text("merchantGameNode.title") }
                    }
                    .buttonStyle(CYLiquidPressStyle())
                    .accessibilityIdentifier("merchant.content.gameNode.entries")
                    NavigationLink { gameNodeDestination(service, .entries(topicID: topicID, focusPause: true)) } label: {
                        MerchantInfoCardLink { MerchantGameNodeCopy.text("merchantGameNode.run.pause") }
                    }
                    .buttonStyle(CYLiquidPressStyle())
                    .accessibilityIdentifier("merchant.content.gameNode.pause")
                }
            }
            if value["host"].object == nil {
                MerchantInfoJoinPrepSections(workspace: workspace, value: value)
            }
        }
        if value["host"].object == nil && value["join"].object == nil {
            MerchantInfoSec { MerchantContentFields(value: value["topic"], names: ["name", "title", "city"]) }
            CYEmptyState(systemImage: "tray", "merchant.content.noWorkspace")
                .padding(.horizontal, MerchantInfoPageMetrics.pageX)
                .padding(.top, CYDS.Space.x6)
        }
        }
    }
    private func number(_ count: Int) -> String { LocaleDisplay.number(count, locale: locale) }
    /// MP project-host 售卖 metrics in MP order: 已售份数, 已招节点, then 合作俱乐部 for a merchant host.
    private var salesCells: [MerchantInfoMetricCell] {
        var cells: [MerchantInfoMetricCell] = [
            .init(id: "sold", title: "pp7.merchantInfo.sold", value: number(hostPaidCount)),
            .init(id: "nodeFilled", title: "pqm.merchantinfo.sales.nodesFilled",
                  value: number(max(0, value["host"]["recruit"]["nodeFilled"].integer ?? 0)),
                  identifier: "merchant.content.readField.nodeFilled"),
        ]
        if value["host"]["ownerType"].text != "club" {
            cells.append(.init(id: "clubs", title: "publisherPricing.partnerClub", value: number(value["host"]["clubs"].array?.count ?? 0)))
        }
        return cells
    }
    /// MP `topicStructure`: 城市定向 / 自由探索 · N 站.
    private var topicStructure: Text {
        let total = max(0, value["host"]["recruit"]["nodeTotal"].integer ?? 0)
        if total > 0 { return Text(facts.kindKey) + Text("pqm.merchantinfo.topic.stops \(total)") }
        return Text(facts.kindKey)
    }
    private var hostPaidCount: Int { value["host"]["players"]["paidCount"].integer ?? 0 }
    private var hostArrivedCount: Int { value["host"]["players"]["arrivedCount"].integer ?? 0 }
    /// pp7 (MP project-host `.head`): route name, 开放时间 (start – end or 开放时间待定) with the 主办 chip at the end of
    /// the line, then 已售 N 份. The status word sits on the hero (MP `.hero-status`); the name keeps the read-field id.
    @ViewBuilder private var hostHead: some View {
        let topic = value["topic"]
        let name = (topic["name"].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let chips: [Text] = hostPaidCount > 0 ? [Text("pp7.merchantInfo.soldCount \(hostPaidCount)")] : []
        MerchantInfoHeadLayout(chips: chips) {
            Group {
                if name.isEmpty { Text("pp7.merchantInfo.unnamedRoute") } else { Text(verbatim: name) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("merchant.content.field.name"))
            .accessibilityValue(name.isEmpty ? Text("pp7.merchantInfo.unnamedRoute") : Text(verbatim: name))
            .accessibilityIdentifier("merchant.content.readField.name")
        } meta: {
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                MerchantInfoMetaLabel(systemImage: "calendar",
                                      text: hostSchedule.map { Text(verbatim: $0) } ?? Text("pp7.merchantInfo.scheduleTBD"))
                Spacer(minLength: 0)
                MerchantInfoChip(text: Text("myProject.role.host"))
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("merchant.project.host.head")
        }
    }
    /// MP formatShortDate over topic startDate / endDate; nil when either is missing.
    private var hostSchedule: String? {
        guard let start = Self.chinaDay(value["topic"]["startDate"].text), let end = Self.chinaDay(value["topic"]["endDate"].text) else { return nil }
        let zone = TimeZone(secondsFromGMT: 8 * 3600)
        return appLocalized("pp7.merchantInfo.schedule \(LocaleDisplay.monthDay(start, locale: locale, timeZone: zone)) \(LocaleDisplay.monthDay(end, locale: locale, timeZone: zone))", locale: locale)
    }
    private static func chinaDay(_ raw: String?) -> Date? {
        guard let raw, raw.count >= 10 else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 8 * 3600)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: String(raw.prefix(10)))
    }
    /// MP project-host hostStatusText: lifecycle word (招募中 reads 已招满 when every city stop is taken), else the review status.
    private var hostStatusKey: String {
        let topic = value["topic"]
        let recruit = value["host"]["recruit"]
        let total = recruit["nodeTotal"].integer ?? 0
        let done = total > 0 && (recruit["nodeFilled"].integer ?? 0) >= total
        let freeExplore = topic["productType"].integer == 2
        if let lifecycle = topic["lifecycle"].integer, (0...7).contains(lifecycle) {
            if lifecycle == 1, done, !freeExplore { return "pp7.merchantInfo.status.full" }
            return "pp7.merchantInfo.status.lifecycle" + String(lifecycle)
        }
        if freeExplore { return "pp7.merchantInfo.status.unknown" }
        switch topic["status"].integer {
        case 1?: return done ? "pp7.merchantInfo.status.full" : "pp7.merchantInfo.status.lifecycle1"
        case 0?: return "pp7.merchantInfo.status.pending"
        case 2?: return "pp7.merchantInfo.status.rejected"
        default: return "pp7.merchantInfo.status.unknown"
        }
    }
    private var hostStatusTone: CYStatusTone {
        switch hostStatusKey {
        case "pp7.merchantInfo.status.rejected": return .danger
        case "pp7.merchantInfo.status.pending", "pp7.merchantInfo.status.lifecycle7", "pp7.merchantInfo.status.unknown": return .warning
        case "pp7.merchantInfo.status.lifecycle3", "pp7.merchantInfo.status.lifecycle4": return .success
        default: return .neutral
        }
    }
}
@MainActor struct MerchantContentStationView: View {
    let service: any MerchantContentServing
    let snapshot: MerchantContentSnapshot
    var body: some View {
        if let projection = try? MerchantStationProjection(snapshot.value) {
            MerchantContentFields(value: snapshot.value, names: ["status", "revision"])
            ForEach(Array(projection.stations.enumerated()), id: \.offset) { _, station in
                if let node = station["nodeId"].safeInteger {
                    VStack(alignment: .leading, spacing: CYSpacing.md) {
                        Text(verbatim: station["nodeName"].text ?? "—").cyText(.cardTitle)
                        MerchantContentFields(value: station, names: ["stationCode", "status", "merchantInstruction", "hiddenInfoReminder", "capacity", "serviceStartAt", "serviceEndAt", "pendingVerificationCount"])
                        if let prompt = station["playerTask"]["prompt"].text { Text(verbatim: prompt) }
                        ForEach(MerchantStationAction.allCases) { action in
                            if projection.allows(action, nodeID: node) {
                                NavigationLink { MerchantContentEditView(service: service, query: snapshot.query, kind: .station(nodeID: node, action: action)) } label: { Text(LocalizedStringKey("merchant.content." + action.rawValue)) }.accessibilityIdentifier("merchant.content." + action.rawValue)
                            }
                        }
                        if projection.allowsLiveCode(nodeID: node) {
                            NavigationLink("merchant.content.liveCode") { MerchantContentDocumentView(service: service, query: .liveCode(activityID: projection.activityID, nodeID: node)) }
                        }
                        if station["recap"]["contentPolicy"].text == "NO_PUBLIC_CONTENT" {
                            MerchantContentFields(value: station["recap"], names: ["arrivedPlayers", "submissionCount", "approvedCount", "rejectedCount", "recordedCount", "normalCompletedCount", "fallbackCompletedCount", "pauseEventCount"])
                        }
                    }.cyDomainCard()
                }
            }
        }
    }
}
struct MerchantContentCodeView: View {
    let snapshot: MerchantContentSnapshot
        var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let ttl = snapshot.value["ttlMs"].integer
            let expired = ttl.map { context.date.timeIntervalSince(snapshot.observedAt) * 1000 >= Double($0) } ?? false
            if expired { Text("merchant.content.codeExpired").accessibilityIdentifier("merchant.content.codeExpired") }
            else {
                MerchantContentFields(value: snapshot.value, names: ["nodeName", "code"])
                Text(LocalizedStringKey(snapshot.query.key == "liveCode" ? "merchant.content.liveCodeWarning" : "merchant.content.posterWarning")).font(.footnote)
            }
        }
    }
}
@MainActor struct MerchantContentReviewView: View {
    @ObservedObject var model: MerchantContentViewModel
    let review: MerchantContentReview
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(LocalizedStringKey("merchant.content." + review.command.key)).font(.headline)
                    if let availability = review.command.registrationAvailability {
                        MerchantRegistrationAvailabilityReview(source: .init(review.baseline.value), replacement: availability)
                    }
                    if case .cancelClaim(let poiID) = review.command,
                       let target = MerchantCityClaimWithdrawal(poiID: poiID, snapshot: review.baseline) {
                        if let name = target.name, !name.isEmpty { Text(verbatim: name) }
                        Text("merchant.cityClaim.withdrawConsequence")
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("merchant.cityClaim.reviewNotice")
                    }
                    if case .respondChapterInvitation(_, let accepted, _, _) = review.command {
                        ForEach(MerchantChapterInvitation.impactKeys(accepted: accepted), id: \.self) { key in
                            Text(LocalizedStringKey(key)).fixedSize(horizontal: false, vertical: true)
                        }.accessibilityIdentifier("merchantChapterInvitation.reviewNotice")
                    }
                    if case .revokeInvitation = review.command {
                        // MP danger-actions `merchant.chapterInvitation.revoke`.
                        Text("merchant.content.revokeInvitation.consequence.accept").fixedSize(horizontal: false, vertical: true)
                        Text("merchant.content.revokeInvitation.consequence.irreversible").fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("merchant.content.revokeInvitation.reviewNotice")
                    }
                    if case .station(let command) = review.command, command.pausesWithoutFallback {
                        Label("merchant.stationPause.reviewTitle", systemImage: "exclamationmark.triangle")
                        Text("merchant.stationPause.noFallbackConsequence")
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("merchant.stationPause.reviewNotice")
                    }
                }
                Section {
                    Button("merchant.content.confirm") { Task { await model.confirm(review); dismiss() } }
                        .frame(maxWidth: .infinity)
                        .buttonStyle(.cy(.primary))
                        .listRowBackground(Color.clear)
                        .disabled(model.coordinator.busy || !model.coordinator.service.permits(review.command))
                        .accessibilityIdentifier("merchant.content.confirm")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.cancel") { model.cancel(); dismiss() }.accessibilityIdentifier("merchant.content.review.cancel")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(model.coordinator.busy)
    }
}

private struct MerchantContentSupplyDestinationKey: EnvironmentKey {
    static let defaultValue: (@MainActor (MerchantContentSupplyContext) -> AnyView)? = nil
}
extension EnvironmentValues {
    /// Integrator supplies Cooperation's own view; this module never submits a supply mutation.
    var merchantContentSupplyDestination: (@MainActor (MerchantContentSupplyContext) -> AnyView)? {
        get { self[MerchantContentSupplyDestinationKey.self] }
        set { self[MerchantContentSupplyDestinationKey.self] = newValue }
    }
    var merchantOfferWithdrawalDestination: (@MainActor (MerchantContentSupplyContext) -> AnyView)? {
        get { self[MerchantOfferWithdrawalDestinationKey.self] }
        set { self[MerchantOfferWithdrawalDestinationKey.self] = newValue }
    }
    var merchantChapterReplacementContext: MerchantChapterReplacementHostContext? {
        get { self[MerchantChapterReplacementContextKey.self] }
        set { self[MerchantChapterReplacementContextKey.self] = newValue }
    }
}
private struct MerchantOfferWithdrawalDestinationKey: EnvironmentKey {
    static let defaultValue: (@MainActor (MerchantContentSupplyContext) -> AnyView)? = nil
}
private struct MerchantChapterReplacementContextKey: EnvironmentKey {
    static let defaultValue: MerchantChapterReplacementHostContext? = nil
}
/// Host-supplied C9 composition. The environment default stays nil. A mounted
/// host passes a per-topic proof loader and builds effects only from that proof.
/// Coordinates stay nil when location was refused; candidate lookup still runs.
@MainActor struct MerchantChapterReplacementHostContext {
    let makeEffects: (ChapterReplacementInvitationPublisherProof?) -> ChapterReplacementInvitationEffects?
    let actorAccountID: Int
    let scope: ChapterReplacementInvitationScope
    let merchantAccess: MerchantAccess?
    /// Fresh `api/topic/info-to-user` proof for one topic. Nil means fail closed.
    let loadPublisherProof: (Int) async -> ChapterReplacementInvitationPublisherProof?
    /// Nil when location was refused. Candidate lookup still runs without coordinates.
    let coordinates: ChapterReplacementInvitationCoordinates?
}
@MainActor private struct MerchantContentRecruitSupplyView: View {
    let service: any MerchantContentServing
    let topicID: Int
    let chapters: [MerchantContentValue]
    @Environment(\.merchantContentSupplyDestination) private var destination
    @Environment(\.merchantOfferWithdrawalDestination) private var withdrawalDestination
    @State private var snapshot: MerchantContentSnapshot?
    @State private var error = false
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            Text("merchant.content.actualSupply").cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
            if let snapshot, snapshot.scope == service.scope {
                ForEach(Array(snapshot.rows.filter { $0["topicId"].integer == topicID }.enumerated()), id: \.offset) { _, row in
                    if let context = try? MerchantContentSupplyContext(application: row, recruitmentChapters: chapters) {
                        VStack(alignment: .leading, spacing: CYSpacing.s2_5) {
                            Text(verbatim: row["chapterName"].text ?? "—")
                            Text(LocalizedStringKey(!context.offerStateKnown ? "merchant.content.supplyUnknown" : context.offerActive ? "merchant.content.supplyActive" : "merchant.content.supplyInactive"))
                            if let id = context.offerID { LabeledContent("merchant.content.field.offerId", value: String(id)) }
                            if let term = context.termsMode { LabeledContent("merchant.content.field.termsMode", value: term) }
                            if (context.canEnroll || context.canReconfirmOrPause), let destination {
                                NavigationLink { destination(context) } label: { Text("merchant.content.manageSupply") }
                            } else if !context.offerActive && context.termsMode == nil {
                                Text("merchant.content.supplyTermsUnknown").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                            }
                            if context.offerActive, context.offerID != nil, let withdrawalDestination {
                                NavigationLink { withdrawalDestination(context) } label: { Text("merchant.offerWithdrawal.title") }
                                    .accessibilityIdentifier("merchant.offerWithdrawal.open")
                            }
                        }
                    }
                }
            } else if error { Text("merchant.content.supplyLoadFailed").cyText(.meta).foregroundStyle(CYColor.dangerText) }
            else { ProgressView() }
            Text("merchant.content.supplyBoundary").cyText(.caption).foregroundStyle(CYColor.textSecondary)
        }.task(id: service.scope) {
            let captured = service.scope; snapshot = nil; error = false
            do { let result = try await service.load(.applications); guard !Task.isCancelled, captured == service.scope else { return }; snapshot = result }
            catch { if !Task.isCancelled, captured == service.scope { self.error = true } }
        }
    }
}
/// vf 12-11: the MP overlay `cy-nav-bar` over the merchantinfo hero carries no title (iOS 18+; earlier keeps it).
private struct MerchantInfoHiddenBarTitle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.toolbar(removing: .title)
        } else {
            content
        }
    }
}
