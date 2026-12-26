import CheinDesign
import CheinRoute
import Foundation
import SwiftUI
import Testing
@testable import L01Frame

// The live channel page: what goes on the rail, into a club's panel and into 消息, and what the store shows while the
// server answers late, refuses or belongs to another person by then.

private func chat(_ id: Int, _ kind: U3ChannelLiveChat.Kind = .direct, _ title: String = "", club: String? = nil, main: Bool = false,
                  at: TimeInterval? = 0, unread: Int = 0, muted: Bool = false) -> U3ChannelLiveChat {
    U3ChannelLiveChat(id: id, kind: kind, title: title, clubID: club, isClubMain: main, at: at.map { Date(timeIntervalSince1970: $0) },
                      unread: unread, muted: muted, canRemove: kind == .direct)
}

private func club(_ id: String) -> U3ChannelLiveClub { U3ChannelLiveClub(id: id, name: "C\(id)", members: 3, logo: nil, cover: nil) }

@Suite struct U3ChannelLiveRulesTests {
    typealias Rules = U3ChannelLiveRules

    @Test func aPlaceThatIsGoneShowsMessages() {
        #expect(Rules.selection("7", clubs: ["7"], guests: []) == "7")
        #expect(Rules.selection("city-game", clubs: [], guests: ["city-game"]) == "city-game")
        #expect(Rules.selection("7", clubs: [], guests: []) == Rules.messages)
    }

    @Test func aClubsChatsAreItsChannelsAndTheRestIsMessages() {
        let all = [chat(1, at: 10), chat(2, .group, "B", club: "7", at: 90), chat(3, .group, club: "7", main: true), chat(4, .group, "A", club: "7"),
                   chat(5, .group, "X", club: "8", at: 50), chat(6, .team, at: nil)]
        #expect(Rules.rooms(all, clubID: "7").map(\.id) == [3, 4, 2])
        // Club 8 is not on the rail: its chat stays in 消息. No date comes last.
        #expect(Rules.messages(all, clubs: ["7"]).map(\.id) == [5, 1, 6])
        #expect(Set(Rules.messages(all, clubs: ["7", "8"]).map(\.id)) == [1, 6])
    }

    @Test func aMutedChatDoesNotCount() {
        #expect(Rules.unread([chat(1, unread: 2), chat(2, unread: 5, muted: true), chat(3, unread: 1)]) == 3)
    }

    @Test func searchReadsNamesInBothLanguages() {
        #expect(Rules.matches(chat(1, .direct, "阿柚"), " 柚 "))
        #expect(Rules.matches(chat(2, .system), "assistant"))
        #expect(!Rules.matches(chat(1, .direct, "阿柚"), "夜行"))
        #expect(Rules.matches(chat(1), "  "))
    }

    @Test func theTimeIsTheApprovedPages() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Asia/Shanghai"))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 0, minute: 30)))
        func zh(_ seconds: TimeInterval) -> String { Rules.time(now.addingTimeInterval(-seconds), now: now, calendar: calendar).zh }
        #expect(zh(-20) == "刚刚")
        #expect(zh(59) == "刚刚")
        #expect(zh(5 * 60) == "5 分钟前")
        // An hour ago is the day before.
        #expect(zh(3600) == "昨天")
        #expect(zh(3 * 86400) == "周日")
        #expect(zh(20 * 86400) == "12月3日")
        #expect(zh(400 * 86400) == "2025年11月18日")
        let noon = now.addingTimeInterval(12 * 3600)
        #expect(Rules.time(now, now: noon, calendar: calendar) == CheinCopy(zh: "00:30", en: "00:30"))
        #expect(Rules.time(nil).zh.isEmpty)
    }

    @Test func aClubWithoutAServerIDHasNoLink() {
        #expect(Rules.link(clubID: "night") == nil)
        #expect(Rules.link(clubID: "0") == nil)
    }

    @Test func theSamePlaceKeepsItsTint() {
        #expect(Rules.tintIndex("731") == Rules.tintIndex("731"))
        #expect((0..<200).allSatisfy { (0..<Rules.tintCount).contains(Rules.tintIndex(String($0))) })
    }

    @Test func onlyAServerClubOpensItsChatByClub() {
        #expect(L01HostedPage.sessionPath(for: "club-chat", params: ["id": "7"]) == CheinSessionPage.clubChat(id: "7"))
        #expect(L01HostedPage.sessionPath(for: "club-chat", params: ["id": "night"]) == nil)
        #expect(L01HostedPage.sessionPath(for: "club-chat", params: [:]) == nil)
    }
}

