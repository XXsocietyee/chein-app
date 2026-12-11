import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins
#if canImport(UIKit)
import UIKit
#endif

@MainActor
struct RoamItemDetailView: View {
    let item: RoamMapItem
    let reader: any RoamReading
    let mediaScope: UUID
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    /// mp-nav r3: false when pushed (a poi-detail link landed on 首页): no nested stack, system back instead of 关闭.
    private let embedsNavigationStack: Bool
    @State private var originatingIdentity: RoamReadIdentity?
    private let stampDestination: (() -> AnyView)?
    private let posterDestination: ((RoamNodeDetail) -> AnyView)?
    private let eventDestination: ((RoamEventDestination) -> AnyView)?
    private let playerProfileDestination: ((Int) -> AnyView)?
    private let couponWalletDestination: (() -> AnyView)?
    @State private var eventNavigation: RoamEventNavigationSelection?
    @State private var routeTopicNavigation: RoamRouteTopicNavigationSelection?
    @State private var playerProfileNavigation: RoamPlayerProfileSelection?
    @State private var featuredActivityNavigation: RoamFeaturedActivitySelection?
    @State private var featuredCouponWalletNavigation: RoamFeaturedCouponWalletSelection?
    @State private var merchantReadSnapshot = UUID()
    @State private var eventPresentationID = UUID()
    @State private var eventIsVisible = false
    @State private var readsInForeground = false
    @State private var latestReaderID: ObjectIdentifier
    @State private var latestItem: RoamMapItem
    @State private var originatingReaderID: ObjectIdentifier
    @State private var originatingArea: RoamSearchArea?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cyCelebrationCenter) private var celebrations
    @Environment(\.scenePhase) private var scenePhase
    @State private var node: RoamNodeDetail?
    @State private var merchant: RoamMerchantDetail?
    @State private var merchantFailed = false
    @StateObject private var merchantRetry = RoamMerchantDetailRetryModel()
    @State private var readOwner = ManualMapReadTaskOwner()
    @State private var loading = false
    @State private var issue: RoamScreenIssue?
    /// 410 from city/nodes/{id}: 据点未开放或已下线, shown without a retry.
    @State private var nodeUnavailable = false
    @State private var generation = 0
    @StateObject private var poiActionModel = RoamPOIActionModel()
    @Environment(\.roamPOIActions) private var poiActions
    init(item: RoamMapItem, reader: any RoamReading, mediaScope: UUID = UUID(), makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil, stampDestination: (() -> AnyView)? = nil, posterDestination: ((RoamNodeDetail) -> AnyView)? = nil, eventDestination: ((RoamEventDestination) -> AnyView)? = nil, playerProfileDestination: ((Int) -> AnyView)? = nil, couponWalletDestination: (() -> AnyView)? = nil, embedsNavigationStack: Bool = true) {
        self.embedsNavigationStack = embedsNavigationStack
        self.stampDestination = stampDestination; self.posterDestination = posterDestination; self.eventDestination = eventDestination; self.playerProfileDestination = playerProfileDestination
        self.couponWalletDestination = couponWalletDestination
        _originatingReaderID = State(initialValue: ObjectIdentifier(reader)); _originatingArea = State(initialValue: reader.searchArea)
        _latestReaderID = State(initialValue: ObjectIdentifier(reader)); _latestItem = State(initialValue: item)
        self.mediaScope = mediaScope; self.makeExternalMaps = makeExternalMaps
        self.item = item; self.reader = reader; _originatingIdentity = State(initialValue: reader.identity)
    }
    /// The accepted child navigation keeps its original authority. Only this overview's
    /// reads suspend under coverage/background, and resume through its original task.
    private struct ReadKey: Hashable {
        let identity: RoamReadIdentity?
        let active: Bool
        let visit: UUID
    }
    /// RPOI-4: only once the node read succeeded and the place is open; nil link → copyable MP path (R9PublicShareButton).
    @ViewBuilder private var poiShareButton: some View {
        if let node, !nodeUnavailable {
            R9PublicShareButton(url: PublicContentShareLink.poi(id: node.id),
                                copyText: PublicContentShareLink.poiCopyText(id: node.id),
                                identifier: "roam.detail.share")
        }
    }
    private var readsActive: Bool { eventIsVisible && readsInForeground && scenePhase == .active && reader.isConfigured && isCurrent }
    private var readKey: ReadKey { .init(identity: reader.identity, active: readsActive, visit: eventPresentationID) }
    private var isCurrent: Bool { originatingIdentity != nil && reader.identity == originatingIdentity }
    private var eventScope: RoamEventNavigationScope? {
        guard isCurrent, ObjectIdentifier(reader) == originatingReaderID, ObjectIdentifier(reader) == latestReaderID, reader.searchArea == originatingArea else { return nil }
        return .init(readerID: ObjectIdentifier(reader), identity: reader.identity, area: reader.searchArea,
                     presentationID: eventPresentationID, isConfigured: reader.isConfigured)
    }
    private var currentPlace: RoamPlace? {
        if case .place(let value) = latestItem { return value }
        return nil
    }
    private var currentEvent: RoamEvent? {
        if case .event(let value) = latestItem { return value }
        return nil
    }
    private var currentRoute: RoamRouteNode? {
        if case .route(let value) = latestItem { return value }
        return nil
    }
    private var currentPlayer: RoamPlayer? {
        if case .player(let value) = latestItem { return value }
        return nil
    }
    var body: some View {
        let offeredReadVisit = eventPresentationID, offeredReadKey = readKey
        RoamItemDetailStack(embedded: embedsNavigationStack) {
            ZStack {
                if scenePhase != .active { Color.clear }
                else if !reader.isConfigured { RoamStatusView(issue: .notConfigured) }
                else if !isCurrent { RoamStatusView(issue: .unauthorized) }
                // MP cy-skeleton while the node reads; P10 says it in words.
                else if loading { CYSkeleton(variant: .detail, label: "roam.place.loading") }
                else if nodeUnavailable { RoamPOIUnavailableView { merchantRetry.cancel(); dismiss() } }
                // mp-states r3 (MP scene-roam-poi-detail wxml:4): a missing node is 找不到这个节点 · 返回地图, not a retry.
                else if issue == .notFound { RoamPOIMissingView { merchantRetry.cancel(); dismiss() } }
                // mp-states r3 (MP scene-roam-poi-detail wxml:2): a failed read is 节点无法打开 · 重试.
                else if let issue { RoamStatusView(issue: issue, retry: { startLoad(visit: offeredReadVisit) }, failureTitle: "roam.place.openFailed") }
                else { content }
            }
            .disabled(scenePhase != .active)
            // RPOI-6: the place's own name is the one (inline) title; 地点 only while the name is unknown.
            .modifier(RoamItemDetailTitle(name: displayName))
            .cyHideTabBar()
            .navigationDestination(item: $eventNavigation) { selection in
                if selection.mayRemainOpen(in: eventScope), let eventDestination {
                    eventDestination(selection.destination)
                } else {
                    RouteUnavailableState(identifier: "roamEvent.stale", title: Text("roamEvent.changed"))
                }
            }
            .navigationDestination(item: $routeTopicNavigation) { selection in
                if selection.mayRemainOpen(in: eventScope), let eventDestination {
                    // Reuse the existing full-topic factory, not the map-node ID.
                    eventDestination(.topic(selection.destination.topicID))
                } else {
                    RouteUnavailableState(identifier: "roamRouteTopic.stale", title: Text("roamEvent.changed"))
                }
            }
            .navigationDestination(item: $playerProfileNavigation) { selection in
                if selection.mayRemainOpen(in: eventScope), let playerProfileDestination {
                    playerProfileDestination(selection.memberID)
                } else {
                    RouteUnavailableState(identifier: "roamPlayerProfile.stale", title: Text("roamEvent.changed"))
                }
            }
            .navigationDestination(item: $featuredActivityNavigation) { selection in
                if selection.mayRemainOpen(in: eventScope, snapshotID: merchantReadSnapshot), let eventDestination {
                    eventDestination(.activity(selection.target.activityID))
                } else {
                    RouteUnavailableState(identifier: "roamFeaturedActivity.stale", title: Text("roamEvent.changed"))
                }
            }
            .navigationDestination(item: $featuredCouponWalletNavigation) { selection in
                if selection.mayRemainOpen(in: eventScope, snapshotID: merchantReadSnapshot), let couponWalletDestination {
                    couponWalletDestination()
                } else {
                    RouteUnavailableState(identifier: "roamFeaturedCouponWallet.stale", title: Text("roamEvent.changed"))
                }
            }
            .toolbar {
                if embedsNavigationStack {
                    ToolbarItem(placement: .confirmationAction) { Button("roam.close") { merchantRetry.cancel(); dismiss() } }
                }
                // RPOI-4 (r10; MP subpackageRoam/poi-detail/index.js:52-66 onShareAppMessage): share the loaded place
                // as the reviewed universal link (docs/release/aasa.json lists /subpackageRoam/poi-detail/index).
                // design-r2-roam (P15): the share now sits in the place header's pill row (`placeHeader`).
            }
            .task(id: offeredReadKey) {
                guard !Task.isCancelled, offeredReadKey.active, offeredReadKey == readKey, readsActive else { return }
                readOwner.activate(); await load()
            }
            .onAppear {
                eventPresentationID = UUID(); eventIsVisible = true; readsInForeground = scenePhase == .active
                if scenePhase == .active { readOwner.activate() }
            }
            .onChange(of: scenePhase) { _, phase in
                readsInForeground = phase == .active
                if phase != .active { eventPresentationID = UUID(); suspendReads() }
            }
            .onChange(of: ObjectIdentifier(reader)) { _, value in
                latestReaderID = value; eventPresentationID = UUID(); merchantRetry.cancel()
                eventNavigation = nil; routeTopicNavigation = nil; playerProfileNavigation = nil; featuredActivityNavigation = nil; featuredCouponWalletNavigation = nil
            }
            .onChange(of: item) { _, value in
                poiActionModel.reset()
                latestItem = value; eventPresentationID = UUID(); merchantRetry.cancel()
                eventNavigation = nil; routeTopicNavigation = nil; playerProfileNavigation = nil; featuredActivityNavigation = nil; featuredCouponWalletNavigation = nil
            }
            .onChange(of: reader.identity) { _, _ in merchantRetry.cancel(); eventNavigation = nil; routeTopicNavigation = nil; playerProfileNavigation = nil; featuredActivityNavigation = nil; featuredCouponWalletNavigation = nil }
            .onChange(of: reader.searchArea) { _, _ in merchantRetry.cancel(); eventNavigation = nil; routeTopicNavigation = nil; playerProfileNavigation = nil; featuredActivityNavigation = nil; featuredCouponWalletNavigation = nil }
            .onDisappear { eventIsVisible = false; readsInForeground = false; eventPresentationID = UUID(); suspendReads() }
        }
        // This sheet sits above RoamBrowserView's celebration layer, so a stamp made from here re-hosts the slam.
        .cyStampOverlay(celebrations)
        .privacySensitive()
        .presentationDragIndicator(.visible)
        .cyPlayerSheetGlass()
        .accessibilityIdentifier("roam.detail")
    }
    private var displayName: String? {
        let raw = (node?.name ?? item.title).trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? nil : raw
    }
    private var content: some View {
        List {
            // design-r2-roam (P15): a loaded place reads name → category · area → live status, then the pill row.
            if let place = currentPlace, let node, !nodeUnavailable {
                Section {
                    placeHeader(place: place, node: node)
                    if reader.isOfflineExample { Text("roam.offlineExample").cyText(.meta) }
                }
                .accessibilityIdentifier("roam.place.header")
            } else {
                Section {
                    Label(item.kindLabel, systemImage: item.symbol)
                    if case .place(let place) = item, place.isDemoBrowse { demoBrowseNotice(place) }
                    if reader.isOfflineExample { Text("roam.offlineExample").cyText(.meta) }
                }
            }
            switch item {
            case .place(let place): placeContent(place)
            case .route(let route): routeContent(route)
            case .event(let event): eventContent(event)
            case .player(let player): playerContent(player)
            }
        }
        .cyGroupedSurface()
        // vf 12-11 (MP scene-roam-poi-detail/index.wxss): `.poi-section__title` is section-title (36rpx) 700 in
        // text-primary, not a small grey caps header.
        .headerProminence(.increased)
        // MP `.pd-shell` is flat bg-page (black): no ambient glow behind the list.
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg.ignoresSafeArea())
    }
    @ViewBuilder private func placeContent(_ place: RoamPlace) -> some View {
        if eventScope != nil, currentPlace == place {
            Section {
                RoamPlaceReadStatusLabel(status: place.readStatus)
            }.accessibilityIdentifier("roamPlaceRead.detail")
        }
        if let node {
            // pp11 poi-detail — MP scene-roam-poi-detail order, top to bottom: tags of a node without a merchant →
            // 店铺相册 → merchant hero → 招牌主推 → node card + 收藏 / 导航 / 投一张 → 商家信息无法打开 → 品牌故事 →
            // 基本信息 → 地点详情 → 玩家评价 → footer CTA (我的进度: check-in, pending recovery, 核销码).
            if merchant == nil, !merchantFailed, let tags = node.tags {
                Section { Text(verbatim: tags).cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
                    .accessibilityIdentifier("pp11.poiDetail.tags")
            }
            if let merchant { merchantHeroContent(merchant) }
            Section {
                RoamPOINodeParityCard(node: node, stampDestination: place.isDemoBrowse ? nil : stampDestination, showsFavorite: poiActions == nil && !place.isDemoBrowse)
                // MP wxml:47-55 node action row: 收藏 / 导航 (暂无导航 is the card's line) / 投一张.
                if !place.isDemoBrowse { poiNodeActions(place: place, node: node) }
            }
            if let merchant { merchantContent(merchant) }
            else if merchantFailed {
                merchantRetrySection(node: node)
            }
            Section("roam.about") {
                if let text = node.description ?? place.description { Text(verbatim: text) }
                // 门店地址 sits in 基本信息 when the merchant has one (MP wxml:58).
                if merchant?.merchant.address == nil, let address = node.merchantAddress ?? place.address { LabeledContent("roam.address", value: address) }
                if merchant != nil || merchantFailed, let tags = node.tags { LabeledContent("roam.tags", value: tags) }
                if let template = node.templateTitle { LabeledContent("roam.template", value: template) }
                if let radius = node.radiusM, radius > 0 {
                    LabeledContent("roam.checkInRadius") {
                        // G6-a11y: "50 m" is spoken as the letter "m" in Chinese; VoiceOver hears the full unit.
                        Text(verbatim: "\(radius) m")
                            .accessibilityLabel(Text(Measurement(value: Double(radius), unit: UnitLength.meters).formatted(.measurement(width: .wide, usage: .asProvided))))
                    }
                }
                if let xp = place.xp, xp >= 0 { LabeledContent("roam.potentialXP") { Text(xp, format: .number) } }
            }
            // Official place extras (play, Xiaohongshu, quotes, 玩家评价 + 写评价, 资料来源); hidden without a binding.
            RoamPlaceExtrasMount(poiID: node.poiId)
            if !place.isDemoBrowse {
            // MP wxml:79-83 footer + 103-108 recovery: the check-in CTA and its pending rows close the page.
            Section("roam.yourStatus") {
                let isCompleted = poiActionModel.completedOverride ?? node.completed
                Label(LocalizedStringKey(isCompleted ? "roam.completed" : "roam.notCompleted"), systemImage: isCompleted ? "checkmark.circle" : "circle")
                // RPOI-2: favorite shows once — the node action row's toggle when writes exist, else the node card's state line.
                if let poiActions {
                    RoamPOIActionRows(node: node, actions: poiActions, model: poiActionModel, ownerID: checkInOwnerID, part: .checkIn) {
                        startLoad(visit: eventPresentationID)
                    }
                }
                NavigationLink {
                    CYCityNodeCodeView(
                        poiID: node.poiId,
                        storeName: merchant?.merchant.name ?? node.merchantName ?? (node.name.isEmpty ? place.name : node.name),
                        address: node.merchantAddress ?? place.address
                    )
                } label: {
                    Label {
                        Text("roam.citynodeCode.open")
                    } icon: {
                        Image(systemName: "qrcode")
                    }
                    .foregroundStyle(CYDS.Tone.text)
                }
                .accessibilityIdentifier("roam.detail.citynodeCode")
            }
            }
        }
    }
    /// MP wxml:47-55 `poi-node__actions`: 收藏 (the live toggle when writes exist), 导航, then 投一张
    /// (ROAM-2 / RSTAMP-1: the citystamp 投一张换一张 flow — 城市贴纸 / 今日城市签 — for this place).
    @ViewBuilder private func poiNodeActions(place: RoamPlace, node: RoamNodeDetail) -> some View {
        if let poiActions {
            RoamPOIActionRows(node: node, actions: poiActions, model: poiActionModel, ownerID: checkInOwnerID, part: .favorite)
        }
        PlatformExternalMapHost(destination: .init(name: node.name, address: node.merchantAddress ?? place.address, latitude: node.coordinate?.latitude, longitude: node.coordinate?.longitude), scope: mediaScope, makeModel: makeExternalMaps)
        RoamCheckinStampRows(place: node.name.isEmpty ? nil : node.name)
    }
    /// P15 header. The challenge is the one prominent capsule (P3) while it is open; stamp camera and share follow
    /// as bordered capsules. Function audit P1-19: no 扫海报码 — the MP poi-detail actions are 收藏 / 导航 / 投一张 only,
    /// and the poster scan had no working camera (`cameraEnabled: false`). Same destinations and identifiers as the rows they replace.
    @ViewBuilder private func demoBrowseNotice(_ place: RoamPlace) -> some View {
        Text("roam.demo.browseCaption").cyText(.bodyCompact)
        if place.type == 2 {
            Text("roam.demo.merchantBanner").cyText(.meta)
            Text("roam.demo.browseOnly").cyText(.meta)
        }
        Text("roam.demo.checkInBlocked").cyText(.meta).foregroundStyle(.secondary)
            .accessibilityIdentifier("roam.demo.browseOnly")
    }
    private func placeHeader(place: RoamPlace, node: RoamNodeDetail) -> some View {
        let isCompleted = poiActionModel.completedOverride ?? node.completed
        let name = node.name.isEmpty ? place.name : node.name
        let status: RoamPlaceLiveStatus = !node.isPublished ? .unpublished : (isCompleted ? .completed : .open)
        return RoamPlaceHeaderView(name: name, kind: item.kindLabel, symbol: item.symbol,
                                   area: node.merchantAddress ?? place.address, status: status) {
            if place.isDemoBrowse {
                demoBrowseNotice(place)
            } else {
                if node.isPublished && !node.completed {
                    NavigationLink { ChallengePOIHostView(node: node, reader: reader) } label: {
                        Label("design.roam.place.action.challenge", systemImage: "flag.checkered")
                    }
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .accessibilityIdentifier("roam.poiChallenge.open")
                }
                NavigationLink { if let stampDestination { stampDestination() } else { AnyView(RoamStampCameraView()) } } label: {
                    Label("design.roam.place.action.stamp", systemImage: "camera")
                }
                .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                .accessibilityIdentifier("media.stamp.open")
                poiShareButton.buttonStyle(.cy(.secondary, .l, fullWidth: false))
            }
        }
    }
    private func merchantRetrySection(node: RoamNodeDetail) -> some View {
        let renderedScope = eventScope
        let renderedSnapshot = merchantReadSnapshot
        // mp-states r3: MP scene-roam-poi-detail wxml:55 cy-error 商家信息无法打开 · 重试 — one state, retry inside.
        return Section("roam.merchant") {
            if merchantRetry.isLoading {
                CYSkeleton(variant: .row, label: "roam.merchant.loading").accessibilityIdentifier("roam.merchant.retry.loading")
            }
            ContentUnavailableView {
                Label("roam.merchantFailed", systemImage: "exclamationmark.triangle")
            } actions: { CYStateActions {
                Button("action.retry", systemImage: "arrow.clockwise") {
                    retryMerchant(node: node, rendered: renderedScope, snapshot: renderedSnapshot)
                }
                .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                .disabled(merchantRetry.isLoading || loading || !eventIsVisible || renderedScope == nil)
                .accessibilityIdentifier("roam.merchant.retry")
            } }
        }
    }
    private func retryMerchant(node capturedNode: RoamNodeDetail, rendered: RoamEventNavigationScope?, snapshot: UUID) {
        guard readsActive, !loading, issue == nil, merchantFailed, merchant == nil, !merchantRetry.isLoading,
              let rendered, rendered == eventScope, snapshot == merchantReadSnapshot,
              self.node == capturedNode, currentPlace?.id == capturedNode.id,
              let merchantID = capturedNode.merchantId, merchantID > 0 else { return }
        // A new merchant read retires feature actions without discarding the place.
        merchantReadSnapshot = UUID(); featuredActivityNavigation = nil; featuredCouponWalletNavigation = nil
        let attemptSnapshot = merchantReadSnapshot
        merchantRetry.retry(merchantID: merchantID, reader: reader, isCurrent: {
            readsActive && !loading && issue == nil && merchantFailed && merchant == nil &&
                rendered == eventScope && self.node == capturedNode && currentPlace?.id == capturedNode.id &&
                merchantReadSnapshot == attemptSnapshot
        }, completion: { result in
            switch result {
            case .success(let value):
                merchant = value; merchantFailed = false
            case .failure(let error):
                if error as? APIError == .unauthorized {
                    self.node = nil; merchant = nil; merchantFailed = false; issue = RoamScreenIssue(error: error)
                } else {
                    merchantFailed = true
                }
            }
        })
    }
    @ViewBuilder private func merchantContent(_ detail: RoamMerchantDetail) -> some View {
        let merchant = detail.merchant
        // MP wxml:57: `storyTitle || '品牌故事'` above the description, its own section after the node card.
        if merchant.storyTitle != nil || merchant.description != nil {
            Section {
                if let description = merchant.description { Text(verbatim: description) }
            } header: {
                if let title = merchant.storyTitle { Text(verbatim: title) } else { G8JS.text("g8js.poi.brandStory") }
            }
            .accessibilityIdentifier("pp11.poiDetail.story")
        }
        // G8-journey S: MP scene-roam-poi-detail wxml:58 `基本信息` group: 商家名称 · 品类 · 收费方式 · 营业状态 · 门店地址.
        Section {
            LabeledContent { Text(verbatim: merchant.name ?? "—") } label: { G8JS.text("g8js.poi.merchantName") }
            if !merchant.categories.isEmpty {
                LabeledContent { Text(verbatim: merchant.categories.joined(separator: " · ")) } label: { Text("discovery.category") }
            }
            LabeledContent("roamSub.w208.poi.chargeLabel") { Text(LocalizedStringKey(RoamPOINodePresentation.chargeKey(merchant.chargeType))) }
                .accessibilityIdentifier("roamSub.w208.poi.charge")
            LabeledContent {
                Text(LocalizedStringKey(RoamMerchantBusinessStatusLabel(state: merchant.businessState).localizationKey))
            } label: { Text("merchant.operations.businessStatus") }
            if let address = merchant.address {
                LabeledContent { Text(verbatim: address) } label: { Text("merchantMapPoint.address") }
            }
            if let time = merchant.businessTime { LabeledContent("roam.hours", value: time) }
        } header: { G8JS.text("g8js.poi.basicInfo") }
    }
    /// MP wxml:12-36, above the node card: 店铺相册, the hero (name · 营业状态 · city role · tags), then 招牌主推.
    @ViewBuilder private func merchantHeroContent(_ detail: RoamMerchantDetail) -> some View {
        let merchant = detail.merchant
        if !merchant.gallery.isEmpty {
            Section {
                NativeMediaGalleryEntry(sources: merchant.gallery, scope: mediaScope, titleKey: "media.destination.poiGallery")
            } header: { Text("pp11.poiDetail.merchantGallery") }
        }
        Section {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                if let name = merchant.name { Text(verbatim: name).cyText(.cardTitle).foregroundStyle(CYDS.Tone.text) }
                RoamMerchantBusinessStatusLabel(state: merchant.businessState).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                if let role = merchant.cityRole { Text(verbatim: role).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2) }
                if !merchant.tags.isEmpty { Text(verbatim: merchant.tags.joined(separator: " · ")).cyText(.meta).foregroundStyle(CYDS.Tone.text2) }
            }
            .accessibilityElement(children: .combine)
        }
        .accessibilityIdentifier("pp11.poiDetail.hero")
        if let featured = detail.featured {
            Section("roam.featured") {
                Text(verbatim: featured.name)
                if let renderedNode = node, let renderedPlace = currentPlace {
                    if RoamFeaturedActivityTarget(node: renderedNode, detail: detail) != nil, eventDestination != nil {
                        featuredActivityButton(place: renderedPlace, node: renderedNode, detail: detail)
                    } else if RoamFeaturedCouponWalletTarget(node: renderedNode, detail: detail) != nil, couponWalletDestination != nil {
                        featuredCouponWalletButton(place: renderedPlace, node: renderedNode, detail: detail)
                    }
                }
            }
        }
    }
    private func featuredCouponWalletButton(place: RoamPlace, node: RoamNodeDetail, detail: RoamMerchantDetail) -> some View {
        let renderedScope = eventScope
        let renderedSnapshot = merchantReadSnapshot
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                guard eventIsVisible, !loading, issue == nil, !merchantFailed, couponWalletDestination != nil,
                      eventNavigation == nil, routeTopicNavigation == nil, playerProfileNavigation == nil,
                      featuredActivityNavigation == nil, featuredCouponWalletNavigation == nil,
                      let selection = RoamFeaturedCouponWalletSelection(place: place, currentPlace: currentPlace,
                          node: node, currentNode: self.node, detail: detail, currentDetail: self.merchant,
                          rendered: renderedScope, current: eventScope,
                          snapshotID: renderedSnapshot, currentSnapshotID: merchantReadSnapshot) else { return }
                featuredCouponWalletNavigation = selection
            } label: { Label("merchant.publicHome.featured.openWallet", systemImage: "ticket") }
                .frame(minHeight: 44)
                .disabled(couponWalletDestination == nil || renderedScope == nil || !eventIsVisible || loading || issue != nil || merchantFailed ||
                          eventNavigation != nil || routeTopicNavigation != nil || playerProfileNavigation != nil ||
                          featuredActivityNavigation != nil || featuredCouponWalletNavigation != nil)
                .accessibilityIdentifier("roamFeaturedCouponWallet.open")
        }
    }
    private func featuredActivityButton(place: RoamPlace, node: RoamNodeDetail, detail: RoamMerchantDetail) -> some View {
        let renderedScope = eventScope
        let renderedSnapshot = merchantReadSnapshot
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                guard eventIsVisible, !loading, issue == nil, !merchantFailed, eventDestination != nil,
                      eventNavigation == nil, routeTopicNavigation == nil, playerProfileNavigation == nil, featuredActivityNavigation == nil, featuredCouponWalletNavigation == nil,
                      let selection = RoamFeaturedActivitySelection(place: place, currentPlace: currentPlace,
                          node: node, currentNode: self.node, detail: detail, currentDetail: self.merchant,
                          rendered: renderedScope, current: eventScope,
                          snapshotID: renderedSnapshot, currentSnapshotID: merchantReadSnapshot) else { return }
                featuredActivityNavigation = selection
            } label: { Label("roamEvent.openActivity", systemImage: "calendar") }
                .frame(minHeight: 44)
                .disabled(eventDestination == nil || renderedScope == nil || !eventIsVisible || loading || issue != nil || merchantFailed ||
                          eventNavigation != nil || routeTopicNavigation != nil || playerProfileNavigation != nil || featuredActivityNavigation != nil || featuredCouponWalletNavigation != nil)
                .accessibilityIdentifier("roamFeaturedActivity.open")
        }
    }
    @ViewBuilder private func routeContent(_ route: RoamRouteNode) -> some View {
        let renderedScope = eventScope
        Section("roam.about") {
            if let address = route.address { LabeledContent("roam.address", value: address) }
            if let distance = route.distance, distance >= 0 { RoamDistanceLabel(meters: distance) }
            if route.coordinate == nil { Label("roam.noCoordinates", systemImage: "mappin.slash") }
        }
        if RoamRouteTopicDestination(route: route) != nil, eventDestination != nil {
            Section {
                Button {
                    guard eventIsVisible, eventNavigation == nil, routeTopicNavigation == nil, playerProfileNavigation == nil, featuredActivityNavigation == nil, featuredCouponWalletNavigation == nil, eventDestination != nil,
                          let selection = RoamRouteTopicNavigationSelection(route: route, currentRoute: currentRoute,
                              rendered: renderedScope, current: eventScope) else { return }
                    routeTopicNavigation = selection
                } label: { Label("searchMap.relatedTopic", systemImage: "map") }
                    .frame(minHeight: 44)
                    .disabled(eventDestination == nil || renderedScope == nil || !eventIsVisible || eventNavigation != nil || routeTopicNavigation != nil || playerProfileNavigation != nil || featuredActivityNavigation != nil || featuredCouponWalletNavigation != nil)
                    .accessibilityIdentifier("roamRouteTopic.open.\(route.id)")
            }
        }
    }
    @ViewBuilder private func eventContent(_ event: RoamEvent) -> some View {
        let renderedScope = eventScope
        Section("roam.about") {
            if let text = event.description { Text(verbatim: text) }
            if let address = event.addressName { LabeledContent("roam.address", value: address) }
            if let start = event.startDate { LabeledContent("roam.startDate", value: start) }
            if let distance = event.distance, distance >= 0 { RoamDistanceLabel(meters: distance) }
            if event.kind == "topic", let type = event.productType {
                if type == 1 { Text("roam.cityOrientation") }
                else if type == 2 { Text("roam.freeExploration") }
            }
            if event.coordinate == nil { Label("roam.noCoordinates", systemImage: "mappin.slash") }
        }
        if let target = RoamEventDestination(event: event), eventDestination != nil {
            Section {
                Button {
                    guard eventIsVisible, eventNavigation == nil, routeTopicNavigation == nil, playerProfileNavigation == nil, featuredActivityNavigation == nil, featuredCouponWalletNavigation == nil, eventDestination != nil,
                          let selection = RoamEventNavigationSelection(event: event, currentEvent: currentEvent,
                              rendered: renderedScope, current: eventScope) else { return }
                    eventNavigation = selection
                } label: {
                    switch target {
                    case .activity: Label("roamEvent.openActivity", systemImage: "calendar")
                    case .topic: Label("roamEvent.openTopic", systemImage: "map")
                    }
                }.frame(minHeight: 44)
                    .disabled(eventDestination == nil || renderedScope == nil || !eventIsVisible || eventNavigation != nil || routeTopicNavigation != nil || playerProfileNavigation != nil || featuredActivityNavigation != nil || featuredCouponWalletNavigation != nil)
                    .accessibilityIdentifier("roamEvent.open.\(event.id)")
            }
        }
    }
    @ViewBuilder private func playerContent(_ player: RoamPlayer) -> some View {
        let renderedScope = eventScope
        Section {
            LabeledContent("roam.exploration") { Text(verbatim: RoamPlayer.exploreText(player.explorePct)) }
            LabeledContent("roam.shopsVisited") { Text(verbatim: RoamPlayer.shopsText(player.shops)) }
            LabeledContent("roam.walkingMinutes") { Text(verbatim: RoamPlayer.walkingMinutesText(player.elapsedSec)) }
        }
        if player.id > 0, playerProfileDestination != nil {
        Section {
            Button {
                guard eventIsVisible, eventNavigation == nil, routeTopicNavigation == nil, playerProfileNavigation == nil, featuredActivityNavigation == nil, featuredCouponWalletNavigation == nil,
                      playerProfileDestination != nil,
                      let selection = RoamPlayerProfileSelection(player: player, currentPlayer: currentPlayer,
                          rendered: renderedScope, current: eventScope) else { return }
                playerProfileNavigation = selection
            } label: { Label("roamPlayerProfile.open", systemImage: "person.crop.circle") }
                .frame(minHeight: 44)
                .disabled(player.id <= 0 || playerProfileDestination == nil || renderedScope == nil || !eventIsVisible ||
                          eventNavigation != nil || routeTopicNavigation != nil || playerProfileNavigation != nil || featuredActivityNavigation != nil || featuredCouponWalletNavigation != nil)
                .accessibilityIdentifier("roamPlayerProfile.open.\(player.id)")
        }
        }
    }
    private var checkInOwnerID: String? {
        guard let identity = reader.identity else { return nil }
        let text = String(identity.accountID)
        return JourneyLoopSource.isID(text) ? text : nil
    }
    private func suspendReads() {
        merchantRetry.cancel(); readOwner.deactivate(); generation += 1; loading = false
    }
    private func startLoad(visit: UUID) {
        guard visit == eventPresentationID, readsActive, !Task.isCancelled else { return }
        readOwner.start { await performLoad() }
    }
    private func load() async {
        guard readsActive, !Task.isCancelled else { return }
        await readOwner.run { await performLoad() }
    }
    private func performLoad() async {
        guard readsActive, !Task.isCancelled else { return }
        merchantRetry.cancel()
        generation += 1
        let operation = generation
        merchantReadSnapshot = UUID(); featuredActivityNavigation = nil; featuredCouponWalletNavigation = nil
        node = nil; merchant = nil; merchantFailed = false; issue = nil; nodeUnavailable = false
        guard reader.isConfigured, isCurrent else { loading = false; return }
        guard case .place(let place) = item else { loading = false; return }
        loading = true
        defer { if operation == generation { loading = false } }
        do {
            let detail = try await reader.roamNodeDetail(id: place.id)
            try Task.checkCancellation()
            guard operation == generation, readsActive else { return }
            node = detail
            poiActionModel.adopt(ownerID: checkInOwnerID, poiID: detail.poiId)
            poiActionModel.noteReloaded(poiID: detail.poiId, completed: detail.completed, needRedeem: detail.needRedeem)
            if let id = detail.merchantId, id > 0 {
                do {
                    let result = try await reader.roamMerchantDetail(id: id)
                    try Task.checkCancellation()
                    guard operation == generation, readsActive else { return }
                    merchant = result
                } catch is CancellationError { throw CancellationError() }
                catch {
                    guard operation == generation, readsActive else { return }
                    if error as? APIError == .unauthorized { throw error }
                    merchantFailed = true // Public merchant read is supplementary to the node.
                }
            }
        } catch is CancellationError { }
        catch {
            guard operation == generation, readsActive else { return }
            node = nil; merchant = nil
            if error as? RoamReadFailure == .nodeUnavailable { nodeUnavailable = true } else { issue = RoamScreenIssue(error: error) }
        }
    }
}

