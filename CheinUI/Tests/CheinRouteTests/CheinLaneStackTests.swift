import Foundation
import Testing
@testable import CheinRoute

@Test func pushAppendsOnlyTheNewRoutes() {
    let step = CheinLanePath.plan(pushed: ["a"], next: ["a", "b"], hostCount: 3, base: 2)
    #expect(step.drop == 0)
    #expect(step.append == ["b"])
}

@Test func pushNeverDropsPagesOtherLanesPushedAboveThisOne() {
    // Topic detail (L17, base 0) pushed checkout; checkout (hosted L11) pushed one page. L17 then pushes tickets.
    let step = CheinLanePath.plan(pushed: ["checkout"], next: ["checkout", "tickets"], hostCount: 2, base: 0)
    #expect(step.drop == 0)
    #expect(step.append == ["tickets"])
}

@Test func popDropsThisLanesEntryAndEverythingAboveIt() {
    let step = CheinLanePath.plan(pushed: ["a", "b"], next: ["a"], hostCount: 5, base: 1)
    #expect(step.drop == 3)
    #expect(step.append.isEmpty)
}

@Test func replacingTheTopDropsThenAppends() {
    let step = CheinLanePath.plan(pushed: ["a", "b"], next: ["a", "c"], hostCount: 3, base: 1)
    #expect(step.drop == 1)
    #expect(step.append == ["c"])
}

@Test func unchangedPathIsANoOp() {
    let step = CheinLanePath.plan(pushed: ["a"], next: ["a"], hostCount: 4, base: 1)
    #expect(step.drop == 0)
    #expect(step.append.isEmpty)
}

@Test func systemBackTrimsTheLanePath() {
    #expect(CheinLanePath.trimmed(pushed: ["a", "b"], hostCount: 2, base: 1) == ["a"])
    #expect(CheinLanePath.trimmed(pushed: ["a", "b"], hostCount: 0, base: 1) == [])
    #expect(CheinLanePath.trimmed(pushed: ["a", "b"], hostCount: 3, base: 1) == nil)
}

/// QA-109: the root reappears (sync) before the lane path hears of the system back. The popped DM must not be pushed
/// again as a blank page; a route pushed after the pop survives.
@Test func syncAfterSystemBackFollowsThePopInsteadOfPushingAgain() {
    #expect(CheinLanePath.following(pop: [], previous: ["chat"], path: ["chat"]) == [])
    #expect(CheinLanePath.following(pop: ["a"], previous: ["a", "chat"], path: ["a", "chat", "next"]) == ["a", "next"])
    #expect(CheinLanePath.following(pop: ["a"], previous: ["a", "chat"], path: ["a"]) == ["a"])
    #expect(CheinLanePath.following(pop: [], previous: ["chat"], path: ["other"]) == ["other"])
}

/// A hosted lane pops one level at a time, whatever pushed the page below its root.
@Test func hostedPopKeepsOnlyThePagesBelow() {
    #expect(CheinLanePath.popped(["a", "b", "c"], at: 1) == ["a"])
    #expect(CheinLanePath.popped(["a", "b"], at: 0) == [])
    #expect(CheinLanePath.popped(["a"], at: 3) == ["a"])
}