/// Answers are scripted; `during` runs while the list read is on its way.
@MainActor
private final class Script: U3ChannelLiveData {
    var isSignedIn = true
    var accountKey = "1"
    var clubList: U3ChannelLiveRead<[U3ChannelLiveClub]> = .loaded([club("7")])
    var chatList: U3ChannelLiveRead<[U3ChannelLiveChat]> = .loaded([chat(1, unread: 2), chat(2, muted: true)])
    var answer = true
    var reads = 0
    var writes: [String] = []
    var during: (() async -> Void)?
    var beforeAnswer: (() -> Void)?

    func clubs() async -> U3ChannelLiveRead<[U3ChannelLiveClub]> { clubList }
    func chats() async -> U3ChannelLiveRead<[U3ChannelLiveChat]> {
        reads += 1
        let list = chatList
        if let during {
            self.during = nil
            await during()
        }
        return list
    }
    private func write(_ what: String) async -> Bool {
        writes.append(what)
        await Task.yield()
        beforeAnswer?()
        return answer
    }
    func markRead(chatID: Int) async -> Bool { await write("read \(chatID)") }
    func setMuted(_ muted: Bool, chatID: Int) async -> Bool { await write("mute \(chatID) \(muted)") }
    func remove(chatID: Int) async -> Bool { await write("remove \(chatID)") }
    var clubChatAnswer: Int?
    var asked: [String] = []
    func clubChat(clubID: String) async -> Int? {
        asked.append(clubID)
        await Task.yield()
        beforeAnswer?()
        return clubChatAnswer
    }
}

/// A source that only lists: it has no club chat to name.
@MainActor
private final class ListOnly: U3ChannelLiveData {
    let isSignedIn = true
    let accountKey = "1"
    func clubs() async -> U3ChannelLiveRead<[U3ChannelLiveClub]> { .loaded([]) }
    func chats() async -> U3ChannelLiveRead<[U3ChannelLiveChat]> { .loaded([]) }
    func markRead(chatID: Int) async -> Bool { false }
    func setMuted(_ muted: Bool, chatID: Int) async -> Bool { false }
    func remove(chatID: Int) async -> Bool { false }
}

/// 进入频道 of a club whose chat is not listed yet: the approved channel page with the conversation the server names.
@MainActor @Suite struct U3ChannelLiveClubChatTests {
    @Test func theServersConversationOpensTheChannelPage() async {
        let script = Script()
        script.clubChatAnswer = 42
        let store = U3ChannelLiveStore()
        store.source = { script }
        #expect(await store.clubChat("7") == 42)
        #expect(script.asked == ["7"])
        #expect(U3ChannelLiveRules.clubChatRoute(42) == ["conversation": "42", "kind": "group"])
    }

    @Test func noAnswerOpensNothing() async {
        let script = Script()
        let store = U3ChannelLiveStore()
        store.source = { script }
        #expect(await store.clubChat("7") == nil)
        script.clubChatAnswer = 0
        #expect(await store.clubChat("7") == nil)
    }

    @Test func aGuestAsksNothing() async {
        let script = Script()
        script.isSignedIn = false
        script.clubChatAnswer = 42
        let store = U3ChannelLiveStore()
        store.source = { script }
        #expect(await store.clubChat("7") == nil)
        #expect(script.asked.isEmpty)
    }

    @Test func anotherPersonGetsNoOldAnswer() async {
        let script = Script()
        script.clubChatAnswer = 42
        script.beforeAnswer = { script.accountKey = "2" }
        let store = U3ChannelLiveStore()
        store.source = { script }
        #expect(await store.clubChat("7") == nil)
    }

    @Test func aSourceWithoutClubChatsNamesNone() async {
        let store = U3ChannelLiveStore()
        let source = ListOnly()
        store.source = { source }
        #expect(await store.clubChat("7") == nil)
    }
}

@MainActor @Suite struct U3ChannelLiveStoreTests {
    private func make(_ setup: (Script) -> Void = { _ in }) -> (U3ChannelLiveStore, Script) {
        let script = Script()
        setup(script)
        let store = U3ChannelLiveStore()
        store.source = { script }
        return (store, script)
    }

    private func unread(_ store: U3ChannelLiveStore, _ id: Int) -> Int? { store.chats?.first { $0.id == id }?.unread }

    @Test func aGuestReadsNothing() async {
        let (store, script) = make { $0.isSignedIn = false }
        #expect(await !store.load())
        #expect(!store.signedIn && !store.isFirstLoad && script.reads == 0)
    }

