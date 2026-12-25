import CheinDesign
import Foundation
import Testing
@testable import L19Games

// G6: the decisions behind the report sheet. The server limits come from chengyin master CmsSupportTicketServiceImpl
// (contact 1–120, orderId ≤ 64, content 1–2000; type consult / refund / complaint / report).

private func complete(_ reason: L19ReportReason = .stuck, note: String = "", contact: String = "13800000000") -> L19ReportDraft {
    L19ReportDraft(game: .mist, reason: reason, note: note, contact: contact)
}

@Test func reportGameFromPage() {
    #expect(L19ReportGame.from(pageID: "monopoly") == .monopoly)
    #expect(L19ReportGame.from(pageID: "city-fog") == .mist)
    #expect(L19ReportGame.from(pageID: "orienteering") == .orienteering)
    #expect(L19ReportGame.from(pageID: "orient-world") == .orienteering)
    #expect(L19ReportGame.from(pageID: "play-session") == .orienteering)
    #expect(L19ReportGame.from(pageID: "theme-picker") == nil)
    #expect(L19ReportGame.from(pageID: nil) == nil)
}

@Test func reportReasonsAndTheirWords() {
    #expect(L19ReportReason.allCases.map(\.title.zh) == ["无法打开", "无响应", "画面异常", "声音异常", "其他"])
    #expect(L19ReportReason.allCases.map(\.title.en) == ["Won't open", "Not responding", "Display problem", "Sound problem", "Other"])
    #expect(L19ReportGame.allCases.map(\.title.zh) == ["城市大富翁", "城市迷雾", "城市定向"])
}

@Test func reportNeedsGameReasonAndContact() {
    #expect(L19GameReport.missing(L19ReportDraft()) == .game)
    #expect(L19GameReport.missing(L19ReportDraft(game: .monopoly)) == .reason)
    #expect(L19GameReport.missing(L19ReportDraft(game: .monopoly, reason: .wontOpen)) == .contact)
    #expect(L19GameReport.missing(complete(contact: "   ")) == .contact)
    #expect(L19GameReport.missing(complete()) == nil)
}

@Test func reportNoteIsOptionalExceptForSomethingElse() {
    #expect(L19GameReport.noteRequired(.other))
    for reason in L19ReportReason.allCases where reason != .other {
        #expect(!L19GameReport.noteRequired(reason))
        #expect(L19GameReport.missing(complete(reason)) == nil)
    }
    #expect(L19GameReport.missing(complete(.other)) == .note)
    #expect(L19GameReport.missing(complete(.other, note: "  \n ")) == .note)
    #expect(L19GameReport.missing(complete(.other, note: "地图一直转圈")) == nil)
}

@Test func reportLimits() {
    #expect(L19GameReport.missing(complete(note: String(repeating: "字", count: 500))) == nil)
    #expect(L19GameReport.missing(complete(note: String(repeating: "字", count: 501))) == .noteTooLong)
    #expect(L19GameReport.missing(complete(contact: String(repeating: "1", count: 120))) == nil)
    #expect(L19GameReport.missing(complete(contact: String(repeating: "1", count: 121))) == .contactTooLong)
    #expect(L19GameReport.missing(complete(contact: "138\n0000")) == .contactTooLong)
    // The server counts UTF-16 units: 61 emoji are 122 units.
    #expect(L19GameReport.missing(complete(contact: String(repeating: "😀", count: 60))) == nil)
    #expect(L19GameReport.missing(complete(contact: String(repeating: "😀", count: 61))) == .contactTooLong)
}

@Test func reportSendsOncePerTap() {
    var flow = L19ReportFlow()
    let began1 = flow.begin(L19ReportDraft())
    #expect(!began1)
    #expect(flow.phase == .editing)
    let began2 = flow.begin(complete())
    #expect(began2)
    #expect(flow.phase == .sending)
    // A second tap while sending does nothing.
    let began3 = flow.begin(complete())
    #expect(!began3)
    flow.finish(.failed)
    #expect(flow.phase == .failed)
    // Failed keeps the text and allows one more try.
    let began4 = flow.begin(complete())
    #expect(began4)
    flow.finish(.sent(ticketNo: "CK20261222-000123"))
    #expect(flow.phase == .sent(ticketNo: "CK20261222-000123"))
    // Sent never sends again.
    let began5 = flow.begin(complete())
    #expect(!began5)
    // A late answer does not change a finished flow.
    flow.finish(.failed)
    #expect(flow.phase == .sent(ticketNo: "CK20261222-000123"))
}

@Test func reportCanSendOnlyWhenEditingOrFailed() {
    #expect(L19GameReport.canSend(complete(), phase: .editing))
    #expect(L19GameReport.canSend(complete(), phase: .failed))
    #expect(!L19GameReport.canSend(complete(), phase: .sending))
    #expect(!L19GameReport.canSend(complete(), phase: .sent(ticketNo: "A")))
    #expect(!L19GameReport.canSend(L19ReportDraft(game: .mist), phase: .editing))
}