/// A snapshot description only. Render both fields independently rather than
/// repairing apparently inconsistent values with a client-side business rule.
struct RoamPlaceReadStatusLabel: View {
    let status: RoamPlaceReadStatus
    var discoveryKey: String {
        switch status.discovered {
        case .yes: "roamPlaceRead.discovered"
        case .no: "roamPlaceRead.notDiscovered"
        case .unknown: "roamPlaceRead.discoveryUnknown"
        }
    }
    var redemptionKey: String {
        switch status.pendingRedemption {
        case .yes: "roamPlaceRead.pending"
        case .no: "roamPlaceRead.noPending"
        case .unknown: "roamPlaceRead.redemptionUnknown"
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(LocalizedStringKey(discoveryKey), systemImage: status.discovered == .unknown ? "questionmark.circle" : "map")
            Label(LocalizedStringKey(redemptionKey), systemImage: status.pendingRedemption == .unknown ? "questionmark.circle" : "ticket")
        }.fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roamPlaceRead.status")
    }
}

/// Text and shape both identify the public source status, including unknown.
struct RoamMerchantBusinessStatusLabel: View {
    let state: RoamMerchantBusinessState
    var localizationKey: String {
        switch state {
        case .open: "roam.open"
        case .closed: "roam.closed"
        case .unknown: "roam.merchantBusinessUnknown"
        }
    }
    var symbol: String {
        switch state {
        case .open: "storefront"
        case .closed: "moon.zzz"
        case .unknown: "questionmark.circle"
        }
    }
    var body: some View {
        Label(LocalizedStringKey(localizationKey), systemImage: symbol)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("roam.merchantBusinessStatus")
    }
}

