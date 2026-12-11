import SwiftUI

@MainActor
struct MerchantOperationsHomeView: View {
    @Environment(\.cityMerchantOperationsFactory) private var cityMerchantFactory
    /// Source decor brand card row 常备权益 (`pages/merchant/decor/perks`). Nil hides it.
    @Environment(\.merchantPerkTemplatesDestination) private var perkTemplatesDestination
    @Environment(\.merchantReviewsDestination) private var reviewsDestination
    let reader: any MerchantOperationsReading
    var destinationFactory: ((MerchantOperationsDestination, MerchantOperationsAccess) -> AnyView)? = nil
    @State private var access: MerchantOperationsAccess?
    @State private var issue: MerchantOperationsIssue?
    @State private var loadedScope: UUID?
    @State private var loading = false
    @State private var toast: String?
    @State private var generation = 0
    @StateObject private var readLifetime = MerchantOperationsHomeReadLifetime()
    @Environment(\.scenePhase) private var scenePhase
    /// MC7-24-4: MP decor `goCityNode` (index.js:1213-1215) opens pages/merchant/citynode directly.
    @Environment(\.merchantCityNodeHubDestination) private var cityNodeHub
    /// Source pages/merchant/decor groups: 门店信息, 品牌介绍, 门店相册, AI 店铺角色, 合作经营.
    private let groups: [(titleKey: LocalizedStringKey, destinations: [MerchantOperationsDestination])] = [
        ("merchant.decor.section.store", [.profile, .businessStatus]),
        ("merchant.decor.section.brand", [.story, .decor]),
        ("merchant.decor.section.gallery", [.gallery]),
        ("merchant.decor.section.character", [.character, .assets]),
        ("merchant.decor.section.coop", [.cooperation, .cityNodes, .templates]),
    ]
    /// MC8-19-1: 看公开主页 sits on the right of the store card's status row (MP `dc-public`).
    @Environment(\.merchantPublicHomePreview) private var publicHomePreview
    var body: some View {
        let readPermit = readLifetime.permit
        // vf-merchant2 12-11: MP decor home is a scroll of white `dc-card`s (20pt radius, 20pt gaps) on the merchant page grey
        // page, rows are cy-cells (54pt, 16pt inset, 13pt title, 12pt tertiary value, chevron, hairline between).
        ScrollView {
          VStack(alignment: .leading, spacing: VFM2BDecor.cardGap) {
            MerchantOperationsBoundary(isExample: reader.isOfflineExample)
            if loadedScope == reader.scope, let access {
                if access.identity.active && access.profileWrite && access.identity.allows(.basicRead), let cityMerchantFactory {
                    NavigationLink { SessionCityMerchantIntentView(factory: cityMerchantFactory) } label: {
                        VFM2BDecorCell(titleText: Text("cityMerchant.entry", tableName: "CityMerchantOperations"))
                    }
                    .buttonStyle(CYListRowButtonStyle())
                    .vfm2bDecorCard()
                    .accessibilityIdentifier("merchant.operations.cityEntry")
                }
                let blocked = MerchantOperationsHomeState.resolve(active: access.identity.active, visibleEntryCount: groups.reduce(0) { total, group in total + group.destinations.filter { access.allows($0) }.count })
                // MC7-19-3 / MC7-19-5: inactive identity → 去商家入驻; no decor grant → 当前身份不能装修店铺.
                switch blocked {
                case .empty:
                    MerchantCoopApplyState(title: "merchant.decor.state.empty.title", message: "merchant.decor.state.empty.message",
                                           actionTitle: "merchantCoop.decor.openApplication", identifier: "merchantCoop.decor.inactive")
                case .denied:
                    MerchantCoopActionState(systemImage: "lock", title: "merchantCoop.decor.denied.title", identifier: "closew5d.state.denied")
                case .content:
                    EmptyView()
                default:
                    CloseW5dStateView(state: blocked, emptyTitle: "merchant.decor.state.empty.title", emptyMessage: "merchant.decor.state.empty.message") { Task { await load(readPermit) } }
                }
                if !reader.canSave && access.identity.active {
                    CloseW5dGatedNotice(message: "merchant.decor.save.gated")
                }
                // pq-merchant 12-10: MP decor home opens on the identity header (logo + name), then the store card
                // (cover image, 营业中 / 已打烊 switch, then 看公开主页) above the entry cards. Logo / cover edits open
                // the existing profile / decor editors (profile writers only); no new write.
                let showsStatusRow = access.allows(.businessStatus) || MerchantDecorPublicHomeRow.isVisible(access: access, preview: publicHomePreview)
                if case .content = blocked {
                    MerchantDecorIdentityHeader(reader: reader, fallbackName: access.identity.merchantName,
                                                canEdit: access.profileWrite,
                                                profileEditor: { destinationView(.profile, access: access) },
                                                coverEditor: { destinationView(.decor, access: access) },
                                                statusRow: { if showsStatusRow { storeStatusRow(access) } })
                } else if showsStatusRow {
                    storeStatusRow(access).vfm2bDecorCard()
                }
                // MP home cards: 门店信息 · 品牌介绍 · 门店相册, then AI 店铺角色. The MP 合作经营 view's rows
                // (承接设置 · 口碑 · 常备权益, then 升级权益 · 成为城市节点) stay one tap away under the 合作经营 heading.
                let rows = hubCards(access)
                hubCard(rows.store, access: access)
                hubCard(rows.character, access: access)
                if !rows.coop.isEmpty || !rows.coopMore.isEmpty {
                    VStack(alignment: .leading, spacing: VFM2BDecor.rpx(15)) {
                        // MP `dc-heading` type (13pt bold) for the 合作经营 group label.
                        Text("merchant.decor.section.coop")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(CYColor.textPrimary)
                            .padding(.horizontal, VFM2BDecor.rpx(8))
                            .accessibilityAddTraits(.isHeader)
                        VStack(spacing: VFM2BDecor.cardGap) {
                            hubCard(rows.coop, access: access)
                            hubCard(rows.coopMore, access: access)
                        }
                    }
                }
                // pq-merchant 12-10: MP M-31 / B-1 — 入驻资料 (执照 · 品牌材料) only while the identity is not active,
                // and only for a profile writer (MP `canWriteProfile && !merchantAccess.active`).
                if access.profileWrite && !access.identity.active {
                    MerchantDecorQualificationRow()
                }
            } else if let issue, loadedScope == reader.scope {
                VStack(spacing: CYSpacing.md) {
                    // MC8-19-11: MP cy-error icon="empty-state" → the shared MP empty art.
                    CYEmptyIllustration(kind: .generic, size: 96)
                    // MC7-19-6: MP `品牌中心加载失败` title above the reason.
                    Text("merchantCoop.decor.failed.title")
                        .cyText(.sectionTitle)
                        .accessibilityAddTraits(.isHeader)
                    MerchantOperationsIssueView(issue: issue)
                    // pp4 12-10: MP cy-error retry="重新载入".
                    CYPillButton("merchantCoop.decor.reload", style: .primary) { Task { await load(readPermit) } }
                        .accessibilityIdentifier("merchant.operations.retry")
                }
                .padding(CYSpacing.lg)
                .frame(maxWidth: .infinity)
                .padding(.top, VFM2BDecor.rpx(120))
            } else {
                // MP `dc-skel-card`: the detail skeleton inside one white 20pt card.
                CYSkeleton(variant: .detail).vfm2bDecorCard()
            }
          }
          .padding(.horizontal, VFM2BDecor.pageX)
          .padding(.top, VFM2BDecor.rpx(46))
          .padding(.bottom, VFM2BDecor.rpx(46))
        }
        .scrollIndicators(.hidden)
        .cyToast(verbatimMessage: $toast)
        .cyDomainScreen(.merchant)
        .cyPageTitle("merchant.operations.title")
        .refreshable { await load(readPermit) }
        .task(id: readPermit) { await load(readPermit) }
        .onAppear { readLifetime.appear(active: scenePhase == .active) }
        .onDisappear { readLifetime.disappear() }
        .onChange(of: scenePhase) { _, phase in readLifetime.sceneChanged(active: phase == .active) }
        .onChange(of: reader.scope) { _, _ in readLifetime.sourceChanged() }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in readLifetime.sourceChanged() }
    }
    /// One hub row: the inline 营业状态 switch, or a pushed editor / hub page.
    @ViewBuilder private func entry(_ destination: MerchantOperationsDestination, access: MerchantOperationsAccess) -> some View {
        if destination == .businessStatus, reader.canSave, !reader.isOfflineExample,
           let merchantID = access.identity.merchantID, merchantID > 0 {
            // MC7-19-7: MP decor `dc-status` cy-switch (toggleBusiness) — inline, no pushed editor.
            MerchantDecorBusinessStatusToggle(reader: reader, merchantID: merchantID) { toast = $0 }
        } else {
            NavigationLink {
                destinationView(destination, access: access)
            } label: {
                if destination == .businessStatus {
                    // Inside the MP `dc-status` row (12pt): the status page opens from its title.
                    HStack(spacing: VFM2BDecor.cellGap) {
                        Text(LocalizedStringKey(destination.titleKey))
                        Image(systemName: "chevron.right").foregroundStyle(CYColor.textTertiary).accessibilityHidden(true)
                    }
                    .font(.caption)
                    .foregroundStyle(CYColor.textPrimary)
                    .frame(minHeight: CYSpacing.minTouchTarget)
                } else if destination == .gallery {
                    // MC8-19-8: MP 门店相册 · N 张照片.
                    VFM2BDecorCell(title: rowTitleKey(destination)) { MerchantDecorGalleryCount(reader: reader) }
                } else {
                    VFM2BDecorCell(title: rowTitleKey(destination))
                }
            }
            .buttonStyle(CYListRowButtonStyle())
            .accessibilityIdentifier("merchant.operations.entry." + destination.id)
        }
    }
    /// vf-merchant2 12-11: MP home cell titles — 门店信息 / 品牌介绍 / 门店相册 / 成为城市节点; the rest keep their page titles.
    private func rowTitleKey(_ destination: MerchantOperationsDestination) -> LocalizedStringKey {
        switch destination {
        case .profile: return "merchant.decor.section.store"
        case .decor: return "merchant.decor.section.brand"
        case .gallery: return "merchant.decor.section.gallery"
        case .cityNodes: return "vfm2.decor.cityNode"
        default: return LocalizedStringKey(destination.titleKey)
        }
    }
    /// MP `dc-status`: 营业中 / 已打烊 + switch on the left, 看公开主页 › on the right (50pt, 14pt inset, 12pt type).
    private func storeStatusRow(_ access: MerchantOperationsAccess) -> some View {
        HStack(spacing: VFM2BDecor.rpx(19)) {
            if access.allows(.businessStatus) { entry(.businessStatus, access: access) }
            Spacer(minLength: 0)
            MerchantDecorPublicHomeRow(access: access)
        }
        .font(.caption)
        .padding(.horizontal, VFM2BDecor.rpx(27))
        .frame(minHeight: VFM2BDecor.rpx(96))
    }
    private enum HubRow { case destination(MerchantOperationsDestination), reviews, perks, contactOps }
    /// The home cards in MP order. Every pushed page keeps its own entry and accessibility identifier.
    private func hubCards(_ access: MerchantOperationsAccess) -> (store: [HubRow], character: [HubRow], coop: [HubRow], coopMore: [HubRow]) {
        func visible(_ destinations: [MerchantOperationsDestination]) -> [HubRow] {
            destinations.filter { access.allows($0) }.map { HubRow.destination($0) }
        }
        let store = visible([.profile, .decor, .story, .gallery])
        let character = visible([.character, .assets])
        var coop = visible([.cooperation])
        // MC9-19-4: 口碑 for any operator holding merchant:marketing:read, and for the owner (MP: in 合作经营).
        let showsReviews = (access.marketingRead || access.identity.isOwner) && reviewsDestination != nil
        if showsReviews { coop.append(.reviews) }
        // MP 合作经营 card: 常备权益 follows 口碑 (active identities only, as before).
        if access.identity.active && perkTemplatesDestination != nil { coop.append(.perks) }
        let trailing = visible([.cityNodes, .templates])
        var coopMore: [HubRow] = []
        // MC8-19-5: MP 升级权益 · 联系运营开通 (profile writers only, L07-020), above 成为城市节点.
        if access.profileWrite && (!visible([.cooperation]).isEmpty || !trailing.isEmpty || showsReviews) { coopMore.append(.contactOps) }
        coopMore += trailing
        return (store, character, coop, coopMore)
    }
    @ViewBuilder private func hubCard(_ rows: [HubRow], access: MerchantOperationsAccess) -> some View {
        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    hubRow(row, access: access)
                    if index < rows.count - 1 { VFM2BDecorHairline() }
                }
            }
            .vfm2bDecorCard()
        }
    }
    @ViewBuilder private func hubRow(_ row: HubRow, access: MerchantOperationsAccess) -> some View {
        switch row {
        case .destination(let destination):
            entry(destination, access: access)
        case .reviews:
            if let reviewsDestination {
                NavigationLink { reviewsDestination() } label: { VFM2BDecorCell(title: "merchantCoop.decor.reviews") }
                    .buttonStyle(CYListRowButtonStyle())
                    .accessibilityIdentifier("merchant.operations.entry.reviews")
            }
        case .perks:
            if let perkTemplatesDestination {
                NavigationLink { perkTemplatesDestination() } label: { VFM2BDecorCell(title: "merchant.perks.title") }
                    .buttonStyle(CYListRowButtonStyle())
                    .accessibilityIdentifier("merchant.operations.entry.perks")
            }
        case .contactOps:
            MerchantContactOperationsRow()
        }
    }
    /// The pushed page for a hub destination (shared by the entry rows and the identity header).
    @ViewBuilder private func destinationView(_ destination: MerchantOperationsDestination, access: MerchantOperationsAccess) -> some View {
        if destination == .cityNodes, let cityNodeHub { cityNodeHub() }
        else if let destinationFactory { destinationFactory(destination, access) }
        else { MerchantOperationsDocumentView(reader: reader, destination: destination) }
    }
    private func symbol(_ destination: MerchantOperationsDestination) -> String {
        switch destination { case .profile, .decor, .businessStatus: return "storefront"; case .gallery: return "photo.on.rectangle"
        case .story: return "book.closed"; case .cooperation: return "person.2"; case .character: return "person.crop.circle"
        case .npcMapPoint: return "mappin.and.ellipse"
        case .assets: return "waveform"; case .cityNodes: return "mappin.and.ellipse"; case .templates, .template: return "rectangle.grid.2x2" }
    }
    private func load(_ permit: UUID?) async {
        guard !Task.isCancelled, readLifetime.allows(permit) else { return }
        generation += 1; let request = generation, scope = reader.scope
        access = nil; issue = nil; loadedScope = nil; loading = true
        defer { if request == generation { loading = false } }
        do {
            guard reader.isConfigured else { throw APIError.notConfigured }
            let value = try await reader.access()
            guard !Task.isCancelled, request == generation, scope == reader.scope, readLifetime.allows(permit) else { return }
            access = value; loadedScope = scope
        } catch {
            guard !Task.isCancelled, !(error is CancellationError), request == generation, scope == reader.scope, readLifetime.allows(permit) else { return }
            issue = .init(error); loadedScope = scope
        }
    }
}

