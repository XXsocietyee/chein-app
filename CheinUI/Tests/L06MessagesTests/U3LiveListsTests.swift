import Foundation
import CoreGraphics
import Testing
import CheinDesign
import CheinRoute
@testable import L06Messages

// u3 live lists: the mapping that lives in CheinUI. Live notices and invitations into page rows, people's pictures on
// live conversations, the send kind on every outgoing message, and chat pictures read through the app's reader.

private func shanghai() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    return calendar
}

private func at(_ day: Int, _ hour: Int = 12) -> Date {
    shanghai().date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
}

// MARK: - Notices

@Test func noticeGroupsByDay() {
    let now = at(22, 15)
    #expect(U3ImListMap.group(at(22, 9), now: now, calendar: shanghai()) == 0)
    #expect(U3ImListMap.group(at(19), now: now, calendar: shanghai()) == 1)
    #expect(U3ImListMap.group(at(16), now: now, calendar: shanghai()) == 1)
    #expect(U3ImListMap.group(at(15), now: now, calendar: shanghai()) == 2)
    #expect(U3ImListMap.group(nil, now: now, calendar: shanghai()) == 2)
}

@MainActor @Test func noticeOpensItsChatWithoutFollowBack() {
    let live = U3ImListLiveNotice(conversationID: 41, kind: .system, name: "城瘾小助手", at: at(22, 9), unread: true)
    let note = U3ImListMap.note(live, now: at(22, 15), calendar: shanghai())
    #expect(note.id == "im-41")
    #expect(note.group == 0)
    #expect(note.unread)
    #expect(note.text.zh == "**城瘾小助手**")
    #expect(note.sub.zh.hasSuffix("系统通知"))
    #expect(note.trail == .none)
    #expect(note.personID == nil)
    #expect(note.route?.page == "im-chat")
    #expect(note.route?.context?["conversation"] == "41")
    if case .symbol(let name) = note.lead { #expect(name == "megaphone") } else { Issue.record("lead is not a symbol") }
}

@MainActor @Test func noticeNameFallsBackAndCannotBreakTheBold() {
    let empty = U3ImListMap.note(U3ImListLiveNotice(conversationID: 7, kind: .merchant, name: "  ", at: nil, unread: false),
                                 now: at(22), calendar: shanghai())
    #expect(empty.text.zh == "**商家**")
    #expect(empty.text.en == "**Merchant**")
    #expect(empty.sub.zh == "商家消息")
    #expect(empty.group == 2)
    let tricky = U3ImListMap.note(U3ImListLiveNotice(conversationID: 8, kind: .merchant, name: "**河畔**咖啡", at: nil, unread: false),
                                  now: at(22), calendar: shanghai())
    #expect(tricky.text.zh == "**河畔咖啡**")
}

@MainActor @Test func followBackOnlyWithAPerson() {
    let with = U3ImListMap.note(U3ImListLiveNotice(conversationID: 9, kind: .system, name: "墨墨", at: nil, unread: false, personID: "55"),
                                now: at(22), calendar: shanghai())
    #expect(with.trail == .followBack)
    #expect(with.personID == "55")
    let blank = U3ImListMap.note(U3ImListLiveNotice(conversationID: 9, kind: .system, name: "墨墨", at: nil, unread: false, personID: ""),
                                 now: at(22), calendar: shanghai())
    #expect(blank.trail == .none)
}

@MainActor @Test func liveLoadsMapEmptyAndFailure() {
    let rows: CheinLoad<[U3ImListLiveNotice]> = .loaded([])
    if case .empty = U3ImListMap.load(rows, { $0.map { U3ImListMap.note($0, now: at(22)) } }) {} else { Issue.record("an empty list is .empty") }
    let failed: CheinLoad<[U3ImListLiveNotice]> = .failed(message: "x")
    if case .failed(let message) = U3ImListMap.load(failed, { $0.map { U3ImListMap.note($0, now: at(22)) } }) {
        #expect(message == "x")
    } else {
        Issue.record("a failure stays a failure, never samples")
    }
}

// MARK: - Invitations

@MainActor @Test func inviteStatusDependsOnDirection() {
    let received = U3ImListMap.invite(U3ImListLiveInvite(id: 3, sent: false, partner: "弄堂咖啡", topic: "苏州河胶片计划", topicID: 12,
                                                         status: .waiting, at: nil, message: "  "))
    #expect(received.status == .pending)
    #expect(received.id == "3")
    #expect(received.topicID == "12")
    #expect(received.message == nil)
    #expect(received.picture == nil)
    let sent = U3ImListMap.invite(U3ImListLiveInvite(id: 4, sent: true, partner: "", topic: "", topicID: nil,
                                                     status: .waiting, at: nil, message: "第 2 站"))
    #expect(sent.status == .awaitingReply)
    #expect(sent.partner.zh == "合作方")
    #expect(sent.topic.zh == "主题")
    #expect(sent.topicID == "")
    #expect(sent.message?.zh == "第 2 站")
    for (live, page) in [(U3ImListLiveInvite.Status.accepted, U3ImListInvite.Status.accepted), (.declined, .declined), (.expired, .expired)] {
        let row = U3ImListMap.invite(U3ImListLiveInvite(id: 5, sent: true, partner: "a", topic: "b", topicID: 1, status: live, at: nil, message: nil))
        #expect(row.status == page)
    }
}

@MainActor
private final class ReadOnlyInvites: U3ImListLiveInvites {
    var answered = 0
    var answersInvitations: Bool { false }
    func liveInvitations(sent: Bool) async -> CheinLoad<[U3ImListLiveInvite]> {
        .loaded([U3ImListLiveInvite(id: 1, sent: sent, partner: "p", topic: "t", topicID: 2, status: .waiting, at: nil, message: nil)])
    }
    func answerInvitation(id: Int, accept: Bool) async -> Bool {
        answered += 1
        return true
    }
}

@MainActor @Test func inviteAnswerIsNeverSentWhenTheServerCannotTakeIt() async {
    let live = ReadOnlyInvites()
    let bridge = U3ImListInvitesBridge(live)
    #expect(bridge.canAnswer == false)
    #expect(await bridge.answer(inviteID: "1", accept: true) == false)
    #expect(live.answered == 0)
    if case .loaded(let rows) = await bridge.invitations(sent: false) {
        #expect(rows.first?.status == .pending)
    } else {
        Issue.record("received invitations load")
    }
}

// MARK: - People's pictures on live conversations

@MainActor @Test func liveConversationKeepsThePicture() {
    let url = URL(string: "https://img.example/a.jpg")!
    let direct = L06LiveConversation(id: 1, kind: .direct, title: "阿柚", peerID: 9, lastAt: nil, unread: 0, muted: false, avatar: url)
    let row = U3ImListView.liveConv(direct)
    #expect(row.avatar == url)
    #expect(row.picture == nil)
    #expect(row.initials == "阿")
    #expect(row.last.zh.isEmpty)
    let system = L06LiveConversation(id: 2, kind: .system, title: "", peerID: nil, lastAt: nil, unread: 0, muted: false, avatar: url)
    #expect(U3ImListView.liveConv(system).avatar == nil)
    let none = L06LiveConversation(id: 3, kind: .direct, title: "林野", peerID: 4, lastAt: nil, unread: 0, muted: false)
    #expect(U3ImListView.liveConv(none).avatar == nil)
}

// MARK: - Send kind

@MainActor
private final class RecordingSend: U3SendToChatData {
    var isSignedIn = true
    var isOffline = false
    var cards = U3SendToChatCards.routeOnly
    var searchesServer = false
    private(set) var sent: [U3SendToChatOutgoing] = []
    func recentChats(limit: Int) async throws -> [U3SendToChatChat] { [U3SendToChatChat(id: "41", name: "三队", isGroup: true)] }
    func searchChats(_ query: String) async throws -> [U3SendToChatChat] { [] }
    func send(_ message: U3SendToChatOutgoing) async -> U3SendToChatOutcome {
        sent.append(message)
        return .sent
    }
    func arrived(_ message: U3SendToChatOutgoing) async -> Bool? { nil }
}

@MainActor @Test func everyOutgoingSaysWhatTheSheetWasOpenedFor() async {
    for kind in [U3SendToChatKind.route, .theme] {
        let data = RecordingSend()
        let model = U3SendToChatModel(item: U3SendToChatItem(kind: kind, id: "42", title: "外滩夜行"), data: data)
        await model.start()
        if let chat = model.recent.first { model.toggle(chat) }
        await model.send()
        #expect(data.sent.count == 1)
        #expect(data.sent.first?.kind == kind)
        #expect(data.sent.first?.payload == .route(topicID: "42"))
    }
    #expect(U3SendToChatOutgoing(conversationID: "1", clientID: "a", payload: .text("x"), note: nil).kind == nil)
}

// MARK: - Chat pictures through the app's reader

@Test func messagePicturesPageNewestThenOlder() async throws {
    let picture = U3ChatPhotosPicture.message(conversationID: "41", messageID: "9")
    let newest = U3ChatPhotosMessageBatch(messages: [
        U3ChatPhotosMessage(id: "9", senderID: "2", senderName: "阿柚", isMine: false, sentAt: at(21),
                            content: .picture(picture, width: nil, height: nil)),
        U3ChatPhotosMessage(id: "8", senderID: "2", senderName: "阿柚", isMine: false, sentAt: at(21), content: .other)
    ], olderCursor: "8")
    let older = U3ChatPhotosMessageBatch(messages: [
        U3ChatPhotosMessage(id: "3", senderID: "1", senderName: "我", isMine: true, sentAt: at(19),
                            content: .picture(.message(conversationID: "41", messageID: "3"), width: nil, height: nil))
    ], olderCursor: nil)
    let asked = Asked()
    let source = U3ChatPhotosMessagesSource(loaded: [], fetchOlder: { before, _ in
        await asked.add(before)
        return before == nil ? newest : older
    })
    let page = try await source.page(before: nil, limit: 60)
    #expect(page.items.map(\.messageID) == ["9", "3"])
    #expect(page.items.first?.picture == picture)
    #expect(page.total == nil)
    #expect(page.nextCursor == nil)
    #expect(await asked.cursors == [nil, "8"])
}

private actor Asked {
    var cursors: [String?] = []
    func add(_ cursor: String?) { cursors.append(cursor) }
}

// MARK: - Send progress: what a stop before anything new leaves the phone reports

@Test func textOnlySendThatStopsBeforeAnythingLeftIsFailed() {
    // Event / club go as text only: no card, so nothing has left the phone yet.
    let state = U3SendToChatProgress(hasCard: false, text: "外滩夜行\nhttps://share.example/e/1")
    #expect(state.cardDone)
    #expect(!state.somethingWentOut)
    #expect(state.stopOutcome == .failed)
}

@Test func cardThatWentOutWithoutAnAnswerIsNotConfirmed() {
    var state = U3SendToChatProgress(hasCard: true, text: "周六走这条？")
    #expect(state.stopOutcome == .failed)
    state.cardStarted = true
    #expect(!state.cardDone)
    #expect(state.somethingWentOut)
    #expect(state.stopOutcome == .timedOut)
}

@Test func sentCardOrStartedTextIsNotConfirmed() {
    var card = U3SendToChatProgress(hasCard: true, text: "")
    card.cardDone = true
    #expect(card.finished)
    #expect(card.stopOutcome == .timedOut)
    var text = U3SendToChatProgress(hasCard: false, text: "hi")
    text.textWireID = "0123456789abcdef0123456789abcdef"
    #expect(!text.finished)
    #expect(text.stopOutcome == .timedOut)
}

// MARK: - 移除 only where Core's menu offers hide

@MainActor @Test func removeIsOfferedOnlyWhereTheServerCanHide() {
    let group = L06LiveConversation(id: 5, kind: .group, title: "三队", peerID: nil, lastAt: nil, unread: 0, muted: false, canRemove: false)
    #expect(U3ImListView.liveConv(group).canRemove == false)
    let direct = L06LiveConversation(id: 6, kind: .direct, title: "阿柚", peerID: 9, lastAt: nil, unread: 0, muted: false)
    #expect(U3ImListView.liveConv(direct).canRemove)
}

// MARK: - Chat picture cache: drawn size, account, size limit

private func pixel() -> CGImage {
    let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    return context.makeImage()!
}

@Test func pictureSizeFollowsTheDrawnBox() {
    #expect(U3ChatPhotosPictureCache.maxPixel(CGSize(width: 120, height: 120), scale: 3) == 384)
    #expect(U3ChatPhotosPictureCache.maxPixel(CGSize(width: 121, height: 80), scale: 3) == 384)
    #expect(U3ChatPhotosPictureCache.maxPixel(CGSize(width: 130, height: 80), scale: 3) == 448)
    #expect(U3ChatPhotosPictureCache.maxPixel(.zero, scale: 3) == U3ChatPhotosPictureCache.unknownBoxPixels)
}

@Test func pictureCacheIsEmptiedForAnotherAccount() {
    let cache = U3ChatPhotosPictureCache()
    let key = U3ChatPhotosPictureCache.key(conversationID: "41", messageID: "9", maxPixel: 384)
    cache.store(pixel(), key: key, scope: "7")
    #expect(cache.image(key, scope: "7") != nil)
    #expect(cache.image(key, scope: "8") == nil)
    #expect(cache.count == 0)
    #expect(cache.image(key, scope: "7") == nil)
}

@Test func pictureCacheKeepsOnlyTheLastPictures() {
    let cache = U3ChatPhotosPictureCache()
    let image = pixel()
    for index in 0..<(U3ChatPhotosPictureCache.limit + 5) {
        cache.store(image, key: "k\(index)", scope: "7")
    }
    #expect(cache.count == U3ChatPhotosPictureCache.limit)
    #expect(cache.image("k0", scope: "7") == nil)
    #expect(cache.image("k\(U3ChatPhotosPictureCache.limit + 4)", scope: "7") != nil)
}
