import CheinRoute
import SwiftUI

enum OfficialScreenIssue {
    case unconfigured, unauthorized, noPublisherPermission, forbidden, unavailable, failed
    var isFailed: Bool { if case .failed = self { return true } else { return false } }
    init(_ error: Error) {
        switch error {
        case APIError.notConfigured: self = .unconfigured
        case APIError.unauthorized: self = .unauthorized
        case OfficialReadFailure.noPublisherPermission: self = .noPublisherPermission
        case OfficialReadFailure.forbidden: self = .forbidden
        case OfficialReadFailure.unavailable: self = .unavailable
        default: self = .failed
        }
    }
    var key: LocalizedStringKey {
        switch self {
        case .unconfigured: return "official.notConfigured"
        case .unauthorized: return "official.signInRequired"
        case .noPublisherPermission: return "official.noPublisherPermission"
        case .forbidden: return "official.forbidden"
        case .unavailable: return "official.unavailable"
        case .failed: return "official.failed"
        }
    }
}
/// Page failure title and subtitle. A page that supplies this does not also show the shared issue line.
struct OfficialIssueCopy {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var identifier = ""
    var backTitle: LocalizedStringKey? = nil
    var backIdentifier = ""
    /// Server `sub` when the error already carries one. Empty keeps `detail` (邀约加载失败 for the inbox).
    var serverDetail: String? = nil
    func notingServer(_ error: Error) -> OfficialIssueCopy {
        var copy = self
        guard case .explained(_, let text) = error as? OfficialReadFailure else { return copy }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { copy.serverDetail = trimmed }
        return copy
    }
}
struct OfficialIssueView: View {
    let issue: OfficialScreenIssue
    var onLogin: (() -> Void)?
    var retry: (() -> Void)?
    var copy: OfficialIssueCopy? = nil
    var onBack: (() -> Void)? = nil
    /// Round 4 copy: a page may name an issue in its own MP words (nil keeps `issue.key`).
    var label: LocalizedStringKey? = nil
    /// MP activity/list/index.wxml:33: the 我的 tab's 403 empty state carries 重试 (cta="重试").
    var retriesForbidden = false
    // R9-PC-CN-2: system ContentUnavailableView (label, description, one action).
    var body: some View {
        ContentUnavailableView {
            if let copy {
                Label { Text(copy.title).accessibilityIdentifier(copy.identifier) } icon: { Image(systemName: symbol) }
            } else {
                Label { Text(label ?? issue.key).accessibilityIdentifier("official.issue") } icon: { Image(systemName: symbol) }
            }
        } description: {
            if let copy {
                if let note = copy.serverDetail { Text(verbatim: note) }
                else { Text(copy.detail) }
            }
        } actions: { CYStateActions {
            if case .unauthorized = issue, let onLogin {
                Button("official.signIn", action: onLogin)
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .accessibilityIdentifier("official.signIn")
            } else if case .failed = issue, let retry {
                Button("official.retry", action: retry)
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("official.retry")
            } else if retriesForbidden, case .forbidden = issue, let retry {
                Button("official.retry", action: retry)
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("official.retry")
            } else if case .unavailable = issue, let onBack, let copy, let backTitle = copy.backTitle {
                // An unrecoverable read offers only the way back, never a retry.
                Button(backTitle, action: onBack)
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier(copy.backIdentifier)
            }
        } }
    }
    private var symbol: String {
        switch issue {
        case .unauthorized, .noPublisherPermission, .forbidden: return "lock.shield"
        case .failed: return "exclamationmark.triangle"
        case .unavailable: return "doc.questionmark"
        case .unconfigured: return "info.circle"
        }
    }
}

