import SwiftUI

@MainActor final class MerchantBusinessViewModel: ObservableObject {
    let coordinator: MerchantBusinessCoordinator
    @Published private(set) var revision = 0
    @Published var listFilters = MerchantBusinessListFilters()
    private(set) var aftercareLoadedPages: MerchantAftercareLoadedPages?
    private(set) var aftercareLoadFailureKey: String?
    private(set) var reviewLoadedPages: MerchantReviewLoadedPages?
    private var refundPreviewValue: MerchantLedgerRefundPreview?
    private var refundPreviewBaseline: MerchantBusinessSnapshot?
    private var refundPreviewScope: MerchantBusinessScope?
    private var refundPreviewAuthorization: UUID?
    private var refundPreviewVisible = false
    private var refundPreviewActive = false
    private var refundPreviewPermit = UUID()
    func ledgerPreviewAppeared(active: Bool) {
        refundPreviewVisible = true; refundPreviewActive = active; refundPreviewPermit = UUID()
    }
    func ledgerPreviewDisappeared() {
        refundPreviewVisible = false; ledgerPreviewSceneChanged(active: false)
    }
    func ledgerPreviewSceneChanged(active: Bool) {
        refundPreviewActive = refundPreviewVisible && active; refundPreviewPermit = UUID()
        refundPreviewValue = nil; refundPreviewBaseline = nil; revision += 1
    }
    var ledgerRefundPreview: MerchantLedgerRefundPreview? {
        guard refundPreviewVisible, refundPreviewActive, coordinator.reader.isConfigured, coordinator.isCurrent,
              coordinator.reader.scope == refundPreviewScope,
              coordinator.reader.authorizationGeneration == refundPreviewAuthorization,
              coordinator.snapshot == refundPreviewBaseline else { return nil }
        return refundPreviewValue
    }
    private(set) var customerQueryAuthorization: (scope: MerchantBusinessScope, authorization: UUID?)?
    private var loadGeneration = 0
    private struct TeamResult {
        let query: MerchantBusinessQuery
        let id: UUID
        let scope: MerchantBusinessScope
        let authorization: UUID?
        let merchantID: Int
        let receipt: MerchantBusinessReceipt
    }
    private struct TeamReadRecovery {
        let query: MerchantBusinessQuery
        let id: UUID
        let scope: MerchantBusinessScope
        let authorization: UUID?
        let merchantID: Int
    }
    private var teamReadRecovery: TeamReadRecovery?
    var teamRecoveryID: UUID? {
        guard teamPageVisible, teamPageActive, let recovery = teamReadRecovery,
              coordinator.reader.scope == recovery.scope,
              coordinator.reader.authorizationGeneration == recovery.authorization else { return nil }
        return recovery.id
    }
    func retryTeamRead(_ id: UUID) async {
        guard teamRecoveryID == id, let recovery = teamReadRecovery, !coordinator.isBusy else { return }
        await load(recovery.query, appendAftercare: false, expectedTeamRecovery: id,
                   expectedTeamMerchantID: recovery.merchantID)
    }
    private var teamResult: TeamResult?
    private var teamPageVisible = false
    private var teamPageActive = false
    var teamReturnReceipt: MerchantBusinessReceipt? {
        guard teamPageVisible, teamPageActive, let result = teamResult,
              coordinator.reader.scope == result.scope,
              coordinator.reader.authorizationGeneration == result.authorization else { return nil }
        return result.receipt
    }
    func teamPageAppeared(active: Bool) { teamPageVisible = true; teamPageSceneChanged(active: active) }
    func teamPageSceneChanged(active: Bool) {
        teamPageActive = teamPageVisible && active
        if !teamPageActive {
            if teamPageVisible, let result = teamResult {
                teamReadRecovery = .init(query: result.query, id: result.id, scope: result.scope,
                                         authorization: result.authorization, merchantID: result.merchantID)
            }
            teamResult = nil
        }
        revision += 1
    }
    func teamPageDisappeared() { teamPageVisible = false; teamPageSceneChanged(active: false); teamReadRecovery = nil }

    static func resultRefreshQuery(_ query: MerchantBusinessQuery) -> MerchantBusinessQuery? {
        switch query { case .operators: return .operators; case .reviews: return .reviews(page: 1); default: return nil }
    }

    private var filterScope: MerchantBusinessScope?
    private var filterMerchantID: Int?
    init(reader: any MerchantBusinessReading, journal: any MerchantBusinessIntentStore) { coordinator = .init(reader: reader, journal: journal) }
    func load(_ query: MerchantBusinessQuery) async { await load(query, appendAftercare: false) }
    func loadMoreAftercare() async {
        guard !coordinator.isBusy, let snapshot = coordinator.snapshot, let pages = aftercareLoadedPages else { return }
        guard coordinator.isCurrent,
              pages.matches(scope: coordinator.reader.scope, authorizationGeneration: coordinator.reader.authorizationGeneration, access: snapshot.access) else {
            invalidate(); aftercareLoadFailureKey = "merchant.business.stale"; revision += 1; return
        }
        guard pages.hasMore, snapshot.document.query == .aftercare(pages.bucket, page: pages.page) else { return }
        await load(.aftercare(pages.bucket, page: pages.page + 1), appendAftercare: true)
    }
    func loadMoreReviews() async {
        guard !coordinator.isBusy, let snapshot = coordinator.snapshot, let pages = reviewLoadedPages else { return }
        guard coordinator.isCurrent,
              pages.matches(scope: coordinator.reader.scope, authorizationGeneration: coordinator.reader.authorizationGeneration, access: snapshot.access) else {
            invalidate(); aftercareLoadFailureKey = "merchant.business.stale"; revision += 1; return
        }
        guard pages.hasMore, snapshot.document.query == .reviews(page: pages.page) else { return }
        await load(.reviews(page: pages.page + 1), appendAftercare: false, appendReviews: true)
    }
    func reviewSourcePage(for row: MerchantBusinessRecord) -> MerchantReviewSourcePage? {
        guard coordinator.isCurrent, let snapshot = coordinator.snapshot, let pages = reviewLoadedPages,
              pages.matches(scope: coordinator.reader.scope, authorizationGeneration: coordinator.reader.authorizationGeneration, access: snapshot.access) else { return nil }
        return pages.sourcePage(for: row)
    }
    /// Client `MerchantReviewFilter` stays a presentation filter. Non-all tabs use the manage-tab names (`photos` → `photo`).
    private func reviewsServerFilter(for query: MerchantBusinessQuery) -> String? {
        guard case .reviews = query else { return nil }
        switch listFilters.review {
        case .all: return nil
        case .pending: return "pending"
        case .low: return "low"
        case .photos: return "photo"
        case .platform: return "platform"
        }
    }
    private func load(_ requested: MerchantBusinessQuery, appendAftercare: Bool, appendReviews: Bool = false, expectedTeamResult: UUID? = nil, expectedTeamRecovery: UUID? = nil, expectedTeamMerchantID: Int? = nil) async {
        // A retired queued read must not clear a newer snapshot or its original result.
        guard !Task.isCancelled else { return }
        // A refresh always starts a fresh page-one generation. No old rows survive
        // a refresh, failed replacement, bucket/context change or dismissal.
        let resultQuery = Self.resultRefreshQuery(requested)
        if teamReadRecovery?.query != resultQuery { teamReadRecovery = nil }
        if teamResult?.query != resultQuery || teamReturnReceipt == nil { teamResult = nil }
        let query: MerchantBusinessQuery
        if case .aftercare = requested, !appendAftercare { query = requested.paged(1) }
        else if !appendReviews, let result = teamResult, result.query == resultQuery { query = result.query }
        else { query = requested }
        if filterScope != coordinator.reader.scope { listFilters = .init(); filterMerchantID = nil }
        filterScope = coordinator.reader.scope
        if !appendAftercare { aftercareLoadedPages = nil }
        if !appendReviews { reviewLoadedPages = nil }
        aftercareLoadFailureKey = nil
        refundPreviewValue = nil; refundPreviewBaseline = nil
        let previewPermit = refundPreviewVisible && refundPreviewActive ? refundPreviewPermit : nil
        customerQueryAuthorization = nil
        loadGeneration += 1
        let generation = loadGeneration, scope = coordinator.reader.scope, authorization = coordinator.reader.authorizationGeneration
        revision += 1; await coordinator.load(query, reviewsServerFilter: reviewsServerFilter(for: query))
        guard generation == loadGeneration else { return }
        defer { revision += 1 }
        guard !Task.isCancelled, scope == coordinator.reader.scope, authorization == coordinator.reader.authorizationGeneration else {
            aftercareLoadedPages = nil; reviewLoadedPages = nil; coordinator.invalidate(); return
        }
        if let expectedTeamResult, (teamResult?.id != expectedTeamResult || teamReturnReceipt == nil) {
            coordinator.invalidate(); return
        }
        if let expectedTeamRecovery, teamRecoveryID != expectedTeamRecovery {
            coordinator.invalidate(); return
        }
        guard coordinator.isCurrent, let snapshot = coordinator.snapshot, snapshot.document.query == query, coordinator.failureKey == nil else {
            aftercareLoadedPages = nil; reviewLoadedPages = nil; return
        }
        if let expectedTeamMerchantID, snapshot.access.merchantID != expectedTeamMerchantID {
            teamReadRecovery = nil; coordinator.invalidate(); aftercareLoadFailureKey = "merchant.business.stale"; return
        }
        if expectedTeamRecovery != nil { teamReadRecovery = nil }
        if let result = teamResult, snapshot.access.merchantID != result.merchantID {
            teamResult = nil; coordinator.invalidate(); aftercareLoadFailureKey = "merchant.business.stale"; revision += 1; return
        }
        if case .customers = query, let scope { customerQueryAuthorization = (scope, authorization) }
        let currentMerchant = snapshot.access.merchantID
        if let filterMerchantID, filterMerchantID != currentMerchant { listFilters = .init() }
        filterMerchantID = currentMerchant
        if case .reviews(let page) = query, let scope {
            do {
                if appendReviews {
                    guard var pages = reviewLoadedPages else { throw MerchantBusinessFailure.stale }
                    try pages.append(snapshot, scope: scope, authorizationGeneration: authorization)
                    reviewLoadedPages = pages
                } else if page == 1 {
                    reviewLoadedPages = try .init(snapshot: snapshot, scope: scope, authorizationGeneration: authorization)
                }
            } catch {
                reviewLoadedPages = nil; coordinator.invalidate(); aftercareLoadFailureKey = "merchant.business.stale"
            }
        }
        if case .redemptions(let filter, _) = query, let scope, let previewPermit,
           !MerchantLedgerRefundPreview.buckets(filter: filter).isEmpty {
            await loadRefundPreview(snapshot, filter: filter, generation: generation, permit: previewPermit,
                                    scope: scope, authorization: authorization)
        }
        if case .aftercare = query, let scope {
            do {
                if appendAftercare {
                    guard var pages = aftercareLoadedPages else { throw MerchantBusinessFailure.stale }
                    try pages.append(snapshot, scope: scope, authorizationGeneration: authorization)
                    aftercareLoadedPages = pages
                } else {
                    aftercareLoadedPages = try .init(snapshot: snapshot, scope: scope, authorizationGeneration: authorization)
                }
            } catch {
                aftercareLoadedPages = nil; coordinator.invalidate(); aftercareLoadFailureKey = "merchant.business.stale"
            }
        }
    }
    private func loadRefundPreview(_ baseline: MerchantBusinessSnapshot, filter: String, generation: Int,
                                   permit: UUID, scope: MerchantBusinessScope, authorization: UUID?) async {
        func current() -> Bool {
            !Task.isCancelled && refundPreviewVisible && refundPreviewActive && refundPreviewPermit == permit &&
            generation == loadGeneration && coordinator.reader.isConfigured && coordinator.isCurrent &&
            coordinator.reader.scope == scope && coordinator.reader.authorizationGeneration == authorization &&
            coordinator.snapshot == baseline && coordinator.failureKey == nil
        }
        guard current() else { return }
        refundPreviewBaseline = baseline; refundPreviewScope = scope; refundPreviewAuthorization = authorization
        guard baseline.access.allows("merchant:aftercare:read") else {
            refundPreviewValue = .init(included: false); return
        }
        refundPreviewValue = .init(included: true, loading: true); revision += 1
        var pages: [MerchantLedgerRefundPreview.Page] = []
        for bucket in MerchantLedgerRefundPreview.buckets(filter: filter) {
            guard current() else { return }
            do {
                let response = try await coordinator.reader.snapshot(.aftercare(bucket, page: 1))
                guard current() else { return }
                guard response.access == baseline.access else {
                    refundPreviewValue = .init(included: false); return
                }
                pages.append(try .init(bucket: bucket, snapshot: response, access: baseline.access))
            } catch {
                guard current() else { return }
                if Self.refundPreviewAccessInvalidated(error) {
                    refundPreviewValue = .init(included: false); return
                }
                if let failed = try? MerchantLedgerRefundPreview.Page(bucket: bucket, snapshot: nil, access: baseline.access) {
                    pages.append(failed)
                }
            }
        }
        guard current() else { return }
        refundPreviewValue = .init(included: true, pages: pages)
    }
    private static func refundPreviewAccessInvalidated(_ error: Error) -> Bool {
        if let error = error as? APIError { return error == .unauthorized || error == .notConfigured }
        guard let failure = error as? MerchantBusinessFailure else { return false }
        switch failure {
        case .denied, .disabled, .stale: return true
        case .rejected(let status, _) where status == 401 || status == 403: return true
        default: return false
        }
    }
    func unfilteredRows(in section: MerchantBusinessSection, query: MerchantBusinessQuery) -> [MerchantBusinessRecord] {
        if case .reviews = query, let pages = reviewLoadedPages {
            guard coordinator.isCurrent, let snapshot = coordinator.snapshot,
                  pages.matches(scope: coordinator.reader.scope, authorizationGeneration: coordinator.reader.authorizationGeneration, access: snapshot.access) else { return [] }
            return pages.rows
        }
        guard case .aftercare(let bucket, _) = query else { return section.rows }
        guard coordinator.isCurrent, let snapshot = coordinator.snapshot, let pages = aftercareLoadedPages,
              pages.bucket == bucket,
              pages.matches(scope: coordinator.reader.scope, authorizationGeneration: coordinator.reader.authorizationGeneration, access: snapshot.access) else { return [] }
        return pages.rows
    }
    func visibleRows(in section: MerchantBusinessSection, query: MerchantBusinessQuery) -> [MerchantBusinessRecord] {
        guard let presentation = try? MerchantBusinessSection(section.id, rows: unfilteredRows(in: section, query: query)) else { return [] }
        return listFilters.rows(in: presentation, query: query)
    }
    func prepare(_ mutation: MerchantBusinessMutation) { teamReadRecovery = nil; teamResult = nil; coordinator.prepare(mutation); revision += 1 }
    func cancel() { coordinator.cancelConfirmation(); revision += 1 }
    func confirm(_ review: MerchantBusinessConfirmation) async {
        let generation = loadGeneration
        let returnQuery: MerchantBusinessQuery?
        switch review.mutation {
        case .operatorRole, .removeOperator, .revokeInvite:
            returnQuery = review.baseline.document.query == .operators ? .operators : nil
        case .review(_, _, let action, _) where action != .report:
            if case .reviews = review.baseline.document.query { returnQuery = .reviews(page: 1) }
            else { returnQuery = nil }
        default: returnQuery = nil
        }
        let ownsReview = coordinator.confirmation == review
        revision += 1; await coordinator.confirm(review); revision += 1
        guard let returnQuery, ownsReview, generation == loadGeneration,
              teamPageVisible, teamPageActive, !Task.isCancelled,
              coordinator.reader.scope == review.scope,
              coordinator.reader.authorizationGeneration == review.authorizationGeneration,
              !coordinator.isBusy, !coordinator.isLocked, coordinator.failureKey == nil,
              let receipt = coordinator.receipt else { return }
        teamResult = .init(query: returnQuery, id: review.id, scope: review.scope, authorization: review.authorizationGeneration,
                           merchantID: review.baseline.access.merchantID, receipt: receipt)
        // The existing coordinator has already confirmed the response. This is one read,
        // never a retry of the acknowledged mutation. Read errors retain the result.
        await load(returnQuery, appendAftercare: false, expectedTeamResult: review.id)
    }
    func invalidate() {
        teamReadRecovery = nil; teamResult = nil
        refundPreviewPermit = UUID(); refundPreviewValue = nil; refundPreviewBaseline = nil
        customerQueryAuthorization = nil
        loadGeneration += 1; aftercareLoadedPages = nil; reviewLoadedPages = nil; aftercareLoadFailureKey = nil
        coordinator.invalidate(); listFilters = .init(); filterScope = nil; filterMerchantID = nil; revision += 1
    }
}

