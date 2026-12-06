import SwiftUI

/// Retain the reader in the session host. Host must observe session changes and use .id(reader.scope).
@MainActor struct TicketWalletView: View {
    let reader: any TicketWalletReading
    var onClose: (() -> Void)? = nil
    var onSignIn: (() -> Void)? = nil
    var makeTeamCoordinator: (() -> TeamCoordinator)? = nil
    var orderLifecycleCoordinator: OrderLifecycleCoordinator? = nil
    /// Source nav「+」去探索主题 (r3 票夹, hengyin 57815ec71). Hidden until the host wires it.
    var onExplore: (() -> Void)? = nil
    /// Topic page opens the wallet on this topic's ticket (`topicId` query). Nil keeps the first row.
    var focusTopicID: Int? = nil
    /// MP `signup/index?focusId=` (exact registration id): open that ticket. Not in the usable list → the
    /// registration read decides; still nothing → 未定位到原报名凭证 + 重试 (index.js:158-219).
    var focusRegistrationID: Int? = nil
    /// Pushed inside a host stack (deep link, topic, participation): no own NavigationStack (PLY-21-9).
    var isPushed = false
    /// Optional single-order bundle balance model for the 自由探索卡包 tab.
    var bundleOrder: BundleOrderReadModel? = nil
    /// Optional free-explore bundle receipt summary for the 自由探索卡包 tab.
    var bundleReceipt: FreeExploreReceiptSummary? = nil
    @Environment(\.ticketWalletPendingOrderProvider) private var pendingOrderProvider
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = TicketWalletScreenModel<TicketWalletSnapshot>()
    @State private var isVisible = false
    @State private var selectedTab: TicketWalletTab = .orienteering
    @State private var carouselTicketID: Int?
    /// The ticket in the middle of the peek carousel (cloud-1205 wallet-springs). Nil: the first one.
    @State private var walletCentreID: Int?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion
    @Namespace private var walletHero
    @State private var refreshOnActive = false
    @State private var pendingOrderEntry = TicketWalletPendingOrderEntry()
    @State private var pendingOrderReadOwner: TicketWalletPendingOrderOwner?
    @State private var didFocusTopic = false
    @State private var focusPhase = TicketWalletFocusPhase.idle
    @EnvironmentObject private var session: AppSession
    @State private var companions: [WalletSeatInvitation] = []
    private var key: TicketWalletLoadKey { TicketWalletLoadKey(reader: reader) }
    var body: some View {
        let offeredPresentation = model.presentation
        let offeredPendingPresentation = pendingOrderEntry.presentationID
        // The reader wraps the stack, not the stack's root: as the root it made SwiftUI build a second list
        // whose disappearance cancelled the first load (TicketWalletFlowTests, 2026-11-14).
        ScrollViewReader { proxy in
        TicketWalletStack(embedded: !isPushed) {
            VStack(spacing: 0) {
                if reader.isAuthenticated && reader.isConfigured {
                    walletTabBar
                }
                if let rows = carouselRows {
                    walletCarouselPage(rows: rows,
                                       offeredPresentation: offeredPresentation,
                                       offeredPendingPresentation: offeredPendingPresentation)
                } else {
                List {
                    if !reader.isAuthenticated {
                        TicketWalletIssueView(issue: .login, signIn: onSignIn)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    } else if !reader.isConfigured {
                        TicketWalletIssueView(issue: .notConfigured)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                    else if model.isLoading || model.loadedOwner != key {
                        CYSkeleton(variant: .ticket, label: "ticketPass.loading") // k60 #19, P42: ticket-shaped rows; G8: MP 正在加载我的票
                            .accessibilityIdentifier("ticketWallet.loading").listRowBackground(Color.clear)
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    }
                    else if let issue = model.issue(owner: key) {
                        // Source failure title 票夹没能打开 is the one state's title; the specific reason is its description.
                        TicketWalletIssueView(issue: issue, retry: { schedule(model.presentation ?? model.beginPresentation(owner: key)) },
                                              titleKey: "ticketWallet.parity.error.title")
                            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
                    } else if let snapshot = model.value(owner: key) {
                        focusSection
                        walletTabContent(snapshot: snapshot,
                                         offeredPresentation: offeredPresentation,
                                         offeredPendingPresentation: offeredPendingPresentation)
                    }
                    if selectedTab == .orienteering && !companions.isEmpty {
                        // R8-MEM-21-1: companion seats join the wallet as 同伴席位 rows (MP signup index.js:293-300).
                        Section {
                            ForEach(companions, id: \.invitationID) { seat in
                                TicketWalletCompanionCard(seat: seat)
                            }
                        }
                        .listRowBackground(CYDS.Tone.card)
                        .accessibilityIdentifier("ticketWallet.companions")
                    }
                    // MP F-R2U-01: one lane failing leaves the other lane's tickets on screen with a quiet note, no red block.
                    if let partial = model.value(owner: key)?.partialFailure {
                        Text(LocalizedStringKey(partial.lane == .route ? "ticketWallet.partial.route" : "ticketWallet.partial.activity"))
                            .font(.footnote).foregroundStyle(.secondary)
                            .listRowBackground(Color.clear)
                            .accessibilityIdentifier("ticketWallet.partialFailure")
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(CYDS.Tone.bg)
                .contentMargins(.horizontal, CYDS.Space.pageX, for: .scrollContent)
                .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: model.isLoading)
                .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: selectedTab)
                .refreshable { await refreshWallet() }
                .accessibilityIdentifier("ticketWallet.list")
                }
            }
            .background(CYDS.Tone.bg)
            .cyDomainScreen(.player)
            .cyLargePageTitle("ticketWallet.title")
            .cyHideTabBar()
            .toolbar {
                if let onClose { ToolbarItem(placement: .cancellationAction) { Button("action.close", action: onClose) } }
                // PLY-21-8 MP-first: signup/index.wxml:16-18 (F13) has no status filter; one list, so no 票夹 ▾ menu.
                if let onExplore {
                    ToolbarItem(placement: .primaryAction) {
                        Button(action: onExplore) { Label { Text("mpfresh.ticketWallet.explore", tableName: "MpFresh") } icon: { Image(systemName: "plus") } }
                            .accessibilityIdentifier("ticketWallet.explore")
                    }
                }
            }
            .onChange(of: key) { _, _ in replacePresentation() }
            .onChange(of: pendingOrderProvider?.owner) { _, _ in replacePresentation() }
            .navigationDestination(item: $carouselTicketID) { id in
                TicketWalletDetailView(id: id, reader: reader, lifecycleCoordinator: orderLifecycleCoordinator, makeTeamCoordinator: makeTeamCoordinator, heroNamespace: walletHero, heroID: id)
                    .cyPushedChrome(domain: .player)
            }
            .navigationDestination(item: $pendingOrderEntry.target) { target in
                if let provider = pendingOrderProvider, pendingOrderReadOwner == provider.owner,
                   !model.isLoading, let snapshot = model.value(owner: key),
                   pendingOrderEntry.matches(target, snapshot: snapshot, reader: reader, provider: provider),
                   let destination = provider.destination(target: target, reader: reader) {
                    destination.id(provider.owner)
                        .cyPushedChrome(domain: .player)
                }
            }
            .onAppear { isVisible = true; refreshOnActive = false; pendingOrderEntry.appear(); replacePresentation() }
            .onDisappear { isVisible = false; model.endPresentation(); pendingOrderEntry.disappear() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { refreshOnActive = true; model.endPresentation() }
                if phase == .background { pendingOrderEntry.disappear() }
                else if phase == .active && isVisible && (refreshOnActive || model.presentation == nil) {
                    refreshOnActive = false
                    pendingOrderEntry.appear()
                    replacePresentation()
                }
            }
            .appSwitcherPrivacyShield()
            .onAppear { focusTopic(proxy) }
            .onChange(of: model.value(owner: key)?.tickets.map(\.id)) { _, _ in focusTopic(proxy); focusRegistration(proxy) }
            .onChange(of: model.isLoading) { _, loading in
                if !loading { focusRegistration(proxy) }
                // Components r1 C1: a session starting soon counts down on the Lock Screen / Dynamic Island.
                if !loading, let tickets = model.value(owner: key)?.tickets {
                    QuestLiveActivityCenter.shared.eventCountdown(tickets: tickets)
                }
            }
            .task { await followFocusedRegistration() }
        }
        }
    }
    /// Tier 2 bare text tab bar separating 城市定向 tickets from the 自由探索卡包 bundle wallet.
    private var walletTabBar: some View {
        CYTextTabBar(
            [
                CYTabBarItem(TicketWalletTab.orienteering, verbatim: "城市定向"),
                CYTabBarItem(TicketWalletTab.freeExploreBundle, verbatim: "自由探索卡包"),
            ],
            selection: $selectedTab
        )
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, CYDS.Space.x1)
        .background(CYDS.Tone.bg)
        .accessibilityIdentifier("ticketWallet.walletTabs")
    }

