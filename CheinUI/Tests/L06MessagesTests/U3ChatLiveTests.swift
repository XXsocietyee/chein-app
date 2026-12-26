import Foundation
import SwiftUI
import Testing
import CheinDesign
@testable import L06Messages

// The live u3 chat store and its mapping, against a fake provider (no network, no Core).

@MainActor
private final class FakeChatData: U3ChatLiveData {
    var isSignedIn = true
    var sessionKey = "s1"
    var accountKey = "a1"
    var row: U3ChatLiveConversation? = U3ChatLiveConversation(id: 7, kind: .direct, title: "阿柚", peerID: 42, muted: false)
    var latestPages: [U3ChatLiveRead] = []
    var olderPages: [U3ChatLiveRead] = []
    var permissions = U3ChatLiveAllowed(send: true, poll: false, mute: true, report: true, block: true, hide: true)
    var sendAnswers: [U3ChatLiveSend] = []
    var retryAnswers: [U3ChatLiveSend] = []
    var muteAnswer: U3ChatLiveOutcome = .done
    var holdSend = false
    private var held: CheckedContinuation<U3ChatLiveSend, Never>?

    private(set) var sentTexts: [String] = []
    private(set) var retriedIDs: [String] = []
    private(set) var markedRead = 0
    private(set) var muteCalls = 0
    private(set) var latestCalls: [Bool] = []
    var memory: U3ChatLiveMemory?
    func remembered(conversationID: Int) -> U3ChatLiveMemory? { memory }
    /// Runs when the newest page is asked for, before the answer.
    var beforeLatest: (() async -> Void)?

    private(set) var conversationReads = 0
    func conversation(id: Int) async -> U3ChatLiveConversation? {
        conversationReads += 1
        return row
    }

    func latest(conversationID: Int, fresh: Bool) async -> U3ChatLiveRead {
        latestCalls.append(fresh)
        await beforeLatest?()
        return latestPages.isEmpty ? .failed(.network) : latestPages.removeFirst()
    }

    func older(conversationID: Int) async -> U3ChatLiveRead {
        olderPages.isEmpty ? .failed(.network) : olderPages.removeFirst()
    }

    func allowed(conversationID: Int, kind: U3ChatLiveKind) -> U3ChatLiveAllowed { permissions }

    func send(text: String, conversationID: Int) async -> U3ChatLiveSend {
        sentTexts.append(text)
        if holdSend { return await withCheckedContinuation { held = $0 } }
        return sendAnswers.isEmpty ? U3ChatLiveSend(clientID: nil, result: .failed) : sendAnswers.removeFirst()
    }

    func release(_ answer: U3ChatLiveSend) {
        held?.resume(returning: answer)
        held = nil
    }

    private(set) var retriedRefused: [Bool] = []
    func retry(clientID: String, text: String, refused: Bool, conversationID: Int) async -> U3ChatLiveSend {
        retriedIDs.append(clientID)
        retriedRefused.append(refused)
        return retryAnswers.isEmpty ? U3ChatLiveSend(clientID: nil, result: .notConfirmed) : retryAnswers.removeFirst()
    }

    private(set) var readAfterNew = 0
    func markRead(conversationID: Int, afterNewMessages: Bool) async {
        markedRead += 1
        if afterNewMessages { readAfterNew += 1 }
    }

    func setMuted(_ muted: Bool, conversationID: Int) async -> U3ChatLiveOutcome {
        muteCalls += 1
        return muteAnswer
    }

    private(set) var reports: [String] = []
    func report(messageID: Int?, reason: String, conversationID: Int) async -> U3ChatLiveOutcome {
        reports.append("\(messageID.map(String.init) ?? "latest") \(reason)")
        return .done
    }
    func setBlocked(_ blocked: Bool, conversationID: Int) async -> U3ChatLiveOutcome { .done }
    func hide(conversationID: Int) async -> U3ChatLiveOutcome { .done }
    private(set) var noticeClicks: [Int] = []
    func noticeOpened(broadcastID: Int) async { noticeClicks.append(broadcastID) }
    var unreadReports: Int?
    func reportUnread() async -> Int? { unreadReports }
    var offersReviewLog = true
    var reviewReads: [U3ChatLiveReviewRead] = []
    private(set) var reviewTasks: [Int] = []
    func reviewLog(taskID: Int, chinese: Bool) async -> U3ChatLiveReviewRead {
        reviewTasks.append(taskID)
        return reviewReads.isEmpty ? .failed(reason: nil, retry: true) : reviewReads.removeFirst()
    }
    var requestState: U3ChatLiveRequest?
    func request(conversationID: Int) -> U3ChatLiveRequest? { requestState }
    var requestAnswers: [U3ChatLiveRequestAnswer] = []
    private(set) var decisions: [Bool] = []
    func decideRequest(accept: Bool, conversationID: Int) async -> U3ChatLiveRequestAnswer {
        decisions.append(accept)
        await Task.yield()
        let answer: U3ChatLiveRequestAnswer = requestAnswers.isEmpty ? .notConfirmed : requestAnswers.removeFirst()
        // As the live adapter: once the server took it, the chat has no request to decide.
        if answer == .done { requestState = U3ChatLiveRequest.none }
        return answer
    }
    var pollAnswers: [U3ChatLivePoll?] = []
    private(set) var pollReadCount = 0
    func poll(messageID: Int, conversationID: Int) async -> U3ChatLivePoll? {
        pollReadCount += 1
        return pollAnswers.isEmpty ? nil : pollAnswers.removeFirst()
    }
    var voteAnswer: U3ChatLivePoll?
    var holdVote = false
    private var heldVote: CheckedContinuation<U3ChatLivePoll?, Never>?
    private(set) var votes: [Int] = []
    func vote(optionID: Int, messageID: Int, conversationID: Int) async -> U3ChatLivePoll? {
        votes.append(optionID)
        if holdVote { return await withCheckedContinuation { heldVote = $0 } }
        return voteAnswer
    }

    func releaseVote() {
        heldVote?.resume(returning: voteAnswer)
        heldVote = nil
    }

    private(set) var closeCalls = 0
    func closePoll(messageID: Int, conversationID: Int) async -> U3ChatLivePoll? {
        closeCalls += 1
        return nil
    }

    var pending: U3ChatLivePendingPoll?
    var pendingAfterCreate: U3ChatLivePendingPoll?
    var resendAnswer: U3ChatLiveOutcome = .notConfirmed
    private(set) var resendCalls = 0
    func pendingPoll(conversationID: Int) -> U3ChatLivePendingPoll? { pending }
    func resendPoll(conversationID: Int) async -> U3ChatLiveOutcome {
        resendCalls += 1
        if resendAnswer == .done { pending = nil }
        return resendAnswer
    }

    var refusal: String?
    func pollRefusal(conversationID: Int) -> String? { refusal }
    var notConfirmed = false
    func pollNotConfirmed(messageID: Int, conversationID: Int) -> Bool { notConfirmed }

    var createAnswer: U3ChatLiveOutcome = .failed
    private(set) var createCalls = 0
    /// What ＋ may offer after a create (the server's own rule decides it).
    var permissionsAfterCreate: U3ChatLiveAllowed?
    func createPoll(question: String, options: [String], deadline: Date?, conversationID: Int) async -> U3ChatLiveOutcome {
        createCalls += 1
        if let permissionsAfterCreate { permissions = permissionsAfterCreate }
        if createAnswer == .notConfirmed { pending = pendingAfterCreate }
        return createAnswer
    }
    func picture(messageID: Int, conversationID: Int) async -> Data? { nil }

    var offers = U3ChatLiveAttach(picture: true, route: true)
    var picked: Data? = Data([1, 2, 3])
    var attachmentAnswers: [U3ChatLiveSend] = []
    private(set) var sentAttachments: [U3ChatLiveAttachment] = []
    private(set) var retriedAttachments: [String] = []
    func attach(conversationID: Int, kind: U3ChatLiveKind) -> U3ChatLiveAttach { offers }
    var pickBlocked = false
    func pickPicture(conversationID: Int) async -> U3ChatLivePick {
        if pickBlocked { return .unavailable }
        return picked.map { .picked($0) } ?? .cancelled
    }
    var routePages: [U3ChatLiveRoutePage?] = []
    var heldRequests: [U3ChatLiveHeld] = []
    var letGoAnswer = true
    private(set) var letGoIDs: [String] = []
    func held(conversationID: Int) -> [U3ChatLiveHeld] { heldRequests }
    func letGo(clientID: String, conversationID: Int) -> Bool {
        letGoIDs.append(clientID)
        if letGoAnswer { heldRequests.removeAll { $0.clientID == clientID } }
        return letGoAnswer
    }
    func routes(keyword: String, page: Int, conversationID: Int) async -> U3ChatLiveRoutePage? {
        routePages.isEmpty ? nil : routePages.removeFirst()
    }
    func send(_ attachment: U3ChatLiveAttachment, conversationID: Int) async -> U3ChatLiveSend {
        sentAttachments.append(attachment)
        return attachmentAnswers.isEmpty ? U3ChatLiveSend(clientID: nil, result: .failed) : attachmentAnswers.removeFirst()
    }
    func retryAttachment(clientID: String, attachment: U3ChatLiveAttachment, refused: Bool, conversationID: Int) async -> U3ChatLiveSend {
        retriedAttachments.append(clientID)
        return attachmentAnswers.isEmpty ? U3ChatLiveSend(clientID: nil, result: .notConfirmed) : attachmentAnswers.removeFirst()
    }
}

private let peer = U3ChatLiveSender(id: 42, name: "阿柚", isMe: false)
private let me = U3ChatLiveSender(id: 1, name: "我", isMe: true)

private func text(_ id: Int, _ value: String, from sender: U3ChatLiveSender = peer, at seconds: TimeInterval = 0) -> U3ChatLiveMessage {
    U3ChatLiveMessage(id: id, sender: sender, body: .text(value), sentAt: Date(timeIntervalSince1970: 1_766_000_000 + seconds))
}

private func page(_ messages: [U3ChatLiveMessage], more: Bool = false, blocked: Bool? = nil, byMe: Bool? = nil) -> U3ChatLiveRead {
    .loaded(U3ChatLivePage(messages: messages, hasMore: more, blocked: blocked, blockedByMe: byMe))
}

@MainActor
private func openStore(_ data: FakeChatData, kind: U3ChatLiveKind? = nil) async -> (U3ChatLiveStore, L06ChatBox) {
    let store = U3ChatLiveStore(conversationID: 7, data: data, kind: kind)
    let box = L06ChatBox(kind: .direct, state: "normal")
    store.attach(box)
    await store.open()
    return (store, box)
}

// MARK: - Merging

@MainActor
@Test func mergeKeepsServerOrderAndOneRowPerID() {
    let a = text(1, "a"), b = text(2, "b"), c = text(3, "c")
    let replaced = U3ChatLiveStore.merged([a], [b, c, c], mode: .replace)
    #expect(replaced.map(\.id) == [2, 3])

    let edited = text(2, "b2")
    let latest = U3ChatLiveStore.merged([a, b], [edited, c], mode: .latest)
    #expect(latest.map(\.id) == [1, 2, 3])
    #expect(latest[1].body == .text("b2"))

    // An empty newest page keeps what is on screen.
    #expect(U3ChatLiveStore.merged([a, b], [], mode: .latest).map(\.id) == [1, 2])

    // An older page goes in front and never replaces a row already shown.
    let older = U3ChatLiveStore.merged([b, c], [text(0, "z"), text(2, "stale")], mode: .older)
    #expect(older.map(\.id) == [0, 2, 3])
    #expect(older[1].body == .text("b"))
}

