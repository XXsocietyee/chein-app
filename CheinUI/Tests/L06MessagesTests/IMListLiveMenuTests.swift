import Testing
import CheinRoute
import CheinDesign
import SwiftUI
@testable import L06Messages

/// The live 消息 list offers only what the server does: no local-only edits, no way into a page without live data.
@MainActor
struct IMListLiveMenuTests {
    @Test func liveMoreMenuLeavesOutPagesWithoutLiveData() {
        #expect(IMListView.morePages(live: true) == ["notify-settings", "blocked-users", "report-list"])
        #expect(!IMListView.morePages(live: true).contains("social-privacy"))
    }

    @Test func sampleMoreMenuKeepsThePrototypeEntries() {
        #expect(IMListView.morePages(live: false) == ["read-all", "notify-settings", "social-privacy", "blocked-users", "report-list"])
    }

    @Test func liveRowsOfferNoLocalOnlyDelete() {
        #expect(IMListView.offersLocalEdits(live: true) == false)
        #expect(IMListView.offersLocalEdits(live: false) == true)
    }

    @Test func liveMoreMenuShowsReadAllOnlyWhenTheServerCanMarkRead() {
        #expect(IMListView.morePages(live: true, readAll: true) == ["read-all", "notify-settings", "blocked-users", "report-list"])
        #expect(IMListView.morePages(live: true, readAll: false) == IMListView.morePages(live: true))
        // The sample list keeps its own entries either way.
        #expect(IMListView.morePages(live: false, readAll: true) == IMListView.morePages(live: false))
    }
}

/// all-in 11 imlist: the live rows offer the server's writes in the approved order, and only what is open.
@MainActor
struct IMListLiveRowWriteTests {
    private func swipe(_ id: String) -> L06IMListSwipe {
        L06IMListSwipe(id: id, title: CheinCopy(zh: id, en: id), symbol: "circle", tint: CheinColor.secondaryFill) {}
    }

    @Test func swipesFollowTheApprovedOrderAndDropClosedRoutes() {
        let read = swipe("read"), mute = swipe("mute"), delete = swipe("delete")
        let all = IMListView.liveSwipes(L06IMListOffers(read: true, mute: true, delete: true), read: read, mute: mute, delete: delete)
        #expect(all.map(\.id) == ["read", "mute", "delete"])
        let noRead = IMListView.liveSwipes(L06IMListOffers(read: false, mute: true, delete: true), read: read, mute: mute, delete: delete)
        #expect(noRead.map(\.id) == ["mute", "delete"])
        let onlyDelete = IMListView.liveSwipes(L06IMListOffers(read: false, mute: false, delete: true), read: read, mute: mute, delete: delete)
        #expect(onlyDelete.map(\.id) == ["delete"])
        #expect(IMListView.liveSwipes(.none, read: read, mute: mute, delete: delete).isEmpty)
    }

    @Test func readAllSaysDoneOnlyForWhatTheServerConfirmed() {
        let done = L06IMListReadAllResult(readIDs: [1, 2], refused: 0, unconfirmed: 0, notSent: 0)
        #expect(done.isComplete)
        #expect(IMListView.readAllLine(done).zh == "已全部标为已读")
        // One row got no answer: not confirmed, never done and never failed.
        let lost = L06IMListReadAllResult(readIDs: [1], refused: 0, unconfirmed: 1, notSent: 0)
        #expect(!lost.isComplete)
        #expect(IMListView.readAllLine(lost).zh == "暂时无法确认结果")
        let partly = L06IMListReadAllResult(readIDs: [1], refused: 1, unconfirmed: 0, notSent: 0)
        #expect(IMListView.readAllLine(partly).zh == "部分会话没有标为已读")
        let nothing = L06IMListReadAllResult(readIDs: [], refused: 0, unconfirmed: 0, notSent: 2)
        #expect(!nothing.isComplete)
        #expect(IMListView.readAllLine(nothing).zh == "没有提交成功，请稍后再试")
        #expect(IMListView.readAllLine(.signedOutResult).zh == "请先登录")
    }