@MainActor
final class MerchantOperationsViewModel: ObservableObject {
    let coordinator: MerchantOperationsCoordinator
    @Published private(set) var revision = 0
    @Published var brandImagesPresentation: MerchantBrandImagesModel?
    let galleryBatch = MerchantGalleryBatchModel()
    @Published private(set) var decorNavigation: MerchantDecorEditorRoute?
    private var decorReturn: MerchantDecorEditorRoute?
    private(set) var decorNavigationGeneration = UUID()
    func openDecorEditor(_ route: MerchantDecorEditorRoute) {
        guard decorNavigation == nil, route.isCurrent(document: self) else { return }
        decorReturn = route; decorNavigation = route
    }
    func decorNavigationBinding() -> Binding<MerchantDecorEditorRoute?> {
        let original = decorNavigation
        return Binding(get: { [weak self] in
            guard let self, let original, self.decorNavigation?.id == original.id,
                  original.isCurrent(document: self) else { return nil }
            return original
        }, set: { [weak self] value in
            guard value == nil, let self, let original, self.decorNavigation?.id == original.id else { return }
            self.decorNavigation = nil
        })
    }
    /// Called by the actual document task when its navigation host appears again.
    func loadForAppearance() async {
        if let returning = decorReturn, returning.isCurrent(document: self) {
            retireDecorNavigation()
            await refreshImages()
            return
        }
        retireDecorNavigation()
        await load()
    }
    func documentDisappeared() {
        let returningFromChild = decorReturn?.isCurrent(document: self) == true
        leaveImages()
        if coordinator.destination == .decor, !returningFromChild { invalidate() }
    }
    func retireDecorNavigation() { decorNavigation = nil; decorReturn = nil; decorNavigationGeneration = UUID() }

