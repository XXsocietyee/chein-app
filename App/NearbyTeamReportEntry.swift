import SwiftUI

/// TEAM-REPORT-01 (mini-program subpackageRoam/nearby + my-teams): 「举报队伍」 on the nearby team card,
/// the same `team-report-sheet` as team detail (`TeamReportReasonSheet` → POST /api/team/report).
/// Hidden for the viewer's own team (leader) and when no report access is wired.
@MainActor struct NearbyTeamReportButton: View {
    let teamID: Int
    let leader: Bool
    @Environment(\.teamOrientBoardAccess) private var access
    @State private var presented = false
    var body: some View {
        if !leader, teamID > 0, let access, access.enabled {
            Button { presented = true } label: {
                Text("nearby.team.report")
                    .cyText(.meta).foregroundStyle(CYColor.textTertiary).underline()
                    .frame(minHeight: CYSpacing.minTouchTarget)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("nearby.team.reportA11y"))
            .accessibilityIdentifier("nearby.team.report.\(teamID)")
            .cySheet(isPresented: $presented) { TeamReportReasonSheet(teamID: teamID) }
        }
    }
}