/// QA-015: a lane screen that builds its own `NavigationStack` traps SwiftUI once it is shown inside another
/// lane's stack. Lanes use `CheinLaneStack` / `CheinNavigationRoot`; a raw stack is only allowed in content shown by
/// `.sheet`, `.fullScreenCover` or `.popover` (also through the kit's wrappers: `cheinSheet`, `CheinSheetHost`,
/// `L05SheetHost`, `clubSheet`, the lanes' cover helpers) and in `#Preview` or a preview-only view.
/// Each file may hold exactly the counted number of raw stacks: a new raw stack in the same file fails, and so does
/// an entry that is higher than the file needs (lower it when a stack goes).
private let laneStackAllowed: [String: Int] = [
    "CheinRoute/CheinLaneStack.swift": 1, // CheinOwnedStack: the lane stack itself
    // CheinDesign: preview views and the kit's search sheet
    "CheinDesign/CheinDefaultsKit.swift": 1, // CheinDefaultsKitPreview (#Preview only)
    "CheinDesign/CheinFormKit.swift": 3, // CheinSearchSheet (always in .sheet / cheinSheet), CheinFormKitPreview, #Preview
    "CheinDesign/CheinPaperParts.swift": 1, // .sheet inside CheinPaperPartsPreview
    "L01Frame/L01RoamIntroSheets.swift": 1, // L01RoamIntroEntrySheet, .sheet from L01Roam
    "L01Frame/L01RoamMapParts.swift": 2, // L01RoamPaceSheet, L01RoamSearchSheet: .sheet from L01RoamMapScreen
    "L01Frame/L01RoamMapSheets.swift": 1, // L01RoamSheetFrame: inside L01RoamMapSheet / L01RoamShareSheet, both .sheet
    "L02Discover/G1CMerchantIntro.swift": 1, // G1CMIMiniProgramSheet, cheinSheet
    "L02Discover/L02InviteCard.swift": 1, // the invitation, .sheet
    "L03RoamLive/L03TeamInvite.swift": 1, // inline .sheet of L03InviteCardLayer
    "L04Passport/L04SeasonPages.swift": 1, // L04SeasonPreview (#Preview only)
    "L05Journey/AlbumBadges.swift": 1, // BadgeSheet, L05SheetHost (CheinSheetHost)
    "L05Journey/QuestCertView.swift": 1, // QuestCertPreview (#Preview only)
    "L05Journey/RecapPages.swift": 1, // L05RecapPreview (#Preview only)
    "L06Messages/L06TeamInvite.swift": 1, // L06TeamInviteSheet, .sheet
    "L08Clubs/ClubDatesViews.swift": 1, // ClubDatesAddSheet, .sheet (L08MeetupPages)
    "L08Clubs/ClubDetail.swift": 1, // inline .sheet (the invite's meetup)
    "L08Clubs/ClubForms.swift": 1, // L08TitledSheet, inside L08DragSheet's .sheet
    "L08Clubs/L08MeetupKit.swift": 1, // L08ScanCover, .fullScreenCover
    "L08Clubs/L08MeetupPages.swift": 1, // guests, .sheet
    "L08Clubs/MeetupAlbumAdd.swift": 1, // MeetupAlbumAdd, .fullScreenCover / .sheet from MeetupAlbumPage
    "L08Clubs/MeetupAlbumPage.swift": 1, // MeetupAlbumPreview (#Preview only)
    "L08Clubs/MeetupAlbumSheets.swift": 2, // share and hidden sheets, .sheet from MeetupAlbumPage
    "L08Clubs/MeetupAlbumViewer.swift": 2, // the viewer (.fullScreenCover / .sheet) and its remove sheet (.sheet)
    "L09ClubOffice/DirectorMerchants.swift": 2, // merchants and invite sheets, clubSheet from DirectorScreen
    "L09ClubOffice/InviteLogScreen.swift": 2, // #Preview
    "L09ClubOffice/LeadGroupStopView.swift": 1, // leadGroupCover (.fullScreenCover)
    "L09ClubOffice/LiveBoardScreen.swift": 4, // L09LiveBoardTeamDetail (l09TeamCover), 3 × #Preview
    "L09ClubOffice/StationCodesPage.swift": 4, // scanner (stationCodesCover), type sheet (.sheet), 2 × #Preview
    "L10Teams/L10InviteSend.swift": 1, // L10InviteSendSheet, .sheet from TeamDetailView
    "L10Teams/L10PickupTeams.swift": 2, // L10PickupSheetFrame (.sheet), the scanner's inline .fullScreenCover
    "L10Teams/L10ReceivedInvite.swift": 2, // received invite and join code sheets, .sheet from MyTeamsView
    "L10Teams/L10TablesFloor.swift": 1, // one table, l10TablesCover (.fullScreenCover)
    "L10Teams/L10TablesMine.swift": 1, // L10TablesStartSheet, .sheet
    "L11Checkout/ActivityDetailView.swift": 1, // peopleSheet, .sheet
    "L11Checkout/Chrome.swift": 1, // L11InfoSheet, .sheet
    "L11Checkout/L11OfficialOps.swift": 2, // reachSheet and privacySheet, .sheet
    "L11Checkout/OfficialDetailView.swift": 1, // L11CheckInCodeSheet, .sheet
    "L12Passes/LibraryScreen.swift": 1, // L12LibraryDragSheet, CheinSheetHost
    "L12Passes/ParticipationListScreen.swift": 1, // L12RecordSheet, .sheet
    "L15Account/MinorKit.swift": 2, // MinorRulesSheet and the birth picker, .sheet
    "L15Account/ProfilePhoneLink.swift": 1, // DEBUG sample form, cheinSheet from ProfileEditScreen
    "L17Topics/Sheets.swift": 1, // L17SheetRouter, inside CheinSheetHost
    "L18Publish/ARModelImportScreen.swift": 2, // #Preview
    "L18Publish/GameImportScreen.swift": 5, // #Preview
    "L18Publish/PublishActivityScreen.swift": 2, // #Preview
    "L18Publish/Studio2SiteHours.swift": 1, // Studio2SiteDaySheet, .sheet
    "L18Publish/Studio2SiteVisit.swift": 1, // Studio2SiteVisitCover, .fullScreenCover from Studio2SiteScreen
    "L18Publish/Studio2VersionsNote.swift": 1, // Studio2VersionsAppealSheet, .sheet
    "L18Publish/Studio2VersionsScreen.swift": 1, // Studio2VersionsRestoreSheet, .sheet
    "L18Publish/TemplateEditorScreen.swift": 8, // #Preview
    "L18Publish/TopicEditorScreen.swift": 5, // #Preview
    "L19Games/L19CityChannel.swift": 1, // L19CityChannel, L19CityFullPage (.fullScreenCover)
    "L19Games/L19CityLobbySheets.swift": 1, // L19CityLobbySheet, .sheet
    "L19Games/L19CityPetScreen.swift": 1, // L19CityPetSheetView, .sheet
    "L19Games/L19GameReport.swift": 1, // L19GameReportSheet, .sheet (also from About)
    "L20Play/Reveal.swift": 1, // RevealSheet, .sheet
    "L21Collect/L21CabinetViews.swift": 1, // L21CabinetPreview (#Preview only)
    "L21Collect/L21Make.swift": 2, // L21MakePage (sc-make is always l21Cover), L21RulesSheet (cheinSheet)
    "L21Collect/L21Merchant.swift": 1, // L21MerchantPreview (#Preview only)
    "L21Collect/L21Player.swift": 1, // L21PreviewStack (#Preview only)
]