/// A fresh key hides old data before the next task starts. Generation guards also reject
/// overlapping refreshes and completions after navigation dismissal. The host must redraw
/// its subtree for any session epoch/token/account change, including guest transitions.
@MainActor struct OfficialReadScreen<Value, Content: View>: View {
    let reader: any OfficialEventReading
    var isPrivate = false
    var requestID = ""
    var onLogin: (() -> Void)? = nil
    var issueCopy: ((Error) -> OfficialIssueCopy?)? = nil
    var onBack: (() -> Void)? = nil
    /// Round 4 copy: page wording for an issue label (MP activity/list 我的, official-mine); nil keeps the shared key.
    var issueLabel: ((OfficialScreenIssue) -> LocalizedStringKey?)? = nil
    /// Page wording for the refresh line (MP official-inbox 正在同步最新邀约…); nil keeps official.refreshing.
    var refreshingLabel: LocalizedStringKey? = nil
    /// MP activity/list 我的 403 (当前身份不能查看这些活动) offers 重试; other hosts keep the plain label.
    var retriesForbidden = false
    let load: () async throws -> Value
    @ViewBuilder let content: (Value) -> Content
    @StateObject private var sourceObservation = OfficialReadInvalidationObserver()
    @State private var value: Value?
    @State private var issue: OfficialScreenIssue?
    @State private var copy: OfficialIssueCopy?
    @State private var loadedKey: Key?
    @State private var generation: UInt64 = 0
    @State private var loading = false
    /// PC-C-3-2: a pull on loaded content keeps the cards (MP 正在更新活动列表…) instead of blanking them.
    @State private var refreshing = false
    @State private var refreshFailed = false
    private struct Key: Hashable {
        let scope: UUID
        let configured: Bool
        let authenticated: Bool
        let requestID: String
        let isPrivate: Bool
    }
    private var key: Key {
        Key(scope: reader.scope, configured: reader.isConfigured, authenticated: reader.isAuthenticated,
            requestID: requestID, isPrivate: isPrivate)
    }
    private var refreshLine: Text {
        if !refreshing { return Text("official.refreshFailed") }
        if let refreshingLabel { return Text(refreshingLabel) }
        return Text("official.refreshing")
    }
    var body: some View {
        // Own loading/cancellation on a stable container, not Group's changing
        // branches, which can restart the initial read when an error appears.
        ZStack(alignment: .topLeading) {
                if isPrivate && !reader.isAuthenticated { OfficialIssueView(issue: .unauthorized, onLogin: onLogin, label: issueLabel?(.unauthorized)) }
                else if !reader.isConfigured { OfficialIssueView(issue: .unconfigured) }
                // k60-states F6 (P42): first load draws the card skeleton in place; a pull on loaded cards keeps the
                // cards and the refresh line below (PC-C-3-2), so no overlay spinner is needed.
                else if loadedKey != key || loading {
                    // pages/activity/list/index.wxml: cy-skeleton type="feed-card" and no page sentence.
                    // CYSkeleton speaks only the label it is given, and it does not paint 正在加载官方活动.
                    CYSkeleton(variant: .feedCard, labelText: Text(verbatim: ""))
                        .padding(.horizontal)
                        .accessibilityIdentifier("official.loading")
                }
                else if let issue { OfficialIssueView(issue: issue, onLogin: onLogin, retry: { Task { await refresh() } }, copy: copy, onBack: onBack,
                                                     label: issueLabel?(issue), retriesForbidden: retriesForbidden) }
                else if let value {
                    VStack(alignment: .leading, spacing: 0) {
                        if refreshing || refreshFailed {
                            refreshLine
                                .font(.footnote).foregroundStyle(.secondary)
                                .padding(.horizontal).padding(.vertical, 4)
                                .accessibilityIdentifier(refreshing ? "official.refreshing" : "official.refreshFailed")
                        }
                        content(value)
                    }
                }
        }
        // cloud-1205 page-motion: the card skeleton cross-fades into the loaded page (or its issue state).
        .cyLoadSwap(value: loadedKey != key || loading)
        .task(id: key) { await refresh() }
        .refreshable { await refresh() }
        .onDisappear { generation &+= 1; loading = false }
        .onDisappear { refreshing = false }
        .onAppear { sourceObservation.bind(reader) }
        .onChange(of: ObjectIdentifier(reader)) { _, _ in sourceObservation.bind(reader) }
        .onChange(of: sourceObservation.revision) { _, _ in
            guard sourceObservation.isBound(to: reader) else { return }
            // A new-key task may already own loading. Retire only the previous
            // content; the existing keyed task owns cancellation and refetch.
            guard loadedKey != key else { return }
            value = nil; issue = nil; copy = nil; loadedKey = nil
        }
        .onDisappear { sourceObservation.stop() }
    }
    private func refresh() async {
        generation &+= 1
        let operation = generation, captured = key
        // PC-C-3-2: same key with cards on screen → keep them and show one 正在更新… line; any other case starts blank.
        let keeps = loadedKey == captured && value != nil && issue == nil
        refreshFailed = false; refreshing = false
        if !keeps {
            value = nil; issue = nil; loadedKey = nil; loading = false
            copy = nil
        }
        guard reader.isConfigured, !isPrivate || reader.isAuthenticated else { return }
        if keeps { refreshing = true } else { loading = true }
        defer { if generation == operation { loading = false; refreshing = false } }
        do {
            let result = try await load()
            guard !Task.isCancelled, generation == operation, key == captured else { return }
            value = result; loadedKey = captured
        } catch {
            guard !Task.isCancelled, !(error is CancellationError), generation == operation, key == captured else { return }
            // A failed pull keeps the cards (MP toast 刷新失败，稍后再试); a failed first load shows the issue.
            if keeps { refreshFailed = true; return }
            copy = issueCopy?(error)?.notingServer(error)
            issue = OfficialScreenIssue(error); loadedKey = captured
        }
    }
}
struct OfficialReadOnlyNotice: View {
    let offline: Bool
    var body: some View {
        // Unavailable actions are simply absent; only the example-content marker remains.
        if offline {
            Label("official.offlineExample", systemImage: "info.circle")
                .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
struct OfficialEventCard: View {
    let event: OfficialEvent
    /// MP activity/list/index.wxml:54-72 draws no 已暂停 line on the public list card; other hosts keep it.
    var showsPaused = true
    var body: some View {
        QuestifyImageEntityCard(imageSource: event.coverImage, title: event.title, subtitle: event.subtitle,
                                fallbackTitle: "official.untitled", fallbackSymbol: "sparkles") {
            // R7-PC-C3-2 (MP list/index.wxml:57 `cy-badge type="status"`): tone follows the status, `play` when live.
            // MP activity-status.js STATUS[0] publicText '': a draft (我的 tab) carries no status text.
            if event.status != 0 { OfficialEventStatusLabel(status: event.status, key: event.statusKey) }
            if showsPaused && event.paused { Label("official.status.paused", systemImage: "pause.circle").foregroundStyle(CYColor.warningText) }
            if event.recruitmentBlocked == true {
                VStack(alignment: .leading, spacing: 4) {
                    Label("official.informationIncomplete", systemImage: "exclamationmark.triangle")
                        .fontWeight(.semibold)
                    if let reason = event.recruitmentWarningReason { Text(verbatim: reason) }
                    else { Text("official.informationReasonUnknown") }
                }
                // MP list/index.wxss .oe-gap: the gap label and reason read in the warning colour.
                .foregroundStyle(CYColor.warningText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
            // Source card meta (list/index.wxml:66-70): time · city · "N 人参与", then "全城已点亮 N%" — mp-home r3 keeps that order.
            // MP list/index.wxss .oe-time: the countdown is warning-coloured, weight 600.
            if let countdown = event.countdown(now: Date()) {
                OfficialCountdownText(value: countdown, target: event.countdownTarget)
                    .foregroundStyle(CYColor.warningText).fontWeight(.semibold)
            }
            if let city = event.city, !city.isEmpty {
                QuestifyImageEntityMetadata(label: "official.city", value: city, systemImage: "mappin")
            }
            // Source: "{{participants != null ? n + ' 人' : '—'}}参与"; a missing count is an em dash, never 0.
            if let participants = event.participants { Text("official.card.participants \(participants)") }
            else { Text("official.card.participantsUnknown") }
            if event.collectivePercentShown {
                if let percent = event.collective?.percent {
                    ProgressView(value: Double(min(100, max(0, percent))), total: 100).accessibilityHidden(true)
                    Text("official.card.collective \(min(100, max(0, percent)))")
                }
                else { Text("official.card.collectiveUnknown") }
            }
        }
        // MP list/index.wxml:51: no cover shows `/images/cover-route.svg`, not a glyph.
        .fallbackArtwork(MPAsset.BannerCover.coverRoute)
    }
}

/// Local O01 styling. It reads the existing caller domain and changes no access or action state.
/// Native r2: system grouped list and form, system background and accent, Light and Dark.
struct OfficialFlowSurface: ViewModifier {
    func body(content: Content) -> some View {
        content.listStyle(.insetGrouped).formStyle(.grouped)
    }
}

struct OfficialFlowNotice: View {
    let text: String
    var symbol = "info.circle"
    var body: some View {
        Label { Text(verbatim: text).fixedSize(horizontal: false, vertical: true) }
            icon: { Image(systemName: symbol).accessibilityHidden(true) }
            .font(.footnote).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
    }
}

struct OfficialFlowActions: ViewModifier {
    func body(content: Content) -> some View {
        content.buttonStyle(.cy(.secondary))
            .multilineTextAlignment(.leading)
    }
}
struct OfficialCountdownText: View {
    let value: OfficialEventCountdown
    /// The start (status 1) or end (status 2/3) instant. Under an hour the source's "N 分钟" becomes a live
    /// mm:ss clock (components r1 `CYCountdown`); longer spans keep the source's rounded units.
    var target: Date? = nil
    var body: some View {
        switch value {
        case .startsIn(.minutes(let n)) where target != nil:
            liveLabel("official.countdown.start", minutes: n, ended: "official.countdown.startingSoon")
        case .endsIn(.minutes(let n)) where target != nil:
            liveLabel("official.countdown.end", minutes: n, ended: "official.countdown.endingSoon")
        case .startsIn(let span): Label { prefix("official.countdown.start", span) } icon: { Image(systemName: "clock").accessibilityHidden(true) }
        case .endsIn(let span): Label { prefix("official.countdown.end", span) } icon: { Image(systemName: "clock").accessibilityHidden(true) }
        case .startingSoon: Label("official.countdown.startingSoon", systemImage: "clock")
        case .endingSoon: Label("official.countdown.endingSoon", systemImage: "clock")
        }
    }
    @ViewBuilder private func liveLabel(_ key: LocalizedStringKey, minutes: Int, ended: LocalizedStringKey) -> some View {
        if let target {
            Label {
                HStack(spacing: 4) {
                    Text(key)
                    CYCountdown(until: target, style: nil, tint: nil, endedKey: ended)
                }
            } icon: { Image(systemName: "clock").accessibilityHidden(true) }
        } else {
            Label { prefix(key, .minutes(minutes)) } icon: { Image(systemName: "clock").accessibilityHidden(true) }
        }
    }
    private func prefix(_ key: LocalizedStringKey, _ span: OfficialCountdownSpan) -> Text {
        switch span {
        case .days(let n): return Text(key) + Text(verbatim: " ") + Text("official.countdown.days \(n)")
        case .hours(let n): return Text(key) + Text(verbatim: " ") + Text("official.countdown.hours \(n)")
        case .minutes(let n): return Text(key) + Text(verbatim: " ") + Text("official.countdown.minutes \(n)")
        case .unknown: return Text("official.notAnnounced")
        }
    }
}
extension OfficialEvent {
    /// The instant `countdown(now:)` counts to: start while status 1, end while status 2/3 (numeric times only).
    var countdownTarget: Date? {
        if status == 1 { return activityStart?.displayDate }
        if status == 2 || status == 3 { return activityEnd?.displayDate }
        return nil
    }
}
struct OfficialEventTimeValue: View {
    let value: OfficialEventTime?
    var body: some View {
        switch value {
        case .text(let text): Text(verbatim: text)
        case .milliseconds:
            if let date = value?.displayDate {
                // The event carries no zone of its own: Beijing time in the China market, else the phone's.
                Text(date, format: Self.eventStyle)
            } else { Text("official.notAnnounced") }
        case nil: Text("official.notAnnounced")
        }
    }
    /// The event's start or end by the event rule (`CheinZone.place`), same fields as before; the locale still comes from the environment.
    static var eventStyle: Date.FormatStyle {
        var style = Date.FormatStyle.dateTime.year().month().day().hour().minute()
        style.timeZone = CheinZone.fixed(CheinZone.place(nil))
        return style
    }
}

/// Functional footer only; system safe-area insets reserve space above the home indicator.
struct OfficialFlowActionBar<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .frame(maxWidth: .infinity).padding(.horizontal, 16).padding(.vertical, 12)
            .controlSize(.large).background(.bar)
    }
}

/// Original identifiers remain selectable and fully readable, including long hashes.
struct OfficialRecordValue: View {
    let title: LocalizedStringKey
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.footnote).foregroundStyle(.secondary)
            Text(verbatim: value).font(.footnote.monospaced()).lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
    }
}

/// MP `utils/activity-status.js` STATUS table (variant + live) for `official_event.status`.
enum OfficialEventStatusStyle {
    static func tone(_ status: Int?) -> CYStatusTone {
        switch status {
        case 2: return .info
        case 3: return .success
        default: return .neutral
        }
    }
    /// MP `icon="{{item._live ? 'play' : ''}}"`: 报名中 / 进行中 carry the play glyph; other states have none.
    static func symbol(_ status: Int?) -> String? { status == 2 || status == 3 ? "play.fill" : nil }
    /// System colour for the status symbol: accent for 报名中, green for 进行中, secondary otherwise.
    static func color(_ status: Int?) -> Color {
        switch status {
        case 2: return CYColor.brand
        case 3: return .green
        default: return .secondary
        }
    }
}

/// MP `cy-badge type="status"` as a plain label: status text with a tinted SF Symbol when the event is live.
struct OfficialEventStatusLabel: View {
    let status: Int?
    let key: String
    var body: some View {
        if let symbol = OfficialEventStatusStyle.symbol(status) {
            Label { Text(LocalizedStringKey(key)) } icon: { Image(systemName: symbol).foregroundStyle(OfficialEventStatusStyle.color(status)) }
                .font(.subheadline)
        } else {
            Text(LocalizedStringKey(key)).font(.subheadline).foregroundStyle(.secondary)
        }
    }
}