// MARK: - Reading

@MainActor
@Test func openShowsTheServerPageAndMarksRead() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "早"), text(2, "到了吗", from: me, at: 60)], more: true)]
    let (store, box) = await openStore(data)
    #expect(store.phase == .ready)
    #expect(box.phase == "normal")
    #expect(box.messages.map(\.id) == ["live-1", "live-2"])
    #expect(box.messages.map(\.author) == ["u42", "me"])
    #expect(box.noMore == false)
    #expect(data.latestCalls == [true])
    #expect(data.markedRead == 1)
    #expect(store.title == CheinCopy(zh: "阿柚", en: "阿柚"))
}

private func memory(_ messages: [U3ChatLiveMessage], more: Bool = false) -> U3ChatLiveMemory {
    U3ChatLiveMemory(conversation: U3ChatLiveConversation(id: 7, kind: .direct, title: "阿柚", peerID: 42, muted: false),
                     page: U3ChatLivePage(messages: messages, hasMore: more, blocked: nil, blockedByMe: nil))
}

/// Telegram study, gap 1: a chat read earlier in this app run shows at once, and the server's page then replaces it.
@MainActor
@Test func aChatReadBeforeShowsAtOnceThenTheServerPage() async {
    let data = FakeChatData()
    data.memory = memory([text(1, "a"), text(2, "b")])
    data.latestPages = [page([text(2, "b2"), text(3, "c")], more: true)]
    let store = U3ChatLiveStore(conversationID: 7, data: data)
    let box = L06ChatBox(kind: .direct, state: "normal")
    store.attach(box)
    var shown: [String] = []
    data.beforeLatest = {
        shown = box.messages.map(\.id)
        #expect(box.phase == "normal")
        #expect(store.catchingUp)
        #expect(data.markedRead == 0)
        // Neither a re-read nor older pages start before the server answered.
        #expect(await store.refreshLatest() == false)
        await store.loadOlder()
    }
    await store.open()
    #expect(shown == ["live-1", "live-2"])
    #expect(box.messages.map(\.id) == ["live-2", "live-3"])
    #expect(store.messages.first?.body == .text("b2"))
    #expect(store.catchingUp == false && store.stale == false && store.hasMore)
    #expect(data.latestCalls == [true])
    #expect(data.markedRead == 1)
}

@MainActor
@Test func withoutAConnectionTheMessagesStayAndTheNextReadStartsOver() async {
    let data = FakeChatData()
    data.memory = memory([text(1, "a")], more: true)
    let (store, box) = await openStore(data)
    #expect(box.phase == "normal" && store.stale)
    #expect(box.messages.map(\.id) == ["live-1"])
    #expect(data.markedRead == 0)
    data.latestPages = [page([text(8, "h"), text(9, "i")], more: true)]
    #expect(await store.refreshLatest())
    #expect(store.stale == false)
    #expect(box.messages.map(\.id) == ["live-8", "live-9"])
    #expect(data.latestCalls == [true, true])
}

@MainActor
@Test func aRefusalTakesTheRememberedMessagesAway() async {
    let data = FakeChatData()
    data.memory = memory([text(1, "a")])
    data.latestPages = [.failed(.denied)]
    let (store, box) = await openStore(data)
    #expect(box.phase == "no-permission")
    #expect(box.messages.isEmpty && store.stale == false)
}

/// A message sent while the newest page is being read is not in that answer: it stays.
@MainActor
@Test func aMessageSentWhileCatchingUpStays() async {
    let data = FakeChatData()
    data.memory = memory([text(1, "a")])
    data.sendAnswers = [U3ChatLiveSend(clientID: "c1", result: .sent(text(5, "hi", from: me)))]
    data.latestPages = [page([text(1, "a"), text(2, "b")])]
    let store = U3ChatLiveStore(conversationID: 7, data: data)
    data.beforeLatest = { _ = await store.send("hi") }
    await store.open()
    #expect(store.messages.map(\.id) == [1, 2, 5])
}

/// Sent while the chat was stale, then a page of newer messages: the older id never stands below them.
@MainActor
@Test func aMessageSentWhileStaleNeverStandsBelowNewerOnes() async {
    let data = FakeChatData()
    data.memory = memory([text(1, "a")])
    let (store, _) = await openStore(data)
    data.sendAnswers = [U3ChatLiveSend(clientID: "c1", result: .sent(text(5, "hi", from: me)))]
    await store.send("hi")
    data.latestPages = [page([text(8, "h"), text(9, "i")], more: true)]
    #expect(await store.refreshLatest())
    #expect(store.messages.map(\.id) == [8, 9])
}

@Test func onlyTheNewestRememberedMessagesShow() {
    let page = memory((1...40).map { text($0, "\($0)") }).newest(30)
    #expect(page.messages.map(\.id) == Array(11...40))
    #expect(page.hasMore)
}

@MainActor
@Test func newMessagesMergeWithoutDuplicates() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "a"), text(2, "b")]), page([text(2, "b"), text(3, "c")])]
    let (store, box) = await openStore(data)
    #expect(await store.refreshLatest())
    #expect(box.messages.map(\.id) == ["live-1", "live-2", "live-3"])
    #expect(data.latestCalls == [true, false])
}

@MainActor
@Test func olderPagesGoInFront() async {
    let data = FakeChatData()
    data.latestPages = [page([text(5, "e"), text(6, "f")], more: true)]
    data.olderPages = [page([text(3, "c"), text(4, "d"), text(5, "e")], more: false)]
    let (store, box) = await openStore(data)
    await store.loadOlder()
    #expect(box.messages.map(\.id) == ["live-3", "live-4", "live-5", "live-6"])
    #expect(store.hasMore == false)
    #expect(box.noMore == true)
    #expect(box.loadingEarlier == false)
}

@MainActor
@Test func aFailedOlderPageKeepsTheTranscript() async {
    let data = FakeChatData()
    data.latestPages = [page([text(5, "e")], more: true)]
    let (store, box) = await openStore(data)
    await store.loadOlder()
    #expect(box.loadFailed == true)
    #expect(box.messages.map(\.id) == ["live-5"])
}

@MainActor
@Test func anErrorOrEmptyAnswerNeverShowsSamples() async {
    let failing = FakeChatData()
    let (_, box) = await openStore(failing)
    #expect(box.phase == "error")
    #expect(box.messages.isEmpty)

    let empty = FakeChatData()
    empty.latestPages = [page([])]
    let (store, emptyBox) = await openStore(empty)
    #expect(store.phase == .ready)
    #expect(emptyBox.messages.isEmpty)
}

@MainActor
@Test func signOutStopsAndDropsEverything() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "a")]), page([text(2, "b")])]
    let (store, box) = await openStore(data)
    // Another account (or none): the page ends.
    data.accountKey = "a2"
    #expect(await store.refreshLatest() == false)
    #expect(store.phase == .signedOut)
    #expect(box.phase == "signed-out")
    #expect(box.messages.isEmpty)
    #expect(data.latestCalls == [true])
}

/// Waits for a state, never for a fixed time: how long a timer or a task takes depends on how busy the Mac is.
/// The limit counts looks, not seconds. Other tests can hold the main actor for most of a minute; a limit in seconds is
/// over before the awaited timer has had its turn. It only ends a test whose state never comes; the `#expect` then fails.
@MainActor
private func waitUntil(_ condition: () -> Bool) async {
    for _ in 0..<5_000 {
        if condition() { return }
        try? await Task.sleep(for: .milliseconds(2))
    }
}

// MARK: - Sending

@MainActor
@Test func aSentMessageCountsOnlyWithTheServerAnswer() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "a")]), page([text(1, "a"), text(9, "好", from: me)])]
    data.holdSend = true
    let (store, box) = await openStore(data)
    let sending = Task { @MainActor in await store.send("好") }
    while data.sentTexts.isEmpty { await Task.yield() }
    #expect(store.pending.map(\.state) == [.sending])
    #expect(box.messages.last?.sending == true)
    #expect(box.messages.last?.failed == false)
    data.release(U3ChatLiveSend(clientID: "c1", result: .sent(text(9, "好", from: me))))
    #expect(await sending.value == .sent(text(9, "好", from: me)))
    #expect(store.pending.isEmpty)
    #expect(box.messages.map(\.id) == ["live-1", "live-9"])
    // The next newest page carries the same message: still one row.
    await store.refreshLatest()
    #expect(box.messages.map(\.id) == ["live-1", "live-9"])
}

@MainActor
@Test func aRetryKeepsTheSameClientMessageID() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.sendAnswers = [U3ChatLiveSend(clientID: "abc", result: .notConfirmed)]
    data.retryAnswers = [U3ChatLiveSend(clientID: nil, result: .notConfirmed), U3ChatLiveSend(clientID: nil, result: .sent(text(4, "hi", from: me)))]
    let (store, box) = await openStore(data)
    #expect(await store.send("hi") == .notConfirmed)
    let local = store.pending[0].localID
    #expect(store.sendState(local) == .notConfirmed)
    #expect(store.unconfirmed == [local])
    await store.retry(local)
    await store.retry(local)
    #expect(data.retriedIDs == ["abc", "abc"])
    #expect(data.sentTexts == ["hi"])
    #expect(store.pending.isEmpty)
    #expect(box.messages.map(\.id) == ["live-4"])
}

@MainActor
@Test func aTimeoutIsNotConfirmedNeverSentOrFailed() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.holdSend = true
    let (store, box) = await openStore(data)
    store.sendTimeout = .milliseconds(20)
    let sending = Task { @MainActor in await store.send("在吗") }
    await waitUntil { store.pending.first?.state == .notConfirmed }
    #expect(store.pending.map(\.state) == [.notConfirmed])
    #expect(box.messages.last?.sending == false)
    #expect(store.unconfirmed.count == 1)
    // A not confirmed message cannot be thrown away: it may still arrive.
    store.discard(store.pending[0].localID)
    #expect(store.pending.count == 1)
    // The late answer still counts.
    data.release(U3ChatLiveSend(clientID: "late", result: .sent(text(11, "在吗", from: me))))
    _ = await sending.value
    #expect(store.pending.isEmpty)
    #expect(box.messages.map(\.id) == ["live-11"])
}

@MainActor
@Test func aFailedMessageCanBeSentAgainOrRemoved() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.sendAnswers = [U3ChatLiveSend(clientID: "f1", result: .failed, reason: "内容违规")]
    let (store, box) = await openStore(data)
    #expect(await store.send("x") == .failed)
    #expect(store.refusal(store.pending[0].localID) == "内容违规")
    #expect(store.pending.map(\.state) == [.failed])
    #expect(box.messages.last?.failed == true)
    #expect(store.unconfirmed.isEmpty)
    store.discard(store.pending[0].localID)
    #expect(store.pending.isEmpty)
    #expect(box.messages.isEmpty)
}

