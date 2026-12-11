import SwiftUI

@MainActor struct CooperationBrowserView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @QuestifyReduceMotion private var reduceMotion
    let reader: any CooperationReading
    var onClose:(()->Void)? = nil
    var peerReader: (any CoopFlowReading)? = nil
    /// Source `?scope=MERCHANT`; forwarded to the chapter owner leg and the new-invitation route.
    var operationScope: String? = nil
    /// Existing public topic screen. Nil keeps the topic reference and does not navigate.
    var topicDestination: ((Int) -> AnyView)? = nil
    @State private var direction: CooperationDirection
    /// MC8-30-1 (coop/list index.js:163-172): `?topicId=` seeds the 只看「X」的协作 filter once the inbox loads.
    private let initialTopicID: Int?
    @State private var seededInitialTopic = false
    /// Parity coop/list P1: false when pushed onto an existing stack (no nested NavigationStack / double bar).
    private let embedsNavigationStack: Bool
    init(reader: any CooperationReading, onClose: (() -> Void)? = nil, peerReader: (any CoopFlowReading)? = nil,
         operationScope: String? = nil, initialDirection: CooperationDirection = .received,
         topicDestination: ((Int) -> AnyView)? = nil, embedsNavigationStack: Bool = true, initialTopicID: Int? = nil) {
        self.initialTopicID = initialTopicID
        self.reader = reader; self.onClose = onClose; self.peerReader = peerReader; self.operationScope = operationScope
        self.topicDestination = topicDestination; self.embedsNavigationStack = embedsNavigationStack
        _direction = State(initialValue: initialDirection)
    }
    @State private var topicFilter: CooperationInboxTopicFilter?
    /// Parity coop/list P0: the row's two-button `inv-acts` open the reviewed submit page (X1) as a sheet.
    @State private var rowAction: CoopListRowAction?
    @State private var composingInvite = false
    /// MP coop/list wxml:84-87 `.inv-acts`: a pending received card answers in place (拒绝 / 接受合作) through the
    /// same reviewed handle editor as the detail page.
    @State private var listHandle: CoopListHandle?
    /// MC8-30-4 / MC8-30-5: 回邀约 / 发邀约 open the new-invitation page with the recipient and topic fixed.
    @State private var invitePreset: CoopListInvitePreset?
    @Environment(\.cooperationTopicNearbyDestination) private var topicNearbyDestination
    private var selectedTopicID: Int? {
        guard reader.isConfigured, reader.isAuthenticated else { return nil }
        return topicFilter?.selectedTopic(owner: ObjectIdentifier(reader), scope: reader.scope)
    }
    var body: some View {
        Group {
            if embedsNavigationStack { NavigationStack { page } } else { page }
        }
        .id(CooperationProjectNavigationHost(scope: reader.scope, authenticated: reader.isAuthenticated, reader: ObjectIdentifier(reader)))
    }
    private var page: some View {
            CooperationReadScreen(reader: reader, resource: "inbox.\(direction.rawValue)", operation: { try await reader.inbox(direction: direction, scope: operationScope) }) { snapshot in
                let listPage = CoopListPageCoordinator.project(direction: direction, canRead: reader.isConfigured && reader.isAuthenticated,
                                                               inbox: .success(snapshot), canComposeInvite: peerReader != nil, canReadFlowLegs: peerReader != nil)
                Section {
                    Picker("cooperation.direction", selection: $direction) {
                        Text("cooperation.received").tag(CooperationDirection.received)
                        Text("cooperation.sent").tag(CooperationDirection.sent)
                    }
                    .cyAdaptiveSegmented()
                    .cyHaptic(.selection, trigger: direction)
                    .accessibilityIdentifier("cooperation.direction")
                    // vf 12-11: MP `cy-tabs variant=fill wide` sits on the page ground under the title, not in a card.
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
                Section {
                    NavigationLink {
                        CooperationPoolView(reader: reader)
                            .cyPushedChrome(domain: .merchant)
                    } label: {
                        CYListRow("cooperation.pool.title", trailing: .none) { CYRowIcon(systemImage: "rectangle.stack") }
                    }
                    .accessibilityIdentifier("cooperation.pool.open")
                    // MP coop/list wxml:178,262: 去发起邀请 is only the empty state's action (no standing row).
                }
                topicFilterSection(snapshot)
                    .onAppear { seedInitialTopic(snapshot) }
                if let peerReader {
                    CoopChapterApplicationSection(reader: peerReader, direction: direction, operationScope: operationScope,
                                                  topicDestination: topicDestination)
                }
                if snapshot.isPartial {
                    Label("cooperation.partial", systemImage: "exclamationmark.triangle")
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYColor.warningText)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("cooperation.partial")
                        .coopListInlineState()
                }
                // MP coop/list wxml order: chapter records → invites → applications → registrations → official → one empty state.
                if !inboxAllEmpty(snapshot) {
                invitationSection(snapshot.invitations, direction: snapshot.direction)
                    .accessibilityValue(Text(verbatim: listPage.invitationCountText))
                applicationSection(snapshot.applications, direction: snapshot.direction, sentInvites: { () -> [CooperationInvite] in if case .content(let list) = snapshot.invitations { return list.sent }; return [] }())
                    .accessibilityValue(Text(verbatim: listPage.applicationCountText))
                if let registrations = snapshot.registrations { registrationSection(registrations) }
                }
                if direction == .received, let peerReader { CoopOfficialInviteSection(reader: peerReader) }
                if inboxAllEmpty(snapshot) {
                    // MC8-30-11 (wxml:178,262): one empty state for the whole box instead of one per section, last like the MP.
                    Section {
                        CYEmptyState(systemImage: "tray", direction == .received ? "merchantCoop.list.allEmpty.received" : "merchantCoop.list.allEmpty.sent",
                                     actionTitle: peerReader != nil && listPage.showsNewInvite ? "merchantCoop.list.allEmpty.compose" : nil,
                                     actionIdentifier: "cooperation.list.allEmpty.compose",
                                     action: { composingInvite = true })
                            .listRowBackground(Color.clear)
                            .accessibilityIdentifier("cooperation.list.allEmpty")
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                }
                Section { CooperationReadOnlyNotice() }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                CYHeroHeader("cooperation.title")
                    .padding(.horizontal, CYSpacing.pageHorizontal)
                    .padding(.top, CYSpacing.sm)
                    .padding(.bottom, CYSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CYColor.bgPage)
            }
            .cyHeroScreen()
            // vf 12-11: MP coop/list page is flat `--cy-bg-page` (the merchant domain ground) with white `.inv`
            // cards 12 pt apart: hide the system grouped background so `cyDomainScreen(.merchant)` shows through.
            .scrollContentBackground(.hidden)
            .listSectionSpacing(.compact)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: direction)
            .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: selectedTopicID)
            .environment(\.cooperationListIssues, true)
            .cyDomainScreen(.merchant)
            .onChange(of: reader.scope) { _, _ in topicFilter = nil }
            .onChange(of: ObjectIdentifier(reader)) { _, _ in topicFilter = nil }
            .onChange(of: reader.isAuthenticated) { _, _ in topicFilter = nil }
            .toolbar { if let onClose { ToolbarItem(placement:.cancellationAction) { Button("action.close",action:onClose) } } }
            .navigationDestination(isPresented: Binding(get: { invitePreset != nil }, set: { if !$0 { invitePreset = nil } })) {
                if let peerReader, let invitePreset {
                    CoopFlowNewInvitationView(reader: peerReader, operationScope: operationScope,
                                              lockedTarget: invitePreset.target, initialTopicID: invitePreset.topicID)
                        .cyPushedChrome(domain: .merchant)
                        .environment(\.coopInviteSent, { direction = .sent; self.invitePreset = nil })
                }
            }
            .navigationDestination(isPresented: $composingInvite) {
                if let peerReader {
                    CoopFlowNewInvitationView(reader: peerReader, operationScope: operationScope)
                        .cyPushedChrome(domain: .merchant)
                        .environment(\.coopInviteSent, { direction = .sent; composingInvite = false })
                }
            }
            .navigationDestination(item: $listHandle) { item in
                CoopFlowHandleEditor(inviteID: item.inviteID, action: item.action, currentStatus: 0,
                                     supplyStationID: item.stationID, supplyStationName: item.stationName,
                                     flowReader: item.stationID == nil ? nil : peerReader)
                    .cyPushedChrome(domain: .merchant)
            }
            .cySheet(item: $rowAction) { action in
                Group {
                    NavigationStack { CoopFlowRequestPreview(operation: action.operation) }
                }
                .presentationDetents([.large]).presentationDragIndicator(.visible)
            }
    }
    /// MC8-30-11: every inbox section loaded and empty, with no topic filter. Failures keep their own sections.
    private func inboxAllEmpty(_ inbox: CooperationInbox) -> Bool {
        guard selectedTopicID == nil, case .content(let invites) = inbox.invitations, invites.rows(inbox.direction).isEmpty,
              case .content(let applications) = inbox.applications, applications.isEmpty else { return false }
        guard let registrations = inbox.registrations else { return true }
        if case .content(let page) = registrations { return page.rows.isEmpty }
        return false
    }
    /// Applies the deep-link topic once, only when that topic is among the loaded inbox's options.
    private func seedInitialTopic(_ inbox: CooperationInbox) {
        guard !seededInitialTopic, let initialTopicID, topicFilter == nil,
              reader.isConfigured, reader.isAuthenticated else { return }
        seededInitialTopic = true
        topicFilter = CooperationInboxTopicFilter(topicID: initialTopicID, inbox: inbox, owner: ObjectIdentifier(reader), scope: reader.scope)
    }
    @ViewBuilder private func topicFilterSection(_ inbox: CooperationInbox) -> some View {
        let owner = ObjectIdentifier(reader)
        let scope = reader.scope
        let selected = selectedTopicID
        let options = CooperationInboxTopicFilter.options(in: inbox)
        if !options.isEmpty || selected != nil {
            Section("cooperation.topicFilter.title") {
                Picker("cooperation.topicFilter.choose", selection: Binding(
                    get: { selectedTopicID ?? 0 },
                    set: { id in
                        guard reader.isConfigured, reader.isAuthenticated,
                              ObjectIdentifier(reader) == owner, reader.scope == scope else { return }
                        if id == 0 { topicFilter = nil }
                        else if let next = CooperationInboxTopicFilter(topicID: id, inbox: inbox, owner: owner, scope: scope) { topicFilter = next }
                    })) {
                    Text("cooperation.topicFilter.all").tag(0)
                    ForEach(options) { option in
                        if let name = option.name { Text(verbatim: name).tag(option.id) }
                        else { Text(verbatim: "#" + String(option.id)).tag(option.id) }
                    }
                    if let selected, !options.contains(where: { $0.id == selected }) {
                        Text(verbatim: "#" + String(selected)).tag(selected)
                    }
                }.pickerStyle(.menu).accessibilityIdentifier("cooperation.topicFilter.choose")
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHint(Text("cooperation.topicFilter.loadedOnly"))
                if selected != nil {
                    Button("cooperation.topicFilter.clear") {
                        guard ObjectIdentifier(reader) == owner, reader.scope == scope else { return }
                        topicFilter = nil
                    }
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .accessibilityIdentifier("cooperation.topicFilter.clear")
                }
            }
        }
    }
    /// One row at standard sizes; at accessibility sizes the same views stack leading (same order), so status chips and
    /// the 拒绝 / 接受合作 pair never squeeze or clip (a11y-dt r3).
    private func axStack<Content: View>(alignment: VerticalAlignment, @ViewBuilder content: () -> Content) -> some View {
        let layout: AnyLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: CYSpacing.sm))
        return layout { content() }
    }

    @ViewBuilder private func invitationSection(_ state: CooperationSection<CooperationInvites>, direction: CooperationDirection) -> some View {
        // vf 12-11: MP coop/list has no section headers; every invite is its own `.inv` card (12 pt apart in one Section).
        Section {
            switch state {
            case .failure(let issue): CooperationIssueView(issue: issue)
            case .content(let list):
                let rows = CooperationInboxTopicFilter.visibleRows(list.rows(direction), topicID: selectedTopicID, topic: { $0.topicId })
                if rows.isEmpty {
                    CYEmptyState(systemImage: "tray", selectedTopicID == nil ? "cooperation.invitations.empty" : "cooperation.topicFilter.empty")
                        .listRowBackground(Color.clear)
                }
                // Ordinal identities preserve duplicate server IDs without merging unrelated entries.
                ForEach(rows, id: \.offset) { index, row in
                    let dim: Bool = (row.status ?? 0) >= 3
                    let footer = CooperationInvitePresentation(invite: row, direction: direction).footer
                    let decides: Bool = { if direction == .received, case .decide = footer { return true }; return false }()
                    let withdraws: Bool = { if direction == .sent, case .withdraw = footer { return true }; return false }()
                    let invitesOthers: Bool = direction == .sent && row.status == 2 && !row.legacyReadonly && (row.topicId ?? 0) > 0 && topicNearbyDestination != nil
                  // Optional action rows in MP order: 拒绝/接受, 查看合作, 退款, 撤回, 再邀别人.
                    let acts: [Bool] = [decides, row.status == 1 && !row.legacyReadonly, row.depositRefundPending && !row.legacyReadonly, withdraws, invitesOthers]
                    NavigationLink {
                        inviteDetail(row, direction: direction)
                    } label: {
                        // MP `.inv` (wxml:77-102): row 1 badge + 来自/发给 X, row 2 100×72 cover + date / title / sub,
                        // then terms, station, contact, deposit strip and message — gap 16 between rows.
                        VStack(alignment: .leading, spacing: CoopInvMetric.rowGap) {
                            let view = CooperationInvitePresentation(invite: row, direction: direction)
                            axStack(alignment: .center) {
                                CooperationStatus(key: row.statusKey, symbol: row.status == 0 ? "clock" : row.status == 1 ? "checkmark.circle" : row.status == 2 ? "xmark.circle" : "circle")
                                    .cyTextSwap(value: row.statusKey)
                                    .fixedSize(horizontal: true, vertical: false)
                                Spacer(minLength: 0)
                                HStack(spacing: CYSpacing.xs) {
                                    Text(LocalizedStringKey(direction == .received ? "cooperation.detail.from" : "cooperation.detail.to"))
                                    CooperationName(name: row.partner?.name).truncationMode(.tail)
                                }
                                .cyText(.caption, weight: .medium)
                                .foregroundStyle(CYColor.textTertiary)
                                .multilineTextAlignment(.trailing)
                            }
                            HStack(alignment: .center, spacing: CoopInvMetric.mainGap) {
                                CoopInvCover(url: TemplateBrowserPort.coverURL(row.coverURL))
                                VStack(alignment: .leading, spacing: CoopInvMetric.infoGap) {
                                    // MP `.inv-date` = topicStartDate (dateOf → first 10 characters).
                                    if let date = coopInvDate(row.topicStartDate) {
                                        Text(verbatim: date).cyText(.caption, weight: .medium).foregroundStyle(CYColor.textTertiary).monospacedDigit()
                                    }
                                    CooperationName(name: row.topicName)
                                        .cyText(.cardTitle)
                                        .foregroundStyle(CYColor.textPrimary)
                                        .truncationMode(.tail)
                                    // MP `.inv-sub`: typeText · countdown (pending only).
                                    HStack(spacing: CYSpacing.xs) {
                                        CooperationInvitePartyText(view: view)
                                        if let countdown = CoopInviteCountdown.value(status: row.status, expire: row.expireTime) {
                                            Text(verbatim: "·")
                                            CoopInviteCountdownText(value: countdown)
                                                .foregroundStyle(countdown == .expired ? CYColor.warningText : CYColor.textTertiary)
                                        }
                                    }
                                    .cyText(.caption, weight: .medium)
                                    .foregroundStyle(CYColor.textTertiary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            CooperationInviteCardDetails(view: view, showsHeadline: false)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                    }.accessibilityIdentifier("cooperation.invite.\(direction.rawValue).\(row.id).\(index)")
                    .questifyHidesLinkIndicator()
                    .coopListCardRow(dim: dim, piece: .content(before: acts), gap: CoopInvMetric.cardGap)
                    .contextMenu {
                        // MC7-30-5: MP `copyPartnerPhone` on a card whose contact is released. Local-only, expiring copy.
                        if case .visible = CooperationInvitePresentation(invite: row, direction: direction).contact,
                           let phone = row.partner?.phone?.trimmingCharacters(in: .whitespacesAndNewlines), !phone.isEmpty {
                            Button { LocalPasteboard.copy(phone) } label: { Label("merchantCoop.list.copyPhone", systemImage: "doc.on.doc") }
                                .accessibilityIdentifier("cooperation.invite.copyPhone.\(row.id)")
                        }
                    }
                    .accessibilityAction(named: Text("merchantCoop.list.copyPhone")) {
                        if case .visible = CooperationInvitePresentation(invite: row, direction: direction).contact,
                           let phone = row.partner?.phone?.trimmingCharacters(in: .whitespacesAndNewlines), !phone.isEmpty { LocalPasteboard.copy(phone) }
                    }
                    if direction == .received, case .decide = CooperationInvitePresentation(invite: row, direction: direction).footer {
                        // MP wxml:107-110 `.inv-acts`: 拒绝 (secondary) then 接受合作 (the card's one solid action), right-aligned gap 8.
                        axStack(alignment: .center) {
                            Button { listHandle = CoopListHandle(row: row, action: .reject) } label: { CoopInvButtonLabel(title: "cooperation.detail.reject") }
                                .buttonStyle(.cyPressable)
                                .accessibilityIdentifier("cooperation.invite.received.reject.\(row.id).\(index)")
                            Button { listHandle = CoopListHandle(row: row, action: .accept) } label: { CoopInvButtonLabel(title: "cooperation.detail.accept", primary: true) }
                                .buttonStyle(.cyPressable)
                                .accessibilityIdentifier("cooperation.invite.received.accept.\(row.id).\(index)")
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .coopListCardRow(dim: dim, piece: .action(0, of: acts), gap: CoopInvMetric.cardGap)
                    }
                    if row.status == 1, !row.legacyReadonly {
                        // MP wxml:115-118 (收到的) and 251-254 (我发出的): an accepted card offers 查看合作 (secondary) inside the card.
                        // 缴纳保证金 stays out: the app has no deposit payment path (the owed strip is on the card).
                        NavigationLink {
                            inviteDetail(row, direction: direction)
                        } label: {
                            CoopInvButtonLabel(title: "mpr3.coop.list.viewCooperation")
                        }
                        .buttonStyle(.cyPressable)
                        .questifyHidesLinkIndicator()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .accessibilityIdentifier("cooperation.invite.\(direction.rawValue).view.\(row.id).\(index)")
                        .coopListCardRow(dim: dim, piece: .action(1, of: acts), gap: CoopInvMetric.cardGap)
                    }
                    if row.depositRefundPending, !row.legacyReadonly {
                        // MP wxml:120-122 / 256-258 重试保证金退款: the app has no refund route, so the card states the pending refund.
                        Label("cooperation.refundPending", systemImage: "clock")
                            .cyText(.caption, weight: .medium).foregroundStyle(CYColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .accessibilityIdentifier("cooperation.invite.refundPending.\(row.id).\(index)")
                            .coopListCardRow(dim: dim, piece: .action(2, of: acts), gap: CoopInvMetric.cardGap)
                    }
                    if direction == .sent, case .withdraw = CooperationInvitePresentation(invite: row, direction: direction).footer {
                        // MP wxml:243-245: a pending sent card offers 撤回邀约 (secondary only).
                        Button { listHandle = CoopListHandle(row: row, action: .cancel) } label: { CoopInvButtonLabel(title: "cooperation.detail.withdraw") }
                            .buttonStyle(.cyPressable)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .accessibilityIdentifier("cooperation.invite.sent.withdraw.\(row.id).\(index)")
                            .coopListCardRow(dim: dim, piece: .action(3, of: acts), gap: CoopInvMetric.cardGap)
                    }
                    // MC8-30-6 (wxml:246-248 `goInviteOthers`): a declined sent invite offers 再邀别人 → 找商家 for that topic.
                    if direction == .sent, row.status == 2, !row.legacyReadonly, let topic = row.topicId, topic > 0, let topicNearbyDestination {
                        NavigationLink {
                            // MP coop/list/index.js:820 carries `&scope=MERCHANT` from the merchant operating view.
                            topicNearbyDestination(CoopNearbyTopicContext(topicID: topic, topicName: row.topicName ?? "", merchantScope: operationScope == "MERCHANT"))
                        } label: {
                            CoopInvButtonLabel(title: "merchantCoop.list.inviteOthers")
                        }
                        .buttonStyle(.cyPressable)
                        .questifyHidesLinkIndicator()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .accessibilityIdentifier("cooperation.invite.inviteOthers.\(row.id).\(index)")
                        .coopListCardRow(dim: dim, piece: .action(4, of: acts), gap: CoopInvMetric.cardGap)
                    }
                }
            }
        }
    }
    /// One destination for the card and its 查看合作 button (MP `goInviteDetail` with the current box).
    private func inviteDetail(_ row: CooperationInvite, direction: CooperationDirection) -> some View {
        CooperationInviteDetailView(key: CooperationInviteKey(id: row.id, direction: direction), reader: reader, peerReader: peerReader)
            .environment(\.cooperationProjectDestination, topicDestination)
    }
    @ViewBuilder private func applicationSection(_ state: CooperationSection<[CooperationApplication]>, direction: CooperationDirection, sentInvites: [CooperationInvite] = []) -> some View {
        // vf 12-11: MP receivedApplies / sentApplies (wxml:124-147, 260-281) — one `.inv` card per application, no header.
        Section {
            switch state {
            case .failure(let issue): CooperationIssueView(issue: issue)
            case .content(let rows):
                let visible = CooperationInboxTopicFilter.visibleRows(rows, topicID: selectedTopicID, topic: { $0.topicId })
                if visible.isEmpty {
                    CYEmptyState(systemImage: "tray", selectedTopicID == nil ? "cooperation.applications.empty" : "cooperation.topicFilter.empty")
                        .listRowBackground(Color.clear)
                }
                ForEach(visible, id: \.offset) { _, row in
                    let replied = direction == .received ? CooperationRepliedApplication(application: row, sent: sentInvites) : nil
                  // MP `.is-dim`: a sent application the merchant declined (1) or the club withdrew (2).
                    let dim: Bool = direction == .sent && (row.status == 1 || row.status == 2)
                    let pending: Bool = peerReader != nil && row.status == 0
                  // Optional rows in order: 候选 link, 拒绝/回邀约 or 撤回申请, 去收到的确认, 查看合作详情.
                    let acts: [Bool] = [direction == .received && row.topicId > 0,
                                pending && (direction == .received || (row.withdrawAllowed && row.clubId != nil)),
                                direction == .sent && row.status == 3, replied?.linkedInviteID != nil]
                    VStack(alignment: .leading, spacing: CoopInvMetric.rowGap) {
                        // MP `.inv-top`: APPLY_STATUS badge, then 来自 {俱乐部} / 发给 {商家} on the right.
                        axStack(alignment: .center) {
                            CooperationStatus(key: replied?.statusKey ?? row.statusKey,
                                              symbol: row.status == 0 ? "clock" : row.status == 1 ? "xmark.circle" : row.status == 3 ? "checkmark.circle" : "circle")
                                .cyTextSwap(value: replied?.statusKey ?? row.statusKey)
                                .fixedSize(horizontal: true, vertical: false)
                            Spacer(minLength: 0)
                            if let peer = (direction == .received ? row.clubName : row.merchantNick)?.trimmingCharacters(in: .whitespacesAndNewlines), !peer.isEmpty {
                                HStack(spacing: CYSpacing.xs) {
                                    Text(LocalizedStringKey(direction == .received ? "cooperation.detail.from" : "cooperation.detail.to"))
                                    Text(verbatim: peer).truncationMode(.tail)
                                }
                                .cyText(.caption, weight: .medium)
                                .foregroundStyle(CYColor.textTertiary)
                                .multilineTextAlignment(.trailing)
                            }
                        }
                        // MP `.inv-main`: empty 100×72 cover box, start date, topic title, 俱乐部申请带队 / 申请带队 · 俱乐部.
                        HStack(alignment: .center, spacing: CoopInvMetric.mainGap) {
                            CoopInvCover(url: nil)
                            VStack(alignment: .leading, spacing: CoopInvMetric.infoGap) {
                                if let date = coopInvDate(row.startDate) {
                                    Text(verbatim: date).cyText(.caption, weight: .medium).foregroundStyle(CYColor.textTertiary).monospacedDigit()
                                }
                                CooperationName(name: row.topicName, fallback: "cooperation.unnamedTopic")
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYColor.textPrimary)
                                    .truncationMode(.tail)
                                Group {
                                    if direction == .received { Text("vfo.coop.list.apply.subReceived") }
                                    else if let club = row.clubName?.trimmingCharacters(in: .whitespacesAndNewlines), !club.isEmpty { Text("vfo.coop.list.apply.subSent \(club)") }
                                    else { Text("vfo.coop.list.apply.subSentPlain") }
                                }
                                .cyText(.caption, weight: .medium)
                                .foregroundStyle(CYColor.textTertiary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        // MP `.inv-terms`: 留言：{message}, else the intent line.
                        Group {
                            if let message = row.message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
                                Text("vfo.coop.list.apply.message \(message)")
                            } else { Text("cooperation.application.intent") }
                        }
                        .cyText(.caption, weight: .medium)
                        .foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isStaticText)
                    .coopListCardRow(dim: dim, piece: .content(before: acts), gap: CoopInvMetric.cardGap)
                    if direction == .received, row.topicId > 0 {
                        CooperationCandidateLink(topicID: row.topicId, reader: reader)
                            .questifyHidesLinkIndicator()
                            .cyText(.caption, weight: .medium)
                            .foregroundStyle(CYColor.textSecondary)
                            .coopListCardRow(dim: dim, piece: .action(0, of: acts), gap: CoopInvMetric.cardGap)
                    }
                    // MP inv-acts: received + pending → 拒绝 + 回邀约; sent + pending → 撤回申请 (pool/withdraw).
                    if peerReader != nil, row.status == 0 {
                        if direction == .received {
                            axStack(alignment: .center) {
                                CoopListRowActions(secondary: ("cooperation.list.apply.decline", .decline(applyID: row.applyId, scope: row.scope)),
                                                   primary: nil, identifier: "cooperation.list.apply.\(row.applyId)") { rowAction = .init(operation: $0) }
                                // MC8-30-4 (wxml:142 `replyApplyInvite`): 回邀约 = a formal invite with terms to that club.
                                if let club = row.clubId, club > 0 {
                                    Button {
                                        invitePreset = .init(target: CoopInviteLockedTarget(type: CoopFlowTargetKind.club.rawValue, toID: club, name: row.clubName ?? ""),
                                                             topicID: row.topicId)
                                    } label: { CoopInvButtonLabel(title: "merchantCoop.list.apply.replyInvite", primary: true) }
                                    .buttonStyle(.cyPressable)
                                    .accessibilityIdentifier("cooperation.list.apply.replyInvite.\(row.applyId)")
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .coopListCardRow(dim: dim, piece: .action(1, of: acts), gap: CoopInvMetric.cardGap)
                        } else if row.withdrawAllowed, let club = row.clubId {
                            // MP wave2 withdrawApply sends {topicId, clubId}; a row without its club cannot be withdrawn.
                            CoopListRowActions(secondary: ("cooperation.list.apply.withdraw", .withdraw(topicID: row.topicId, clubID: club)),
                                               primary: nil, identifier: "cooperation.list.withdraw.\(row.topicId).\(club)") { rowAction = .init(operation: $0) }
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .coopListCardRow(dim: dim, piece: .action(1, of: acts), gap: CoopInvMetric.cardGap)
                        }
                    }
                    // MC7-30-12 (MP coop/list wxml:278-280): the club answered this application with an invite (status 3),
                    // which lands in 收到的 — one tap switches the segment there.
                    if direction == .sent, row.status == 3 {
                        Button { self.direction = .received } label: {
                            CoopInvButtonLabel(title: "merchantCoop.list.apply.goReceived")
                        }
                        .buttonStyle(.cyPressable)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .accessibilityLabel(Text("merchantCoop.list.apply.goReceived.a11y"))
                        .accessibilityIdentifier("cooperation.list.apply.goReceived.\(row.topicId)")
                        .coopListCardRow(dim: dim, piece: .action(2, of: acts), gap: CoopInvMetric.cardGap)
                    }
                    if let linked = replied?.linkedInviteID {
                        // MP wxml:144-146 查看合作详情 (secondary).
                        NavigationLink { CooperationInviteDetailView(key: CooperationInviteKey(id: linked, direction: .sent), reader: reader, peerReader: peerReader)
                            .environment(\.cooperationProjectDestination, topicDestination) } label: {
                            CoopInvButtonLabel(title: "cooperation.list.apply.viewCooperation")
                        }
                        .buttonStyle(.cyPressable)
                        .questifyHidesLinkIndicator()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .accessibilityIdentifier("cooperation.list.apply.linked.\(linked)")
                        .coopListCardRow(dim: dim, piece: .action(3, of: acts), gap: CoopInvMetric.cardGap)
                    }
                }
            }
        }
    }
    @ViewBuilder private func registrationSection(_ state: CooperationSection<CooperationRegistrations>) -> some View {
        // vf 12-11: MP receivedRegs (wxml:153-175) — one `.inv` card per registration, no header.
        Section {
            switch state {
            case .failure(let issue): CooperationIssueView(issue: issue)
            case .content(let page):
                let visible = CooperationInboxTopicFilter.visibleRows(page.rows, topicID: selectedTopicID, topic: { $0.topicId })
                if visible.isEmpty {
                    CYEmptyState(systemImage: "bag", selectedTopicID == nil ? "cooperation.registrations.empty" : "cooperation.topicFilter.empty")
                        .listRowBackground(Color.clear)
                }
                ForEach(visible, id: \.offset) { _, row in
                  // Optional rows in order: 候选 link, 确认占槽, 发邀约.
                    let acts: [Bool] = [(row.topicId ?? 0) > 0, peerReader != nil && row.auditStatus == 0,
                                peerReader != nil && row.auditStatus == 1 && (row.memberId ?? 0) > 0 && (row.topicId ?? 0) > 0]
                    VStack(alignment: .leading, spacing: CoopInvMetric.rowGap) {
                        // MP `.inv-top`: audit badge, topic title on the right.
                        axStack(alignment: .center) {
                            CooperationStatus(key: row.statusKey,
                                              symbol: row.auditStatus == 0 ? "clock" : row.auditStatus == 1 ? "checkmark.circle" : row.auditStatus == 2 ? "xmark.circle" : "circle")
                                .cyTextSwap(value: row.statusKey)
                                .fixedSize(horizontal: true, vertical: false)
                            Spacer(minLength: 0)
                            if let topic = row.topicName?.trimmingCharacters(in: .whitespacesAndNewlines), !topic.isEmpty {
                                Text(verbatim: topic)
                                    .cyText(.caption, weight: .medium)
                                    .foregroundStyle(CYColor.textTertiary)
                                    .multilineTextAlignment(.trailing)
                                    .truncationMode(.tail)
                            }
                        }
                        // MP `.inv-main`: logo box, merchant name, meta.
                        HStack(alignment: .center, spacing: CoopInvMetric.mainGap) {
                            CoopInvCover(url: nil)
                            VStack(alignment: .leading, spacing: CoopInvMetric.infoGap) {
                                CooperationName(name: row.merchantName, fallback: "cooperation.unnamedMerchant")
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYColor.textPrimary)
                                    .truncationMode(.tail)
                                if let meta = row.merchantMeta?.trimmingCharacters(in: .whitespacesAndNewlines), !meta.isEmpty {
                                    Text(verbatim: meta).cyText(.caption, weight: .medium).foregroundStyle(CYColor.textTertiary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        // MP `.inv-terms` placeText.
                        let placeSource = row.addressName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? row.addressName : row.address
                        if let place = placeSource?.trimmingCharacters(in: .whitespacesAndNewlines), !place.isEmpty {
                            Text(verbatim: place)
                                .cyText(.caption, weight: .medium)
                                .foregroundStyle(CYColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isStaticText)
                    .coopListCardRow(piece: .content(before: acts), gap: CoopInvMetric.cardGap)
                    if let topic = row.topicId, topic > 0 {
                        CooperationCandidateLink(topicID: topic, reader: reader)
                            .questifyHidesLinkIndicator()
                            .cyText(.caption, weight: .medium)
                            .foregroundStyle(CYColor.textSecondary)
                            .coopListCardRow(piece: .action(0, of: acts), gap: CoopInvMetric.cardGap)
                    }
                    // MP inv-acts (coop/list/index.wxml:168-170): a pending registration (audit 0) → 确认占槽 only.
                    // 婉拒 is retired in the MP and the backend has no /api/coop/candidates/reject mapping.
                    if peerReader != nil, row.auditStatus == 0 {
                        CoopListRowActions(secondary: nil,
                                           primary: ("cooperation.list.registration.confirm", .confirm(registrationID: row.id, scope: operationScope)),
                                           identifier: "cooperation.list.registration.\(row.id)") { rowAction = .init(operation: $0) }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .coopListCardRow(piece: .action(1, of: acts), gap: CoopInvMetric.cardGap)
                    }
                    // MC8-30-5 (wxml:172-174 `goTermsInvite`): a confirmed registration can get its invite with terms,
                    // merchant target locked. The MP also hides it once an invite exists (`inviteState`, not decoded yet).
                    if peerReader != nil, row.auditStatus == 1, let member = row.memberId, member > 0, let topic = row.topicId, topic > 0 {
                        Button {
                            invitePreset = .init(target: CoopInviteLockedTarget(type: CoopFlowTargetKind.merchant.rawValue, toID: member, name: row.merchantName ?? ""),
                                                 topicID: topic)
                        } label: { CoopInvButtonLabel(title: "merchantCoop.list.registration.invite", primary: true) }
                        .buttonStyle(.cyPressable)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .accessibilityIdentifier("cooperation.list.registration.invite.\(row.id)")
                        .coopListCardRow(piece: .action(2, of: acts), gap: CoopInvMetric.cardGap)
                    }
                }
                if page.hasMore == true {
                    Text("cooperation.registrations.more").cyText(.caption, weight: .medium).foregroundStyle(CYColor.textSecondary)
                        .accessibilityIdentifier("cooperation.registrations.more")
                        .coopListInlineState()
                }
            }
        }
    }
    /// MP `dateOf`: the first 10 characters of the server date (`YYYY-MM-DD`); epoch values via LocaleDisplay.
    private func coopInvDate(_ value: CooperationSourceTime?) -> String? {
        guard let value else { return nil }
        switch value {
        case .text(let text):
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : String(trimmed.prefix(10))
        case .milliseconds:
            return value.date.map { LocaleDisplay.day($0, locale: locale) }
        }
    }
}

/// vf 12-11 — MP coop/list `.inv` metrics (rpx ÷ 2): card padding / row gap `--cy-space-4` 16, cover 200×144rpx,
/// `.inv-main` gap `--cy-space-3` 12, `.inv-info` gap 8rpx, `.inv-btn` 64rpx tall with 32rpx side padding.
enum CoopInvMetric {
    static let cardPadding: CGFloat = 16
    static let rowGap: CGFloat = 16
    static let mainGap: CGFloat = 12
    static let infoGap: CGFloat = 4
    static let coverWidth: CGFloat = 100
    static let coverHeight: CGFloat = 72
    static let buttonHeight: CGFloat = 32
    static let buttonPaddingX: CGFloat = 16
    static let actionGap: CGFloat = 8
    /// `.inline-state` side padding `--cy-space-2-5` (20rpx).
    static let inlinePaddingX: CGFloat = 10
    /// `.inline-state` margin-bottom `--cy-space-2` (16rpx).
    static let inlineGap: CGFloat = 8
    /// `.inv` margin-bottom `--cy-space-3` (24rpx) when cards share one Section.
    static let cardGap: CGFloat = 12
}

/// Which part of one MP `.inv` card a List row draws (a card can span its content row plus action rows).
enum CoopCardPiece {
    case whole, top, middle, bottom
    /// The piece for the action row at `index` among a card's optional action rows (`shown` = which rows exist).
    static func action(_ index: Int, of shown: [Bool]) -> CoopCardPiece {
        shown[(index + 1)...].contains(true) ? .middle : .bottom
    }
    /// The card's first row: the whole card when no action row follows.
    static func content(before shown: [Bool]) -> CoopCardPiece { shown.contains(true) ? .top : .whole }
}

extension View {
    /// MP `.inv` card row: white card (`--cy-bg-card`; `.is-dim` = `--cy-bg-card-2`), radius `--cy-radius-lg`, 16 pt
    /// padding and 16 pt between the card's rows, no separators. The row background stays clear so the card keeps the
    /// MP radius instead of the grouped section's; `gap` adds the 12 pt card spacing when cards share one Section.
    func coopListCardRow(dim: Bool = false, piece: CoopCardPiece = .whole, gap: CGFloat = 0) -> some View {
        let opensTop = piece == .whole || piece == .top
        let closesBottom = piece == .whole || piece == .bottom
        let topRadius = opensTop ? CYRadius.lg : 0
        let bottomRadius = closesBottom ? CYRadius.lg : 0
        return padding(EdgeInsets(top: opensTop ? CoopInvMetric.cardPadding : 0, leading: CoopInvMetric.cardPadding,
                                  bottom: CoopInvMetric.cardPadding, trailing: CoopInvMetric.cardPadding))
            .background(UnevenRoundedRectangle(topLeadingRadius: topRadius, bottomLeadingRadius: bottomRadius,
                                               bottomTrailingRadius: bottomRadius, topTrailingRadius: topRadius, style: .continuous)
                .fill(dim ? CYColor.bgSurfaceSubtle : CYColor.bgElevated))
            .padding(.bottom, closesBottom ? gap : 0)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
    /// MP `.inline-state`: 44 pt row on the card colour, radius `--cy-radius-md`, 10 pt side padding, 8 pt below.
    func coopListInlineState() -> some View {
        frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
            .padding(.horizontal, CoopInvMetric.inlinePaddingX)
            .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
            .padding(.bottom, CoopInvMetric.inlineGap)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

/// MP `.inv-cover`: 100×72, radius `--cy-radius-md`, `--cy-bg-card-2` box when there is no image.
struct CoopInvCover: View {
    let url: URL?
    var body: some View {
        Group {
            if let url {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { Rectangle().fill(CYColor.bgSurfaceSubtle) }
                }
            } else {
                Rectangle().fill(CYColor.bgSurfaceSubtle)
            }
        }
        .frame(width: CoopInvMetric.coverWidth, height: CoopInvMetric.coverHeight)
        .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// MP `.inv-btn`: 32 pt tall, 16 pt side padding, radius `--cy-radius-md`, `--cy-font-label`; secondary =
/// `--cy-bg-card-2` + secondary text (500), primary = solid action colours (700). The hit area grows to 44 pt.
struct CoopInvButtonLabel: View {
    let title: LocalizedStringKey
    var primary = false
    @Environment(\.isEnabled) private var isEnabled
    var body: some View {
        Text(title)
            .cyText(.caption, weight: primary ? .bold : .medium)
            .foregroundStyle(primary ? CYColor.actionPrimaryFg : CYColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, CoopInvMetric.buttonPaddingX)
            .frame(minHeight: CoopInvMetric.buttonHeight)
            .background(primary ? CYColor.actionPrimaryBg : CYColor.bgSurfaceSubtle,
                        in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
            .frame(minHeight: CYSpacing.minTouchTarget)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.5)
    }
}

func coopCoverSeed(_ name: String?, fallback: String) -> String {
    if let name = name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { return name }
    return fallback
}

/// Image parity: the MP has no default cover art here. A missing or failed cover is the plain `.inv-cover`
/// box (`--cy-bg-card-2`), not generated art.
struct CoopCoverPlaceholder: View {
    var body: some View { Rectangle().fill(CYColor.bgRaised) }
}

struct CoopCloudCoverBanner: View {
    let url: URL?
    let seed: String
    var body: some View {
        Color.clear
            .aspectRatio(16.0 / 10.0, contentMode: .fit)
            .overlay {
                if let url {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image { image.resizable().scaledToFill() }
                        else { CoopCoverPlaceholder() }
                    }
                } else {
                    CoopCoverPlaceholder()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct CoopCloudCoverThumb: View {
    let url: URL?
    let seed: String
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 56
    var body: some View {
        Group {
            if let url {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { CoopCoverPlaceholder() }
                }
            } else {
                CoopCoverPlaceholder()
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct CoopListHandle: Hashable {
    let inviteID: Int
    let action: CoopFlowHandle
    let stationID: Int?
    let stationName: String?
    init(row: CooperationInvite, action: CoopFlowHandle) {
        inviteID = row.id; self.action = action
        stationID = action == .accept ? row.supplyStationId : nil
        stationName = action == .accept && row.supplyStationId != nil ? row.supplyStationName : nil
    }
}

struct CoopListRowAction: Identifiable {
    let id = UUID()
    let operation: CoopFlowMutation
}

/// Source coop/list `.inv-acts`: at most one secondary and one primary per card (MR-35).
struct CoopListRowActions: View {
    let secondary: (LocalizedStringKey, CoopFlowMutation)?
    let primary: (LocalizedStringKey, CoopFlowMutation)?
    let identifier: String
    let open: (CoopFlowMutation) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The pair sits side by side, and stacks (trailing, same order) at accessibility text sizes so neither title clips.
    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: CoopInvMetric.actionGap))
            : AnyLayout(HStackLayout(spacing: CoopInvMetric.actionGap))
    }
    /// vf 12-11: the MP `.inv-btn` pair (32 pt, radius 12), right-aligned by the caller.
    var body: some View {
        layout {
            if let secondary {
                Button { open(secondary.1) } label: { CoopInvButtonLabel(title: secondary.0) }
                    .accessibilityIdentifier(identifier + ".secondary")
            }
            if let primary {
                Button { open(primary.1) } label: { CoopInvButtonLabel(title: primary.0, primary: true) }
                    .accessibilityIdentifier(identifier + ".primary")
            }
        }
        .buttonStyle(.cyPressable)
    }
}
