import SwiftUI
import UIKit

/// Inject an observable session adapter; this view deliberately does not own root navigation.
@MainActor
struct MerchantHomeView<Reader: MerchantReading>: View {
    @ObservedObject var reader: Reader
    var marketingModel: MerchantMarketingCoordinator? = nil
    var marketingDestination: ((MerchantInsightDestination) -> AnyView)? = nil
    var openApplication: (() -> Void)? = nil
    /// Parity merchant/index P1: the signed-out gate's 登录 (source `index.wxml:12-14`). Nil hides the button.
    var openSignIn: (() -> Void)? = nil
    var operationsReader: (any MerchantOperationsReading)? = nil
    var operationsDestinationFactory: ((MerchantOperationsDestination, MerchantOperationsAccess) -> AnyView)? = nil
    var businessReader: (any MerchantBusinessReading)? = nil
    var businessJournal: (any MerchantBusinessIntentStore)? = nil
    var contentService: (any MerchantContentServing)? = nil
    var cooperationFlowReader: (any CoopFlowReading)? = nil
    var engagementReader: (any MerchantEngagementReading)? = nil
    var exportRecovery: (any MerchantExportRecoveryStoring)? = nil
    var showsRecordLinks = true
    var predictionReader: MerchantPredictionReader? = nil
    @Environment(\.merchantAccessObserver) private var merchantAccessObserver
    @StateObject private var access = MerchantLoadModel<MerchantAccess>()
    @StateObject private var dashboard = MerchantLoadModel<MerchantDashboard>()
    @StateObject private var todo = MerchantLoadModel<MerchantTodo>()
    @StateObject private var events = MerchantLoadModel<[MerchantEvent]>()
    @State private var childReturnRevision: UInt64 = 0
    /// True while a pushed child covers this root. SwiftUI may report the child leaving before or after the root
    /// re-appears; either way a return must cause exactly one fresh access read.
    @State private var coveredByChild = false
    /// Uptime at which the root re-appeared and its `.task` restarted. A child reported as leaving within the same
    /// pop transition is already covered by that read; any later return still refreshes.
    @State private var returnReadStartedAt: TimeInterval?

    var body: some View {
        ZStack {
            if !reader.isConfigured {
                merchantGate(systemImage: "network.slash", message: "auth.notConfigured")
            } else if !reader.isSignedIn {
                // MP index.wxml:12 cy-empty title="登录后查看经营台" cta="登录".
                merchantGate(systemImage: "person.crop.circle.badge.exclamationmark", message: "merchant.home.signIn", signIn: openSignIn)
            } else if access.loadedRevision == reader.sessionRevision, let identity = access.value {
                if identity.active {
                    MerchantWorkbench(reader: reader, access: identity, marketingModel: marketingModel, marketingDestination: marketingDestination, operationsReader: operationsReader, operationsDestinationFactory: operationsDestinationFactory, businessReader: businessReader, businessJournal: businessJournal, contentService: contentService, cooperationFlowReader: cooperationFlowReader, engagementReader: engagementReader, exportRecovery: exportRecovery, showsRecordLinks: showsRecordLinks, predictionReader: predictionReader, childReturnRevision: childReturnRevision, refreshAccess: reload, dashboard: dashboard, todo: todo, events: events, onChildReturn: { childReturned() })
                        .id("\(reader.sessionRevision):\(identity.merchantID ?? 0):\(identity.role?.rawValue ?? "")")
                } else {
                    // vf 12-11 · MP index.wxml:29-41 .rv-apply-state: one white cy-card (radius/pad 32rpx, 24rpx from the page
                    // edge): status text in --cy-text-secondary, then the 88rpx 查看申请进度 block (page-grey fill, radius
                    // 24rpx, 600 weight, arrow). 重新检查经营身份 stays beneath as the native refresh.
                    List {
                        Section {
                            let named = identity.merchantName?.isEmpty == false
                            VStack(alignment: .leading, spacing: MerchantMP.rpx(24)) {
                                VStack(alignment: .leading, spacing: MerchantMP.rpx(24)) {
                                    if let name = identity.merchantName, !name.isEmpty {
                                        Text(name)
                                            .cyText(.cardTitle)
                                            .foregroundStyle(MerchantMP.Palette.text)
                                    }
                                    Text(LocalizedStringKey(identity.application?.titleKey ?? "merchant.access.inactive"))
                                        .cyText(.body)
                                        .foregroundStyle(MerchantMP.Palette.text3)
                                        .accessibilityIdentifier("merchant.access.inactive")
                                }
                                .accessibilityElement(children: .combine)
                                .accessibilityAddTraits(named ? [.isHeader, .isStaticText] : .isStaticText)
                                if let openApplication {
                                    Button(action: openApplication) {
                                        // MP merchant/index/index.wxml:29-41: 查看申请进度.
                                        HStack(spacing: MerchantMP.rpx(8)) {
                                            Text("merchant.home.applicationProgress")
                                                .cyText(.body, weight: .semibold)
                                            Image(systemName: "chevron.right")
                                                .font(.footnote.weight(.semibold))
                                                .accessibilityHidden(true)
                                        }
                                        .foregroundStyle(MerchantMP.Palette.text)
                                        .frame(maxWidth: .infinity, minHeight: max(CYSpacing.minTouchTarget, MerchantMP.Metric.buttonHeight))
                                        .background(MerchantMP.Palette.page, in: RoundedRectangle(cornerRadius: MerchantMP.Metric.innerRadius, style: .continuous))
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.cyPressable)
                                    .pageTemplateControl(label: Text("merchant.home.applicationProgress"), traits: .isButton)
                                    .accessibilityIdentifier("merchant.onboarding.entry")
                                }
                            }
                            .padding(.vertical, MerchantMP.rpx(8))
                        }
                        .merchantMPListRow()
                        Section {
                            Button { Task { await reload() } } label: {
                                Text("merchant.refreshAccess").frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                            }
                            .buttonStyle(.cy(openApplication == nil ? CYButtonVariant.primary : CYButtonVariant.secondary, .l))
                            .pageTemplateControl(label: Text("merchant.refreshAccess"), traits: .isButton)
                            .accessibilityIdentifier("merchant.access.refresh")
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: CYSpacing.xs, leading: 0, bottom: CYSpacing.xs, trailing: 0))
                    }
                    .merchantMPPage()
                    .refreshable { await reload() }
                }
            } else if let error = access.errorKey {
                VStack(alignment: .leading, spacing: CYSpacing.lg) {
                    CYHeroHeader("merchant.title")
                    // Native restyle R3: the system unavailable state, one prominent action.
                    // MP index.wxml:16 当前身份不能查看经营台 + 申请入驻; :21-24 商家工作台加载失败 + reason + 重新加载.
                    ContentUnavailableView {
                        Label(LocalizedStringKey(error == "merchant.access.denied" ? "merchant.home.denied"
                                                 : (error == "auth.expired" ? error : "merchant.home.loadFailed")),
                              systemImage: error == "merchant.access.denied" ? "lock" : "exclamationmark.triangle")
                            .accessibilityIdentifier("merchant.access.error")
                    } description: {
                        if error != "merchant.access.denied" && error != "auth.expired" { Text(LocalizedStringKey(error)) }
                    } actions: {
                        if error != "merchant.access.denied" && error != "auth.expired" {
                            Button("merchant.gate.reload") { Task { await reload() } }
                                .buttonStyle(.cy(.primary, .l))
                                .accessibilityIdentifier("merchant.access.retry")
                        } else if error == "merchant.access.denied", let openApplication {
                            // Parity merchant/index P1: no merchant identity → 申请入驻 in place (source index.wxml:16-18).
                            Button("merchant.gate.apply", action: openApplication)
                                .buttonStyle(.cy(.primary, .l))
                                .accessibilityIdentifier("merchant.access.apply")
                        } else if error == "auth.expired", let openSignIn {
                            Button("auth.signIn", action: openSignIn)
                                .buttonStyle(.cy(.primary, .l))
                                .accessibilityIdentifier("merchant.access.signIn")
                        }
                    }
                }
                .padding(CYSpacing.pageHorizontal)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                CYSkeleton(variant: .merchantMetric)
                    .padding(CYSpacing.pageHorizontal)
                    .accessibilityIdentifier("merchant.access.loading")
                    .accessibilityLabel(Text("merchant.checkingAccess"))
            }
        }
        .appNavigationTitle("merchant.title")
        // verify-r1 2.8 / N-07: no centred 商家工作台 above the shop name (two titles). The title stays for the back
        // button of pages pushed from here.
        .modifier(MerchantHomeHiddenNavigationTitle())
        // vf 12-11: MP .rv-merchant page canvas --cy-color-bg-page (F3F4F4), flat, behind every state.
        .merchantMPPage()
        .themeDomain(.merchant)
        .tint(CYDomainPalette(.merchant).brand)
        // fix/r3-merchant-coop-b: brand-center / team / city-node dead-end states reuse these CTAs.
        .environment(\.merchantOpenApplication, openApplication)
        .environment(\.merchantOpenSignIn, openSignIn)
        .task(id: [reader.sessionRevision, childReturnRevision]) { await reload() }
        .onDisappear { coveredByChild = true; returnReadStartedAt = nil }
        .onAppear { if coveredByChild { coveredByChild = false; returnReadStartedAt = ProcessInfo.processInfo.systemUptime } }
    }
    private func childReturned() {
        if coveredByChild {
            // The child left first; the root's re-appearance starts the task once with the new id.
            coveredByChild = false; childReturnRevision &+= 1
        } else if let started = returnReadStartedAt, ProcessInfo.processInfo.systemUptime - started < 1 {
            returnReadStartedAt = nil
        } else {
            childReturnRevision &+= 1
        }
    }
    private func reload() async {
        await Self.refreshWorkbenchOnChildReturn(accessModel: access, dashboard: dashboard, todo: todo, events: events,
            reader: reader, businessReader: businessReader, observer: merchantAccessObserver)
    }

    @discardableResult
    static func reloadAccess(
        into access: MerchantLoadModel<MerchantAccess>,
        reader: Reader,
        observer: MerchantAccessObservationHook
    ) async -> MerchantLoadDisposition {
        // The old grant is not usable while access is being checked again.
        let observationToken = observer.begin()
        let disposition = await access.load(reader: reader, discardOldValue: true) { try await reader.merchantAccess() }
        if disposition == .completed, !access.isLoading, let observationToken {
            observer.complete(observationToken, access.value, access.errorKey)
        }
        return disposition
    }

    @discardableResult
    static func refreshWorkbenchOnChildReturn(
        accessModel: MerchantLoadModel<MerchantAccess>,
        dashboard: MerchantLoadModel<MerchantDashboard>,
        todo: MerchantLoadModel<MerchantTodo>,
        events: MerchantLoadModel<[MerchantEvent]>,
        reader: Reader,
        businessReader: (any MerchantBusinessReading)?,
        observer: MerchantAccessObservationHook
    ) async -> MerchantLoadDisposition {
        dashboard.clear(); todo.clear(); events.clear()
        let disposition = await reloadAccess(into: accessModel, reader: reader, observer: observer)
        guard disposition == .completed,
              reader.isConfigured,
              reader.isSignedIn,
              accessModel.loadedRevision == reader.sessionRevision,
              let identity = accessModel.value,
              identity.active else {
            return disposition
        }
        let revision = reader.sessionRevision
        func current() -> Bool {
            !Task.isCancelled && reader.isConfigured && reader.isSignedIn && reader.sessionRevision == revision &&
                !accessModel.isLoading && accessModel.loadedRevision == revision && accessModel.value == identity
        }
        guard current() else { return .cancelled }
        if identity.canReadDashboard {
            await dashboard.load(reader: reader) { try await reader.merchantDashboard(access: identity) }
            guard current() else { return .cancelled }
        }
        if identity.isOwner || identity.canReadAftercare {
            await MerchantWorkbenchTodoLoader.load(into: todo, reader: reader, access: identity, businessReader: businessReader)
            guard current() else { return .cancelled }
        }
        if identity.canReadEvents {
            await events.load(reader: reader) { try await reader.merchantEvents(access: identity) }
        }
        return current() ? disposition : .cancelled
    }

    private func merchantGate(systemImage: String, message: LocalizedStringKey, signIn: (() -> Void)? = nil) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.lg) {
            CYHeroHeader("merchant.title")
            ContentUnavailableView {
                Label(message, systemImage: systemImage)
            } actions: {
                if let signIn {
                    Button("auth.signIn", action: signIn)
                        .buttonStyle(.cy(.primary, .l))
                        .accessibilityIdentifier("merchant.gate.signIn")
                }
            }
        }
        .padding(CYSpacing.pageHorizontal)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