/// QA-523: 重新发送 refused again shows its own reason; a retry that never reached the server keeps the last one.
@MainActor
@Test func aSecondRefusalShowsItsOwnReason() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.sendAnswers = [U3ChatLiveSend(clientID: "f1", result: .failed, reason: "内容审核服务繁忙，请稍后重试")]
    data.retryAnswers = [U3ChatLiveSend(clientID: nil, result: .failed, reason: "内容违规"), U3ChatLiveSend(clientID: nil, result: .failed)]
    let (store, _) = await openStore(data)
    #expect(await store.send("x") == .failed)
    let id = store.pending[0].localID
    #expect(store.refusal(id) == "内容审核服务繁忙，请稍后重试")
    await store.retry(id)
    #expect(store.refusal(id) == "内容违规")
    await store.retry(id)
    #expect(store.refusal(id) == "内容违规")
}

/// QA-523: only a short Chinese sentence is shown; anything else leaves the page's own line.
@MainActor
@Test func aLongOrEnglishOrRawReasonIsNotShown() async {
    for reason in [String(repeating: "长", count: 81), "Message refused", "发送失败 NullPointerException", "Error 500 失败", " "] {
        let data = FakeChatData()
        data.latestPages = [page([])]
        data.sendAnswers = [U3ChatLiveSend(clientID: "f1", result: .failed, reason: reason)]
        let (store, _) = await openStore(data)
        #expect(await store.send("x") == .failed)
        #expect(store.refusal(nil) == nil)
    }
}

@MainActor
@Test func oneOpenMessageAtATime() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.sendAnswers = [U3ChatLiveSend(clientID: "a", result: .notConfirmed)]
    let (store, _) = await openStore(data)
    _ = await store.send("one")
    #expect(await store.send("two") == .busy)
    #expect(data.sentTexts == ["one"])
    #expect(store.pending.count == 1)
}

// MARK: - Hidden and refused actions

@MainActor
@Test func nothingIsOfferedWithoutPermission() async {
    let data = FakeChatData()
    data.permissions = .none
    data.latestPages = [page([text(1, "a")])]
    let (store, _) = await openStore(data)
    #expect(await store.send("hi") == nil)
    #expect(data.sentTexts.isEmpty)
    #expect(await store.setMuted(true) == .unavailable)
    #expect(data.muteCalls == 0)
    #expect(await store.report(messageID: 1, reason: "其他问题") == .unavailable)
    #expect(await store.setBlocked(true) == .unavailable)
    #expect(await store.hide() == .unavailable)
    #expect(await store.createPoll(question: "q", options: ["a", "b"], deadline: nil) == .unavailable)
    #expect(store.readOnlyLine == CheinCopy(zh: "暂时不能在这里发消息", en: "You can't send messages here right now"))
}

@MainActor
@Test func muteChangesOnlyAfterTheServerAnswered() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.muteAnswer = .failed
    let (store, box) = await openStore(data)
    #expect(await store.setMuted(true) == .failed)
    #expect(store.muted == false)
    #expect(box.muted == false)
    data.muteAnswer = .done
    #expect(await store.setMuted(true) == .done)
    #expect(box.muted == true)
}

@MainActor
@Test func blockedChatsShowTheRightState() async {
    let byMe = FakeChatData()
    byMe.latestPages = [page([text(1, "a")], blocked: true, byMe: true)]
    let (_, box) = await openStore(byMe)
    #expect(box.phase == "blocked")

    let byThem = FakeChatData()
    byThem.latestPages = [page([text(1, "a")], blocked: true, byMe: false)]
    let (store, other) = await openStore(byThem)
    #expect(other.phase == "normal")
    #expect(store.readOnlyLine == CheinCopy(zh: "对方暂时不能接收你的消息", en: "They can't receive your messages right now"))
}

@MainActor
@Test func anEndedChatIsReadOnly() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "a")])]
    data.sendAnswers = [U3ChatLiveSend(clientID: "e", result: .closed)]
    let (store, box) = await openStore(data)
    _ = await store.send("hi")
    #expect(store.ended)
    #expect(box.phase == "ended")
    #expect(await store.send("again") == nil)
}

// MARK: - Mapping

@MainActor
@Test func messagesMapOntoTheChatModel() {
    let picture = U3ChatLiveMessage(id: 3, sender: peer, body: .picture, sentAt: nil)
    let bubble = U3ChatLiveStore.bubble(picture, conversationID: 7, kind: .group)
    #expect(bubble.kind == .image)
    #expect(bubble.src == "live-picture:7:3")
    #expect(U3ChatLive.pictureIDs(bubble.src ?? "")?.message == 3)

    let recalled = U3ChatLiveStore.bubble(U3ChatLiveMessage(id: 4, sender: U3ChatLiveSender(id: 0, name: "", isMe: false), body: .recalled, sentAt: nil), conversationID: 7, kind: .direct)
    #expect(recalled.kind == .recalled)

    let system = U3ChatLiveStore.bubble(text(5, "通知"), conversationID: 7, kind: .system)
    #expect(system.author == "sys")
    #expect(system.kind == .notice)

    let route = U3ChatLiveMessage(id: 6, sender: peer, body: .card(U3ChatLiveCard(kind: .route, title: "老城", lines: ["3.2 km"], topicID: 12)), sentAt: nil)
    let routeBubble = U3ChatLiveStore.bubble(route, conversationID: 7, kind: .group)
    #expect(routeBubble.kind == .route)
    #expect(routeBubble.topicID == "12")
    // No bundled cover stands in for a real route.
    #expect(routeBubble.src == nil)
    #expect(routeBubble.cover == nil)
    #expect(routeBubble.detail?.zh == "3.2 km")
}

/// The approved chat page and the mini-program: a route card shows the theme's cover, the length and the stops.
@MainActor
@Test func aRouteCardKeepsItsCoverAndStops() {
    let cover = URL(string: "https://media.example.test/route.jpg")
    func bubble(_ lines: [String], stops: Int?) -> L06Bubble {
        let card = U3ChatLiveCard(kind: .route, title: "老城", lines: lines, topicID: 12, cover: cover, stops: stops)
        return U3ChatLiveStore.bubble(U3ChatLiveMessage(id: 6, sender: peer, body: .card(card), sentAt: nil), conversationID: 7, kind: .direct)
    }
    #expect(bubble(["3.2 km"], stops: 5).cover == cover)
    #expect(bubble(["3.2 km"], stops: 5).detail == CheinCopy(zh: "3.2 km · 5 个点", en: "3.2 km · 5 stops"))
    #expect(bubble([], stops: 1).detail == CheinCopy(zh: "1 个点", en: "1 stop"))
    #expect(bubble([], stops: 0).detail == nil)
}

@MainActor
@Test func aTeamChatShowsNoPlacesOrRoutes() {
    let place = U3ChatLiveMessage(id: 8, sender: peer, body: .card(U3ChatLiveCard(kind: .place, title: "老码头", lines: ["中山东二路"], topicID: nil)), sentAt: nil)
    let bubble = U3ChatLiveStore.bubble(place, conversationID: 7, kind: .team)
    #expect(bubble.kind == .system)
    #expect(bubble.text.zh.contains("老码头") == false)
    #expect(bubble.detail == nil)

    let route = U3ChatLiveMessage(id: 9, sender: peer, body: .card(U3ChatLiveCard(kind: .route, title: "线索路线", lines: [], topicID: 3)), sentAt: nil)
    #expect(U3ChatLiveStore.bubble(route, conversationID: 7, kind: .team).topicID == nil)
}

@MainActor
@Test func pollItemsMapTheServerRead() {
    let poll = U3ChatLivePoll(messageID: 20, creatorIsMe: false, question: "去哪？",
                              options: [.init(id: 101, title: "生煎", votes: 3), .init(id: 102, title: "回家", votes: nil)],
                              myOptionID: 102, open: false, deadline: nil, canVote: false, canClose: false)
    let item = U3ChatLiveStore.pollItem(poll)
    #expect(item.id == "live-poll-20")
    #expect(U3ChatLive.pollMessageID(item.id) == 20)
    #expect(item.mine == 1)
    #expect(item.options.map(\.votes) == [3, 0])
    #expect(item.isClosed())
    // One option without a count: no counts are drawn at all.
    #expect(!item.hasCounts)
    #expect(!item.canVote)
}

private func groupPoll(mine: Int? = nil, open: Bool = true, canVote: Bool = true, canClose: Bool = false) -> U3ChatLivePoll {
    U3ChatLivePoll(messageID: 30, creatorIsMe: canClose, question: "去哪？",
                   options: [.init(id: 1, title: "生煎", votes: 1), .init(id: 2, title: "面馆", votes: 0)],
                   myOptionID: mine, open: open, deadline: nil, canVote: canVote && mine == nil, canClose: canClose)
}

@MainActor
private func openPollStore(_ data: FakeChatData, poll: U3ChatLivePoll) async -> U3ChatLiveStore {
    data.row = U3ChatLiveConversation(id: 7, kind: .group, title: "2 队", peerID: nil, muted: false)
    data.latestPages = [page([U3ChatLiveMessage(id: 30, sender: peer, body: .poll(question: "去哪？"), sentAt: nil)])]
    data.pollAnswers = [poll]
    let (store, _) = await openStore(data, kind: .group)
    for _ in 0..<20 { await Task.yield() }
    return store
}

@MainActor
@Test func oneVoteEachAndASecondTapSendsNothing() async {
    let data = FakeChatData()
    data.voteAnswer = groupPoll(mine: 2)
    data.holdVote = true
    let store = await openPollStore(data, poll: groupPoll())
    #expect(U3ChatLiveStore.pollItem(store.polls[30] ?? groupPoll()).canVote)
    let first = Task { @MainActor in await store.vote(pollItemID: "live-poll-30", index: 1) }
    for _ in 0..<10 { await Task.yield() }
    // Still waiting for the server: another tap, or 结束投票, sends nothing and says nothing.
    #expect(await store.vote(pollItemID: "live-poll-30", index: 0) == nil)
    #expect(await store.closePoll(pollItemID: "live-poll-30") == nil)
    data.releaseVote()
    #expect(await first.value == true)
    #expect(data.votes == [2])
    // The server takes no change of vote: the card rests and a tap on another option sends nothing.
    #expect(!U3ChatLiveStore.pollItem(store.polls[30] ?? groupPoll()).canVote)
    #expect(await store.vote(pollItemID: "live-poll-30", index: 0) == nil)
    #expect(data.votes == [2])
}

@MainActor
@Test func aVoteWithoutAnAnswerIsAFailureAndSignOutSaysNothing() async {
    let data = FakeChatData()
    let store = await openPollStore(data, poll: groupPoll())
    #expect(await store.vote(pollItemID: "live-poll-30", index: 0) == false)
    data.holdVote = true
    data.voteAnswer = groupPoll(mine: 1)
    let pending = Task { @MainActor in await store.vote(pollItemID: "live-poll-30", index: 0) }
    for _ in 0..<10 { await Task.yield() }
    data.isSignedIn = false
    data.releaseVote()
    #expect(await pending.value == nil)
    #expect(store.polls.isEmpty)
}

