import Testing
@testable import L08Clubs

/// Point 1 (12-22): a live owner's 管理 tab shows no sample section.
@Test func liveOwnerGetsNoSampleFolds() {
    #expect(L08ManageLive.ownerFolds(owner: true, live: true).isEmpty)
    #expect(L08ManageLive.ownerFolds(owner: false, live: true).isEmpty)
    #expect(L08ManageLive.ownerFolds(owner: true, live: false) == ["editions", "merchants", "coop-pool", "received", "sent"])
}

@Test func liveOwnerOverviewShowsOnlyTheProjectCount() {
    #expect(L08ManageLive.overviewStats(live: true) == ["projects"])
    #expect(L08ManageLive.overviewStats(live: false).count == 4)
}

/// The live owner state `owner` no longer lands on 邀请商家, whose button opens the sample merchants.
@Test func liveOwnerStageNeverPointsAtASampleFold() {
    #expect(L08ManageLive.stage(L08Role(state: "owner"), live: true) == .run)
    #expect(L08ManageLive.stage(L08Role(state: "owner"), live: false) == .invite)
    #expect(L08ManageLive.stage(L08Role(state: "manage-empty"), live: true) == .publish)
    #expect(L08ManageLive.stage(L08Role(state: "admin"), live: true) == .admin)
    #expect(L08ManageLive.stage(L08Role(state: "normal"), live: true) == nil)
}

@Test func liveManagerSheetsDropTheSampleEntries() {
    #expect(!L08ManageLive.scanShown(true, live: true))
    #expect(L08ManageLive.scanShown(true, live: false))
    #expect(!L08ManageLive.historyShown(edited: true, live: true))
    #expect(L08ManageLive.historyShown(edited: true, live: false))
    #expect(!L08ManageLive.sessionNotifyShown(live: true))
    #expect(!L08ManageLive.sessionRolesShown(live: true))
    #expect(L08ManageLive.sessionRolesShown(live: false))
}

/// Point 5 (12-22): a live 管理 · 项目 row opens the same theme page as the 活动 tab, with the row's own id.
@Test func liveProjectRowOpensTheThemePageLikeTheEventsTab() {
    let project = L08ManageLive.projectRoute(id: "57", clubID: "12", live: true)
    #expect(project == L08ManageLive.themeRoute(id: "57", clubID: "12", live: true))
    #expect(project.page == "topic-detail")
    #expect(project.params["id"] == "57")
    #expect(project.params["clubId"] == "12")
    #expect(L08ManageLive.projectRoute(id: "a1", clubID: "bund", live: false).page == "club-topic-detail")
    #expect(L08ManageLive.themeRoute(id: "a1", clubID: "bund", live: false).page == "activity-detail")
}

/// A live row with no cover gets the shared stand-in (no address), never a bundled sample path.
@Test func liveProjectPictureUsesTheRemoteCoverOrTheStandIn() {
    #expect(L08ManageLive.remoteCover("https://example.invalid/c.jpg")?.absoluteString == "https://example.invalid/c.jpg")
    #expect(L08ManageLive.remoteCover("") == nil)
    #expect(L08ManageLive.remoteCover("clubs-a/mer1.jpg") == nil)
}
