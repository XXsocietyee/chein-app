import Foundation
import Testing
@testable import L08Clubs

enum L08ClubsContract {
    static let ids = [
        "club-detail",
        "club-members",
        "club-mine",
        "club-badges",
        "club-apply",
        "club-create",
        "club-edit",
        "club-enroll",
        "club-join-requests",
        "club-roles",
        "club-group-code",
        "club-notify",
        "club-transfer",
        "club-ai-plan",
        "club-event",
        "club-calendar",
        "meetup-checkin"
        , "meetup-album"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L08Clubs.pages.map(\.id) == L08ClubsContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L08Clubs.pages.count == L08ClubsContract.ids.count)
    for page in L08Clubs.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func clubFixturesNeverSupplyARecordToTheHost() {
    for id in ["club-detail", "club-members", "club-badges", "club-mine"] {
        #expect(L08Clubs.sessionPath(for: id) == "pages/talent/list/index")
    }
    for id in ["club-edit", "club-join-requests", "club-roles", "club-group-code", "club-notify", "club-transfer", "club-ai-plan"] {
        #expect(L08Clubs.sessionPath(for: id) == "pages/club/workbench/index")
    }
}

/// QA-390: a row of a menu sheet acts after the sheet has closed; the system drops a dialog presented before that.
@Test func clubMenuRowsActAfterTheirSheetHasClosed() throws {
    let file = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/L08Clubs/ClubDetail.swift")
    let text = try String(contentsOf: file, encoding: .utf8)
    let menus = text.components(separatedBy: "L08DtMenuList(").count - 1
    let waiting = text.components(separatedBy: "items: afterClosing(").count - 1
    #expect(menus == 6)
    #expect(waiting == menus)
}