    private let imageHost: MerchantRetainedImageHost?
    private(set) var imageOwner: MerchantRetainedImageDocumentOwner?
    init(reader: any MerchantOperationsReading, destination: MerchantOperationsDestination, imageHost: MerchantRetainedImageHost? = nil) {
        coordinator = .init(reader: reader, destination: destination)
        self.imageHost = imageHost
        imageOwner = imageHost?.document(reader: reader, destination: destination)
    }
    func load() async {
        retireDecorNavigation()
        galleryBatch.cancel(); imageOwner?.invalidate(); revision += 1
        await coordinator.load(); await imageOwner?.refresh(coordinator: coordinator); revision += 1
    }
    func edit(_ value: MerchantOperationsDraft) {
        galleryBatch.cancel(); coordinator.edit(value); imageOwner?.draftChanged(coordinator.draft); revision += 1
    }
    /// The assist flow already committed one guarded field; only refresh UI here.
    func templateAssistChanged() { revision += 1 }
    var galleryBatchBinding: MerchantGalleryBatchBinding {
        .init(draft: { [weak self] in self?.coordinator.draft },
              accessFence: { [weak self] in self?.imageOwner?.galleryBatchAccessFence },
              context: { [weak self] in self?.imageContext(.gallery) },
              append: { [weak self] image, scope, before, after in
            guard let self, self.coordinator.isCurrent, !self.coordinator.isBusy, !self.coordinator.isLocked,
                  self.coordinator.confirmation == nil, self.coordinator.draft == before,
                  self.imageOwner?.validatesGalleryBatchScope(scope, coordinator: self.coordinator) == true,
                  image.scope == scope, case .merchant(_, .gallery) = scope.destination,
                  let verified = try? image.applying(to: before, expectedScope: scope), verified == after else { return false }
            // Only this verified append bypasses generic edit's batch cancellation. The
            // batch still waits for applyLocally's durable result before reacquiring scope.
            self.coordinator.edit(after); self.imageOwner?.draftChanged(self.coordinator.draft); self.revision += 1
            return self.coordinator.draft == after
        })
    }
    func imageContext(_ field: MerchantImageField) -> RetainedImageSelectionContext? { imageOwner?.context(field: field, coordinator: coordinator) }
    func prepare() { galleryBatch.cancel(); coordinator.prepare(); revision += 1 }
    func cancel() { coordinator.cancelConfirmation(); revision += 1 }
    func discard() { galleryBatch.cancel(); coordinator.discardChanges(); imageOwner?.draftChanged(coordinator.draft); revision += 1 }
    func confirm(_ value: MerchantOperationsConfirmation) async {
        galleryBatch.cancel(); imageOwner?.invalidate(); revision += 1
        let previousDestination = coordinator.destination
        await coordinator.confirm(value)
        if previousDestination != coordinator.destination {
            imageOwner?.invalidate()
            imageOwner = imageHost?.document(reader: coordinator.reader, destination: coordinator.destination)
        }
        await imageOwner?.refresh(coordinator: coordinator); revision += 1
    }
    func invalidate() { retireDecorNavigation(); galleryBatch.cancel(); imageOwner?.invalidate(); coordinator.invalidate(); revision += 1 }
    func leaveImages() { galleryBatch.cancel(); imageOwner?.invalidate(); revision += 1 }
    func refreshImages() async { galleryBatch.cancel(); await imageOwner?.refresh(coordinator: coordinator); revision += 1 }
}