@MainActor
private struct MerchantWorkbench<Reader: MerchantReading>: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.merchantCoopCenterDestination) private var coopCenterDestination
    @ObservedObject var reader: Reader
    let access: MerchantAccess
    let marketingModel: MerchantMarketingCoordinator?
    let marketingDestination: ((MerchantInsightDestination) -> AnyView)?
    let operationsReader: (any MerchantOperationsReading)?
    let operationsDestinationFactory: ((MerchantOperationsDestination, MerchantOperationsAccess) -> AnyView)?
    let businessReader: (any MerchantBusinessReading)?
    let businessJournal: (any MerchantBusinessIntentStore)?
    let contentService: (any MerchantContentServing)?
    let cooperationFlowReader: (any CoopFlowReading)?
    let engagementReader: (any MerchantEngagementReading)?
    let exportRecovery: (any MerchantExportRecoveryStoring)?
    let showsRecordLinks: Bool
    let predictionReader: MerchantPredictionReader?
    let childReturnRevision: UInt64
    let refreshAccess: () async -> Void
    @ObservedObject var dashboard: MerchantLoadModel<MerchantDashboard>
    @ObservedObject var todo: MerchantLoadModel<MerchantTodo>
    @ObservedObject var events: MerchantLoadModel<[MerchantEvent]>
    let onChildReturn: () -> Void
    @Environment(\.merchantAuthoringDestination) private var merchantAuthoringDestination
    @Environment(\.coopFlowPreviewWrite) private var coopFlowWrite
    @Environment(\.merchantCoopInboxDestination) private var coopInboxDestination
    @Environment(\.merchantInboxSources) private var inboxSources
    @Environment(\.merchantCouponManagementDestination) private var couponManagementDestination
    @State private var operationsAccess: MerchantOperationsAccess?
    @State private var businessStatus: MerchantBusinessStatus?

    private var aftercareRoute: MerchantWorkbenchBusinessRoute? {
        guard access.canReadAftercare, let businessReader, let businessJournal else { return nil }
        return MerchantWorkbenchBusinessRoute(shortcut: .aftercare, reader: businessReader, journal: businessJournal)
    }

    /// Signed-in member id, not the merchant archive id. Coordinates stay nil:
    /// a refused location still queries candidates with topicId alone.
    private func chapterReplacementContext(access: MerchantAccess) -> MerchantChapterReplacementHostContext? {
        guard let contentService, let actor = (reader as? AppSession)?.account?.id, actor > 0 else { return nil }
        let scope: ChapterReplacementInvitationScope = (access.isOwner && access.allows(.projects)) ? .merchant : .currentMember
        return MerchantChapterReplacementHostContext(
            makeEffects: { contentService.chapterReplacementInvitationEffects(scope: scope, publisherProof: $0) },
            actorAccountID: actor, scope: scope, merchantAccess: access,
            loadPublisherProof: { topic in
                await contentService.chapterReplacementPublisherProof(topicID: topic, actorAccountID: actor, access: access)
            },
            coordinates: nil)
    }
    /// pq-last: the customer list mirrors the MP export strip and 我的分群 / 存为分群 with this reader.
    private var customerListEngagement: MerchantCustomerListEngagementSource? {
        guard let engagementReader, let exportRecovery else { return nil }
        return MerchantCustomerListEngagementSource(reader: engagementReader, exports: exportRecovery)
    }
    private func customerQueryDestination(source: any MerchantBusinessReading, journal: any MerchantBusinessIntentStore)
        -> (@MainActor (MerchantCustomerAppliedQuery) -> AnyView)? {
        guard let engagementReader, let exportRecovery else { return nil }
        let revision = reader.sessionRevision, merchant = access.merchantID
        return { selection in
            AnyView(MerchantCustomerQueryDestinationView(root: reader, source: source, engagement: engagementReader,
                journal: journal, exports: exportRecovery, selection: selection, revision: revision, merchantID: merchant))
        }
    }
    @Environment(\.nativeVerificationDestination) private var nativeVerificationDestination
    @State private var quickRoute: MerchantWorkbenchBusinessRoute?
    @State private var showsScan = false
    @State private var toastMessage: String?
    @State private var confirmsPause = false
    @State private var statusBusy = false
    /// MP scene merchant-more-menu: the 更多 half sheet, and the row picked in it (opened once the sheet is gone).
    @State private var showsMore = false
    @State private var pendingMoreItem: MerchantWorkbenchMoreItem?
    @State private var moreDestination: MerchantWorkbenchMoreItem?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var quickShortcuts: [MerchantWorkbenchBusinessShortcut] {
        guard let businessReader, let businessJournal else { return [] }
        return [.customers, .finance].filter {
            $0.isVisible(for: access) && MerchantWorkbenchBusinessRoute(shortcut: $0, reader: businessReader, journal: businessJournal) != nil
        }
    }
    private var showsScanAction: Bool { access.allows(.verify) && nativeVerificationDestination != nil }

    /// MP index.wxml:279-318 更多 rows, in source order, each behind the same grant as the source and a wired destination.
    private var moreItems: [MerchantWorkbenchMoreItem] {
        var items: [MerchantWorkbenchMoreItem] = []
        if access.allows(.coopManage), coopInboxDestination != nil { items.append(.coopInvites) }
        if aftercareRoute != nil { items.append(.aftercare) }
        let hasBusiness = businessReader != nil && businessJournal != nil
        if hasBusiness, access.allows(.verify) || access.allows(.verifyRecordRead) { items.append(.verifyRecords) }
        if showsScanAction { items.append(.manualCode) }
        if hasBusiness, access.allows(.verify) { items.append(.bundleReservations) }
        if access.allows(.finance) { items.append(.payoutAccount) }
        if access.allows(.couponManage), couponManagementDestination != nil { items.append(.coupons) }
        if access.allows(.profileWrite), operationsReader != nil { items.append(.brand) }
        return items
    }

    /// Native-only tools section (below 我的消息) has at least one row.
    private var showsOtherTools: Bool {
        if showsRecordLinks && (access.allows(.orders) || access.allows(.projects)) { return true }
        if businessReader != nil || marketingModel != nil || engagementReader != nil { return true }
        if merchantAuthoringDestination != nil || coopCenterDestination != nil { return true }
        return contentService != nil || cooperationFlowReader != nil
    }

    /// Source onMoreItem: the sheet closes first, then the row's page opens (手输码 opens the verification screen,
    /// which holds the typed-code field; 退款售后 reuses the aftercare business route).
    private func openPendingMoreItem() {
        guard let item = pendingMoreItem else { return }
        pendingMoreItem = nil
        switch item {
        case .manualCode: showsScan = true
        case .aftercare: quickRoute = aftercareRoute
        default: moreDestination = item
        }
    }

    @ViewBuilder private func moreDestinationView(_ item: MerchantWorkbenchMoreItem) -> some View {
        switch item {
        case .coopInvites:
            if let coopInboxDestination {
                coopInboxDestination()
                    .onDisappear(perform: onChildReturn)
                    .cyPushedChrome(domain: .merchant)
            }
        case .verifyRecords:
            if let businessReader, let businessJournal {
                MerchantBusinessPage(reader: businessReader, journal: businessJournal, query: .verificationRecords)
                    .onDisappear(perform: onChildReturn)
                    .cyPushedChrome(domain: .merchant)
            }
        case .bundleReservations:
            if let businessReader {
                MerchantBundleReservationsView(reader: businessReader)
                    .onDisappear(perform: onChildReturn)
                    .cyPushedChrome(domain: .merchant)
            }
        case .payoutAccount:
            MerchantPayoutAccountView()
                .cyPushedChrome(domain: .merchant)
        case .coupons:
            if let couponManagementDestination {
                couponManagementDestination()
                    .onDisappear(perform: onChildReturn)
                    .cyPushedChrome(domain: .merchant)
            }
        case .brand:
            if let operationsReader {
                operationsHome(operationsReader)
            }
        case .aftercare, .manualCode:
            Text("merchant.business.stale")
        }
    }

    /// 品牌中心 (MerchantOperationsHomeView), shared by the header avatar and the 更多 row.
    @ViewBuilder private func operationsHome(_ operationsReader: any MerchantOperationsReading) -> some View {
        MerchantOperationsHomeView(reader: operationsReader, destinationFactory: operationsDestinationFactory)
            // MC8-19-1: 看公开主页 from the workbench 品牌中心 too.
            .environment(\.merchantPublicHomePreview, (reader as? AppSession).map { s in
                { owner in AnyView(PublicMerchantHomeView(target: .ownerMemberID(owner), context: s.publicMerchantHomeContext)) }
            })
            .environment(\.merchantPerkTemplatesDestination, cooperationFlowReader.map { flowReader in
                { AnyView(MerchantPerkTemplatesHost(reader: flowReader, executor: coopFlowWrite?.executor())) }
            })
            .environment(\.merchantReviewsDestination, businessReader.flatMap { reader in businessJournal.map { journal in
                { AnyView(MerchantBusinessPage(reader: reader, journal: journal, query: .reviews(page: 1)).cyPushedChrome(domain: .merchant)) }
            } })
            .id(operationsReader.scope)
            .onDisappear(perform: onChildReturn)
            .cyPushedChrome(domain: .merchant)
    }

    var body: some View {
        // Source pages/merchant/index order (pp5): hero (Hi，name, status pill, avatar, 累计收入), quick actions (扫码 /
        // 客户 / 财务 / 更多 → 更多 sheet), aftercare + predict reminders, 项目, 我的消息; native-only tools trail below.
        ScrollViewReader { _ in
        List {
            Section {
                let displayName = access.merchantName.flatMap { $0.isEmpty ? nil : $0 } ?? appLocalized("merchant.store", locale: locale)
                // vf 12-11 · MP pages/merchant/index/index.wxml:45-87 + index.wxss .rv-hero: no card, straight on the
                // F3F4F4 page. Row 1: 「Hi，name」 38rpx regular (2 lines max) + 营业中/已打烊 pill under it, 112rpx round
                // avatar right (gap 24rpx, margin-bottom 48rpx). Row 2: 累计收入 centred (26rpx label, 88rpx regular amount).
                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: MerchantMP.rpx(24)) {
                        VStack(alignment: .leading, spacing: MerchantMP.rpx(12)) {
                            Text("merchant.home.greeting \(displayName)")
                                .cyText(.sectionTitle, weight: .regular)
                                .foregroundStyle(MerchantMP.Palette.text)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("merchant.store.name")
                            workbenchStatusPill
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        workbenchAvatar(displayName)
                    }
                    if access.canReadDashboard {
                        // MP index.wxml:72-87 累计收入 (always in place, ¥0.00 until the read lands) + 收入没更新成功 + 重新加载此部分.
                        MerchantWorkbenchRevenueZone(revenue: dashboard.value?.revenue, errorKey: dashboard.errorKey,
                                                     retry: { Task { await loadDashboard() } })
                            .padding(.top, MerchantMP.rpx(48) + MerchantMP.rpx(32))
                            .padding(.bottom, MerchantMP.rpx(48))
                            .accessibilityIdentifier("merchant.dashboard.revenue")
                    } else {
                        // .rv-hero--no-revenue keeps the first-screen composition (padding-bottom 200rpx).
                        Color.clear.frame(height: MerchantMP.rpx(48) + MerchantMP.rpx(200))
                            .accessibilityHidden(true)
                    }
                }
                .padding(.top, MerchantMP.rpx(16))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: MerchantMP.Metric.pageX, bottom: 0, trailing: MerchantMP.Metric.pageX))
            }
            if showsScanAction || !quickShortcuts.isEmpty || !moreItems.isEmpty {
                Section {
                    // At accessibility sizes the four circles wrap to two columns instead of clipping.
                    (dynamicTypeSize.isAccessibilitySize ? AnyLayout(GridFlowLayout()) : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Space.s2))) {
                        if showsScanAction {
                            MerchantQuickCircleAction(title: "merchant.workbench.scan", systemImage: "qrcode.viewfinder", primary: true) { showsScan = true }
                                .accessibilityIdentifier("merchant.workbench.scan")
                        }
                        ForEach(Array(quickShortcuts.enumerated()), id: \.element.id) { index, shortcut in
                            MerchantQuickCircleAction(title: LocalizedStringKey(shortcut.shortTitleKey), systemImage: shortcut.symbol, primary: !showsScanAction && index == 0) {
                                if let businessReader, let businessJournal {
                                    quickRoute = MerchantWorkbenchBusinessRoute(shortcut: shortcut, reader: businessReader, journal: businessJournal)
                                }
                            }
                            .accessibilityIdentifier("merchant.workbench.direct." + shortcut.rawValue)
                        }
                        // MP index.wxml:110-115 + 276-321: 更多 opens the half-height 更多 sheet (scene merchant-more-menu).
                        if !moreItems.isEmpty {
                            MerchantQuickCircleAction(title: "merchant.workbench.more", systemImage: "ellipsis") { showsMore = true }
                                .accessibilityIdentifier("merchant.workbench.more.action")
                        }
                    }
                    // MP .rv-actions: padding 0 32rpx 96rpx, four 120rpx white circles spread edge to edge.
                    .padding(.bottom, MerchantMP.rpx(48))
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: MerchantMP.Metric.pageX, bottom: 0, trailing: MerchantMP.Metric.pageX))
            }
            // MP .rv-aftercare-alert: white 88rpx row on the page (radius 32rpx), red dot, 28rpx 600 text, chevron.
            MerchantWorkbenchReminders(todo: todo, access: access,
                aftercareRoute: aftercareRoute,
                predictionReader: predictionReader,
                settlement: marketingModel?.service)
                .merchantMPListRow()
            // MC8-01-1 / MC8-01-6: MP pages/merchant/index/index.wxml:134-200 puts 项目 cards right below reminders.
            MerchantWorkbenchProjectCards(reader: reader, access: access, reloadKey: childReturnRevision) {
                AnyView(MerchantProjectsView(reader: reader, contentService: contentService)
                    .onDisappear(perform: onChildReturn)
                    .cyPushedChrome(domain: .merchant))
            }
            // Parity merchant/index P1 (我的消息): conversations + received coop invites + business events, newest three.
            // Replaces the owner-only 实时动态 list; the bottom 重新检查经营身份 button is gone (pull to refresh reloads).
            MerchantInboxPreviewSection(
                sources: inboxSources,
                events: access.canReadEvents ? events.value : nil,
                eventsSettled: !access.canReadEvents || events.errorKey != nil,
                eventsFailed: access.canReadEvents && events.errorKey != nil,
                canManageCoop: access.allows(.coopManage),
                reloadToken: childReturnRevision,
                eventDestination: inboxEventDestination)
                .merchantMPListRow()
            // pp5: native-only tools the mini-program workbench does not carry (its 更多 sheet holds only the eight MP rows);
            // they stay reachable here, below 我的消息, so the MP sections keep their order above.
            if showsOtherTools {
                Section("merchant.workbench.otherTools") {
                    if showsRecordLinks && access.allows(.orders) {
                        NavigationLink {
                            MerchantOrdersView(reader: reader)
                                .onDisappear(perform: onChildReturn)
                                .cyPushedChrome(domain: .merchant)
                        } label: { Label("merchant.orders", systemImage: "receipt") }
                            .accessibilityIdentifier("merchant.orders.entry")
                    }
                    if showsRecordLinks && access.allows(.projects) {
                        NavigationLink {
                            MerchantProjectsView(reader: reader, contentService: contentService)
                                .onDisappear(perform: onChildReturn)
                                .cyPushedChrome(domain: .merchant)
                        } label: { Label("merchant.projects", systemImage: "calendar") }
                            .accessibilityIdentifier("merchant.projects.entry")
                    }
                    if let businessReader, let businessJournal {
                        NavigationLink {
                            MerchantBusinessHomeView(reader: businessReader, journal: businessJournal)
                                .environment(\.merchantAftercareEvidenceDependencies, aftercareEvidenceDependencies(journal: businessJournal))
                                .environment(\.merchantCustomerQueryDestination, customerQueryDestination(source: businessReader, journal: businessJournal))
                                .environment(\.merchantCustomerListEngagement, customerListEngagement)
                                .id(businessReader.scope)
                                .onDisappear(perform: onChildReturn)
                                .cyPushedChrome(domain: .merchant)
                        } label: { Label("merchant.business.title", systemImage: "building.2.crop.circle") }
                            .accessibilityIdentifier("merchant.business.open")
                    }
                    if let marketingModel {
                        // Source merchant tools expose this entry. Visibility is separate from service/AI/settlement grants.
                        MerchantMarketingEntry(model: marketingModel, isSourceVisible: true, suggestionDestination: marketingDestination,
                            recommendationOrigin: .init(merchantID: access.merchantID, readerScope: operationsReader?.scope))
                    }
                    if let merchantAuthoringDestination {
                        // Store AI drafts. Hidden until composition supplies an adopted authoring coordinator.
                        NavigationLink {
                            merchantAuthoringDestination()
                                .onDisappear(perform: onChildReturn)
                                .cyPushedChrome(domain: .merchant)
                        } label: { Label { Text("orphanMount.merchantAuthoring.entry", tableName: "OrphanMounts") } icon: { Image(systemName: "sparkles.rectangle.stack") } }
                        .accessibilityIdentifier("merchant.authoring.open")
                    }
                    if let engagementReader, let businessJournal, let exportRecovery {
                        NavigationLink {
                            MerchantEngagementHomeView(reader: engagementReader, journal: businessJournal,
                                exportRecovery: exportRecovery, businessReader: businessReader)
                                .id(engagementReader.scope)
                                .onDisappear(perform: onChildReturn)
                                .cyPushedChrome(domain: .merchant)
                        } label: { Label("merchant.engagement.title", systemImage: "person.2.crop.square.stack") }
                        .accessibilityIdentifier("merchant.engagement.open")
                    }
                    // MC7-12-2: 触达记录 (pages/merchant/crm-campaigns) as its own read-only page.
                    if let engagementReader, let businessJournal, let exportRecovery, access.allows(.crmRead) {
                        NavigationLink {
                            MerchantCampaignHistoryHost(reader: engagementReader, journal: businessJournal, exports: exportRecovery)
                                .id(engagementReader.scope)
                                .onDisappear(perform: onChildReturn)
                                .cyPushedChrome(domain: .merchant)
                        } label: { Label("merchant.campaigns.title", systemImage: "paperplane") }
                        .accessibilityIdentifier("merchant.campaigns.open")
                    }
                    if let contentService {
                        NavigationLink { MerchantContentHomeView(service: contentService)
                            .environment(\.merchantContentSupplyDestination, cooperationFlowReader.map { flowReader in
                                { source in AnyView(MerchantCooperationSupplyView(source: source, reader: flowReader)) }
                            })
                            .environment(\.merchantOfferWithdrawalDestination, cooperationFlowReader.map { flowReader in
                                let executor = (reader as? AppSession)?.offerWithdrawalExecutor
                                return { source in AnyView(MerchantOfferWithdrawalHostView(source: source, reader: flowReader, contentService: contentService, executor: executor)) }
                            })
                            .environment(\.merchantChapterReplacementContext, chapterReplacementContext(access: access))
                            .id(contentService.scope)
                            .onDisappear(perform: onChildReturn)
                            .cyPushedChrome(domain: .merchant)
                        } label: { Label("merchant.content.title", systemImage: "map") }
                            .accessibilityIdentifier("merchant.content.open")
                    }
                    if let coopCenterDestination {
                        NavigationLink {
                            coopCenterDestination(.plaza, nil)
                                .onDisappear(perform: onChildReturn)
                                .cyPushedChrome(domain: .merchant)
                        } label: { Label(mcc("merchantCoopCenter.title", locale), systemImage: "person.2.wave.2") }
                            .accessibilityIdentifier("merchant.coopCenter.open")
                    }
                    if let cooperationFlowReader {
                        NavigationLink {
                            CooperationFlowWorkbench(reader: cooperationFlowReader, operationScope: "MERCHANT")
                                .onDisappear(perform: onChildReturn)
                                .cyPushedChrome(domain: .merchant)
                        } label: { Label("cooprelation.tools", systemImage: "square.grid.2x2") }
                            .accessibilityIdentifier("merchant.cooperationFlows.open")
                    }
                }
                .merchantMPListRow()
            } else if !access.isOwner && !access.canReadAftercare && moreItems.isEmpty {
                Text("merchant.access.noReadSurfaces").foregroundStyle(.secondary)
            }
        }
        // vf 12-11: the MP merchant canvas (--cy-color-bg-page, flat, no glow); the nav bar keeps the page colour.
        .merchantMPPage()
        .navigationBarTitleDisplayMode(.inline)
        .listSectionSpacing(CYSpacing.xxl)
        .toolbar {
            // MC8-01-5 (index.js:1757-1764): share the store's public home (MP onShareAppMessage default).
            if access.active, access.ownerMemberID != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    MerchantPublicHomeShareButton(memberID: access.ownerMemberID, storeName: access.merchantName)
                }
            }
        }
        .navigationDestination(item: $quickRoute) { route in
            Group {
                if let businessReader, let businessJournal,
                   route.isCurrent(reader: businessReader, journal: businessJournal) {
                    // Source 财务 opens the settlement ledger (pages/merchant/ledger), as the business workspace does.
                    if route.shortcut == .finance {
                        MerchantLedgerSettlementOverview(reader: route.reader, journal: route.journal)
                            .environment(\.merchantR1CumulativeRevenue, dashboard.value.map { $0.revenue })
                            .onDisappear(perform: onChildReturn)
                    } else {
                        MerchantBusinessPage(reader: route.reader, journal: route.journal, query: route.shortcut.query)
                        .environment(\.merchantAftercareEvidenceDependencies, aftercareEvidenceDependencies(journal: route.journal))
                        .environment(\.merchantCustomerQueryDestination, customerQueryDestination(source: route.reader, journal: route.journal))
                        .environment(\.merchantCustomerListEngagement, customerListEngagement)
                        .id(route)
                        .onDisappear(perform: onChildReturn)
                    }
                } else {
                    Text("merchant.business.stale")
                }
            }
            .cyPushedChrome(domain: .merchant)
        }
        .navigationDestination(isPresented: $showsScan) {
            if let nativeVerificationDestination {
                nativeVerificationDestination()
                    .onDisappear(perform: onChildReturn)
                    .cyPushedChrome(domain: .merchant)
            }
        }
        // G11: the pause confirm is the design-system centred modal (MP cy-modal), buttons pinned.
        .cyModalConfirm(
            isPresented: $confirmsPause,
            title: appLocalized("merchant.status.pauseTitle", locale: locale),
            message: appLocalized("merchant.status.pauseMessage", locale: locale),
            cancelTitle: appLocalized("merchant.status.keepOpen", locale: locale),
            confirmTitle: appLocalized("merchant.status.pauseConfirm", locale: locale),
            isDestructive: true,
            onCancel: { confirmsPause = false },
            onConfirm: { confirmsPause = false; Task { await setBusinessStatus(.closed) } }
        )
        .cyToast(verbatimMessage: $toastMessage)
        // MP cy-scene-sheet variant half, title 更多 (tier 2 layered sheet, grabber, no ✕).
        .cyLayeredSheet(isPresented: $showsMore, detents: [.medium, .large], onDismiss: { openPendingMoreItem() }) {
            MerchantWorkbenchMoreMenu(items: moreItems) { item in
                pendingMoreItem = item
                showsMore = false
            }
        }
        .navigationDestination(item: $moreDestination) { item in
            moreDestinationView(item)
        }
        .navigationDestination(for: MerchantWorkbenchBusinessRoute.self) { route in
            Group {
                if let businessReader, let businessJournal,
                   route.isCurrent(reader: businessReader, journal: businessJournal) {
                    MerchantBusinessPage(reader: route.reader, journal: route.journal, query: route.shortcut.query)
                        .environment(\.merchantAftercareEvidenceDependencies, aftercareEvidenceDependencies(journal: route.journal))
                        .environment(\.merchantCustomerQueryDestination, customerQueryDestination(source: route.reader, journal: route.journal))
                        .environment(\.merchantCustomerListEngagement, customerListEngagement)
                        .id(route)
                        .onDisappear(perform: onChildReturn)
                } else {
                    Text("merchant.business.stale")
                }
            }
            .cyPushedChrome(domain: .merchant)
        }
        .refreshable {
            await refreshAccess()
            await loadBusinessStatus()
        }
        .task(id: "\(operationsReader?.scope.uuidString ?? "none"):\(childReturnRevision)") {
            await loadBusinessStatus()
        }
        }
    }
    /// MP .rv-biz: 营业中 (success) / 已打烊 (neutral) with its dot, under the greeting; toggles in place for profile
    /// writers (index.js toggleBusiness), otherwise opens 营业状态 or reads only.
    @ViewBuilder private var workbenchStatusPill: some View {
        if let businessStatus {
            let chip = CYStatusChip(
                LocalizedStringKey(businessStatus.titleKey),
                tone: businessStatus == .open ? .success : .neutral,
                systemImage: "circle.fill"
            ).singleLine()
                // G6-a11y: "Business status, Open" — the status was spoken twice (label and value).
                .accessibilityLabel(Text("merchant.operations.businessStatus"))
                .accessibilityValue(Text(LocalizedStringKey(businessStatus.titleKey)))
            if canToggleStatusInPlace {
                // Parity merchant/index P1: 营业中/已打烊 toggles in place (source index.js:168-236):
                // closing asks once (暂停营业？), opening goes straight through; the value is read back.
                Button {
                    if businessStatus == .open { confirmsPause = true } else { Task { await setBusinessStatus(.open) } }
                } label: {
                    chip.opacity(statusBusy ? 0.5 : 1)
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(statusBusy)
                .accessibilityHint(Text(businessStatus == .open ? "merchant.status.pauseHint" : "merchant.status.openHint"))
                .accessibilityIdentifier("merchant.store.businessStatus")
            } else if let operationsAccess, operationsAccess.allows(.businessStatus), let factory = operationsDestinationFactory {
                NavigationLink {
                    factory(.businessStatus, operationsAccess)
                        .onDisappear(perform: onChildReturn)
                } label: {
                    chip
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("merchant.store.businessStatus")
            } else {
                chip
                    .accessibilityIdentifier("merchant.store.businessStatus")
            }
        }
    }

    /// MP .rv-hero-avatar: 112rpx round store logo, no stroke (M-27); opens 品牌中心 for profile writers.
    @ViewBuilder private func workbenchAvatar(_ displayName: String) -> some View {
        // MC7-01-5: MP header store avatar (index.wxml:62) opens 品牌中心 for roles that can write the profile.
        if access.allows(.profileWrite), let operationsReader {
            NavigationLink {
                operationsHome(operationsReader)
            } label: {
                CYAvatarView(name: displayName, size: .lg)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("merchant.operations.title"))
            .accessibilityIdentifier("merchant.header.brandCenter")
        } else {
            CYAvatarView(name: displayName, size: .lg)
                .accessibilityHidden(true)
        }
    }
    private var canToggleStatusInPlace: Bool {
        guard let operationsReader, operationsReader.canSave, !operationsReader.isOfflineExample,
              let operationsAccess, operationsAccess.allows(.businessStatus),
              let merchantID = access.merchantID, merchantID > 0 else { return false }
        return true
    }
    private func setBusinessStatus(_ next: MerchantBusinessStatus) async {
        guard let operationsReader, let current = businessStatus, let merchantID = access.merchantID,
              let draft = try? MerchantStoreBusinessStatus(merchantID: merchantID, status: next),
              let baseline = try? MerchantStoreBusinessStatus(merchantID: merchantID, status: current) else { return }
        statusBusy = true
        defer { statusBusy = false }
        do {
            try await operationsReader.saveReviewed(.businessStatus(draft), baseline: .businessStatus(baseline))
        } catch is CancellationError {
            return
        } catch {
            toastMessage = appLocalized("merchant.status.updateFailed", locale: locale)
        }
        // Read back whatever the server now holds, success or not.
        await loadBusinessStatus()
    }
    private func loadBusinessStatus() async {
        guard let operationsReader, operationsReader.isConfigured, operationsReader.isAuthenticated else {
            operationsAccess = nil
            businessStatus = nil
            return
        }
        let scope = operationsReader.scope
        do {
            let opsAccess = try await operationsReader.access()
            guard !Task.isCancelled, operationsReader.scope == scope else { return }
            operationsAccess = opsAccess
            guard opsAccess.identity.allows(.basicRead) else {
                businessStatus = nil
                return
            }
            let doc = try await operationsReader.document(.businessStatus)
            guard !Task.isCancelled, operationsReader.scope == scope else { return }
            if case .draft(.businessStatus(let state)) = doc {
                businessStatus = state.status
            }
        } catch {
            // Non-fatal on hero header; operations tools remain available below.
        }
    }
    /// Source `goEvent`: an income event opens 账本 › 结算, a verify event 账本 › 核销. Other events have no page.
    private func inboxEventDestination(_ item: MerchantInboxItem) -> AnyView? {
        guard case .event(let type, _) = item.kind, type == "income" || type == "verify",
              access.allows(.finance) || access.allows(.verifyRecordRead), let businessReader else { return nil }
        return AnyView(MerchantLedgerSettlementOverview(reader: businessReader, journal: businessJournal, initialView: type == "income" ? .settlements : .redemptions)
            .environment(\.merchantR1CumulativeRevenue, dashboard.value.map { $0.revenue })
            .onDisappear(perform: onChildReturn)
            .cyPushedChrome(domain: .merchant))
    }
    private func aftercareEvidenceDependencies(journal: any MerchantBusinessIntentStore) -> MerchantAftercareEvidenceDependencies? {
        guard let engagementReader, let exportRecovery else { return nil }
        return .init(reader: engagementReader, journal: journal, recovery: exportRecovery)
    }
    private func loadDashboard() async {
        guard access.canReadDashboard else { return }
        await dashboard.load(reader: reader) { try await reader.merchantDashboard(access: access) }
    }
    private func loadTodo() async {
        await MerchantWorkbenchTodoLoader.load(into: todo, reader: reader, access: access, businessReader: businessReader)
    }
    private func loadEvents() async {
        guard access.canReadEvents else { return }
        await events.load(reader: reader) { try await reader.merchantEvents(access: access) }
    }
}

@MainActor enum MerchantWorkbenchTodoLoader {
    static func load<Reader: MerchantReading>(
        into model: MerchantLoadModel<MerchantTodo>,
        reader: Reader,
        access: MerchantAccess,
        businessReader: (any MerchantBusinessReading)?
    ) async {
        guard access.isOwner || access.canReadAftercare else { return }
        if !access.isOwner {
            guard access.canReadAftercare,
                  let businessReader,
                  businessReader.isConfigured,
                  businessReader.scope != nil else {
                await model.load(reader: reader, discardOldValue: true) {
                    throw APIError.notConfigured
                }
                return
            }
            let revision = reader.sessionRevision
            await model.load(reader: reader, discardOldValue: true) {
                let snapshot = try await businessReader.snapshot(.aftercare(.pending, page: 1), isCurrent: {
                    reader.isConfigured && reader.isSignedIn && reader.sessionRevision == revision
                })
                guard snapshot.access.merchantID == access.merchantID,
                      snapshot.access.allows("merchant:aftercare:read") else {
                    throw MerchantBusinessFailure.denied
                }
                guard let total = snapshot.document.total else { throw APIError.malformedResponse }
                return MerchantTodo(aftercareRefundCount: total)
            }
            return
        }
        await model.load(reader: reader) { try await reader.merchantTodo(access: access) }
    }
}

struct MerchantCountRow: View {
    let title: LocalizedStringKey
    let value: Int
    init(_ title: LocalizedStringKey, value: Int) { self.title = title; self.value = value }
    var body: some View {
        LabeledContent {
            Text(value, format: .number)
                .cyText(.sectionTitle, monospacedDigit: true)
                .foregroundStyle(CYColor.textPrimary)
        } label: {
            Text(title)
                .cyText(.body)
                .foregroundStyle(CYColor.textSecondary)
        }
    }
}

#Preview("MerchantCountRow · light") {
    List { MerchantCountRow("merchant.todo.verify", value: 12) }.preferredColorScheme(.light)
}
#Preview("MerchantCountRow · dark sanity") {
    List { MerchantCountRow("merchant.todo.verify", value: 12) }.preferredColorScheme(.dark)
}

