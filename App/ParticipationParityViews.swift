import SwiftUI

/// Source mycanyu/mycanyuinfo presentation pieces. Display only; no reads or writes start here.
struct ParticipationStatusBadge: View {
    let status: ParticipationStatus
    let detail: Bool
    var body: some View {
        ParticipationTag(key: status.labelKey, tone: status.tone(detail: detail))
            .accessibilityIdentifier("playerJourney.status")
    }
}

/// One status tag for the member pages (X8 / MC-36): the shared `CYStatusChip`, tone mapped from the source variant.
struct ParticipationTag: View {
    let key: String
    let tone: ParticipationStatus.Tone
    private var chipTone: CYStatusTone {
        switch tone {
        case .info: return .info
        case .success: return .success
        case .warning: return .warning
        case .neutral: return .neutral
        }
    }
    var body: some View {
        CYStatusChip(LocalizedStringKey(key), tone: chipTone)
    }
}

/// Header card: name, 距离路线开始还剩N天 (1–3 Shanghai calendar days) or the full date range,
/// mode and status badges, then the description.
struct ParticipationDetailHeader: View {
    let detail: ParticipationDetail
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let record = detail.record
        Section {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                (typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CYSpacing.md))) {
                    Group {
                        if let name = record.name { Text(verbatim: name) }
                        else { Text("playerJourney.parity.unknownTopic") }
                    }
                    .cyText(.sectionTitle)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    TimelineView(.periodic(from: Date(), by: 60)) { clock in
                        ParticipationScheduleBadge(presentation: ProfileParticipationSchedule(
                            start: record.order.ownerStartDate, end: record.order.ownerEndDate).presentation(now: clock.date),
                                                   isTopic: record.isTopic)
                    }
                }
                (typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
                    : AnyLayout(HStackLayout(spacing: CYSpacing.sm))) {
                    ParticipationTag(key: record.modeKey, tone: record.isFreeExplore ? .success : .info)
                        .accessibilityIdentifier("playerJourney.mode")
                    ParticipationStatusBadge(status: record.participationStatus(), detail: true)
                }
                if let description = detail.description {
                    Text(verbatim: description).cyText(.body).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }.padding(.vertical, 4)
        }
    }
}

struct ParticipationScheduleBadge: View {
    let presentation: ProfileParticipationSchedule.Presentation
    /// MP `calculateTimeStatus(..., isTopic ? '路线' : '活动')`: the countdown names the route or the activity.
    var isTopic = true
    var body: some View {
        // vf 12-11: MP scene-member-participation-detail index.wxss:16-18 `.mci-badge`: a 252rpx block, min-height 48rpx,
        // padding var(--cy-space-1), radius var(--cy-radius-sm) (16rpx), 22rpx bold text-inverse, centred; the countdown
        // (`davidhong`) fills status-warning, the date range (`davidhei`) fills action-primary-bg.
        if let days = presentation.reminderDays {
            pill(countdown(days: days), fill: CYDS.Tone.warning)
                .accessibilityIdentifier("playerJourney.countdown")
        } else if let range = presentation.range {
            pill(Text(verbatim: range).monospacedDigit(), fill: CYDS.Tone.accent)
                .accessibilityIdentifier("playerJourney.dateRange")
        }
    }
    private func pill(_ text: Text, fill: Color) -> some View {
        text.cyText(.caption, weight: .bold)
            .foregroundStyle(CYDS.Tone.onAccent)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(CYDS.Space.x1)
            .frame(minWidth: MemberVF.rpx(252), minHeight: MemberVF.rpx(48))
            .background(fill, in: RoundedRectangle(cornerRadius: MemberVF.rpx(16), style: .continuous))
    }
    /// K50 mycanyuinfo: under 24 hours before the start the MP counts hours, not the calendar-day difference.
    private func countdown(days: Int) -> Text {
        if let hours = presentation.reminderHours {
            return isTopic ? Text("playerJourney.parity.countdownHours \(hours)")
                : Text("playerJourney.parity.countdownHours.activity \(hours)")
        }
        return isTopic ? Text("playerJourney.parity.countdown \(days)")
            : Text("playerJourney.parity.countdown.activity \(days)")
    }
}

struct ParticipationIssueView: View {
    let issue: ParticipationLoadIssue
    let retry: () -> Void
    /// K50 mycanyuinfo: MP `missing-param` 链接已失效 · 返回. Nil keeps 重试 (a root with nothing to go back to).
    var back: (() -> Void)? = nil
    /// mp-states r3: an expired session offers 登录 (MP cy-access-gate login), never a 重试 that cannot succeed.
    var signIn: (() -> Void)? = nil
    var body: some View {
        let kind: CYStateKind = {
            switch issue.kind {
            case .notConfigured: return .offline
            case .signIn, .gone: return .generic
            case .failed: return .failure
            }
        }()
        let detail: Text? = issue.kind == .failed
            ? (issue.serverMessage.map { Text(verbatim: $0) } ?? Text(LocalizedStringKey(issue.fallbackKey)))
            : (issue.kind == .notConfigured ? Text(LocalizedStringKey(issue.fallbackKey)) : nil)
        return CYStateLayout(
            kind: kind,
            title: Text(LocalizedStringKey(issue.titleKey)),
            detail: detail,
            primary: primaryAction,
            primaryStyle: issue.kind == .signIn ? .primary : .secondary
        )
        .accessibilityIdentifier("playerJourney.issue")
    }
    /// 重试 for a failed read; 登录 for an expired session (when a sign-in exists); nothing when the reader is not set up.
    private var primaryAction: (title: LocalizedStringKey, action: () -> Void)? {
        switch issue.kind {
        case .failed: return (title: "action.retry", action: retry)
        case .signIn:
            guard let signIn else { return nil }
            return (title: "auth.signIn", action: signIn)
        case .gone:
            guard let back else { return (title: "action.retry", action: retry) }
            return (title: "playerJourney.parity.detail.goneBack", action: back)
        case .notConfigured: return nil
        }
    }
}
