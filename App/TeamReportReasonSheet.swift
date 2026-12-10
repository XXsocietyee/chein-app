import SwiftUI

/// Report entry from `subpackageRoam/nearby` team sheet (`mt-report` 举报队伍, TEAM-REPORT-01, hengyin 0d681af55).
/// Hidden when no signed-in report access is wired (capability absent => hidden).
@MainActor struct TeamReportEntryButton: View {
    let teamID: Int
    @Environment(\.teamOrientBoardAccess) private var access
    @State private var presented = false
    var body: some View {
        if teamID > 0, let access, access.enabled {
            Button { presented = true } label: {
                Text("mpfresh.teamReport.entry", tableName: "MpFresh")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityLabel(Text("mpfresh.teamReport.title", tableName: "MpFresh"))
            .accessibilityIdentifier("nearby.team.report.\(teamID)")
            .cySheet(isPresented: $presented) { Group { TeamReportReasonSheet(teamID: teamID) }.cySheet() }
        }
    }
}

/// Source `components/cy/team-report-sheet`: pick one of five fixed reasons → submit → receipt / retry.
@MainActor struct TeamReportReasonSheet: View {
    let teamID: Int
    @Environment(\.teamOrientBoardAccess) private var access
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.locale) private var locale
    @State private var selected: Int?
    @State private var state: TeamReportState = .idle
    static let reasonKeys = ["mpfresh.teamReport.reason.ads", "mpfresh.teamReport.reason.illegal", "mpfresh.teamReport.reason.fraud",
                             "mpfresh.teamReport.reason.abuse", "mpfresh.teamReport.reason.other"]
    /// The server reason is the source Chinese label, sent verbatim (same text as the mini-program).
    static let sourceReasons = ["广告或营销骚扰", "色情低俗或违法内容", "诈骗或虚假信息", "辱骂或人身攻击", "其他问题"]

