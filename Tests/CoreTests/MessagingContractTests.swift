import XCTest
@testable import QuestifyCore

final class MessagingContractTests: XCTestCase {
    private func decode<Value: Decodable>(_ type: Value.Type, _ json: String) throws -> Value {
        try JSONDecoder().decode(type, from: Data(json.utf8))
    }
    func testConversationKindsMatchSourceSystemTwoMerchantThree() throws {
        XCTAssertEqual(MessagingConversationKind(rawValue: 1), .direct)
        XCTAssertEqual(MessagingConversationKind(rawValue: 2), .system)
        XCTAssertEqual(MessagingConversationKind(rawValue: 3), .merchant)
        XCTAssertEqual(MessagingConversationKind(rawValue: 4), .group)
        XCTAssertEqual(MessagingConversationKind(rawValue: nil), .unknown)
        XCTAssertEqual(MessagingConversationKind(rawValue: 99), .unknown)
    }
    func testConversationWireNamesAndNullableFacts() throws {
        let row = try decode(MessagingConversation.self, #"{"conversationId":12,"type":4,"counterparty":{"id":8,"nickname":"Fixture group","avatar":"synthetic image","bizKey":"club_7"},"lastMsgType":2,"lastMsgText":"literal preview","lastMsgAt":"2026-10-01 10:00:00","unread":4,"muted":"1"}"#)
        XCTAssertEqual(row.id, 12)
        XCTAssertEqual(row.kind, .group)
        XCTAssertEqual(row.counterparty?.bizKey, "club_7")
        XCTAssertEqual(row.lastMessageType, 2)
        XCTAssertEqual(row.lastMessageText, "literal preview")
        XCTAssertEqual(row.lastMessageSender, .notSent)
        XCTAssertEqual(row.lastMessageAt, "2026-10-01 10:00:00")
        XCTAssertEqual(row.unread, 4)
        XCTAssertEqual(row.muted, true)
        let missing = try decode(MessagingConversation.self, #"{"conversationId":12}"#)
        XCTAssertNil(missing.counterparty)
        XCTAssertNil(missing.unread)
        XCTAssertNil(missing.muted)
        XCTAssertNil(missing.directoryContext)
        XCTAssertEqual(missing.kind, .unknown)
        XCTAssertNil(row.directoryContext)
    }
    func testDirectoryContextUsesOnlyAChannelAndGuildAlreadyOnTheConversation() throws {
        let carried = try decode(MessagingConversation.self, #"{"conversationId":30,"type":4,"channel_id":"21","guild_kind":1,"guild_id":"12"}"#)
        XCTAssertEqual(carried.directoryContext?.channelID, 21)
        XCTAssertEqual(carried.directoryContext?.spaceID, 12)
        XCTAssertEqual(carried.directoryContext?.kind, 1)
        XCTAssertNotEqual(carried.directoryContext?.channelID, carried.id)
        let fromContext = try decode(MessagingConversation.self, #"{"conversationId":30,"type":4,"context":{"channel_id":21,"guild_kind":"3","guild_id":12}}"#)
        XCTAssertEqual(fromContext.directoryContext?.channelID, 21)
        XCTAssertEqual(fromContext.directoryContext?.kind, 3)
        let fromCounterparty = try decode(MessagingConversation.self, #"{"conversationId":30,"type":4,"counterparty":{"bizKey":"club_7","channel_id":21,"guild_kind":3,"guild_id":12}}"#)
        XCTAssertEqual(fromCounterparty.directoryContext?.channelID, 21)
        XCTAssertEqual(fromCounterparty.counterparty?.bizKey, "club_7")
        for json in [
            #"{"conversationId":30,"type":4,"counterparty":{"id":21,"bizKey":"club_7"}}"#,
            #"{"conversationId":21,"type":4,"guild_kind":1,"guild_id":12}"#,
            #"{"conversationId":30,"channel_id":21,"guild_id":12}"#,
            #"{"conversationId":30,"channel_id":21,"guild_kind":2,"guild_id":12}"#,
            #"{"conversationId":30,"channel_id":21,"guild_kind":4,"guild_id":12}"#,
            #"{"conversationId":30,"channel_id":21,"guild_kind":1}"#,
        ] {
            XCTAssertNil(try decode(MessagingConversation.self, json).directoryContext, json)
        }
        let unmixed = try decode(MessagingConversation.self, #"{"conversationId":30,"channel_id":21,"guild_kind":1,"counterparty":{"guild_id":12,"guild_kind":1,"channel_id":99}}"#)
        XCTAssertEqual(unmixed.directoryContext?.channelID, 99)
        XCTAssertNotEqual(unmixed.directoryContext?.channelID, 21)
    }
    func testMutedDoesNotGuessBooleanOrUnknownValue() throws {
        for (value, expected) in [("0", false), ("1", true), (#""0""#, false), (#""1""#, true)] {
            let row = try decode(MessagingConversation.self, "{\"conversationId\":1,\"muted\":\(value)}")
            XCTAssertEqual(row.muted, expected)
        }
        for value in ["true", "false", "2", "null", #""yes""#, "{}"] {
            XCTAssertNil(try decode(MessagingConversation.self, "{\"conversationId\":1,\"muted\":\(value)}").muted)
        }
    }
    func testInvalidConversationIDAndNegativeUnreadFailClosed() {
        for json in [#"{"conversationId":0}"#, #"{"conversationId":-1}"#, #"{"conversationId":"1"}"#, #"{}"#, #"{"conversationId":1,"unread":-1}"#] {
            XCTAssertThrowsError(try decode(MessagingConversation.self, json))
        }
    }
    func testSourceScopesKeepMerchantDirectAndSystemOnlyAll() throws {
        let rows = try decode([MessagingConversation].self, #"[{"conversationId":1,"type":1},{"conversationId":2,"type":2},{"conversationId":3,"type":3},{"conversationId":4,"type":4},{"conversationId":9,"type":99}]"#)
        XCTAssertEqual(rows.filter(MessagingConversationScope.all.includes).map(\.id), [1, 2, 3, 4, 9])
        XCTAssertEqual(rows.filter(MessagingConversationScope.direct.includes).map(\.id), [1, 3])
        XCTAssertEqual(rows.filter(MessagingConversationScope.channels.includes).map(\.id), [4])
    }
    func testMessageRetainsGroupSenderAndUnknownTypeWithoutInferringOwnership() throws {
        let row = try decode(MessagingMessage.self, #"{"id":8,"conversationId":2,"senderId":17,"senderName":"Fixture sender","senderAvatar":"synthetic image","status":0,"msgType":99,"content":"<script>literal</script>","createTime":"2026-10-01 10:00:00"}"#)
        XCTAssertEqual(row.senderID, 17)
        XCTAssertEqual(row.senderName, "Fixture sender")
        XCTAssertEqual(row.type, 99)
        XCTAssertEqual(row.content, "<script>literal</script>")
        XCTAssertNil(row.card)
        let missing = try decode(MessagingMessage.self, #"{"id":8,"conversationId":2}"#)
        XCTAssertNil(missing.senderID)
        XCTAssertNil(missing.type)
        let system = try decode(MessagingMessage.self, #"{"id":8,"conversationId":2,"status":0,"senderId":0}"#)
        XCTAssertEqual(system.senderID, 0)
    }
    func testMessageRejectsMissingOrInvalidRecordScope() {
        for json in [#"{"id":0,"conversationId":2}"#, #"{"id":8,"conversationId":0}"#, #"{"id":8}"#, #"{"id":8,"conversationId":2,"status":0,"senderId":-1}"#] {
            XCTAssertThrowsError(try decode(MessagingMessage.self, json))
        }
    }
    func testHistoryEnvelopeRequiresValidCollectionAndCursorContract() throws {
        let empty = try decode(MessagingPage.self, #"{"list":[],"hasMore":false,"nextCursor":0}"#)
        XCTAssertTrue(empty.messages.isEmpty)
        XCTAssertFalse(empty.hasMore)
        let partial = try decode(MessagingPage.self, #"{"list":[],"hasMore":true,"nextCursor":42}"#)
        XCTAssertEqual(partial.nextCursor, 42)
        for json in [#"{}"#, #"{"list":null,"hasMore":false}"#, #"{"list":[],"hasMore":1}"#, #"{"list":[],"hasMore":true}"#, #"{"list":[],"hasMore":true,"nextCursor":0}"#, #"{"list":[],"hasMore":false,"nextCursor":-1}"#, #"{"list":[],"hasMore":true,"nextCursor":"42"}"#] {
            XCTAssertThrowsError(try decode(MessagingPage.self, json))
        }
    }
    func testCardsUseOnlySourceDisplayProjection() throws {
        let location = try XCTUnwrap(MessagingCard.parse(#"{"cardType":"location","name":"Fixture point","address":"Synthetic address","lat":"0","lng":0}"#, fallbackTitle: nil))
        XCTAssertEqual(location.kind, .location)
        XCTAssertEqual(location.latitude, 0)
        XCTAssertEqual(location.longitude, 0)
        XCTAssertEqual(location.address, "Synthetic address")
        let route = try XCTUnwrap(MessagingCard.parse(#"{"cardType":"route","topicId":"17"}"#, fallbackTitle: nil))
        XCTAssertEqual(route.kind, .route)
        XCTAssertEqual(route.topicID, 17)
        let signup = try XCTUnwrap(MessagingCard.parse(#"{"cardType":"signup","topicId":19}"#, fallbackTitle: nil))
        XCTAssertEqual(signup.kind, .signup)
        let actionOnly = try XCTUnwrap(MessagingCard.parse(#"{"cardType":"route","action":"/untrusted/source/path"}"#, fallbackTitle: nil))
        XCTAssertEqual(actionOnly.kind, .route)
        XCTAssertNil(actionOnly.topicID)
        XCTAssertNil(actionOnly.broadcastID)
    }
    /// server-notices-1226 row 3: InAppNotifyChannel's team card names its team; follow-up and task number are kept (row 7).
    func testTeamStatusCardNamesItsTeamAndReviewCardKeepsItsFollowUp() throws {
        let team = try XCTUnwrap(MessagingCard.parse(#"{"cardType":"teamStatus","teamTitle":"夜行队","statusText":"收到新的入队申请"}"#, fallbackTitle: "收到新的入队申请"))
        XCTAssertEqual(team.kind, .generic)
        XCTAssertEqual(team.title, "收到新的入队申请")
        XCTAssertEqual(team.subtitle, "夜行队")
        let own = try XCTUnwrap(MessagingCard.parse(#"{"cardType":"teamStatus","sub":"Own line","teamTitle":"夜行队"}"#, fallbackTitle: "x"))
        XCTAssertEqual(own.subtitle, "Own line")
        let other = try XCTUnwrap(MessagingCard.parse(#"{"title":"T","teamTitle":"夜行队"}"#, fallbackTitle: nil))
        XCTAssertNil(other.subtitle)
        let review = try XCTUnwrap(MessagingCard.parse(#"{"title":"审核未通过","sub":"s","result":{"taskId":77,"followUp":"请通过客服提供审核任务编号补充材料。"}}"#, fallbackTitle: nil))
        XCTAssertEqual(review.result?.taskID, "77")
        XCTAssertEqual(review.result?.followUp, "请通过客服提供审核任务编号补充材料。")
    }
    func testBroadcastClickUsesTheInAppCardId() throws {
        let card = try XCTUnwrap(MessagingCard.parse(#"{"cardType":"generic","bcId":"91","title":"Notice"}"#, fallbackTitle: nil))
        XCTAssertEqual(card.broadcastID, 91)
        XCTAssertNil(MessagingCard.parse(#"{"bcId":0}"#, fallbackTitle: nil)?.broadcastID)
        XCTAssertNil(MessagingCard.parse(#"{"bcId":true,"title":"Notice"}"#, fallbackTitle: nil)?.broadcastID)
        let base = try XCTUnwrap(URL(string: "https://www.chengyinhub.com/prod-api/"))
        let request = try XCTUnwrap(IMBroadcastClick.request(baseURL: base, id: 91))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/official/broadcast/91/click")
        XCTAssertEqual(request.httpBody, Data(#"{"channel":"inapp"}"#.utf8))
        XCTAssertNil(IMBroadcastClick.request(baseURL: base, id: 0))
        let notice = #"{"id":1,"conversationId":9,"status":0,"msgType":3,"content":"Notice","extraJson":"{\"bcId\":91,\"title\":\"Notice\"}"}"#
        let message = try JSONDecoder().decode(MessagingMessage.self, from: Data(notice.utf8))
        XCTAssertEqual(IMCardAction.displayed(for: message).map(\.label), ["im.full.details"])
        // A route card opens its topic only through IMRouteCardProjection, which needs the `[路线]` content line.
        let routed = #"{"id":1,"conversationId":9,"status":0,"msgType":3,"content":"[路线] Route","extraJson":"{\"cardType\":\"route\",\"topicId\":17,\"bcId\":91}"}"#
        let route = try JSONDecoder().decode(MessagingMessage.self, from: Data(routed.utf8))
        XCTAssertEqual(IMCardAction.displayed(for: route).map(\.destination), [.topic(17)])
        let plain = #"{"id":1,"conversationId":9,"status":0,"msgType":3,"extraJson":"{\"title\":\"Notice\"}"}"#
        let unlabeled = try JSONDecoder().decode(MessagingMessage.self, from: Data(plain.utf8))
        XCTAssertTrue(IMCardAction.displayed(for: unlabeled).isEmpty)
    }
    func testGenericCardFallbackLabelsAndResultAreLiteralData() throws {
        let card = try XCTUnwrap(MessagingCard.parse(#"{"sub":"<b>Literal</b>","buttons":[{"text":"Review","action":"/untrusted","key":"write"},{"text":""}],"result":{"taskId":12,"bizId":"SYNTHETIC","outcome":"Fixture outcome","reason":"Fixture reason","followUp":"Fixture next step"}}"#, fallbackTitle: "Fallback content"))
        XCTAssertEqual(card.kind, .generic)
        XCTAssertEqual(card.title, "Fallback content")
        XCTAssertEqual(card.subtitle, "<b>Literal</b>")
        XCTAssertEqual(card.buttonLabels, ["Review"])
        XCTAssertEqual(card.result?.taskID, "12")
        XCTAssertEqual(card.result?.businessID, "SYNTHETIC")
        XCTAssertEqual(card.result?.followUp, "Fixture next step")
        XCTAssertNil(MessagingCard.parse(#"{"result":{}}"#, fallbackTitle: nil))
        XCTAssertEqual(MessagingCard.parse(#"{"cardType":"future","title":"Literal"}"#, fallbackTitle: nil)?.kind, .generic)
    }
    func testMalformedCardNeverDestroysTranscriptAndCoordinatesFailSafely() throws {
        for json in ["", "[]", "null", "broken", "{}", #"{"cardType":"route","topicId":0}"#, #"{"cardType":"location","lat":91,"lng":0}"#, #"{"cardType":"location","lat":true,"lng":0}"#] {
            XCTAssertNil(MessagingCard.parse(json, fallbackTitle: nil), json)
        }
        let named = try XCTUnwrap(MessagingCard.parse(#"{"cardType":"location","name":"Fixture name","lat":999,"lng":0}"#, fallbackTitle: nil))
        XCTAssertEqual(named.title, "Fixture name")
        XCTAssertNil(named.latitude)
        XCTAssertNil(named.longitude)
        let message = try decode(MessagingMessage.self, #"{"id":1,"conversationId":2,"status":0,"msgType":3,"extraJson":"broken"}"#)
        XCTAssertNil(message.card)
    }

    // MARK: the last message in a chat row

    private func row(_ fields: String) throws -> MessagingConversation {
        try decode(MessagingConversation.self, "{\"conversationId\":21" + (fields.isEmpty ? "" : "," + fields) + "}")
    }
    private func line(_ conversation: MessagingConversation, blocked: Set<Int> = [], _ language: MessagingLineLanguage = .zh) -> String? {
        MessagingConversationLine.line(for: conversation, blockedMemberIDs: blocked, language: language)
    }
    func testLastMessageTextIsTrimmedAndEmptyIsNil() throws {
        XCTAssertEqual(try row(#""type":1,"lastMsgText":"  到了吗  ""#).lastMessageText, "到了吗")
        XCTAssertNil(try row(#""type":1,"lastMsgText":"""#).lastMessageText)
        XCTAssertNil(try row(#""type":1,"lastMsgText":" \n\t ""#).lastMessageText)
        XCTAssertNil(try row(#""type":1"#).lastMessageText)
        XCTAssertNil(line(try row(#""type":1,"lastMsgText":"   ""#)))
        XCTAssertNil(line(try row(#""type":1"#)))
    }
    func testRowWithUnknownShapeStillDecodes() throws {
        let odd = try row(#""type":4,"lastMsgText":{"a":1},"lastMsgType":"x","lastMsgSenderId":"abc""#)
        XCTAssertNil(odd.lastMessageText); XCTAssertNil(odd.lastMessageType)
        XCTAssertEqual(odd.lastMessageSender, .notSent)
        XCTAssertEqual(try row(#""type":4,"lastMsgSenderId":[1]"#).lastMessageSender, .notSent)
        XCTAssertEqual(try row(#""type":4,"lastMsgSenderId":-3"#).lastMessageSender, .notSent)
    }
    func testSenderKeyMissingNullAndNumberAreThreeCases() throws {
        XCTAssertEqual(try row(#""type":4"#).lastMessageSender, .notSent)
        XCTAssertEqual(try row(#""type":4,"lastMsgSenderId":null"#).lastMessageSender, .nobody)
        XCTAssertEqual(try row(#""type":4,"lastMsgSenderId":77"#).lastMessageSender, .member(77))
        XCTAssertEqual(try row(#""type":4,"lastMsgSenderId":"77""#).lastMessageSender, .member(77))
    }
    func testPlainTextAndLineBreaksBecomeOneLine() throws {
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"7 点断桥集合""#)), "7 点断桥集合")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"第一行\n第二行\r\n  第三行""#)), "第一行 第二行 第三行")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"See you\n\nat 7""#), .en), "See you at 7")
    }
    func testPictureAndRecalledInBothLanguages() throws {
        let picture = try row(#""type":1,"lastMsgText":"[图片]""#)
        XCTAssertEqual(line(picture, .zh), "[图片]")
        XCTAssertEqual(line(picture, .en), "[Photo]")
        let recalled = try row(#""type":1,"lastMsgText":"[消息已撤回]""#)
        XCTAssertEqual(line(recalled, .zh), "消息已撤回")
        XCTAssertEqual(line(recalled, .en), "Message recalled")
    }
    /// The recalled case: whatever the server leaves after the marker, the old text never shows.
    func testRecalledMarkerNeverShowsTheOldText() throws {
        for language in [MessagingLineLanguage.zh, .en] {
            let recalled = try row(#""type":4,"lastMsgSenderId":7,"lastMsgText":"[消息已撤回] OLD-PRIVATE-TEXT""#)
            let shown = line(recalled, language)
            XCTAssertNotNil(shown)
            XCTAssertFalse(shown?.contains("OLD-PRIVATE-TEXT") ?? true)
            XCTAssertFalse(String(reflecting: recalled).contains("OLD-PRIVATE-TEXT"))
        }
    }
    func testMarkersKeepTheirBracketsAndUnknownBracketsStay() throws {
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[路线] 外滩夜行""#)), "[路线] 外滩夜行")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[路线] 外滩夜行""#), .en), "[Route] 外滩夜行")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[位置] 人民广场""#)), "[位置] 人民广场")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[位置] 人民广场""#), .en), "[Location] 人民广场")
        XCTAssertEqual(line(try row(#""type":4,"lastMsgText":"[投票]""#)), "[投票]")
        XCTAssertEqual(line(try row(#""type":4,"lastMsgText":"[投票]""#), .en), "[Poll]")
        XCTAssertEqual(line(try row(#""type":4,"lastMsgText":"[卡片]""#), .en), "[Card]")
        XCTAssertEqual(line(try row(#""type":2,"lastMsgText":"[系统卡片] 报名成功""#)), "[系统卡片] 报名成功")
        XCTAssertEqual(line(try row(#""type":2,"lastMsgText":"[系统卡片] 报名成功""#), .en), "[Card] 报名成功")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[语音]""#)), "[语音]")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[语音]""#), .en), "[Voice]")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[报名卡]""#)), "[报名卡]")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[报名卡]""#), .en), "[Sign-up card]")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[剧透] 结局""#), .en), "[剧透] 结局")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[新东西]""#)), "[新东西]")
        XCTAssertEqual(line(try row(#""type":1,"lastMsgText":"[新东西]""#), .en), "[新东西]")
    }
    func testOwnLastMessageStartsWithYou() throws {
        func mine(_ fields: String, _ language: MessagingLineLanguage = .zh, viewer: Int? = 7) throws -> String? {
            MessagingConversationLine.line(for: try row(fields), blockedMemberIDs: [], language: language, viewerMemberID: viewer)
        }
        // Own message.
        XCTAssertEqual(try mine(#""type":1,"lastMsgSenderId":7,"lastMsgText":"到了吗""#), "你：到了吗")
        XCTAssertEqual(try mine(#""type":1,"lastMsgSenderId":7,"lastMsgText":"On my way""#, .en), "You: On my way")
        XCTAssertEqual(try mine(#""type":4,"lastMsgSenderId":7,"lastMsgText":"[图片]""#), "你：[图片]")
        XCTAssertEqual(try mine(#""type":4,"lastMsgSenderId":7,"lastMsgText":"[图片]""#, .en), "You: [Photo]")
        // Someone else's.
        XCTAssertEqual(try mine(#""type":4,"lastMsgSenderId":8,"lastMsgText":"今晚复盘""#), "今晚复盘")
        // Recalled own: no prefix, no old text.
        XCTAssertEqual(try mine(#""type":1,"lastMsgSenderId":7,"lastMsgText":"[消息已撤回]""#), "消息已撤回")
        XCTAssertEqual(try mine(#""type":1,"lastMsgSenderId":7,"lastMsgText":"[消息已撤回] OLD""#, .en), "Message recalled")
        // Key missing, or null.
        XCTAssertEqual(try mine(#""type":1,"lastMsgText":"到了吗""#), "到了吗")
        XCTAssertEqual(try mine(#""type":4,"lastMsgSenderId":null,"lastMsgText":"小队打卡成功""#), "小队打卡成功")
        // No viewer.
        XCTAssertEqual(try mine(#""type":1,"lastMsgSenderId":7,"lastMsgText":"到了吗""#, viewer: nil), "到了吗")
    }
    func testDirectChatWithABlockedPersonHasNoLine() throws {
        let direct = try row(#""type":1,"counterparty":{"id":5,"nickname":"阿青"},"lastMsgText":"到了吗""#)
        XCTAssertEqual(line(direct, blocked: []), "到了吗")
        XCTAssertEqual(line(direct, blocked: [9]), "到了吗")
        XCTAssertNil(line(direct, blocked: [5]))
        XCTAssertNil(line(direct, blocked: [5], .en))
    }
    func testGroupLineFollowsTheSenderKey() throws {
        let number = try row(#""type":4,"lastMsgSenderId":7,"lastMsgText":"今晚复盘""#)
        XCTAssertNil(line(number, blocked: [7]))
        XCTAssertEqual(line(number, blocked: [8]), "今晚复盘")
        XCTAssertEqual(line(number, blocked: []), "今晚复盘")
        let system = try row(#""type":4,"lastMsgSenderId":null,"lastMsgText":"小队打卡成功""#)
        XCTAssertEqual(line(system, blocked: [7]), "小队打卡成功")
        XCTAssertEqual(line(system, blocked: []), "小队打卡成功")
        let old = try row(#""type":4,"lastMsgText":"今晚复盘""#)
        XCTAssertNil(line(old, blocked: [7]))
        XCTAssertNil(line(old, blocked: [7], .en))
        XCTAssertEqual(line(old, blocked: []), "今晚复盘")
        XCTAssertEqual(line(old, blocked: [], .en), "今晚复盘")
    }
    func testNoLineNeverFallsBackToTheKindOfChat() throws {
        for type in [1, 2, 3, 4] {
            let empty = try row("\"type\":\(type)")
            XCTAssertNil(line(empty)); XCTAssertNil(line(empty, .en))
        }
    }

    // MARK: 12-26 requests: message requests (#1429 wish 1)

    /// The list row and the page carry `dmRequest {role, status}` (chengyin `ImServiceImpl` :186, :505). Only
    /// RECIPIENT + PENDING goes under 消息请求; a declined one still gets 接受; the requester waits; null or another
    /// shape is no request and never drops the row.
    func testTheMessageRequestOfARowAndAPageIsReadAsTheServerSendsIt() throws {
        let incoming = try decode(MessagingConversation.self, #"{"conversationId":5,"type":1,"dmRequest":{"requestId":9,"conversationId":5,"role":"RECIPIENT","status":"PENDING","createTime":"2026-12-26 08:00:00"}}"#)
        XCTAssertEqual(incoming.dmRequest, MessagingDMRequest(role: "RECIPIENT", status: "PENDING"))
        XCTAssertEqual(incoming.dmRequest?.state, .incoming)
        XCTAssertEqual(incoming.dmRequest?.isIncomingPending, true)
        let declined = MessagingDMRequest(role: "RECIPIENT", status: "DECLINED")
        XCTAssertEqual(declined.state, .incoming)
        XCTAssertFalse(declined.isIncomingPending)
        XCTAssertEqual(MessagingDMRequest(role: "REQUESTER", status: "PENDING").state, .waiting)
        XCTAssertEqual(MessagingDMRequest(role: "RECIPIENT", status: "ACCEPTED").state, MessagingDMRequest.State.none)
        XCTAssertNil(try decode(MessagingConversation.self, #"{"conversationId":5,"dmRequest":null}"#).dmRequest)
        let odd = try decode(MessagingConversation.self, #"{"conversationId":5,"unread":2,"dmRequest":"PENDING"}"#)
        XCTAssertNil(odd.dmRequest)
        XCTAssertEqual(odd.unread, 2)

        let page = try decode(MessagingPage.self, #"{"list":[],"hasMore":false,"dmRequest":{"role":"REQUESTER","status":"PENDING"}}"#)
        XCTAssertTrue(page.carriesDMRequest)
        XCTAssertEqual(page.dmRequest?.state, .waiting)
        let none = try decode(MessagingPage.self, #"{"list":[],"hasMore":false,"dmRequest":null}"#)
        XCTAssertTrue(none.carriesDMRequest)
        XCTAssertNil(none.dmRequest)
        let older = try decode(MessagingPage.self, #"{"list":[],"hasMore":false}"#)
        XCTAssertFalse(older.carriesDMRequest)
    }

    /// 接受 / 拒绝 send the one form field the server reads (`conversation_id`) and admission takes exactly that form.
    func testTheDecisionIsOneFormRequestTheReleaseGatesAdmit() throws {
        let base = try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL))
        TestHostOnlyRouteAdmission.testHostActive = false
        for accept in [true, false] {
            let request = try XCTUnwrap(IMDMRequestDecision.request(baseURL: base, conversationID: 5, accept: accept, token: "synthetic-token"))
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url?.path.hasSuffix(accept ? "/api/im/dm/request/accept" : "/api/im/dm/request/decline"), true)
            let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
            XCTAssertTrue(body.contains("name=\"conversation_id\"\r\n\r\n5\r\n"))
            XCTAssertTrue(ReleaseReviewedRouteAdmission.admitsSignedInRoute(request, baseURL: base))
            XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            // No token, another field, a second field, a JSON body, or a query: refused.
            var guest = request
            guest.setValue(nil, forHTTPHeaderField: "Authorization")
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(guest, baseURL: base))
            let path = accept ? IMDMRequestDecision.acceptPath : IMDMRequestDecision.declinePath
            let other = try AuthRequestBuilder.makeFormRequest(url: base.appendingPathComponent(path), fields: ["conversation_id": "5", "box": "x"], token: "synthetic-token")
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(other, baseURL: base))
            let renamed = try AuthRequestBuilder.makeFormRequest(url: base.appendingPathComponent(path), fields: ["conversationId": "5"], token: "synthetic-token")
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(renamed, baseURL: base))
            let zero = try AuthRequestBuilder.makeFormRequest(url: base.appendingPathComponent(path), fields: ["conversation_id": "0"], token: "synthetic-token")
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(zero, baseURL: base))
            var json = request
            json.setValue("application/json", forHTTPHeaderField: "Content-Type")
            json.httpBody = Data(#"{"conversation_id":5}"#.utf8)
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(json, baseURL: base))
            var query = request
            query.url = URL(string: base.appendingPathComponent(path).absoluteString + "?conversation_id=5")
            XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(query, baseURL: base))
        }
        XCTAssertNil(IMDMRequestDecision.request(baseURL: base, conversationID: 0, accept: true, token: "synthetic-token"))
        // The list of requests itself (`dm/requests`) and the permission check are not opened by this.
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/im/dm/requests", method: "POST"))
        XCTAssertFalse(ReleaseReviewedRouteAdmission.admitsSignedInRoute(relative: "api/im/dm/permission", method: "POST"))
    }

    /// The four results: code 200 is done; a refusal keeps its code and sentence; the server's own failure, HTTP 5xx,
    /// no body or an unreadable one is not confirmed; 401 in either place is signed out.
    func testTheDecisionAnswerHasFourResults() {
        func answer(_ json: String, _ status: Int = 200) -> MessagingDMRequestAnswer {
            IMDMRequestDecision.answer(data: Data(json.utf8), status: status)
        }
        XCTAssertEqual(answer(#"{"code":200,"msg":"操作成功","data":null}"#), .done)
        XCTAssertEqual(answer(#"{"code":404,"msg":"消息请求不存在","errorCode":"IM_DM_REQUEST_NOT_FOUND"}"#),
                       .refused(errorCode: "IM_DM_REQUEST_NOT_FOUND", message: "消息请求不存在"))
        XCTAssertEqual(answer(#"{"code":409,"msg":"已接受的会话不能再拒绝，可以拉黑或删除会话","errorCode":"IM_DM_REQUEST_FORBIDDEN"}"#),
                       .refused(errorCode: "IM_DM_REQUEST_FORBIDDEN", message: "已接受的会话不能再拒绝，可以拉黑或删除会话"))
        XCTAssertEqual(answer(#"{"code":500,"msg":"操作失败，请稍后重试"}"#), .notConfirmed)
        XCTAssertEqual(answer(#"{"code":400,"msg":"x","errorCode":"INTERNAL_ERROR"}"#), .notConfirmed)
        XCTAssertEqual(answer(#"{"code":400,"msg":"x","retryable":true}"#), .notConfirmed)
        XCTAssertEqual(answer(#"{"code":401,"msg":"请先登录","errorCode":"IM_LOGIN_REQUIRED"}"#), .signedOut)
        XCTAssertEqual(answer("", 401), .signedOut)
        XCTAssertEqual(answer("", 502), .notConfirmed)
        XCTAssertEqual(answer("<html>"), .notConfirmed)
        XCTAssertEqual(answer(#"{"msg":"no code"}"#), .notConfirmed)
        XCTAssertEqual(answer(#"{"code":403,"msg":"forbidden"}"#, 403), .refused(errorCode: nil, message: "forbidden"))
    }
}
