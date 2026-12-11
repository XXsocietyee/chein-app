import SwiftUI

/// Mini event-ops series copy around the existing draft bindings. It never submits or validates for the command.
@MainActor struct ClubOpsEventSeriesFields: View {
    let operation: ClubGovernanceMutation
    @Binding var capacity: String
    @Binding var waitlist: Bool
    /// CLB-event-ops-06 (MP event-ops wxml:253, js:581): the selected topic's facts from the eventTopics read.
    /// A multi-ticket topic (`sessionTicketCount > 1`) keeps each ticket's capacity, so the field is hidden.
    var topicFact: ClubOpsEventTopicFact? = nil
    var body: some View {
        if operation == .updateSeries {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("clubOpsEvent.edit.locked", tableName: "ClubOpsEvent")
                    .cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    .accessibilityIdentifier("clubOpsEvent.edit.locked")
                Text("clubOpsEvent.series.note", tableName: "ClubOpsEvent")
                    .cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                Text("clubOpsEvent.refundAnchor", tableName: "ClubOpsEvent")
                    .cyText(.caption).foregroundStyle(CYDS.Tone.text3)
            }
        } else if operation == .createSeries {
            // vf 12-11 (MP `.section-note` / `.field-label-value`): caption tertiary notes.
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("clubOpsEvent.recurrence.note", tableName: "ClubOpsEvent")
                    .cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                Text("clubOpsEvent.refundAnchor", tableName: "ClubOpsEvent")
                    .cyText(.caption).foregroundStyle(CYDS.Tone.text3)
            }
            // CLB-G15 (MP event-ops wxml:200 `.section-note--warning`): the selected topic cannot take online payment
            // for priced sessions — a warning-colour caption, no glyph.
            if let notice = topicFact?.paymentNotice, !notice.isEmpty {
                Text("club.eventOps.paymentNotice")
                    .cyText(.caption)
                    .foregroundStyle(CYColor.warningText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("clubOpsEvent.paymentNotice")
            }
            // CLB-r10-nat-event-ops-04: 容量 and 候补 are their own Section (ClubOpsEventCapacitySection).
        }
    }
}

/// CLB-r10-nat-event-ops-04 (MP event-ops wxml:253 人数上限 + 候补): Revolut 4-state capacity input + waitlist toggle.
@MainActor struct ClubOpsEventCapacitySection: View {
    @Environment(\.locale) private var locale
    @Binding var capacity: String
    @Binding var waitlist: Bool
    /// CLB-event-ops-06: a multi-ticket topic keeps each ticket's capacity, so the field is hidden.
    let showsCapacity: Bool
    private var capacityInvalid: Bool { ClubOpsEventInput.capacityInvalid(capacity) }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            // vf 12-11 (MP event-ops wxml:252 `.section-title`): 容量与候补 is a 36 rpx / 800 section title.
            ClubOpsEventMPSectionTitle(text: Text("clubOpsEvent.section.capacity", tableName: "ClubOpsEvent"))
            if showsCapacity {
                CYRevolutField(
                    label: appLocalized("club.gov.field.capacity", locale: locale),
                    text: $capacity,
                    placeholder: String(localized: LocalizedStringResource("clubOpsEvent.capacity.placeholder", table: "ClubOpsEvent", locale: locale)),
                    helper: String(localized: LocalizedStringResource("clubOpsEvent.capacity.note", table: "ClubOpsEvent", locale: locale)),
                    errorMessage: capacityInvalid ? String(localized: LocalizedStringResource("clubOpsEvent.capacity.invalid", table: "ClubOpsEvent", locale: locale)) : nil,
                    keyboard: .numberPad
                )
                .accessibilityIdentifier("club.gov.input.capacity")
                if capacityInvalid {
                    Color.clear.frame(width: 1, height: 1)
                        .accessibilityLabel(Text("clubOpsEvent.capacity.invalid", tableName: "ClubOpsEvent"))
                        .accessibilityIdentifier("clubOpsEvent.capacity.invalid")
                }
                Text("clubOpsEvent.capacity.help", tableName: "ClubOpsEvent")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // vf 12-11 (MP event-ops wxss `.switch-row`): no card — a 100 rpx row under a hairline, 4 rpx sides, the
            // body-size bold 满员后开启候补 and the switch, 24 rpx below the field above.
            VStack(spacing: 0) {
                Divider().overlay(CYDS.Tone.hairline)
                Toggle(isOn: $waitlist) {
                    Text("club.gov.field.waitlistEnabled")
                        .cyText(.bodyCompact, weight: .bold)
                        .foregroundStyle(CYDS.Tone.text)
                }
                .padding(.horizontal, ClubMP.rpx(4))
                .frame(minHeight: ClubMP.rpx(100))
                .accessibilityIdentifier("club.gov.input.waitlistEnabled")
            }
            .padding(.top, CYDS.Space.x1)
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }
}