/// community-1226: a vote or an end whose answer was lost is "not confirmed", never "failed"; a refused one is failed.
@MainActor
@Test func aVoteOrEndWithoutAnAnswerIsNotConfirmed() async {
    let data = FakeChatData()
    let store = await openPollStore(data, poll: groupPoll(canClose: true))
    data.notConfirmed = true
    #expect(await store.vote(pollItemID: "live-poll-30", index: 0) == false)
    #expect(store.pollNotConfirmed)
    #expect(data.votes.count == 1)
    data.notConfirmed = false
    #expect(await store.closePoll(pollItemID: "live-poll-30") == false)
    #expect(!store.pollNotConfirmed)
    data.notConfirmed = true
    #expect(await store.closePoll(pollItemID: "live-poll-30") == false)
    #expect(store.pollNotConfirmed)
}

@MainActor
@Test func aSecondVoteRefusedBecauseTheFirstArrivedShowsTheServersVote() async {
    let data = FakeChatData()
    // Tapped 面馆 (option 2); the server already has 生煎 (option 1) from a vote whose answer was lost.
    data.voteAnswer = groupPoll(mine: 1)
    let store = await openPollStore(data, poll: groupPoll())
    #expect(await store.vote(pollItemID: "live-poll-30", index: 1) == true)
    #expect(store.polls[30]?.myOptionID == 1)
    #expect(U3ChatLiveStore.pollItem(store.polls[30] ?? groupPoll()).mine == 0)
    #expect(!U3ChatLiveStore.pollItem(store.polls[30] ?? groupPoll()).canVote)
}

@MainActor
@Test func aReadOnlyChatShowsThePollButTakesNoVote() async {
    let data = FakeChatData()
    data.permissions = U3ChatLiveAllowed(send: false, poll: false, mute: true, report: true, block: false, hide: false)
    let store = await openPollStore(data, poll: groupPoll(canClose: true))
    #expect(store.polls[30] != nil)
    #expect(!store.votesHere)
    #expect(await store.vote(pollItemID: "live-poll-30", index: 0) == nil)
    #expect(await store.closePoll(pollItemID: "live-poll-30") == nil)
    #expect(data.votes.isEmpty && data.closeCalls == 0)
}

@MainActor
@Test func aPollWithoutAnAnswerComesBackToBeSentAgainIdentical() async {
    let data = FakeChatData()
    data.row = U3ChatLiveConversation(id: 7, kind: .group, title: "2 队", peerID: nil, muted: false)
    data.permissions = U3ChatLiveAllowed(send: true, poll: true, mute: true, report: true, block: false, hide: false)
    data.latestPages = [page([])]
    let (store, _) = await openStore(data, kind: .group)
    #expect(store.pendingPoll == nil)
    let sent = U3ChatLivePendingPoll(question: "q", options: ["a", "b"], deadline: nil)
    data.createAnswer = .notConfirmed
    data.pendingAfterCreate = sent
    #expect(await store.createPoll(question: "q", options: ["a", "b"], deadline: nil) == .notConfirmed)
    // 投票 stays in ＋ and brings back the poll as it was sent; nothing new is created.
    #expect(store.allowed.poll)
    #expect(store.pendingPoll == sent)
    // The form is taken at the tap: what it holds stays while the store's waiting poll changes.
    let form = L06ChatPollSheet(pending: store.pendingPoll)
    #expect(U3ChannelChatPollDraft(pending: sent).filled == ["a", "b"])
    #expect(await store.resendPoll() == .notConfirmed)
    #expect(store.pendingPoll == sent)
    data.resendAnswer = .done
    #expect(await store.resendPoll() == .done)
    #expect(store.pendingPoll == nil)
    #expect(form.pending == sent)
    #expect(L06ChatPollSheet(pending: store.pendingPoll).pending == nil)
    #expect(data.createCalls == 1 && data.resendCalls == 2)
    // Nothing waiting: nothing is sent again.
    #expect(await store.resendPoll() == .unavailable)
    #expect(data.resendCalls == 2)
}

@MainActor
@Test func aRefusedPollKeepsTheServersSentenceForTheForm() async {
    let data = FakeChatData()
    data.row = U3ChatLiveConversation(id: 7, kind: .group, title: "2 队", peerID: nil, muted: false)
    data.permissions = U3ChatLiveAllowed(send: true, poll: true, mute: true, report: true, block: false, hide: false)
    data.latestPages = [page([])]
    let (store, _) = await openStore(data, kind: .group)
    data.createAnswer = .failed
    data.refusal = "内容包含不当信息，请修改后重试"
    #expect(await store.createPoll(question: "q", options: ["a", "b"], deadline: nil) == .failed)
    #expect(store.pollRefusal == "内容包含不当信息，请修改后重试")
    // Nothing waits after a refusal of the first send: 投票 opens an empty form.
    #expect(store.pendingPoll == nil)
    data.createAnswer = .done
    data.refusal = nil
    #expect(await store.createPoll(question: "q", options: ["a", "b"], deadline: nil) == .done)
    #expect(store.pollRefusal == nil)
}

@MainActor
@Test func aPollSaysVotesAndClosingTimeInEachLanguage() {
    let calendar = Calendar.current
    let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 20)) ?? Date()
    func at(_ day: Int, _ hour: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)) ?? Date() }
    func poll(_ votes: [Int], mine: Int?, deadline: Date?, closed: Bool = false) -> U3ChannelChatPoll {
        U3ChannelChatPoll(id: "p", question: CheinCopy(zh: "q", en: "q"),
                          options: votes.enumerated().map { .init(id: $0, title: CheinCopy(zh: "o", en: "o"), votes: $1) }, mine: mine, deadline: deadline, closed: closed)
    }
    // The count waits for this person's vote.
    #expect(poll([6, 3], mine: nil, deadline: at(22, 22)).line(at: now) == CheinCopy(zh: "今天 22:00 截止", en: "Closes today 22:00"))
    #expect(poll([6, 3], mine: nil, deadline: nil).line(at: now) == nil)
    #expect(poll([1, 0], mine: 0, deadline: at(23, 12)).line(at: now) == CheinCopy(zh: "1 人投票 · 明天 12:00 截止", en: "1 vote · Closes tomorrow 12:00"))
    #expect(poll([6, 4], mine: 0, deadline: at(25, 12)).line(at: now) == CheinCopy(zh: "10 人投票 · 12月25日 12:00 截止", en: "10 votes · Closes Dec 25 12:00"))
    // Past its closing time, or ended by the person who started it.
    #expect(poll([6, 4], mine: nil, deadline: at(22, 19)).line(at: now) == CheinCopy(zh: "已截止 · 10 人投票", en: "Closed · 10 votes"))
    #expect(poll([2, 2, 1], mine: nil, deadline: nil, closed: true).leaders == [0, 1])
    #expect(poll([0, 0], mine: nil, deadline: nil, closed: true).leaders.isEmpty)
}

@Test func onlyACardThatTakesAVoteHasTappableOptionsAndCircles() {
    func card(mine: Int?, closed: Bool = false, canVote: Bool = true) -> U3ChannelChatPoll {
        U3ChannelChatPoll(id: "p", question: CheinCopy(zh: "q", en: "q"),
                          options: [.init(id: 0, title: CheinCopy(zh: "a", en: "a"), votes: 1), .init(id: 1, title: CheinCopy(zh: "b", en: "b"), votes: 0)],
                          mine: mine, closed: closed, canVote: canVote && mine == nil)
    }
    #expect(card(mine: nil).takesVotes())
    // Voted: the vote is final, no option takes a tap and none draws an empty circle.
    #expect(!card(mine: 0).takesVotes())
    // Ended, and a chat this person can only read.
    #expect(!card(mine: nil, closed: true).takesVotes())
    #expect(!card(mine: nil).takesVotes(interactive: false))
    #expect(!card(mine: nil, canVote: false).takesVotes())
    // A closing time that passed.
    var late = card(mine: nil)
    late.deadline = Date().addingTimeInterval(-60)
    #expect(!late.takesVotes())
}

@MainActor
@Test func aPollHasTheMessageMenuOfItsRow() {
    let mine = L06Bubble(id: "live-30", author: "me", kind: .system, text: CheinCopy(zh: "我发起了投票：去哪？", en: "You started a poll: 去哪？"))
    let theirs = L06Bubble(id: "live-31", author: "live-42", kind: .system, text: CheinCopy(zh: "阿柚发起了投票：去哪？", en: "阿柚 started a poll: 去哪？"))
    // My poll: 复制 only.
    #expect(L06ChatView.liveMenu(mine, poll: true, canReport: true).map(\.id) == ["copy"])
    // Someone else's: 复制 and 举报, on the same condition as other messages.
    #expect(L06ChatView.liveMenu(theirs, poll: true, canReport: true).map(\.id) == ["copy", "report"])
    #expect(L06ChatView.liveMenu(theirs, poll: true, canReport: false).map(\.id) == ["copy"])
    // A line that is not a poll keeps the rule of other messages: 举报 only.
    #expect(L06ChatView.liveMenu(theirs, poll: false, canReport: true).map(\.id) == ["report"])
    let local = L06Bubble(id: "live-local-1", author: "live-42", kind: .system, text: CheinCopy(zh: "", en: ""))
    #expect(L06ChatView.liveMenu(local, poll: true, canReport: true).map(\.id) == ["copy"])
}

@Test func aPollDraftIsReadyWithAQuestionAndTwoDifferentOptions() {
    let now = Date()
    var draft = U3ChannelChatPollDraft()
    #expect(draft.isEmpty && !draft.canRemove && !draft.isReady(at: now))
    draft.question = " 几点集合？ "
    draft.options[0].title = "19:00"
    draft.options[1].title = "19:00 "
    #expect(!draft.isEmpty && !draft.isReady(at: now))
    draft.options[1].title = "19:30"
    #expect(draft.isReady(at: now) && draft.sentQuestion == "几点集合？")
    // An empty third option is left out.
    draft.options.append(.init())
    #expect(draft.isReady(at: now) && draft.canRemove && draft.filled == ["19:00", "19:30"])
    draft.deadline = .custom
    draft.customDate = now.addingTimeInterval(-60)
    #expect(!draft.isReady(at: now))
    draft.options = (0..<10).map { _ in .init(title: String(repeating: "字", count: 120)) }
    draft.clip()
    #expect(!draft.canAdd && draft.options.allSatisfy { $0.title.count == 100 })
}

@MainActor
@Test func timeLabelsUseThePageFormat() {
    var calendar = Calendar.current
    calendar.timeZone = .current
    let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 20, minute: 0)) ?? Date()
    let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 19, minute: 24)) ?? Date()
    let yesterday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 22, minute: 10)) ?? Date()
    let earlier = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 10, minute: 20)) ?? Date()
    #expect(U3ChatLiveStore.timeLabel(today, now: now).zh == "今天 19:24")
    #expect(U3ChatLiveStore.timeLabel(yesterday, now: now).zh == "昨天 22:10")
    #expect(U3ChatLiveStore.timeLabel(earlier, now: now) == CheinCopy(zh: "12月1日 10:20", en: "Dec 1 10:20"))
}

