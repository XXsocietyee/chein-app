import SwiftUI

/// Leading 56×56 cover thumbnail for official invite/event/broadcast cards (remote cover with bundled MPAsset.BannerCover fallback).
private struct OfficialCoverThumb: View {
    let urlString: String?
    let seed: String
    let fallbackIndex: Int

    private static let fallbacks: [Image] = [
        MPAsset.BannerCover.event,
        MPAsset.BannerCover.homeBanner2,
        MPAsset.BannerCover.homeBannerClub,
        MPAsset.BannerCover.homeBannerFriends,
        MPAsset.BannerCover.feNight,
        MPAsset.BannerCover.homeBannerMerchant
    ]

    private var coverURL: URL? { QuestifyCardArtwork.safeURL(urlString) }
    private var fallbackImage: Image {
        if let matched = TemplateShelfArt.topicCover(seed) ?? TemplateShelfArt.gameCover(seed) {
            return matched
        }
        let hash = seed.utf8.reduce(fallbackIndex) { $0 &+ Int($1) }
        return Self.fallbacks[abs(hash) % Self.fallbacks.count]
    }

    var body: some View {
        Group {
            if let coverURL {
                CYAsyncImage(url: coverURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        fallbackImage.resizable().scaledToFill()
                    }
                }
            } else {
                fallbackImage.resizable().scaledToFill()
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.control, style: .continuous))
        .accessibilityHidden(true)
    }
}

