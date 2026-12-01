import SwiftUI

/// A distinct official-event destination; never replace ActivityBrowserView with this screen.
@MainActor struct OfficialEventsBrowserView: View {
    let reader: any OfficialEventReading
    var actions: OfficialActionCoordinator? = nil
    var onClose: (() -> Void)? = nil
    var onLogin: (() -> Void)? = nil
    var topicLinks: OfficialTopicLinks? = nil
    @StateObject private var sourceObservation = OfficialReadInvalidationObserver()
    @State private var bucket: OfficialEventBucket = .live
    @State private var keyword = ""
    @State private var publisherScope: UUID?
    @State private var canPublish = false
    /// MP list/index.wxml:27 `wx:if="{{!loading && !curError}}"`: 邀约 shows only once the list has loaded.
    @State private var listLoaded = false
    private var query: OfficialEventBrowseQuery { .sourceList(bucket: bucket, keyword: keyword) }
    private var privateList: Bool { query.isPrivate }
    /// Round 4 copy (MP activity/list/index.wxml:32-33): the 我的 tab says 登录后查看我的活动 / 当前身份不能查看这些活动.
    private static func mineIssueLabel(_ issue: OfficialScreenIssue) -> LocalizedStringKey? {
        switch issue {
        case .unauthorized: return "official.mine.signInRequired"
        case .forbidden, .noPublisherPermission: return "official.mine.forbidden"
        case .failed: return "official.list.loadFailed"
        default: return nil
        }
    }
    /// K50-P03 lane-layout: MP cy-error (wxml:37-38) titles a failed load 活动列表没能打开 on every tab.
    private static func publicIssueLabel(_ issue: OfficialScreenIssue) -> LocalizedStringKey? {
        issue.isFailed ? "official.list.loadFailed" : nil
    }
    private var mineIssueLabelIfPrivate: ((OfficialScreenIssue) -> LocalizedStringKey?)? {
        if privateList { return { Self.mineIssueLabel($0) } }
        return { Self.publicIssueLabel($0) }
    }
    /// R7-PC-C3-1: no own NavigationStack. The deep link pushes this into the caller's stack; the 首页 sheet wraps it.
    var body: some View {
        Group {
            VStack(spacing: 12) {
                VStack(spacing: 8) {
                    // Source order: search (hidden on "mine"), chip tabs, then the summary row.
                    // R10-PC-C-N10: the search is the system `.searchable` bar (applied below only while
                    // `bucket.isSearchable`), hidden on 我的 like the MP cy-search (pages/activity/list/index.wxml).
                    // Source `cy-tabs variant="chip"` filter tabs: the Apple control is a segmented Picker.
                    Picker(selection: $bucket) {
                        ForEach(OfficialEventBucket.allCases) { value in
                            Text(LocalizedStringKey(value.tabTitleKey)).tag(value)
                        }
                    } label: {
                        Text("official.filter")
                    }
                    .cyAdaptiveSegmented()
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text("official.filter"))
                    .accessibilityIdentifier("official.filter")
                    .cyHaptic(.selection, trigger: bucket)
                }.padding(.horizontal)
                OfficialReadScreen(reader: reader, isPrivate: privateList, requestID: privateList ? "mine" : "public", onLogin: onLogin,
                                   issueLabel: mineIssueLabelIfPrivate, retriesForbidden: privateList,
                                   load: { if privateList { return try await reader.myEvents() }; return try await reader.events(city: nil) }) { rows in
                    eventList(rows)
                        .onAppear { listLoaded = true }
                        .onDisappear { listLoaded = false }
                }
            }
            .modifier(OfficialEventsSearchModifier(enabled: bucket.isSearchable, keyword: $keyword))
            .cyPageTitle("official.title") // X2: pushed page, inline title
            .cyHideTabBar()
            .toolbar {
                if let onClose { ToolbarItem(placement: .cancellationAction) { Button("action.close", action: onClose) } }
                // The app has no WeChat capsule, so 我发布的 and 邀约 take the top-right slot.
                ToolbarItemGroup(placement: .topBarTrailing) { summaryLinks }
            }
            .task(id: reader.scope) { await checkPublisherPermission() }
            .onChange(of: reader.scope) { _, _ in keyword = "" }
        .onAppear { sourceObservation.bind(reader) }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in sourceObservation.bind(reader) }
        .onChange(of: sourceObservation.revision) { _, _ in
            guard sourceObservation.isBound(to: reader) else { return }
            keyword = ""
            if publisherScope != reader.scope { canPublish = false; publisherScope = nil }
        }
        .onDisappear { sourceObservation.stop() }
            .cyDomainScreen(.player)
            // Keep IDs on the search, filter, and action leaves. A VStack ID can
            // propagate to those controls and hide their individual identifiers.
        }
    }
    /// The mini-program puts these at the end of its summary row only because the WeChat capsule
    /// owns the top-right corner; here they are the page's two toolbar entries.
    @ViewBuilder private var summaryLinks: some View {
            if canPublish && publisherScope == reader.scope {
                NavigationLink { OfficialPublishedView(reader: reader, actions: actions, onLogin: onLogin) } label: {
                    Text("official.publishedLink")
                }.frame(minHeight: 44).accessibilityIdentifier("official.publishedLink")
            }
            if listLoaded {
                NavigationLink { OfficialInboxView(reader: reader, actions: actions, publisher: canPublish && publisherScope == reader.scope, onLogin: onLogin) } label: {
                    Text("official.inboxLink")
                }.frame(minHeight: 44).accessibilityIdentifier("official.inboxLink")
            }
    }
    private func eventList(_ rows: [OfficialEvent]) -> some View {
        // pages/activity/list/index: the page model owns summary count, empty, and publish-link facts.
        let page = OfficialActivityListCoordinator.project(query: query, list: .success(rows),
                                                          canPublish: canPublish && publisherScope == reader.scope)
        let visible = page.visible
        return List {
            Section {
                Group {
                    // fix/1130-ui-b B5 (activity/list wxml:23 `events.length ? summary : ''`): no summary over an empty list.
                    if let count = page.summaryCount, !visible.isEmpty {
                        if query.isSearching { Text("official.summary.search \(query.trimmedKeyword) \(count)") }
                        else {
                            switch bucket {
                            case .live: Text("official.summary.live \(count)")
                            case .upcoming: Text("official.summary.upcoming \(count)")
                            case .ended: Text("official.summary.ended \(count)")
                            case .mine: Text("official.summary.mine \(count)")
                            }
                        }
                    } else {
                        Text(verbatim: page.summaryCountText)
                    }
                }.font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("officialList.summary")
                if page.phase == .empty {
                    // R7-PC-C3-3 (MP list/index.js EMPTY_COPY): one title line per tab, no second line; the search keeps its hint.
                    emptyState(LocalizedStringKey(query.emptyTitleKey),
                               systemImage: bucket == .upcoming && !query.isSearching ? "clock" : "sparkles",
                               detail: query.isSearching ? LocalizedStringKey(query.emptyDetailKey) : nil)
                        .modifier(OfficialEmptyClearSearch(enabled: query.isSearching, keyword: $keyword))
                }
            }
            ForEach(visible) { event in
                NavigationLink { OfficialEventDetailView(id: event.id, reader: reader, actions: actions, onLogin: onLogin, topicLinks: topicLinks) } label: { OfficialEventCard(event: event, showsPaused: false) }
                    // The card draws its own surface (QuestifyImageEntityCard); no cell behind it.
                    .buttonStyle(QuestifyCardButtonStyle()).questifyCardListRow()
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("official.event.\(event.id)")
            }
            Section { OfficialReadOnlyNotice(offline: reader.isOfflineExample) }
        }
        .listStyle(.insetGrouped)
        .cyDomainScreen(.player)
    }
    /// P41: a search with no results offers one next step, 清除搜索, which returns to the tab's full list.
    private func emptyState(_ title: LocalizedStringKey, systemImage: String, detail: LocalizedStringKey?) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            if let detail { Text(detail) }
        }
    }
    private func checkPublisherPermission() async {
        let captured = reader.scope
        canPublish = false; publisherScope = nil
        guard reader.isConfigured, reader.isAuthenticated else { return }
        do {
            let allowed = try await reader.canPublish()
            guard !Task.isCancelled, reader.scope == captured else { return }
            canPublish = allowed; publisherScope = captured
        } catch { /* A failed capability check does not break public discovery or expose publishing. */ }
    }
}

/// P41: a search with no results offers one next step, 清除搜索, which returns to the tab's full list.
private struct OfficialEmptyClearSearch: ViewModifier {
    let enabled: Bool
    @Binding var keyword: String
    func body(content: Content) -> some View {
        VStack(spacing: CYSpacing.md) {
            content
            if enabled {
                CYStateActionButton(style: .secondary, action: { keyword = "" }) { Text("official.list.clearSearch") }
                    .accessibilityIdentifier("official.list.clearSearch")
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// R10-PC-C-N10: `.searchable` only when the tab is searchable (MP hides the search bar on 我的).
private struct OfficialEventsSearchModifier: ViewModifier {
    let enabled: Bool
    @Binding var keyword: String
    func body(content: Content) -> some View {
        if enabled {
            content
                .searchable(text: $keyword, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("official.search"))
                .autocorrectionDisabled()
        } else {
            content
        }
    }
}
