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
            VStack(spacing: 0) {
                // Source order: search (hidden on "mine"), the text filter pills, then the summary row.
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
                    // MP `.oe-row-links` margin-right: -space-2 (the link's own hit padding meets the page edge).
                    .padding(.trailing, -CYDS.Space.x2)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.bottom, CYDS.Space.x1)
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
            // MP `cy-nav-bar title="官方活动"`: a centred inline title over the flat page, no large title.
            .appNavigationTitle("official.title")
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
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

    /// MP `cy-tabs variant="chip"` filter rail (`.oe-tabs` padding space-3 / space-2): text-only pills,
    /// `--cy-color-bg-elevated` idle and the inverted primary fill when selected.
    private var filterChipRail: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(OfficialEventBucket.allCases) { value in
                    OfficialEventsFilterPill(titleKey: LocalizedStringKey(value.tabTitleKey), isSelected: bucket == value) {
                        bucket = value
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
        .padding(.top, CYDS.Space.x3)
        .padding(.bottom, CYDS.Space.x2)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("official.filter"))
        .accessibilityIdentifier("official.filter")
        .cyHaptic(.selection, trigger: bucket)
    }

    /// pages/activity/list/index.wxml `oe-manage-link`: 我发布的, with the source arrow.
    private var publishedLink: some View {
        NavigationLink { OfficialPublishedView(reader: reader, actions: actions, onLogin: onLogin) } label: {
            // MP `.oe-manage-link`: caption text-primary + arrow, hit area at least 44 x 44 pt.
            HStack(spacing: CYDS.Space.x1) {
                Text("official.publishedLink")
                Image(systemName: "chevron.right").accessibilityHidden(true)
            }
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, CYDS.Space.x2)
            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("official.publishedLink")
    }
    /// pages/activity/list/index.wxml `oe-inbox-link`: 邀约, only once the list has loaded without error.
    private var inboxLink: some View {
        NavigationLink { OfficialInboxView(reader: reader, actions: actions, publisher: canPublish && publisherScope == reader.scope, onLogin: onLogin) } label: {
            // MP `.oe-inbox-link`: caption text-primary + arrow, hit area at least 44 x 44 pt.
            HStack(spacing: CYDS.Space.x1) {
                Text("official.inboxLink")
                Image(systemName: "chevron.right").accessibilityHidden(true)
            }
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, CYDS.Space.x2)
            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("official.inboxLink")
    }
    private func eventList(_ rows: [OfficialEvent]) -> some View {
        // pages/activity/list/index: the page model owns summary count, empty, and publish-link facts.
        let page = OfficialActivityListCoordinator.project(query: query, list: .success(rows),
                                                          canPublish: canPublish && publisherScope == reader.scope)
        let visible = page.visible
        return VStack(alignment: .leading, spacing: 0) {
            summaryHeader(page: page, visible: visible)
                .padding(.bottom, CYDS.Space.x1)
            ScrollView {
            // MP `.oe-list` padding space-2 page-x; `.oe-card` margin-bottom space-3.
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x3) {
                if page.phase == .empty {
                    // pages/activity/list/index.js EMPTY_COPY: one title; search keeps its hint; no second action.
                    // MP `cy-empty fill size="lg"`: centred on the page, no card around it.
                    emptyState(LocalizedStringKey(query.emptyTitleKey),
                               systemImage: bucket == .upcoming && !query.isSearching ? "clock" : "sparkles",
                               detail: query.isSearching ? LocalizedStringKey(query.emptyDetailKey) : nil)
                        .frame(maxWidth: .infinity)
                        .padding(.top, CYDS.Space.x8)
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
        // MP `.oe-summary-row`: centred row, caption tertiary summary, links grouped at the trailing edge.
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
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
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text3)
            .accessibilityIdentifier("officialList.summary")
            Spacer(minLength: 0)
            HStack(spacing: CYDS.Space.x1) {
                if canPublish && publisherScope == reader.scope { publishedLink }
                inboxLink
            }
            .padding(.trailing, -CYDS.Space.x2)
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }
    /// pages/activity/list/index.js EMPTY_COPY: the empty state is a title, plus the search hint when a keyword is set.
    /// pp1: the shared Liquid Dark empty state (glyph + title + hint, no action — MP cy-empty has no cta here).
    private func emptyState(_ title: LocalizedStringKey, systemImage: String, detail: LocalizedStringKey?) -> some View {
        CYEmptyState(systemImage: systemImage, title, detail: detail)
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

/// MP `cy-tabs variant="chip"` item: 14 rpx x `--cy-space-3-5` padding, `--cy-type-label`, a pill on
/// `--cy-color-bg-elevated`; selected = `--cy-color-action-primary-bg/fg` at weight 500. The hit area is 44 pt tall.
private struct OfficialEventsFilterPill: View {
    let titleKey: LocalizedStringKey
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Text(titleKey)
                .cyText(.meta, weight: isSelected ? .medium : .regular)
                .foregroundStyle(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                .padding(.horizontal, vfOfficialListRpx(28))
                .padding(.vertical, vfOfficialListRpx(14))
                .background(isSelected ? CYDS.Tone.accent : CYDS.Tone.card, in: Capsule())
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .animation(reduceMotion ? nil : CYMotion.snappy, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// MP `pages/activity/list/index` uses rpx literals where no token exists: rpx -> pt on the 375 pt design width.
fileprivate func vfOfficialListRpx(_ value: CGFloat) -> CGFloat { value * 0.5 }

/// MP `pages/activity/list/index.wxml` `oe-card` (`cy-card cy-card--media`): a 4:3 cover on top, then the body
/// (`.oe-body` padding space-3) on the `--cy-comp-card-bg` card, `--cy-comp-card-radius`, no overlay caption.
private struct OfficialEventPhotoCard: View {
    let event: OfficialEvent
    var offline: Bool = false
    @Environment(\.cyPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.oe-cover`: padding-top 75% on `--cy-color-bg-surface-subtle`, background-size cover.
            Color.clear
                .aspectRatio(4.0 / 3.0, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .overlay { coverArtwork }
                .background(palette.bgSurfaceSubtle)
                .clipped()
            VStack(alignment: .leading, spacing: 0) {
                titleRow
                if let subtitle = event.subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CYDS.Space.x1)
                }
                if event.recruitmentBlocked == true {
                    recruitmentGapRow
                        .padding(.top, CYDS.Space.x1)
                }
                metaRow
                    .padding(.top, CYDS.Space.x2)
                if event.collectivePercentShown {
                    collectiveRow
                        .padding(.top, CYDS.Space.x2)
                }
            }
            .padding(CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(CYDS.Tone.card)
        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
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

    /// `.oe-title-row`: `--cy-type-card-title` 700 title, then the `cy-badge type="status"` capsule
    /// (activity-status.js: 报名中 info, 进行中 success, the rest neutral; play icon while live).
    private var titleRow: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            Group {
                if event.title.isEmpty {
                    Text("official.untitled")
                } else {
                    Text(verbatim: event.title)
                }
            }
            .cyText(.cardTitle, weight: .bold)
            .foregroundStyle(CYDS.Tone.text)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if event.status != 0 {
                CYStatusChip(LocalizedStringKey(event.statusKey), tone: Self.statusTone(event.status),
                             systemImage: OfficialEventStatusStyle.symbol(event.status))
                    .singleLine()
            }
        }
    }

    private static func statusTone(_ status: Int?) -> CYStatusTone {
        switch status {
        case 2: return .info
        case 3: return .success
        default: return .neutral
        }
    }

    /// `.oe-gap`: label 700 then the reason, wrapping inline, `--cy-type-label` in the warning colour.
    private var recruitmentGapRow: some View {
        let reason: Text = event.recruitmentWarningReason.map { Text(verbatim: $0) } ?? Text("official.informationReasonUnknown")
        return (Text("official.informationIncomplete").bold() + Text(verbatim: " ") + reason)
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.warning)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// pages/activity/list/index.js `timeText` plus one fact line: time · city · N 人参与 / —参与.
    /// `.oe-meta`: `.oe-time` warning 600, `.oe-fact` tertiary, `--cy-type-label`.
    private var metaRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            timePiece
                .foregroundStyle(CYDS.Tone.warning)
                .fontWeight(.semibold)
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
        .foregroundStyle(CYDS.Tone.text3)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var timePiece: some View {
        if let countdown = event.countdown(now: Date()) {
            countdownText(countdown)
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
            // `.oe-collective`: a `--cy-space-1-5` pill track on `--cy-color-border-subtle`, text-primary fill.
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Capsule()
                    .fill(CYDS.Tone.hairline)
                    .frame(height: vfOfficialListRpx(12))
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule()
                                .fill(CYDS.Tone.text)
                                .frame(width: proxy.size.width * CGFloat(clamped) / 100)
                        }
                    }
                    .clipShape(Capsule())
                    .accessibilityHidden(true)
                Text("official.card.collective \(clamped)")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text)
            }
        } else {
            Text("official.card.collectiveUnknown")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text)
        }
    }
}