    @Test func comingBackAtOnceShowsWhatIsThere() async {
        let (store, script) = make()
        store.follow()
        #expect(store.isFirstLoad)
        #expect(await store.load(force: false))
        #expect(await store.load(force: false))
        #expect(script.reads == 1 && !store.isFirstLoad)
        #expect(await store.load(force: true))
        #expect(script.reads == 2)
    }

    @Test func aFailedReadKeepsWhatWasShown() async {
        let (store, script) = make()
        await store.load()
        script.chatList = .offline
        #expect(await !store.load())
        #expect(store.isOffline && store.chats?.count == 2)
        script.chatList = .failed
        #expect(await !store.load())
        #expect(!store.isOffline && store.chatsTrouble == .failed && store.chats?.count == 2)
        script.chatList = .loaded([])
        #expect(await store.load())
        #expect(store.chatsTrouble == nil && store.chats == [])
    }

    @Test func anotherPersonStartsEmpty() async {
        let (store, script) = make()
        await store.load()
        script.accountKey = "2"
        store.follow()
        #expect(store.chats == nil && store.clubs == nil && store.isFirstLoad)
        script.isSignedIn = false
        store.follow()
        #expect(!store.signedIn && !store.isFirstLoad)
    }

    @Test func aListOfThePersonBeforeIsDropped() async {
        let (store, script) = make()
        script.during = { script.accountKey = "2" }
        #expect(await !store.load())
        #expect(store.chats == nil && store.clubs == nil)
    }

    @Test func aRefusedChangeIsPutBack() async {
        let (store, script) = make { $0.answer = false }
        await store.load()
        #expect(await !store.markRead(1))
        #expect(unread(store, 1) == 2)
        #expect(await !store.setMuted(true, 1))
        #expect(store.chats?.first { $0.id == 1 }?.muted == false)
        #expect(await !store.remove(1))
        #expect(Set((store.chats ?? []).map(\.id)) == [1, 2])
        #expect(script.writes == ["read 1", "mute 1 true", "remove 1"])
    }

    @Test func aChangeIsShownBeforeTheAnswer() async {
        let (store, script) = make()
        await store.load()
        var seen: Int?
        script.beforeAnswer = { seen = store.chats?.first { $0.id == 1 }?.unread }
        #expect(await store.markRead(1))
        #expect(seen == 0 && unread(store, 1) == 0)
        // Nothing to say to the server twice.
        #expect(await store.markRead(1))
        #expect(await store.setMuted(true, 2))
        #expect(script.writes == ["read 1"])
    }

    @Test func aListReadDuringAChangeDoesNotBringTheOldStateBack() async {
        let (store, script) = make()
        await store.load()
        script.during = {
            _ = await store.markRead(1)
            script.chatList = .loaded([chat(1, unread: 0), chat(2, muted: true)])
        }
        let before = script.reads
        #expect(await store.load())
        #expect(unread(store, 1) == 0)
        // The first answer was from before the change, so the list was read once more.
        #expect(script.reads == before + 2)
    }

    @Test func noAnswerButTheListShowsTheChangeIsDone() async {
        let (store, script) = make()
        await store.load()
        script.answer = false
        // The server applied it but the answer was lost: the list read back says so.
        script.beforeAnswer = { script.chatList = .loaded([chat(1, unread: 0), chat(2, muted: true)]) }
        #expect(await store.markReadOutcome(1) == .done)
        #expect(unread(store, 1) == 0)
        #expect(script.writes == ["read 1"])
    }

    @Test func noAnswerAndNoListIsNotConfirmed() async {
        let (store, script) = make()
        await store.load()
        script.answer = false
        script.beforeAnswer = { script.chatList = .offline }
        #expect(await store.setMutedOutcome(true, 1) == .unconfirmed)
        // Neither put back nor called done; the next open reads again.
        #expect(store.chats?.first { $0.id == 1 }?.muted == true)
        #expect(await store.removeOutcome(2) == .unconfirmed)
        #expect(script.writes == ["mute 1 true", "remove 2"])
        let before = script.reads
        _ = await store.load(force: false)
        #expect(script.reads == before + 1)
    }

    @Test func aListThatStillHoldsTheRowSaysRefused() async {
        let (store, _) = make { $0.answer = false }
        await store.load()
        #expect(await store.removeOutcome(1) == .refused)
        #expect(Set((store.chats ?? []).map(\.id)) == [1, 2])
    }

    @Test func anotherPersonHearsNothingOfTheChange() async {
        let (store, script) = make()
        await store.load()
        script.answer = false
        script.beforeAnswer = { script.accountKey = "2" }
        #expect(await store.markReadOutcome(1) == .gone)
    }