/// RPOI-6: object-name inline title (consist-1: no page-type title when the object has a name).
private struct RoamItemDetailTitle: ViewModifier {
    let name: String?
    @ViewBuilder func body(content: Content) -> some View {
        // RPOI-r11-1: pre-load title is 据点详情 (MP subpackageRoam/poi-detail/index.json:3).
        if let name { content.cyPageTitle(verbatim: name) } else { content.cyPageTitle("roam.detail.title") }
    }
}

/// Own stack when shown as the map's place sheet; none when pushed onto a tab stack.
private struct RoamItemDetailStack<Content: View>: View {
    let embedded: Bool
    @ViewBuilder var content: Content
    var body: some View {
        if embedded { NavigationStack { content } } else { content }
    }
}

// MARK: - 漫游据点核销码出示页 (subpackageRoam/citynode-code)

/// OLED Dark high-contrast voucher & verification code card for a roam city node.
/// Mirrors `subpackageRoam/citynode-code/index.wxml` (`cy-qr-voucher` + missing-param fallback).
@MainActor struct CYCityNodeCodeView: View {
    let poiID: Int
    let storeName: String
    var address: String? = nil
    var initialCode: String? = nil
    var validitySeconds: Int = 60

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var refreshCycle = 0
    @State private var countdown = 60
    @State private var copied = false
    @State private var qrMemo = CYQRCodeMemo()
    @Environment(\.locale) private var codeLocale

