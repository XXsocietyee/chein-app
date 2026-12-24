import CoreGraphics
import Testing
@testable import L10Teams

/// The received invitation: its row without an inviter, and the height it opens at.
@Suite struct L10InviteSheetTests {
    private var live: L10ReceivedInvite {
        L10ReceivedInvite(id: "live-3-A", teamID: 3, code: "A", teamTitle: "三队 · 苏河", joined: 2, capacity: 4,
                          expiresText: "23 小时后过期")
    }

    @Test func withoutAnInviterTheTeamIsNamedOnce() {
        #expect(live.headline.zh == "邀请你加入")
        #expect(live.rowSubtitle == "三队 · 苏河")
        #expect(L10ReceivedInvite.sample.headline.zh == "林夏邀请你加入")
    }

    @Test func theSheetGrowsWithWhatItShows() {
        let short: CGFloat = live.openingHeight(line: 22, hasCaption: true)
        let full: CGFloat = L10ReceivedInvite.sample.openingHeight(line: 22, hasCaption: true)
        #expect(short == 439)
        #expect(full == 529)
        #expect(live.openingHeight(line: 22, hasCaption: false) < short)
        #expect(live.openingHeight(line: 30, hasCaption: true) > short)
    }
}
