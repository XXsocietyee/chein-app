import CheinDesign
import Foundation
import Testing
@testable import L09ClubOffice

// 12-26 cover: club-director shared-run control and the default ending (#1584), rules not yet tested.

/// The other offered operations map to their own action and keep the console's order.
@Test func cover1226OfferedResumeStopGuide() {
    #expect(L09DirRunAction.offered(["QUEST_GUIDE", "RUN_INTERRUPT", "RUN_RESUME", "run_resume"]) == [.resume, .stop, .guide])
    #expect(L09DirRunAction.offered(["RUN_RESUME", "RUN_RESUME"]) == [.resume])
}

/// A staff-guided finish cannot be undone, but it does not end the run: not red.
@Test func cover1226GuideIsIrreversibleNotDestructive() {
    #expect(L09DirRunPlan.irreversible(.guide))
    #expect(!L09DirRunPlan.destructive(.guide))
    #expect(L09DirRunPlan.confirmMessage(.guide) == CheinCopy(zh: "此操作不可撤销", en: "This can't be undone"))
    for action in [L09DirRunAction.pause, .resume, .arrival, .backup] {
        #expect(!L09DirRunPlan.irreversible(action))
    }
}

/// A run with no status the server confirmed says nothing; each status has its own line.
@Test func cover1226StatusLine() {
    #expect(L09DirRunPlan.statusLine(nil) == nil)
    #expect(L09DirRunPlan.statusLine(.paused) == CheinCopy(zh: "本局已暂停", en: "Run paused"))
    #expect(L09DirRunPlan.statusLine(.cancelled)?.en == "Run canceled")
    let lines: Set<String> = Set([L09DirRunStatus.running, .paused, .stopped, .cancelled].compactMap { (status: L09DirRunStatus) -> String? in
        L09DirRunPlan.statusLine(status)?.zh
    })
    #expect(lines.count == 4)
}

/// A guide field: the server's title when it sent one, else the kind's name; the part is said in both languages.
@Test func cover1226GuideFieldTitles() {
    #expect(L09DirRunPlan.fieldTitle(.guide(kind: "sort", title: nil, detail: .position(2)))
            == CheinCopy(zh: "排序题 · 第 2 项", en: "Ordering · Item 2"))
    #expect(L09DirRunPlan.fieldTitle(.guide(kind: "qa", title: "", detail: .typed))
            == CheinCopy(zh: "问答题 · 队伍填写的答案", en: "Question · The team's answer"))
    #expect(L09DirRunPlan.fieldTitle(.guide(kind: "match", title: "第一关", detail: .item("钟楼")))
            == CheinCopy(zh: "第一关 · 钟楼", en: "第一关 · 钟楼"))
    #expect(L09DirRunPlan.fieldTitle(.guide(kind: "other", title: nil, detail: .picked)).en == "Basic question · The team's choice")
    #expect(L09DirRunPlan.fieldTitle(.key("unknownKey")) == CheinCopy(zh: "填写内容", en: "Entry"))
}

/// A choice the server did not name is named by the page; a server name always wins.
@Test func cover1226ChoiceTitles() {
    #expect(L09DirRunPlan.choiceTitle(L09DirRunChoice(id: "61", label: nil), field: "teamId") == CheinCopy(zh: "队伍 61", en: "Team 61"))
    #expect(L09DirRunPlan.choiceTitle(L09DirRunChoice(id: "61", label: ""), field: "teamId").en == "Team 61")
    #expect(L09DirRunPlan.choiceTitle(L09DirRunChoice(id: "61", label: "红队"), field: "teamId") == CheinCopy(zh: "红队", en: "红队"))
    #expect(L09DirRunPlan.choiceTitle(L09DirRunChoice(id: "FACILITY", label: nil), field: "operationKind") == CheinCopy(zh: "设施", en: "Facility"))
    #expect(L09DirRunPlan.choiceTitle(L09DirRunChoice(id: "PLAN", label: nil), field: "operationKind").en == "Plan")
    #expect(L09DirRunPlan.choiceTitle(L09DirRunChoice(id: "n3", label: nil), field: "nodeId") == CheinCopy(zh: "n3", en: "n3"))
}

/// A toggle may stay off; a picker needs one of its own options; a text counts after trimming.
@Test func cover1226FormCompleteness() {
    let fields: [L09DirRunField] = [
        L09DirRunField(id: "nodeId", kind: .choice([L09DirRunChoice(id: "n1", label: "钟楼")]), limit: 64, prompt: .key("nodeId")),
        L09DirRunField(id: "notify", kind: .toggle, limit: 0, prompt: .key("notify")),
        L09DirRunField(id: "reason", kind: .text(multiline: true), limit: 4, prompt: .key("reason")),
    ]
    #expect(L09DirRunPlan.complete(fields, draft: ["nodeId": "n1", "reason": "  下雨了  "]))
    #expect(!L09DirRunPlan.complete(fields, draft: ["nodeId": "n2", "reason": "下雨了"]))
    #expect(!L09DirRunPlan.complete(fields, draft: ["reason": "下雨了"]))
    #expect(!L09DirRunPlan.complete(fields, draft: ["nodeId": "n1", "reason": "下雨了吗？"]))
    #expect(L09DirRunPlan.complete([], draft: [:]))
}

/// Taken and still processing is a success that closes the form; a stale or offline form says nothing was sent.
@Test func cover1226PendingAndNothingSentLines() {
    #expect(L09DirRunPlan.report(.pending, fallback: false)?.1 == .success)
    #expect(L09DirRunPlan.report(.pending, fallback: true)?.0.zh == "已提交，正在处理")
    #expect(L09DirRunPlan.report(.offline, fallback: false)?.0.en == "Network error. Nothing was sent")
    #expect(L09DirRunPlan.report(.changed, fallback: false)?.1 == .warning)
    #expect(L09DirRunPlan.report(.applied, fallback: false)?.0 == CheinCopy(zh: "已生效", en: "Applied"))
    #expect(!L09DirRunPlan.locks(.pending) && !L09DirRunPlan.locks(.offline))
}

/// The form's own line for a draft that was not sent names the field, in both languages.
@Test func cover1226InvalidLines() {
    #expect(L09DirRunPlan.invalidLine(.field("nonce")) == CheinCopy(zh: "请确认到达码", en: "Check arrival code"))
    #expect(L09DirRunPlan.invalidLine(.field("teamId")).en == "Check team")
    #expect(L09DirRunPlan.invalidLine(.guideDuplicate).zh == "排序或连线不能重复选择同一项")
    let lines: Set<String> = Set([L09DirRunInvalid.nonce, .target, .guideTask, .guideEmpty, .guideIncomplete, .guideDuplicate]
        .map { (invalid: L09DirRunInvalid) -> String in L09DirRunPlan.invalidLine(invalid).en })
    #expect(lines.count == 6)
}
