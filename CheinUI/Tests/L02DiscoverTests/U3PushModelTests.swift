import Foundation
import Testing
@testable import L02Discover

// u3b · push: the Core-free model (U3PushModel.swift).

// MARK: when to ask

@Test func u3PushAsksOnceAfterASuccessOnly() {
    let store = U3PushAskMemoryStore()
    #expect(U3PushAskPolicy.shouldAsk(account: 7, moment: .signedUp, system: .notDetermined, inGame: false, store: store))
    #expect(U3PushAskPolicy.shouldAsk(account: 7, moment: .bought, system: .notDetermined, inGame: false, store: store))
    // No success, no account, or in the middle of a game: never.
    #expect(!U3PushAskPolicy.shouldAsk(account: 7, moment: nil, system: .notDetermined, inGame: false, store: store))
    #expect(!U3PushAskPolicy.shouldAsk(account: nil, moment: .signedUp, system: .notDetermined, inGame: false, store: store))
    #expect(!U3PushAskPolicy.shouldAsk(account: 7, moment: .signedUp, system: .notDetermined, inGame: true, store: store))
    // Shown once → never again for that account, whatever the answer was.
    U3PushAskPolicy.recordShown(account: 7, store: store)
    #expect(!U3PushAskPolicy.shouldAsk(account: 7, moment: .signedUp, system: .notDetermined, inGame: false, store: store))
    // Another account on the same device is asked on its own.
    #expect(U3PushAskPolicy.shouldAsk(account: 8, moment: .bought, system: .notDetermined, inGame: false, store: store))
}

@Test func u3PushNeverAsksWhenTheSystemAlreadyAnswered() {
    let store = U3PushAskMemoryStore()
    for status in [U3PushSystemStatus.denied, .authorized, .provisional, .ephemeral] {
        #expect(!U3PushAskPolicy.shouldAsk(account: 1, moment: .signedUp, system: status, inGame: false, store: store))
    }
}

@Test func u3PushNeverAsksAfterARefusal() {
    // 以后再说 (or swipe down) marks asked; a later system refusal leaves the status `.denied`. Either is enough.
    let later = U3PushAskMemoryStore(asked: [3])
    #expect(!U3PushAskPolicy.shouldAsk(account: 3, moment: .bought, system: .notDetermined, inGame: false, store: later))
    let refused = U3PushAskMemoryStore()
    #expect(!U3PushAskPolicy.shouldAsk(account: 3, moment: .bought, system: .denied, inGame: false, store: refused))
}

@Test func u3PushAskStoreIsPerAccountOnTheDevice() throws {
    let suite = "u3.push.tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = U3PushAskDefaultsStore(defaults: defaults)
    #expect(!store.hasAsked(account: 42))
    store.markAsked(account: 42)
    #expect(store.hasAsked(account: 42))
    #expect(!store.hasAsked(account: 43))
    #expect(U3PushAskDefaultsStore(defaults: defaults).hasAsked(account: 42))
    #expect(U3PushAskPolicy.delay == 0.8)
    // The success page posts this literal name (shared entry); keep them equal.
    #expect(U3PushAskPolicy.successNotification == "u3.push.ask.success")
}

// MARK: decoding

@Test func u3PushDecodesAPayloadWithUnknownFields() throws {
    let json = """
    {"aps":{"alert":{"title":"阿柚","body":"今晚几点集合？","subtitle":"x"},"category":"im.message.reply",
            "thread-id":"im-901","sound":"default","mutable-content":1,"interruption-level":"active"},
     "page":"subpackageB/pages/im/chat/index?id=901","conversationId":901,
     "kind":"IM_MESSAGE","futureField":{"nested":[1,2,3]},"traceId":"abc"}
    """
    let payload = try #require(U3PushPayload.decode(Data(json.utf8)))
    #expect(payload.aps?.alert?.title == "阿柚")
    #expect(payload.aps?.category == U3PushContract.messageCategory)
    #expect(payload.aps?.threadID == "im-901")
    #expect(payload.conversationID == "901")
    #expect(payload.page == "subpackageB/pages/im/chat/index?id=901")
    #expect(payload.isMessage)
}

