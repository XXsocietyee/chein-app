import Testing
@testable import L16Growth

/// 收集册: no 邮票 tab while the stamp write is closed; the panes follow the tabs' meaning.
@Test func badgeWallLeavesOutStampsWhileTheGateIsClosed() {
    #expect(L16BadgeWallTab.tabs(stampsOpen: true) == [.medals, .stamps, .collection])
    #expect(L16BadgeWallTab.tabs(stampsOpen: false) == [.medals, .collection])
    #expect(L16BadgeWallTab.tabs(stampsOpen: false)[1] == .collection)
}