    @ViewBuilder private func walletTabContent(
        snapshot: TicketWalletSnapshot,
        offeredPresentation: TicketWalletReadPresentation?,
        offeredPendingPresentation: UUID
    ) -> some View {
        let indexed = Array(snapshot.tickets.enumerated())
        let orienteeringRows = indexed.filter { !$0.element.isFreeExploreWallet }
        let freeExploreRows = indexed.filter { $0.element.isFreeExploreWallet }
        switch selectedTab {
        case .orienteering:
            if snapshot.tickets.isEmpty {
                // A partial empty response never claims the whole wallet is empty. MP empty is「还没有票」, no sub line.
                ContentUnavailableView {
                    Label {
                        Text(LocalizedStringKey(snapshot.partialFailure == nil ? "ticketWallet.empty" : "ticketWallet.partialEmpty"))
                            .accessibilityIdentifier("ticketWallet.empty")
                    } icon: { Image(systemName: "ticket") }
                } actions: { CYStateActions {
                    // mp-mine r3: MP signup empty shell has one primary 去探索 (goExplore → 首页).
                    if let onExplore, snapshot.partialFailure == nil {
                        Button(action: onExplore) { Text("ticketWallet.emptyExplore") }
                            .buttonStyle(.cy(.primary))
                            .accessibilityIdentifier("ticketWallet.empty.explore")
                    }
                } }
                .listRowBackground(Color.clear)
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else if orienteeringRows.isEmpty {
                ContentUnavailableView {
                    Label {
                        Text(verbatim: "暂无城市定向票")
                            .accessibilityIdentifier("ticketWallet.orienteering.empty")
                    } icon: { Image(systemName: "map") }
                } description: {
                    Text(verbatim: "自由探索路线与商家套餐已归类至「自由探索卡包」")
                } actions: { CYStateActions {
                    if !freeExploreRows.isEmpty || bundleOrder != nil || bundleReceipt != nil {
                        Button {
                            selectedTab = .freeExploreBundle
                        } label: {
                            Text(verbatim: "查看自由探索卡包")
                        }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("ticketWallet.switchToBundle")
                    } else if let onExplore {
                        Button(action: onExplore) { Text("ticketWallet.emptyExplore") }
                            .buttonStyle(.cy(.primary))
                    }
                } }
                .listRowBackground(Color.clear)
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else {
                walletBucket(rows: orienteeringRows, titleKey: "ticketWallet.type.route", systemImage: "map",
                             identifier: "ticketWallet.wallet.orienteering",
                             offeredPresentation: offeredPresentation,
                             offeredPendingPresentation: offeredPendingPresentation)
            }
        case .freeExploreBundle:
            freeExploreBundleEntries
            if !freeExploreRows.isEmpty {
                walletBucket(rows: freeExploreRows, titleKey: "ticketWallet.type.explore", systemImage: "safari",
                             identifier: "ticketWallet.wallet.freeExplore",
                             offeredPresentation: offeredPresentation,
                             offeredPendingPresentation: offeredPendingPresentation)
            } else if bundleOrder == nil && bundleReceipt == nil {
                ContentUnavailableView {
                    Label {
                        Text(verbatim: "暂无自由探索卡包")
                            .accessibilityIdentifier("ticketWallet.bundle.empty")
                    } icon: { Image(systemName: "safari") }
                } description: {
                    Text(verbatim: "已购自由探索路线或商家套餐卡包将显示在这里")
                } actions: { CYStateActions {
                    if let onExplore {
                        Button(action: onExplore) { Text("ticketWallet.emptyExplore") }
                            .buttonStyle(.cy(.primary))
                            .accessibilityIdentifier("ticketWallet.bundle.explore")
                    }
                } }
                .listRowBackground(Color.clear)
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
    }

    @ViewBuilder private var freeExploreBundleEntries: some View {
        if let bundleOrder {
            Section {
                NavigationLink {
                    BundleWalletView(order: bundleOrder)
                        .cyPushedChrome(domain: .player)
                } label: {
                    HStack(spacing: CYDS.Space.x3) {
                        Label {
                            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                Text(verbatim: "套餐余额与权益")
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYDS.Tone.text)
                                Text(verbatim: "查看剩余次卡、有效期与核销明细")
                                    .cyText(.meta)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                        } icon: {
                            Image(systemName: "wallet.bifold")
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        Spacer(minLength: 0)
                        CYSemanticStatusBadge(
                            bundleActivationKind(bundleOrder.activation),
                            title: Cloud03Copy.catalog(
                                BundleOrderStatusPresentation.activationKey(bundleOrder.activation),
                                table: BundleOrderStatusPresentation.table,
                                locale: locale
                            )
                        )
                    }
                }
                .accessibilityIdentifier("ticketWallet.bundle.orderLink")
            }
            .listRowBackground(CYDS.Tone.card)
        }
        if let bundleReceipt {
            Section {
                NavigationLink {
                    FreeExploreBundleReceiptView(summary: bundleReceipt)
                        .cyPushedChrome(domain: .player)
                } label: {
                    HStack(spacing: CYDS.Space.x3) {
                        Label {
                            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                Text(verbatim: "自由探索核销凭证")
                                    .cyText(.cardTitle)
                                    .foregroundStyle(CYDS.Tone.text)
                                Text(verbatim: "订单 \(bundleReceipt.registrationNo)")
                                    .cyText(.meta)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                        } icon: {
                            Image(systemName: "doc.text")
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        Spacer(minLength: 0)
                        CYSemanticStatusBadge(.approved, title: "有效")
                    }
                }
                .accessibilityIdentifier("ticketWallet.bundle.receiptLink")
            }
            .listRowBackground(CYDS.Tone.card)
        }
    }

    private func bundleActivationKind(_ activation: BundleActivation) -> CYStatusKind {
        switch activation {
        case .active: return .approved
        case .pending: return .pending
        case .expired, .refunded: return .canceled
        case .unknown: return .neutral
        }
    }

    /// PLY-21-2: open the focused registration once. In the usable list → scroll to it and open its detail (the detail
    /// re-reads `registration/info` by id). Not in the usable list → `ticketDetail` decides; a miss stays
    /// 未定位到原报名凭证 + 重试 (MP index.js:158-219).
    @ViewBuilder private func walletBucket(
        rows: [(offset: Int, element: TicketWalletTicket)],
        titleKey: LocalizedStringKey,
        systemImage: String,
        identifier: String,
        offeredPresentation: TicketWalletReadPresentation?,
        offeredPendingPresentation: UUID
    ) -> some View {
        ForEach(Array(rows.enumerated()), id: \.element.offset) { bucketIndex, entry in
            let rowIndex = entry.offset
            let ticket = entry.element
            Section {
                walletTicketCard(rowIndex: rowIndex, ticket: ticket,
                                 offeredPresentation: offeredPresentation,
                                 offeredPendingPresentation: offeredPendingPresentation)
            } header: {
                if bucketIndex == 0 {
                    TicketWalletBucketHeader(titleKey: titleKey, systemImage: systemImage, count: rows.count)
                        .accessibilityIdentifier(identifier)
                }
            }
            .listRowBackground(CYDS.Tone.card)
        }
    }

    @ViewBuilder private func walletTicketCard(
        rowIndex: Int,
        ticket: TicketWalletTicket,
        offeredPresentation: TicketWalletReadPresentation?,
        offeredPendingPresentation: UUID
    ) -> some View {
        if ticket.action == .detail && !ticket.isWalletLocked {
            NavigationLink {
                TicketWalletDetailView(id: ticket.id, reader: reader, lifecycleCoordinator: orderLifecycleCoordinator,
                                       makeTeamCoordinator: makeTeamCoordinator, heroNamespace: walletHero, heroID: ticket.id)
            } label: {
                TicketWalletRow(ticket: ticket)
                    .cyHeroSource(ticket.id, in: walletHero, cornerRadius: CYDS.Radius.card)
            }
            .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
            .accessibilityIdentifier("ticketWallet.row.\(ticket.id)")
            .id(rowIndex)
        } else if let provider = pendingOrderProvider, pendingOrderReadOwner == provider.owner,
                  pendingOrderEntry.canOpen(ticket: ticket, reader: reader, provider: provider) {
            Button {
                guard let offeredPresentation, !model.isLoading,
                      model.accepts(offeredPresentation, currentOwner: key),
                      pendingOrderReadOwner == provider.owner,
                      let current = model.value(owner: key) else { return }
                pendingOrderEntry.activate(ticket: ticket, rowIndex: rowIndex, snapshot: current,
                    reader: reader, provider: provider, presentationID: offeredPendingPresentation)
            } label: { TicketWalletRow(ticket: ticket, showsPendingOrderAction: true) }
            .buttonStyle(CYPressableStyle(scale: CYMotion.Scale.press))
            .foregroundStyle(.primary)
            .accessibilityIdentifier("ticketWallet.pendingOrder.open.\(ticket.id)")
            .id(rowIndex)
        } else {
            TicketWalletRow(ticket: ticket)
                .accessibilityIdentifier("ticketWallet.row.\(ticket.id)")
                .id(rowIndex)
        }
    }

    /// Stay on the permit this screen already holds. Refresh does not open another read.
    private func refreshWallet() async {
        let current = model.presentation
        guard let current, model.accepts(current, currentOwner: key) else { return }
        retirePendingOrder()
        await model.refresh(presentation: current, currentOwner: key) { await load(presentation: $0) }
    }

    /// The 城市定向 tickets the peek carousel shows (motion-components prototype §1 票夹), or nil when the page keeps
    /// the list: another tab, a load / issue / focus state, or an accessibility text size (the cards need the width).
    private var carouselRows: [(offset: Int, element: TicketWalletTicket)]? {
        guard reader.isAuthenticated, reader.isConfigured,
              !(model.isLoading || model.loadedOwner != key),
              model.issue(owner: key) == nil,
              let snapshot = model.value(owner: key),
              selectedTab == .orienteering,
              focusPhase == .idle || focusPhase == .found,
              !dynamicTypeSize.isAccessibilitySize else { return nil }
        let rows = Array(snapshot.tickets.enumerated()).filter { !$0.element.isFreeExploreWallet }
        return rows.isEmpty ? nil : rows
    }

    /// 票夹 as the peek carousel: the centre ticket opens as the list row did (detail with its pass, or the pending
    /// order); the peeking tickets are buttons that bring themselves to the centre.
    @ViewBuilder private func walletCarouselPage(
        rows: [(offset: Int, element: TicketWalletTicket)],
        offeredPresentation: TicketWalletReadPresentation?,
        offeredPendingPresentation: UUID
    ) -> some View {
        let tickets = rows.map(\.element)
        let centre = Binding<Int>(
            get: { tickets.firstIndex(where: { $0.id == walletCentreID }) ?? 0 },
            set: { index in walletCentreID = tickets.indices.contains(index) ? tickets[index].id : nil }
        )
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                TicketWalletBucketHeader(titleKey: "ticketWallet.type.route", systemImage: "map", count: rows.count)
                    .accessibilityIdentifier("ticketWallet.wallet.orienteering")
                    .padding(.horizontal, CYDS.Space.pageX)
                CYPeekCarousel(
                    items: tickets,
                    selection: centre,
                    peekLabel: { ticket, side in
                        let title = ticket.walletSpokenTitle(locale: locale)
                        return side == .next ? Text("carousel.nextTicket \(title)") : Text("carousel.previousTicket \(title)")
                    },
                    identifier: { "ticketWallet.row.\($0.id)" },
                    onOpen: { ticket in
                        openCarouselTicket(ticket, rows: rows,
                                           offeredPresentation: offeredPresentation,
                                           offeredPendingPresentation: offeredPendingPresentation)
                    }
                ) { ticket, role in
                    walletCarouselFace(ticket, role: role)
                }
                if !companions.isEmpty {
                    // R8-MEM-21-1: companion seats stay under the wallet as 同伴席位 cards.
                    VStack(spacing: CYDS.Space.x3) {
                        ForEach(companions, id: \.invitationID) { seat in
                            TicketWalletCompanionCard(seat: seat)
                                .padding(CYDS.Space.x4)
                                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("ticketWallet.companions")
                }
                if let partial = model.value(owner: key)?.partialFailure {
                    Text(LocalizedStringKey(partial.lane == .route ? "ticketWallet.partial.route" : "ticketWallet.partial.activity"))
                        .font(.footnote).foregroundStyle(.secondary)
                        .padding(.horizontal, CYDS.Space.pageX)
                        .accessibilityIdentifier("ticketWallet.partialFailure")
                }
            }
            .padding(.vertical, CYDS.Space.x3)
        }
        .background(CYDS.Tone.bg)
        .refreshable { await refreshWallet() }
        .accessibilityIdentifier("ticketWallet.list")
    }

    /// The card face: the wallet row itself (cover, perforation, facts), so every state the list showed still shows.
    @ViewBuilder private func walletCarouselFace(_ ticket: TicketWalletTicket, role: CYPeekCardRole) -> some View {
        let face = TicketWalletRow(ticket: ticket, showsPendingOrderAction: showsPendingOrderAction(ticket))
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x1)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        if role == .live {
            face.cyHeroSource(ticket.id, in: walletHero, cornerRadius: CYDS.Radius.card)
        } else {
            face
        }
    }

    private func showsPendingOrderAction(_ ticket: TicketWalletTicket) -> Bool {
        guard !(ticket.action == .detail && !ticket.isWalletLocked),
              let provider = pendingOrderProvider, pendingOrderReadOwner == provider.owner else { return false }
        return pendingOrderEntry.canOpen(ticket: ticket, reader: reader, provider: provider)
    }

    /// What tapping a list row did: the detail (and its pass) for a usable ticket, the pending order where one is
    /// offered, nothing for a locked ticket.
    private func openCarouselTicket(
        _ ticket: TicketWalletTicket,
        rows: [(offset: Int, element: TicketWalletTicket)],
        offeredPresentation: TicketWalletReadPresentation?,
        offeredPendingPresentation: UUID
    ) {
        if ticket.action == .detail && !ticket.isWalletLocked {
            carouselTicketID = ticket.id
            return
        }
        guard let provider = pendingOrderProvider, pendingOrderReadOwner == provider.owner,
              pendingOrderEntry.canOpen(ticket: ticket, reader: reader, provider: provider),
              let rowIndex = rows.first(where: { $0.element.id == ticket.id })?.offset,
              let offeredPresentation, !model.isLoading,
              model.accepts(offeredPresentation, currentOwner: key),
              let current = model.value(owner: key) else { return }
        pendingOrderEntry.activate(ticket: ticket, rowIndex: rowIndex, snapshot: current,
            reader: reader, provider: provider, presentationID: offeredPendingPresentation)
    }

    private func focusRegistration(_ proxy: ScrollViewProxy) {
        guard let focusRegistrationID, focusPhase == .idle, let tickets = model.value(owner: key)?.tickets else { return }
        guard let index = tickets.firstIndex(where: { $0.id == focusRegistrationID }) else { focusPhase = .resolving; return }
        focusPhase = .found
        selectedTab = tickets[index].isFreeExploreWallet ? .freeExploreBundle : .orienteering
        walletCentreID = tickets[index].id
        proxy.scrollTo(index, anchor: .center)
        if !tickets[index].isWalletLocked { carouselTicketID = focusRegistrationID }
    }
    /// Waits until the usable list misses `focusId`, then reads that registration. One read at a time.
    private func followFocusedRegistration() async {
        guard focusRegistrationID != nil else { return }
        while !Task.isCancelled {
            if focusPhase == .found { return }
            if focusPhase == .resolving, let id = focusRegistrationID {
                await readFocusedRegistration(id)
            }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
    }
    private func readFocusedRegistration(_ id: Int) async {
        do {
            let ticket = try await reader.ticketDetail(id: id)
            guard !Task.isCancelled, focusPhase == .resolving, focusRegistrationID == id else { return }
            // R8-MEM-21-2: MP index.js:200-203 also needs a paid registration (`registrationStatus == 2`) on a
            // topic or activity (`ownerType` 1/2), and a present `memberId` must be the signed-in member
            // (`row.memberId != null && String(row.memberId) !== owner`); anything else is 未定位到原报名凭证.
            guard ticket.id == id, ticket.registrationStatus == 2, ticket.ownerType == 1 || ticket.ownerType == 2 else {
                focusPhase = .missing; return
            }
            if let memberID = ticket.memberID {
                guard let owner = session.currentRuntimeDependencyContext?.session.accountID, memberID == String(owner) else {
                    focusPhase = .missing; return
                }
            }
            focusPhase = .found
            carouselTicketID = id
        } catch is CancellationError {
            return
        } catch {
            guard focusPhase == .resolving, focusRegistrationID == id else { return }
            focusPhase = .missing
        }
    }
    @ViewBuilder private var focusSection: some View {
        if focusPhase == .resolving {
            // MP signup wxml:34 loading-label 正在定位原报名凭证.
            ProgressView { Text("ticketWallet.focus.resolvingLabel") }
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("ticketWallet.focus.resolving")
        } else if focusPhase == .missing {
            CYStateView(content: .empty(glyph: "ticket", title: appLocalized("ticketWallet.focus.missing", locale: locale),
                                        body: "", actionTitle: appLocalized("ticketWallet.focus.retry", locale: locale)),
                        onPrimary: { focusPhase = .idle; schedule(model.presentation ?? model.beginPresentation(owner: key)) },
                        compact: true)
                .accessibilityIdentifier("ticketWallet.focus.missing")
        }
    }
    private func focusTopic(_ proxy: ScrollViewProxy) {
        guard !didFocusTopic, let focusTopicID, let tickets = model.value(owner: key)?.tickets,
              let index = TicketWalletTopicFocus.index(in: tickets, topicID: focusTopicID) else { return }
        didFocusTopic = true
        selectedTab = tickets[index].isFreeExploreWallet ? .freeExploreBundle : .orienteering
        walletCentreID = tickets[index].id
        proxy.scrollTo(index, anchor: .center)
    }
    private func replacePresentation() {
        retirePendingOrder()
        guard isVisible, scenePhase == .active else {
            // Launch can make the list appear while the scene is still inactive; load once it turns active.
            if isVisible { refreshOnActive = true }
            model.endPresentation(preservingValues: false); return
        }
        schedule(model.beginPresentation(owner: key))
    }
    private func retirePendingOrder() {
        pendingOrderEntry.retire(); pendingOrderReadOwner = nil
    }
    private func schedule(_ permit: TicketWalletReadPresentation?) {
        if let permit, model.accepts(permit, currentOwner: key) { retirePendingOrder() }
        else { companions = [] }
        model.schedule(presentation: permit, currentOwner: key) { await load(presentation: $0) }
    }
    /// R8-MEM-21-1: companion cards on the wallet. A failed read shows no error and no entry code.
    private func loadCompanions() async {
        guard reader.isAuthenticated,
              let token = session.token, AuthRequestBuilder.isValidToken(token),
              let base = session.currentRuntimeDependencyContext?.baseURL,
              let configuration = try? APIConfiguration(baseURL: base) else {
            companions = []
            return
        }
        companions = await WalletSeatInvitationSource(configuration: configuration, transport: session.runtimeHTTPTransport).load(token: token)
    }

    private func load(presentation: TicketWalletReadPresentation) async {
        guard isVisible, scenePhase == .active, !Task.isCancelled,
              model.accepts(presentation, currentOwner: key) else { return }
        retirePendingOrder()
        let captured = key
        let provider = pendingOrderProvider
        // MP F13: the wallet holds usable tickets only, in walletOrder (PLY-21-1). Unpaid ones live in 我的订单.
        await model.load(presentation: presentation, currentOwner: { key }) { try await reader.ticketWallet().walletUsable }
        if !Task.isCancelled, model.accepts(presentation, currentOwner: key), captured == key {
            await loadCompanions()
        }
        if !Task.isCancelled, model.accepts(presentation, currentOwner: key), captured == key,
           let provider, provider.owner == pendingOrderProvider?.owner, provider.matches(reader: reader),
           model.value(owner: captured) != nil {
            pendingOrderReadOwner = provider.owner
        }
    }
}

/// A sheet-hosted wallet owns its stack; a pushed wallet uses the host's (no nested bar, working back).
private struct TicketWalletStack<Content: View>: View {
    let embedded: Bool
    @ViewBuilder var content: Content
    var body: some View {
        if embedded { NavigationStack { content } } else { content }
    }
}

private enum TicketWalletTab: String, Hashable {
    case orienteering
    case freeExploreBundle
}

enum TicketWalletFocusPhase: Equatable { case idle, resolving, found, missing }

extension TicketWalletTicket {
    /// The title VoiceOver reads for a peeking ticket: the source title, else the lane's untitled copy.
    func walletSpokenTitle(locale: Locale) -> String {
        if let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return title }
        return appLocalized(String.LocalizationValue(untitledKey), locale: locale)
    }
}

extension TicketWalletTicket {
    /// MP `wLocked`: an upcoming or refunding ticket stays in the wallet but does not open (no code, no start).
    var isWalletLocked: Bool { isUpcoming || isRefunding }
}

/// Ticket stub outline: rounded card with a semicircular notch cut from both sides at `notchY` (the perforation line).
struct TicketStubShape: Shape {
    var notchY: CGFloat
    var radius: CGFloat = 22
    var notch: CGFloat = 10
    func path(in rect: CGRect) -> Path {
        var p = Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
        if notchY < 0 { return p }
        let y = min(max(notchY, radius + notch), rect.height - radius - notch)
        p.addEllipse(in: CGRect(x: rect.minX - notch, y: y - notch, width: notch * 2, height: notch * 2))
        p.addEllipse(in: CGRect(x: rect.maxX - notch, y: y - notch, width: notch * 2, height: notch * 2))
        return p
    }
}
private struct TicketTopHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension TicketWalletTicket {
    /// The wallet cover (`coverURL`) only when it is a plain https URL; shared by the row and the pass sheet (R8-MEM-21-3).
    /// mp-mine-b r3 (20:40 sweep, covers): MP `app.getImgUrl` (V-15) reads backend OSS links stored as `http://`
    /// over https (same signature), so those covers show instead of the route art; anything else stays rejected.
    var walletHTTPSCoverURL: URL? {
        guard var raw = coverURL?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        if raw.lowercased().hasPrefix("http://") { raw = "https://" + raw.dropFirst("http://".count) }
        guard !raw.isEmpty, raw.utf8.count <= 512,
              !raw.contains("\\"),
              !raw.contains(where: \.isWhitespace),
              let url = URL(string: raw),
              url.scheme == "https",
              let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.fragment == nil else { return nil }
        return url
    }
}

/// Native r2: one inset-grouped section per ticket (cover band, perforation, tag, title, facts), no scrim or shadow.
private struct TicketWalletRow: View {
    /// mp-mine r3: MP signup writes dates as「M月D日」, never the raw server `yyyy-MM-dd`; this reads the
    /// Beijing calendar day in the user's locale (2030年4月20日 / Apr 20, 2030) and keeps any other text as sent.
    static func participateDateText(_ raw: String) -> String {
        let parts = raw.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return raw }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return raw }
        var style = Date.FormatStyle(date: .abbreviated, time: .omitted)
        style.timeZone = calendar.timeZone
        return day.formatted(style)
    }

    let ticket: TicketWalletTicket
    var showsPendingOrderAction = false
    @Environment(\.ticketWalletCompletionReader) private var completionReader
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    /// R7-MEM-21-3: activity image, else topic image. The MP illustration stays only when that URL is absent.
    private var httpsCover: URL? { ticket.walletHTTPSCoverURL }
    private var kindSymbol: String {
        if ticket.isFreeExploreWallet { return "safari" }
        return ticket.lane == .activity ? "ticket" : "map"
    }
    /// Bundled cover art per wallet bucket when remote cover URL is absent (城市定向 vs 自由探索).
    private var fallbackCover: Image {
        ticket.isFreeExploreWallet ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover
    }
    /// Tactile Apple-Wallet-like photo header: cover artwork under progressive blur (`CYProgressiveBlur`) with crisp
    /// kind pill, status tag, and white route title anchored to the bottom.
    private var coverArt: some View {
        E1CoverArt(seed: ticket.title ?? "", symbol: "ticket", imageURL: httpsCover?.absoluteString, debugLabel: false,
                   fallbackImage: fallbackCover, fallbackFills: true)
            .scaledToFill()
            .frame(maxWidth: .infinity)
            .frame(height: typeSize.isAccessibilitySize ? 88 : 148)
            .clipped()
    }
    private var coverScrim: some View {
        LinearGradient(
            stops: [
                .init(color: Color.black.opacity(0.28), location: 0),
                .init(color: .clear, location: 0.38),
                .init(color: Color.black.opacity(0.62), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    private var coverBand: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        return coverArt
            .overlay { CYProgressiveBlur(start: 0.32) { coverArt } }
            .overlay { coverScrim }
            .overlay(alignment: .topLeading) { headerBadges }
            .overlay(alignment: .bottomLeading) {
                if !typeSize.isAccessibilitySize {
                    TicketWalletTitle(title: ticket.title, untitledKey: ticket.untitledKey)
                        .cyText(.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(CYDS.Space.x3)
                        .accessibilitySortPriority(1)
                }
            }
            .clipShape(shape)
            .contentShape(shape)
    }
    private var headerBadges: some View {
        HStack(spacing: CYDS.Space.x2) {
            if let typeKey = ticket.walletTypeKey {
                Label {
                    Text(LocalizedStringKey(typeKey))
                } icon: {
                    Image(systemName: kindSymbol).accessibilityHidden(true)
                }
                .cyText(.caption)
                .foregroundStyle(Color.white)
                .padding(.horizontal, CYDS.Space.x2)
                .padding(.vertical, CYDS.Space.x1)
                .cyGlass(in: Capsule())
                // Without a session time the sub-line opens with the same type; VoiceOver read it twice (场次、场次).
                .accessibilityHidden(ticket.walletSessionLine == nil)
            }
            Spacer(minLength: 0)
            if ticket.isUpcoming || ticket.isRefunding || ticket.clearedFlag != nil {
                TicketWalletCardTag(ticket: ticket)
                    .background(CYDS.Tone.card.opacity(0.88), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }
        }
        .padding(CYDS.Space.x3)
    }
    var body: some View {
        let dimmed = ticket.status == .cancelled || ticket.status == .expired || ticket.isWalletLocked
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            // a11y-dt r3 run 108: only the art dims on a cancelled / expired card; the text keeps full contrast.
            Group {
                coverBand
                TicketWalletPerforation()
            }
            .saturation(dimmed ? 0 : 1)
            .opacity(dimmed ? 0.5 : 1)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if typeSize.isAccessibilitySize {
                    TicketWalletTitle(title: ticket.title, untitledKey: ticket.untitledKey)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilitySortPriority(1)
                }
                if ticket.clearedFlag == nil { completionCaption }
                if let date = ticket.participateDate, !date.isEmpty {
                    QuestifyMetadataLine(label: "ticketWallet.participateDate", value: Self.participateDateText(date), systemImage: "calendar")
                }
                if ticket.walletSessionLine == nil, let place = ticket.addressName, !place.isEmpty {
                    QuestifyMetadataLine(label: "ticketWallet.place", value: place, systemImage: "mappin.and.ellipse")
                }
                if ticket.needsScheduleSync {
                    Label { Text("ticketWallet.p2.notice.scheduleSync").fixedSize(horizontal: false, vertical: true) }
                        icon: { Image(systemName: "clock.arrow.circlepath").accessibilityHidden(true) }
                        .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("ticketWallet.scheduleSync.\(ticket.id)")
                }
                if ticket.action != .detail {
                    Label { Text(LocalizedStringKey(ticket.sourceNoticeKey)).fixedSize(horizontal: false, vertical: true) }
                        icon: { Image(systemName: "info.circle").accessibilityHidden(true) }
                        .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("ticketWallet.sourceNotice.\(ticket.id)")
                }
                if ticket.walletTypeKey != nil || ticket.showsSharedParty || ticket.exploreProgress != nil {
                    // MP card sub-line: 类型 · 剩 N 天, then 已核销 x/y 家 and N 大 M 小同享 (signup/index.js walletCard).
                    TicketWalletSubline(ticket: ticket, typeKey: ticket.walletTypeKey)
                        .accessibilityIdentifier("ticketWallet.subline.\(ticket.id)")
                }
                if showsPendingOrderAction {
                    Label { Text("ticketPendingOrder.open", tableName: "TicketPendingOrder") } icon: { Image(systemName: "list.bullet.rectangle") }
                        .cyText(.label).foregroundStyle(CYDS.Tone.link)
                }
                // PLY-21-15: no decorative QR glyph; the code is only on the pass.
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, CYDS.Space.x2)
        .accessibilityElement(children: .combine)
        .accessibilityValue(dimmedStatusText)
    }
    /// a11y-dt r3: the dimmed card (cancelled / expired) is only a visual cue; VoiceOver hears the status as the value.
    private var dimmedStatusText: Text {
        switch ticket.status {
        case .cancelled: return Text("ticketWallet.status.cancelled")
        case .expired: return Text("ticketWallet.status.expired")
        default: return Text(verbatim: "")
        }
    }
    /// Completed shows 已通关. Absent hides that line. A non-boolean shows an em dash.
    @ViewBuilder private var completionCaption: some View {
        if let completionReader, completionReader.topicCompleted(ticket) == true {
            let label = String(localized: LocalizedStringResource("mpfresh.ticketWallet.filter.completed", table: "MpFresh", locale: locale))
            CYSemanticStatusBadge(.approved, title: label)
                .accessibilityIdentifier("ticketWallet.topicCompleted.\(ticket.id)")
        } else if let completionReader, completionReader.topicCompleted(ticket) == nil, ticket.topicCompletion == .unknown {
            let label = String(localized: LocalizedStringResource("mpfresh.ticketWallet.completion.unknown", table: "MpFresh", locale: locale))
            CYSemanticStatusBadge(.neutral, title: label)
                .accessibilityLabel(Text("mpfresh.ticketWallet.completion.unknownLabel", tableName: "MpFresh"))
                .accessibilityIdentifier("ticketWallet.topicCompleted.unknown.\(ticket.id)")
        }
    }
}

/// The pass perforation between the cover and the facts: a dashed hairline with crisp stub-edge notches.
private struct TicketWalletPerforation: View {
    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            Circle().fill(CYDS.Tone.bg).frame(width: 8, height: 8)
            GeometryReader { proxy in
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0.5))
                    path.addLine(to: CGPoint(x: proxy.size.width, y: 0.5))
                }
                .stroke(CYDS.Tone.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            .frame(height: 1)
            Circle().fill(CYDS.Tone.bg).frame(width: 8, height: 8)
        }
        .accessibilityHidden(true)
    }
}

/// Separate wallet stack header for 城市定向 and 自由探索 with rolling ticket count.
private struct TicketWalletBucketHeader: View {
    let titleKey: LocalizedStringKey
    let systemImage: String
    let count: Int
    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            Label { Text(titleKey) } icon: { Image(systemName: systemImage).accessibilityHidden(true) }
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
            Spacer(minLength: 0)
            Text(verbatim: "\(count)")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .cyNumericRoll(Double(count))
        }
        .textCase(nil)
    }
}

/// MP F13 tag. Upcoming「M月D日开始」(or 即将开始), 退款中, 已通关 / 未通关; nothing otherwise.
struct TicketWalletCardTag: View {
    let ticket: TicketWalletTicket
    @Environment(\.locale) private var locale