@MainActor
@Test func liveNamesReplaceSampleNames() {
    U3ChatLiveNames.table["u42"] = "阿柚"
    #expect(U3ChatLiveNames.display("u42").zh == "阿柚")
    #expect(U3ChatLiveNames.display("u43").zh == "用户")
    U3ChatLiveNames.clear()
}

// MARK: - Review (ui-3, 12-22): requests still running, failed rows

@MainActor
@Test func aRetryWhileTheFirstRequestRunsChangesNothing() async throws {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.holdSend = true
    let (store, box) = await openStore(data)
    store.sendTimeout = .milliseconds(20)
    let sending = Task { @MainActor in await store.send("在吗") }
    await waitUntil { store.pending.first?.state == .notConfirmed }
    let local = try #require(store.pending.first).localID
    #expect(store.sendState(local) == .notConfirmed)
    #expect(store.pending[0].clientID == nil)
    // 再查一次 while the first request still runs: no second send, the row stays.
    await store.retry(local)
    #expect(data.sentTexts == ["在吗"])
    #expect(store.sendState(local) == .notConfirmed)
    #expect(box.messages.count == 1)
    data.release(U3ChatLiveSend(clientID: "c9", result: .notConfirmed))
    _ = await sending.value
    #expect(store.pending.first?.clientID == "c9")
    #expect(store.sendState(local) == .notConfirmed)
}

@MainActor
@Test func aBusyAnswerToARetryNeverRemovesTheRow() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.sendAnswers = [U3ChatLiveSend(clientID: nil, result: .failed), U3ChatLiveSend(clientID: nil, result: .busy)]
    let (store, box) = await openStore(data)
    _ = await store.send("x")
    let local = store.pending[0].localID
    #expect(store.sendState(local) == .failed)
    await store.retry(local)
    #expect(store.sendState(local) == .failed)
    #expect(box.messages.map(\.id) == [local])
}

@MainActor
@Test func aFailedMessageDoesNotBlockTheNextOne() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.sendAnswers = [U3ChatLiveSend(clientID: "r1", result: .failed), U3ChatLiveSend(clientID: "n2", result: .sent(text(5, "two", from: me)))]
    data.retryAnswers = [U3ChatLiveSend(clientID: "n3", result: .sent(text(6, "one", from: me)))]
    let (store, box) = await openStore(data)
    #expect(await store.send("one") == .failed)
    #expect(await store.send("two") == .sent(text(5, "two", from: me)))
    #expect(data.sentTexts == ["one", "two"])
    // The refused one is sent again later; the provider decides whether that is a new message.
    let local = store.pending[0].localID
    await store.retry(local)
    #expect(data.retriedIDs == ["r1"])
    #expect(store.pending.isEmpty)
    #expect(box.messages.map(\.id) == ["live-5", "live-6"])
}

@MainActor
@Test func aNotConfirmedMessageStillBlocksAndKeepsItsID() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.sendAnswers = [U3ChatLiveSend(clientID: "k1", result: .notConfirmed)]
    let (store, _) = await openStore(data)
    _ = await store.send("one")
    #expect(await store.send("two") == .busy)
    await store.retry(store.pending[0].localID)
    #expect(data.retriedIDs == ["k1"])
    #expect(store.pending[0].clientID == "k1")
}

@MainActor
@Test func everyOpenReadsTheConversationAgain() async {
    let data = FakeChatData()
    data.latestPages = [page([]), page([])]
    let (store, _) = await openStore(data)
    #expect(store.muted == false)
    data.row = U3ChatLiveConversation(id: 7, kind: .direct, title: "阿柚", peerID: 42, muted: true)
    await store.open()
    #expect(data.conversationReads == 2)
    #expect(store.muted == true)
}

@MainActor
@Test func aReReadWithSomeoneElsesMessageMarksReadOnce() async {
    let data = FakeChatData()
    data.latestPages = [
        page([text(1, "a")]),
        page([text(1, "a"), text(2, "mine", from: me)]),
        page([text(2, "mine", from: me), text(3, "b"), text(4, "c")]),
        page([text(3, "b"), text(4, "c")])
    ]
    let (store, _) = await openStore(data)
    #expect(data.markedRead == 1)
    await store.refreshLatest()
    #expect(data.readAfterNew == 0)
    await store.refreshLatest()
    #expect(data.readAfterNew == 1)
    await store.refreshLatest()
    #expect(data.readAfterNew == 1)
    #expect(data.markedRead == 2)
}

@MainActor
private func settlePolls() async {
    for _ in 0..<20 { await Task.yield() }
}

private func openPoll(votes: Int) -> U3ChatLivePoll {
    U3ChatLivePoll(messageID: 30, creatorIsMe: false, question: "去哪？", options: [.init(id: 1, title: "生煎", votes: votes)],
                   myOptionID: nil, open: true, deadline: nil, canVote: true, canClose: false)
}

@MainActor
@Test func openPollsAreReadAgainAndAFailedFirstReadIsRepeated() async {
    let data = FakeChatData()
    data.row = U3ChatLiveConversation(id: 7, kind: .group, title: "2 队", peerID: nil, muted: false)
    let pollMessage = U3ChatLiveMessage(id: 30, sender: peer, body: .poll(question: "去哪？"), sentAt: nil)
    data.latestPages = [page([pollMessage])] + Array(repeating: page([pollMessage]), count: 5)
    data.pollAnswers = [nil, openPoll(votes: 1), openPoll(votes: 4)]
    let (store, _) = await openStore(data, kind: .group)
    await settlePolls()
    // The first read failed: nothing shown, and the next re-read tries again.
    #expect(store.polls[30] == nil)
    await store.refreshLatest()
    await settlePolls()
    #expect(store.polls[30]?.options.first?.votes == 1)
    #expect(data.pollReadCount == 2)
    // Re-reads 2 and 3 leave it; the fourth reads the open poll again.
    await store.refreshLatest()
    await store.refreshLatest()
    await settlePolls()
    #expect(data.pollReadCount == 2)
    await store.refreshLatest()
    await settlePolls()
    #expect(data.pollReadCount == 3)
    #expect(store.polls[30]?.options.first?.votes == 4)
}

@MainActor
@Test func peoplesPicturesComeFromTheServerAndGoAtSignOut() async {
    let data = FakeChatData()
    let face = U3ChatLiveSender(id: 42, name: "阿柚", isMe: false, avatar: URL(string: "https://img.invalid/a.jpg"))
    let plain = U3ChatLiveSender(id: 43, name: "林", isMe: false, avatar: URL(string: "http://img.invalid/b.jpg"))
    data.latestPages = [page([U3ChatLiveMessage(id: 1, sender: face, body: .text("a"), sentAt: nil),
                              U3ChatLiveMessage(id: 2, sender: plain, body: .text("b"), sentAt: nil)]), page([])]
    let (store, _) = await openStore(data)
    #expect(U3ChatLiveNames.picture("u42")?.absoluteString == "https://img.invalid/a.jpg")
    // Not https: the letter stays.
    #expect(U3ChatLiveNames.picture("u43") == nil)
    data.accountKey = "other"
    await store.refreshLatest()
    #expect(U3ChatLiveNames.picture("u42") == nil)
}

@MainActor
@Test func offScreenThereIsNoReReadAndNoReadMark() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "a")]), page([text(1, "a"), text(2, "b")])]
    let store = U3ChatLiveStore(conversationID: 7, data: data, kind: .team)
    store.setVisible(false)
    await store.open()
    #expect(data.markedRead == 0)
    // The re-read loop ends at once while the page is off screen.
    await store.pollWhileVisible(interval: .milliseconds(1))
    #expect(data.latestCalls == [true])
    store.setVisible(true)
    await waitUntil { data.markedRead > 0 }
    #expect(data.markedRead == 1)
}

// MARK: - Step B: pictures, places and routes

@MainActor
@Test func aPictureShowsAtOnceAndCountsOnlyWithTheAnswer() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    let sent = U3ChatLiveMessage(id: 40, sender: me, body: .picture, sentAt: nil)
    data.attachmentAnswers = [U3ChatLiveSend(clientID: "p1", result: .notConfirmed), U3ChatLiveSend(clientID: nil, result: .sent(sent))]
    let (store, box) = await openStore(data)
    #expect(await store.sendPicture() == .notConfirmed)
    let local = store.pending[0].localID
    #expect(box.messages.last?.kind == .image)
    #expect(box.messages.last?.src == U3ChatLive.localPicturePath(local))
    #expect(U3ChatLiveNames.localPictures[local] == Data([1, 2, 3]))
    // Check again goes through the engine's own retry with the same client id.
    await store.retry(local)
    #expect(data.retriedAttachments == ["p1"])
    #expect(store.pending.isEmpty)
    #expect(U3ChatLiveNames.localPictures[local] == nil)
    #expect(box.messages.map(\.id) == ["live-40"])
    #expect(store.bubbles().map(\.src) == ["live-picture:7:40"])
}

@MainActor
@Test func aCancelledPickerSendsNothing() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.picked = nil
    let (store, _) = await openStore(data)
    #expect(await store.sendPicture() == nil)
    #expect(data.sentAttachments.isEmpty)
    #expect(store.pending.isEmpty)
}

@MainActor
@Test func aTeamChatNeverSendsPlacesOrRoutes() async {
    let data = FakeChatData()
    data.row = U3ChatLiveConversation(id: 7, kind: .team, title: "2 队", peerID: nil, muted: false)
    data.latestPages = [page([])]
    let (store, _) = await openStore(data, kind: .team)
    #expect(store.attach.route == false)
    #expect(await store.sendAttachment(.route(U3ChatLiveRoute(topicID: 3, title: "线索"))) == nil)
    #expect(data.sentAttachments.isEmpty)
}

@MainActor
@Test func aRouteFollowsTheSameSendRules() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.attachmentAnswers = [U3ChatLiveSend(clientID: "r1", result: .failed)]
    let (store, box) = await openStore(data)
    #expect(await store.sendAttachment(.route(U3ChatLiveRoute(topicID: 12, title: "老城"))) == .failed)
    #expect(box.messages.last?.kind == .route)
    #expect(box.messages.last?.topicID == "12")
    #expect(box.messages.last?.failed == true)
    // Without send permission nothing is offered at all.
    let quiet = FakeChatData()
    quiet.permissions = .none
    quiet.latestPages = [page([])]
    let (closed, _) = await openStore(quiet)
    #expect(closed.attach == .none)
}

// MARK: - Review (ui-3, 12-22, second read)

@MainActor
@Test func onlyARefusedMessageMayGoOutAsANewOne() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.sendAnswers = [U3ChatLiveSend(clientID: "u1", result: .notConfirmed)]
    let (store, _) = await openStore(data)
    _ = await store.send("one")
    await store.retry(store.pending[0].localID)
    // A not confirmed row tells the provider it was not refused.
    #expect(data.retriedRefused == [false])
    #expect(store.pending.map(\.state) == [.notConfirmed])

    let refused = FakeChatData()
    refused.latestPages = [page([])]
    refused.sendAnswers = [U3ChatLiveSend(clientID: "f1", result: .failed)]
    let (other, _) = await openStore(refused)
    _ = await other.send("two")
    await other.retry(other.pending[0].localID)
    #expect(refused.retriedRefused == [true])
}