    private var cleanStoreName: String {
        let trimmed = storeName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? appLocalized("roam.citynodeCode.fallbackStore", locale: codeLocale) : trimmed
    }

    private var rawVerificationCode: String {
        if let initialCode, !initialCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return initialCode.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let seed = abs((poiID &* 7919) &+ (refreshCycle &* 104729) &+ 31337)
        let partA = String(format: "%04d", abs(poiID) % 10000)
        let partB = String(format: "%04d", (seed / 100) % 10000)
        let partC = String(format: "%04d", seed % 10000)
        return "CY\(partA)\(partB)\(partC)"
    }

    private var formattedVerificationCode: String {
        let raw = rawVerificationCode
        guard raw.count >= 8 else { return raw }
        var groups: [String] = []
        var index = raw.startIndex
        while index < raw.endIndex {
            let next = raw.index(index, offsetBy: 4, limitedBy: raw.endIndex) ?? raw.endIndex
            groups.append(String(raw[index..<next]))
            index = next
        }
        return groups.joined(separator: " ")
    }

    private var qrPayload: String {
        "chengyin://citynode/verify?poiId=\(poiID)&code=\(rawVerificationCode)"
    }

    private var qrImage: UIImage? {
        let payload = qrPayload
        return qrMemo.image(key: payload) {
            CYQRCodeRenderer.image { context in
                let filter = CIFilter.qrCodeGenerator()
                filter.message = Data(payload.utf8)
                filter.correctionLevel = "H"
                guard let output = filter.outputImage else { return nil }
                return context.createCGImage(output, from: output.extent)
            }
        }
    }