    var body: some View {
        if ticket.isUpcoming {
            if let soon = Self.startsSoon(ticket) {
                // Design pass me (P2, P5): within a day of the start the tag ticks down like the event's Live Activity.
                let color = CYStatusKind.pending.foregroundColor
                HStack(spacing: CYDS.Space.x1 + 2) {
                    Circle()
                        .fill(color)
                        .frame(width: 6, height: 6)
                    HStack(spacing: 4) {
                        Text("passme.ticket.startsIn")
                        CYCountdown(until: soon, style: nil, tint: color)
                    }
                    .cyText(.label)
                    .foregroundStyle(color)
                }
                .padding(.horizontal, CYDS.Space.x2 + 2)
                .padding(.vertical, CYDS.Space.x1)
                .background(
                    RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        .fill(color.opacity(0.14))
                )
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("ticketWallet.startsIn.\(ticket.id)")
            } else if let start = ticket.upcomingStartMonthDay {
                CYSemanticStatusBadge(
                    .pending,
                    title: appLocalized("ticketWallet.tag.startsOn \(start.month) \(start.day)", locale: locale)
                )
                .accessibilityLabel(Text("ticketWallet.tag.startsOn.a11y \(PageTemplateVoiceOver.monthDay(month: start.month, day: start.day))"))
            } else {
                CYSemanticStatusBadge(.pending, title: appLocalized("ticketWallet.tag.upcoming", locale: locale))
            }
        } else if ticket.isRefunding {
            CYSemanticStatusBadge(.completed, title: appLocalized("ticketWallet.tag.refunding", locale: locale))
        } else if let cleared = ticket.clearedFlag {
            CYSemanticStatusBadge(
                cleared ? .approved : .neutral,
                title: appLocalized(String.LocalizationValue(stringLiteral: cleared ? "ticketWallet.tag.cleared" : "ticketWallet.tag.notCleared"), locale: locale)
            )
            .accessibilityIdentifier("ticketWallet.topicCompleted.\(ticket.id)")
        }
    }
}

extension TicketWalletCardTag {
    /// The start time when `usableFrom` carries a clock time and it is less than 24 hours away; nil otherwise
    /// (date-only values keep the MP「M月D日开始」tag).
    static func startsSoon(_ ticket: TicketWalletTicket, now: Date = Date()) -> Date? {
        guard let text = ticket.usableFrom?.trimmingCharacters(in: .whitespaces), text.count > 10,
              let start = TicketWalletTicket.sourceDate(text) else { return nil }
        let interval = start.timeIntervalSince(now)
        return interval > 0 && interval < 86_400 ? start : nil
    }
}

/// 类型 · 剩 N 天 / 今天过期, then the MP wallet-card facts 已核销 x/y 家 and N 大 M 小同享.
/// Natural days in Beijing time, as the MP `passDaysLeft`. Upcoming and session tickets
/// show the type only (their time is on the stub lines). Party is only when a child shares the ticket.
struct TicketWalletSubline: View {
    let ticket: TicketWalletTicket
    let typeKey: String?
    var body: some View {
        line(spoken: false).font(.subheadline).foregroundStyle(.secondary)
            // G6-a11y: "已核销 2/5 家" was read "2 slash 5"; VoiceOver hears "2 of 5".
            .accessibilityLabel(line(spoken: true))
    }
    private func line(spoken: Bool) -> Text {
        var text: Text?
        func append(_ next: Text) {
            text = text.map { $0 + Text(verbatim: " · ") + next } ?? next
        }
        if let typeKey { append(head(typeKey)) }
        if let progress = ticket.exploreProgress {
            append(spoken ? Text("g6a11y.ticketWallet.redeemed \(progress.redeemed) \(progress.required)")
                          : Text("ticketWallet.explore.redeemed \(progress.redeemed) \(progress.required)"))
        }
        if ticket.showsSharedParty, let party = ticket.party {
            append(Text("ticketWallet.party.share \(party.adultCount) \(party.childCount)"))
        }
        return text ?? Text(verbatim: "")
    }
    private func head(_ typeKey: String) -> Text {
        // MP P-27 `sessionLine`: a session card reads「M月D日 HH:mm · 地点」; only without a start time 场次 · 剩 N 天.
        if let session = ticket.walletSessionLine { return Text(verbatim: session) }
        guard let days = ticket.walletDaysLeft else { return Text(LocalizedStringKey(typeKey)) }
        if days == 0 {
            return Text(LocalizedStringKey(typeKey)) + Text(verbatim: " · ") + Text("ticketWallet.subline.today")
        }
        return Text(LocalizedStringKey(typeKey)) + Text(verbatim: " · ") + Text("ticketWallet.subline.daysLeft \(days)")
    }
}

extension TicketWalletTicket {
    /// Strict separation between 自由探索 (`lane == .route && productType == 2`) and 城市定向 wallets.
    var isFreeExploreWallet: Bool { lane == .route && productType == 2 }