/// Explains the existing offer field; the hidden value still goes through the command's 5...1440 check.
@MainActor struct ClubOpsEventOfferHelp: View {
    let minutes: String
    let visible: Bool
    private var offerReadout: String? {
        guard let value = Int(minutes.trimmingCharacters(in: .whitespaces)) else { return nil }
        let text = ClubEventOpsFormRules.offerWindowText(minutes: value)
        return text.isEmpty ? nil : text
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            if visible {
                // CLB-event-ops-06 (MP event-ops wxml:264, js:233 offerWindowText): the 候补认领时长 readout, e.g. 「1 天」.
                if let readout = offerReadout {
                    Text(verbatim: readout)
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityIdentifier("clubOpsEvent.offer.readout")
                }
                Text("clubOpsEvent.offer.placeholder", tableName: "ClubOpsEvent")
                    .cyText(.caption).foregroundStyle(CYDS.Tone.text3)
                Text("clubOpsEvent.offer.help", tableName: "ClubOpsEvent")
                    .cyText(.caption).foregroundStyle(CYDS.Tone.text3)
            }
            if ClubOpsEventInput.offerInvalid(minutes) {
                Text("clubOpsEvent.offer.invalid", tableName: "ClubOpsEvent")
                    .cyText(.caption).foregroundStyle(CYDS.Tone.danger)
                    .accessibilityIdentifier("clubOpsEvent.offer.invalid")
            }
        }
    }
}

/// Reason input for cancel/correct with the mini placeholder and inline range message.
/// CLB-r10-nat-event-ops-04: Revolut 4-state multi-line text area with inline validation.
@MainActor struct ClubOpsEventReasonField: View {
    @Environment(\.locale) private var locale
    let operation: ClubGovernanceMutation
    @Binding var reason: String
    private var cancel: Bool { operation == .cancelOccurrence }
    private var invalid: Bool {
        !reason.isEmpty && (cancel ? ClubOpsEventInput.cancelReasonInvalid(reason) : ClubOpsEventInput.correctionReasonInvalid(reason))
    }
    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            CYRevolutTextArea(
                label: appLocalized("club.gov.field.reason", locale: locale),
                text: $reason,
                placeholder: String(localized: LocalizedStringResource(
                    cancel ? "clubOpsEvent.cancel.placeholder" : "clubOpsEvent.correct.placeholder",
                    table: "ClubOpsEvent",
                    locale: locale
                )),
                helper: cancel ? String(localized: LocalizedStringResource("clubOpsEvent.cancel.subtitle", table: "ClubOpsEvent", locale: locale)) : nil,
                errorMessage: invalid ? String(localized: LocalizedStringResource(
                    cancel ? "clubOpsEvent.cancel.reasonInvalid" : "clubOpsEvent.correct.reasonInvalid",
                    table: "ClubOpsEvent",
                    locale: locale
                )) : nil,
                minHeight: 96
            )
            .textInputAutocapitalization(.never).autocorrectionDisabled()
            .accessibilityIdentifier("club.gov.input.reason")
            if invalid {
                Color.clear.frame(width: 1, height: 1)
                    .accessibilityLabel(Text(cancel ? "clubOpsEvent.cancel.reasonInvalid" : "clubOpsEvent.correct.reasonInvalid", tableName: "ClubOpsEvent"))
                    .accessibilityIdentifier("clubOpsEvent.reason.invalid")
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }
}

struct ClubOpsEventVisibility: ViewModifier {
    let visible: Bool
    @ViewBuilder func body(content: Content) -> some View { if visible { content } }
}
extension View {
    func clubOpsEventVisible(_ visible: Bool) -> some View { modifier(ClubOpsEventVisibility(visible: visible)) }
}

enum ClubOpsEventFormCopy {
    static func title(_ route: ClubGovernanceFormRoute) -> Text {
        if route.operation == .correctAttendance, let arrived = route.seed["arrived"]?.bool {
            return Text(arrived ? "clubOpsEvent.correct.toArrived" : "clubOpsEvent.correct.toAbsent", tableName: "ClubOpsEvent")
        }
        // Mini roles page: the button reads 分配 under the 分配固定角色 section, so the sheet keeps the section name.
        if route.operation == .assignRole { return Text("clubOpsGov.roles.assign.title", tableName: "ClubOpsGovernance") }
        // CLB-group-code-04 (fix-r3-club-b): MP sheet title 活动核验团码.
        if route.operation == .issueGroupCode { return Text("clubR3b.groupCode.title") }
        // pages/club/notify cy-page-title is 群发通知 (de13d8e3), catalog club.gov.audienceCounts.
        if route.operation == .sendNotification { return Text("club.gov.audienceCounts") }
        return Text(LocalizedStringKey("club.gov.action." + route.operation.rawValue))
    }
}

/// CLB-event-ops-06: the eventTopics fact for the topic a create-series form was opened from.
/// Set by ClubSeriesCreationPresentationOwner; nil keeps the capacity field (the MP default ticketCount 1).
private struct ClubOpsEventTopicFactKey: EnvironmentKey {
    static let defaultValue: ClubOpsEventTopicFact? = nil
}
extension EnvironmentValues {
    var clubOpsEventTopicFact: ClubOpsEventTopicFact? {
        get { self[ClubOpsEventTopicFactKey.self] }
        set { self[ClubOpsEventTopicFactKey.self] = newValue }
    }
}