@Test func lanesNeverBuildARawNavigationStack() throws {
    let sources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources")
    var found: [String: [Int]] = [:]
    let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)
    while let file = files?.nextObject() as? URL {
        guard file.pathExtension == "swift" else { continue }
        let relative = String(file.path.dropFirst(sources.path.count + 1))
        for (index, line) in try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n").enumerated() {
            let code = line.trimmingCharacters(in: .whitespaces)
            if !code.hasPrefix("//"), code.contains("NavigationStack(") || code.contains("NavigationStack {") {
                found[relative, default: []].append(index + 1)
            }
        }
    }
    var offenders: [String] = []
    for (file, lines) in found.sorted(by: { $0.key < $1.key }) where lines.count > laneStackAllowed[file, default: 0] {
        offenders.append("\(file): \(lines.count) raw stacks, \(laneStackAllowed[file, default: 0]) allowed, lines \(lines)")
    }
    #expect(offenders.isEmpty, "Use CheinLaneStack / CheinNavigationRoot: \(offenders)")
    var stale: [String] = []
    for (file, allowed) in laneStackAllowed.sorted(by: { $0.key < $1.key }) where found[file, default: []].count < allowed {
        stale.append("\(file): \(allowed) allowed, \(found[file, default: []].count) found")
    }
    #expect(stale.isEmpty, "Lower these allowances: \(stale)")
}