@MainActor struct OfficialInboxView: View {
    let reader: any OfficialEventReading
    var actions: OfficialActionCoordinator? = nil
    var publisher = false
    var onLogin: (() -> Void)? = nil
    @Environment(\.locale) private var locale
    /// Source official-inbox load failure: "邀约没有加载出来" above the retryable issue.
    nonisolated static func issueCopy(_ error: Error) -> OfficialIssueCopy? {
        guard case .failed = OfficialScreenIssue(error) else { return nil }
        return OfficialIssueCopy(title: "official.w206.inbox.failed.title", detail: "official.w206.inbox.failed.detail",
                                 identifier: "official.inbox" + ".failed")
    }
    var body: some View {
        OfficialReadScreen(reader: reader, isPrivate: true, requestID: "inbox", onLogin: onLogin,
                           issueCopy: OfficialInboxView.issueCopy, refreshingLabel: "mpr3.official.inbox.refreshing",
                           load: { try await reader.partyInbox() }) { rows in
            // pages/activity/official-inbox/index: a path this repo does not mark live stays hidden.
            if let page = OfficialInboxPageModel.state(loading: false, failed: false, rows: rows) {
            List {
                // PC-C-5-3: the current MP inbox has only the page title (drawn by the bar); the stale oi-hero preamble is gone.
                if page == .empty {
                    ContentUnavailableView("official.inbox.empty", systemImage: "tray")
                        .accessibilityIdentifier("official.inbox" + ".empty").listRowBackground(Color.clear)
                }
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    // R7-PC-C5-3 (MP official-inbox/index.wxml:14-32): one card per invite, its buttons inside it;
                    // the invite title is plain text, not a tappable-looking row.
                    Section {
                    HStack(alignment: .top, spacing: CYDS.Space.x3) {
                        OfficialCoverThumb(urlString: nil, seed: row.eventTitle ?? row.title, fallbackIndex: index)
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            // Row 1: Title + status on one baseline (stacks at narrow/AX widths).
                            ViewThatFits(in: .horizontal) {
                                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                                    inviteTitle(row)
                                    Spacer(minLength: CYDS.Space.x2)
                                    inviteStatus(row)
                                }
                                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                    inviteTitle(row)
                                    inviteStatus(row)
                                }
                            }
                            // Row 2: Concise location / role / window meta.
                            inviteMetaLine(row)
                            // Row 3: Concise summary (max 2 lines), paused warning if applicable.
                            if row.isPaused {
                                Text("official.inbox.paused")
                                    .cyText(.caption)
                                    .foregroundStyle(CYColor.warningText)
                                    .lineLimit(1)
                            } else if let summary = row.responsibilitySummary, !summary.isEmpty {
                                Text(verbatim: summary)
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text3)
                                    .lineLimit(2)
                            } else {
                                Text(LocalizedStringKey(row.scopeKey))
                                    .cyText(.caption)
                                    .foregroundStyle(CYDS.Tone.text3)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine).accessibilityIdentifier("official.invite.\(row.id)")
                    if let actions { OfficialInviteResponseActions(coordinator: actions, invite: row, publisher: publisher, embedded: true) }
                    }
                }
                Section { OfficialReadOnlyNotice(offline: reader.isOfflineExample) }
            }.listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg)
            .themeDomain(.player)
            .accessibilityIdentifier("official.inbox.content")
            }
        }
        .appNavigationTitle("official.inbox.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
    }
    /// Event title (未命名官方活动 when blank).
    private func inviteTitle(_ row: OfficialPartyInvite) -> some View {
        Group {
            if let title = row.eventTitle, !title.isEmpty { Text(verbatim: title) }
            else { Text("official.privateParity.published.untitledEvent") }
        }
        .cyText(.cardTitle)
        .foregroundStyle(CYDS.Tone.text)
        .lineLimit(1)
        .accessibilityAddTraits(.isHeader)
    }
    /// Concise time / location / role meta line.
    @ViewBuilder private func inviteMetaLine(_ row: OfficialPartyInvite) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Group {
                if row.roleKey != nil { cityText(row) + Text(verbatim: " · ") + roleText(row) }
                else { cityText(row) }
            }
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.text2)
            .lineLimit(1)
            if let facts = row.windowFacts {
                OfficialPrivateFactsText.window(facts.window)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .lineLimit(1)
                    .accessibilityLabel(OfficialPrivateFactsText.spokenWindow(facts.window))
            }
        }
    }
    /// MP oi-status: 待你确认 / 已接受 / 履约中 / 状态待确认.
    private func inviteStatus(_ row: OfficialPartyInvite) -> some View {
        CYStatusChip(
            LocalizedStringKey(row.sourceStatusKey),
            tone: row.status == "INVITED" ? .info : (row.status == "ACTIVE" ? .success : .neutral),
            isSelected: row.status == "INVITED"
        )
        .singleLine()
    }
    private func cityText(_ row: OfficialPartyInvite) -> Text {
        // A null city is a nationwide event in the source, not a missing value.
        if let city = row.city, !city.isEmpty { return Text(verbatim: city) }
        return Text("official.inbox.nationwide")
    }
    private func roleText(_ row: OfficialPartyInvite) -> Text {
        if let key = row.roleKey { return Text(LocalizedStringKey(key)) }
        if let role = row.role, !role.isEmpty { return Text(verbatim: role) }
        return Text("official.inbox.role.unknown")
    }
}
@MainActor struct OfficialPublishedView: View {
    let reader: any OfficialEventReading
    var actions: OfficialActionCoordinator? = nil
    var onLogin: (() -> Void)? = nil
    var body: some View {
        OfficialReadScreen(reader: reader, isPrivate: true, requestID: "published", onLogin: onLogin,
                           issueLabel: { $0 == .failed ? "official.published.loadFailed" : nil },
                           refreshingLabel: "mpr3.official.published.refreshing",
                           load: { try await reader.myPublished() }) { value in
            List {
                // R7-PC-C6-1 MP-first: the MP has no 发起 / 官方通知 editor here (pages/activity/list/index.wxml:77-80,
                // ruling 2026-09-03: official events are uploaded from the Web admin), so 我发布的 is read-only.
                // Source official-mine always shows both sections with counts and per-section empty copy.
                let events = OfficialEventFilter.visible(value.events, bucket: .mine)
                let broadcasts = value.broadcasts.filter { $0.id > 0 }
                Section {
                    if events.isEmpty { emptyRow("official.published.eventsEmpty") }
                    ForEach(events) { event in
                        // Source official-mine row: cover thumb + title + publisher-view status badge, then city.
                        NavigationLink { OfficialEventDetailView(id: event.id, reader: reader, actions: actions, onLogin: onLogin) } label: { publishedEventRow(event) }
                            .accessibilityIdentifier("official.published.event.\(event.id)")
                        // MP om-organizer: every v2 row offers 主办控制台 · 发布 / 暂停 / 恢复; the console's own
                        // publish-check decides whether this account may manage it.
                        if event.isV2, let access = actions?.organizer, access.enabled {
                            NavigationLink {
                                OfficialOrganizerConsoleView(eventID: event.id, access: access)
                            } label: {
                                Label("activityR3.official.mine.organizerEntry", systemImage: "slider.horizontal.3")
                                    .cyText(.meta)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .frame(minHeight: 44)
                            }
                            .accessibilityIdentifier("official.published.organizer.\(event.id)")
                        }
                    }
                } header: { Text("official.published.eventsHeader \(events.count)") }
                Section {
                    // R9-PC-C6-1: MP cy-empty title only (pages/activity/official-mine/index.wxml:23).
                    if broadcasts.isEmpty { emptyRow("official.published.broadcastsEmpty") }
                        ForEach(Array(broadcasts.enumerated()), id: \.offset) { index, broadcast in
                            if broadcast.id > 0 {
                                // R7-PC-C6-3 (MP official-mine/index.wxml:25-29): tapping the card reads its 复盘 in place.
                                OfficialBroadcastInlineStatsRow(id: broadcast.id, reader: reader) {
                                    // MP om-card: leading thumb + title + status, "mode · 发给 audience · city", then reach.
                                    HStack(alignment: .top, spacing: CYDS.Space.x3) {
                                        OfficialCoverThumb(urlString: nil, seed: broadcast.title, fallbackIndex: index + 2)
                                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                            titleWithStatus {
                                                if broadcast.title.isEmpty { Text("activityR3.official.mine.untitledBroadcast") }
                                                else { Text(verbatim: broadcast.title) }
                                            } status: {
                                                Text(OfficialPrivateFactsText.broadcastStatusKey(broadcast.facts?.status ?? .unknown))
                                            }
                                            if let facts = broadcast.facts {
                                                OfficialPrivateFactsText.broadcastLine(facts)
                                                    .cyText(.meta)
                                                    .foregroundStyle(CYDS.Tone.text2)
                                                    .lineLimit(1)
                                            }
                                            if let reach = broadcast.reach {
                                                Text("official.published.reach \(reach)")
                                                    .cyText(.caption)
                                                    .foregroundStyle(CYDS.Tone.text3)
                                                    .monospacedDigit()
                                                    .lineLimit(1)
                                            } else {
                                                Text("official.published.reachUnknown")
                                                    .cyText(.caption)
                                                    .foregroundStyle(CYDS.Tone.text3)
                                                    .lineLimit(1)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }.accessibilityIdentifier("official.broadcast.\(broadcast.id)")
                            }
                        }
                } header: { Text("official.published.broadcastsHeader \(broadcasts.count)") }
                Section { OfficialReadOnlyNotice(offline: reader.isOfflineExample) }
            }.listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg)
            .themeDomain(.player)
            .accessibilityIdentifier("official.published.content")
        }
        .appNavigationTitle("official.published.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
    }
    private func publishedEventRow(_ event: OfficialEvent) -> some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            OfficialCoverThumb(
                urlString: reader.isOfflineExample ? nil : event.coverImage,
                seed: event.title,
                fallbackIndex: event.id
            )
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                // Row 1: title with the publisher-view status badge beside it.
                titleWithStatus {
                    if let title = OfficialPublishedPresentation.nonBlank(event.title) {
                        Text(verbatim: title).foregroundStyle(CYDS.Tone.text)
                    } else {
                        Text("official.privateParity.published.untitledEvent").foregroundStyle(CYDS.Tone.text)
                    }
                } status: {
                    OfficialEventStatusLabel(status: event.status, key: OfficialPublishedPresentation.ownerStatusKey(event.status))
                        .accessibilityIdentifier("official.published.eventStatus.\(event.id)")
                }
                // Row 2: city, then " · category" only when the server sent one.
                let city = OfficialPublishedPresentation.nonBlank(event.city).map { Text(verbatim: $0) } ?? Text(verbatim: "—")
                Group {
                    if OfficialPublishedPresentation.nonBlank(event.category) != nil {
                        city + Text(verbatim: " · ") + Text(LocalizedStringKey(event.categoryKey))
                    } else {
                        city
                    }
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(1)
                .accessibilityLabel(publishedEventSourceSpoken(event))
                // Row 3: optional concise subtitle.
                if let subtitle = OfficialPublishedPresentation.nonBlank(event.subtitle) {
                    Text(verbatim: subtitle)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    /// VoiceOver for the source sub line: a missing city is spoken "Unknown" / "未知", not "dash".
    private func publishedEventSourceSpoken(_ event: OfficialEvent) -> Text {
        let city: Text
        if let name = OfficialPublishedPresentation.nonBlank(event.city) { city = Text(verbatim: name) }
        else { city = Text("growth.unknownValue") }
        if OfficialPublishedPresentation.nonBlank(event.category) == nil { return city }
        return city + Text(verbatim: ", ") + Text(LocalizedStringKey(event.categoryKey))
    }
    /// MP om-row: a headline title and its status badge on one row; stacked when a long title or English copy
    /// doesn't fit.
    private func titleWithStatus<Title: View, Status: View>(@ViewBuilder _ title: () -> Title,
                                                            @ViewBuilder status: () -> Status) -> some View {
        let titleView = title().cyText(.cardTitle).lineLimit(1)
        let statusView = status().cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text2).lineLimit(1)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                titleView
                Spacer(minLength: CYDS.Space.x2)
                statusView
            }
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                titleView
                statusView
            }
        }
    }
    /// Mini-program `cy-empty` with a title only.
    private func emptyRow(_ title: LocalizedStringKey, _ detail: LocalizedStringKey? = nil) -> some View {
        // Mini-program `cy-empty` (title, optional sub): a plain secondary row, as Settings shows an empty list.
        VStack(alignment: .leading, spacing: 2) {
            Text(title).cyText(.body).foregroundStyle(CYDS.Tone.text2)
            if let detail { Text(detail).cyText(.meta).foregroundStyle(CYDS.Tone.text3) }
        }.accessibilityElement(children: .combine)
    }
}
@MainActor struct OfficialBroadcastStatsView: View {
    let id: Int
    let reader: any OfficialEventReading
    var onLogin: (() -> Void)? = nil
    @State private var reload = 0
    @Environment(\.locale) private var locale
    var body: some View {
        OfficialReadScreen(reader: reader, isPrivate: true, requestID: "stats.\(id).\(reload)", onLogin: onLogin, load: { try await reader.broadcastStats(id: id) }) { stats in
            List {
                if let line = stats.presentedSummaryLine(locale: locale) {
                    Text(verbatim: line).font(.body).accessibilityIdentifier("official.broadcast.summary")
                } else if stats.canRecoverInapp {
                    Text(verbatim: OfficialReadCopy.recoverableDelivery(locale: locale))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("official.broadcast." + "recoverable")
                }
                // R7-PC-C6-3: only the stats the page can name; an unknown key is never printed raw.
                let known = stats.rows.filter { OfficialBroadcastStatsText.knownIDs.contains($0.id) }
                if known.isEmpty && stats.presentedSummaryLine(locale: locale) == nil && !stats.canRecoverInapp { Text("official.emptyStats") }
                ForEach(known) { row in
                    LabeledContent {
                        switch row.value {
                        case .text(let value): Text(verbatim: value)
                        case .number(let value): Text(verbatim: NSDecimalNumber(decimal: value).stringValue)
                        case .flag(let value): Text(value ? "official.yes" : "official.no")
                        case .unsupported: EmptyView()
                        }
                    } label: {
                        switch row.id {
                        case "reach", "reached": Text("official.reach")
                        case "read", "reads": Text("official.reads")
                        case "click", "clicks", "clicked": Text("official.clicks")
                        default: EmptyView()
                        }
                    }
                }
                Section { OfficialReadOnlyNotice(offline: reader.isOfflineExample) }
            }.accessibilityIdentifier("official.stats.content")
        }
        .appNavigationTitle("official.stats").navigationBarTitleDisplayMode(.inline)
    }
}

