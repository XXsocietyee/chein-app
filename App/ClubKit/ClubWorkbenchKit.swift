import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// r4 · 主理人工作台 (Figma `170:1744`, MC-28): 现在要做 first with its one primary, then the three numbers that matter
// (待审批 · 待核销 · 本周场次) as tappable tiles, then the existing project and management rows below in the 管理 tab.
// Copy lives in `Resources/ClubR4.xcstrings`.

enum ClubR4Text {
    static let table = "ClubR4"
    static func text(_ key: String) -> Text { Text(LocalizedStringKey(key), tableName: table) }
    static func string(_ key: String, locale: Locale) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(key), table: table, locale: locale))
    }
}

/// What the workbench knows. 待审批 is `pendingJoinRequestCount` on `/api/club/detail`.
/// 待核销 is the sum of topic-manage-stats rows; 本周场次 is the calendar snapshot.
/// A missing read stays nil and shows "—" (never 0 for unknown).
struct ClubWorkbenchSummary: Equatable {
    var pendingApprovals: Int?
    var pendingCheckins: Int? = nil
    var sessionsThisWeek: Int? = nil

    static let unknownMark = "—"

    enum Now: Equatable {
        /// N join requests wait for the organiser: the card's one primary is 去审批.
        case approvals(Int)
        /// The count is read and is zero: a quiet line, no button.
        case clear
        /// Nothing is read: the card is left out (the tiles still say "—").
        case unknown
    }

    var now: Now {
        guard let pendingApprovals, pendingApprovals >= 0 else { return .unknown }
        return pendingApprovals > 0 ? .approvals(pendingApprovals) : .clear
    }

    static func display(_ value: Int?) -> String {
        guard let value, value >= 0 else { return unknownMark }
        return String(value)
    }

    init(club: ClubRecord, counts: ClubWorkbenchCounts = ClubWorkbenchCounts(topicStats: nil, calendar: nil)) {
        pendingApprovals = club.pendingJoinRequestCount
        pendingCheckins = counts.pendingCheckins
        sessionsThisWeek = counts.sessionsThisWeek
    }

    init(pendingApprovals: Int?, pendingCheckins: Int? = nil, sessionsThisWeek: Int? = nil) {
        self.pendingApprovals = pendingApprovals
        self.pendingCheckins = pendingCheckins
        self.sessionsThisWeek = sessionsThisWeek
    }
}

/// The workbench head of the 管理 tab: the Now rows (when something is known) and the three counts.
/// Each element is its own list row so its button is the only tap target in that row.
struct ClubWorkbenchSection: View {
    let summary: ClubWorkbenchSummary
    /// Owner-stage Now card. Nil keeps the approvals headline.
    var ownerStage: ClubOwnerStageResolution? = nil
    /// Opens 入会申请 (nil when the viewer has no management context: the row and the card stay visible, not tappable).
    let onApprovals: (() -> Void)?
    /// 待核销 and 本周场次 live on the 活动 tab (sessions, 核销). Hidden when the count is unknown.
    let onEvents: () -> Void

    var body: some View {
        Section {
            if summary.now != .unknown || ownerStage != nil {
                ClubWorkbenchNowCard(now: summary.now, ownerStage: ownerStage, onApprove: onApprovals)
            }
            ClubWorkbenchTile(titleKey: "r4club.tile.approvals", value: summary.pendingApprovals,
                              identifier: "club.workbench.tile.approvals", action: onApprovals)
            if summary.pendingCheckins != nil {
                ClubWorkbenchTile(titleKey: "r4club.tile.checkins", value: summary.pendingCheckins,
                                  identifier: "club.workbench.tile.checkins", action: onEvents)
            }
            if summary.sessionsThisWeek != nil {
                ClubWorkbenchTile(titleKey: "r4club.tile.sessions", value: summary.sessionsThisWeek,
                                  identifier: "club.workbench.tile.sessions", action: onEvents)
            }
        }
    }
}

/// Club/Now: label 现在要做 with a status symbol, one line, and at most one prominent action.
struct ClubWorkbenchNowCard: View {
    let now: ClubWorkbenchSummary.Now
    var ownerStage: ClubOwnerStageResolution? = nil
    let onApprove: (() -> Void)?
    @Environment(\.locale) private var locale

    /// A resolved owner stage is the one line. It does not add a second primary beside 去处理.
    private var showsOwnerStage: Bool { ownerStage != nil }

    private var actionable: Bool {
        if showsOwnerStage { return false }
        if case .approvals = now { return true }
        return false
    }

