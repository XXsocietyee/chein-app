import Foundation
import Testing
import CheinDesign
@testable import L10Teams

// Repair pass 12-26 (team-create, team-detail, team-join, my-teams): the rules below are drawn nowhere, so a mistake
// would pass unseen.

private func preview(status: L10InviteStatus, ticket: Bool = false, expired: Bool = false) -> L10InvitePreviewData {
    L10InvitePreviewData(teamID: 7, code: "AB12", title: "T", joinedCount: 2, maxMembers: 4, publicRecruitment: nil,
                         inviteExpiresText: nil, status: status, ticketRequired: ticket, expired: expired)
}

private func registration(_ id: Int) -> L10TeamRegistrationData {
    L10TeamRegistrationData(id: id, activityID: 100 + id, title: "S\(id)", subtitle: "", started: false)
}

@Test func refusedJoinStopsOfferingJoin() {
    #expect(L10ReceivedInvite.status(after: .full) == .full)
    #expect(L10ReceivedInvite.status(after: .ended) == .expired)
    #expect(L10ReceivedInvite.status(after: .ticketRequired) == .ticket)
}

@Test func otherJoinAnswersKeepTheInvitation() {
    #expect(L10ReceivedInvite.status(after: .joined(teamID: 7)) == nil)
    #expect(L10ReceivedInvite.status(after: .unknown) == nil)
    #expect(L10ReceivedInvite.status(after: .notSent) == nil)
    #expect(L10ReceivedInvite.status(after: .signedOut) == nil)
    #expect(L10ReceivedInvite.status(after: .rejected(message: nil, code: nil)) == nil)
}

@Test func retryKeepsThePickedSession() {
    let rows: [L10TeamRegistrationData] = [registration(1), registration(2), registration(3)]
    #expect(TeamCreateLiveView.restoredPick(rows, previous: registration(2))?.id == 2)
    #expect(TeamCreateLiveView.restoredPick(rows, previous: nil)?.id == 1)
    // A session no longer offered falls back to the first one.
    #expect(TeamCreateLiveView.restoredPick(rows, previous: registration(9))?.id == 1)
    #expect(TeamCreateLiveView.restoredPick([], previous: registration(2)) == nil)
}

@Test func invitationStatusPrecedence() {
    // Already on the team wins over everything; an expired invitation is never offered as full or joinable.
    #expect(L10ReceivedInvite.live(preview(status: .member, expired: true)).status == .member)
    #expect(L10ReceivedInvite.live(preview(status: .full, expired: true)).status == .expired)
    #expect(L10ReceivedInvite.live(preview(status: .ended)).status == .expired)
    #expect(L10ReceivedInvite.live(preview(status: .full, ticket: true)).status == .full)
    #expect(L10ReceivedInvite.live(preview(status: .open, ticket: true)).status == .ticket)
    #expect(L10ReceivedInvite.live(preview(status: .open)).status == .open)
}

@Test func expiryCountdownEndsAtTheExpiry() {
    let now = Date(timeIntervalSince1970: 1_000_000)
    var invite: L10ReceivedInvite = L10ReceivedInvite.live(preview(status: .open))
    invite.expiresAt = now.addingTimeInterval(-1)
    #expect(invite.expiry(.zh, now: now) == nil)
    invite.expiresAt = now.addingTimeInterval(30)
    #expect(invite.expiry(.zh, now: now) == "1 分钟后过期")
    invite.expiresAt = now.addingTimeInterval(25 * 3600)
    #expect(invite.expiry(.en, now: now) == "Expires in 1 day")
}