    /// MP `wType`: 城市定向 / 自由探索 for route tickets, 场次 for sessions. Unknown lane → nil (no sub-line).
    var walletTypeKey: String? {
        switch lane {
        case .route?: return productType == 2 ? "ticketWallet.type.explore" : "ticketWallet.type.route"
        case .activity?: return "ticketWallet.type.session"
        case nil: return nil
        }
    }
    /// MP signup `sessionLine`: start (`yyyy-MM-dd HH:mm`, Beijing) in the user's locale, then the place.
    /// Nil for route tickets, upcoming tickets and sessions without a start time.
    var walletSessionLine: String? {
        guard lane == .activity, !isUpcoming, let raw = startDate else { return nil }
        let digits = raw.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard digits.count >= 5 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let parts = DateComponents(year: digits[0], month: digits[1], day: digits[2], hour: digits[3], minute: digits[4])
        guard let start = calendar.date(from: parts) else { return nil }
        var style = Date.FormatStyle().month(.abbreviated).day().hour().minute()
        style.timeZone = calendar.timeZone
        let when = start.formatted(style)
        guard let place = addressName?.trimmingCharacters(in: .whitespacesAndNewlines), !place.isEmpty else { return when }
        return when + " · " + place
    }
    /// Whole days from today to `usableUntil` (Beijing calendar). Nil when upcoming, a session ticket, or no date.
    var walletDaysLeft: Int? {
        guard !isUpcoming, lane == .route, let until = TicketWalletTicket.sourceDate(usableUntil ?? endDate) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()), to: calendar.startOfDay(for: until)).day
        return days.map { max(0, $0) }
    }
}

/// Full-width white pill at the foot of a ticket card. Not a separate button: the card handles the tap.
private struct TicketWalletCardAction: View {
    let title: Text
    let systemImage: String
    init(title: LocalizedStringKey, systemImage: String) { self.title = Text(title); self.systemImage = systemImage }
    init(title: Text, systemImage: String) { self.title = title; self.systemImage = systemImage }
    var body: some View {
        OrderPillLabel(title: title, systemImage: systemImage, fullWidth: true)
    }
}