@Test func u3PushDecodesLoosePayloads() throws {
    // alert as a plain string, conversationId as a string, wrong types ignored instead of failing.
    let a = try #require(U3PushPayload.decode(Data(#"{"aps":{"alert":"退款已到账","badge":"x"},"page":"/subpackageMember/orderinfo/orderinfo?id=5"}"#.utf8)))
    #expect(a.aps?.alert?.body == "退款已到账")
    #expect(a.aps?.badge == nil)
    let b = try #require(U3PushPayload.decode(Data(#"{"conversationId":"77","page":123}"#.utf8)))
    #expect(b.conversationID == "77")
    #expect(b.page == nil)
    let empty = try #require(U3PushPayload.decode(Data("{}".utf8)))
    #expect(U3PushTap.destination(for: empty) == .none)
    // userInfo as the system hands it over.
    let alert: [String: Any] = ["title": "外滩夜行快开始了", "body": "19:30 · 老码头"]
    let aps: [String: Any] = ["category": "event.start", "alert": alert]
    let info: [AnyHashable: Any] = ["aps": aps, "page": "pages/activity/detail?id=12", "unknown": true]
    let c = try #require(U3PushPayload.decode(userInfo: info))
    #expect(c.isStartReminder)
}

// MARK: where a tap goes

@Test func u3PushTapDestinations() {
    let chat = U3PushPayload(aps: .init(category: U3PushContract.messageCategory), page: "subpackageB/pages/im/chat/index?id=9", conversationID: "9")
    #expect(U3PushTap.destination(for: chat) == .chat(conversationID: "9"))
    let start = U3PushPayload(aps: .init(category: U3PushContract.startCategory), page: "pages/activity/detail?id=12")
    #expect(U3PushTap.destination(for: start) == .page("pages/activity/detail?id=12"))
    // With the id the reminder opens its own event.
    let known = U3PushPayload(aps: .init(category: U3PushContract.startCategory), page: "subpackageMember/order/order", activityID: "12")
    #expect(U3PushTap.destination(for: known) == .event(activityID: "12"))
    let refund = U3PushPayload(page: "/subpackageMember/orderinfo/orderinfo?id=5")
    #expect(U3PushTap.destination(for: refund) == .page("/subpackageMember/orderinfo/orderinfo?id=5"))
    let roster = U3PushPayload(page: "pages/club/enroll/index?topicId=3")
    #expect(U3PushTap.destination(for: roster) == .page("pages/club/enroll/index?topicId=3"))
    // Never a web address, never an empty page.
    #expect(U3PushTap.destination(for: U3PushPayload(page: "https://example.com/x")) == .none)
    #expect(U3PushTap.destination(for: U3PushPayload(page: "//example.com/x")) == .none)
    #expect(U3PushTap.destination(for: U3PushPayload(page: "  ")) == .none)
}

@Test func u3PushNoBannerOnTheOpenChatAndGroupsByThread() {
    let chat = U3PushPayload(aps: .init(category: U3PushContract.messageCategory), conversationID: "9")
    #expect(!U3PushTap.showsBannerInForeground(chat, openConversationID: "9"))
    #expect(U3PushTap.showsBannerInForeground(chat, openConversationID: "10"))
    #expect(U3PushTap.showsBannerInForeground(chat, openConversationID: nil))
    let refund = U3PushPayload(page: "pages/order/detail")
    #expect(U3PushTap.showsBannerInForeground(refund, openConversationID: "9"))
    #expect(U3PushTap.threadIdentifier(for: chat) == "im-9")
    let start = U3PushPayload(aps: .init(category: U3PushContract.startCategory, threadID: "event-12"))
    #expect(U3PushTap.threadIdentifier(for: start) == "event-12")
}

