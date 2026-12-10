import Foundation
import SwiftUI

@MainActor final class HomeFeedModel: ObservableObject {
    @Published private(set) var banners: [DiscoveryBanner] = []
    @Published private(set) var categories: [DiscoveryCategory] = []
    @Published private(set) var sections: [HomeFeedSection: [HomeFeedItem]] = [:]
    @Published private(set) var failedSections: Set<HomeFeedSection> = []
    @Published private(set) var bannerFailed = false
    @Published private(set) var categoryFailed = false
    @Published private(set) var pagination = HomeFeedPagination()
    @Published private(set) var loading = false
    @Published private(set) var loadingPage = false
    @Published private(set) var pageFailed = false
    /// The stream page that failed (MP `bottomTopicFailedPage` / `bottomActivityFailedPage`). 0 means the stream has not failed.
    /// `refreshFirstPage` records 1. `loadMore` records `pagination.nextPage` from the start of that read.
    /// Greater than 1 is 更多主题/活动加载失败; otherwise the first-page title. Rows already on screen stay.
    @Published private(set) var failedPage = 0
    /// mp-states r3: the last first-page failure was the device being offline (MP cy-empty kind `offline`).
    @Published private(set) var pageOffline = false

    var streamReadiness: HomeFeedSurfaceState {
        HomeFeedSurfaceState.slot(failed: pageFailed, loaded: pageLoaded, loading: loading || loadingPage, isEmpty: pagination.items.isEmpty)
    }
    /// ADA 1128 gap 4: what the stream shows when it has no rows yet. Empty only after a page
    /// has loaded with nothing in it. Before that — including the frame before `loadingPage` flips — it is loading.
    enum StreamPlaceholder: Equatable { case loading, empty, error, ready }
    var streamPlaceholder: StreamPlaceholder {
        if pageFailed { return .error }
        if !pageLoaded { return .loading }
        if pagination.items.isEmpty { return .empty }
        return .ready
    }
    func sectionReadiness(_ section: HomeFeedSection) -> HomeFeedSurfaceState {
        if failedSections.contains(section) { return .error }
        guard let items = sections[section] else { return .loading }
        return items.isEmpty ? .empty : .ready
    }
    var bannerReadiness: HomeFeedSurfaceState {
        HomeFeedSurfaceState.slot(failed: bannerFailed, loaded: bannersLoaded, loading: false, isEmpty: banners.isEmpty)
    }
    var categoryReadiness: HomeFeedSurfaceState {
        HomeFeedSurfaceState.slot(failed: categoryFailed, loaded: categoriesLoaded, loading: false, isEmpty: categories.isEmpty)
    }
    private var generation = UUID()
    private var pageGeneration = UUID()
    struct Binding: Equatable {
        let revision = UUID()
        let reader: ObjectIdentifier
        let scope: UUID
        let configured: Bool
        let available: Bool
    }
    private var bound: Binding?
    private var snapshot: Binding?
    private var active = false
    private var pageLoaded = false

    enum ReadAction { case page, retryFailedPage, query(HomeFeedQuery), banners, categories, section(HomeFeedSection) }
    private enum ReadSlot: Hashable { case page, banners, categories, section(HomeFeedSection) }
    struct ActionPermit: Equatable {
        let binding: Binding
        let generation: UUID
        let pageGeneration: UUID
    }
    private struct OwnedRead { let id: UUID; let task: Task<Void, Never> }
    private var scheduled: [ReadSlot: OwnedRead] = [:]