@MainActor
struct MerchantSectionState<Value, Content: View>: View {
    @ObservedObject var model: MerchantLoadModel<Value>
    let retry: () -> Void
    let content: (Value) -> Content
    /// MP section-specific inline error title (cy-inline-error title=…); nil keeps the server reason only.
    var failureTitle: LocalizedStringKey? = nil
    var retryTitle: LocalizedStringKey = "action.retry"
    init(model: MerchantLoadModel<Value>, retry: @escaping () -> Void,
         failureTitle: LocalizedStringKey? = nil, retryTitle: LocalizedStringKey = "action.retry",
         @ViewBuilder content: @escaping (Value) -> Content) {
        self.model = model; self.retry = retry; self.content = content
        self.failureTitle = failureTitle; self.retryTitle = retryTitle
    }
    var body: some View {
        if let value = model.value {
            if model.isLoading { ProgressView("merchant.refreshing").cyText(.meta) }
            if let error = model.errorKey {
                Text("merchant.stale").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                MerchantInlineFailure(errorKey: error, retry: retry, title: failureTitle, retryTitle: retryTitle)
            }
            content(value)
        } else if let error = model.errorKey {
            MerchantInlineFailure(errorKey: error, retry: retry, title: failureTitle, retryTitle: retryTitle)
        } else { CYSkeleton(variant: .merchantMetric) }
    }
}