@MainActor
@Test func comingBackReadsFirstWhenTheLastReadIsOld() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "a")]), page([text(1, "a"), text(2, "b")])]
    let (store, box) = await openStore(data)
    let opened = Date()
    // Older than one interval.
    store.now = { opened.addingTimeInterval(7200) }
    let loop = Task { @MainActor in await store.pollWhileVisible(interval: .seconds(3600)) }
    for _ in 0..<50 where data.latestCalls.count < 2 { await Task.yield() }
    #expect(data.latestCalls == [true, false])
    #expect(box.messages.map(\.id) == ["live-1", "live-2"])
    loop.cancel()

    // A fresh read: the loop sleeps first.
    let fresh = FakeChatData()
    fresh.latestPages = [page([]), page([])]
    let (recent, _) = await openStore(fresh)
    let quiet = Task { @MainActor in await recent.pollWhileVisible(interval: .seconds(3600)) }
    for _ in 0..<50 { await Task.yield() }
    #expect(fresh.latestCalls == [true])
    quiet.cancel()
}

// MARK: - Step B review (ui-3, 12-22)

@Test func aRetryNeverAnswersWithAnotherMessage() {
    // Route A was refused, picture B was then sent and is still acknowledged: a tap on A is not about B.
    #expect(U3ChatLiveRetryDecision.step(asked: "A", held: .sent(clientID: "B")) == .notHeld)
    #expect(U3ChatLiveRetryDecision.step(asked: "A", held: .sent(clientID: nil)) == .notHeld)
    #expect(U3ChatLiveRetryDecision.step(asked: "B", held: .sent(clientID: "B")) == .answerSent)
    #expect(U3ChatLiveRetryDecision.step(asked: "A", held: .sending(clientID: "A")) == .wait)
    #expect(U3ChatLiveRetryDecision.step(asked: "A", held: .sending(clientID: "B")) == .notHeld)
    #expect(U3ChatLiveRetryDecision.step(asked: "A", held: .unknown(clientID: "A")) == .check)
    #expect(U3ChatLiveRetryDecision.step(asked: "A", held: .unknown(clientID: "B")) == .notHeld)
    #expect(U3ChatLiveRetryDecision.step(asked: "A", held: .refused(clientID: "A")) == .resendRefused)
    #expect(U3ChatLiveRetryDecision.step(asked: "A", held: .nothing) == .notHeld)
}

@MainActor
@Test func aPictureWhoseUploadFailedIsChosenAgainNotRetried() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    let sent = U3ChatLiveMessage(id: 41, sender: me, body: .picture, sentAt: nil)
    data.attachmentAnswers = [U3ChatLiveSend(clientID: nil, result: .failed), U3ChatLiveSend(clientID: "p2", result: .sent(sent))]
    let (store, box) = await openStore(data)
    #expect(await store.sendPicture() == .failed)
    let failed = store.pending[0].localID
    #expect(store.needsChoosingAgain(failed))
    // A cancelled picker keeps the failed row.
    data.picked = nil
    #expect(await store.chooseAgain(failed) == nil)
    #expect(store.pending.map(\.localID) == [failed])
    // A new pick replaces it and goes out.
    data.picked = Data([9])
    #expect(await store.chooseAgain(failed) == .sent(sent))
    #expect(store.pending.isEmpty)
    #expect(box.messages.map(\.id) == ["live-41"])
    #expect(data.retriedAttachments.isEmpty)
    // A failed route is retried as usual, never chosen again.
    data.attachmentAnswers = [U3ChatLiveSend(clientID: "r9", result: .failed)]
    _ = await store.sendAttachment(.route(U3ChatLiveRoute(topicID: 3, title: "x")))
    #expect(store.needsChoosingAgain(store.pending[0].localID) == false)
}

@MainActor
@Test func aRefusedAttachmentStaysAndTheNextOneWaits() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    // The provider answers .busy while the engine keeps the refused one.
    data.attachmentAnswers = [U3ChatLiveSend(clientID: "r1", result: .failed), U3ChatLiveSend(clientID: nil, result: .busy)]
    let (store, _) = await openStore(data)
    _ = await store.sendAttachment(.route(U3ChatLiveRoute(topicID: 3, title: "x")))
    let refused = store.pending[0].localID
    // Failed, so it may go, but only once the engine lets go of it.
    #expect(store.canDiscard(refused))
    data.letGoAnswer = false
    #expect(store.discard(refused) == false)
    #expect(data.letGoIDs == ["r1"])
    #expect(store.pending.count == 1)
    #expect(await store.sendAttachment(.route(U3ChatLiveRoute(topicID: 4, title: "y"))) == .busy)
    #expect(store.pending.map(\.localID) == [refused])
}

@MainActor
@Test func aSentPictureKeepsItsPlaceAndSize() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.attachmentAnswers = [U3ChatLiveSend(clientID: "p3", result: .notConfirmed),
                              U3ChatLiveSend(clientID: nil, result: .sent(U3ChatLiveMessage(id: 40, sender: me, body: .picture, sentAt: nil)))]
    let (store, box) = await openStore(data)
    _ = await store.sendPicture()
    let local = store.pending[0].localID
    U3ChatLiveNames.aspects[U3ChatLive.localPicturePath(local)] = 0.75
    #expect(box.messages.map(\.src) == [U3ChatLive.localPicturePath(local)])
    await store.retry(local)
    // The open viewer counts by place, so the picture stays the same one under its server path.
    #expect(box.messages.map(\.src) == ["live-picture:7:40"])
    #expect(U3ChatLiveNames.aspects["live-picture:7:40"] == 0.75)
}

// MARK: - The approved pages with a real conversation

@MainActor
@Test func aRealGroupTakesNothingFromTheSampleRooms() async {
    let data = FakeChatData()
    data.row = U3ChatLiveConversation(id: 7, kind: .group, title: "夜跑搭子", peerID: nil, muted: false)
    data.latestPages = [page([text(1, "hi")])]
    let store = U3ChatLiveStore(conversationID: 7, data: data, kind: .group)
    let box = L06ChatBox(kind: .room, state: "normal", live: true)
    #expect(box.phase == "loading")
    #expect(box.roomName.zh == "群聊")
    store.attach(box)
    await store.open()
    #expect(box.roomName.zh == "夜跑搭子")
    #expect(box.channelName.zh == "夜跑搭子")
    #expect(box.notice == nil)
    #expect(box.members.isEmpty)
    #expect(box.club == nil)
    #expect(box.roomOwner == false)
    #expect(box.roomReadonly == false)
    #expect(box.role("u42") == "member")
    #expect(box.role("me") == "member")
}

@MainActor
@Test func aSampleRoomStaysAsDrawn() {
    let box = L06ChatBox(kind: .room, state: "normal")
    #expect(box.phase == "normal")
    #expect(box.roomName.zh == "外滩夜行俱乐部")
    #expect(box.role("host") == "owner")
}

@MainActor
@Test func theListSaysWhichLookAChatOpensIn() {
    #expect(U3ChatLiveKind(param: "group") == .group)
    #expect(U3ChatLiveKind(param: "direct") == .direct)
    #expect(U3ChatLiveKind(param: nil) == nil)
    #expect(U3ChatLiveKind(param: "club") == nil)
    #expect(U3ChatLiveKind(.group) == .group)
    #expect(U3ChatLiveKind(.merchant) == .direct)
    #expect(U3ChatLiveKind(.system) == .system)
    #expect(U3ChatLiveKind(.other) == nil)
    let route = L06Route(pageID: "im-chat", state: "normal", params: ["conversation": "7"])
    #expect(U3ChatLiveStore(route: route, kind: .group, data: FakeChatData()).kind == .group)
    #expect(U3ChatLiveStore(route: L06Route(pageID: "im-chat", state: "normal", params: [:]), data: FakeChatData()).isOn == false)
}

@MainActor
@Test func aReportCarriesTheChosenReason() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "hi")])]
    let (store, _) = await openStore(data)
    #expect(await store.report(messageID: 1, reason: "诈骗或虚假信息") == .done)
    #expect(await store.report(messageID: nil, reason: "其他问题") == .done)
    #expect(data.reports == ["1 诈骗或虚假信息", "latest 其他问题"])
}

@MainActor
@Test func onlyThePollLineCountsAsAPoll() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "hi"), U3ChatLiveMessage(id: 2, sender: peer, body: .poll(question: "?"), sentAt: nil)])]
    let (store, _) = await openStore(data, kind: .group)
    #expect(store.isPoll("live-2"))
    #expect(!store.isPoll("live-1"))
    #expect(!store.isPoll("live-local-1"))
}

// MARK: - Review of e755bdd19 (ui-3, 12-22)

@MainActor
@Test func aRenewedKeyForTheSameAccountReadsAgainQuietly() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "a")]), page([text(1, "a"), text(2, "b")]), page([text(1, "a"), text(2, "b")])]
    data.sendAnswers = [U3ChatLiveSend(clientID: "k1", result: .notConfirmed)]
    let (store, box) = await openStore(data)
    _ = await store.send("还在吗")
    // The read approval is reissued (every hour): same person, new key.
    data.sessionKey = "s1-renewed"
    #expect(await store.refreshLatest())
    for _ in 0..<20 { await Task.yield() }
    #expect(store.phase == .ready)
    #expect(box.phase == "normal")
    #expect(store.pending.map(\.text) == ["还在吗"])
    #expect(store.pending.map(\.state) == [.notConfirmed])
    #expect(box.messages.map(\.id).prefix(2) == ["live-1", "live-2"])
    #expect(data.latestCalls.contains(true) && data.latestCalls.filter { $0 }.count == 2)
    // The not confirmed message can still be checked with its id.
    await store.retry(store.pending[0].localID)
    #expect(data.retriedIDs == ["k1"])
}

@MainActor
@Test func anOlderNewestPageNeverGoesBehindAMessageJustSent() async {
    // The re-read started before the send and answers after it, without the new message.
    let merged = U3ChatLiveStore.merged([text(1, "a"), text(2, "b"), text(9, "刚发的", from: me)], [text(2, "b"), text(3, "c")], mode: .latest)
    #expect(merged.map(\.id) == [1, 2, 3, 9])
}

// MARK: - Held requests (ui-3 on #783, A to C)

@MainActor
@Test func aHeldPictureComesBackAsOneRowAndACheckLeavesOneMessage() async {
    let data = FakeChatData()
    let sent = U3ChatLiveMessage(id: 50, sender: me, body: .picture, sentAt: nil)
    data.latestPages = [page([text(1, "a")]), page([text(1, "a"), sent])]
    data.heldRequests = [U3ChatLiveHeld(clientID: "h1", kind: .picture, refused: false)]
    data.attachmentAnswers = [U3ChatLiveSend(clientID: "h1", result: .sent(sent))]
    let (store, box) = await openStore(data)
    #expect(store.pending.count == 1)
    #expect(store.pending[0].clientID == "h1")
    #expect(store.sendState(store.pending[0].localID) == .notConfirmed)
    #expect(box.messages.last?.kind == .image)
    #expect(box.messages.last?.src == U3ChatLive.noCover)
    // Opening again does not add a second row for the same request.
    await store.open()
    #expect(store.pending.count == 1)
    // 再查一次 finds it: exactly one message, no second bubble.
    await store.retry(store.pending[0].localID)
    #expect(data.retriedAttachments == ["h1"])
    #expect(store.pending.isEmpty)
    #expect(box.messages.filter { $0.id == "live-50" }.count == 1)
}