    func permit(_ reader: any HomeFeedReading) -> ActionPermit? {
        guard matches(reader), let bound else { return nil }
        return ActionPermit(binding: bound, generation: generation, pageGeneration: pageGeneration)
    }
    /// Admission happens synchronously, before Task creation. Repeated taps share
    /// their read; only a query replacement cancels and retires the page slot.
    @discardableResult
    func schedule(_ action: ReadAction, reader: any HomeFeedReading, permit: ActionPermit?) -> Task<Void, Never>? {
        guard let permit, permit.binding == bound, valid(permit.generation, reader) else { return nil }
        let slot: ReadSlot
        switch action {
        case .query(let query): replacePageQuery(query); slot = .page
        case .page, .retryFailedPage:
            guard permit.pageGeneration == pageGeneration else { return nil }
            slot = .page
        case .banners: slot = .banners
        case .categories: slot = .categories
        case .section(let section): slot = .section(section)
        }
        if let existing = scheduled[slot] { return existing.task }
        let ticket = generation, pageTicket = pageGeneration, id = UUID()
        let task = Task { [weak self] in
            guard let self else { return }
            defer { if self.scheduled[slot]?.id == id { self.scheduled[slot] = nil } }
            guard self.valid(ticket, reader) else { return }
            switch action {
            case .page, .query:
                await self.loadMore(reader: reader, expected: ticket, expectedPage: pageTicket)
            case .retryFailedPage:
                await self.retryFailedPage(reader: reader, expected: ticket, expectedPage: pageTicket)
            case .banners: await self.loadBanners(reader: reader, expected: ticket)
            case .categories: await self.loadCategories(reader: reader, expected: ticket)
            case .section(let section): await self.loadSection(section, reader: reader, expected: ticket)
            }
        }
        scheduled[slot] = OwnedRead(id: id, task: task)
        return task
    }
    private func cancelScheduledReads() {
        let previous = scheduled; scheduled = [:]
        for read in previous.values { read.task.cancel() }
    }
    private func replacePageQuery(_ query: HomeFeedQuery) {
        scheduled.removeValue(forKey: .page)?.task.cancel()
        pageGeneration = UUID(); loadingPage = false
        self.query = query; pagination = HomeFeedPagination(); pageLoaded = false; pageFailed = false; failedPage = 0
    }

