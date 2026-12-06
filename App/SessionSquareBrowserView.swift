import SwiftUI

/// Session publisher tears down every private Square destination on account/epoch change.
@MainActor struct SessionSquareBrowserView: View {
    @ObservedObject var session: AppSession
    let onClose: (() -> Void)?
    let onSignIn: () -> Void
    var embedsNavigationStack = true
    var body: some View {
        SquareBrowserView(reader: session.squareReader, accountReader: session.socialAccountReader,
            actions: session.socialActionCoordinator, workspace: session.squareWorkspace(),
            governance: session.squareGovernance(), governanceAccess: { session.squareGovernanceAccess(postID: $0) },
            onSignIn: onSignIn, upcomingReader: session.officialEventReader,
            upcomingDestination: { AnyView(OfficialEventDetailView(id: $0, reader: session.officialEventReader, actions: session.officialActionCoordinator)) },
            reportProgressDestination: { AnyView(SquareReportProgressView(session: session)) },
            onClose: onClose, embedsNavigationStack: embedsNavigationStack)
            .environment(\.squareReportContext, session.squareReportContext())
            .environment(\.squareClubDestination, { (id: Int) -> AnyView in
                AnyView(ClubDetailView(id: id, reader: session, onSignIn: onSignIn, actionCoordinator: session.clubActionCoordinator, management: session.clubManagementContext, community: session.clubCommunityContext, publicRoster: session.clubPublicRosterReader))
            })
            .id(session.sessionRevision).privacySensitive()
    }
}
