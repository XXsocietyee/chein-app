import SwiftUI

@MainActor struct NativeChannelReportSheet: View {
    @Environment(\.themeDomain) private var domain
    @Environment(\.locale) private var locale
    let owner: NativeChannelReportFlow
    @Environment(\.dismiss) private var dismiss
    private var noteTooLong: Bool { owner.note.utf16.count > 500 }
    private var noteBinding: Binding<String> {
        Binding(get: { owner.note }, set: { owner.select(reason: owner.selectedReason, note: $0) })
    }
    var body: some View {
        // std-refs 12-10 Liquid Dark: grouped cards + capsule field on the ambient canvas (no default Form);
        // the one white primary rides above the safe area / keyboard and spins while the report is sent.
        NavigationStack {
            Group {
                if owner.isCurrent {
                    ScrollView {
                        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                            stateContent
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, CYDS.Space.x4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .cyBottomCTA {
                        if owner.state == .reviewing || owner.state == .submitting {
                            Button { Task { await owner.submit() } } label: {
                                Text("d7.channelReport.submit").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(CYDSButtonStyle(kind: .primary, isLoading: owner.state == .submitting))
                            .disabled(owner.state != .reviewing || !owner.canSubmit || owner.selectedReason == nil || noteTooLong)
                        }
                    }
                } else {
                    CYEmptyState(systemImage: "lock.shield", "d7.channelReport.unavailable")
                }
            }
            .nativeChannelFlowPage()
            .navigationTitle(Text("d7.channelReport.title")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("action.close") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder private var stateContent: some View {
        switch owner.state {
        case .reviewing, .submitting:
            CYGroupedCard {
                LabeledContent {
                    Picker(selection: Binding(get: { owner.selectedReason }, set: { owner.select(reason: $0, note: owner.note) })) {
                        Text("d7.channelReport.choose").tag(Optional<NativeChannelReportReason>.none)
                        ForEach(NativeChannelReportReason.allCases) { reason in
                            Text(NativeChannelReportPresentation.reasonKey(reason)).tag(Optional(reason))
                        }
                    } label: { Text("d7.channelReport.reason") }
                    .labelsHidden()
                } label: { Text("d7.channelReport.reason") }
                .disabled(owner.state == .submitting)
                .padding(.horizontal, CYDS.Space.x4).padding(.vertical, CYDS.Space.x2)
            }
            CYField(
                label: appLocalized("d7.channelReport.note", locale: locale),
                text: noteBinding,
                multiline: true,
                errorText: noteTooLong ? appLocalized("d7.channelReport.noteTooLong", locale: locale) : nil,
                isDisabled: owner.state == .submitting
            )
        case .reading:
            CYGroupedCard {
                ProgressView { Text("d7.channelReport.submit") }.frame(maxWidth: .infinity)
                    .padding(.horizontal, CYDS.Space.x4).padding(.vertical, CYDS.Space.x2)
            }
        case .unknown:
            CYGroupedCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    NativeChannelFlowNotice(title: Text("d7.channelReport.unknown"), symbol: "clock.arrow.circlepath")
                    if let reason = owner.selectedReason {
                        LabeledContent { Text(NativeChannelReportPresentation.reasonKey(reason)) } label: { Text("d7.channelReport.reason") }
                    }
                }
                .padding(.horizontal, CYDS.Space.x4).padding(.vertical, CYDS.Space.x2)
            }
            Button { Task { await owner.recover() } } label: { Text("d7.channelReport.check").frame(maxWidth: .infinity) }
                .buttonStyle(CYDSButtonStyle(kind: .primary))
                .disabled(!owner.canRecover)
            Button { Task { await owner.submit() } } label: { Text("d7.channelReport.retry").frame(maxWidth: .infinity) }
                .buttonStyle(CYDSButtonStyle(kind: .secondary))
                .disabled(!owner.canSubmit)
        case .acknowledged(_, let status):
            CYGroupedCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Label("d7.channelReport.submitted", systemImage: "checkmark.circle")
                    LabeledContent { NativeChannelReportPresentation.status(status) } label: { Text("d7.channelReport.status") }
                }
                .padding(.horizontal, CYDS.Space.x4).padding(.vertical, CYDS.Space.x2)
            }
        case .unavailable:
            NativeChannelFlowNotice(title: Text("d7.channelReport.unavailable"), symbol: "lock.shield")
        case .idle:
            Text("d7.channelReport.idle")
        }
    }
}

/// Display only. Server reason and status values are never derived from this copy.
@MainActor enum NativeChannelReportPresentation {
    static func reasonKey(_ reason: NativeChannelReportReason) -> LocalizedStringKey {
        switch reason {
        case .dangerous: return "d7.channelReport.reason.dangerous"
        case .minorSafety: return "d7.channelReport.reason.minorSafety"
        case .selfHarm: return "d7.channelReport.reason.selfHarm"
        case .sexualContent: return "d7.channelReport.reason.sexualContent"
        case .harassment: return "d7.channelReport.reason.harassment"
        case .hate: return "d7.channelReport.reason.hate"
        case .fraud: return "d7.channelReport.reason.fraud"
        case .impersonation: return "d7.channelReport.reason.impersonation"
        case .falseInformation: return "d7.channelReport.reason.falseInformation"
        case .spam: return "d7.channelReport.reason.spam"
        case .privacy: return "d7.channelReport.reason.privacy"
        case .intellectualProperty: return "d7.channelReport.reason.intellectualProperty"
        case .other: return "d7.channelReport.reason.other"
        }
    }
    /// Known server statuses read from the report table; anything else shows "—".
    @ViewBuilder static func status(_ status: String) -> some View {
        if ["ACCEPTED", "DUPLICATE", "PENDING", "REJECTED"].contains(status) {
            Text(LocalizedStringKey("status." + status), tableName: "NativeChannelReport")
        } else {
            Text(verbatim: "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil))
        }
    }
}