@MainActor struct MerchantBusinessHomeView: View {
    @Environment(\.merchantAnchorDestination) private var merchantAnchorDestination
    @Environment(\.nativeVerificationDestination) private var nativeVerificationDestination
    let reader: any MerchantBusinessReading
    let journal: any MerchantBusinessIntentStore
    @StateObject private var accessModel = MerchantBusinessAccessModel()
    @State private var appearance = MerchantBusinessAccessAppearance()
    private var accessKey: MerchantBusinessAccessLoadKey { .init(reader: reader) }
    private let destinations: [MerchantBusinessQuery] = [.customers(.init()), .aftercare(.pending, page: 1), .reviews(page: 1), .overview,
        .redemptions(filter: "all", page: 1), .entries(source: "all", page: 1), .batches(page: 1), .verificationRecords, .operators]
    var body: some View {
        let visibleAppearance = appearance
        let renderedKey = accessKey
        let queuedRequest = accessModel.request
        List {
            if reader.isOfflineExample { Text("merchant.business.synthetic").cyText(.meta).foregroundStyle(CYColor.textSecondary).accessibilityIdentifier("merchant.business.synthetic") }
            // Entry does not grant report access; the destination rechecks original APP permissions.
            NavigationLink { SessionCityMerchantValueView() } label: { CityMerchantValueCopy.text("merchantTitle") }
                .accessibilityIdentifier("cityValue.merchant.entry")
            if let access = accessModel.access(for: reader) {
                Section {
                    Text(access.name ?? "#\(access.merchantID)").cyText(.sectionTitle).foregroundStyle(CYColor.textPrimary)
                    Text(LocalizedStringKey("merchant.business.role." + String(access.role))).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                }
                if MerchantOperatorSelfRoleCard.isShown(for: access) {
                    MerchantOperatorSelfRoleCard(access: access)
                }
                Section("merchant.business.workspace") {
                    if access.allows("merchant:basic:read") {
                        NavigationLink(value: MerchantBusinessHomeRoute(target: .anchor, reader: reader, journal: journal, anchorAccess: access)) { Text("merchant.desk.anchor.title", tableName: "MerchantDeskSkuSupply") }
                            .accessibilityIdentifier("merchant.desk.anchor.entry")
                    }
                    ForEach(destinations, id: \.self) { query in
                        if (try? access.require(query.permissions)) != nil {
                            NavigationLink(value: MerchantBusinessHomeRoute(target: .query(query), reader: reader, journal: journal)) { Label(LocalizedStringKey(query.titleKey), systemImage: symbol(query)) }
                            .accessibilityIdentifier("merchant.business.open.\(query.titleKey.split(separator: ".").last ?? "page")")
                        }
                    }
                    if access.allows("merchant:verify") {
                        NavigationLink(value: MerchantBusinessHomeRoute(target: .cityArrival(merchantID: Int64(access.merchantID)), reader: reader, journal: journal)) {
                            CityArrivalCopy.text("merchantEntry").frame(minHeight: 44)
                        }.accessibilityIdentifier("cityArrival.merchant.entry")
                        NavigationLink(value: MerchantBusinessHomeRoute(target: .scan, reader: reader, journal: journal)) {
                            Label("merchant.business.scan", systemImage: "qrcode.viewfinder")
                        }
                            .accessibilityIdentifier("merchant.business.open.scan")
                        NavigationLink(value: MerchantBusinessHomeRoute(target: .cityNode, reader: reader, journal: journal)) {
                            Label("merchant.cityRedeem.title", systemImage: "qrcode")
                        }.accessibilityIdentifier("merchant.cityRedeem.entry")
                    }
                }
            } else if accessModel.isLoading(for: reader) { CYSkeleton(variant: .card) }
            if let issue = accessModel.issue(for: reader) { Text(LocalizedStringKey(issue)).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
            CYPillButton("merchant.refreshAccess", style: .secondary) {
                accessModel.refresh(reader: reader, appearance: visibleAppearance, context: renderedKey)
            }.disabled(accessModel.isLoading(for: reader))
            .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .cyDomainScreen(.merchant)
        .cyPageTitle("merchant.business.title")
        // The destination host remains outside the access-dependent rows. Clearing
        // Home on push does not remove a destination already on the navigation stack.
        .navigationDestination(for: MerchantBusinessHomeRoute.self) { route in
            Group {
                if route.isCurrent(reader: reader, journal: journal) {
                    switch route.target {
                    case .query(let query):
                        if query == .overview { MerchantLedgerSettlementOverview(reader: route.reader) }
                        else { MerchantBusinessPage(reader: route.reader, journal: route.journal, query: query) }
                    case .scan:
                        if let nativeVerificationDestination { nativeVerificationDestination() }
                        else { MerchantScanPreviewView() }
                    case .cityNode: CityNodeRedeemView(reader: route.reader, journal: route.journal)
                    case .cityArrival(let merchantID): SessionCityArrivalMerchantView(merchantID: merchantID)
                    case .anchor:
                        if let access = route.anchorAccess, let anchor = merchantAnchorDestination(access) { anchor }
                        else { MerchantAnchorReadRecoveryPresentation(state: "notConfigured", busy: false) }
                    }
                } else { Text("merchant.business.stale") }
            }
            .cyPushedChrome(domain: .merchant)
        }
        .task(id: queuedRequest?.id) {
            if let queuedRequest { await accessModel.load(reader: reader, request: queuedRequest) }
        }
        .onAppear {
            guard appearance === visibleAppearance else { return }
            accessModel.begin(reader: reader, appearance: visibleAppearance)
        }
        .onChange(of: accessKey) { _, newKey in
            guard appearance === visibleAppearance, newKey == renderedKey,
                  newKey == MerchantBusinessAccessLoadKey(reader: reader),
                  accessModel.isActive(appearance: visibleAppearance) else { return }
            accessModel.end(appearance: visibleAppearance)
            let replacement = MerchantBusinessAccessAppearance()
            appearance = replacement
            accessModel.begin(reader: reader, appearance: replacement)
        }
        .onDisappear {
            accessModel.end(appearance: visibleAppearance)
            if appearance === visibleAppearance { appearance = MerchantBusinessAccessAppearance() }
        }
        .refreshable {
            accessModel.refresh(reader: reader, appearance: visibleAppearance, context: renderedKey)
        }
    }
    private func symbol(_ query: MerchantBusinessQuery) -> String {
        switch query {
        case .customers: return "person.2"; case .aftercare: return "arrow.uturn.backward.circle"
        case .reviews: return "star.bubble"; case .overview, .entries, .batches: return "chart.bar.doc.horizontal"
        case .operators: return "person.badge.key"; default: return "list.bullet.rectangle"
        }
    }
}

@MainActor struct MerchantBusinessPage: View {
    @State private var aftercareDetailReturnPending = false
    @Environment(\.merchantCustomerQueryDestination) private var customerQueryDestination
    /// pq-last (MP customer/index.wxml:39-52, 132-178): export strip + 我的分群 / 存为分群 on the list page.
    @Environment(\.merchantCustomerListEngagement) private var customerListEngagement
    @StateObject private var customerListTools = MerchantCustomerListToolsHolder()
    @Environment(\.merchantCoopCenterDestination) private var coopCenterDestination
    @Environment(\.locale) private var locale
    @State private var customerQueryRoute: MerchantCustomerAppliedQuery?
    @Environment(\.scenePhase) private var scenePhase
    let reader: any MerchantBusinessReading
    let journal: any MerchantBusinessIntentStore
    @State private var query: MerchantBusinessQuery
    @StateObject private var model: MerchantBusinessViewModel
    @StateObject private var draftReturn: MerchantReviewDraftReturn
    @StateObject private var aftercareReturn: MerchantAftercareDraftReturn
    @StateObject private var noteDrafts: MerchantCustomerNoteDraft
    @State private var discardNoteDraftGeneration: UUID?
    @State private var keyword = ""
    @State private var segment = "all"
    @State private var teamAccessDetailsExpanded = false
    @StateObject private var customerFilterDisclosure = MerchantCustomerFilterDisclosure()
    /// pp4 12-10: MP 管理 → 批量标签 picking mode; the per-row checkboxes show only while it is on.
    @State private var customerSelecting = false
    @State private var customerContactFlow: MerchantCustomerContactFlow?
    /// pq-merchant 12-10: MP 编辑标签与备注 sheet (customer/detail/index.wxml:100-152), and the write it handed back.
    /// Sheet actions close it first; the reviewed editor / confirmation opens from `onDismiss`, never over it.
    @State private var customerEditorOpen = false
    @State private var customerEditorDeferred: MerchantCustomerDeferredEdit?
    @State private var sourceType = 0
    @State private var sourceStart = ""
    @State private var sourceEnd = ""
    @State private var tagID = 0
    @State private var editor: MerchantBusinessEditorContext?
    /// Figma 183:1731: the decision tapped in the pinned refund bar, for the editor it opened.
    @State private var refundPreset: (editorID: UUID, decision: MerchantAftercareDecision)?
    @State private var selection: Set<Int> = []
    @State private var pendingMutation: MerchantBusinessMutation?
    @State private var pendingMutationEditorID: UUID?
    /// MC8-29-3/-4: the MP destructive confirm for 移除成员 / 撤销邀请 (fixed reason, no typed reason).
    @State private var pendingTeamDanger: MerchantTeamDangerConfirm?
    @State private var reviewSourceDestination: MerchantReviewSourcePage?
    private let reviewSource: MerchantReviewSourcePage?
    init(reader: any MerchantBusinessReading, journal: any MerchantBusinessIntentStore, query: MerchantBusinessQuery, reviewSource: MerchantReviewSourcePage? = nil) {
        self.reader = reader; self.journal = journal; self.reviewSource = reviewSource
        let owner = MerchantBusinessViewModel(reader: reader, journal: journal)
        _query = State(initialValue: query); _model = StateObject(wrappedValue: owner)
        _draftReturn = StateObject(wrappedValue: .init(owner: owner))
        _aftercareReturn = StateObject(wrappedValue: .init(owner: owner))
        _noteDrafts = StateObject(wrappedValue: .init(owner: owner))
        if case .customers(let filter) = query {
            _keyword = State(initialValue: filter.keyword); _segment = State(initialValue: filter.segment)
            _sourceType = State(initialValue: filter.sourceType ?? 0); _tagID = State(initialValue: filter.tagID ?? 0)
            _sourceStart = State(initialValue: filter.sourceStart ?? ""); _sourceEnd = State(initialValue: filter.sourceEnd ?? "")
        }
    }
    private var state: MerchantBusinessCoordinator { model.coordinator }
    /// No owner scope on a configured live reader means there is no signed-in merchant session.
    private var teamSignedOut: Bool { reader.isConfigured && !reader.isOfflineExample && reader.scope == nil }
    private var isRedemptionLedger: Bool { if case .redemptions = query { return true }; return false }
    /// vf 12-11: the MP pages with a large left page title (customer `cu-hero-title` 客户, verify-records and team
    /// `cy-page-title` 核销记录 / 经营团队) take the system large title; the other business pages keep the inline one.
    private var usesMPLargeTitle: Bool {
        switch query { case .customers, .verificationRecords, .operators: return true; default: return false }
    }
    private var isReviews: Bool { if case .reviews = query { return true }; return false }
    /// fix/r3-merchant-coop-a: page-specific full-page sign-in / denied / not-found / load-failed states.
    private var pageGate: MerchantBusinessPageGate? {
        MerchantBusinessPageGate.resolve(query: query, failureKey: model.aftercareLoadFailureKey ?? state.failureKey,
                                         failure: state.failure, hasSnapshot: state.snapshot != nil, isBusy: state.isBusy,
                                         loadedRecordMissing: state.snapshot.map { snapshot in
                                             state.isCurrent && snapshot.document.query == query && !snapshot.document.rows.contains { $0.kind == .redemption }
                                         } ?? false)
    }
    @ViewBuilder private var pageContent: some View {
        let renderedTeamScope = reader.scope
        let renderedTeamAuthorization = reader.authorizationGeneration
        List {
            if reader.isOfflineExample { Text("merchant.business.synthetic").cyText(.meta).foregroundStyle(CYColor.textSecondary) }
            filters
            if state.isBusy {
                if case .customers = query, state.snapshot != nil {
                    // MC7-14-10 (customer/index.wxml:65): rows stay; one inline 正在更新客户名单… line.
                    Label { Text("merchant.customers.updating").cyText(.caption) } icon: { ProgressView().controlSize(.mini) }
                        .foregroundStyle(CYColor.textTertiary)
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("merchant.business.customers.updating")
                } else {
                    // vf 12-11: verify-records and team load with list skeleton rows (cy-skeleton type="list"); the customer
                    // list keeps the card skeleton (type="card").
                    CYSkeleton(variant: query == .verificationRecords || query == .operators ? .row : .card).accessibilityIdentifier("merchant.business.loading")
                }
            }
            if case .operators = query, teamSignedOut {
                // MC7-29-1: MP team/index.wxml:11 登录后查看经营团队 + 登录.
                Section { MerchantCoopSignInState(title: "merchantCoop.team.signIn", identifier: "merchant.team.signIn") }
                    .listRowBackground(Color.clear)
            } else if case .operators = query, state.failureKey == "merchant.business.denied" {
                // MC7-29-2: MP team/index.wxml:12 当前身份不能查看经营团队 + 申请入驻.
                Section { MerchantCoopApplyState(title: "merchantCoop.team.denied", identifier: "merchant.team.denied") }
                    .listRowBackground(Color.clear)
            } else if let key = model.aftercareLoadFailureKey ?? state.failureKey {
                Section {
                    Text(LocalizedStringKey(key)).cyText(.body).foregroundStyle(CYColor.textPrimary).accessibilityIdentifier("merchant.business.error")
                    if case .rejected(_, let message) = state.failure, let message { Text(message).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                    if !state.isBusy, !state.isLocked { CYPillButton("action.retry", style: .secondary) { Task { await reload() } } }
                }
            }
            // MC7-13-9: no developer notice above the review list; write gating stays in the confirm sheet.
            if state.isLocked { Text("merchant.business.unknownResult").accessibilityIdentifier("merchant.business.locked") }
            if case .reviews = query, let snapshot = state.snapshot, state.isCurrent, !state.isBusy, state.failureKey == nil {
                MerchantReviewReplyRecoverySection(reader: reader, journal: journal, access: snapshot.access)
            }
            if MerchantBusinessViewModel.resultRefreshQuery(query) != nil, let recoveryID = model.teamRecoveryID {
                Section {
                    Text("merchant.business.stale")
                    Button("action.retry") { Task { await model.retryTeamRead(recoveryID) } }
                        .disabled(state.isBusy).accessibilityIdentifier("merchant.team.resultRetry")
                }
            }
            if let receipt = state.receipt ?? model.teamReturnReceipt {
                Section("merchant.business.receipt") {
                    Text(reader.isOfflineExample ? "merchant.business.syntheticSaved" : "merchant.business.productionSaved")
                    if receipt.tagsAdded { Text("merchant.customers.batchTagAdded").accessibilityIdentifier("merchant.customers.batchTagAdded") }
                    if let message = receipt.message { Text(message) }
                    if let invitation = state.operatorInvitation {
                        MerchantOperatorInvitationReceiptView(owner: model, presentationID: invitation.id)
                            .id(invitation.id)
                    }
                    if case .refund = query { Text(receipt.refundActuallyConfirmed ? "merchant.business.platformRefunded" : "merchant.business.opinionOnly") }
                    Button("action.retry") { Task { await reload() } }
                }
            }
            if let snapshot = state.snapshot, state.isCurrent {
                if !state.isBusy, state.failureKey == nil, snapshot.document.query == query {
                    MerchantLedgerInboxEntry(reader: reader, snapshot: snapshot)
                }
                if sourcePageMatches(snapshot) {
                if reviewSource != nil {
                    if !snapshot.document.rows.contains(where: { $0.id == reviewSource?.reviewID }) {
                        Text("merchant.business.reviews.sourcePageMissing").accessibilityIdentifier("merchant.business.reviews.sourcePageMissing")
                    }
                }
                summary(snapshot.document)
                if let recovery = MerchantCustomerEmptyRecovery(document: snapshot.document) {
                    let draftMatches = recovery.matchesDraft(keyword: keyword, segment: segment, sourceType: sourceType,
                                                             tagID: tagID, sourceStart: sourceStart, sourceEnd: sourceEnd)
                    MerchantCustomerEmptyRecoverySection(recovery: recovery, canApply: !state.isBusy && state.failureKey == nil && query == snapshot.document.query && draftMatches,
                                                         hasUnsubmittedFilters: !draftMatches) {
                        guard state.isCurrent, !state.isBusy, state.failureKey == nil, state.snapshot == snapshot,
                              query == snapshot.document.query,
                              recovery.matchesDraft(keyword: keyword, segment: segment, sourceType: sourceType,
                                                    tagID: tagID, sourceStart: sourceStart, sourceEnd: sourceEnd),
                              let next = recovery.recoveredQuery else { return }
                        keyword = next.keyword; segment = next.segment
                        sourceType = next.sourceType ?? 0; tagID = next.tagID ?? 0
                        sourceStart = next.sourceStart ?? ""; sourceEnd = next.sourceEnd ?? ""
                        query = .customers(next); selection = []
                        Task { await reload() }
                    }
                    // Source customer empty CTA: 先去合作中心承接项目.
                    if recovery.kind == .noCustomers, let coopCenterDestination {
                        NavigationLink { coopCenterDestination(.plaza, nil) } label: { Text(mcc("merchantCoopCenter.customerEntry", locale)) }
                            .accessibilityIdentifier("merchant.business.customers.coopCenter")
                    }
                } else if query != .operators, query != .verificationRecords, snapshot.document.sections.allSatisfy({ model.unfilteredRows(in: $0, query: snapshot.document.query).isEmpty }) && (snapshot.document.summary.isEmpty || isLocalList) {
                    if case .aftercare(let bucket, _) = query {
                        CYEmptyState(systemImage: "tray", LocalizedStringKey(MerchantOpsCopy.text(MerchantAftercareParity.emptyKey(bucket.rawValue))))
                            .listRowBackground(Color.clear)
                            .accessibilityIdentifier("merchant.business.empty")
                    } else {
                        // MC7-13-5 (reviews/index.wxml:30-31): 还没有真实到店评价.
                        CYEmptyState(systemImage: "tray", isRedemptionLedger ? "merchant.refundPreview.noRedemptions" : (isReviews ? "merchant.reviews.empty" : "merchant.business.empty"), messageIdentifier: "merchant.business.empty")
                            .listRowBackground(Color.clear)
                    }
                } else if model.listFilters.isActive(for: snapshot.document.query), snapshot.document.sections.allSatisfy({ visibleRows($0, in: snapshot.document).isEmpty }) {
                    if isAftercare {
                        // MC7-16-2 (aftercare/index.wxml:70-71): 没有找到 + 清除搜索.
                        CYEmptyState(systemImage: "magnifyingglass", "merchant.aftercare.notFound",
                                     messageIdentifier: "merchant.business.list.noMatches",
                                     actionTitle: "merchant.business.aftercare.clearSearch") { model.listFilters.aftercareKeyword = "" }
                        .listRowBackground(Color.clear)
                    } else {
                    // reviews/index.wxml:118-120 还没有符合条件的评价.
                    Text(LocalizedStringKey(isReviews ? "merchant.reviews.filterEmpty" : "merchant.business.list.noMatches"))
                        .cyText(.meta)
                        .foregroundStyle(CYColor.textSecondary)
                        .accessibilityIdentifier("merchant.business.list.noMatches")
                    }
                }
                if query == .operators {
                    if let roster = try? MerchantOperatorRoster(document: snapshot.document) {
                        MerchantOperatorRosterSections(roster: roster, access: snapshot.access,
                            detailsExpanded: Binding(get: { teamAccessDetailsExpanded }, set: { expanded in
                                guard scenePhase == .active, state.isCurrent, !state.isBusy, state.failureKey == nil,
                                      query == .operators, state.snapshot == snapshot,
                                      reader.scope == renderedTeamScope, reader.authorizationGeneration == renderedTeamAuthorization else { return }
                                teamAccessDetailsExpanded = expanded
                            })) { row in
                            rowView(row, access: snapshot.access)
                        }
                    } else { Text("merchant.operatorRoster.unavailable").foregroundStyle(.secondary) }
                } else if case .customer = query, let detail = snapshot.document.customerDetail {
                    MerchantCustomerDetailSections(detail: detail, access: snapshot.access) { row in
                        rowActions(row, access: snapshot.access)
                    } editActions: {
                        customerEditActions(snapshot)
                    }
                } else if let progress = snapshot.document.aftercareProgress {
                    // Source detail puts the decision actions (or the read-only line) right under the hero.
                    MerchantAftercareProgressView(progress: progress) {
                        if let refund = snapshot.document.rows.first(where: { $0.kind == .refund }), refundDecisionRow == nil {
                            Section { rowActions(refund, access: snapshot.access) }
                        }
                    }
                } else if case .batch = query {
                    // pp5 (ledger/batch-detail/index.wxml): hero → 批次对账单 → 打款进度, no raw field rows.
                    PP5LedgerBatchDetailSections(document: snapshot.document, access: snapshot.access, reader: reader,
                                                 currentSnapshot: {
                                                     guard state.isCurrent, !state.isBusy, state.failureKey == nil else { return nil }
                                                     return state.snapshot
                                                 })
                } else if query == .verificationRecords {
                    // Parity X5: 已核销 / 已撤销 chip tabs with counts and day groups (pages/merchant/verify-records).
                    MerchantVerificationAppendList(reader: reader, snapshot: snapshot)
                        // pp6: verify-records has ONE 今天 block (index.wxml:20-47). The append list already reads it through
                        // the scoped reader, so the environment-driven copy inside the sections is switched off here.
                        .environment(\.merchantDeskTodayArrivals, nil)
                } else {
                    ForEach(snapshot.document.sections) { section in
                        let rows = visibleRows(section, in: snapshot.document)
                        if !rows.isEmpty {
                            if case .customers = query {
                                // vf 12-11 (customer/index.wxss `.cu-list`): dense rows straight on the page ground with
                                // hairlines between them, no section title and no card behind the list.
                                Section {
                                    ForEach(rows) { row in
                                        rowView(row, access: snapshot.access)
                                            .listRowBackground(Color.clear)
                                    }
                                }
                            } else {
                            Section(LocalizedStringKey("merchant.business.section." + String(section.id))) {
                                ForEach(rows) { row in
                                    rowView(row, access: snapshot.access)
                                }
                            }
                            }
                        }
                    }
                }
                if let preview = model.ledgerRefundPreview {
                    MerchantLedgerRefundPreviewSections(preview: preview, row: { row in
                        rowView(row, access: snapshot.access)
                    }, more: { bucket in
                        NavigationLink {
                            MerchantBusinessPage(reader: reader, journal: journal, query: .aftercare(bucket, page: 1))
                        } label: { Text("merchant.refundPreview.openBucket") }
                        .accessibilityIdentifier("merchant.refundPreview.open." + bucket.rawValue)
                    })
                }
                pageActions(snapshot)
                if reviewSource == nil, case .reviews = query, let pages = model.reviewLoadedPages, pages.hasMore {
                    Button("merchant.business.reviews.loadMore") { Task { await model.loadMoreReviews() } }
                        .disabled(state.isBusy).accessibilityIdentifier("merchant.business.reviews.loadMore")
                }
                else if reviewSource == nil, case .reviews = query, let pages = model.reviewLoadedPages,
                        MerchantReviewListEndPort.showsEnd(hasMore: pages.hasMore, loadedCount: pages.rows.count) {
                    Text("merchant.business.reviews.listEnd").font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity).accessibilityIdentifier("merchant.business.reviews.listEnd")
                }
                if isAftercare {
                    // MC7-16-3 / MC7-16-4 (aftercare/index.wxml:72-73): reaching the end loads the next page with a
                    // 正在加载更多… row; with no more pages the list ends on 已经到底了.
                    if snapshot.document.hasMore {
                        HStack(spacing: CYSpacing.sm) {
                            ProgressView()
                            Text("merchant.list.loadingMore").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                        .accessibilityElement(children: .combine)
                        .onAppear { if !state.isBusy { Task { await model.loadMoreAftercare() } } }
                        .accessibilityIdentifier("merchant.business.aftercare.loadMore")
                    } else if !snapshot.document.rows.isEmpty {
                        Text("merchant.list.end").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                            .frame(maxWidth: .infinity)
                            .accessibilityIdentifier("merchant.business.aftercare.listEnd")
                    }
                } else if reviewSource == nil, query != .verificationRecords, (model.reviewLoadedPages?.page ?? 1) == 1, snapshot.document.hasMore || query.page > 1 {
                    // pp6: verify-records has no pager; its list appends on reaching the end (onReachBottom).
                    Section {
                        HStack {
                            Button("merchant.business.previous") { movePage(query.page - 1) }.disabled(query.page <= 1)
                                .accessibilityIdentifier("merchant.business.previous")
                            Spacer()
                            Text("\(query.page)").monospacedDigit().accessibilityLabel(Text("merchant.business.page"))
                            Spacer()
                            Button("merchant.business.next") { movePage(query.page + 1) }.disabled(!snapshot.document.hasMore)
                                .accessibilityIdentifier("merchant.business.next")
                        }
                    }
                }
            }
            }
            if reviewSource != nil, let snapshot = state.snapshot, !sourcePageMatches(snapshot) {
                Text("merchant.business.stale").accessibilityIdentifier("merchant.business.reviews.sourcePageStale")
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // pp6: verify-records refreshes by pull-down only (index.json enablePullDownRefresh), no bar button.
                if !state.isBusy, query != .verificationRecords {
                    Button { Task { await reload() } } label: { Label("merchant.business.refresh", systemImage: "arrow.clockwise") }
                        .accessibilityIdentifier("merchant.business.refresh")
                }
            }
        }
        .cyModalConfirm(
            isPresented: discardNoteDraftGeneration != nil,
            title: appLocalized("merchant.noteDraft.discardTitle", locale: locale),
            message: appLocalized("merchant.noteDraft.discardBody", locale: locale),
            cancelTitle: appLocalized("action.cancel", locale: locale),
            confirmTitle: appLocalized("merchant.noteDraft.discard", locale: locale),
            isDestructive: true,
            onCancel: { discardNoteDraftGeneration = nil },
            onConfirm: {
                if let generation = discardNoteDraftGeneration {
                    noteDrafts.discard(ifGeneration: generation)
                }
                discardNoteDraftGeneration = nil
            }
        )
    }
    var body: some View {
        let capturedCustomerRoute = customerQueryRoute
        let presentedReview = state.confirmation
        // Preserve the outgoing host until its original dismissal consumes the review handoff.
        let presentedEditorID = editor?.id ?? pendingMutationEditorID
        Group {
            if isRedemptionLedger {
                // pp5 (ledger/index.wxml view=redemptions): the MP ledger structure, read by its own ledger model.
                PP5LedgerRedemptionsPage(reader: reader, journal: journal)
            } else if let pageGate {
                MerchantBusinessPageGateView(gate: pageGate) { Task { await reload() } }
            } else {
                pageContent
            }
        }
        .scrollContentBackground(.hidden)
        .task(id: customerToolsLoadKey) {
            // pq-last: one engagement read per customer list (export ticket + saved segments) for the strip and sheet.
            guard case .customers = query else { return }
            customerListTools.configure(customerListEngagement, journal: journal)
            guard let tools = customerListTools.model else { return }
            await tools.load()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // verify-r1 3.6 / Figma 183:1731: the refund decision is a pinned pair, 不同意 · 同意退款 ¥X. Each opens the
            // existing response editor on that decision; the money still moves only through its review + confirm.
            if let refund = refundDecisionRow {
                MerchantRefundDecisionBar(amount: MerchantAftercareParity.ListRow(refund)?.amountDisplay,
                    reject: { openRefundEditor(refund, decision: .reject) },
                    agree: { openRefundEditor(refund, decision: .agree) })
                    .disabled(state.isBusy || state.isLocked || editor != nil)
            }
        }
        .cyDomainScreen(.merchant)
        .modifier(VFM2BusinessTitle(key: query.titleKey, large: usesMPLargeTitle))
        .modifier(MerchantCustomerContactStablePresentation(owner: model, flow: $customerContactFlow))
        .cySheet(isPresented: $customerEditorOpen, onDismiss: runDeferredCustomerEdit) {
            customerEditorSheet
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.merchant)
        }
        .modifier(MerchantTeamDangerConfirmModifier(pending: $pendingTeamDanger) { mutation in
            guard editor == nil, pendingMutation == nil, sourcePageCanPrepare(mutation) else { return }
            model.prepare(mutation)
        })
        .task(id: reader.scope) { await reload() }
        .refreshable { await reload() }
        .background {
            Color.clear.frame(width: 0, height: 0)
        .cySheet(item: MerchantAftercareDraftReturn.editorBinding($editor, presentedID: presentedEditorID), onDismiss: {
            recordBusinessLifecycle("editor.onDismiss", presentedID: presentedEditorID)
            guard editor == nil, let presentedEditorID else { return }
            if MerchantAftercareDraftReturn.ownsDismissal(presentedID: presentedEditorID,
                currentEditorID: editor?.id, pendingEditorID: pendingMutationEditorID), let mutation = pendingMutation {
                pendingMutation = nil; pendingMutationEditorID = nil; draftReturn.discard()
                if sourcePageCanPrepare(mutation) {
                    recordBusinessLifecycle("editor.prepareEntered", presentedID: presentedEditorID)
                    model.prepare(mutation)
                    recordBusinessLifecycle("editor.prepareReturned", presentedID: presentedEditorID)
                }
            } else {
                if draftReturn.resumedEditorID == presentedEditorID { draftReturn.discard() }
                if aftercareReturn.resumedEditorID == presentedEditorID { aftercareReturn.discard() }
            }
        }) { context in
            let roleReturnScope = reader.scope
            let roleReturnAuthorization = reader.authorizationGeneration
            let roleReturnSnapshot = state.snapshot
            MerchantBusinessEditor(context: context, snapshot: state.snapshot, noteDrafts: noteDrafts, reviewInitialContent: draftReturn.initialContent(for: context.id),
                aftercareInitialDraft: aftercareReturn.initialDraft(for: context.id) ?? refundPresetDraft(for: context.id), aftercareEvidenceOwner: {
                MerchantAftercareEvidenceOwner(editorID: context.id, document: model,
                    editorIsCurrent: { editor?.id == context.id && pendingMutation == nil })
            }, onUnchangedRole: { ticket in
                guard scenePhase == .active, editor?.id == context.id, ticket.editorID == context.id,
                      pendingMutation == nil, state.isCurrent, !state.isBusy, !state.isLocked, state.failureKey == nil,
                      reader.scope == roleReturnScope, reader.authorizationGeneration == roleReturnAuthorization,
                      state.snapshot == roleReturnSnapshot, let snapshot = state.snapshot,
                      snapshot.access.canManageOperators,
                      ticket.matches(editorID: context.id, document: snapshot.document) else { return false }
                editor = nil
                return true
            }, onReview: { mutation in
                recordBusinessLifecycle("editor.onReview", presentedID: context.id)
                guard scenePhase == .active, editor?.id == context.id else { return }
                if case .note = context.kind {
                    guard noteDrafts.retireForReview(editorID: context.id) else {
                        recordBusinessLifecycle("editor.noteLeaseRejected", presentedID: context.id)
                        editor = nil; return
                    }
                    recordBusinessLifecycle("editor.noteLeaseRetired", presentedID: context.id)
                }
                draftReturn.discard(); aftercareReturn.discard()
                guard sourcePageCanPrepare(mutation) else { pendingMutation = nil; editor = nil; return }
                pendingMutation = mutation; pendingMutationEditorID = context.id; editor = nil
                recordBusinessLifecycle("editor.pendingStored", presentedID: context.id)
            })
            .cyDomainSheet(detents: [.half, .full])
            .themeDomain(.merchant)
        }
        .onAppear { recordBusinessLifecycle("editorHost.appeared", presentedID: presentedEditorID) }
        .onDisappear { recordBusinessLifecycle("editorHost.disappeared", presentedID: presentedEditorID) }
        .id(presentedEditorID)
        }
        .cySheet(item: Binding(get: { state.confirmation?.id == presentedReview?.id ? state.confirmation : nil }, set: { value in
            if value == nil, let presentedReview { cancelBusinessReview(presentedReview) }
        })) { review in
            let capture = draftReturn.capture(review)
            let aftercareCapture = aftercareReturn.capture(review)
            let editAftercare: (() -> Void)? = aftercareCapture.map { captured in
                { _ = aftercareReturn.requestReturn(captured) }
            }
            MerchantBusinessReviewSheet(review: review, canExecute: reader.canExecute(review.mutation, merchantID: review.baseline.access.merchantID), isSynthetic: reader.isOfflineExample, busy: state.isBusy,
                issue: state.failureKey, cancel: { cancelBusinessReview(review) },
                confirm: {
                    if case .review(_, _, let action, _) = review.mutation, action != .delete {
                        if draftReturn.beginConfirmation(id: review.id) { Task { await model.confirm(review) } }
                    } else if case .aftercare = review.mutation {
                        if aftercareReturn.beginConfirmation(id: review.id) { Task { await model.confirm(review) } }
                    } else { Task { await model.confirm(review) } }
                },
                editDraft: editAftercare ?? capture.map { captured in { _ = draftReturn.requestReturn(captured) } })
                .cyDomainSheet(detents: [.half, .full])
                .themeDomain(.merchant)
                .onAppear { recordBusinessLifecycle("review.appeared") }
                .onDisappear {
                    recordBusinessLifecycle("review.disappeared")
                    if let ticket = aftercareReturn.didDismiss(reviewID: review.id) {
                        Task { @MainActor in
                            guard let restored = aftercareReturn.resume(ticket,
                                editorIsVacant: scenePhase == .active && editor == nil && pendingMutation == nil) else { return }
                            editor = restored
                        }
                    }
                    if let ticket = draftReturn.didDismiss(reviewID: review.id) {
                        Task {
                            guard let restored = draftReturn.resume(ticket, editorIsVacant: scenePhase == .active && editor == nil && pendingMutation == nil) else { return }
                            editor = restored
                        }
                    }
                }
        }
        .cySheet(item: $reviewSourceDestination) { destination in
            NavigationStack {
                MerchantBusinessPage(reader: reader, journal: journal, query: destination.query, reviewSource: destination)
                    .toolbar { ToolbarItem(placement: .cancellationAction) {
                        Button("action.close") { reviewSourceDestination = nil }
                    } }
            }
            .cyDomainSheet(detents: [.half, .full])
            .themeDomain(.merchant)
        }
        .background {
            if let capturedCustomerRoute, let customerQueryDestination {
                MerchantCustomerQueryNavigationOwner(route: $customerQueryRoute,
                    captured: capturedCustomerRoute, destination: customerQueryDestination).id(capturedCustomerRoute.id)
            }
        }
        .onAppear { if aftercareDetailReturnPending { aftercareDetailReturnPending = false; Task { await reload() } } }
        .onAppear { model.teamPageAppeared(active: scenePhase == .active); model.ledgerPreviewAppeared(active: scenePhase == .active); aftercareReturn.appear(active: scenePhase == .active); customerFilterDisclosure.viewAppeared(sceneIsActive: scenePhase == .active); if scenePhase == .active { draftReturn.activate(); noteDrafts.activate() } }
        .onChange(of: model.revision) { _, _ in
            if let retired = aftercareReturn.synchronize(), editor?.id == retired { editor = nil }
            if let retired = noteDrafts.synchronize(), editor?.id == retired { editor = nil }
            if let retired = draftReturn.synchronize(), editor?.id == retired { editor = nil }
        }
        .onChange(of: scenePhase) { _, phase in
            recordBusinessLifecycle("page.sceneChanged", scene: phase)
            model.teamPageSceneChanged(active: phase == .active)
            model.ledgerPreviewSceneChanged(active: phase == .active)
            if let retired = aftercareReturn.sceneChanged(active: phase == .active), editor?.id == retired { editor = nil }
            customerFilterDisclosure.sceneChanged(isActive: phase == .active)
            if phase != .active, let retired = noteDrafts.retire(), editor?.id == retired { editor = nil }
            if phase == .active { draftReturn.activate(); noteDrafts.activate() }
            else if let retired = draftReturn.retire(), editor?.id == retired { editor = nil }
        }
        .onChange(of: reader.scope) { _, _ in recordBusinessLifecycle("page.scopeChanged"); customerEditorOpen = false; customerEditorDeferred = nil; aftercareReturn.retire(); customerFilterDisclosure.ownerChanged(); teamAccessDetailsExpanded = false; noteDrafts.discard(); draftReturn.retire(); if scenePhase == .active { draftReturn.activate() }; editor = nil; pendingMutation = nil; pendingMutationEditorID = nil; reviewSourceDestination = nil; selection = []; model.invalidate() }
        .onChange(of: reader.authorizationGeneration) { _, _ in recordBusinessLifecycle("page.authorizationChanged"); customerEditorOpen = false; customerEditorDeferred = nil; aftercareReturn.retire(); customerFilterDisclosure.ownerChanged(); teamAccessDetailsExpanded = false; noteDrafts.discard(); draftReturn.retire(); if scenePhase == .active { draftReturn.activate() }; editor = nil; pendingMutation = nil; pendingMutationEditorID = nil; reviewSourceDestination = nil; selection = []; model.invalidate() }
        .onDisappear { recordBusinessLifecycle("page.disappeared"); model.teamPageDisappeared(); model.ledgerPreviewDisappeared(); aftercareReturn.disappear(); customerFilterDisclosure.viewDisappeared(); teamAccessDetailsExpanded = false; noteDrafts.retire(); draftReturn.retire(); editor = nil; pendingMutation = nil; pendingMutationEditorID = nil; model.invalidate() }
    }
    private func recordBusinessLifecycle(_ event: String, presentedID: UUID? = nil, scene: ScenePhase? = nil) {
        guard MerchantBusinessLifecycleDiagnostics.enabled else { return }
        MerchantBusinessLifecycleDiagnostics.record(event, scene: scene ?? scenePhase,
            editor: editor != nil, pending: pendingMutation != nil, confirmation: state.confirmation != nil,
            sameIdentity: presentedID != nil && (editor?.id == presentedID || pendingMutationEditorID == presentedID))
    }
    private var customerFilterExpansion: Binding<Bool> {
        let scope = reader.scope, authorization = reader.authorizationGeneration
        return customerFilterDisclosure.binding {
            guard case .customers = query else { return false }
            return reader.scope == scope && reader.authorizationGeneration == authorization
        }
    }
    @ViewBuilder private var filters: some View {
        if case .customers = query {
            // vf 12-11 (customer/index.wxml:7-27, wxss `.cu-hero` / `.cu-segs` / `.cu-search`): no card and no section
            // title — the hero subtitle, then the 筛选 · 管理 pills, then the white search pill, all on the page ground.
            Section {
            // pp4 12-10 (customer/index.wxml:7-10): the hero subtitle leads, above 筛选 · 管理 and the search.
            if let snapshot = state.snapshot, state.isCurrent, state.failureKey == nil, case .customers = snapshot.document.query {
                MerchantCustomerListHero(summary: MerchantCustomerListParity.summary(snapshot.document.summary))
                    .listRowBackground(Color.clear)
                    .listRowInsets(VFM2Biz.flush)
                    .listRowSeparator(.hidden)
            }
                let expansion = customerFilterExpansion
                // MC7-14-1 (customer/index.wxml:16-18,132-181): 筛选 (筛选 · n when active) opens a sheet —
                // 取消 · 筛选客户 · 重置, the filter groups, then 查看客户 applies and closes. 客户类型 counts as one condition.
                let activeFilterCount = (segment != "all" ? 1 : 0) + (sourceType != 0 ? 1 : 0) + (tagID != 0 ? 1 : 0)
                    + (sourceStart.isEmpty && sourceEnd.isEmpty ? 0 : 1)
                // Source 管理 (customer/index.wxml:19-21,96-118): one anchored menu — 批量标签 / 取消批量 and the
                // segment / export / outreach workspace for the applied filter. Rows appear only with their permission.
                let canSegment = state.snapshot?.access.allows("merchant:crm:segment") == true
                let manageExpected: MerchantBusinessSnapshot? = {
                    guard customerQueryDestination != nil, let expected = state.snapshot, expected.document.query == query else { return nil }
                    return expected
                }()
                let appliedExactly: Bool = {
                    guard case .customers(let applied) = query else { return false }
                    return MerchantCustomerAppliedQuery.sameFilter(applied, customerFilterDraft)
                }()
                HStack(spacing: VFM2Biz.rpx(16)) {
                Button { expansion.wrappedValue = true } label: {
                    VFM2CustomerPill(filtered: activeFilterCount > 0) {
                        if activeFilterCount > 0 { Text("merchant.customerFilters.buttonCount \(activeFilterCount)") }
                        else { Text("merchant.customerFilters.button") }
                    }
                }
                .buttonStyle(.cyPressable)
                .accessibilityLabel(Text("merchant.customerFilters.sheetTitle"))
                .accessibilityIdentifier("merchant.business.customers.filterDisclosure")
                .cySheet(isPresented: expansion) {
                    NavigationStack {
                        Form {
                            // pq-last (MP wxml:138-145): 我的分群 first; a tap applies that saved filter and closes the sheet.
                            if let tools = customerListTools.model {
                                MerchantCustomerListToolsView(slot: .segments, request: .init(applySegment: { saved in
                                    segment = saved.segment; sourceType = saved.sourceType ?? 0; tagID = saved.tagID ?? 0
                                    sourceStart = saved.sourceStart ?? ""; sourceEnd = saved.sourceEnd ?? ""
                                    applyCustomerFilter()
                                    expansion.wrappedValue = false
                                }), model: tools)
                            }
                            // Source filter sheet order: 客户类型, 客户来源, 来源时间, 客户标签.
                            // vf 12-11 (wxss `.cu-filter-chip`): each group is a row of single-select pills with the
                            // leading check circle, straight on the sheet; the date range stays the picked range.
                            Section("merchant.customerFilters.segment") {
                                VFM2FilterChips(options: ["all", "repeat", "new", "noted"].map { key -> (String, Text) in (key, Text(LocalizedStringKey("merchant.business.segment." + key))) },
                                                selection: $segment)
                                    .listRowBackground(Color.clear)
                                    .listRowInsets(VFM2Biz.flush)
                                    .accessibilityIdentifier("merchant.business.segment")
                            }
                            Section("vfm2.customers.source") {
                                VFM2FilterChips(options: [(0, Text("merchant.business.segment.all")), (1, Text("merchant.business.state.TOPIC")),
                                                          (2, Text("merchant.business.state.ACTIVITY"))],
                                                selection: $sourceType)
                                    .listRowBackground(Color.clear)
                                    .listRowInsets(VFM2Biz.flush)
                            }
                            Section("vfm2.customers.sourceTime") {
                            // MC7-14-9: the date range is picked only (no free-text 开始/结束 fields).
                            MerchantCRMDateRangePicker(context: state.isCurrent && !state.isBusy
                                ? .init(scope: reader.scope, authorization: reader.authorizationGeneration, merchantID: state.snapshot?.access.merchantID) : nil,
                                start: sourceStart, end: sourceEnd) { value in
                                sourceStart = value.start; sourceEnd = value.end
                            }
                            }
                            if !availableTags.isEmpty {
                                Section("pqm.customerDetail.tagsLabel") {
                                    VFM2FilterChips(options: [(0, Text("vfm2.customers.allTags"))] + availableTags.map { id -> (Int, Text) in (id, Text(verbatim: tagName(id))) },
                                                    selection: $tagID)
                                        .listRowBackground(Color.clear)
                                        .listRowInsets(VFM2Biz.flush)
                                }
                            }
                            // pq-last (MP wxml:174-177 footer): 存为分群 beside 查看结果, enabled once a condition is set; it opens
                            // the reviewed segment composer for this draft filter.
                            if let tools = customerListTools.model {
                                MerchantCustomerListToolsView(slot: .saveSegment, request: .init(filter: MerchantCRMFilter(customerQuery: customerFilterDraft),
                                                                                                hasFilter: activeFilterCount > 0), model: tools)
                            }
                            Section {
                                // The picker never applies by itself; this footer button applies and closes (MP 查看结果).
                                Button("vfm2.customers.viewResults") {
                                    applyCustomerFilter()
                                    expansion.wrappedValue = false
                                }
                                .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                                .buttonStyle(.cy(.primary, .l))
                                .listRowBackground(Color.clear)
                                .accessibilityIdentifier("merchant.business.customers.applyFilters")
                            }
                        }
                        .navigationTitle(Text("merchant.customerFilters.sheetTitle"))
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("merchant.customerFilters.cancel") { expansion.wrappedValue = false }
                                    .accessibilityIdentifier("merchant.business.customers.closeFilters")
                            }
                            ToolbarItem(placement: .confirmationAction) {
                                Button("merchant.customerFilters.reset") { segment = "all"; sourceType = 0; tagID = 0; sourceStart = ""; sourceEnd = "" }
                                    .disabled(activeFilterCount == 0)
                                    .accessibilityIdentifier("merchant.business.customers.resetFilters")
                            }
                        }
                    }
                    .presentationDetents([.fraction(0.62), .large])
                    .presentationDragIndicator(.visible)
                }
                if canSegment || manageExpected != nil {
                    Menu {
                        if canSegment {
                            Button(customerSelecting ? LocalizedStringKey("merchant.customers.batchCancel") : LocalizedStringKey("merchant.customers.batchSelect")) {
                                customerSelecting.toggle(); selection = []
                            }
                            .accessibilityIdentifier("merchant.business.customers.batchMode")
                        }
                        if let expected = manageExpected {
                            let expectedRevision = model.revision
                            let workspaceBlocked = !appliedExactly || !state.isCurrent || state.isBusy || state.isLocked || state.failureKey != nil
                            let openWorkspace: () -> Void = {
                                guard scenePhase == .active else { return }
                                customerQueryRoute = model.customerEngagementSelection(query: query, draft: customerFilterDraft,
                                    expected: expected, revision: expectedRevision)
                            }
                            // pq-merchant 12-10 (customer/index.wxml:104-115): 导出 and 触达记录 rows of the MP 管理 menu, in
                            // source order, each behind its own grant. Both open the existing engagement workspace for the
                            // applied filter, where the reviewed export / campaign-history flows already live.
                            if expected.access.allows("merchant:crm:export") {
                                Button(action: openWorkspace) { Label("pqm.customers.export", systemImage: "square.and.arrow.down") }
                                    .disabled(workspaceBlocked)
                                    .accessibilityIdentifier("merchant.business.customers.export")
                            }
                            if expected.access.allows("merchant:marketing:read") {
                                Button(action: openWorkspace) { Label("merchant.campaigns.title", systemImage: "clock") }
                                    .disabled(workspaceBlocked)
                                    .accessibilityIdentifier("merchant.business.customers.campaigns")
                            }
                            Button("merchant.business.customers.manageFilter", action: openWorkspace)
                                .disabled(workspaceBlocked)
                                .accessibilityIdentifier("merchant.business.customers.manageAppliedFilter")
                        }
                    } label: {
                        VFM2CustomerPill(filtered: false) { Text("merchant.customers.manage") }
                    }
                    .accessibilityIdentifier("merchant.business.customers.manage")
                }
                Spacer(minLength: 0)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(VFM2Biz.flush)
                .listRowSeparator(.hidden)
                // vf 12-11 (cy-search, merchant-light): an 88 rpx white pill, 24 rpx side padding, placeholder 搜索.
                CYFormSearchRow(prompt: Text("vfm2.customers.search"), text: $keyword,
                                identifier: "merchant.business.keyword", onSubmit: applyCustomerFilter)
                    .padding(.horizontal, VFM2Biz.rpx(24))
                    .frame(minHeight: VFM2Biz.rpx(88))
                    .background(CYColor.bgSurface, in: Capsule())
                    .listRowBackground(Color.clear)
                    .listRowInsets(VFM2Biz.flush)
                    .listRowSeparator(.hidden)
                if manageExpected != nil, !appliedExactly {
                    Text("merchant.business.customers.applyFirst")
                        .font(.footnote).foregroundStyle(CYColor.dangerText)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                if let expected = state.snapshot, expected.document.query == query, state.isCurrent,
                   case .customers(let applied) = query,
                   customerFilterDraft.hasWorkspaceFilters || applied.hasWorkspaceFilters {
                    let renderedDraft = customerFilterDraft
                    let renderedScope = reader.scope
                    let renderedAuthorization = reader.authorizationGeneration
                    Button("merchant.customerFilters.clear") {
                        guard scenePhase == .active, state.isCurrent, !state.isBusy, !state.isLocked,
                              state.failureKey == nil, state.snapshot == expected, query == expected.document.query,
                              reader.scope == renderedScope, reader.authorizationGeneration == renderedAuthorization,
                              customerFilterDraft == renderedDraft else { return }
                        let cleared = renderedDraft.clearingWorkspaceFilters()
                        segment = cleared.segment; sourceType = 0; tagID = 0; sourceStart = ""; sourceEnd = ""
                        applyCustomerFilter()
                    }.disabled(state.isBusy || state.isLocked || state.failureKey != nil || scenePhase != .active)
                        .accessibilityIdentifier("merchant.business.customers.clearFilters")
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }
            // Source batch bar (customer/index.wxml:30-37): 已选 n / 100 · 取消批量 · 添加, only while picking.
            if customerSelecting, let snapshot = state.snapshot, snapshot.access.allows("merchant:crm:segment") {
                Section {
                    Button(MerchantOpsCopy.text("merchantOps.customer.batchTag.count %lld", selection.count)) { editor = .init(kind: .tag(selection.sorted().compactMap { try? .init($0) })) }
                        .disabled(selection.isEmpty)
                        .accessibilityIdentifier("merchant.business.batchTag")
                    Button("merchant.customers.batchCancel") { customerSelecting = false; selection = [] }
                        .accessibilityIdentifier("merchant.business.customers.batchCancel")
                }
            }
            // pq-last (MP wxml:39-52): the export status strip under the batch bar; 下载并打开 opens the workspace for the
            // applied filter, where the reviewed download lives.
            if let tools = customerListTools.model {
                MerchantCustomerListToolsView(slot: .exportStrip, request: .init(openWorkspace: customerWorkspaceOpener), model: tools)
            }
        }
        if case .aftercare(let bucket, _) = query {
            // pp4 12-10 (aftercare/index.wxml:9-13): 待回应 · 处理中 · 已完成 stay mounted above the state chain.
            Section {
                CYSegmented(MerchantAftercareBucket.allCases.map { CYSegment($0, LocalizedStringKey("merchant.business.bucket." + String($0.rawValue))) },
                            selection: Binding(get: { bucket }, set: { option in
                                guard bucket != option else { return }
                                query = .aftercare(option, page: 1); Task { await reload() }
                            }))
                .listRowInsets(EdgeInsets(top: 0, leading: CYDS.Space.x4, bottom: 0, trailing: CYDS.Space.x4))
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("merchant.business.bucket")
            }
            // Source: the search lives inside the ready list only (no search over an empty or failed bucket).
            if state.snapshot?.document.rows.isEmpty == false {
            Section {
                CYFormSearchRow(prompt: Text("merchant.business.aftercare.search"), text: $model.listFilters.aftercareKeyword,
                                identifier: "merchant.business.aftercare.keyword")
                    .accessibilityHint(Text("merchant.business.aftercare.searchScope"))
                if !model.listFilters.aftercareKeyword.isEmpty {
                    // MC7-16-2: while more pages exist, say the search covers only the loaded cases, with 加载更多.
                    if let loaded = state.snapshot, loaded.document.hasMore {
                        Text("merchant.aftercare.searchLoaded \(loaded.document.rows.count)")
                            .cyText(.meta).foregroundStyle(CYColor.textSecondary)
                            .accessibilityIdentifier("merchant.business.aftercare.searchLoaded")
                        Button("merchant.business.aftercare.loadMore") { Task { await model.loadMoreAftercare() } }
                            .disabled(state.isBusy)
                    }
                    Button("merchant.business.aftercare.clearSearch") { model.listFilters.aftercareKeyword = "" }
                        .accessibilityIdentifier("merchant.business.aftercare.clearSearch")
                }
            }
            }
        }
        if reviewSource == nil, case .reviews = query {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CYDS.Space.x2) {
                        ForEach(MerchantReviewFilter.allCases, id: \.self) { filter in
                            let selected = model.listFilters.review == filter
                            Button {
                                model.listFilters.review = filter
                            } label: {
                                Text(verbatim: reviewFilterLabel(filter))
                                    .cyText(.meta, weight: selected ? .semibold : .regular)
                                    .foregroundStyle(selected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, CYDS.Space.x3)
                                    .padding(.vertical, CYDS.Space.x2)
                                    .background(selected ? CYDS.Tone.accent : CYDS.Tone.card, in: Capsule())
                                    .overlay(Capsule().strokeBorder(selected ? Color.clear : CYDS.Tone.hairline, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, CYDS.Space.x4)
                    .padding(.vertical, 2)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("merchant.business.reviews.filter")
                    .onChange(of: model.listFilters.review) { _, selected in
                        // 全部 stays the loaded `.reviews` page. Other tabs reload through MerchantReviewManageRead.
                        guard selected != .all, case .reviews(let page) = query else { return }
                        Task { await model.load(.reviews(page: page)) }
                    }
                if model.listFilters.review != .all {
                    Button("merchant.business.reviews.clearFilter") { model.listFilters.review = .all }
                        .accessibilityIdentifier("merchant.business.reviews.clearFilter")
                }
            }
        }
        if case .redemptions(let filter, _) = query {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYDS.Space.x2) {
                    ForEach(MerchantRedemptionFilter.allCases, id: \.rawValue) { option in
                        let selected = filter == option.rawValue
                        Button {
                            guard option.rawValue != filter else { return }
                            query = .redemptions(filter: option.rawValue, page: 1); Task { await reload() }
                        } label: {
                            Text(LocalizedStringKey(option.titleKey))
                                .cyText(.meta, weight: selected ? .semibold : .regular)
                                .foregroundStyle(selected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, CYDS.Space.x3)
                                .padding(.vertical, CYDS.Space.x2)
                                .background(selected ? CYDS.Tone.accent : CYDS.Tone.card, in: Capsule())
                                .overlay(Capsule().strokeBorder(selected ? Color.clear : CYDS.Tone.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 2)
            }
            .accessibilityIdentifier("merchant.business.redemptions.filter")
        }
    }
    private func reviewFilterLabel(_ filter: MerchantReviewFilter) -> String {
        // pq-merchant 12-10: 平台复审中 reuses the catalog's existing 平台复审中 chip key.
        let titleKey = filter == .platform ? "merchant.review.underPlatformReview" : "merchant.business.reviews.filter." + filter.rawValue
        let title = appLocalized(String.LocalizationValue(titleKey), locale: locale)
        let key = filter == .photos ? "photo" : filter.rawValue
        guard let count = state.snapshot?.document.reviewFilterCounts?[key] else {
            // reviews/index.wxml:89 待回复 falls back to the header's pendingReplyCount when the server sent no filter counts.
            if filter == .pending, let document = state.snapshot?.document,
               let pending = MerchantReviewSummaryPresentation(document: document)?.pendingReplyCount {
                return "\(title) \(pending)"
            }
            return title
        }
        return "\(title) \(count)"
    }
    @ViewBuilder private func summary(_ document: MerchantBusinessDocument) -> some View {
        if case .customers = document.query {
            // pp4 12-10: the customer hero line renders above the filters (see `filters`); MP shows no summary card here.
            EmptyView()
        } else if !document.summary.isEmpty || document.query == .overview || MerchantReviewSummaryPresentation(document: document) != nil {
            Section("merchant.business.summary") {
                if case .redemptions = document.query,
                   let strip = MerchantLedgerParity.summary(document.summary, canReadFinance: state.snapshot?.access.allows("merchant:finance:read") == true) {
                    MerchantLedgerSummaryStrip(summary: strip)
                }
                if document.query == .overview {
                    MerchantLedgerAssetsEntry(reader: reader, currentSnapshot: {
                        guard state.isCurrent, !state.isBusy, state.failureKey == nil,
                              state.snapshot?.document == document else { return nil }
                        return state.snapshot
                    })
                }
                if case .reviews = document.query {
                    if let presentation = MerchantReviewSummaryPresentation(document: document) {
                        MerchantReviewSummaryHeader(presentation: presentation)
                    }
                }
                // MC7-13-6: the review header already shows its four numbers; the generic rows skip them for .reviews.
                ForEach(summaryKeys(for: document.query), id: \.self) { key in
                    if document.query == .overview, key == "personalArrivedThisMonthNet" {
                        MerchantLedgerNetSummary(presentation: .init(value: document.summary[key]))
                            .accessibilityIdentifier("merchant.business.summary." + key)
                    } else if let value = document.summary[key] {
                        MerchantBusinessField(key: key, value: value, money: MerchantBusinessDocument.overviewMoneyKeys.contains(key) || ["pendingAmount", "arrivedAmount"].contains(key))
                            .accessibilityIdentifier("merchant.business.summary." + key)
                    }
                }
            }
        }
    }
    private func summaryKeys(for query: MerchantBusinessQuery) -> [String] {
        let reviewKeys = ["pendingReplyCount", "monthNewCount", "replyRatePct", "averageRating"]
        let keys = MerchantBusinessDocument.overviewMoneyKeys + ["adjustmentPendingCount", "count", "pendingAmount", "arrivedAmount"]
            + reviewKeys + ["all", "repeat", "new", "noted", "monthlyNew"]
        if case .reviews = query { return keys.filter { !reviewKeys.contains($0) } }
        return keys
    }
    private func cancelBusinessReview(_ review: MerchantBusinessConfirmation) {
        guard state.confirmation?.id == review.id else { return }
        if case .aftercare = review.mutation { aftercareReturn.cancelReview(id: review.id) }
        else { draftReturn.cancelReview(id: review.id) }
    }
    @ViewBuilder private func rowView(_ row: MerchantBusinessRecord, access: MerchantBusinessAccess) -> some View {
        let isDirectory: Bool = { switch query { case .customers, .aftercare, .batches, .redemptions: return true; default: return false } }()
        if row.isManualCase, let line = MerchantAftercareParity.ListRow(row) {
            // Parity aftercare P0: 人工退款工单 rows open a read-only platform-progress detail.
            NavigationLink { MerchantManualCaseDetailView(row: line, loadDetail: { try await reader.manualCaseDetail(id: Int(line.title.drop(while: { !$0.isNumber })) ?? 0) }) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    if let group = aftercareDayGroup(opening: row) { MerchantAftercareDayHeader(group: group) }
                    MerchantAftercareRowLabel(row: line)
                }
            }.accessibilityIdentifier("merchant.business.row.manualCase.\(row.id)")
        } else if row.kind == .redemption, case .redemption = query {
            // pp5 (ledger/order-detail/index.wxml): one hero card with the record facts, then 结算进度.
            PP5LedgerRedemptionDetail(row: row, access: access, reader: reader, currentSnapshot: {
                guard state.isCurrent, !state.isBusy, state.failureKey == nil else { return nil }
                return state.snapshot
            })
        } else if query == .operators, access.canManageOperators, PP5TeamRosterRow.handles(row) {
            // pp5 (team/index.wxml:62-90): member row = avatar · name · role › (调整岗位 / 移除); invite row = 岗位邀请 · 失效时间 › 撤销.
            PP5TeamRosterRow(row: row,
                             changeRole: { editor = .init(kind: .role(row)) },
                             remove: { pendingTeamDanger = .init(kind: .removeOperator, row: row) },
                             revoke: { pendingTeamDanger = .init(kind: .revokeInvite, row: row) })
        } else if isDirectory, let destination = row.destination {
            VStack(alignment: .leading, spacing: 8) {
            HStack {
                if row.kind == .customer, customerSelecting, access.allows("merchant:crm:segment"), let id = Int(row.id) {
                    Button { if selection.contains(id) { selection.remove(id) } else if selection.count < 100 { selection.insert(id) } } label: {
                        Image(systemName: selection.contains(id) ? "checkmark.circle.fill" : "circle").frame(minWidth: 44, minHeight: 44)
                    }.buttonStyle(.plain)
                    // G6-a11y: names the customer, so each row's select control is distinguishable ("Select customer, Mia").
                    .accessibilityLabel(Text(verbatim: appJoinedPair(appLocalized("merchant.business.selectCustomer", locale: locale), row.title, locale: locale)))
                        .accessibilityValue(selection.contains(id) ? Text("merchant.business.selected") : Text("merchant.business.unselected"))
                }
                NavigationLink {
                    MerchantBusinessPage(reader: reader, journal: journal, query: destination)
                        // Parity aftercare P1 (MP _refreshAfterDetail): a decision on the detail must not leave a stale 待回应 row.
                        .onDisappear { if case .aftercare = query { aftercareDetailReturnPending = true } }
                } label: {
                    if row.kind == .refund, let line = MerchantAftercareParity.ListRow(row) {
                        VStack(alignment: .leading, spacing: 4) {
                            if let group = aftercareDayGroup(opening: row) { MerchantAftercareDayHeader(group: group) }
                            MerchantAftercareRowLabel(row: line)
                        }
                    } else if row.kind == .customer, case .customers = query {
                        MerchantCustomerRowLabel(row: MerchantCustomerListParity.row(row.fields, now: Date()), identifier: "merchantOps.customer.row.\(row.id)",
                                                 avatarURL: row.fields.mbText("avatar").flatMap(URL.init(string:)))
                    } else if row.kind == .redemption || row.kind == .batch {
                        MerchantLedgerRowLabel(line: row.kind == .batch ? MerchantLedgerParity.batch(row.fields)
                                                   : MerchantLedgerParity.redemption(row.fields, canReadFinance: access.allows("merchant:finance:read")),
                                               identifier: "merchantOps.ledger.row.\(row.id)")
                    } else {
                    VStack(alignment: .leading, spacing: CYSpacing.xs) {
                        Text(row.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                        MerchantBusinessRecordFields(row: row, access: access, compact: true)
                    }
                    }
                }.accessibilityIdentifier("merchant.business.row.\(row.kind.rawValue).\(row.id)")
            }
            MerchantCustomerContactEntry(owner: model, record: row, flow: $customerContactFlow)
            }
        } else {
            VStack(alignment: .leading, spacing: CYSpacing.s2_5) {
                if row.kind == .entry, case .entries = query {
                    MerchantLedgerRowLabel(line: MerchantLedgerParity.entry(row.fields), identifier: "merchantOps.ledger.entry.\(row.id)")
                } else if row.kind == .redemption, case .redemption = query {
                    MerchantLedgerRedemptionHero(hero: MerchantLedgerParity.redemptionHero(row.fields))
                } else if row.kind == .batch, case .batch = query {
                    MerchantLedgerBatchHero(hero: MerchantLedgerParity.batchHero(row.fields))
                } else if row.kind == .review {
                    // MC7-13-7 (reviews/index.wxml:145-169): avatar + nickname, time and 平台复审中 above the card.
                    MerchantReviewAuthorLine(fields: row.fields, fallbackTitle: row.title)
                } else if row.kind == .operatorMember {
                    // MC8-29-9 (team/index.wxml:65): `item.avatar || /images/d_profile.png` leads the member row.
                    HStack(spacing: CYSpacing.sm) {
                        MerchantCoopMPThumb(urlString: row.fields.mbText("avatar"), fallback: .avatar)
                        Text(row.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                    }
                } else {
                Text(row.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                }
                if let card = MerchantReviewCardPresentation(row: row) { MerchantReviewCard(presentation: card) }
                MerchantBusinessRecordFields(row: row, access: access, compact: false,
                    settlementEntries: { if case .batch = query { return true }; return false }(),
                    reviewPhotoOwner: model, settlementReader: reader, settlementSnapshot: {
                        guard state.isCurrent, !state.isBusy, state.failureKey == nil else { return nil }
                        return state.snapshot
                    },
                    redemptionHeroShown: { if row.kind == .redemption, case .redemption = query { return true }; return false }())
                rowActions(row, access: access)
            }.accessibilityElement(children: .contain)
                .accessibilityIdentifier("merchant.business.row.\(row.kind.rawValue).\(row.id)")
        }
    }
    /// Opens the existing response editor already set to the decision the operator tapped in the pinned bar. The preset
    /// is an initial draft (decision only, no text, no evidence), the same shape a resumed draft uses.
    private func openRefundEditor(_ refund: MerchantBusinessRecord, decision: MerchantAftercareDecision) {
        let context = MerchantBusinessEditorContext(kind: .aftercare(refund))
        refundPreset = (context.id, decision)
        editor = context
    }
    private func refundPresetDraft(for id: UUID) -> MerchantAftercareEvidenceDraft? {
        guard let refundPreset, refundPreset.editorID == id else { return nil }
        return .init(decision: refundPreset.decision, content: "", evidence: "")
    }
    /// The refund on a refund detail page that this operator may answer now, with both 同意 and 不同意 allowed.
    private var refundDecisionRow: MerchantBusinessRecord? {
        guard case .refund = query, state.isCurrent, let snapshot = state.snapshot, snapshot.document.aftercareProgress != nil,
              snapshot.access.allows("merchant:aftercare:respond"),
              let refund = snapshot.document.rows.first(where: { $0.kind == .refund }),
              refund.fields["canRespond"]?.bool == true,
              let allowed = try? refund.fields.mbStrings("allowedDecisions"),
              allowed.contains(MerchantAftercareDecision.agree.rawValue),
              allowed.contains(MerchantAftercareDecision.reject.rawValue) else { return nil }
        return refund
    }
    @ViewBuilder private func rowActions(_ row: MerchantBusinessRecord, access: MerchantBusinessAccess) -> some View {
        if row.kind == .review {
            if let snapshot = state.snapshot, sourcePageMatches(snapshot), snapshot.document.rows.contains(row) {
                ForEach(MerchantReviewReplyAction.allCases, id: \.self) { action in
                    let key = action == .reply ? "canReply" : action == .report ? "canReport" : "canEditReply"
                    if row.fields[key]?.bool == true {
                        Button { editor = .init(kind: .review(row, action)) } label: {
                            // MC8-13-7 (reviews/index.wxml:193,223): 回复 carries the MP send glyph.
                            HStack(spacing: CYSpacing.xs) {
                                if action == .reply { MerchantMPIcon(image: MPAsset.FeatureIcon.iconSend, size: 18) }
                                Text(LocalizedStringKey("merchant.business.review." + String(action.rawValue)))
                            }
                        }
                    }
                }
            } else if reviewSource == nil, let destination = model.reviewSourcePage(for: row) {
                Button("merchant.business.reviews.reloadSourcePage") { reviewSourceDestination = destination }
                    .accessibilityIdentifier("merchant.business.reviews.reloadSourcePage.\(row.id)")
            }
        }
        if row.kind == .refund, row.fields["canRespond"]?.bool == true, access.allows("merchant:aftercare:respond") {
            Button("merchant.business.respond") { editor = .init(kind: .aftercare(row)) }.accessibilityIdentifier("merchant.business.respond")
        }
        if row.kind == .refund, case .refund = query,
           let reason = MerchantAftercareParity.readOnlyReason(canRespondPermission: access.allows("merchant:aftercare:respond"),
                                                               detailCanRespond: row.fields["canRespond"]?.bool == true) {
            MerchantAftercareReadOnlyNote(reason: reason)
        }
        if case .customer(let customer) = query, access.allows("merchant:crm:segment") {
            if row.kind == .tag, let id = Int(row.id) {
                Button("merchant.business.removeTag", role: .destructive) { customerEdit { model.prepare(.removeTag(customer: customer, tagID: id)) } }
            }
            if row.kind == .timeline, ["NOTE", "NOTE_CORRECTION"].contains(row.fields.mbText("type") ?? ""),
               let note = row.fields["noteId"]?.integer, let version = row.fields["noteVersion"]?.integer {
                Button(noteDrafts.hasDraft(corrects: note) ? "merchant.noteDraft.continueCorrection" : "merchant.business.correctNote") { customerEdit { editor = noteDrafts.open(customer: customer, corrects: note) } }
                Button("merchant.business.hideNote") { customerEdit { model.prepare(.hideNote(customer: customer, noteID: note, expectedVersion: version)) } }
            }
        }
        if access.canManageOperators {
            if row.kind == .operatorMember, row.fields.mbText("status") == "ACTIVE" {
                // MC7-29-7: one trailing menu (岗位…, divider, 移除) instead of two inline buttons.
                Menu {
                    Button("merchant.business.changeRole") { editor = .init(kind: .role(row)) }
                    Divider()
                    Button("merchant.business.removeOperator", role: .destructive) { pendingTeamDanger = .init(kind: .removeOperator, row: row) }
                } label: {
                    Label("merchantCoop.team.memberActions", systemImage: "ellipsis.circle")
                        .frame(minHeight: CYSpacing.minTouchTarget)
                }
                .accessibilityIdentifier("merchant.team.memberActions.\(row.id)")
            }
            if row.kind == .invite, row.fields.mbText("status") == "PENDING" {
                Button("merchant.business.revokeInvite", role: .destructive) { pendingTeamDanger = .init(kind: .revokeInvite, row: row) }
            }
        }
    }
    /// pp4 12-10 / pq-merchant 12-10 (customer/detail/index.wxml:88-93): the 标签与备注 card footer is the single 编辑
    /// entry (canEdit = crm segment grant); it opens the 编辑标签与备注 sheet.
    @ViewBuilder private func customerEditActions(_ snapshot: MerchantBusinessSnapshot) -> some View {
        if case .customer = query, snapshot.access.allows("merchant:crm:segment") {
            // vf 12-11 (detail wxss `.cd-edit`): a 138 × 56 rpx solid black pill, label 24 rpx 600; the hit area stays 44 pt.
            Button { customerEditorOpen = true } label: {
                Text("pqm.customerDetail.edit")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYColor.actionPrimaryFg)
                    .frame(minWidth: VFM2Biz.rpx(138), minHeight: VFM2Biz.rpx(56))
                    .background(CYColor.actionPrimaryBg, in: Capsule())
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.cyPressable)
            .disabled(state.isBusy || state.isLocked || editor != nil || pendingMutation != nil)
            .accessibilityLabel(Text("pqm.customerDetail.editorTitle"))
            .accessibilityIdentifier("pqm.customerDetail.edit")
            if noteDrafts.hasDrafts {
                Text("merchant.noteDraft.saved").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
    /// Sheet 客户标签 footer: 添加标签 opens the existing reviewed tag editor once the sheet is gone.
    @ViewBuilder private func customerTagActions(_ snapshot: MerchantBusinessSnapshot) -> some View {
        if case .customer(let id) = query, snapshot.access.allows("merchant:crm:segment") {
            Button("merchant.business.assignTag") { customerEdit { editor = .init(kind: .tag([id])) } }
                .accessibilityIdentifier("pqm.customerDetail.assignTag")
        }
    }
    /// Sheet 客户备注: the note composer entry (new note or the saved draft) and the draft discard.
    @ViewBuilder private func customerNoteActions(_ snapshot: MerchantBusinessSnapshot) -> some View {
        if case .customer(let id) = query, snapshot.access.allows("merchant:crm:segment") {
            Button(noteDrafts.hasDraft(corrects: nil) ? "merchant.noteDraft.continueNew" : "merchant.business.addNote") { customerEdit { editor = noteDrafts.open(customer: id, corrects: nil) } }.accessibilityIdentifier("merchant.business.addNote")
            if noteDrafts.hasDrafts {
                Text("merchant.noteDraft.saved").font(.footnote).foregroundStyle(.secondary)
                Button("merchant.noteDraft.discard", role: .destructive) { customerEdit { discardNoteDraftGeneration = noteDrafts.generation } }
                    .accessibilityIdentifier("merchant.noteDraft.discard")
            }
        }
    }
    /// Content of the 编辑标签与备注 sheet, bound to the current customer snapshot only.
    @ViewBuilder private var customerEditorSheet: some View {
        if let snapshot = state.snapshot, state.isCurrent, case .customer = query, snapshot.document.query == query,
           let detail = snapshot.document.customerDetail, snapshot.access.allows("merchant:crm:segment") {
            MerchantCustomerEditorSheet(detail: detail) { row in
                rowActions(row, access: snapshot.access)
            } tagActions: {
                customerTagActions(snapshot)
            } noteActions: {
                customerNoteActions(snapshot)
            }
        } else {
            Text("merchant.business.stale").padding()
        }
    }
    /// Runs a write entry now, or — while the 编辑标签与备注 sheet is up — closes the sheet and runs it on dismissal.
    private func customerEdit(_ action: @escaping () -> Void) {
        guard customerEditorOpen else { action(); return }
        customerEditorDeferred = MerchantCustomerDeferredEdit(run: action)
        customerEditorOpen = false
    }
    private func runDeferredCustomerEdit() {
        let deferred = customerEditorDeferred
        customerEditorDeferred = nil
        guard let deferred, scenePhase == .active, state.isCurrent, case .customer = query else { return }
        deferred.run()
    }
    @ViewBuilder private func pageActions(_ snapshot: MerchantBusinessSnapshot) -> some View {
        if case .customers = query, !snapshot.document.hasMore, let total = snapshot.document.summary["all"]?.integer, total > 0 {
            // vf 12-11 (wxss `.cu-foot`): the closing line sits on the page ground.
            MerchantCustomerListFooter(total: total)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        // MC7-29-11: without the reviewed operator grant the invite would end on 提交暂不可用, so it stays hidden.
        if query == .operators, snapshot.access.canManageOperators,
           reader.canExecute(.inviteOperator(role: "MERCHANT_CHECKIN"), merchantID: snapshot.access.merchantID) {
            // vf 12-11 (team/index.wxml:93): 邀请员工 is the page's full-width primary cy-btn under the cards.
            Button("merchant.business.inviteOperator") { editor = .init(kind: .invite) }
                .buttonStyle(.cy(.primary))
                .listRowBackground(Color.clear)
                .listRowInsets(VFM2Biz.flush)
        }
    }
    private var isAftercare: Bool { if case .aftercare = query { return true }; return false }
    /// Source aftercare list day grouping; totals only without a search and when the last day cannot be cut off.
    private func aftercareDayGroup(opening row: MerchantBusinessRecord) -> MerchantAftercareParity.DayGroup? {
        guard isAftercare, let snapshot = state.snapshot else { return nil }
        let rows = snapshot.document.sections.flatMap { visibleRows($0, in: snapshot.document) }.compactMap(MerchantAftercareParity.ListRow.init)
        let today = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return MerchantAftercareParity.leadingGroup(rowID: row.id, in: rows, today: today,
            allowTotals: !model.listFilters.isActive(for: snapshot.document.query), lastGroupComplete: !snapshot.document.hasMore)
    }
    private var isLocalList: Bool {
        switch query { case .aftercare, .reviews: return true; default: return false }
    }
    private func visibleRows(_ section: MerchantBusinessSection, in document: MerchantBusinessDocument) -> [MerchantBusinessRecord] {
        let rows = reviewSource == nil ? model.visibleRows(in: section, query: document.query) : section.rows
        return rows.filter { reviewSource == nil || $0.id == reviewSource?.reviewID }
    }
    private func sourcePageMatches(_ snapshot: MerchantBusinessSnapshot) -> Bool {
        reviewSource?.matches(scope: reader.scope, authorizationGeneration: reader.authorizationGeneration, snapshot: snapshot) ?? true
    }
    private func sourcePageCanPrepare(_ mutation: MerchantBusinessMutation) -> Bool {
        guard let reviewSource else { return true }
        guard let snapshot = state.snapshot, state.isCurrent, sourcePageMatches(snapshot),
              case .review(let id, _, _, _) = mutation else { return false }
        return String(id.rawValue) == reviewSource.reviewID
    }
    private var availableTags: [Int] {
        state.snapshot?.document.payload.object?["availableTags"]?.array?.compactMap { $0.object?["id"]?.integer }.filter { $0 > 0 } ?? []
    }
    private func tagName(_ id: Int) -> String {
        state.snapshot?.document.payload.object?["availableTags"]?.array?.first { $0.object?["id"]?.integer == id }?.object?.mbText("tagName") ?? "#\(id)"
    }
    private var customerToolsLoadKey: String {
        let customers: Bool = { if case .customers = query { return true }; return false }()
        return "\(customers)|\(customerListEngagement != nil)"
    }
    /// The engagement workspace for the applied filter (same guard as the 管理 menu rows); nil while it cannot open.
    private var customerWorkspaceOpener: (() -> Void)? {
        guard customerQueryDestination != nil, let expected = state.snapshot, expected.document.query == query,
              case .customers(let applied) = query, MerchantCustomerAppliedQuery.sameFilter(applied, customerFilterDraft),
              state.isCurrent, !state.isBusy, !state.isLocked, state.failureKey == nil else { return nil }
        let expectedRevision = model.revision
        return {
            guard scenePhase == .active else { return }
            customerQueryRoute = model.customerEngagementSelection(query: query, draft: customerFilterDraft,
                expected: expected, revision: expectedRevision)
        }
    }
    private var customerFilterDraft: MerchantCustomerQuery {
        var filter = MerchantCustomerQuery(); filter.keyword = keyword; filter.segment = segment
        filter.sourceType = sourceType == 0 ? nil : sourceType; filter.tagID = tagID == 0 ? nil : tagID
        filter.sourceStart = sourceStart.isEmpty ? nil : sourceStart; filter.sourceEnd = sourceEnd.isEmpty ? nil : sourceEnd
        return filter
    }
    private func applyCustomerFilter() {
        query = .customers(customerFilterDraft); selection = []; Task { await reload() }
    }
    private func movePage(_ page: Int) { query = query.paged(page); selection = []; Task { await reload() } }
    private func reload() async { guard !isRedemptionLedger else { return }; selection = []; await model.load(query) }
}

@MainActor final class MerchantCustomerFilterDisclosure: ObservableObject {
    @Published private(set) var isExpanded = true
    private var generation = UUID()
    @Published private var visible = false
    @Published private var sceneActive = false
    func viewAppeared(sceneIsActive: Bool) {
        if !visible { generation = UUID() }
        visible = true; sceneActive = sceneIsActive
    }
    func viewDisappeared() { visible = false; generation = UUID() }
    func sceneChanged(isActive: Bool) {
        if sceneActive != isActive { generation = UUID() }
        sceneActive = isActive
    }
    func ownerChanged() { generation = UUID(); isExpanded = true }
    func binding(isCurrent: @escaping () -> Bool) -> Binding<Bool> {
        let captured = generation
        return .init(get: { [weak self] in
            guard let self, self.generation == captured, self.visible, self.sceneActive, isCurrent() else { return false }
            return self.isExpanded
        }, set: { [weak self] value in
            guard let self, self.generation == captured, self.visible, self.sceneActive, isCurrent() else { return }
            self.isExpanded = value
        })
    }
}

struct MerchantCustomerAppliedQuery: Identifiable, Hashable {
    let id = UUID()
    let sourceReader: ObjectIdentifier
    let scope: MerchantBusinessScope
    let authorization: UUID?
    let merchantID: Int
    let filter: MerchantCRMFilter
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func sameFilter(_ lhs: MerchantCustomerQuery, _ rhs: MerchantCustomerQuery) -> Bool {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        guard let left = try? encoder.encode(MerchantCRMFilter(customerQuery: lhs).exportFields),
              let right = try? encoder.encode(MerchantCRMFilter(customerQuery: rhs).exportFields) else { return false }
        return left == right
    }
}

@MainActor extension MerchantBusinessViewModel {
    func customerEngagementSelection(query: MerchantBusinessQuery, draft: MerchantCustomerQuery,
                                     expected: MerchantBusinessSnapshot, revision: Int) -> MerchantCustomerAppliedQuery? {
        guard let loaded = customerQueryAuthorization, loaded.scope == coordinator.reader.scope,
              loaded.authorization == coordinator.reader.authorizationGeneration,
              self.revision == revision, coordinator.isCurrent, !coordinator.isBusy, !coordinator.isLocked,
              coordinator.failureKey == nil, coordinator.snapshot == expected,
              expected.document.query == query, case .customers(let applied) = query,
              expected.access.allows("merchant:crm:read"), coordinator.reader.isConfigured,
              let scope = coordinator.reader.scope, MerchantCustomerAppliedQuery.sameFilter(applied, draft) else { return nil }
        let filter = MerchantCRMFilter(customerQuery: applied)
        guard (try? filter.validate()) != nil else { return nil }
        return .init(sourceReader: ObjectIdentifier(coordinator.reader), scope: scope,
                     authorization: coordinator.reader.authorizationGeneration,
                     merchantID: expected.access.merchantID, filter: filter)
    }
}

/// A write entry handed back by the 编辑标签与备注 sheet, run once the sheet has been dismissed.
private struct MerchantCustomerDeferredEdit {
    let run: () -> Void
}

private struct MerchantCustomerQueryDestinationKey: EnvironmentKey {
    static let defaultValue: (@MainActor (MerchantCustomerAppliedQuery) -> AnyView)? = nil
}
extension EnvironmentValues {
    var merchantCustomerQueryDestination: (@MainActor (MerchantCustomerAppliedQuery) -> AnyView)? {
        get { self[MerchantCustomerQueryDestinationKey.self] }
        set { self[MerchantCustomerQueryDestinationKey.self] = newValue }
    }
}

@MainActor final class MerchantCustomerQueryReader: ObservableObject, MerchantEngagementReading {
    let selection: MerchantCustomerAppliedQuery
    private let base: any MerchantEngagementReading
    private let source: any MerchantBusinessReading
    private let authorization: UUID?
    private let originCurrent: () -> Bool
    @Published private var retired = false
    init(selection: MerchantCustomerAppliedQuery, base: any MerchantEngagementReading,
         source: any MerchantBusinessReading, originCurrent: @escaping () -> Bool) {
        self.selection = selection; self.base = base; self.source = source
        authorization = base.authorizationGeneration; self.originCurrent = originCurrent
    }
    var isCurrent: Bool {
        !retired && originCurrent() && ObjectIdentifier(source) == selection.sourceReader &&
        source.isConfigured && base.isConfigured && source.scope == selection.scope && base.scope == selection.scope &&
        source.authorizationGeneration == selection.authorization && base.authorizationGeneration == authorization
    }
    func retire() { retired = true }
    var scope: MerchantBusinessScope? { isCurrent ? selection.scope : nil }
    var authorizationGeneration: UUID? { isCurrent ? authorization : nil }
    var isConfigured: Bool { isCurrent }
    var isSyntheticEnabled: Bool { isCurrent && base.isSyntheticEnabled }
    var journalRealm: String? { isCurrent ? base.journalRealm : nil }
    private func check() throws { guard isCurrent, !Task.isCancelled else { throw MerchantBusinessFailure.stale } }
    private func checkAccess(_ value: MerchantEngagementAccess) throws {
        try check(); try value.require(["merchant:crm:read"])
        guard value.merchantID == selection.merchantID else { throw MerchantBusinessFailure.stale }
    }
    func canExecute(_ command: MerchantEngagementCommand, merchantID: Int) -> Bool {
        isCurrent && merchantID == selection.merchantID && base.canExecute(command, merchantID: merchantID)
    }
    func permitsDevice(_ action: MerchantEngagementDeviceGrant.Action, merchantID: Int) -> Bool {
        isCurrent && merchantID == selection.merchantID && base.permitsDevice(action, merchantID: merchantID)
    }
    func access() async throws -> MerchantEngagementAccess {
        try check(); let result = try await base.access(); try checkAccess(result); return result
    }
    func read(_ query: MerchantEngagementQuery) async throws -> MerchantEngagementPayload {
        try check()
        do {
            let result = try await base.read(query, expectedMerchantID: selection.merchantID)
            try check(); return result
        } catch {
            if let failure = error as? MerchantBusinessFailure,
               [.stale, .denied, .disabled].contains(failure) { retire() }
            if error as? APIError == .unauthorized || error as? APIError == .notConfigured { retire() }
            throw error
        }
    }
    func proof(_ command: MerchantEngagementCommand) async throws -> MerchantEngagementProof {
        try check(); let result = try await base.proof(command, expectedMerchantID: selection.merchantID); try checkAccess(result.access); return result
    }
    func execute(_ command: MerchantEngagementCommand, requestID: String, proof: MerchantEngagementProof,
                 scope: MerchantBusinessScope) async throws -> MerchantEngagementReceipt { throw MerchantBusinessFailure.disabled }
    func execute(_ review: MerchantEngagementReview, authorization: MerchantEngagementDispatchAuthorization,
                 check externalCheck: () throws -> Void) async throws -> MerchantEngagementReceipt {
        try checkAccess(review.proof.access)
        guard review.scope == selection.scope else { throw MerchantBusinessFailure.stale }
        let result = try await base.execute(review, authorization: authorization, check: {
            try self.check(); try externalCheck()
        })
        try check(); return result
    }
}

extension Binding where Value == MerchantCustomerAppliedQuery? {
    @MainActor func forMerchantCustomerQuery(_ captured: MerchantCustomerAppliedQuery?) -> Binding<Value> {
        let source = self
        return .init(get: {
            guard let captured, source.wrappedValue?.id == captured.id else { return nil }
            return captured
        }, set: { next in
            guard let captured, source.wrappedValue?.id == captured.id else { return }
            if next == nil { source.wrappedValue = nil }
        })
    }
}

@MainActor private struct MerchantCustomerQueryNavigationOwner: View {
    @Binding var route: MerchantCustomerAppliedQuery?
    let captured: MerchantCustomerAppliedQuery
    let destination: @MainActor (MerchantCustomerAppliedQuery) -> AnyView
    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .navigationDestination(item: $route.forMerchantCustomerQuery(captured)) { selection in
                destination(selection).id(selection.id)
            }
    }
}

/// Figma 183:1731 · the pinned refund pair: 不同意 (secondary) and 同意退款 ¥X (primary), side by side.
struct MerchantRefundDecisionBar: View {
    let amount: String?
    let reject: () -> Void
    let agree: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        CYFooterBar {
            (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CYSpacing.sm)) : AnyLayout(HStackLayout(spacing: CYSpacing.sm))) {
                Button(action: reject) { OpsR3Text.text("r3merchant.refund.reject").frame(maxWidth: .infinity) }
                    .buttonStyle(CYPillButtonStyle(style: .secondary))
                    .accessibilityIdentifier("merchant.refund.reject")
                Button(action: agree) {
                    Group {
                        if let amount { Text("r3merchant.refund.agreeAmount \(amount)", tableName: OpsR3Text.table) }
                        else { OpsR3Text.text("r3merchant.refund.agree") }
                    }
                    .monospacedDigit()
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(CYPillButtonStyle())
                .accessibilityIdentifier("merchant.refund.agree")
            }
        }
    }
}

/// vf 12-11: mini-program literals for the customer list / verify-records / team hosts, rpx at a 390 pt width.
private enum VFM2Biz {
    static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 }
    /// Rows that sit on the page ground (or draw their own MP surface) run edge to edge of the list column.
    static let flush = EdgeInsets()
}

/// vf 12-11: the page title. MP `cy-page-title` / `cu-hero-title` pages take the system large title
/// (`cyLargePageTitle`); the other business pages keep the inline bar title.
private struct VFM2BusinessTitle: ViewModifier {
    let key: String
    let large: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if large {
            content.cyLargePageTitle(String.LocalizationValue(stringLiteral: key))
        } else {
            content.appNavigationTitle(key: key).navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// vf 12-11 (customer/index.wxss `.cu-seg`): a 66 rpx pill, 24 rpx side padding, body text on the white card fill;
/// `.cu-seg--filtered` is the solid black pill with a semibold label. The hit area stays 44 pt.
private struct VFM2CustomerPill<PillLabel: View>: View {
    let filtered: Bool
    let label: PillLabel
    init(filtered: Bool, @ViewBuilder label: () -> PillLabel) {
        self.filtered = filtered
        self.label = label()
    }
    var body: some View {
        label
            .cyText(.bodyCompact, weight: filtered ? .semibold : .regular)
            .foregroundStyle(filtered ? CYColor.actionPrimaryFg : CYColor.textPrimary)
            .padding(.horizontal, VFM2Biz.rpx(24))
            .frame(minHeight: VFM2Biz.rpx(66))
            .background(filtered ? CYColor.actionPrimaryBg : CYColor.bgSurface, in: Capsule())
            .frame(minHeight: CYSpacing.minTouchTarget)
            .contentShape(Rectangle())
    }
}

/// vf 12-11 (customer/index.wxss `.cu-filter-chip` / `.cu-option-check`): single-select pills that wrap, 16 rpx apart;
/// each keeps a 36 rpx check circle on the left (an empty ring when off). Off: `--cy-bg-card-2` fill, title text;
/// on: the solid black pill, white label, white disc with a black check.
private struct VFM2FilterChips<ID: Hashable>: View {
    let options: [(ID, Text)]
    @Binding var selection: ID
    var body: some View {
        TemplateChipFlow(spacing: VFM2Biz.rpx(16)) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let selected = option.0 == selection
                Button { selection = option.0 } label: {
                    HStack(spacing: VFM2Biz.rpx(12)) {
                        ZStack {
                            if selected {
                                Circle().fill(CYColor.actionPrimaryFg)
                                Image(systemName: "checkmark")
                                    .cyText(.micro, weight: .bold)
                                    .foregroundStyle(CYColor.actionPrimaryBg)
                            } else {
                                Circle().strokeBorder(CYColor.textTertiary, lineWidth: VFM2Biz.rpx(3))
                            }
                        }
                        .frame(width: VFM2Biz.rpx(36), height: VFM2Biz.rpx(36))
                        .accessibilityHidden(true)
                        option.1
                            .cyText(.bodyCompact)
                            .foregroundStyle(selected ? CYColor.actionPrimaryFg : CYColor.textPrimary)
                    }
                    .padding(.leading, VFM2Biz.rpx(16))
                    .padding(.trailing, VFM2Biz.rpx(24))
                    .frame(minHeight: VFM2Biz.rpx(72))
                    .background(selected ? CYColor.actionPrimaryBg : CYColor.bgSurfaceSubtle, in: Capsule())
                    .frame(minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cyPressable)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}