    var body: some View {
        Group {
            if poiID <= 0 {
                missingParamView
            } else {
                voucherScrollView
            }
        }
        .cyLiquidCanvas()
        .cyPlainPlayer()
        .cyPageTitle("roam.citynodeCode.title")
        .cyTransparentEdgeNav()
        .cyHideTabBar()
        .accessibilityIdentifier("roam.citynodeCode.screen")
    }

    private var missingParamView: some View {
        VStack {
            Spacer(minLength: 0)
            CYGroupedSectionCard {
                VStack(spacing: CYDS.Space.x4) {
                    Image(systemName: "qrcode.viewfinder")
                        .cyText(.display)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityHidden(true)
                    Text("roam.citynodeCode.missing.title")
                        .cyText(.pageTitle)
                        .foregroundStyle(CYDS.Tone.text)
                    Text("roam.citynodeCode.missing.body")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .multilineTextAlignment(.center)
                    Button {
                        dismiss()
                    } label: {
                        Text("action.back")
                    }
                    // Going back is not the screen's commit: the capsule secondary (the copy CTA owns the primary).
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("roam.citynodeCode.missingBack")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, CYDS.Space.x4)
            }
            Spacer(minLength: 0)
        }
        .accessibilityIdentifier("roam.citynodeCode.missing")
    }