@MainActor
struct MerchantOperationsDocumentView: View {
    let reader: any MerchantOperationsReading
    let destination: MerchantOperationsDestination
    let imageHost: MerchantRetainedImageHost?
    var templateAssistFactory: ((MerchantOperationsCoordinator) -> MerchantTemplateAssistFlow)? = nil
    var templateReturn: MerchantCityTemplateReturnAction? = nil
    var authorFlow: MerchantNPCKnowledgeAuthorFlow? = nil
    var draftReadMemberID: Int64? = nil
    var draftReadRequestID: String? = nil
    var draftRead: ((Int64, String) -> MerchantNPCDraftReadFact?)? = nil
    var themeDraftRequestRead: MerchantNPCThemeDraftRequestRead? = nil
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @StateObject private var model: MerchantOperationsViewModel
    @State private var confirmDiscard = false
    @State private var confirmReload = false
    init(reader: any MerchantOperationsReading, destination: MerchantOperationsDestination, imageHost: MerchantRetainedImageHost? = nil, templateAssistFactory: ((MerchantOperationsCoordinator) -> MerchantTemplateAssistFlow)? = nil, templateReturn: MerchantCityTemplateReturnAction? = nil, authorFlow: MerchantNPCKnowledgeAuthorFlow? = nil, draftReadMemberID: Int64? = nil, draftReadRequestID: String? = nil, draftRead: ((Int64, String) -> MerchantNPCDraftReadFact?)? = nil, themeDraftRequestRead: MerchantNPCThemeDraftRequestRead? = nil) {
        self.templateReturn = templateReturn
        self.reader = reader; self.destination = destination; self.imageHost = imageHost; self.templateAssistFactory = templateAssistFactory
        self.authorFlow = authorFlow
        self.draftReadMemberID = draftReadMemberID
        self.draftReadRequestID = draftReadRequestID
        self.draftRead = draftRead
        self.themeDraftRequestRead = themeDraftRequestRead
        _model = StateObject(wrappedValue: .init(reader: reader, destination: destination, imageHost: imageHost))
    }
    private var coordinator: MerchantOperationsCoordinator { model.coordinator }
    var body: some View {
        if destination == .templates {
            MerchantTemplateBrowserView(reader: reader, imageHost: imageHost, templateAssistFactory: templateAssistFactory)
        } else { documentBody }
    }
    static func failureTitle(_ destination: MerchantOperationsDestination) -> LocalizedStringKey {
        switch destination {
        case .gallery: return "merchant.operations.failed.gallery"
        case .cooperation: return "merchant.operations.failed.cooperation"
        case .profile, .decor, .story, .businessStatus, .character, .npcMapPoint: return "merchant.operations.failed.brand"
        default: return "merchant.operations.failed.generic"
        }
    }
    /// pp4 12-10: MP 承接设置 / 品牌中心 views retry with 重新载入; 门店相册 keeps 重试.
    static func retryTitle(_ destination: MerchantOperationsDestination) -> LocalizedStringKey {
        switch destination {
        case .cooperation, .profile, .decor, .story: return "merchantCoop.decor.reload"
        default: return "action.retry"
        }
    }
    private var documentBody: some View {
        Group {
            if coordinator.isCurrent, let document = coordinator.document {
                switch document {
                case .draft:
                    MerchantOperationsEditor(model: model, templateAssistFactory: templateAssistFactory, imageContext: model.imageContext, authorFlow: authorFlow, draftReadMemberID: draftReadMemberID, draftReadRequestID: draftReadRequestID, draftRead: draftRead, themeDraftRequestRead: themeDraftRequestRead, knowledgeReviewReentry: authorFlow.map { flow in
                        { held in try await flow.recoverKnowledgeReview(held) }
                    })
                case .cityNodes(let catalog): MerchantOperationsCityView(catalog: catalog)
                case .templates: MerchantTemplateBrowserView(reader: reader, imageHost: imageHost, templateAssistFactory: templateAssistFactory)
                case .assets(let resources): MerchantOperationsAssetsView(resources: resources)
                }
            } else if let issue = coordinator.issue, coordinator.loadedScope == reader.scope {
                VStack(spacing: CYSpacing.md) {
                    // MC8-20-3: MP gallery cy-error icon="empty-state" → the shared MP empty art above the title.
                    // vf-merchant2 12-11: MP coop-setting cy-error carries the same icon="empty-state" art.
                    if destination == .gallery || destination == .cooperation { CYEmptyIllustration(kind: .generic, size: 96) }
                    // Parity decor P1: say which page failed, as the source does (品牌中心 / 相册 / 承接设置加载失败).
                    Text(Self.failureTitle(destination))
                        .cyText(.cardTitle)
                        .foregroundStyle(CYColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("merchant.operations.failureTitle")
                    MerchantOperationsIssueView(issue: issue)
                    CYPillButton(Self.retryTitle(destination), style: .primary) { Task { await model.load() } }
                        .accessibilityIdentifier("merchant.operations.retry")
                }
                .padding(CYSpacing.pageHorizontal)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                CYSkeleton(variant: .formSection)
                    .padding(CYSpacing.pageHorizontal)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .cyDomainPageBackground()
        .themeDomain(.merchant)
        // pq-merchant 12-10: MP gallery nav title is 门店相册; MP coop-setting opens on the big left 承接设置 title.
        .appNavigationTitle(key: destination == .gallery ? "merchant.decor.section.gallery" : destination.titleKey)
        .navigationBarTitleDisplayMode(destination == .cooperation ? .large : .inline)
        .safeAreaInset(edge: .bottom) {
            if let templateReturn { MerchantCityTemplateReturnFooter(coordinator: coordinator, action: templateReturn) }
        }
        .navigationDestination(item: model.decorNavigationBinding()) { route in
            if route.isCurrent(document: model) {
                MerchantOperationsDocumentView(reader: route.reader, destination: route.destination,
                    imageHost: imageHost, templateAssistFactory: templateAssistFactory).id(route.id)
            } else { Text("merchant.business.stale") }
        }
        .cyGuardedBack(when: coordinator.isDirty) { confirmDiscard = true }
        .toolbar {
            if destination == .decor {
                ToolbarItemGroup(placement: .bottomBar) {
                    ForEach(MerchantDecorEditorTarget.allCases, id: \.self) { target in
                        if let route = MerchantDecorEditorRoute(document: model, target: target) {
                            Button { model.openDecorEditor(route) } label: {
                                Text(LocalizedStringKey(target.destination.titleKey))
                            }.accessibilityIdentifier("merchant.decor.open." + target.rawValue)
                        }
                    }
                }
            }
            if templateReturn != nil, !coordinator.isDirty {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.cancel") { dismiss() }.disabled(coordinator.isBusy)
                        .accessibilityIdentifier("merchant.cityTemplate.cancelEditor")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("merchant.operations.reloadSource", systemImage: "arrow.clockwise") {
                    if coordinator.isDirty { confirmReload = true } else { Task { await model.load() } }
                }.disabled(coordinator.isBusy).accessibilityIdentifier("merchant.operations.reload")
            }
        }
        .interactiveDismissDisabled(coordinator.isDirty || coordinator.isBusy)
        .cyModalConfirm(
            isPresented: confirmDiscard,
            title: appLocalized("merchant.operations.discardTitle", locale: locale),
            // pq-merchant 12-10: MP gallery discard sheet says 离开后，本次相册修改不会保留。
            message: destination == .gallery
                ? appLocalized("pqm.gallery.discardBody", locale: locale)
                : appLocalized("merchant.operations.discardBody", locale: locale),
            cancelTitle: appLocalized("merchant.operations.keepEditing", locale: locale),
            confirmTitle: appLocalized("merchant.operations.discard", locale: locale),
            isDestructive: true,
            cancelIdentifier: "merchant.operations.keepEditing",
            onCancel: { confirmDiscard = false },
            onConfirm: {
                confirmDiscard = false
                model.discard()
                dismiss()
            }
        )
        .cyModalConfirm(
            isPresented: confirmReload,
            title: appLocalized("merchant.operations.discardTitle", locale: locale),
            message: appLocalized("merchant.operations.discardBody", locale: locale),
            cancelTitle: appLocalized("merchant.operations.keepEditing", locale: locale),
            confirmTitle: appLocalized("merchant.operations.discardReload", locale: locale),
            isDestructive: true,
            cancelIdentifier: "merchant.operations.keepEditing",
            confirmIdentifier: "merchant.operations.discardReload",
            onCancel: { confirmReload = false },
            onConfirm: {
                confirmReload = false
                model.discard(); Task { await model.load() }
            }
        )
        .cySheet(item: Binding(get: { coordinator.isCurrent ? coordinator.confirmation : nil }, set: { if $0 == nil { model.cancel() } })) { confirmation in
            MerchantOperationsConfirmationView(model: model, confirmation: confirmation)
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.merchant)
        }
        .task(id: reader.scope) { await model.loadForAppearance() }
        .onChange(of: reader.scope) { _, _ in model.invalidate() }
        .onDisappear { model.documentDisappeared() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.retireDecorNavigation(); model.leaveImages() }
            else { Task { await model.refreshImages() } }
        }
    }
}

/// Shown only for the offline example account. Live screens no longer carry a standing
/// "saving is unavailable" banner; a failed save reports itself where it happens.
struct MerchantOperationsBoundary: View {
    let isExample: Bool
    var body: some View {
        if isExample {
            Label("merchant.operations.exampleBoundary", systemImage: "info.circle")
                .font(.footnote).foregroundStyle(CYColor.textTertiary).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("merchant.operations.boundary")
        }
    }
}
struct MerchantOperationsIssueView: View {
    let issue: MerchantOperationsIssue
    var body: some View {
        switch issue {
        case .key(let key): Text(LocalizedStringKey(key)).foregroundStyle(CYColor.textTertiary).accessibilityIdentifier("merchant.operations.issue")
        case .server(let text): Text(verbatim: text).foregroundStyle(CYColor.textTertiary).accessibilityIdentifier("merchant.operations.issue")
        }
    }
}

private struct MerchantOperationsCityView: View {
    let catalog: MerchantCityCatalog
    @Environment(\.merchantCityNodeHubDestination) private var cityNodeHub
    var body: some View {
        List {
            Section {
                if let cityNodeHub { NavigationLink { cityNodeHub() } label: { Text("merchantCityNode.title", tableName: "MerchantCityNode") }.accessibilityIdentifier("merchant.operations.cityNodeHub") }
                if let used = catalog.used, let max = catalog.max, used >= 0, max > 0 {
                    LabeledContent("merchant.operations.quota", value: "\(used) / \(max)")
                    if catalog.quotaExhausted { Text("merchant.operations.quotaExhausted").foregroundStyle(CYColor.textTertiary) }
                }
            }
            Section("merchant.operations.nodes") {
                if catalog.nodes.isEmpty { Text("merchant.operations.empty") }
                ForEach(catalog.nodes) { node in
                    NavigationLink {
                        List {
                            if let name = node.name { LabeledContent("merchant.operations.name", value: name) }
                            if let address = node.address { LabeledContent("merchant.operations.address", value: address) }
                            Text(LocalizedStringKey(node.status == 1 ? "merchant.operations.node.online" : node.status == 0 ? "merchant.operations.node.offline" : "merchant.operations.review.unknown"))
                            if let template = node.templateTitle { LabeledContent("merchant.operations.template", value: template) }
                            if let tags = node.tagsText { LabeledContent("merchant.operations.tags", value: tags) }
                        }.cyPageTitle("merchant.operations.nodeDetail")
                    } label: {
                        if let name = node.name, !name.isEmpty { Text(verbatim: name) } else { Text("merchant.operations.untitled") }
                    }.accessibilityIdentifier("merchant.operations.node." + String(node.id))
                }
            }
            Section("merchant.operations.applications") {
                if catalog.applications.isEmpty { Text("merchant.operations.empty") }
                ForEach(catalog.applications) { application in
                    VStack(alignment: .leading, spacing: 8) {
                        if let name = application.name { Text(verbatim: name).cyText(.cardTitle) }
                        Text(LocalizedStringKey(application.applicationType == 2 ? "merchant.operations.claim" : application.applicationType == 1 ? "merchant.operations.placement" : "merchant.operations.review.unknown"))
                        Text(LocalizedStringKey(application.reviewKey))
                        if application.status == 2, let reason = application.reason { Text(verbatim: reason).foregroundStyle(CYColor.textTertiary) }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("merchant.operations.application." + String(application.id))
                }
            }
        }.accessibilityIdentifier("merchant.operations.cityCatalog")
    }
}
private struct MerchantOperationsAssetsView: View {
    let resources: MerchantAssetResources
    var body: some View {
        List {
            Section("merchant.operations.voice") {
                Text(LocalizedStringKey(resources.voice.statusKey)).accessibilityIdentifier("merchant.operations.voiceStatus")
            }
            Section("merchant.operations.avatar") {
                Text(LocalizedStringKey(resources.avatar.available ? "merchant.operations.providerAvailable" : "merchant.operations.providerUnavailable"))
                ForEach(Array(resources.avatar.styles.enumerated()), id: \.offset) { _, style in Text(verbatim: style) }
                if let job = resources.avatar.job {
                    Text(LocalizedStringKey(job.statusKey)).accessibilityIdentifier("merchant.operations.avatarStatus")
                    if let style = job.style { LabeledContent("merchant.operations.style", value: style) }
                    if job.status == "FAILED", let reason = job.failReason { Text(verbatim: reason).foregroundStyle(CYColor.textTertiary) }
                } else { Text("merchant.operations.noAvatarJob") }
            }
        }
    }
}


/// Value navigation freezes an existing editor target and never mutates the source draft.
enum MerchantDecorEditorTarget: String, CaseIterable {
    case gallery, cooperation
    var destination: MerchantOperationsDestination {
        switch self { case .gallery: return .gallery; case .cooperation: return .cooperation }
    }
}
@MainActor struct MerchantDecorEditorRoute: Hashable, Identifiable {
    nonisolated let id = UUID()
    let reader: any MerchantOperationsReading
    let destination: MerchantOperationsDestination
    private let source: ObjectIdentifier
    private let scope: UUID
    private let draftIdentity: UUID
    private let navigationGeneration: UUID
    init?(document: MerchantOperationsViewModel, target: MerchantDecorEditorTarget) {
        let coordinator = document.coordinator
        guard coordinator.destination == .decor, coordinator.isCurrent,
              coordinator.reader.isConfigured, !coordinator.isBusy, !coordinator.isLocked,
              coordinator.confirmation == nil, case .decor = coordinator.draft else { return nil }
        reader = coordinator.reader; destination = target.destination
        source = ObjectIdentifier(document); scope = reader.scope; draftIdentity = coordinator.draftIdentity
        navigationGeneration = document.decorNavigationGeneration
    }
    func isCurrent(document: MerchantOperationsViewModel) -> Bool {
        let coordinator = document.coordinator
        return navigationGeneration == document.decorNavigationGeneration
            && !reader.hasPending(.decor)
            && source == ObjectIdentifier(document) && ObjectIdentifier(reader) == ObjectIdentifier(coordinator.reader)
            && reader.scope == scope && reader.isConfigured && reader.isAuthenticated
            && coordinator.destination == .decor && coordinator.isCurrent && coordinator.draftIdentity == draftIdentity
            && !coordinator.isBusy && !coordinator.isLocked && coordinator.confirmation == nil
    }
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    nonisolated func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// MC7-19-7: 营业状态 as an inline switch on 品牌中心 (MP decor index.wxml:75-82, index.js `toggleBusiness`/`saveBusinessStatus`).
/// The write is the same reviewed `saveReviewed(.businessStatus)` the workbench header uses; the value is read back after
/// every attempt, so the switch always shows what the server holds. Receipt 营业状态已保存 / failure 营业状态保存失败.
@MainActor private struct MerchantDecorBusinessStatusToggle: View {
    let reader: any MerchantOperationsReading
    let merchantID: Int
    @Environment(\.locale) private var locale
    @State private var status: MerchantBusinessStatus?
    @State private var busy = false
    let onResult: (String) -> Void
    var body: some View {
        // vf-merchant2 12-11: MP `dc-status` — the 营业中 / 已打烊 word, then the cy-switch right after it (no icon).
        HStack(spacing: VFM2BDecor.rpx(19)) {
            Text(LocalizedStringKey((status ?? .open).titleKey))
                .font(.caption)
                .foregroundStyle(CYColor.textPrimary)
                .accessibilityHidden(true)
            toggle
        }
    }
    private var toggle: some View {
        Toggle(isOn: Binding(get: { status == .open }, set: { on in Task { await save(on ? .open : .closed) } })) {
            Text(LocalizedStringKey((status ?? .open).titleKey))
        }
        .labelsHidden()
        .disabled(status == nil || busy)
        .accessibilityLabel(Text("merchantCoop.decor.businessStatus.toggle"))
        .accessibilityValue(Text(LocalizedStringKey((status ?? .closed).titleKey)))
        .accessibilityIdentifier("merchant.operations.entry.businessStatus.toggle")
        .task(id: reader.scope) { await load() }
    }
    private func load() async {
        let scope = reader.scope
        guard let doc = try? await reader.document(.businessStatus), !Task.isCancelled, scope == reader.scope,
              case .draft(.businessStatus(let state)) = doc else { return }
        status = state.status
    }
    private func save(_ next: MerchantBusinessStatus) async {
        guard !busy, let current = status, current != next,
              let draft = try? MerchantStoreBusinessStatus(merchantID: merchantID, status: next),
              let baseline = try? MerchantStoreBusinessStatus(merchantID: merchantID, status: current) else { return }
        busy = true
        defer { busy = false }
        var failed = false
        do { try await reader.saveReviewed(.businessStatus(draft), baseline: .businessStatus(baseline)) }
        catch is CancellationError { return }
        catch { failed = true }
        await load()
        if !failed && status == next { onResult(appLocalized("merchantCoop.decor.businessStatus.saved", locale: locale)) }
        else { onResult(appLocalized("merchantCoop.decor.businessStatus.failed", locale: locale)) }
    }
}

// MARK: - pq-merchant 12-10: MP decor identity header and 入驻资料 card

/// MP decor home `dc-identity` + first `dc-card` (index.wxml:61-92): logo avatar with an edit badge and the store
/// name, then the card holding the 5:3 cover image and the 营业状态 row. Logo / name come from the existing profile
/// document read and the cover from the decor document read (profile writers only; others see the access name).
/// A profile writer taps the avatar or the cover to open the existing native profile / decor editor, where the
/// reviewed save and the retained image picker already live (MP opens its own image editor there). Nothing is
/// written from here.
@MainActor fileprivate struct MerchantDecorIdentityHeader<ProfileEditor: View, CoverEditor: View, StatusRow: View>: View {
    let reader: any MerchantOperationsReading
    let fallbackName: String?
    let canEdit: Bool
    let profileEditor: () -> ProfileEditor
    let coverEditor: () -> CoverEditor
    let statusRow: () -> StatusRow
    @State private var logo: String?
    @State private var name: String?
    @State private var cover: String?

    init(reader: any MerchantOperationsReading, fallbackName: String?, canEdit: Bool,
         @ViewBuilder profileEditor: @escaping () -> ProfileEditor,
         @ViewBuilder coverEditor: @escaping () -> CoverEditor,
         @ViewBuilder statusRow: @escaping () -> StatusRow) {
        self.reader = reader
        self.fallbackName = fallbackName
        self.canEdit = canEdit
        self.profileEditor = profileEditor
        self.coverEditor = coverEditor
        self.statusRow = statusRow
    }

    var body: some View {
        // vf-merchant2 12-11: MP `dc-identity` sits on the page (no card), 8rpx above the store `dc-card`
        // that holds the cover flush to its edges and the `dc-status` row.
        VStack(alignment: .leading, spacing: VFM2BDecor.cardGap) {
            identityRow
                .task(id: reader.scope) { await load() }
                .padding(.bottom, VFM2BDecor.rpx(8))
            VStack(spacing: 0) {
                coverRow
                statusRow()
            }
            .vfm2bDecorCard()
        }
    }

    private var displayName: String? {
        let value = (name ?? fallbackName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
    private var coverURL: URL? { QuestifyCardArtwork.safeURL(cover) }

    @ViewBuilder private var identityRow: some View {
        if canEdit {
            NavigationLink { profileEditor() } label: { identityLabel }
                .buttonStyle(CYListRowButtonStyle())
                .accessibilityHint(Text("pqm.decor.editLogo"))
                .accessibilityIdentifier("merchant.operations.identity.logo")
        } else {
            identityLabel
                .accessibilityIdentifier("merchant.operations.identity")
        }
    }

    private var identityLabel: some View {
        // MP `.dc-name`: 42rpx bold (22pt → title2), 23rpx after the 138rpx avatar; the placeholder keeps the same ink.
        HStack(spacing: VFM2BDecor.rpx(23)) {
            avatar
            if let displayName {
                Text(verbatim: displayName)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("pqm.decor.namePlaceholder")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var avatar: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let url = QuestifyCardArtwork.safeURL(logo) {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image { image.resizable().scaledToFill() } else { avatarFallback }
                    }
                } else {
                    avatarFallback
                }
            }
            .frame(width: VFM2BDecor.rpx(138), height: VFM2BDecor.rpx(138))
            .clipShape(Circle())
            // MP `dc-edit-hit--avatar` (right -12px, bottom -8px, 44px hit) centres the badge 4pt past the edge.
            if canEdit { editBadge.offset(x: VFM2BDecor.rpx(8)) }
        }
        .accessibilityHidden(true)
    }

    /// MP `.dc-avatar`: surface-strong circle with the name's first character (62rpx bold); the store symbol
    /// stands in only when there is no name yet, so no text is invented.
    private var avatarFallback: some View {
        Circle()
            .fill(CYColor.bgSurfaceStrong)
            .overlay {
                Group {
                    if let initial = displayName?.first { Text(verbatim: String(initial)).font(.title.weight(.bold)) }
                    else { Image(systemName: "storefront").font(.title2) }
                }
                .foregroundStyle(CYColor.textPrimary)
                .accessibilityHidden(true)
            }
    }

    /// MP `.dc-edit-badge`: 54rpx white circle, 2rpx subtle border, 30rpx edit glyph.
    private var editBadge: some View {
        Image(systemName: "pencil")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(CYColor.textPrimary)
            .frame(width: VFM2BDecor.rpx(54), height: VFM2BDecor.rpx(54))
            .background(Circle().fill(CYColor.bgSurface))
            .overlay(Circle().strokeBorder(CYColor.borderSubtle, lineWidth: 1))
            .accessibilityHidden(true)
    }

    /// MP `dc-cover-wrap`: writers always see the tile (添加店铺封面 placeholder when empty); others only a set cover.
    @ViewBuilder private var coverRow: some View {
        if canEdit {
            NavigationLink { coverEditor() } label: { coverArt }
                .buttonStyle(CYListRowButtonStyle())
                .accessibilityLabel(Text("pqm.decor.editCover"))
                .accessibilityIdentifier("merchant.operations.identity.cover")
        } else if coverURL != nil {
            coverArt
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("pqm.decor.coverLabel"))
                .accessibilityAddTraits(.isImage)
        }
    }

    /// MP `.dc-cover`: full card width, 403.8rpx tall (5:3 of the 673rpx content width), 31rpx radius; the edit
    /// badge sits 16pt in from the bottom-right corner (`dc-edit-hit--cover`).
    private var coverArt: some View {
        Color.clear
            .aspectRatio(5.0 / 3.0, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay { coverFill }
            .clipShape(RoundedRectangle(cornerRadius: VFM2BDecor.rpx(31), style: .continuous))
            .overlay(alignment: .bottomTrailing) {
                if canEdit { editBadge.padding(VFM2BDecor.rpx(31)) }
            }
    }

    @ViewBuilder private var coverFill: some View {
        if let url = coverURL {
            CYAsyncImage(url: url) { phase in
                if let image = phase.image { image.resizable().scaledToFill() } else { CYColor.bgSurfaceSubtle }
            }
        } else {
            // MP `.dc-placeholder`: subtle fill, 23rpx tertiary 添加店铺封面 centred, no icon.
            ZStack {
                CYColor.bgSurfaceSubtle
                Text("pqm.decor.addCover")
                    .font(.caption)
                    .foregroundStyle(CYColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .padding(CYSpacing.md)
            }
        }
    }

    private func load() async {
        guard canEdit else { return }
        let scope = reader.scope
        if let document = try? await reader.document(.profile), !Task.isCancelled, scope == reader.scope,
           case .draft(.profile(let value)) = document {
            logo = value.logo; name = value.name
        }
        guard !Task.isCancelled, scope == reader.scope else { return }
        if let document = try? await reader.document(.decor), !Task.isCancelled, scope == reader.scope,
           case .draft(.decor(let value)) = document {
            cover = value.coverImage
        }
    }
}

/// MP decor home 入驻资料 · 执照 · 品牌材料 (index.wxml:107-111, `goSection` view=qualification): the materials sent
/// with the merchant application. The app keeps them on the application page, so the row opens it the same way the
/// inactive-identity 去商家入驻 action does (injected workbench hook; without it the row is read-only). Read-only here.
@MainActor fileprivate struct MerchantDecorQualificationRow: View {
    @Environment(\.merchantOpenApplication) private var openApplication
    var body: some View {
        Group {
            if let openApplication {
                Button(action: openApplication) { label }
                    .buttonStyle(CYListRowButtonStyle())
                    .accessibilityIdentifier("merchant.operations.entry.qualification")
            } else {
                // No injected application hook (player release gate): show the row read-only, no direct apply route.
                label
                    .accessibilityIdentifier("merchant.operations.entry.qualification")
            }
        }
        .vfm2bDecorCard()
    }
    /// MP cy-cell 入驻资料 · 执照 · 品牌材料 in its own `dc-card`.
    private var label: some View {
        VFM2BDecorCell(title: "pqm.decor.qualification", showsArrow: openApplication != nil) {
            Text("pqm.decor.qualification.value")
        }
    }
}

// MARK: - vf-merchant2 12-11: MP decor `dc-*` metrics shared by the decor home, gallery and coop-setting

/// The MP decor pages are drawn on a 390pt Figma frame (`design.wxss`): rpx → pt = rpx × 390 / 750.
enum VFM2BDecor {
    static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 }
    /// `.dc-content` side padding and gap, `.dc-card` radius (38.5rpx = 20pt).
    static let pageX = rpx(38.5)
    static let cardGap = rpx(38.5)
    static let cardRadius = rpx(38.5)
    /// cy-cell inside `.dc-page`: 104rpx min height, 31rpx side padding, 8rpx gaps (`--cy-comp-cell-*`).
    static let cellHeight = rpx(104)
    static let cellPadX = rpx(31)
    static let cellGap = rpx(8)
}

extension View {
    /// MP `.dc-card`: white surface, 20pt continuous radius, content clipped, no border or shadow.
    func vfm2bDecorCard() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .background(CYColor.bgSurface, in: RoundedRectangle(cornerRadius: VFM2BDecor.cardRadius, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: VFM2BDecor.cardRadius, style: .continuous))
    }
}

/// MP cy-cell on the decor pages: 13pt primary title, 12pt tertiary value aligned right next to the chevron,
/// 54pt min height, 16pt side inset. Pass `showsArrow: false` for the read-only state (MP `arrow="{{false}}"`).
struct VFM2BDecorCell<Value: View>: View {
    let title: Text
    var showsArrow = true
    let value: Value

