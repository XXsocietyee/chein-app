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
                // pages/activity/list/index.wxml: the nav bar is the title only. 我发布的 stays
                // reachable while the list is loading or failed; 邀约 waits until that load settles.
                if canPublish && publisherScope == reader.scope && !listLoaded {
                    HStack {
                        Spacer(minLength: 0)
                        publishedLink
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                }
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

    /// pages/activity/list/index.wxml `oe-manage-link`: 我发布的, with the source arrow.
    private var publishedLink: some View {
        NavigationLink { OfficialPublishedView(reader: reader, actions: actions, onLogin: onLogin) } label: {
            HStack(spacing: 2) {
                Text("official.publishedLink")
                Image(systemName: "chevron.right").font(.caption).accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .accessibilityIdentifier("official.publishedLink")
    }
    /// pages/activity/list/index.wxml `oe-inbox-link`: 邀约, only once the list has loaded without error.
    private var inboxLink: some View {
        NavigationLink { OfficialInboxView(reader: reader, actions: actions, publisher: canPublish && publisherScope == reader.scope, onLogin: onLogin) } label: {
            HStack(spacing: 2) {
                Text("official.inboxLink")
                Image(systemName: "chevron.right").font(.caption).accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .accessibilityIdentifier("official.inboxLink")
    }
    private func eventList(_ rows: [OfficialEvent]) -> some View {
        // pages/activity/list/index: the page model owns summary count, empty, and publish-link facts.
        let page = OfficialActivityListCoordinator.project(query: query, list: .success(rows),
                                                          canPublish: canPublish && publisherScope == reader.scope)
        let visible = page.visible
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            summaryHeader(page: page, visible: visible)
            ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                if page.phase == .empty {
                    CYGroupedSectionCard {
                        // pages/activity/list/index.js EMPTY_COPY: one title; search keeps its hint; no second action.
                        emptyState(LocalizedStringKey(query.emptyTitleKey),
                                   systemImage: bucket == .upcoming && !query.isSearching ? "clock" : "sparkles",
                                   detail: query.isSearching ? LocalizedStringKey(query.emptyDetailKey) : nil)
                    }
                }
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, event in
                    NavigationLink {
                        OfficialEventDetailView(id: event.id, reader: reader, actions: actions, onLogin: onLogin, topicLinks: topicLinks)
                            .cyHeroDestination(event.id, in: hero)
                    } label: {
                        OfficialEventPhotoCard(event: event, offline: reader.isOfflineExample)
                            .cyHeroSource(event.id, in: hero, cornerRadius: CYDS.Radius.card)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("official.event.\(event.id)")
                    // The cards rise in once per session; a tab or search change and paging do not replay it.
                    .cyPageArrival("official-events", index: index)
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
        }
        .background(CYDS.Tone.bg)
        .cyDomainScreen(.player)
    }

    private func summaryHeader(page: OfficialActivityListPage, visible: [OfficialEvent]) -> some View {
        // pages/activity/list/index.wxml:22-28. Summary text only when the list has rows (`events.length ? summary : ''`).
        // 我发布的 whenever this account can publish; 邀约 because this row is the loaded list.
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x3) {
            Group {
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
                }
            }
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.text2)
            .accessibilityIdentifier("officialList.summary")
            Spacer(minLength: 0)
            if canPublish && publisherScope == reader.scope { publishedLink }
            inboxLink
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }
    /// pages/activity/list/index.js EMPTY_COPY: the empty state is a title, plus the search hint when a keyword is set.
    /// pp1: the shared Liquid Dark empty state (glyph + title + hint, no action — MP cy-empty has no cta here).
    private func emptyState(_ title: LocalizedStringKey, systemImage: String, detail: LocalizedStringKey?) -> some View {
        CYEmptyState(systemImage: systemImage, title, detail: detail)
            .accessibilityIdentifier("official.list.empty")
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
            // pages/activity/list/index.wxml cover-error: route art, aspect-fit, no “封面暂不可用” caption.
            E1CoverArt(seed: event.title, imageURL: nil, debugLabel: false, symbolPoint: nil,
                       fallbackImage: MPAsset.BannerCover.coverRoute, fallbackFills: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("pp1.official.card.noCover \(event.title)"))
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

    /// pages/activity/list/index.js `timeText` plus one fact line: time · city · N 人参与 / —参与.
    private var metaRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            timePiece
            if let city = event.city, !city.isEmpty {
                Text(verbatim: " · \(city)")
            }
            Text(verbatim: " · ")
            if let participants = event.participants {
                Text("official.card.participants \(participants)")
            } else {
                Text("official.card.participantsUnknown")
            }
        }
        .cyText(.meta)
        .foregroundStyle(CYDS.Tone.onMedia2)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var timePiece: some View {
        if let countdown = event.countdown(now: Date()) {
            countdownText(countdown)
                .foregroundStyle(CYColor.warningText)
        } else if let status = event.status, status >= 5 {
            Text("official.status.ended")
        } else if event.statusKey == "official.status.unknown" {
            // status 0 and any unmapped status: activityStatusText is empty, so the card paints "—".
            Text(verbatim: "—")
        } else {
            Text(LocalizedStringKey(event.statusKey))
        }
    }

    private func countdownText(_ value: OfficialEventCountdown) -> Text {
        switch value {
        case .startsIn(let span): return countdownSpan("official.countdown.start", span)
        case .endsIn(let span): return countdownSpan("official.countdown.end", span)
        case .startingSoon: return Text("official.countdown.startingSoon")
        case .endingSoon: return Text("official.countdown.endingSoon")
        }
    }

    private func countdownSpan(_ key: LocalizedStringKey, _ span: OfficialCountdownSpan) -> Text {
        let amount: Text
        switch span {
        case .days(let n): amount = Text("official.countdown.days \(n)")
        case .hours(let n): amount = Text("official.countdown.hours \(n)")
        case .minutes(let n): amount = Text("official.countdown.minutes \(n)")
        case .unknown: amount = Text(verbatim: "—")
        }
        return Text(key) + Text(verbatim: " ") + amount
    }

    @ViewBuilder private var collectiveRow: some View {
        if let percent = event.collective?.percent {
            let clamped = min(100, max(0, percent))
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                ProgressView(value: Double(clamped), total: 100)
                    .tint(CYDS.Tone.onMedia)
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