/// MP official-mine `broadcastStatsText`: 站内触达 N 人 · 点击 M 人, from `reached` / `clicked`.
enum OfficialBroadcastStatsText {
    static let knownIDs: Set<String> = ["reach", "reached", "read", "reads", "click", "clicks", "clicked"]
    static func counts(_ stats: OfficialBroadcastStats) -> (reached: String, clicked: String)? {
        func count(_ key: String) -> String? {
            guard let row = stats.rows.first(where: { $0.id == key }), case .number(let value) = row.value,
                  value >= 0, value == value.officialWholeRounded() else { return nil }
            return NSDecimalNumber(decimal: value).stringValue
        }
        guard let reached = count("reached"), let clicked = count("clicked") else { return nil }
        return (reached, clicked)
    }
}
private extension Decimal {
    func officialWholeRounded() -> Decimal {
        var source = self, result = Decimal()
        NSDecimalRound(&result, &source, 0, .plain)
        return result
    }
}

/// R7-PC-C6-3: one 我发的通知 card. A tap reads `GET /api/official/broadcast/{id}/stats` and shows the line
/// inside the card (MP `_statsText`); a failure says so with 点一下重试 and the next tap reads again.
@MainActor struct OfficialBroadcastInlineStatsRow<Content: View>: View {
    let id: Int
    let reader: any OfficialEventReading
    @ViewBuilder let label: () -> Content
    private enum Phase: Equatable { case idle, loading, loaded(OfficialBroadcastStats), failed(String?) }
    @State private var phase: Phase = .idle
    @State private var confirmsRecover = false
    @State private var recovering = false
    @State private var recoverError: String?
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { load() } label: {
                VStack(alignment: .leading, spacing: 4) {
                    label()
                    switch phase {
                    case .idle: EmptyView()
                    case .loading:
                        Text("official.published.statsLoading").font(.caption).foregroundStyle(.secondary)
                    case .loaded(let stats):
                        if let line = stats.presentedSummaryLine(locale: locale) {
                            Text(verbatim: line).font(.caption).foregroundStyle(.secondary)
                                .accessibilityIdentifier("official.broadcast.summary")
                        } else if let counts = OfficialBroadcastStatsText.counts(stats) {
                            Text("official.published.statsLine \(counts.reached) \(counts.clicked)").font(.caption).monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    case .failed(let note):
                        Text(verbatim: OfficialBroadcastStats.failureLine(serverMessage: note, locale: locale))
                            .font(.caption)
                            .foregroundStyle(CYColor.dangerText)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(phase == .loading)
            .accessibilityHint(Text("official.published.statsHint"))
            // R10-PC-C6-2: MP official-mine/index.wxml:30 `安全恢复原投递` when the stats say `canRecoverInapp`.
            if case .loaded(let stats) = phase, stats.canRecoverInapp {
                Button("official.broadcast.recover") { confirmsRecover = true }
                    .buttonStyle(.cy(.secondary))
                    .disabled(recovering)
                    .accessibilityIdentifier("official.broadcast.recover")
            }
            if let recoverError {
                // MP wave2 0701a18d (official-mine wxml:31): title 这次恢复没有完成, reason underneath.
                VStack(alignment: .leading, spacing: 2) {
                    Text("official.broadcast.recoverFailed").font(.caption.weight(.semibold))
                    Text(verbatim: recoverError).font(.caption)
                }
                .foregroundStyle(CYColor.dangerText)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("official.broadcast." + "recoverError")
            }
        }
        .confirmationDialog(Text("official.broadcast.recover"), isPresented: $confirmsRecover, titleVisibility: .visible) {
            Button("official.broadcast.recover.confirm") { recover() }
        } message: {
            Text("official.broadcast.recover.message")
        }
    }
    /// MP index.js:181-197: one request per broadcast at a time; a refusal says why, then the stats are read again.
    private func recover() {
        guard !recovering else { return }
        recovering = true; recoverError = nil
        let scope = reader.scope
        Task {
            defer { recovering = false }
            do {
                try await reader.recoverBroadcast(id: String(id))
            } catch is CancellationError {
                return
            } catch {
                guard reader.scope == scope else { return }
                recoverError = OfficialBroadcastStats.serverNote(error)
                    ?? OfficialReadCopy.text("网络连接失败", "Network connection failed", locale: locale)
            }
            guard reader.scope == scope else { return }
            phase = .idle
            load()
        }
    }
    private func load() {
        guard phase != .loading else { return }
        phase = .loading
        let scope = reader.scope
        Task {
            do {
                let stats = try await reader.broadcastStats(id: id)
                // R8-PC-C6-1 (MP official-mine/index.js:150-178 drops a stale reply): the row goes back to idle,
                // so it is not left disabled on 正在读取复盘….
                guard reader.scope == scope else { phase = .idle; return }
                if stats.summaryLine != nil || OfficialBroadcastStatsText.counts(stats) != nil || stats.canRecoverInapp {
                    phase = .loaded(stats)
                } else { phase = .failed(nil) }
            } catch is CancellationError {
                phase = .idle
            } catch {
                phase = reader.scope == scope ? .failed(OfficialBroadcastStats.serverNote(error)) : .idle
            }
        }
    }
}