    init(title: LocalizedStringKey, showsArrow: Bool = true, @ViewBuilder value: () -> Value) {
        self.title = Text(title); self.showsArrow = showsArrow; self.value = value()
    }
    init(titleText: Text, showsArrow: Bool = true, @ViewBuilder value: () -> Value) {
        self.title = titleText; self.showsArrow = showsArrow; self.value = value()
    }

    var body: some View {
        HStack(spacing: VFM2BDecor.cellGap) {
            title
                .font(.footnote)
                .foregroundStyle(CYColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: VFM2BDecor.cellGap)
            value
                .font(.caption)
                .foregroundStyle(CYColor.textTertiary)
                .multilineTextAlignment(.trailing)
            if showsArrow {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(CYColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, VFM2BDecor.cellPadX)
        .frame(maxWidth: .infinity, minHeight: VFM2BDecor.cellHeight, alignment: .leading)
        .contentShape(Rectangle())
    }
}

extension VFM2BDecorCell where Value == EmptyView {
    init(title: LocalizedStringKey, showsArrow: Bool = true) {
        self.init(title: title, showsArrow: showsArrow) { EmptyView() }
    }
    init(titleText: Text, showsArrow: Bool = true) {
        self.init(titleText: titleText, showsArrow: showsArrow) { EmptyView() }
    }
}

/// MP `.cell__hairline`: 1px `border-subtle`, inset 31rpx on both sides inside a decor card.
struct VFM2BDecorHairline: View {
    var body: some View {
        Rectangle()
            .fill(CYColor.borderSubtle)
            .frame(height: 1)
            .padding(.horizontal, VFM2BDecor.cellPadX)
            .accessibilityHidden(true)
    }
}
