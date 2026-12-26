import CheinDesign
import Foundation
import CheinRoute
import Testing
@testable import L10Teams

// 我的队伍 / 加入队伍 for a guest, the invite code kept over the sign-in, live faces and the pull to refresh.

@Suite struct L10SignInGateTests {
    @Test func guestKeepsTheLinkCodeUntilTheSignIn() {
        var gate = L10SignInGate()
        #expect(gate.open(code: "K7Q2MX", signedIn: false) == nil)
        #expect(gate.waits)
        #expect(gate.code == "K7Q2MX")
        // Still signed out: nothing resumes.
        #expect(gate.resume(signedIn: false) == nil)
        #expect(gate.code == "K7Q2MX")
        // Signed in: the code is looked up once.
        #expect(gate.resume(signedIn: true) == L10SignInGate.Resume(code: "K7Q2MX"))
        #expect(gate.resume(signedIn: true) == nil)
        #expect(gate.code == nil)
        #expect(!gate.waits)
    }

    @Test func signedInLooksTheCodeUpAtOnce() {
        var gate = L10SignInGate()
        #expect(gate.open(code: "K7Q2MX", signedIn: true) == "K7Q2MX")
        #expect(gate.resume(signedIn: true) == nil)
        #expect(gate.open(code: "", signedIn: true) == nil)
    }

    @Test func aTypedCodeRefusedForSignInWaitsAndIsUsedOnce() {
        var gate = L10SignInGate()
        _ = gate.open(code: nil, signedIn: true)
        gate.refused(code: "SUHE-7Q")
        #expect(gate.resume(signedIn: true) == L10SignInGate.Resume(code: "SUHE-7Q"))
        // A second refusal after the resume keeps no code: nothing is looked up twice.
        gate.refused(code: nil)
        #expect(gate.resume(signedIn: true) == L10SignInGate.Resume(code: nil))
    }

    @Test func guestOnNearbyReadsAgainAfterTheSignIn() {
        var gate = L10SignInGate()
        _ = gate.open(code: nil, signedIn: false)
        gate.refused()
        #expect(gate.resume(signedIn: true) == L10SignInGate.Resume(code: nil))
    }
}

@Suite struct L10RefreshOutcomeTests {
    private func rows() -> [Int] { [3120, 3121] }

    @Test func guestOnNearbyIsSignedOutNotAFailure() {
        let load: CheinLoad<[Int]> = .failed(message: L10TeamsDataMessage.nearbySignedOut)
        let first: L10RefreshOutcome<Int> = .of(load, refresh: false)
        let again: L10RefreshOutcome<Int> = .of(load, refresh: true)
        guard case .signedOut = first, case .signedOut = again else {
            Issue.record("nearby.signIn must show the lock")
            return
        }
        #expect(L10TeamsDataMessage.isSignedOut(L10TeamsDataMessage.signedOut))
        #expect(!L10TeamsDataMessage.isSignedOut(L10TeamsDataMessage.locationNeeded))
    }

    @Test func aFailedRefreshKeepsTheRows() {
        let load: CheinLoad<[Int]> = .failed(message: "")
        let outcome: L10RefreshOutcome<Int> = .of(load, refresh: true)
        guard case .keep = outcome else {
            Issue.record("a failed refresh must keep the rows")
            return
        }
        let first: L10RefreshOutcome<Int> = .of(load, refresh: false)
        guard case .failed = first else {
            Issue.record("a failed first read shows the failure")
            return
        }
        #expect(L10Refresh.failed.zh == "刷新失败，请重试")
        #expect(L10Refresh.failed.en == "Couldn't refresh. Try again")
    }

    @Test func noAreaChangesThePageEvenOnRefresh() {
        let load: CheinLoad<[Int]> = .failed(message: L10TeamsDataMessage.locationNeeded)
        let outcome: L10RefreshOutcome<Int> = .of(load, refresh: true)
        guard case .failed(let message) = outcome else {
            Issue.record("no roam area is the location state")
            return
        }
        #expect(message == L10TeamsDataMessage.locationNeeded)
    }

    @Test func loadedRowsReplaceTheList() {
        let load: CheinLoad<[Int]> = .loaded(rows())
        let outcome: L10RefreshOutcome<Int> = .of(load, refresh: true)
        guard case .rows(let next) = outcome else {
            Issue.record("rows")
            return
        }
        #expect(next == rows())
        let none: L10RefreshOutcome<Int> = .of(.loaded([]), refresh: true)
        guard case .empty = none else {
            Issue.record("an empty list is the empty state")
            return
        }
    }
}