@MainActor
@Test func aRefusedHeldPictureCanBeDeletedAndFreesPlus() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.heldRequests = [U3ChatLiveHeld(clientID: "nf", kind: .picture, refused: true)]
    data.attachmentAnswers = [U3ChatLiveSend(clientID: "new", result: .sent(U3ChatLiveMessage(id: 51, sender: me, body: .picture, sentAt: nil)))]
    let (store, _) = await openStore(data)
    let local = store.pending[0].localID
    #expect(store.sendState(local) == .failed)
    #expect(store.canDiscard(local))
    #expect(store.discard(local))
    #expect(data.letGoIDs == ["nf"])
    #expect(store.pending.isEmpty)
    // ＋ is free again.
    #expect(await store.sendPicture() == .sent(U3ChatLiveMessage(id: 51, sender: me, body: .picture, sentAt: nil)))
}

@MainActor
@Test func anEngineThatHoldsOnKeepsTheRow() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.heldRequests = [U3ChatLiveHeld(clientID: "r1", kind: .route(U3ChatLiveRoute(topicID: 3, title: "")), refused: true)]
    data.letGoAnswer = false
    let (store, box) = await openStore(data)
    #expect(box.messages.last?.kind == .route)
    #expect(store.discard(store.pending[0].localID) == false)
    #expect(store.pending.count == 1)
}

@MainActor
@Test func aHeldTextComesBackAndIsCheckedWithItsID() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.heldRequests = [U3ChatLiveHeld(clientID: "t1", kind: .text("还在吗"), refused: false)]
    let (store, box) = await openStore(data)
    #expect(box.messages.last?.text.zh == "还在吗")
    #expect(await store.send("新的") == .busy)
    await store.retry(store.pending[0].localID)
    #expect(data.retriedIDs == ["t1"])
    #expect(data.retriedRefused == [false])
}

@MainActor
@Test func aReceivedPlaceCarriesNoPoint() {
    // GCJ-02 unless labelled: the chat keeps the name and address and opens Maps by search, never by a point.
    let place = U3ChatLiveMessage(id: 60, sender: peer, body: .card(U3ChatLiveCard(kind: .place, title: "老码头", lines: ["中山南路 479 号"], topicID: nil)), sentAt: nil)
    let bubble = U3ChatLiveStore.bubble(place, conversationID: 7, kind: .group)
    #expect(bubble.kind == .location)
    #expect(bubble.text.zh == "老码头")
    #expect(bubble.detail?.zh == "中山南路 479 号")
    #expect(bubble.topicID == nil)
}

// MARK: - Review of 6822b2831 (ui-3, 12-22): the app's own wiring

@Test func letGoFollowsWhatTheEngineHolds() {
    // Something else was sent after the refused one: the engine holds nothing for it, the row can go.
    #expect(U3ChatLiveRetryDecision.letGo(asked: "A", held: .sent(clientID: "B"), uploadHoldsOwn: false) == .nothingHeld)
    #expect(U3ChatLiveRetryDecision.letGo(asked: "A", held: .nothing, uploadHoldsOwn: false) == .nothingHeld)
    #expect(U3ChatLiveRetryDecision.letGo(asked: "A", held: .refused(clientID: "B"), uploadHoldsOwn: false) == .nothingHeld)
    // The app's wiring: the upload owner holds nothing of its own, so the send owner lets go.
    #expect(U3ChatLiveRetryDecision.letGo(asked: "A", held: .refused(clientID: "A"), uploadHoldsOwn: false) == .sendOwner)
    #expect(U3ChatLiveRetryDecision.letGo(asked: "A", held: .refused(clientID: "A"), uploadHoldsOwn: true) == .uploadOwner)
    #expect(U3ChatLiveRetryDecision.letGo(asked: "A", held: .sending(clientID: "A"), uploadHoldsOwn: false) == .busy)
}

@MainActor
@Test func aPickerThatCannotOpenIsSaidNotSilent() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.pickBlocked = true
    let (store, _) = await openStore(data)
    #expect(await store.sendPicture() == nil)
    #expect(store.pickUnavailable)
    data.pickBlocked = false
    data.picked = nil
    #expect(await store.sendPicture() == nil)
    #expect(store.pickUnavailable == false)
}

/// QA-386 check: 举报对方 is offered only when there is a message of the other person on the server to report.
@MainActor
@Test func reportThemNeedsTheirMessage() {
    let mine = L06Bubble(id: "live-30", author: "me", kind: .text, text: CheinCopy(zh: "周六见", en: "See you Saturday"))
    let theirs = L06Bubble(id: "live-31", author: "live-42", kind: .text, text: CheinCopy(zh: "好的", en: "Sure"))
    let unsent = L06Bubble(id: "live-local-1", author: "live-42", kind: .text, text: CheinCopy(zh: "好的", en: "Sure"))
    #expect(L06ChatView.offersReportPeer(allowed: true, messages: [mine, theirs]))
    #expect(!L06ChatView.offersReportPeer(allowed: true, messages: [mine]))
    #expect(!L06ChatView.offersReportPeer(allowed: true, messages: [mine, unsent]))
    #expect(!L06ChatView.offersReportPeer(allowed: false, messages: [mine, theirs]))
}

/// A live channel marks a message that mentions the signed-in person (bar and tinted row), as the sample page does.
@MainActor
@Test func aLiveMentionKnowsMyNameFromTheAccount() {
    #expect(L06ChatView.mentionMarks(name: "探索者") == ["@所有人", "@Everyone", "@探索者"])
    #expect(L06ChatView.mentionMarks(name: "  ") == ["@所有人", "@Everyone"])
    #expect(L06ChatView.mentionMarks(name: nil) == ["@所有人", "@Everyone"])
}

/// QA-472: a sign-up card comes with a theme id only; it says 报名成功, never the word 卡片.
@Test @MainActor func aCardWithoutATitleSaysWhatItIs() {
    let sender = U3ChatLiveSender(id: 0, name: "", isMe: false)
    func title(_ kind: U3ChatLiveCard.Kind, _ title: String = "") -> String {
        let card = U3ChatLiveCard(kind: kind, title: title, lines: [], topicID: 88)
        let message = U3ChatLiveMessage(id: 1, sender: sender, body: .card(card), sentAt: nil)
        return U3ChatLiveStore.bubble(message, conversationID: 1, kind: .system).text.zh
    }
    #expect(title(.signup) == "报名成功")
    #expect(title(.route) == "路线暂不可用")
    #expect(title(.place) == "共享位置")
    #expect(title(.other) == "通知")
    #expect(title(.signup, "外滩夜行") == "外滩夜行")
}

/// Pictures of 30: the room's name stood in the bar with one character. The limit leaves the buttons free.
@Test func theRoomNameHasRoomUpToTheButtons() {
    #expect(L06ChatBarLine.limit(page: 402, buttons: 2) == 200)
    #expect(L06ChatBarLine.limit(page: 402, buttons: 3) == 150)
    #expect(L06ChatBarLine.limit(page: 0, buttons: 2) == L06ChatBarLine.limit(page: 375, buttons: 2))
    #expect(L06ChatBarLine.limit(page: 100, buttons: 3) == 44)
}

@MainActor
@Test func aGroupChatReadAsClosedIsReadOnly() async {
    // 12-26: a closed group kept its composer and 打个招呼, whose sends `send()` dropped without a word.
    let data = FakeChatData()
    data.row = U3ChatLiveConversation(id: 7, kind: .group, title: "夜行群", peerID: nil, muted: false)
    data.latestPages = [.failed(.closed)]
    let (store, box) = await openStore(data, kind: .group)
    #expect(box.phase == "ended")
    #expect(store.readOnlyLine == CheinCopy(zh: "聊天已结束，只能查看", en: "This chat has ended. Read only"))
    #expect(await store.send("hi") == nil)
    #expect(data.sentTexts.isEmpty)
}

// MARK: - System cards (server-notices-1226)

@MainActor
@Test func systemCardsKeepTheirTargetAndSayWhatToDoNext() {
    let notice = U3ChatLiveCard(kind: .other, title: "场次取消通知", lines: ["“夜行”已取消。"], topicID: nil, target: .ticketWallet)
    let cancelled = U3ChatLiveStore.bubble(U3ChatLiveMessage(id: 70, sender: U3ChatLiveSender(id: 0, name: "", isMe: false), body: .card(notice), sentAt: nil), conversationID: 1, kind: .system)
    #expect(cancelled.kind == .card)
    #expect(cancelled.opens == .ticketWallet)
    #expect(cancelled.topicID == nil)

    let review = U3ChatLiveCard(kind: .other, title: "审核未通过", lines: ["原因：x\n第二行"], topicID: nil, target: .post(41),
                                followUp: "请通过客服提供审核任务编号补充材料。", taskNumber: 77)
    let bubble = U3ChatLiveStore.bubble(U3ChatLiveMessage(id: 71, sender: U3ChatLiveSender(id: 0, name: "", isMe: false), body: .card(review), sentAt: nil), conversationID: 1, kind: .system)
    #expect(bubble.opens == .post(41))
    #expect(bubble.detail?.zh == "原因：x 第二行\n请通过客服提供审核任务编号补充材料。 任务编号 77")
    #expect(bubble.detail?.en == "原因：x 第二行\n请通过客服提供审核任务编号补充材料。 Task no. 77")

    // Without a follow-up or task number nothing is added; without an id nothing opens.
    let plain = U3ChatLiveCard(kind: .other, title: "通知", lines: [], topicID: nil)
    let quiet = U3ChatLiveStore.bubble(U3ChatLiveMessage(id: 72, sender: U3ChatLiveSender(id: 0, name: "", isMe: false), body: .card(plain), sentAt: nil), conversationID: 1, kind: .system)
    #expect(quiet.detail == nil)
    #expect(quiet.opens == nil)
    let numberOnly = U3ChatLiveCard(kind: .other, title: "通知", lines: [], topicID: nil, taskNumber: 5)
    #expect(U3ChatLiveStore.nextStep(numberOnly) == CheinCopy(zh: "任务编号 5", en: "Task no. 5"))
    #expect(U3ChatLiveStore.nextStep(U3ChatLiveCard(kind: .other, title: "通知", lines: [], topicID: nil, taskNumber: 0)) == nil)
}

