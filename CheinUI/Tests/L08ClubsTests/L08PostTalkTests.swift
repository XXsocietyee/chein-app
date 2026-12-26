import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L08Clubs

// club-detail post comments and the club post composer: the rules that need no drawing.

@MainActor
private final class TalkFake: L08PostTalkData {
    var talkScope = "1:1"
    var talkSignedIn = true
    var commentsOpen = true
    var commentWritesOpen = true
    var composeAllowed = true
    var themesOpen = false
    var commentAnswer: CheinLoad<[L08TalkComment]> = .empty
    var sendAnswer: L08TalkWrite = .done
    var sends = 0
    var agains: [Bool] = []
    var postAnswer: L08TalkWrite = .done
    var reads = 0
    /// Held until the test lets the send answer.
    var gate: CheckedContinuation<Void, Never>?

    /// Lets the held send answer, once.
    func answer() async {
        for _ in 0..<2_000 where gate == nil { await Task.yield() }
        let held = gate
        gate = nil
        held?.resume()
    }

    func composeOpen(clubID: String) -> Bool { composeAllowed }
    func picturesOpen(clubID: String) -> Bool { false }
    func comments(clubID: String, postID: String) async -> CheinLoad<[L08TalkComment]> {
        reads += 1
        return commentAnswer
    }
    func sendComment(clubID: String, postID: String, text: String, again: Bool) async -> L08TalkWrite {
        sends += 1
        agains.append(again)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in gate = continuation }
        return sendAnswer
    }
    func deleteComment(clubID: String, postID: String, commentID: String) async -> L08TalkWrite { .done }
    func postThemes() async -> CheinLoad<[L08TalkTheme]> { .empty }
    func uploadPicture(clubID: String, image: Data) async -> L08TalkPicture { .failed }
    func publishPost(clubID: String, draft: L08TalkDraft, again: Bool) async -> L08TalkWrite {
        agains.append(again)
        return postAnswer
    }
}

@MainActor
private func settle() async {
    for _ in 0..<200 { await Task.yield() }
}

/// One at a time: they share the `CheinData` registry.
@Suite(.serialized) struct L08PostTalkTests {
    @Test func commentTextIsCheckedBeforeSending() {
        #expect(L08PostTalkRules.commentProblem("   ") != nil)
        #expect(L08PostTalkRules.commentProblem(String(repeating: "a", count: 301)) != nil)
        #expect(L08PostTalkRules.commentProblem(" 好 ") == nil)
    }

    @Test func postNeedsTextOrPictureAndWaitsForUploads() {
        #expect(L08PostTalkRules.postProblem(text: " ", pictures: 0, uploading: false) != nil)
        #expect(L08PostTalkRules.postProblem(text: "", pictures: 1, uploading: false) == nil)
        #expect(L08PostTalkRules.postProblem(text: "hi", pictures: 0, uploading: true) != nil)
        #expect(L08PostTalkRules.postProblem(text: String(repeating: "字", count: 301), pictures: 0, uploading: false) != nil)
        #expect(L08PostTalkRules.postProblem(text: "hi", pictures: 10, uploading: false) != nil)
    }

    @Test func closingAsksOnlyWhenSomethingWouldBeLost() {
        #expect(!L08PostTalkRules.asksBeforeClosing(text: "  ", pictures: 0, theme: false))
        #expect(L08PostTalkRules.asksBeforeClosing(text: "a", pictures: 0, theme: false))
        #expect(L08PostTalkRules.asksBeforeClosing(text: "", pictures: 1, theme: false))
        #expect(L08PostTalkRules.asksBeforeClosing(text: "", pictures: 0, theme: true))
    }

    @Test func gateLetsOneRequestRunPerControl() {
        var gate = L08TalkGate()
        let first: L08TalkTicket? = gate.begin("send-1", scope: "a", clubID: "9")
        #expect(first != nil)
        #expect(gate.begin("send-1", scope: "a", clubID: "9") == nil)
        #expect(gate.begin("send-2", scope: "a", clubID: "9") != nil)
        gate.end("send-1")
        #expect(gate.begin("send-1", scope: "a", clubID: "9") != nil)
    }

    @Test func answersForAnotherAccountOrClubAreDropped() {
        let ticket = L08TalkTicket(scope: "1:1", clubID: "9", serial: 1)
        #expect(L08TalkGate.current(ticket, scope: "1:1", clubID: "9"))
        #expect(!L08TalkGate.current(ticket, scope: "2:3", clubID: "9"))
        #expect(!L08TalkGate.current(ticket, scope: "1:1", clubID: "10"))
    }