/// Source 4-up quick action: borderless circular fill, short label beneath (pages/merchant/index).
private struct MerchantQuickCircleAction: View {
    let title: LocalizedStringKey
    let systemImage: String
    var primary = false
    let action: () -> Void
    @ScaledMetric(relativeTo: .title3) private var scale: CGFloat = 1

    /// MP .rv-action-circle 120rpx (scaled with Dynamic Type).
    private var diameter: CGFloat { MerchantMP.rpx(120) * scale }

    var body: some View {
        // vf 12-11 · MP .rv-action: every circle is the white card fill (no black "primary" circle in the source),
        // a 44rpx cy-icon, 16rpx gap, 24rpx regular label in --cy-text-body.
        Button(action: action) {
            VStack(spacing: MerchantMP.rpx(16)) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(MerchantMP.Palette.text)
                    .frame(width: diameter, height: diameter)
                    .background(MerchantMP.Palette.surface, in: Circle())
                Text(title)
                    .cyText(.meta)
                    .foregroundStyle(MerchantMP.Palette.text2)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct MerchantInlineFailure: View {
    let errorKey: String
    let retry: () -> Void
    var title: LocalizedStringKey? = nil
    var retryTitle: LocalizedStringKey = "action.retry"
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            if let title, errorKey != "merchant.access.denied" && errorKey != "auth.expired" {
                Text(title)
                    .cyText(.label)
                    .foregroundStyle(CYColor.textPrimary)
            } else {
                Text(LocalizedStringKey(errorKey))
                    .cyText(.meta)
                    .foregroundStyle(CYColor.textSecondary)
            }
            if errorKey != "merchant.access.denied" && errorKey != "auth.expired" {
                Button(retryTitle, action: retry)
                    .buttonStyle(.cy(.secondary, .l))
                    .frame(minHeight: CYSpacing.minTouchTarget)
            }
        }
        .padding(.vertical, CYSpacing.xs)
    }
}

struct MerchantFailureView: View {
    let errorKey: String
    let identifier: String
    let retry: () -> Void
    /// MC7-28-4: MP 申请入驻 (`openApplication`) on the denied state. Nil hides it.
    var apply: (() -> Void)? = nil
    var body: some View {
        // Native restyle R3: the system unavailable state with a retry button.
        ContentUnavailableView {
            Label(LocalizedStringKey(errorKey), systemImage: errorKey == "merchant.access.denied" ? "lock" : "exclamationmark.triangle")
                .accessibilityIdentifier(identifier + ".error")
        } actions: {
            if errorKey == "merchant.access.denied", let apply {
                Button("merchant.gate.apply", action: apply)
                    .buttonStyle(.cy(.primary, .l))
                    .accessibilityIdentifier(identifier + ".apply")
            }
            if errorKey != "merchant.access.denied" && errorKey != "auth.expired" {
                Button("action.retry", action: retry)
                    .buttonStyle(.cy(.primary, .l))
                    .accessibilityIdentifier(identifier + ".retry")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(CYSpacing.pageHorizontal)
    }
}

/// Entry choices carry no grant. The existing page performs its own fresh authorization read.
enum MerchantWorkbenchBusinessShortcut: String, CaseIterable, Identifiable {
    case customers, finance, aftercare
    var id: String { rawValue }
    var query: MerchantBusinessQuery {
        switch self {
        case .customers: return .customers(.init())
        case .finance: return .overview
        case .aftercare: return .aftercare(.pending, page: 1)
        }
    }
    /// Source quick-action labels: 客户, 财务, 退款售后.
    var shortTitleKey: String {
        switch self {
        case .customers: return "merchant.workbench.customers"
        case .finance: return "merchant.workbench.finance"
        case .aftercare: return query.titleKey
        }
    }
    var symbol: String {
        switch self {
        case .customers: return "person.2"
        case .finance: return "list.bullet.rectangle"
        case .aftercare: return "arrow.uturn.backward.circle"
        }
    }
}

/// Freeze the original dependencies, including authorization generation, before navigation.
/// Leaving Home for a child does not replace this route; a changed context invalidates it.
struct MerchantWorkbenchBusinessRoute: Hashable {
    let shortcut: MerchantWorkbenchBusinessShortcut
    private let value: MerchantBusinessHomeRoute
    var reader: any MerchantBusinessReading { value.reader }
    var journal: any MerchantBusinessIntentStore { value.journal }
    @MainActor init?(shortcut: MerchantWorkbenchBusinessShortcut, reader: any MerchantBusinessReading,
                     journal: any MerchantBusinessIntentStore) {
        guard reader.isConfigured, reader.scope != nil else { return nil }
        self.shortcut = shortcut
        value = .init(target: .query(shortcut.query), reader: reader, journal: journal)
    }
    @MainActor func isCurrent(reader: any MerchantBusinessReading, journal: any MerchantBusinessIntentStore) -> Bool {
        value.isCurrent(reader: reader, journal: journal)
    }
}

@MainActor private struct MerchantCustomerQueryDestinationView<Reader: MerchantReading>: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var root: Reader
    let selection: MerchantCustomerAppliedQuery
    let journal: any MerchantBusinessIntentStore
    let exports: any MerchantExportRecoveryStoring
    @StateObject private var reader: MerchantCustomerQueryReader
    init(root: Reader, source: any MerchantBusinessReading, engagement: any MerchantEngagementReading,
         journal: any MerchantBusinessIntentStore, exports: any MerchantExportRecoveryStoring,
         selection: MerchantCustomerAppliedQuery, revision: UInt64, merchantID: Int?) {
        self.root = root; self.selection = selection; self.journal = journal; self.exports = exports
        _reader = StateObject(wrappedValue: .init(selection: selection, base: engagement, source: source, originCurrent: {
            root.isConfigured && root.isSignedIn && root.sessionRevision == revision && merchantID == selection.merchantID
        }))
    }
    var body: some View {
        Group {
            if reader.isCurrent {
                MerchantEngagementHomeView(reader: reader, journal: journal, exportRecovery: exports,
                    filter: selection.filter).id(selection.id)
            } else { Text("merchant.business.stale") }
        }
        .background(MerchantCustomerQueryOwnerAnchor(reader: reader).frame(width: 0, height: 0))
        .onAppear { if scenePhase != .active { reader.retire() } }
        .onChange(of: scenePhase) { _, phase in if phase != .active { reader.retire() } }
    }
}


/// Navigation into an existing child does not end this captured query owner.
/// Actual owner removal does, including when a modal covers the parent.
@MainActor struct MerchantCustomerQueryOwnerAnchor: UIViewControllerRepresentable {
    let reader: MerchantCustomerQueryReader
    final class Coordinator {
        weak var reader: MerchantCustomerQueryReader?
        init(_ reader: MerchantCustomerQueryReader) { self.reader = reader }
    }
    func makeCoordinator() -> Coordinator { Coordinator(reader) }
    func makeUIViewController(context: Context) -> UIViewController { UIViewController() }
    func updateUIViewController(_ controller: UIViewController, context: Context) {}
    static func dismantleUIViewController(_ controller: UIViewController, coordinator: Coordinator) { coordinator.reader?.retire() }
}


/// Two-column flow for the quick circles when text is at an accessibility size.
private struct GridFlowLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320, cell = width / 2
        let heights = subviews.map { $0.sizeThatFits(.init(width: cell, height: nil)).height }
        var total: CGFloat = 0
        for row in stride(from: 0, to: heights.count, by: 2) { total += heights[row..<min(row + 2, heights.count)].max() ?? 0 }
        return CGSize(width: width, height: total)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cell = bounds.width / 2; var y = bounds.minY
        for row in stride(from: 0, to: subviews.count, by: 2) {
            let slice = subviews[row..<min(row + 2, subviews.count)]
            let height = slice.map { $0.sizeThatFits(.init(width: cell, height: nil)).height }.max() ?? 0
            for (i, v) in slice.enumerated() {
                v.place(at: CGPoint(x: bounds.minX + CGFloat(i) * cell, y: y), anchor: .topLeading, proposal: .init(width: cell, height: height))
            }
            y += height
        }
    }
}


