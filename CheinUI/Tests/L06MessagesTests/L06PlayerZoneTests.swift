import Foundation
import Testing
import CheinDesign
@testable import L06Messages

// The message list shows a message in the phone's zone (CheinZone rule 1). Every case names its zone, so the
// machine's own zone never matters.

private let newYork = TimeZone(identifier: "America/New_York")!
private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
/// 2026-12-11 19:40 in New York = 2026-12-12 08:40 in Shanghai.
private let sentInTheEvening = Date(timeIntervalSince1970: 1_797_036_000)
/// 2026-12-12 09:00 in New York = 2026-12-12 22:00 in Shanghai.
private let nextMorning = Date(timeIntervalSince1970: 1_797_084_000)

@Test func messageListLabelInNewYorkIsYesterdayEvening() {
    let label = L06IMListClock.label(sentInTheEvening, now: nextMorning, zone: newYork)
    #expect(label.zh == "昨天")
    #expect(label.en == "Yesterday")
    let sameEvening = L06IMListClock.label(sentInTheEvening, now: sentInTheEvening.addingTimeInterval(2 * 3600), zone: newYork)
    #expect(sameEvening.zh == "19:40")
}

@Test func messageListLabelInShanghaiIsUnchanged() {
    let label = L06IMListClock.label(sentInTheEvening, now: nextMorning, zone: shanghai)
    #expect(label.zh == "08:40")
    #expect(label.en == "08:40")
}

@MainActor @Test func pinnedSampleClockStaysInShanghai() {
    let wasLive = L06IMListClock.live
    defer { L06IMListClock.live = wasLive }
    L06IMListClock.live = false
    #expect(L06IMListClock.displayZone.identifier == "Asia/Shanghai")
    // The sample day of the pictures: Fri 2026-12-11 21:30 in Shanghai, whatever the machine's zone.
    let parts = L06IMListClock.calendar.dateComponents([.day, .hour, .minute], from: L06IMListClock.pinned)
    #expect(parts.day == 11 && parts.hour == 21 && parts.minute == 30)
}

// 12-26 inbox: the live second line as the mini-program's list reads it, and English titles of server-named chats.

@Test func messageListPreviewDecodesTheServerFilterOnce() {
    let shown = L06IMListPreviewText.shown(CheinCopy(zh: "a&lt;b 且 c>d", en: "x&lt;y &amp;lt; &#039;ok&#x27;"))
    #expect(shown.zh == "a<b 且 c>d")
    #expect(shown.en == "x<y &lt; 'ok'")
    for kept in ["&nbsp;", "&lt", "AT&T", "&LT;", "&#;", "&#x;", "&#65;"] {
        #expect(L06IMListPreviewText.decoded(kept) == kept)
    }
}

@Test func messageListPreviewNamesAGoneRouteInEnglish() {
    let alone = L06IMListPreviewText.shown(CheinCopy(zh: "路线已不可用", en: "路线已不可用"))
    #expect(alone.zh == "路线已不可用")
    #expect(alone.en == "Route no longer available")
    let mine = L06IMListPreviewText.shown(CheinCopy(zh: "你：路线已不可用", en: "You: 路线已不可用"))
    #expect(mine.en == "You: Route no longer available")
    #expect(L06IMListPreviewText.shown(CheinCopy(zh: "[路线] 外滩", en: "[Route] 外滩")).en == "[Route] 外滩")
}

@Test func messageListTitlesOfServerNamedChatsAreEnglish() {
    #expect(IMListView.serverTitleEnglish("系统通知", kind: .system) == "Chein Assistant")
    #expect(IMListView.serverTitleEnglish("官方客服", kind: .merchant) == "Customer service")
    #expect(IMListView.serverTitleEnglish("玩家队伍", kind: .group) == "Team chat")
    #expect(IMListView.serverTitleEnglish("附近的局", kind: .group) == "Nearby session")
    #expect(IMListView.serverTitleEnglish("群聊", kind: .group) == "Group chat")
    // A player who calls themselves 群聊 keeps the name; a club keeps its own name.
    #expect(IMListView.serverTitleEnglish("群聊", kind: .direct) == "群聊")
    #expect(IMListView.serverTitleEnglish("外滩夜行俱乐部", kind: .group) == "外滩夜行俱乐部")
}