    @Test func severalRowsSayTheLeastCertainResult() {
        #expect(U3ChannelLiveWrite.worst(.done, .refused) == .refused)
        #expect(U3ChannelLiveWrite.worst(.unconfirmed, .refused) == .unconfirmed)
        #expect(U3ChannelLiveWrite.worst(.done, .done) == .done)
    }

    @Test func openingAChatTakesItsNumberAway() async {
        let (store, script) = make()
        await store.load()
        store.opened(1)
        #expect(unread(store, 1) == 0 && script.writes.isEmpty)
    }
}

@Test func aChatOpensWithItsIDAndLook() {
    func route(_ kind: U3ChannelLiveChat.Kind) -> [String: String] {
        U3ChannelLiveChat(id: 7, kind: kind, title: "", at: nil, unread: 0, muted: false).route
    }
    #expect(route(.group) == ["conversation": "7", "kind": "group"])
    #expect(route(.team)["kind"] == "team")
    #expect(route(.system)["kind"] == "system")
    #expect(route(.direct)["kind"] == "direct")
    #expect(route(.merchant)["kind"] == "direct")
}

// MARK: - Collaboration invitations in 消息 (api/coop/list, zz-messages.js 'invite' / 'outvite')

private func invite(_ id: Int, _ box: U3ChannelLiveInvite.Box = .received, partner: String = "", topic: String = "",
                    status: Int? = 0, at: TimeInterval? = 0) -> U3ChannelLiveInvite {
    U3ChannelLiveInvite(inviteID: id, box: box, partner: partner, topic: topic, status: U3ChannelLiveInvite.Status(code: status),
                        at: at.map { Date(timeIntervalSince1970: $0) })
}

/// Lists, invitations and the app's invitation page are scripted.
@MainActor
private final class InviteSource: U3ChannelLiveData {
    var isSignedIn = true
    var accountKey = "1"
    var chatList: U3ChannelLiveRead<[U3ChannelLiveChat]> = .loaded([chat(1, at: 50)])
    var inviteList: U3ChannelLiveRead<[U3ChannelLiveInvite]> = .loaded([])
    var pages = true
    var opened: [String] = []
    var beforeAnswer: (() -> Void)?

    func clubs() async -> U3ChannelLiveRead<[U3ChannelLiveClub]> { .loaded([]) }
    func chats() async -> U3ChannelLiveRead<[U3ChannelLiveChat]> { chatList }
    func invites() async -> U3ChannelLiveRead<[U3ChannelLiveInvite]> {
        let list = inviteList
        await Task.yield()
        beforeAnswer?()
        return list
    }
    func invitePage(_ invite: U3ChannelLiveInvite) -> AnyView? {
        guard pages else { return nil }
        opened.append(invite.id)
        return AnyView(EmptyView())
    }
    func markRead(chatID: Int) async -> Bool { false }
    func setMuted(_ muted: Bool, chatID: Int) async -> Bool { false }
    func remove(chatID: Int) async -> Bool { false }
}

@Suite struct U3ChannelLiveInviteRulesTests {
    typealias Rules = U3ChannelLiveRules

    @Test func theServersStatusCodesAndNothingElse() {
        #expect(U3ChannelLiveInvite.Status(code: 0) == .pending)
        #expect(U3ChannelLiveInvite.Status(code: 1) == .accepted)
        #expect(U3ChannelLiveInvite.Status(code: 2) == .declined)
        #expect(U3ChannelLiveInvite.Status(code: 3) == .canceled)
        #expect(U3ChannelLiveInvite.Status(code: 4) == .replaced)
        #expect(U3ChannelLiveInvite.Status(code: 5) == .expired)
        #expect(U3ChannelLiveInvite.Status(code: 9) == nil)
        #expect(U3ChannelLiveInvite.Status(code: nil) == nil)
        #expect(U3ChannelLivePage.status(.pending) == .wait)
        #expect(U3ChannelLivePage.status(.expired) == .expired)
        #expect(U3ChannelLivePage.status(nil) == nil)
    }

    @Test func onlyRowsWithAnIDAndAPageNewestFirst() {
        let list = [invite(1, at: 10), invite(0, at: 90), invite(2, .sent, at: 30), invite(1, at: 10), invite(3, at: nil)]
        #expect(Rules.invites(list, canOpen: { _ in true }).map(\.id) == ["sent.2", "received.1", "received.3"])
        #expect(Rules.invites(list, canOpen: { $0.box == .sent }).map(\.id) == ["sent.2"])
        #expect(Rules.invites(list, canOpen: { _ in false }).isEmpty)
        // The same id in both boxes is two rows.
        #expect(Rules.invites([invite(5), invite(5, .sent)], canOpen: { _ in true }).count == 2)
    }