/// verify-r1 2.8: hides the inline navigation title on the workbench root (iOS 18+); earlier systems keep it.
private struct MerchantHomeHiddenNavigationTitle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.toolbar(removing: .title)
        } else {
            content
        }
    }
}


/// MP pages/merchant/index 更多 sheet rows (index.wxml:279-318), in source order.
private enum MerchantWorkbenchMoreItem: String, Hashable, Identifiable, CaseIterable {
    case coopInvites, aftercare, verifyRecords, manualCode, bundleReservations, payoutAccount, coupons, brand
    var id: String { rawValue }
    var titleKey: LocalizedStringKey {
        switch self {
        case .coopInvites: return "merchant.workbench.coopInvites"
        case .aftercare: return "merchant.business.aftercare"
        case .verifyRecords: return "merchant.business.verifications"
        case .manualCode: return "merchant.workbench.manualCodeShort"
        case .bundleReservations: return "merchant.bundleReservations.entry"
        case .payoutAccount: return "merchant.workbench.payoutAccount"
        case .coupons: return "merchant.workbench.coupons"
        case .brand: return "merchant.workbench.brandProfile"
        }
    }
    var systemImage: String {
        switch self {
        case .coopInvites: return "envelope"
        case .aftercare: return "arrow.uturn.backward.circle"
        case .verifyRecords: return "calendar"
        case .manualCode: return "keyboard"
        case .bundleReservations: return "clock"
        case .payoutAccount: return "building.columns"
        case .coupons: return "ticket"
        case .brand: return "storefront"
        }
    }
}