    // Bind before lifecycle tasks run so a replacement reader cannot display or
    // complete work into the previous reader's retained navigation snapshot.
    @discardableResult func bind(_ reader: any HomeFeedReading, available: Bool = true) -> Binding {
        let key = Binding(reader: ObjectIdentifier(reader), scope: reader.scope, configured: reader.isConfigured, available: available)
        if let bound, bound.reader == key.reader, bound.scope == key.scope,
           bound.configured == key.configured, bound.available == key.available { return bound }
        cancelScheduledReads()
        bound = key; snapshot = nil; active = false; generation = UUID(); pageGeneration = UUID()
        return key
    }
    func matches(_ reader: any HomeFeedReading) -> Bool {
        guard let snapshot, snapshot == bound else { return false }
        return snapshot.reader == ObjectIdentifier(reader) && snapshot.scope == reader.scope &&
            snapshot.configured == reader.isConfigured && snapshot.available
    }
    func canOpen(_ reader: any HomeFeedReading) -> Bool {
        active && matches(reader) && reader.isConfigured
    }
    func suspend() {
        cancelScheduledReads()
        active = false; generation = UUID(); pageGeneration = UUID()
        loading = false; loadingPage = false
    }
    func resume(reader: any HomeFeedReading, query: HomeFeedQuery, available: Bool = true, expectedBinding: Binding? = nil) async {
        guard !Task.isCancelled, expectedBinding == nil || expectedBinding == bound else { return }
        let key = bind(reader, available: available)
        guard key.configured, key.available else { invalidate(); return }
        if snapshot != key { invalidate(); bound = key; snapshot = key }
        active = true
        if self.query != query { replacePageQuery(query) }
        await loadMissing(reader: reader)
    }
    private func loadMissing(reader: any HomeFeedReading) async {
        // mp-home r3: MP pages/index/index.js reads neither `/banner` ("固定行动 Banner 不再请求后台随机图") nor the
        // category list on 首页, so a resume reads only the three rails and the stream. `schedule(.banners/.categories)`
        // still reads them on explicit request.
        let needsRead = HomeFeedSection.allCases.contains { sections[$0] == nil && !failedSections.contains($0) } || !pageLoaded && !pageFailed
        guard needsRead else { return }
        let ticket = generation, pageTicket = pageGeneration
        loading = true
        let recommendedNeeded = sections[.recommended] == nil && !failedSections.contains(.recommended)
        let nearbyNeeded = sections[.nearby] == nil && !failedSections.contains(.nearby)
        let upcomingNeeded = sections[.upcoming] == nil && !failedSections.contains(.upcoming)
        let pageNeeded = !pageLoaded && !pageFailed
        async let c: Void = recommendedNeeded ? loadSection(.recommended, reader: reader, expected: ticket) : ()
        async let d: Void = nearbyNeeded ? loadSection(.nearby, reader: reader, expected: ticket) : ()
        async let e: Void = upcomingNeeded ? loadSection(.upcoming, reader: reader, expected: ticket) : ()
        async let f: Void = pageNeeded ? loadMore(reader: reader, expected: ticket, expectedPage: pageTicket) : ()
        _ = await (c, d, e, f)
        if owns(ticket, reader) { loading = false }
    }
    private var bannersLoaded = false
    private var categoriesLoaded = false
    private var query = HomeFeedQuery()
    /// Pull to refresh. mp-home r3 continue 72: loaded rails and the first page stay on screen and are replaced in
    /// place when the new read lands (MP `正在更新…`), instead of every section flashing back to its skeleton.
    /// A different query still starts from an empty stream.
    func reload(reader: any HomeFeedReading, query: HomeFeedQuery) async {
        guard active, matches(reader), !Task.isCancelled else { return }
        cancelScheduledReads()
        generation = UUID(); pageGeneration = UUID(); loadingPage = false
        if self.query != query { replacePageQuery(query) }
        let ticket = generation, pageTicket = pageGeneration
        loading = true
        async let c: Void = loadSection(.recommended, reader: reader, expected: ticket)
        async let d: Void = loadSection(.nearby, reader: reader, expected: ticket)
        async let e: Void = loadSection(.upcoming, reader: reader, expected: ticket)
        async let f: Void = refreshFirstPage(reader: reader, expected: ticket, expectedPage: pageTicket)
        _ = await (c, d, e, f)
        if owns(ticket, reader) { loading = false }
    }
    /// The page generation a pull-to-refresh first-page read belongs to; scroll pagination waits only for that one.
    private var refreshingPage: UUID?
    private func refreshFirstPage(reader: any HomeFeedReading, expected ticket: UUID, expectedPage pageTicket: UUID) async {
        guard valid(ticket, reader), pageTicket == pageGeneration else { return }
        let requestedQuery = query
        refreshingPage = pageTicket
        defer { if refreshingPage == pageTicket { refreshingPage = nil } }
        do {
            var fresh = HomeFeedPagination()
            let result = try await reader.page(query: requestedQuery, number: fresh.nextPage)
            guard valid(ticket, reader), pageTicket == pageGeneration else { return }
            try fresh.accept(result)
            pagination = fresh; pageLoaded = true; pageFailed = false; failedPage = 0; pageOffline = false
        } catch {
            if valid(ticket, reader), pageTicket == pageGeneration {
                pageFailed = true
                failedPage = 1
                pageOffline = HomeFeedModel.isOffline(error)
            }
        }
    }
    private func owns(_ ticket: UUID, _ reader: any HomeFeedReading) -> Bool {
        active && ticket == generation && matches(reader) && reader.isConfigured
    }
    private func valid(_ ticket: UUID, _ reader: any HomeFeedReading) -> Bool {
        !Task.isCancelled && owns(ticket, reader)
    }
    func invalidate() {
        cancelScheduledReads()
        generation = UUID(); pageGeneration = UUID(); snapshot = nil; active = false
        pageLoaded = false; bannersLoaded = false; categoriesLoaded = false
        banners = []; categories = []; sections = [:]; pagination = HomeFeedPagination()
        failedSections = []; bannerFailed = false; categoryFailed = false; pageFailed = false; failedPage = 0
        loading = false; loadingPage = false
    }
    func loadBanners(reader: any HomeFeedReading, expected: UUID? = nil) async {
        let ticket = expected ?? generation
        guard valid(ticket, reader) else { return }
        do { let result = try await reader.banners(); if valid(ticket, reader) { banners = result; bannersLoaded = true; bannerFailed = false } }
        catch { if valid(ticket, reader) { bannerFailed = true } }
    }
    func loadCategories(reader: any HomeFeedReading, expected: UUID? = nil) async {
        let ticket = expected ?? generation
        guard valid(ticket, reader) else { return }
        do { let result = try await reader.categories(); if valid(ticket, reader) { var seen = Set<Int>(); categories = result.filter { seen.insert($0.id).inserted }; categoriesLoaded = true; categoryFailed = false } }
        catch { if valid(ticket, reader) { categoryFailed = true } }
    }
    func loadSection(_ section: HomeFeedSection, reader: any HomeFeedReading, expected: UUID? = nil) async {
        let ticket = expected ?? generation
        guard valid(ticket, reader) else { return }
        do {
            let result = try await reader.section(section)
            if valid(ticket, reader) { var seen = Set<HomeFeedDestination>(); sections[section] = result.filter { seen.insert($0.id).inserted }; failedSections.remove(section) }
        } catch { if valid(ticket, reader) { failedSections.insert(section) } }
    }
    func resetPage(reader: any HomeFeedReading, query: HomeFeedQuery) async {
        guard active, matches(reader), !Task.isCancelled else { return }
        replacePageQuery(query)
        await loadMore(reader: reader, expected: generation, expectedPage: pageGeneration)
    }
    func loadMore(reader: any HomeFeedReading, expected: UUID? = nil, expectedPage: UUID? = nil, page explicitPage: Int? = nil) async {
        guard active, matches(reader), !Task.isCancelled, !loadingPage, refreshingPage != pageGeneration else { return }
        if explicitPage == nil, !pagination.hasMore { return }
        let ticket = expected ?? generation
        guard valid(ticket, reader), expectedPage == nil || expectedPage == pageGeneration else { return }
        let pageTicket = pageGeneration; let requestedQuery = query
        let requestedPage = explicitPage ?? pagination.nextPage
        loadingPage = true; pageFailed = false; failedPage = 0
        defer { if owns(ticket, reader), pageTicket == pageGeneration { loadingPage = false } }
        do {
            let result = try await reader.page(query: requestedQuery, number: requestedPage)
            guard valid(ticket, reader), pageTicket == pageGeneration else { return }
            try pagination.accept(result); pageLoaded = true
        } catch {
            if valid(ticket, reader), pageTicket == pageGeneration {
                pageFailed = true
                failedPage = requestedPage
                pageOffline = HomeFeedModel.isOffline(error)
            }
        }
    }
    /// 重试 repeats the failed stream page. Page 1 is read again and replaces the list only when it lands.
    /// A later page is requested again and appended. Rows already on screen stay until that read succeeds.
    private func retryFailedPage(reader: any HomeFeedReading, expected ticket: UUID, expectedPage pageTicket: UUID) async {
        if failedPage > 1 {
            await loadMore(reader: reader, expected: ticket, expectedPage: pageTicket, page: failedPage)
        } else {
            await refreshFirstPage(reader: reader, expected: ticket, expectedPage: pageTicket)
        }
    }
    static func isOffline(_ error: Error) -> Bool {
        guard let code = (error as? URLError)?.code else { return false }
        return code == .notConnectedToInternet || code == .networkConnectionLost || code == .dataNotAllowed
    }
}
