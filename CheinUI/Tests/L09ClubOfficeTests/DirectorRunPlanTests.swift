import CheinDesign
import Foundation
import Testing
@testable import L09ClubOffice

// club-director 场次控制: which operations show, when a form may be sent, what the page says after an answer
// (no success before the server took it, a lost answer locks and says so, a refusal never shows a code in English).

private func text(_ key: String, limit: Int = 200) -> L09DirRunField {
    L09DirRunField(id: key, kind: .text(multiline: key == "reason"), limit: limit, prompt: .key(key))
}

private func choice(_ key: String, _ ids: [String]) -> L09DirRunField {
    L09DirRunField(id: key, kind: .choice(ids.map { (id: String) -> L09DirRunChoice in L09DirRunChoice(id: id, label: nil) }),
                   limit: 128, prompt: .key(key))
}

@Test func offeredKeepsConsoleOrderAndDropsTheLedger() {
    let wires: [String] = ["MANUAL_BEGIN", "RUN_CANCEL", "LOCATION_REBIND", "RUN_PAUSE", "STAFF_MANUAL_SIGN", "ARRIVAL_CONFIRM", "ACT_UNLOCK"]
    #expect(L09DirRunAction.offered(wires) == [.pause, .cancel, .arrival, .backup])
    #expect(L09DirRunAction.offered([]).isEmpty)
}

@Test func runControlReadsOnlyWhileTheSessionRuns() {
    #expect(L09DirRunPlan.reads(.running))
    #expect(L09DirRunPlan.reads(.paused))
    #expect(!L09DirRunPlan.reads(.preparing))
    #expect(!L09DirRunPlan.reads(.notStarted))
    #expect(!L09DirRunPlan.reads(.ended))
    #expect(!L09DirRunPlan.reads(nil))
}

@Test func emptyDeskIsHidden() {
    #expect(L09DirRunDesk(status: .running, actions: [], fallback: false).isEmpty)
    #expect(!L09DirRunDesk(status: nil, actions: [], fallback: true).isEmpty)
}

@Test func stopAndCancelAreDestructiveAndIrreversible() {
    #expect(L09DirRunPlan.destructive(.stop) && L09DirRunPlan.destructive(.cancel))
    #expect(!L09DirRunPlan.destructive(.pause) && !L09DirRunPlan.destructive(.resume) && !L09DirRunPlan.destructive(.backup))
    #expect(L09DirRunPlan.confirmMessage(.cancel).zh == "此操作不可撤销")
    #expect(L09DirRunPlan.confirmMessage(.pause).zh != "此操作不可撤销")
}

@Test func reasonFormNeedsTextWithinItsLimit() {
    let fields: [L09DirRunField] = [text("reason", limit: 5)]
    #expect(!L09DirRunPlan.complete(fields, draft: [:]))
    #expect(!L09DirRunPlan.complete(fields, draft: ["reason": "   "]))
    #expect(!L09DirRunPlan.complete(fields, draft: ["reason": "太长了的原因"]))
    #expect(L09DirRunPlan.complete(fields, draft: ["reason": "现场下雨"]))
}

@Test func arrivalNamesATaskOrAnItemNeverBoth() {
    let fields: [L09DirRunField] = [choice("teamId", ["61"]), text("questKey", limit: 64), choice("operationKind", ["FACILITY", "PLAN"]),
                                    text("operationKey", limit: 64), text("nonce", limit: 64)]
    let base: [String: String] = ["teamId": "61", "nonce": String(repeating: "a", count: 43)]
    #expect(!L09DirRunPlan.complete(fields, draft: base))
    #expect(L09DirRunPlan.complete(fields, draft: base.merging(["questKey": "q1"]) { $1 }))
    #expect(L09DirRunPlan.complete(fields, draft: base.merging(["operationKind": "PLAN", "operationKey": "p1"]) { $1 }))
    #expect(!L09DirRunPlan.complete(fields, draft: base.merging(["questKey": "q1", "operationKind": "PLAN", "operationKey": "p1"]) { $1 }))
    #expect(!L09DirRunPlan.complete(fields, draft: base.merging(["operationKind": "PLAN"]) { $1 }))
    #expect(!L09DirRunPlan.complete(fields, draft: base.merging(["questKey": "q1", "teamId": "99"]) { $1 }))
}

@Test func defaultEndingReasonIsOneToFiveHundredCharacters() {
    #expect(!L09DirRunPlan.fallbackReasonValid(""))
    #expect(!L09DirRunPlan.fallbackReasonValid(" \n "))
    #expect(L09DirRunPlan.fallbackReasonValid("暴雨，提前收尾"))
    #expect(L09DirRunPlan.fallbackReasonValid(String(repeating: "雨", count: 500)))
    #expect(!L09DirRunPlan.fallbackReasonValid(String(repeating: "雨", count: 501)))
}

@Test func successOnlyAfterTheServerTookIt() {
    #expect(L09DirRunPlan.report(.applied, fallback: true)?.0.zh == "已按默认结局收尾")
    #expect(L09DirRunPlan.report(.applied, fallback: false)?.1 == .success)
    #expect(L09DirRunPlan.closesForm(.applied) && L09DirRunPlan.closesForm(.pending))
    for outcome in [L09DirRunOutcome.unclear, .changed, .offline, .refused(message: nil), .unavailable] {
        #expect(L09DirRunPlan.report(outcome, fallback: false)?.1 != .success)
        #expect(!L09DirRunPlan.closesForm(outcome))
    }
    #expect(L09DirRunPlan.report(.invalid(.nonce), fallback: false) == nil)
}

@Test func lostAnswerLocksAndSaysSo() {
    #expect(L09DirRunPlan.locks(.unclear))
    #expect(!L09DirRunPlan.locks(.refused(message: nil)) && !L09DirRunPlan.locks(.applied) && !L09DirRunPlan.locks(.changed))
    #expect(L09DirRunPlan.report(.unclear, fallback: false)?.0.zh.contains("未确认") == true)
}

@Test func refusalShowsTheServerSentenceInChineseAndOurLineInEnglish() {
    let line: CheinCopy? = L09DirRunPlan.report(.refused(message: "本局已暂停"), fallback: false)?.0
    #expect(line?.zh == "本局已暂停")
    #expect(line?.en == "Not applied")
    #expect(L09DirRunPlan.report(.refused(message: nil), fallback: false)?.0.zh == "操作未生效")
    #expect(L09DirRunPlan.report(.refused(message: ""), fallback: false)?.0.zh == "操作未生效")
}