    @Test func aRefusedListReadIsNotCalledANetworkFailure() {
        // No answer: the network line.
        #expect(L06IMListLoadFailure.refusal(in: "") == nil)
        #expect(IMListView.errorLine(nil).zh == L06StateCopy.network.zh)
        // A refusal with a sentence a player may read: the Chinese page shows it, English keeps our line.
        let refused = L06IMListLoadFailure.refusal(in: L06IMListLoadFailure.message(refusal: "账号已被限制使用私信"))
        #expect(refused?.message == "账号已被限制使用私信")
        let line = IMListView.errorLine(refused)
        #expect(line.zh == "账号已被限制使用私信")
        #expect(line.en == "Messages can't be shown right now.")
        // A refusal without words, or with an English or technical one: our own line, never the network one.
        let bare = L06IMListLoadFailure.refusal(in: L06IMListLoadFailure.message(refusal: nil))
        #expect(bare != nil && bare?.message == nil)
        #expect(IMListView.errorLine(bare).zh == "暂时无法查看消息")
        let technical = L06IMListLoadFailure.refusal(in: L06IMListLoadFailure.message(refusal: "NullPointerException 错误"))
        #expect(IMListView.errorLine(technical).zh == "暂时无法查看消息")
        #expect(IMListView.errorLine(technical).zh != L06StateCopy.network.zh)
    }
}

/// Batch-27 pictures: the `@live` host states draw the live view from scripted answers; other states never do.
@MainActor
struct L06LiveSampleStateTests {
    @Test func onlyTheLivePictureStatesGetTheScriptedSource() {
        #expect(L06LiveSample.make(pageID: "im-list", state: "live") != nil)
        #expect(L06LiveSample.make(pageID: "im-new", state: "live-empty") != nil)
        #expect(L06LiveSample.make(pageID: "post-detail", state: "live-error") != nil)
        #expect(L06LiveSample.make(pageID: "post-compose", state: "live") != nil)
        #expect(L06LiveSample.make(pageID: "post-compose", state: "live-error") == nil)
        #expect(L06LiveSample.make(pageID: "im-list", state: "normal") == nil)
        // The chats have their own scripted source (U3ChatLiveSample).
        #expect(L06LiveSample.make(pageID: "im-chat", state: "live") == nil)
        #expect(L06LiveSample.make(pageID: "channel-chat", state: "live") == nil)
    }

    @Test func thePostPageOpensARealLookingPost() async {
        #expect(L06LiveSample.params(pageID: "post-detail") == ["post": String(L06LiveSample.postID)])
        guard let data = L06LiveSample.make(pageID: "post-detail", state: "live"),
              case .loaded(let detail) = await data.postDetail(id: L06LiveSample.postID, community: true) else {
            Issue.record("no post")
            return
        }
        #expect(detail.comments.count == 3)
        #expect(Set(detail.comments.map(\.authorName)).count == 3)
    }

    @Test func theInboxHasNoRepeatedRows() async {
        guard let data = L06LiveSample.make(pageID: "im-list", state: "live"),
              case .loaded(let list) = await data.conversations() else {
            Issue.record("no list")
            return
        }
        #expect(Set(list.map(\.title)).count == list.count)
        #expect(!list.contains { $0.title.lowercased().contains("test") })
    }
}

/// One person, one colour: the member id picks the letter colour.
struct L06PersonColourTests {
    @Test func theMemberIDPicksTheColour() {
        #expect(L06Lists.personColorIndex(memberID: 13) == 13 % L06Lists.groupColors.count)
        #expect(L06Lists.personColorIndex(memberID: 13 + L06Lists.groupColors.count) == L06Lists.personColorIndex(memberID: 13))
    }
}