@Suite struct L10FaceMarkTests {
    @Test func liveFacesHaveNoSamplePortrait() {
        let cases: [[L10FaceMark]] = [
            L10FaceMark.live(count: 3, names: ["小鹿"]),
            L10FaceMark.live(count: nil, names: []),
            L10FaceMark.live(count: 6, names: []),
            L10FaceMark.live(count: 2, names: ["Leo", ""])
        ]
        for faces in cases {
            #expect(!faces.isEmpty)
            #expect(faces.count <= 3)
            for face in faces {
                if case .portrait = face { Issue.record("a live row drew a prototype portrait") }
                if case .picture(let path, _) = face { #expect(!L10Faces.all.contains(path)) }
            }
        }
    }

    @Test func theLeaderComesFirstOthersAreNeutral() {
        #expect(L10FaceMark.live(count: 3, names: ["小鹿"]) == [.letter("小鹿"), .person, .person])
        #expect(L10FaceMark.live(count: nil, names: []) == [.person])
        #expect(L10FaceMark.live(count: 1, names: ["阿哲"], pictures: ["me.jpg"]) == [.picture("me.jpg", name: "阿哲")])
    }

    @Test func samplesKeepThePortraits() {
        let faces: [L10FaceMark] = L10FaceMark.sample(count: 2, portraits: L10Faces.all)
        #expect(faces == [.portrait(L10Faces.all[0]), .portrait(L10Faces.all[1])])
    }
}

@Suite struct L10TeamSessionTests {
    private let zone: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current

    private func start() -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 19, minute: 30))
    }

    private func team(_ session: L10TeamSessionData?, activityID: Int? = 1207) -> L10TeamDetailData {
        L10TeamDetailData(id: 3108, title: "t", joinedCount: 2, maxMembers: 4, inviteCode: nil, members: [], leader: true,
                          canLeave: true, phase: .playing, activityID: activityID, session: session)
    }

    @Test func sessionPresentDrawsNameTimeAndCountAsTheHTML() {
        let session = L10TeamSessionData(activityID: 1301, name: "外滩夜行", start: start(), placeName: "外滩源")
        let parts: L10EventLine.Parts? = L10EventLine.parts(session, joined: 2, capacity: 4, lang: .zh, timeZone: zone, clock: .twentyFour)
        // team.js `.td-topic`: 12月13日 周六 19:30 · 2/4 人
        #expect(parts == L10EventLine.Parts(title: "外滩夜行", subtitle: "12月26日 周六 19:30 · 2/4 人"))
        let english: L10EventLine.Parts? = L10EventLine.parts(session, joined: 2, capacity: 4, lang: .en, timeZone: zone, clock: .twentyFour)
        #expect(english?.subtitle == "Sat Dec 26 19:30 · 2/4")
        #expect(team(session).playActivityID == 1301)
    }

    @Test func sessionNullOrMissingHasNoLineAndPlaysTheTeamsActivity() {
        #expect(L10EventLine.parts(nil, lang: .zh) == nil)
        #expect(L10EventLine.parts(L10TeamSessionData(activityID: 1301, name: " ", start: nil, placeName: nil), lang: .zh) == nil)
        #expect(team(nil).playActivityID == 1207)
        #expect(team(nil, activityID: nil).playActivityID == nil)
        // A session without its id: 回到游戏 keeps the team's own activity.
        #expect(team(L10TeamSessionData(activityID: nil, name: "外滩夜行", start: nil, placeName: nil)).playActivityID == 1207)
    }

    @Test func aBrokenDateIsLeftOutNeverADash() {
        // The adapter reads an unparseable startDate as nil.
        let session = L10TeamSessionData(activityID: 1301, name: "外滩夜行", start: nil, placeName: "外滩源")
        #expect(L10EventLine.parts(session, joined: 2, capacity: 4, lang: .zh) == L10EventLine.Parts(title: "外滩夜行", subtitle: "2/4 人"))
        let nameOnly = L10TeamSessionData(activityID: nil, name: "外滩夜行", start: nil, placeName: nil)
        #expect(L10EventLine.parts(nameOnly, lang: .en) == L10EventLine.Parts(title: "外滩夜行", subtitle: nil))
        // The HTML's line has no place: a session with nothing but a place has no line.
        let placeOnly = L10TeamSessionData(activityID: nil, name: nil, start: nil, placeName: "外滩源")
        #expect(L10EventLine.parts(placeOnly, lang: .zh) == nil)
    }

    @Test func invitePreviewActivityIDPresentAndMissing() {
        let found = L10InvitePreviewData(teamID: 3130, code: "K7Q2MX", title: "t", joinedCount: 2, maxMembers: 4,
                                         publicRecruitment: false, inviteExpiresText: nil, status: .open,
                                         ticketRequired: true, expired: false, activityID: 1301)
        #expect(L10ReceivedInvite.live(found).activityID == 1301)
        let older = L10InvitePreviewData(teamID: 3130, code: "K7Q2MX", title: "t", joinedCount: 2, maxMembers: 4,
                                         publicRecruitment: false, inviteExpiresText: nil, status: .open,
                                         ticketRequired: true, expired: false)
        #expect(L10ReceivedInvite.live(older).activityID == nil)
    }

    @Test func theActivityIDIsPassedOnToItsPage() {
        #expect(L10TeamChat.forwarded(pageID: "activity-detail", params: ["id": "1301", "x": "y"]) == ["id": "1301"])
        #expect(L10TeamChat.forwarded(pageID: "play-session", params: ["activityId": "1301"]) == ["activityId": "1301"])
        #expect(L10TeamChat.forwarded(pageID: "activity-detail", params: ["id": "a1"]).isEmpty)
        #expect(L10TeamChat.forwarded(pageID: "play-session", params: ["activityId": "0"]).isEmpty)
    }
}