    @Test @MainActor func controlsStayHiddenWithoutTheLiveRoutes() {
        CheinData.reset()
        defer { CheinData.reset() }
        #expect(L08PostTalkRules.replyShown(live: false, data: nil))
        #expect(!L08PostTalkRules.replyShown(live: true, data: nil))
        #expect(!L08PostTalkRules.composerShown(canPost: true, live: true, clubID: "9", data: nil))
        let fake = TalkFake()
        fake.commentsOpen = false
        fake.composeAllowed = false
        #expect(!L08PostTalkRules.replyShown(live: true, data: fake))
        #expect(!L08PostTalkRules.composerShown(canPost: true, live: true, clubID: "9", data: fake))
        fake.composeAllowed = true
        #expect(L08PostTalkRules.composerShown(canPost: true, live: true, clubID: "9", data: fake))
        #expect(!L08PostTalkRules.composerShown(canPost: false, live: true, clubID: "9", data: fake))
    }

    @Test @MainActor func secondTapWaitsAndRefusalKeepsTheText() async {
        CheinData.reset()
        defer { CheinData.reset() }
        let fake = TalkFake()
        fake.sendAnswer = .refused
        CheinData.register(L08PostTalkData.self, fake)
        let model = L08PostTalkModel()
        model.bind(clubID: "9")
        model.drafts["5"] = "hello"
        var said: [CheinCopy] = []
        model.send(clubID: "9", postID: "5", say: { said.append($0) }, signIn: {})
        model.send(clubID: "9", postID: "5", say: { said.append($0) }, signIn: {})
        await settle()
        #expect(fake.sends == 1)
        #expect(model.sending("5"))
        await fake.answer()
        await settle()
        #expect(!model.sending("5"))
        #expect(model.drafts["5"] == "hello")
        #expect(said == [L08PostTalkRules.commentFailure(.refused)])
    }

    @Test @MainActor func lostAnswerIsUnconfirmedAndReadsAgain() async {
        CheinData.reset()
        defer { CheinData.reset() }
        let fake = TalkFake()
        fake.sendAnswer = .unconfirmed
        CheinData.register(L08PostTalkData.self, fake)
        let model = L08PostTalkModel()
        model.bind(clubID: "9")
        model.drafts["5"] = "hello"
        var said: [CheinCopy] = []
        model.send(clubID: "9", postID: "5", say: { said.append($0) }, signIn: {})
        await settle()
        await fake.answer()
        await settle()
        #expect(said == [L08PostTalkRules.commentFailure(.unconfirmed)])
        #expect(fake.reads == 1)
        #expect(model.drafts["5"] == "hello")
        // The next send asks first; only the person's yes sends once more.
        model.send(clubID: "9", postID: "5", say: { said.append($0) }, signIn: {})
        await settle()
        #expect(fake.sends == 1)
        #expect(model.asksAgain == "5")
        fake.sendAnswer = .done
        model.send(clubID: "9", postID: "5", again: true, say: { said.append($0) }, signIn: {})
        await settle()
        await fake.answer()
        await settle()
        #expect(fake.agains == [false, true])
        #expect(model.unconfirmed.isEmpty)
        #expect(model.drafts["5"] == "")
    }

    @Test @MainActor func anUnconfirmedPostAsksBeforePostingAgain() async {
        CheinData.reset()
        defer { CheinData.reset() }
        let fake = TalkFake()
        fake.postAnswer = .unconfirmed
        CheinData.register(L08PostTalkData.self, fake)
        let model = L08PostComposeModel(clubID: "9")
        model.open()
        model.text = "hello"
        var closed = 0
        var reloads = 0
        model.publish(done: { closed += 1 }, reload: { reloads += 1 }, signIn: {})
        await settle()
        #expect(reloads == 1)
        model.publish(done: { closed += 1 }, reload: { reloads += 1 }, signIn: {})
        await settle()
        #expect(model.asksAgain)
        #expect(fake.agains == [false])
        fake.postAnswer = .done
        model.publish(again: true, done: { closed += 1 }, reload: { reloads += 1 }, signIn: {})
        await settle()
        #expect(fake.agains == [false, true])
        #expect(closed == 1)
    }

    @Test @MainActor func lateAnswerFromEarlierAccountIsDropped() async {
        CheinData.reset()
        defer { CheinData.reset() }
        let fake = TalkFake()
        CheinData.register(L08PostTalkData.self, fake)
        let model = L08PostTalkModel()
        model.bind(clubID: "9")
        model.drafts["5"] = "hello"
        var said: [CheinCopy] = []
        model.send(clubID: "9", postID: "5", say: { said.append($0) }, signIn: {})
        await settle()
        fake.talkScope = "2:7"
        model.bind(clubID: "9")
        await fake.answer()
        await settle()
        #expect(said.isEmpty)
        #expect(fake.reads == 0)
    }

    @Test @MainActor func guestIsOfferedSignInAndNothingIsSent() {
        CheinData.reset()
        defer { CheinData.reset() }
        let fake = TalkFake()
        fake.talkSignedIn = false
        CheinData.register(L08PostTalkData.self, fake)
        let model = L08PostTalkModel()
        model.bind(clubID: "9")
        model.drafts["5"] = "hello"
        var signIns = 0
        model.send(clubID: "9", postID: "5", say: { _ in }, signIn: { signIns += 1 })
        #expect(signIns == 1)
        #expect(fake.sends == 0)
    }
}