private extension View {
    /// Keeps the identifiers the rows had when they sat in the workbench list (literal ids, not catalog keys).
    @ViewBuilder func workbenchMoreRowID(_ item: MerchantWorkbenchMoreItem) -> some View {
        switch item {
        case .coopInvites: self.accessibilityIdentifier("merchant.coopInbox.open")
        case .aftercare: self.accessibilityIdentifier("merchant.workbench.direct.aftercare")
        case .verifyRecords: self.accessibilityIdentifier("merchant.workbench.verifyRecords")
        case .manualCode: self.accessibilityIdentifier("merchant.workbench.manualCode")
        case .bundleReservations: self.accessibilityIdentifier("merchant.workbench.bundleReservations")
        case .payoutAccount: self.accessibilityIdentifier("merchant.payoutAccount.open")
        case .coupons: self.accessibilityIdentifier("merchant.workbench.coupons")
        case .brand: self.accessibilityIdentifier("merchant.operations.open")
        }
    }
}

/// The 更多 half sheet: a title and one grouped card of rows. A tap hands the row back; the host closes the sheet.
private struct MerchantWorkbenchMoreMenu: View {
    let items: [MerchantWorkbenchMoreItem]
    let onSelect: (MerchantWorkbenchMoreItem) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Text("merchant.workbench.more")
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .accessibilityAddTraits(.isHeader)
                // vf 12-11 · MP .rv-more-list: plain rows straight on the white panel (no card on card), 40rpx icon,
                // 24rpx gap, 1rpx --cy-color-border-subtle between rows, no chevron.
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { MerchantMPDivider() }
                        Button { onSelect(item) } label: {
                            HStack(spacing: MerchantMP.rpx(24)) {
                                Image(systemName: item.systemImage)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(MerchantMP.Palette.text)
                                    .frame(width: MerchantMP.rpx(40) + MerchantMP.rpx(8), height: MerchantMP.rpx(40) + MerchantMP.rpx(8))
                                    .accessibilityHidden(true)
                                Text(item.titleKey)
                                    .cyText(.bodyCompact)
                                    .foregroundStyle(MerchantMP.Palette.text)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.vertical, MerchantMP.rpx(16))
                            .padding(.horizontal, MerchantMP.rpx(24))
                            .frame(minHeight: max(CYSpacing.minTouchTarget, MerchantMP.rpx(88)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.cyPressable)
                        .workbenchMoreRowID(item)
                    }
                }
            }
            .padding(.horizontal, MerchantMP.Metric.pageX)
            .padding(.vertical, MerchantMP.rpx(32))
        }
        .accessibilityIdentifier("merchant.workbench.moreSheet")
    }
}

