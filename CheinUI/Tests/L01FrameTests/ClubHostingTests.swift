import CheinRoute
import Testing
@testable import L01Frame

// club-links-1224: no 创建俱乐部 / 成为主理人 where creating a club is closed (US market); as drawn where it is open.

@MainActor @Suite struct ClubHostingTests {
    @Test func plusMenuOfTheClubsRoot() {
        // Open: both rows, so the ＋ stays.
        #expect(L01ClubHosting.menuPages(open: true) == ["club-create", "club-apply"])
        // Closed: no row; the empty menu goes together with its ＋.
        #expect(L01ClubHosting.menuPages(open: false).isEmpty)
    }

    @Test func emptyStateOfTheClubsRoot() {
        // 推荐 and 附近: 创建俱乐部 while open, nothing where closed (the title stays).
        for tab in [0, 2] {
            #expect(L01ClubHosting.emptyAction(tab: tab, open: true) == .create)
            #expect(L01ClubHosting.emptyAction(tab: tab, open: false) == nil)
        }
        // 我加入的 keeps its other action, 去看推荐, either way.
        #expect(L01ClubHosting.emptyAction(tab: 1, open: true) == .recommended)
        #expect(L01ClubHosting.emptyAction(tab: 1, open: false) == .recommended)
    }

    @Test func createButtonOfTheChannelRail() {
        var ran = 0
        let open = U3ChannelLiveRoot.create(open: true) { ran += 1 }
        #expect(open != nil)
        open?()
        #expect(ran == 1)
        let closed = U3ChannelLiveRoot.create(open: false) { ran += 1 }
        #expect(closed == nil)
    }

    @Test func withoutAProviderEverythingStaysAsDrawn() {
        // Previews and the review host have no provider: the entries are drawn.
        if L01Live.provider == nil { #expect(L01Live.clubHostingOpen) }
    }
}
