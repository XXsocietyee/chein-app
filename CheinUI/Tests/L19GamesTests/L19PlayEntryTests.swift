import CheinDesign
import CheinRoute
import Foundation
import SwiftUI
import Testing
@testable import L19Games

// games-1226: what a play link carries beside its play (the registration, the invitation). Made-up codes.

@MainActor
private final class InvitePlayFake: L19GamesData {
    var signedIn = true
    var l19SignedIn: Bool { signedIn }
    var l19AccountKey: String? { signedIn ? "account-a" : nil }
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> {
        let stop = L19PlayStation(id: 1, name: "stop 1", address: "", story: "", passed: "", done: false, locked: false, lockReason: nil,
                                  task: .answer, question: "q")
        return .loaded(L19PlayRead(scope: scope, title: "t", summary: "", mode: .story, availability: .active, stations: [stop],
                                   doneCount: 0, activityID: nil, canSubmit: true, contentVersion: "v1"))
    }
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .unavailable(.notOpen) }
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
}

@MainActor
private final class InviteJoinFake: L19PlayInviteData {
    var asked: [String] = []
    var outcome: L19InviteOutcome = .joined
    func l19JoinInvite(topicID: Int, code: String) async -> L19InviteOutcome {
        asked.append("\(topicID):\(code)")
        return outcome
    }
}

@Suite struct L19PlayEntryTests {
    @Test func aRegistrationIsPlainDigits() {
        #expect(L19PlayEntry.registration(["registrationId": "77"]) == 77)
        for bad in ["", "0", "-3", "07", "7x", " 7"] {
            #expect(L19PlayEntry.registration(["registrationId": bad]) == nil)
        }
        #expect(L19PlayEntry.registration([:]) == nil)
    }

    @Test func anInvitationNeedsItsTopicAndItsForm() {
        #expect(L19PlayEntry.inviteCode(["topicId": "7", "inviteCode": "AB12-cd_9"]) == "AB12-cd_9")
        #expect(L19PlayEntry.inviteCode(["inviteCode": "AB12cd"]) == nil)
        #expect(L19PlayEntry.inviteCode(["activityId": "8", "topicId": "7", "inviteCode": "AB12cd"]) == nil)
        for bad in ["", "a b", "x/y", "a.b", "a\n", String(repeating: "a", count: 65)] {
            #expect(L19PlayEntry.inviteCode(["topicId": "7", "inviteCode": bad]) == nil)
        }
    }

    @Test func aRefusalSaysTheServersWordsOrOurs() {
        #expect(L19InviteCopy.line(.refused("full")) == CheinCopy(zh: "full", en: L19InviteCopy.refused.en))
        #expect(L19InviteCopy.line(.refused("")) == L19InviteCopy.refused)
        #expect(L19InviteCopy.line(.joined) == L19InviteCopy.joined)
    }
}

// In the serialized suite: these set the one `CheinData` registry.
extension L19LiveRefreshTests {
    private func open(_ play: InvitePlayFake, _ join: InviteJoinFake) -> L19Session {
        CheinData.reset()
        CheinData.register(L19GamesData.self, play)
        CheinData.register(L19PlayInviteData.self, join)
        return L19Session(pageID: "play-session", state: "normal", params: ["topicId": "7", "inviteCode": "AB12cd"])
    }

    private func settle(_ done: () -> Bool) async {
        for _ in 0..<100 where !done() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    @Test func aLinkJoinsOnceAndARefusalLeavesThePlay() async {
        let play = InvitePlayFake(), join = InviteJoinFake()
        join.outcome = .refused("")
        let model = open(play, join)
        #expect(model.routeParams["inviteCode"] == nil)
        model.joinInviteOnce()
        #expect(model.inviteCode != nil)
        await model.loadLivePlay()
        model.joinInviteOnce()
        model.joinInviteOnce()
        await settle { model.outcome != nil }
        #expect(join.asked == ["7:AB12cd"])
        #expect(model.outcome == L19InviteCopy.refused)
        #expect(model.liveRun)
    }

    @Test func aGuestsCodeWaitsForTheSignIn() async {
        let play = InvitePlayFake(), join = InviteJoinFake()
        play.signedIn = false
        let model = open(play, join)
        await model.loadLivePlay()
        model.joinInviteOnce()
        #expect(join.asked.isEmpty)
        play.signedIn = true
        await model.loadLivePlay()
        model.joinInviteOnce()
        await settle { model.outcome != nil }
        #expect(join.asked == ["7:AB12cd"])
        #expect(model.outcome == L19InviteCopy.joined)
    }
}