    private var headline: String {
        if let ownerStage { return ownerStage.label }
        switch now {
        case .approvals(let count):
            return String(format: ClubR4Text.string("r4club.now.approvals", locale: locale), count)
        case .clear, .unknown:
            return ClubR4Text.string("r4club.now.clear", locale: locale)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                ClubR4Text.text("r4club.now.title")
            } icon: {
                Image(systemName: actionable ? "exclamationmark.circle.fill" : "checkmark.circle")
                    .foregroundStyle(actionable ? CYColor.warningText : Color.secondary)
                    .accessibilityHidden(true)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            Text(verbatim: headline)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("club.workbench.now.headline")
            if let hint = ownerStage?.hint, !hint.isEmpty {
                Text(verbatim: hint)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("club.workbench.now.hint")
            }
            if actionable, let onApprove {
                Button(action: onApprove) {
                    ClubR4Text.text("r4club.now.approve").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("club.workbench.now.approve")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("club.workbench.now")
    }
}

/// One count row (or "—") with its label; the whole row is the target when it opens something.
struct ClubWorkbenchTile: View {
    let titleKey: String
    let value: Int?
    let identifier: String
    let action: (() -> Void)?
    @Environment(\.locale) private var locale

    var body: some View {
        Button { action?() } label: {
            HStack {
                LabeledContent {
                    Text(verbatim: ClubWorkbenchSummary.display(value))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                } label: {
                    ClubR4Text.text(titleKey).foregroundStyle(Color.primary)
                }
                if action != nil {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .allowsHitTesting(action != nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ClubR4Text.string(titleKey, locale: locale)))
        .accessibilityValue(Text(verbatim: value == nil
            ? ClubR4Text.string("r4club.tile.unknown", locale: locale)
            : ClubWorkbenchSummary.display(value)))
        .accessibilityAddTraits(action == nil ? [] : .isButton)
        .accessibilityIdentifier(identifier)
    }
}

/// Club/Header second half (MC-22, `204:24899` Member / Manager): 邀请朋友加入 as the header's full-width secondary.
/// CLB-detail-30 (MP detail js:3509-3545 onShareAppMessage): the invite carries the same club link as 分享
/// (`ClubShareURL`) with the MP invitation as its message; without an id it falls back to the text invitation.
struct ClubHeaderInviteButton: View {
    let clubName: String
    var clubID: Int? = nil
    @Environment(\.locale) private var locale

    var body: some View {
        ClubInviteShareLink(clubID: clubID, clubName: clubName) {
            Label { ClubR4Text.text("r4club.header.invite") } icon: { Image(systemName: "person.badge.plus") }
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.secondary))
        .accessibilityHint(OpsR3Text.text("r3club.invite.hint"))
        .accessibilityIdentifier("club.detail.inviteFriends")
    }
}

/// CLB-detail-30: one share for every club invite. MP `pages/club/detail/index.js` `onShareAppMessage`
/// uses `club.cover` or `club.logo` as the card image and `/pages/club/detail/index?id=` as the path.
/// The image here is that card plus a camera-scannable QR of the same https (or `chein`) link.
struct ClubInviteShareLink<LabelContent: View>: View {
    let clubID: Int?
    let clubName: String
    var cover: String? = nil
    @ViewBuilder let label: () -> LabelContent
    @Environment(\.locale) private var locale
    @State private var showCard = false

    var body: some View {
        Button { showCard = true } label: { label() }
            .cySheet(isPresented: $showCard) {
                PlayerShareCardSheet(
                    content: ClubCoverShareCard.content(clubID: clubID, clubName: clubName, locale: locale),
                    coverHTTPS: ClubCoverShareCard.httpsCover(cover),
                    title: ClubR4Text.text("r4club.header.share"),
                    saveKey: "playerShare.session.save",
                    backKey: "action.done"
                )
                .cySheet()
            }
    }
}

/// Share in the navigation bar. `cover` defaults to nil so existing call sites keep compiling;
/// `ClubDetailView` passes `club.cover` (one argument).
struct ClubHeaderShareButton: View {
    let clubID: Int
    var clubName: String? = nil
    var cover: String? = nil

    var body: some View {
        ClubInviteShareLink(clubID: clubID, clubName: clubName ?? "", cover: cover ?? nil) { glyph }
            .accessibilityLabel(ClubR4Text.text("r4club.header.share"))
            .accessibilityIdentifier("club.detail.share")
    }

    private var glyph: some View {
        Image(systemName: "square.and.arrow.up")
            .accessibilityHidden(true)
    }
}

/// Club cover card. An https cover is drawn on the bitmap; anything else uses the route illustration.
enum ClubCoverShareCard {
    static func httpsCover(_ raw: String?) -> String? {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard let url = URL(string: trimmed), url.scheme?.lowercased() == "https" else { return nil }
        return url.absoluteString
    }

    static func content(clubID: Int?, clubName: String, locale: Locale) -> CYShareCardContent {
        let scan = clubID.flatMap { ClubShareURL.club($0) }.flatMap { PlayerShareScanLink.accepts($0) ? $0 : nil }
        let title = clubName.trimmingCharacters(in: .whitespacesAndNewlines)
        return CYShareCardContent(
            kind: .activity,
            eyebrow: appLocalized("playerShare.clubEyebrow", locale: locale),
            title: title.isEmpty ? appLocalized("playerShare.clubEyebrow", locale: locale) : title,
            artSeed: "club-\(clubID ?? 0)",
            artSymbol: "person.3",
            caption: String(format: OpsR3Text.string("r3club.invite.message", locale: locale), clubName),
            brand: appLocalized("share.card.brand", locale: locale),
            mpRouteArt: true,
            scanURL: scan
        )
    }
}

/// Handbook dates (`full-member-club.md` §2): 「11月22日 周六」, never `2026-11-22`. The source sends a calendar day
/// (`yyyy-MM-dd`), so it is read and shown in UTC to keep the same day; anything else is returned unchanged.
enum ClubR4Date {
    static func day(_ raw: String, locale: Locale) -> String {
        let parts = raw.split(separator: "-").compactMap { Int($0) }
        guard raw.count == 10, parts.count == 3, let utc = TimeZone(identifier: "UTC") else { return raw }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        guard let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return raw }
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day().weekday(.abbreviated).locale(locale)
        style.timeZone = utc
        return date.formatted(style)
    }
}