@Test func u3PushStartReminderButtons() throws {
    // The server's own sample (docs/api/push-notifications.md): both ids are strings.
    let json = """
    {"aps":{"alert":{"title":"外滩夜行","body":"今天 19:30 开始 · 外滩观景台"},"sound":"default","category":"event.start"},
     "page":"subpackageMember/order/order","activityId":"21","ticketId":"31"}
    """
    let event = try #require(U3PushPayload.decode(Data(json.utf8)))
    #expect(U3PushTap.destination(for: event) == .event(activityID: "21"))
    #expect(U3PushTap.destination(for: event, action: U3PushContract.startNavigateAction) == .directions(activityID: "21"))
    #expect(U3PushTap.destination(for: event, action: U3PushContract.startTicketAction) == .ticket(ticketID: "31"))
    // A theme ticket has no event: every way in opens the ticket, whichever category it came with.
    for category in [U3PushContract.startCategory, U3PushContract.ticketStartCategory] {
        let theme = U3PushPayload(aps: .init(category: category), page: "subpackageMember/order/order", ticketID: "31")
        #expect(theme.isStartReminder)
        #expect(U3PushTap.destination(for: theme) == .ticket(ticketID: "31"))
        #expect(U3PushTap.destination(for: theme, action: U3PushContract.startNavigateAction) == .ticket(ticketID: "31"))
        #expect(U3PushTap.destination(for: theme, action: U3PushContract.startTicketAction) == .ticket(ticketID: "31"))
    }
    // 打开票 without a ticket id falls back to the page the server named.
    let bare = U3PushPayload(aps: .init(category: U3PushContract.startCategory), page: "subpackageMember/order/order", activityID: "21")
    #expect(U3PushTap.destination(for: bare, action: U3PushContract.startTicketAction) == .page("subpackageMember/order/order"))
}

@Test func u3PushStartSampleUsesTheEventsOwnTime() {
    #expect(U3PushDisplay.startBody(when: "12月12日 19:30", place: "外滩观景台")?.zh == "今天 19:30 开始 · 外滩观景台")
    #expect(U3PushDisplay.startBody(when: "Dec 12 9:05", place: " ")?.en == "Starts today at 9:05")
    #expect(U3PushDisplay.startBody(when: "时间待定", place: "外滩观景台") == nil)
}

// MARK: a message notification never carries the text

@Test func u3PushMessageNeverShowsTheText() throws {
    let secret = "今晚 7 点老码头见，别迟到"
    let json = #"{"aps":{"alert":{"title":"阿柚","body":"\#(secret)"},"category":"im.message.reply"},"conversationId":"9"}"#
    let payload = try #require(U3PushPayload.decode(Data(json.utf8)))
    for english in [false, true] {
        let shown = U3PushDisplay.text(for: payload, english: english)
        #expect(shown.title == "阿柚")
        #expect(!shown.body.contains(secret))
        #expect(!shown.title.contains(secret))
        #expect(shown.body == (english ? U3PushDisplay.messageBodyEn : U3PushDisplay.messageBodyZh))
    }
    // As the server really sends it: no title, the name inside the fixed sentence.
    let real = U3PushPayload(aps: .init(alert: .init(title: nil, body: "小王发来一条消息"), category: U3PushContract.messageCategory), conversationID: "55")
    let realShown = U3PushDisplay.text(for: real, english: false)
    #expect(realShown.title == "小王")
    #expect(realShown.body == U3PushDisplay.messageBodyZh)
    // Any other body without a title is dropped.
    let odd = U3PushPayload(aps: .init(alert: .init(title: nil, body: secret), category: U3PushContract.messageCategory), conversationID: "55")
    let oddShown = U3PushDisplay.text(for: odd, english: false)
    #expect(oddShown.title.isEmpty)
    #expect(oddShown.body == U3PushDisplay.messageBodyZh)
    // Other kinds keep their body.
    let refund = U3PushPayload(aps: .init(alert: .init(title: "退款已到账", body: "¥48 · 苏州河胶片计划")))
    #expect(U3PushDisplay.text(for: refund, english: false).body == "¥48 · 苏州河胶片计划")
}

// MARK: sign-out

@Test func u3PushSignOutRevokesFirstWithOnlyThreeKeys() {
    let steps = U3PushSignOut.steps
    #expect(steps.first == .revokeToken)
    #expect(steps.last == .dropSession)
    #expect(Set(steps) == [.revokeToken, .clearDelivered, .clearBadge, .forgetToken, .dropSession])
    let body = U3PushSignOut.revokeBody(token: "t", environment: "SANDBOX", bundleID: "b")
    #expect(Set(body.keys) == U3PushContract.revokeKeys)
    #expect(U3PushContract.preferenceKeys == ["eventReminders", "orders", "chat"])
    #expect(U3PushContract.serverKinds.count == 5)
}
