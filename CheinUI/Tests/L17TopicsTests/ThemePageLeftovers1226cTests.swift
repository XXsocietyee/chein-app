import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L17Topics

private func prep(_ hours: String, closed: Bool) -> L17LivePrep {
    L17LivePrep(items: ["带上手机"], window: .hours(hours), closed: closed)
}

@Test func halfSetHoursShowNoHours() {
    for text: String in ["–", "18:00–", "–22:00", " – ", ""] {
        #expect(L17PrepRules.shown(.hours(text)) == nil)
        #expect(L17PrepRules.hoursLine(prep(text, closed: false)) == nil)
    }
}

@Test func halfSetHoursKeepNotOpenNowWhenClosed() {
    for text: String in ["–", "18:00–", "–22:00"] {
        let line: CheinCopy = L17PrepRules.closedLine(prep(text, closed: true))
        #expect(line.zh == "当前未开放")
        #expect(line.en == "Not open now")
        #expect(L17PrepRules.rowLine(prep(text, closed: true), ticked: []).zh == "当前未开放")
    }
}

@Test func fullHoursStayAsTheServerHasThem() {
    let full: L17LivePrep = prep("18:00–22:00", closed: true)
    #expect(L17PrepRules.hoursLine(full)?.zh == "18:00–22:00 · 当前未开放")
    #expect(L17PrepRules.closedLine(full).en == "Open: 18:00–22:00")
    #expect(L17PrepRules.shown(.night) == .night)
    #expect(L17PrepRules.shown(nil) == nil)
}

@Test func aLineupRefusalKeepsAChineseSentenceUpTo80Characters() {
    let ours: CheinCopy = CheinCopy(zh: "没能移交给俱乐部", en: "Couldn't hand the theme over")
    let eighty: String = String(repeating: "长", count: 80)
    #expect(L17TopicLineupRules.refusal(eighty, ours: ours) == CheinCopy(zh: eighty, en: ours.en))
    #expect(L17TopicLineupRules.refusal(eighty + "长", ours: ours) == ours)
}