/// MP index.wxml:74-87: 累计收入 is always in place (¥0.00 until the read lands, never a skeleton);
/// a failed read keeps the amount and adds 收入没更新成功 + 重新加载此部分.
private struct MerchantWorkbenchRevenueZone: View {
    let revenue: String?
    let errorKey: String?
    let retry: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var amount: String {
        let shown = MerchantMoney.display(revenue)
        return shown == "—" ? MerchantMoney.display("0") : shown
    }

    var body: some View {
        // vf 12-11 · MP .rv-revenue-zone: no card; 累计收入 centred (26rpx regular, --cy-text-secondary), the amount
        // 88rpx regular centred 8rpx below, then the inline failure 16rpx under it.
        VStack(spacing: MerchantMP.rpx(16)) {
            VStack(spacing: MerchantMP.rpx(8)) {
                Text("merchant.revenue")
                    .cyText(.label, weight: .regular)
                    .foregroundStyle(MerchantMP.Palette.text3)
                Text(verbatim: amount)
                    .cyText(.data2XL, weight: .regular)
                    .foregroundStyle(MerchantMP.Palette.text)
                    .contentTransition(.numericText())
                    .monospacedDigit()
                    .animation(reduceMotion ? nil : CYMotion.smooth, value: amount)
            }
            .frame(maxWidth: .infinity, minHeight: MerchantMP.rpx(104))
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            if let errorKey {
                MerchantInlineFailure(errorKey: errorKey, retry: retry,
                                      title: "merchant.home.dashboardFailed", retryTitle: "merchant.home.reloadPart")
            }
        }
        .frame(maxWidth: .infinity)
    }
}
