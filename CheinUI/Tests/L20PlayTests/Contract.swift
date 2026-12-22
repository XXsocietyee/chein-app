import Testing
@testable import L20Play

enum L20PlayContract {
    static let ids = [
        "play-kit",
        "play-arrive",
        "play-scan",
        "play-proof",
        "play-lead",
        "play-sensor",
        "play-merchant",
        "play-circle",
        "play-hub",
        "play-recap",
        "fe-play",
        "free-explore",
        "poi-challenge",
        "playkit-holder",
        "studio2-test",
        "station-reveal",
        "ar-reveal"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L20Play.pages.map(\.id) == L20PlayContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L20Play.pages.count == L20PlayContract.ids.count)
    for page in L20Play.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func hostedPlayStartsFromOwnedRecordsWithoutFixtureIDs() {
    let entries = [
        "play-arrive": "participation-list", "play-scan": "participation-list",
        "play-proof": "participation-list", "play-merchant": "participation-list",
        "play-circle": "play-circle", "poi-challenge": "poi-challenge", "play-recap": "roam-history",
        "play-lead": "my-teams", "fe-play": "order-list", "free-explore": "order-list"
    ]
    for page in L20Play.pages {
        #expect(L20Play.entry(for: page.id, hosted: true) == entries[page.id])
        #expect(L20Play.entry(for: page.id, hosted: false) == nil)
    }
}

@Test func hostedKitsRequireARealStationForScanningAndProofOnly() throws {
    let kits = try #require(L20Play.pages.first { $0.id == "play-kit" })
    for kit in kits.states {
        #expect(L20Play.needsStation(kit, hosted: true) == ["scan", "photo"].contains(kit))
        #expect(!L20Play.needsStation(kit, hosted: false))
    }
}

@Test func localSensorResultsRequireACompletedTask() {
    #expect(L20Play.sensorState("done", hosted: true, completed: false) == "list")
    #expect(L20Play.sensorState("done", hosted: true, completed: true) == "done")
    #expect(L20Play.sensorState("done", hosted: false, completed: false) == "done")
    #expect(L20Play.sensorState("shake", hosted: true, completed: false) == "shake")
}

@Test func noteUsesSelectedPhraseOnlyForBlankInput() {
    #expect(L20Note.choices.first == "到此一游")
    #expect(L20Note.text(" \n\t", fallback: "Been here") == "Been here")
    #expect(L20Note.text("  自己写的\n第二行  ", fallback: "这里很安静") == "自己写的\n第二行")
    let limit = String(repeating: "🐈‍⬛", count: 60)
    #expect(L20Note.text(limit + "!", fallback: "Been here") == limit)
}

@Test func personalNotesPreserveTypedTextInBothLanguages() {
    let personal = FidANote(verbatim: "留下")
    #expect(personal.copy.zh == "留下")
    #expect(personal.copy.en == "留下")
    #expect(L20Copy.s("留下").en == "Stay")
    #expect(L20Copy.s("猫在三号门口晒太阳。").en == "The cat is sunbathing at Gate 3.")
}

@Test func liveDataKeepsPlayCircleAndPoiChallengeNative() {
    #expect(L20Play.entry(for: "play-circle", hosted: true, live: true) == nil)
    #expect(L20Play.entry(for: "poi-challenge", hosted: true, live: true) == nil)
    #expect(L20Play.entry(for: "play-merchant", hosted: true, live: true) == "participation-list")
}

@Test func playCircleLinkForwardsOnlyValidQuery() {
    #expect(L20Fid5CircleLink.topicID([:]) == nil)
    #expect(L20Fid5CircleLink.topicID(["topicId": "0"]) == nil)
    #expect(L20Fid5CircleLink.forward(["topicId": " 12 ", "inviteCode": "AB12", "registrationId": "-3"]) == ["topicId": "12", "inviteCode": "AB12"])
    #expect(L20Fid5CircleLink.forward(["topicId": "12", "inviteCode": "a b"]) == ["topicId": "12"])
}