    var body: some View {
        NavigationStack {
            Group {
                switch state {
                case .submitting:
                    ProgressView { Text("mpfresh.teamReport.busy", tableName: "MpFresh") }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityIdentifier("teamReport.busy")
                case .submitted:
                    result(icon: "checkmark.circle.fill", tint: .green, title: "mpfresh.teamReport.ok.title",
                           detail: Text("mpfresh.teamReport.ok.detail", tableName: "MpFresh"),
                           primary: "mpfresh.teamReport.ok.done") { dismiss() }
                        .accessibilityIdentifier("teamReport.ok")
                case .unavailable:
                    if let access, !access.enabled, let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                        signInRequired(signIn)
                    } else {
                        failedReceipt(networkWhy, identifier: "teamReport.unavailable")
                    }
                case .failed(let error):
                    if error == .unauthorized, let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                        signInRequired(signIn)
                    } else {
                        failedReceipt(whyText(error))
                    }
                case .idle:
                    picker
                }
            }
            .socialLiquidCanvas()
            .navigationTitle(Text("mpfresh.teamReport.title", tableName: "MpFresh"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if state == .idle {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: { Text("mpfresh.teamReport.cancel", tableName: "MpFresh") }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button { Task { await submit() } } label: { Text("mpfresh.teamReport.submit", tableName: "MpFresh") }
                            .disabled(selected == nil)
                            .accessibilityIdentifier("teamReport.submit")
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(state == .submitting)
    }

    /// Single choice (std-refs 12-10 Liquid Dark): one grouped card, one row per reason, no dividers; the chosen row
    /// keeps the lighter inset highlight and a checkmark.
    private var picker: some View {
        ScrollView {
            CYGroupedCard {
                ForEach(Self.reasonKeys.indices, id: \.self) { index in
                    Button { selected = index } label: {
                        TeamReportReasonRow(key: Self.reasonKeys[index], isSelected: selected == index)
                    }
                    .buttonStyle(CYGroupedRowPressStyle(isSelected: selected == index))
                    .accessibilityAddTraits(selected == index ? [.isSelected] : [])
                    .accessibilityIdentifier("teamReport.reason.\(index)")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
    }

    /// Fail receipt (`cy-result-sheet` kind=fail): 重试 returns to the reason list; 取消 closes.
    private func failedReceipt(_ why: String, identifier: String = "teamReport.fail") -> some View {
        result(icon: "xmark.octagon", tint: .red, title: "mpfresh.teamReport.fail.title",
               detail: Text(verbatim: why), primary: "mpfresh.teamReport.retry", showsCancel: true) {
            selected = nil
            state = .idle
        }
        .accessibilityIdentifier(identifier)
    }

    private func result(icon: String, tint: Color, title: String, detail: Text, primary: String,
                        showsCancel: Bool = false, action: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label {
                Text(LocalizedStringKey(title), tableName: "MpFresh")
            } icon: {
                Image(systemName: icon).foregroundStyle(tint)
            }
        } description: {
            detail
        } actions: { CYStateActions {
            Button(action: action) {
                Text(LocalizedStringKey(primary), tableName: "MpFresh")
            }
            .buttonStyle(.cy(.primary, fullWidth: false))
            if showsCancel {
                Button { dismiss() } label: { Text("mpfresh.teamReport.cancel", tableName: "MpFresh") }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
            }
        } }
    }

    /// Signed out (k60-states #588): the primary action is 登录 via the root sign-in, not a retry that fails the same way.
    private func signInRequired(_ signIn: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label {
                Text("mpfresh.teamReport.fail.title", tableName: "MpFresh")
            } icon: {
                Image(systemName: "person.crop.circle").foregroundStyle(.secondary)
            }
        } description: {
            Text("mpfresh.teamReport.fail.login", tableName: "MpFresh")
        } actions: { CYStateActions {
            Button("mp.common.signIn") { dismiss(); signIn() }
                .buttonStyle(.cy(.primary, fullWidth: false))
                .accessibilityIdentifier("teamReport.signIn")
            Button { dismiss() } label: { Text("mpfresh.teamReport.cancel", tableName: "MpFresh") }
                .buttonStyle(.cy(.secondary, fullWidth: false))
        } }
        .accessibilityIdentifier("teamReport.fail")
    }

    /// `fail` / `successStatusAbnormal`: the sheet always shows this sentence, not the transport payload.
    private var networkWhy: String {
        appLocalized("teamReport.why.network", locale: locale)
    }

    /// L09-074: a missing team id fails in the sheet, before the request.
    private var missingTeamWhy: String {
        appLocalized("teamReport.why.missingTeam", locale: locale)
    }

    /// Business rejection: the server `msg`, or 举报没有提交成功，请稍后再试 when `msg` is empty.
    private func whyText(_ failure: TeamReportFailure) -> String {
        switch failure {
        case .invalid:
            return teamID > 0 ? appLocalized("im.reportPeer.failed.default", locale: locale) : missingTeamWhy
        case .rejected(let message):
            if let message, !message.isEmpty { return message }
            return appLocalized("im.reportPeer.failed.default", locale: locale)
        case .unauthorized, .unavailable, .network:
            return networkWhy
        }
    }

    private func submit() async {
        guard state != .submitting, let selected, Self.sourceReasons.indices.contains(selected) else { return }
        if teamID <= 0 {
            state = .failed(.invalid)
            return
        }
        state = .submitting
        state = await TeamReportSubmission.run(access: access, teamID: teamID, reason: Self.sourceReasons[selected])
    }
}

/// One reason row on the grouped card: 17 pt title, checkmark when chosen, at least 64 pt tall.
private struct TeamReportReasonRow: View {
    let key: String
    let isSelected: Bool

    var body: some View {
        HStack(spacing: CYDS.Space.x4) {
            Text(LocalizedStringKey(key), tableName: "MpFresh")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CYDS.Space.x2)
            if isSelected {
                Image(systemName: "checkmark")
                    .cyText(.body, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x2)
        .frame(maxWidth: .infinity, minHeight: CYLiquid.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }
}