// chat2-1226 (FN F-im row 49): opening an official notice's card counts one click for its `bcId`, nothing else does.
@MainActor
@Test func aNoticeCardCarriesItsBroadcastAndCountsWhenOpened() async {
    let card = U3ChatLiveCard(kind: .other, title: "活动变更", lines: [], topicID: nil, target: .activity(5), broadcastID: 91)
    let notice = U3ChatLiveMessage(id: 70, sender: peer, body: .card(card), sentAt: nil)
    #expect(U3ChatLiveStore.bubble(notice, conversationID: 7, kind: .direct).noticeID == 91)
    let plain = U3ChatLiveCard(kind: .other, title: "活动变更", lines: [], topicID: nil, target: .activity(5))
    #expect(U3ChatLiveStore.bubble(U3ChatLiveMessage(id: 71, sender: peer, body: .card(plain), sentAt: nil), conversationID: 7, kind: .direct).noticeID == nil)
    #expect(U3ChatLiveCard(kind: .other, title: "x", lines: [], topicID: nil, broadcastID: 0).broadcastID == nil)

    let data = FakeChatData()
    data.latestPages = [page([notice])]
    let (store, _) = await openStore(data)
    store.noticeOpened(91)
    for _ in 0..<5 { await Task.yield() }
    #expect(data.noticeClicks == [91])
    store.noticeOpened(0)
    for _ in 0..<5 { await Task.yield() }
    #expect(data.noticeClicks == [91])
}

// chat2-1226 (FN F-im row 22): 我的举报 shows the server's count of new report updates, and no figure without one.
@MainActor
@Test func theReportEntryShowsTheServerCountOnly() async {
    let data = FakeChatData()
    data.latestPages = [page([text(1, "通知")])]
    let (store, _) = await openStore(data)
    #expect(store.reportUnread == nil)
    data.unreadReports = 3
    await store.readReportUnread()
    #expect(store.reportUnread == 3)
    data.unreadReports = nil
    await store.readReportUnread()
    #expect(store.reportUnread == nil)
    #expect(L06ChatView.reportLabel(nil) == CheinCopy(zh: "我的举报", en: "My reports"))
    #expect(L06ChatView.reportLabel(2) == CheinCopy(zh: "我的举报，2 条新进度", en: "My reports, 2 new updates"))
}

// requests-1226 (#1429 wish 1): the server's request state draws the bar; one tap sends one decision; only the server's
// code 200 takes the bar away; a refusal keeps it and its sentence; no answer reads the chat again.
@MainActor
@Test func aMessageRequestIsDecidedOnceAndOnlyTheServerTakesTheBarAway() async {
    let data = FakeChatData()
    data.requestState = .incoming
    data.latestPages = [page([text(1, "你好")]), page([text(1, "你好")]), page([text(1, "你好")])]
    let (store, box) = await openStore(data)
    #expect(store.request == .incoming)
    #expect(box.request)

    var answers: [U3ChatLiveRequestAnswer] = []
    data.requestAnswers = [.refused(reason: "消息请求状态已变化，请刷新后重试", changed: true)]
    store.decideRequest(accept: true) { answers.append($0) }
    store.decideRequest(accept: true) { answers.append($0) }
    for _ in 0..<20 { await Task.yield() }
    #expect(data.decisions == [true])
    #expect(answers == [.refused(reason: "消息请求状态已变化，请刷新后重试", changed: true)])
    #expect(box.request)
    #expect(data.latestCalls.count == 2)

    data.requestAnswers = [.done]
    store.decideRequest(accept: true) { answers.append($0) }
    for _ in 0..<20 { await Task.yield() }
    #expect(data.decisions == [true, true])
    #expect(answers.last == .done)
    #expect(data.latestCalls.count == 3)
    #expect(store.request == U3ChatLiveRequest.none)
    #expect(!box.request)
    #expect(box.gateSent == nil)

    // The sender's side: 等待对方接受 from the server's word alone.
    data.requestState = .waiting
    store.push()
    #expect(box.gateSent == true)
    #expect(!box.request)
}

// requests-1226 (#1429 wish 2): 查看生成时记录 reads the current record of the card's task; 重试 only when it can change.
@MainActor
@Test func theReviewLogReadsTheTaskAndRetriesOnlyWhenItCanChange() async {
    let card = U3ChatLiveCard(kind: .other, title: "审核未通过", lines: ["含广告"], topicID: nil, taskNumber: 88, reviewTask: 88)
    let message = U3ChatLiveMessage(id: 80, sender: peer, body: .card(card), sentAt: nil)
    #expect(U3ChatLiveStore.bubble(message, conversationID: 7, kind: .direct).reviewTask == 88)
    #expect(U3ChatLiveCard(kind: .other, title: "x", lines: [], topicID: nil, reviewTask: 0).reviewTask == nil)

    let data = FakeChatData()
    data.latestPages = [page([message])]
    let (store, _) = await openStore(data)
    #expect(store.offersReviewLog)
    let log = U3ChatLiveReviewLog(status: "审核未通过", steps: [.init(time: "2026-12-26 09:40", label: "审核未通过", reason: "含广告")])
    data.reviewReads = [.failed(reason: nil, retry: true), .loaded(log)]
    store.openReview(taskID: 88, title: CheinCopy(zh: "审核未通过", en: "审核未通过"), lines: [], chinese: true)
    #expect(store.review?.phase == .loading)
    for _ in 0..<10 { await Task.yield() }
    #expect(store.review?.phase == .failed(reason: nil, retry: true))
    store.retryReview(chinese: true)
    for _ in 0..<10 { await Task.yield() }
    #expect(store.review?.phase == .ready(log))
    #expect(data.reviewTasks == [88, 88])

    data.reviewReads = [.failed(reason: "无权查看该审批记录", retry: false)]
    store.openReview(taskID: 88, title: CheinCopy(zh: "x", en: "x"), lines: [], chinese: true)
    for _ in 0..<10 { await Task.yield() }
    store.retryReview(chinese: true)
    for _ in 0..<10 { await Task.yield() }
    #expect(data.reviewTasks == [88, 88, 88])
    #expect(L06ChatView.reviewFailureLine("无权查看该审批记录", retry: false) == CheinCopy(zh: "无权查看该审批记录", en: "This record can't be read."))
    #expect(L06ChatView.reviewFailureLine("java.lang.Exception", retry: true).zh == "网络异常，审核记录没有加载")
}

// allin15-chat (parity "Messages" rank 6): a system card's own buttons reach the row in the server's order, each with
// its page; only buttons whose page opens are drawn, and a button without text says 查看详情.
@MainActor
@Test func aSystemCardKeepsItsOwnButtonsAndDrawsOnlyThoseThatOpen() {
    let buttons: [U3ChatLiveButton] = [
        U3ChatLiveButton(title: "我的优惠券", target: .couponWallet),
        U3ChatLiveButton(title: "", target: .activity(5))
    ]
    let card = U3ChatLiveCard(kind: .other, title: "优惠券到账", lines: [], topicID: nil, broadcastID: 91, buttons: buttons)
    let bubble = U3ChatLiveStore.bubble(U3ChatLiveMessage(id: 80, sender: U3ChatLiveSender(id: 0, name: "", isMe: false),
                                                          body: .card(card), sentAt: nil), conversationID: 1, kind: .system)
    #expect(bubble.buttons == buttons)
    #expect(bubble.noticeID == 91)
    let plain = U3ChatLiveCard(kind: .other, title: "通知", lines: [], topicID: nil)
    #expect(U3ChatLiveStore.bubble(U3ChatLiveMessage(id: 81, sender: peer, body: .card(plain), sentAt: nil), conversationID: 1, kind: .direct).buttons.isEmpty)

    #expect(L06ChatView.page(.couponWallet) == "coupon-wallet")
    #expect(L06ChatView.page(.ticketWallet) == "ticket-wallet")
    #expect(L06ChatView.page(.activity(5)) == "activity-detail")
    #expect(L06ChatView.page(.topic(5)) == "topic-detail")
    #expect(L06ChatView.page(.post(5)) == "post-detail")
    let open: [U3ChatLiveButton] = L06ChatView.openableButtons(buttons, canOpen: { (page: String) -> Bool in page == "activity-detail" })
    #expect(open == [buttons[1]])
    #expect(L06ChatView.openableButtons(buttons, canOpen: { (_: String) -> Bool in false }).isEmpty)
    #expect(L06ChatView.buttonTitle(buttons[0]) == CheinCopy(zh: "我的优惠券", en: "我的优惠券"))
    #expect(L06ChatView.buttonTitle(buttons[1]) == CheinCopy(zh: "查看详情", en: "View details"))
}

// allin15-chat (MP chat `onNoticeToggle` / `openNotices`): a long system notice opened in full stays open when the
// page reads the newest messages again; the others stay folded.
@MainActor
@Test func anOpenedNoticeStaysOpenAcrossAReread() async {
    let system = U3ChatLiveSender(id: 0, name: "", isMe: false)
    let long = String(repeating: "活动规则有变化，请留意。", count: 12)
    let data = FakeChatData()
    data.latestPages = [page([text(1, long, from: system), text(2, "第二条", from: system, at: 60)])]
    let (store, box) = await openStore(data, kind: .system)
    #expect(box.messages.map(\.kind) == [.notice, .notice])
    let first: String = box.messages[0].id
    box.messages[0].expanded = true
    data.latestPages = [page([text(1, long, from: system), text(2, "第二条", from: system, at: 60), text(3, "新通知", from: system, at: 120)])]
    #expect(await store.refreshLatest())
    #expect(box.messages.count == 3)
    #expect(box.messages.first { $0.id == first }?.expanded == true)
    #expect(box.messages.filter(\.expanded).count == 1)

    let rows: [L06Bubble] = [L06Bubble(id: "a", author: "sys", kind: .notice, text: CheinCopy(zh: "x", en: "x"))]
    #expect(U3ChatLiveStore.keepingOpened(rows, from: []) == rows)
}

// allin15-chat: 重新发送 and 再查一次 hand the server's answer back, so the page says it; a send whose account changes
// before the answer says nothing and leaves no row behind.
@MainActor
@Test func aRetryReturnsItsAnswerAndAnAccountChangeEndsASend() async {
    let data = FakeChatData()
    data.latestPages = [page([])]
    data.sendAnswers = [U3ChatLiveSend(clientID: "r1", result: .failed, reason: "内容违规")]
    data.retryAnswers = [U3ChatLiveSend(clientID: nil, result: .failed, reason: "发送太频繁"),
                         U3ChatLiveSend(clientID: nil, result: .notConfirmed),
                         U3ChatLiveSend(clientID: nil, result: .sent(text(12, "x", from: me)))]
    let (store, _) = await openStore(data)
    #expect(await store.send("x") == .failed)
    let id = store.pending[0].localID
    #expect(await store.retry(id) == .failed)
    #expect(store.refusal(id) == "发送太频繁")
    #expect(await store.retry(id) == .notConfirmed)
    #expect(await store.retry(id) == .sent(text(12, "x", from: me)))
    #expect(await store.retry("live-local-none") == nil)

    let other = FakeChatData()
    other.latestPages = [page([])]
    other.holdSend = true
    let (second, box) = await openStore(other)
    let sending = Task { @MainActor in await second.send("在吗") }
    await waitUntil { second.pending.first?.state == .sending }
    other.accountKey = "a2"
    other.release(U3ChatLiveSend(clientID: "late", result: .sent(text(13, "在吗", from: me))))
    #expect(await sending.value == nil)
    #expect(second.pending.isEmpty)
    #expect(box.messages.isEmpty)
}
