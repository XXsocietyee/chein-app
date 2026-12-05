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
    /// cloud-1205 page-motion: an activity card zooms into the detail it opens (iOS 18+; a plain push on iOS 17 and
    /// under Reduce Motion).
    @Namespace private var hero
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
            VStack(spacing: CYDS.Space.x2) {
                // Source order: search (hidden on "mine"), icon-bearing filter chips, then the summary row.
                // R10-PC-C-N10: the search is the system `.searchable` bar (applied below only while
                // `bucket.isSearchable`), hidden on 我的 like the MP cy-search (pages/activity/list/index.wxml).
                filterChipRail
                OfficialReadScreen(reader: reader, isPrivate: privateList, requestID: privateList ? "mine" : "public", onLogin: onLogin,
                                   issueLabel: mineIssueLabelIfPrivate, retriesForbidden: privateList,
                                   load: { if privateList { return try await reader.myEvents() }; return try await reader.events(city: nil) }) { rows in
                    eventList(rows)
                        .onAppear { listLoaded = true }
                        .onDisappear { listLoaded = false }
                }
            }
            .background(CYDS.Tone.bg)
            .cyLargePageTitle("official.title")
            .modifier(OfficialEventsSearchModifier(enabled: bucket.isSearchable, keyword: $keyword))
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

    /// MP `cy-tabs variant="chip"` filter rail: icon-bearing `CYChip`s in a horizontal rail.
    private var filterChipRail: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(OfficialEventBucket.allCases) { value in
                    CYChip(
                        LocalizedStringKey(value.tabTitleKey),
                        systemImage: Self.bucketIcon(value),
                        isSelected: bucket == value
                    ) {
                        bucket = value
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("official.filter"))
        .accessibilityIdentifier("official.filter")
        .cyHaptic(.selection, trigger: bucket)
    }

    private static func bucketIcon(_ value: OfficialEventBucket) -> String {
        switch value {
        case .live: return "flame.fill"
        case .upcoming: return "calendar"
        case .ended: return "checkmark.circle"
        case .mine: return "person"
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
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                summaryHeader(page: page, visible: visible)
                if page.phase == .empty {
                    CYGroupedSectionCard {
                        // R7-PC-C3-3 (MP list/index.js EMPTY_COPY): one title line per tab, no second line; the search keeps its hint.
                        emptyState(LocalizedStringKey(query.emptyTitleKey),
                                   systemImage: bucket == .upcoming && !query.isSearching ? "clock" : "sparkles",
                                   detail: query.isSearching ? LocalizedStringKey(query.emptyDetailKey) : nil)
                            .modifier(OfficialEmptyClearSearch(enabled: query.isSearching, keyword: $keyword))
                    }
                }
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, event in
                    NavigationLink {
                        OfficialEventDetailView(id: event.id, reader: reader, actions: actions, onLogin: onLogin, topicLinks: topicLinks)
                            .cyHeroDestination(event.id, in: hero)
                    } label: {
                        OfficialEventPhotoCard(event: event, index: index, offline: reader.isOfflineExample)
                            .cyHeroSource(event.id, in: hero, cornerRadius: CYDS.Radius.card)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("official.event.\(event.id)")
                    // The cards rise in once per session; a tab or search change and paging do not replay it.
                    .cyPageArrival("official.events", index: index)
                }
                if reader.isOfflineExample {
                    CYGroupedSectionCard {
                        OfficialReadOnlyNotice(offline: true)
                    }
                }
            }
            .padding(.top, CYDS.Space.x2)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .cyDomainScreen(.player)
    }

    private func summaryHeader(page: OfficialActivityListPage, visible: [OfficialEvent]) -> some View {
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
        }
        .cyText(.meta)
        .foregroundStyle(CYDS.Tone.text2)
        .padding(.horizontal, CYDS.Space.pageX)
        .accessibilityIdentifier("officialList.summary")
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

/// Progressive-blur `CYPhotoCard` for official event feed rows (MP `pages/activity/list/index.wxml` `oe-card`).
private struct OfficialEventPhotoCard: View {
    let event: OfficialEvent
    var index: Int = 0
    var offline: Bool = false

    var body: some View {
        CYPhotoCard(aspectRatio: 4.0 / 3.0) {
            coverArtwork
        } caption: {
            titleRow
            if let subtitle = event.subtitle, !subtitle.isEmpty {
                Text(verbatim: subtitle)
                    .cyText(.meta)
                    .opacity(0.85)
                    .lineLimit(2)
            }
            if event.recruitmentBlocked == true {
                recruitmentGapRow
            }
            metaRow
            if event.collectivePercentShown {
                collectiveRow
            }
        }
    }

    @ViewBuilder private var coverArtwork: some View {
        if !offline, let cover = event.coverImage, !cover.isEmpty {
            CYCachedAsyncImage(cover, role: .cover)
        } else {
            (index.isMultiple(of: 2) ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover)
                .resizable()
                .scaledToFill()
        }
    }

    private var titleRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
            if event.title.isEmpty {
                Text("official.untitled")
                    .cyText(.cardTitle)
                    .lineLimit(2)
            } else {
                Text(verbatim: event.title)
                    .cyText(.cardTitle)
                    .lineLimit(2)
            }
            Spacer(minLength: CYDS.Space.x2)
            if event.status != 0 {
                OfficialEventStatusLabel(status: event.status, key: event.statusKey)
                    .cyText(.caption)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, CYDS.Space.x1)
                    .cyGlass(in: Capsule())
            }
        }
    }

    private var recruitmentGapRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label("official.informationIncomplete", systemImage: "exclamationmark.triangle")
                .cyText(.caption, weight: .semibold)
            if let reason = event.recruitmentWarningReason {
                Text(verbatim: reason).cyText(.caption)
            } else {
                Text("official.informationReasonUnknown").cyText(.caption)
            }
        }
        .foregroundStyle(CYColor.warningText)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var metaRow: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            if let countdown = event.countdown(now: Date()) {
                OfficialCountdownText(value: countdown, target: event.countdownTarget)
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYColor.warningText)
            }
            HStack(spacing: CYDS.Space.x2) {
                if let city = event.city, !city.isEmpty {
                    Label { Text(verbatim: city) } icon: { Image(systemName: "mappin").accessibilityHidden(true) }
                }
                if let participants = event.participants {
                    Text("official.card.participants \(participants)")
                } else {
                    Text("official.card.participantsUnknown")
                }
            }
            .cyText(.meta)
            .opacity(0.85)
        }
    }

    @ViewBuilder private var collectiveRow: some View {
        if let percent = event.collective?.percent {
            let clamped = min(100, max(0, percent))
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                ProgressView(value: Double(clamped), total: 100)
                    .tint(Color.white)
                    .accessibilityHidden(true)
                Text("official.card.collective \(clamped)")
                    .cyText(.caption)
                    .opacity(0.85)
            }
        } else {
            Text("official.card.collectiveUnknown")
                .cyText(.caption)
                .opacity(0.85)
        }
    }
}