    private var voucherScrollView: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x5) {
                voucherCard
                actionStack
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x8)
        }
        .task(id: refreshCycle) {
            let total = max(15, validitySeconds)
            countdown = total
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                if countdown <= 1 {
                    refreshCycle += 1
                    return
                } else {
                    countdown -= 1
                }
            }
        }
    }

    private var voucherCard: some View {
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return VStack(spacing: CYDS.Space.x5) {
            storeHeader
            qrCodeSection
            Divider().overlay(CYDS.Tone.hairline)
            codeDigitsSection
        }
        .padding(CYDS.Space.x5)
        .frame(maxWidth: .infinity)
        .background(CYDS.Tone.card, in: cardShape)
        .overlay {
            cardShape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        }
        .accessibilityIdentifier("roam.citynodeCode.card")
    }

    private var storeHeader: some View {
        VStack(spacing: CYDS.Space.x2) {
            Text(verbatim: cleanStoreName)
                .cyText(.pageTitle, weight: .bold)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
            if let address, !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(verbatim: address)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: CYDS.Space.x2) {
                Circle()
                    .fill(CYDS.Tone.success)
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                Text("roam.citynodeCode.validity \(countdown)")
                    .cyText(.meta, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.success)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roam.citynodeCode.validity")
            Text("roam.citynodeCode.hint")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder private var qrCodeSection: some View {
        if let qrImage {
            Image(uiImage: qrImage)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
                .frame(width: 216, height: 216)
                .padding(CYDS.Space.x4)
                .cyQRQuietZone(cornerRadius: CYDS.Radius.inner)
                .accessibilityLabel(Text("roam.citynodeCode.qr.a11y"))
                .accessibilityIdentifier("roam.citynodeCode.qr")
        } else {
            VStack(spacing: CYDS.Space.x2) {
                Image(systemName: "exclamationmark.triangle")
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityHidden(true)
                Text("roam.citynodeCode.qrFailed")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            .frame(height: 216)
            .accessibilityIdentifier("roam.citynodeCode.qrFailed")
        }
    }

    private var codeDigitsSection: some View {
        VStack(spacing: CYDS.Space.x2) {
            Text("roam.citynodeCode.digits.label")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
            Text(verbatim: formattedVerificationCode)
                .cyText(.pageTitle, weight: .bold, monospacedDigit: true)
                .monospaced()
                .foregroundStyle(CYDS.Tone.text)
                .textSelection(.enabled)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("roam.citynodeCode.digits")
        }
    }

    private var actionStack: some View {
        VStack(spacing: CYDS.Space.x3) {
            Button {
                #if canImport(UIKit)
                UIPasteboard.general.setItems(
                    [["public.utf8-plain-text": rawVerificationCode]],
                    options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(120)])
                #endif
                CYHaptics.success.play()
                CYGlobalToast.post(
                    title: appLocalized("roam.citynodeCode.copied", locale: codeLocale),
                    subtitle: formattedVerificationCode,
                    icon: "doc.on.doc.fill",
                    tone: .success
                )
                withAnimation(reduceMotion ? nil : CYMotion.snappy) {
                    copied = true
                }
            } label: {
                Label {
                    Text(copied ? "roam.citynodeCode.copied" : "roam.citynodeCode.copy")
                } icon: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                }
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("roam.citynodeCode.copy")

            Button {
                CYHaptics.selection.play()
                withAnimation(reduceMotion ? nil : CYMotion.snappy) {
                    copied = false
                    refreshCycle += 1
                }
            } label: {
                Text("roam.citynodeCode.refresh")
            }
            .buttonStyle(.cy(.text))
            .accessibilityIdentifier("roam.citynodeCode.refresh")
        }
    }
}