    @Test func theRowSaysWhoWhatAndWhichWay() {
        let received = invite(1, partner: " 外滩夜行俱乐部 ", topic: "外滩夜行")
        #expect(Rules.title(received) == CheinCopy(zh: "外滩夜行俱乐部", en: "外滩夜行俱乐部"))
        #expect(Rules.line(received) == CheinCopy(zh: "邀请你合作 · 外滩夜行", en: "Invited you to collaborate · 外滩夜行"))
        #expect(Rules.tag(received).zh == "邀请")
        let sent = invite(2, .sent, topic: "苏州河胶片计划")
        #expect(Rules.title(sent).zh == "苏州河胶片计划")
        #expect(Rules.line(sent) == CheinCopy(zh: "合作邀请 · 苏州河胶片计划", en: "Collaboration invite · 苏州河胶片计划"))
        #expect(Rules.tag(sent) == CheinCopy(zh: "已发送", en: "Sent"))
        // Nothing from the server: our own words, never an invented name.
        #expect(Rules.title(invite(3)) == CheinCopy(zh: "合作邀请", en: "Collaboration invite"))
        #expect(Rules.line(invite(3)).zh == "邀请你合作")
    }

    @Test func searchReadsTheInvitation() {
        let row = invite(1, partner: "外滩夜行俱乐部", topic: "胶片")
        #expect(Rules.matches(row, "夜行"))
        #expect(Rules.matches(row, "collaborate"))
        #expect(!Rules.matches(row, "寻味"))
        #expect(Rules.matches(row, " "))
    }

    @Test func chatsAndInvitationsShareOneTimeline() {
        let entries = Rules.entries([chat(1, at: 50), chat(2, at: 10)], [invite(7, at: 30), invite(8, .sent, at: nil)])
        #expect(entries.map(\.id) == ["c:1", "i:received.7", "c:2", "i:sent.8"])
    }
}

@MainActor @Suite struct U3ChannelLiveInviteStoreTests {
    private func make(_ setup: (InviteSource) -> Void = { _ in }) -> (U3ChannelLiveStore, InviteSource) {
        let source = InviteSource()
        setup(source)
        let store = U3ChannelLiveStore()
        store.source = { source }
        return (store, source)
    }

    @Test func theServersRowsAreShownAndOpen() async {
        let (store, source) = make { $0.inviteList = .loaded([invite(4, partner: "A", at: 9), invite(5, .sent, at: 20)]) }
        #expect(await store.load())
        #expect(store.invites.map(\.id) == ["sent.5", "received.4"])
        #expect(store.invitePage(invite(4, partner: "A", at: 9)) != nil)
        // A row that is not on the page opens nothing.
        #expect(store.invitePage(invite(99)) == nil)
        #expect(source.opened.contains("received.4"))
    }

    @Test func withoutTheAppsPageNoRow() async {
        let (store, _) = make {
            $0.inviteList = .loaded([invite(4)])
            $0.pages = false
        }
        #expect(await store.load())
        #expect(store.invites.isEmpty)
    }

    @Test func aFailedReadAddsNothingAndKeepsTheChats() async {
        let (store, source) = make { $0.inviteList = .loaded([invite(4)]) }
        #expect(await store.load())
        source.inviteList = .failed
        // The chats decide whether the page is current; the invitations say nothing.
        #expect(await store.load())
        #expect(store.chatsTrouble == nil)
        #expect(store.invites.map(\.id) == ["received.4"])
        source.inviteList = .loaded([])
        #expect(await store.load())
        #expect(store.invites.isEmpty)
    }

    @Test func anotherPersonGetsNoOldInvitations() async {
        let (store, source) = make { $0.inviteList = .loaded([invite(4)]) }
        #expect(await store.load())
        source.accountKey = "2"
        source.inviteList = .loaded([])
        store.follow()
        #expect(store.invites.isEmpty)
        #expect(store.invitePage(invite(4)) == nil)
        // An answer read for the first person and landing after the change is dropped.
        let (late, lateSource) = make { $0.inviteList = .loaded([invite(6)]) }
        lateSource.beforeAnswer = { lateSource.accountKey = "3" }
        #expect(await !late.load())
        #expect(late.invites.isEmpty)
    }

    @Test func aSourceWithoutInvitationsShowsNone() async {
        let store = U3ChannelLiveStore()
        let source = ListOnly()
        store.source = { source }
        #expect(await store.load())
        #expect(store.invites.isEmpty)
    }
}
