import SwiftUI
import UIKit

/// vf 12-11: MP literals for official-inbox / official-mine (rpx → pt = rpx × screen width / 750) and the two MP
/// surfaces no CYDS token carries: `--cy-color-bg-surface` #0A0A0B (oi-card / om-card) and
/// `--cy-color-bg-surface-subtle` #141416 (oi-status / oi-scope / om-sub / om-stat / om-organizer) on the #000 page.
fileprivate enum OfficialPrivateMP {
    @MainActor static func rpx(_ v: CGFloat) -> CGFloat { v * UIScreen.main.bounds.width / 750 }
    static var surface: Color { Color.white.opacity(0.04) }
    static var surfaceSubtle: Color { Color.white.opacity(0.08) }
}

@MainActor struct OfficialInboxView: View {
    let reader: any OfficialEventReading
    var actions: OfficialActionCoordinator? = nil
    var publisher = false
    var onLogin: (() -> Void)? = nil
    @Environment(\.locale) private var locale
    /// pages/activity/official-inbox/index.wxml: the load-failure title is 邀约加载失败.
    nonisolated static func issueCopy(_ error: Error) -> OfficialIssueCopy? {
        guard case .failed = OfficialScreenIssue(error) else { return nil }
        return OfficialIssueCopy(title: "official.w206.inbox.failed.detail", detail: "official.w206.inbox.failed.detail",
                                 identifier: "official.inbox" + ".failed")
    }
    var body: some View {
        OfficialReadScreen(reader: reader, isPrivate: true, requestID: "inbox", onLogin: onLogin,
                           issueCopy: OfficialInboxView.issueCopy, refreshingLabel: "mpr3.official.inbox.refreshing",
                           load: { try await reader.partyInbox() }) { rows in
            // pages/activity/official-inbox/index: a path this repo does not mark live stays hidden.
            if let page = OfficialInboxPageModel.state(loading: false, failed: false, rows: rows) {
            // pp1 (MP official-inbox/index.wxml top to bottom): cy-page-title 官方活动邀约 (the Liquid large title,
            // collapsing into the bar), then cy-empty fill size="lg" or one oi-card per invite with its buttons inside.
            CYLargeTitleScroll(title: Text("official.inbox.title")) {
                if page == .empty {
                    // MP cy-empty fill size="lg" kind="empty": the empty-state art (520 rpx), then the title at
                    // --cy-type-section-title 600 in --cy-text-title, centred, no card.
                    VStack(spacing: CYDS.Space.x3) {
                        CYEmptyIllustration(kind: .generic, size: OfficialPrivateMP.rpx(520) / 1.2)
                        Text("official.inbox.empty")
                            .cyText(.sectionTitle, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CYDS.Space.x6)
                    .padding(.horizontal, CYDS.Space.x4)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("official.inbox" + ".empty")
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        inviteCard(row)
                    }
                }
                OfficialReadOnlyNotice(offline: reader.isOfflineExample)
            }
            .cyLiquidCanvas()
            .themeDomain(.player)
            .accessibilityIdentifier("official.inbox.content")
            }
        }
        .appNavigationTitle("official.inbox.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
    }
    /// R7-PC-C5-3 (MP official-inbox/index.wxml:14-32): one oi-card per invite, its buttons inside it; the invite
    /// title is plain text, not a tappable-looking row. vf 12-11 (index.wxss .oi-card): padding --cy-space-4,
    /// radius --cy-radius-lg, fill --cy-color-bg-surface; head row gap --cy-space-2-5, status top-aligned on the right.
    private func inviteCard(_ row: OfficialPartyInvite) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            VStack(alignment: .leading, spacing: 0) {
                // pages/activity/official-inbox/index.wxml: title + city · role, status on the right.
                HStack(alignment: .top, spacing: OfficialPrivateMP.rpx(20)) {
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        inviteTitle(row)
                        inviteCityRole(row)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    inviteStatus(row)
                }
                inviteRoleNote(row)
                inviteScopeLine(row)
                if row.isPaused {
                    // .oi-paused: --cy-type-label, line-height 1.6, --cy-color-text-primary.
                    Text("official.inbox.paused")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CYDS.Space.x2)
                }
                if let summary = row.responsibilitySummary, !summary.isEmpty {
                    // .oi-summary: --cy-type-label, line-height 1.6, --cy-color-text-secondary.
                    Text(verbatim: summary)
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CYDS.Space.x2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine).accessibilityIdentifier("official.invite.\(row.id)")
            // MP oi-actions: 拒绝 / 接受职责, or 退出本场职责 (the organizer's 先邀请对方接受 line) inside the card.
            if let actions { OfficialInviteResponseActions(coordinator: actions, invite: row, publisher: publisher, embedded: true) }
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(OfficialPrivateMP.surface, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }
    /// Event title (未命名官方活动 when blank).
    private func inviteTitle(_ row: OfficialPartyInvite) -> some View {
        Group {
            if let title = row.eventTitle, !title.isEmpty { Text(verbatim: title) }
            else { Text("official.privateParity.published.untitledEvent") }
        }
        .cyText(.cardTitle, weight: .bold)
        .foregroundStyle(CYDS.Tone.text)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
    }
    /// Source cityRole: city or 全国, then the role only when it is a known role (unknown stays "—" and is omitted).
    private func inviteCityRole(_ row: OfficialPartyInvite) -> some View {
        Group {
            if row.roleKey != nil { cityText(row) + Text(verbatim: " · ") + roleText(row) }
            else { cityText(row) }
        }
        .cyText(.caption)
        .foregroundStyle(CYDS.Tone.text3)
        .fixedSize(horizontal: false, vertical: true)
    }
    /// `{role}：{note}` when invite-card.js has a note for this role.
    @ViewBuilder private func inviteRoleNote(_ row: OfficialPartyInvite) -> some View {
        if let note = row.roleNoteTuple, let key = row.roleKey {
            Text(verbatim: appLocalized("g6a11y.labelValue \(appLocalized(String.LocalizationValue(stringLiteral: key), locale: locale)) \(locale.pick(note.zh, note.en))", locale: locale))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, CYDS.Space.x2)
        }
    }
    /// Scope, service window, and 承接名额 N only when capacity is a positive count. Zero and blank stay hidden.
    /// .oi-scope: space-between and wrapping, gap --cy-space-2, inset --cy-space-2 on --cy-color-bg-surface-subtle,
    /// radius --cy-radius-md, --cy-type-caption in --cy-color-text-secondary; stacked when it doesn't fit one line.
    @ViewBuilder private func inviteScopeLine(_ row: OfficialPartyInvite) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                inviteScopeText(row)
                Spacer(minLength: 0)
                inviteWindowText(row)
                if let capacity = row.capacity, capacity > 0 {
                    Spacer(minLength: 0)
                    Text("official.inbox.capacity \(capacity)")
                }
            }
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                inviteScopeText(row)
                inviteWindowText(row)
                if let capacity = row.capacity, capacity > 0 {
                    Text("official.inbox.capacity \(capacity)")
                }
            }
        }
        .cyText(.caption)
        .foregroundStyle(CYDS.Tone.text2)
        .fixedSize(horizontal: false, vertical: true)
        .padding(CYDS.Space.x2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(OfficialPrivateMP.surfaceSubtle, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .padding(.top, OfficialPrivateMP.rpx(20))
    }
    private func inviteScopeText(_ row: OfficialPartyInvite) -> some View {
        Text(LocalizedStringKey(row.scopeKey))
    }
    @ViewBuilder private func inviteWindowText(_ row: OfficialPartyInvite) -> some View {
        if let facts = row.windowFacts {
            OfficialPrivateFactsText.window(facts.window)
                .accessibilityLabel(OfficialPrivateFactsText.spokenWindow(facts.window))
        }
    }
    /// MP oi-status: 待你确认 / 已接受 / 履约中 / 状态待确认.
    private func inviteStatus(_ row: OfficialPartyInvite) -> some View {
        // vf 12-11: the MP oi-status is one neutral tag for every status (no per-status hue).
        CYStatusChip(LocalizedStringKey(row.sourceStatusKey), tone: .neutral)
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
        return Text(verbatim: "—")
    }
}
@MainActor struct OfficialPublishedView: View {
    let reader: any OfficialEventReading
    var actions: OfficialActionCoordinator? = nil
    var onLogin: (() -> Void)? = nil
    /// pp1: the 安全恢复原投递 confirm a broadcast card asked for; the tier-1 dialog sits at the page root.
    @State private var recoverPrompt: OfficialRecoverPrompt?
    /// MP recoverBroadcast `app.tips(message)` when the restore is refused.
    @State private var recoverToast: String?
    var body: some View {
        OfficialReadScreen(reader: reader, isPrivate: true, requestID: "published", onLogin: onLogin,
                           issueLabel: { $0 == .failed ? "official.published.loadFailed" : nil },
                           refreshingLabel: "mpr3.official.published.refreshing",
                           load: { try await reader.myPublished() }) { value in
            // R7-PC-C6-1 MP-first: the MP has no 发起 / 官方通知 editor here (pages/activity/list/index.wxml:77-80,
            // ruling 2026-09-03: official events are uploaded from the Web admin), so 我发布的 is read-only.
            // Source official-mine always shows both sections with counts and per-section empty copy.
            let events = OfficialEventFilter.visible(value.events, bucket: .mine)
            let broadcasts = value.broadcasts.filter { $0.id > 0 }
            // pp1 (MP official-mine/index.wxml top to bottom): cy-page-title 我发布的, 我发起的活动 · N (cy-empty or
            // om-cards), 我发的通知 · N (cy-empty or om-cards). Liquid Dark: large title, one card per row.
            // vf 12-11 (index.wxss): om-sec, then om-cards 24 rpx apart; a 96 rpx om-bottom after the last section.
            CYLargeTitleScroll(title: Text("official.published.title")) {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    sectionHeader(Text("official.published.eventsHeader \(events.count)"))
                    if events.isEmpty { emptyRow("official.published.eventsEmpty") }
                    ForEach(events) { event in
                        publishedEventCard(event)
                    }
                }
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    sectionHeader(Text("official.published.broadcastsHeader \(broadcasts.count)"))
                    // R9-PC-C6-1: MP cy-empty title only (pages/activity/official-mine/index.wxml:23).
                    if broadcasts.isEmpty { emptyRow("official.published.broadcastsEmpty") }
                    ForEach(Array(broadcasts.enumerated()), id: \.offset) { _, broadcast in
                        if broadcast.id > 0 {
                            publishedCard {
                                // R7-PC-C6-3 (MP official-mine/index.wxml:25-29): tapping the card reads its 复盘 in place.
                                OfficialBroadcastInlineStatsRow(id: broadcast.id, reader: reader,
                                                                recoverPrompt: $recoverPrompt, toast: $recoverToast) {
                                    // pages/activity/official-mine: title + status, then mode · 发给 audience · city.
                                    VStack(alignment: .leading, spacing: 0) {
                                        titleWithStatus {
                                            if broadcast.title.isEmpty { Text("activityR3.official.mine.untitledBroadcast") }
                                            else { Text(verbatim: broadcast.title) }
                                        } status: {
                                            // MP cy-badge type="status" variant="neutral".
                                            CYStatusChip(OfficialPrivateFactsText.broadcastStatusKey(broadcast.facts?.status ?? .unknown), tone: .neutral)
                                        }
                                        if let facts = broadcast.facts {
                                            OfficialPrivateFactsText.broadcastLine(facts)
                                                .modifier(OfficialPublishedInsetLine())
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                } idle: {
                                    // _reach paints 0 when reachedCount is missing. Stats text replaces this line.
                                    // .om-stat / .om-reach: --cy-font-label 600 on the inset surface.
                                    Text("official.published.reach \(broadcast.reach ?? 0)")
                                        .monospacedDigit()
                                        .modifier(OfficialPublishedInsetLine(weight: .semibold))
                                }
                            }
                            .accessibilityIdentifier("official.broadcast.\(broadcast.id)")
                        }
                    }
                }
                OfficialReadOnlyNotice(offline: reader.isOfflineExample)
                Color.clear.frame(height: OfficialPrivateMP.rpx(96)).accessibilityHidden(true)
            }
            .cyLiquidCanvas()
            .themeDomain(.player)
            .accessibilityIdentifier("official.published.content")
        }
        .appNavigationTitle("official.published.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        // MP recoverBroadcast modal.show (cy-modal-host: 确定 / 取消): the tier-1 floating dialog over the whole page.
        .cyFloatingDialog(isPresented: Binding(get: { recoverPrompt != nil }, set: { if !$0 { recoverPrompt = nil } })) {
            CYFloatingDialog(
                title: "official.broadcast.recover",
                message: "official.broadcast.recover.message",
                primaryTitle: "pp1.official.recover.confirm",
                secondaryTitle: "action.cancel",
                onPrimary: {
                    let prompt = recoverPrompt
                    recoverPrompt = nil
                    prompt?.confirm()
                },
                onSecondary: { recoverPrompt = nil }
            )
        }
        .cyToast(verbatimMessage: $recoverToast)
    }
    /// MP om-card for an event: the card opens the detail; v2 rows add 主办控制台 · 发布 / 暂停 / 恢复 inside it.
    private func publishedEventCard(_ event: OfficialEvent) -> some View {
        publishedCard {
            // pages/activity/official-mine/index.wxml: title + owner status, then city · category.
            NavigationLink { OfficialEventDetailView(id: event.id, reader: reader, actions: actions, onLogin: onLogin) } label: {
                publishedEventRow(event).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("official.published.event.\(event.id)")
            // MP om-organizer: every v2 row offers 主办控制台 · 发布 / 暂停 / 恢复; the console's own
            // publish-check decides whether this account may manage it.
            if event.isV2, let access = actions?.organizer, access.enabled {
                NavigationLink {
                    OfficialOrganizerConsoleView(eventID: event.id, access: access)
                } label: {
                    // .om-organizer: min-height --cy-btn-h, inset --cy-space-2, radius --cy-radius-md on
                    // --cy-bg-card-2, --cy-font-label 600 in --cy-text-title; no glyph.
                    Text("activityR3.official.mine.organizerEntry")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CYDS.Space.x2)
                        .frame(maxWidth: .infinity, minHeight: max(OfficialPrivateMP.rpx(88), 44), alignment: .leading)
                        .background(OfficialPrivateMP.surfaceSubtle, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.cyPressable)
                .padding(.top, CYDS.Space.x2)
                .accessibilityIdentifier("official.published.organizer.\(event.id)")
            }
        }
    }
    /// .om-card: padding --cy-space-3, radius --cy-radius-lg, fill --cy-bg-card (#0A0A0B).
    private func publishedCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(OfficialPrivateMP.surface, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }
    /// MP om-sec: --cy-font-body 800 in --cy-text-title; 32 rpx above (20 rpx below, against the 24 rpx stack gap).
    private func sectionHeader(_ title: Text) -> some View {
        title
            .cyText(.body, weight: .heavy)
            .foregroundStyle(CYDS.Tone.text)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, CYDS.Space.x4)
            .accessibilityAddTraits(.isHeader)
    }
    private func publishedEventRow(_ event: OfficialEvent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            titleWithStatus {
                if let title = OfficialPublishedPresentation.nonBlank(event.title) {
                    Text(verbatim: title).foregroundStyle(CYDS.Tone.text)
                } else {
                    Text("official.privateParity.published.untitledEvent").foregroundStyle(CYDS.Tone.text)
                }
            } status: {
                // MP cy-badge type="status" variant="neutral" (no per-status hue).
                CYStatusChip(LocalizedStringKey(OfficialPublishedPresentation.ownerStatusKey(event.status)), tone: .neutral)
                    .accessibilityIdentifier("official.published.eventStatus.\(event.id)")
            }
            // city, then " · category" only when the server sent one. A missing city is "—".
            let city = OfficialPublishedPresentation.nonBlank(event.city).map { Text(verbatim: $0) } ?? Text(verbatim: "—")
            Group {
                // .om-sub: its own inset line under the title row.
                if OfficialPublishedPresentation.nonBlank(event.category) != nil {
                    city + Text(verbatim: " · ") + Text(LocalizedStringKey(event.categoryKey))
                } else {
                    city
                }
            }
            .modifier(OfficialPublishedInsetLine())
            .accessibilityLabel(publishedEventSourceSpoken(event))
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
    /// MP om-row: the title (flex 1, --cy-font-subtitle 700) and its status badge centred on one row, gap
    /// --cy-space-2; stacked when a long title or English copy doesn't fit.
    private func titleWithStatus<Title: View, Status: View>(@ViewBuilder _ title: () -> Title,
                                                            @ViewBuilder status: () -> Status) -> some View {
        let titleView = title().cyText(.cardTitle, weight: .bold).fixedSize(horizontal: false, vertical: true)
        let statusView = status()
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                titleView.frame(maxWidth: .infinity, alignment: .leading)
                statusView
            }
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                titleView
                statusView
            }
        }
    }
    /// Mini-program `cy-empty` with a title only (no kind ⇒ no art): --cy-font-body 600 in --cy-text-title, centred,
    /// padding --cy-space-5 / --cy-space-4.
    private func emptyRow(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .cyText(.body, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.vertical, CYDS.Space.x6)
            .padding(.horizontal, CYDS.Space.x4)
    }
}
/// .om-sub / .om-stat: margin-top --cy-space-2, inset --cy-space-2 on --cy-bg-card-2, radius --cy-radius-md,
/// --cy-font-label in --cy-text-secondary (#A8A8A8).
fileprivate struct OfficialPublishedInsetLine: ViewModifier {
    var weight: Font.Weight? = nil
    func body(content: Content) -> some View {
        content
            .cyText(.meta, weight: weight)
            .foregroundStyle(CYDS.Tone.text3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(CYDS.Space.x2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(OfficialPrivateMP.surfaceSubtle, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .padding(.top, CYDS.Space.x2)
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

/// A 安全恢复原投递 waiting for the owner's 确定 (MP recoverBroadcast modal.show); `confirm` sends the restore.
struct OfficialRecoverPrompt: Identifiable {
    let id: Int
    let confirm: @MainActor () -> Void
}

/// One 我发的通知 card. A tap reads `GET /api/official/broadcast/{id}/stats` and replaces the reach line
/// (`_statsText || _reach`). A failure says so with 点一下重试 and the next tap reads again.
@MainActor struct OfficialBroadcastInlineStatsRow<Content: View, Idle: View>: View {
    let id: Int
    let reader: any OfficialEventReading
    /// The page presents the 安全恢复原投递 confirm at its root (a tier-1 dialog must cover the whole page).
    @Binding var recoverPrompt: OfficialRecoverPrompt?
    /// The page's island toast (MP `app.tips(message)` on a refused restore).
    @Binding var toast: String?
    @ViewBuilder let label: () -> Content
    @ViewBuilder let idle: () -> Idle
    private enum Phase: Equatable { case idle, loading, loaded(OfficialBroadcastStats), failed(String?) }
    @State private var phase: Phase = .idle
    @State private var recovering = false
    @State private var recoverError: String?
    @Environment(\.locale) private var locale
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { load() } label: {
                VStack(alignment: .leading, spacing: 0) {
                    label()
                    // vf 12-11: MP om-stat shows `_statsText || _reach` in the same inset line (--cy-font-label 600,
                    // --cy-text-secondary), whichever phase the read is in.
                    switch phase {
                    case .idle:
                        idle()
                    case .loading:
                        Text("official.published.statsLoading")
                            .modifier(OfficialPublishedInsetLine(weight: .semibold))
                    case .loaded(let stats):
                        if let line = stats.presentedSummaryLine(locale: locale) {
                            Text(verbatim: line)
                                .modifier(OfficialPublishedInsetLine(weight: .semibold))
                                .accessibilityIdentifier("official.broadcast.summary")
                        } else if let counts = OfficialBroadcastStatsText.counts(stats) {
                            Text("official.published.statsLine \(counts.reached) \(counts.clicked)").monospacedDigit()
                                .modifier(OfficialPublishedInsetLine(weight: .semibold))
                        } else {
                            // A 200 with no recap sentence still replaces the reach line (复盘没读到，点一下重试).
                            Text(verbatim: OfficialBroadcastStats.failureLine(serverMessage: nil, locale: locale))
                                .modifier(OfficialPublishedInsetLine(weight: .semibold))
                        }
                    case .failed(let note):
                        Text(verbatim: OfficialBroadcastStats.failureLine(serverMessage: note, locale: locale))
                            .modifier(OfficialPublishedInsetLine(weight: .semibold))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(phase == .loading)
            .accessibilityHint(Text("official.published.statsHint"))
            // pages/activity/official-mine/index.wxml: 安全恢复原投递 when the stats say canRecoverInapp.
            if case .loaded(let stats) = phase, stats.canRecoverInapp {
                // .om-recover: cy-btn variant="secondary", --cy-space-2 below the stats line.
                Button("official.broadcast.recover") {
                    recoverPrompt = OfficialRecoverPrompt(id: id, confirm: { recover() })
                }
                    .buttonStyle(.cy(.secondary))
                    .disabled(recovering)
                    .padding(.top, CYDS.Space.x2)
                    .accessibilityIdentifier("official.broadcast.recover")
            }
            if let recoverError {
                // official-mine wxml cy-inline-error kind="data": info glyph, title 这次恢复没有完成 (--cy-type-body
                // 600, text-primary), the reason underneath (--cy-type-caption, text-secondary), on the info soft fill.
                HStack(alignment: .center, spacing: CYDS.Space.x3) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(CYColor.infoText)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                        Text("official.broadcast.recoverFailed")
                            .cyText(.body, weight: .semibold)
                            .foregroundStyle(CYDS.Tone.text)
                        Text(verbatim: recoverError)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, CYDS.Space.x2)
                .padding(.horizontal, CYDS.Space.x3)
                .frame(minHeight: OfficialPrivateMP.rpx(88))
                .background(CYColor.infoSoft, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .padding(.top, CYDS.Space.x2)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("official.broadcast." + "recoverError")
            }
        }
    }
    /// pages/activity/official-mine/index.js recoverBroadcast: one POST `/api/official/broadcast/{id}/recover`
    /// at a time (PlayerContentOfficialReader.recoverBroadcast). A refusal toasts the reason, shows it inline, then re-reads stats.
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
                toast = recoverError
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
                // A readable payload stays loaded even when the recap sentence is empty, so canRecoverInapp
                // can still show 安全恢复原投递 beside 复盘没读到，点一下重试.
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