@Test func reportContentHoldsGameReasonNoteAndVersions() {
    let draft = L19ReportDraft(game: .orienteering, reason: .other, note: "  地图一直转圈  ", contact: " 13800000000 ")
    let ticket = L19GameReport.ticket(draft, pageID: "orient-world", appVersion: "1.0 (42)", system: "iOS 17.5.1")
    #expect(ticket.type == "consult")
    #expect(ticket.contact == "13800000000")
    #expect(ticket.orderId == "")
    #expect(ticket.content == """
    游戏 Game: 城市定向 (orienteering)
    页面 Page: orient-world
    原因 Reason: 其他 (other)
    说明 Note: 地图一直转圈
    App: 1.0 (42)
    系统 OS: iOS 17.5.1
    """)
}

@Test func reportContentStaysWithinTheServerLimit() {
    let draft = complete(note: String(repeating: "长", count: 5000))
    let content = L19GameReport.content(draft, pageID: String(repeating: "p", count: 500), appVersion: String(repeating: "9", count: 500),
                                        system: String(repeating: "s", count: 500))
    #expect(content.utf16.count <= L19GameReport.contentLimit)
    #expect(!content.contains("页面 Page"))
    #expect(content.contains(String(repeating: "长", count: 500)))
    #expect(!content.contains(String(repeating: "长", count: 501)))
}

@Test func reportContentIsCutByUTF16AtACharacterBoundary() {
    let family = "👨‍👩‍👧‍👦"  // one character, 11 UTF-16 units
    #expect(family.count == 1 && family.utf16.count == 11)
    #expect(L19GameReport.prefix(family + family, utf16: 21) == family)
    #expect(L19GameReport.prefix(family + family, utf16: 22) == family + family)
    #expect(L19GameReport.prefix("abc", utf16: 0) == "")
    let content = L19GameReport.content(complete(note: String(repeating: family, count: 500)), pageID: nil, appVersion: "1", system: "iOS 17.0.0")
    #expect(content.utf16.count <= L19GameReport.contentLimit)
    #expect(content.hasPrefix("游戏 Game: 城市迷雾 (mist)"))
    #expect(content.hasSuffix("App: 1\n系统 OS: iOS 17.0.0"))
}

@Test func reportVersions() {
    #expect(L19GameReport.appVersion(short: "1.2.0", build: "345") == "1.2.0 (345)")
    #expect(L19GameReport.appVersion(short: "1.2.0", build: nil) == "1.2.0")
    #expect(L19GameReport.appVersion(short: nil, build: "345") == "(345)")
    #expect(L19GameReport.appVersion(short: 3, build: nil) == "?")
    #expect(L19GameReport.system(name: "iOS", version: OperatingSystemVersion(majorVersion: 17, minorVersion: 5, patchVersion: 1)) == "iOS 17.5.1")
}

@Test func reportFormBodyEscapesEverythingButUnreserved() {
    let ticket = L19GameReportTicket(type: "consult", contact: "a+b&c=d @x", orderId: "", content: "游戏\n100%")
    #expect(ticket.formBody == "type=consult&contact=a%2Bb%26c%3Dd%20%40x&orderId=&content=%E6%B8%B8%E6%88%8F%0A100%25")
    let back = L19GameReport.formFields(ticket.formBody)
    #expect(back == ["type": "consult", "contact": "a+b&c=d @x", "orderId": "", "content": "游戏\n100%"])
}

@Test func reportFormFieldsRejectsMalformedBodies() {
    #expect(L19GameReport.formFields("type=consult&type=refund") == nil)
    #expect(L19GameReport.formFields("type") == nil)
    #expect(L19GameReport.formFields("=x") == nil)
    #expect(L19GameReport.formFields("a=%E6") == nil)
    #expect(L19GameReport.formFields("a=1&b=2") == ["a": "1", "b": "2"])
}

@Test func reportTicketNumberOnlyFromASuccessfulAnswer() {
    func data(_ json: String) -> Data { Data(json.utf8) }
    #expect(L19GameReport.ticketNo(from: data(#"{"code":200,"msg":"工单提交成功","data":{"ticketNo":"CK20261222-000123"}}"#)) == "CK20261222-000123")
    #expect(L19GameReport.ticketNo(from: data(#"{"code":500,"msg":"请填写有效的联系方式（1-120字）"}"#)) == nil)
    #expect(L19GameReport.ticketNo(from: data(#"{"code":200,"data":{}}"#)) == nil)
    #expect(L19GameReport.ticketNo(from: data(#"{"code":200,"data":{"ticketNo":""}}"#)) == nil)
    #expect(L19GameReport.ticketNo(from: data(#"{"code":200,"data":{"ticketNo":"<b>x</b>"}}"#)) == nil)
    #expect(L19GameReport.ticketNo(from: data(#"{"code":true,"data":{"ticketNo":"CK1"}}"#)) == nil)
    #expect(L19GameReport.ticketNo(from: data(#"{"code":"200","data":{"ticketNo":"CK1"}}"#)) == nil)
    #expect(L19GameReport.ticketNo(from: data("{\"code\":200,\"data\":{\"ticketNo\":\"\(String(repeating: "A", count: 41))\"}}")) == nil)
    #expect(L19GameReport.ticketNo(from: data("not json")) == nil)
}

// The end of a send is spoken to VoiceOver, with the number the server gave.

@Test func theResultOfASendIsSpoken() {
    #expect(L19ReportCopy.spoken(.sent(ticketNo: "CK1")).zh == "已发送，编号 CK1")
    #expect(L19ReportCopy.spoken(.sent(ticketNo: "CK1")).en == "Sent. Number CK1")
    #expect(L19ReportCopy.spoken(.failed) == L19ReportCopy.failed)
}
