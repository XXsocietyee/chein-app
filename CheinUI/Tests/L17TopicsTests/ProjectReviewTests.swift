import CheinDesign
import CheinRoute
import SwiftUI
import Testing
@testable import L17Topics

/// 我的项目 (12-26b): the server's review record and its appeal, 另存为模板 and 提交广场. Server words are kept as
/// written on the Chinese page; an unclear answer says so; a refusal never shows a code.
@MainActor @Suite struct ProjectReviewTests {
    private func audit(pending: Bool = false, note: L17LiveAppealNote?) -> L17LiveAudit {
        L17LiveAudit(rows: [], appealState: nil, canAppeal: false, canAddImages: false, imageSlots: 0, attachments: 0,
                     pending: pending, uploading: false, note: note)
    }

    @Test func theRecordIsKeptOnlyForTurnedDownAndTakenDownRows() {
        #expect(L17ProjReview.serverState("未通过") == "rejected")
        #expect(L17ProjReview.serverState("已下架") == "offline")
        #expect(L17ProjReview.serverState("审核中") == nil)
        #expect(L17ProjReview.serverState("进行中") == nil)
    }

    @Test func rowTitlesNameTheStepAndTheRound() {
        let reject = L17LiveAuditRow(id: "0-1", action: "REJECT", round: "SUBMIT", detail: "封面含第三方商标 · 2026-12-20 10:00")
        #expect(L17ProjReviewWords.title(reject).zh == "审核未通过")
        #expect(L17ProjReviewWords.tone(reject) == CheinColor.destructive)
        let appeal = L17LiveAuditRow(id: "1-2", action: "APPROVE", round: "APPEAL", detail: "")
        #expect(L17ProjReviewWords.title(appeal).en == "Appeal · Approved")
        #expect(L17ProjReviewWords.tone(appeal) == CheinColor.textPrimary)
        let problem = L17LiveAuditRow(id: "0-problem-3", action: nil, round: "SUBMIT", detail: "第二章图片模糊")
        #expect(L17ProjReviewWords.title(problem).zh == "需修改")
    }

    @Test func anUnknownAppealStateIsLeftOut() {
        #expect(L17ProjReviewWords.appealState("REVIEWING")?.zh == "复核中")
        #expect(L17ProjReviewWords.appealState("SOMETHING_NEW") == nil)
        #expect(L17ProjReviewWords.appealState(nil) == nil)
    }

    @Test func anAppealOnItsWaySaysTheResultIsNotConfirmed() {
        let refusedButPending: CheinCopy? = L17ProjReviewWords.note(audit(pending: true, note: .refused(message: "系统繁忙")))
        #expect(refusedButPending?.zh == "申诉结果待确认")
        #expect(L17ProjReviewWords.note(audit(pending: true, note: .readFailed))?.zh == "申诉结果没能读取")
        #expect(L17ProjReviewWords.note(audit(note: nil)) == nil)
    }

    @Test func aRefusalShowsTheServerSentenceOnlyOnTheChinesePage() {
        let copy: CheinCopy? = L17ProjReviewWords.note(audit(note: .refused(message: " 该内容已申诉过 ")))
        #expect(copy?.zh == "该内容已申诉过")
        #expect(copy?.en == "Couldn't submit the appeal. Please try again")
        let code: CheinCopy? = L17ProjReviewWords.note(audit(note: .refused(message: "error 500")))
        #expect(code?.zh == "申诉没能提交，请重试")
        #expect(L17ProjReviewWords.isError(.refused(message: nil)))
        #expect(!L17ProjReviewWords.isError(.confirmed))
    }

    @Test func savingSaysDoneOnlyForAConfirmedAnswer() {
        let done: CheinCopy = L17Copy("已另存为主题模板", "Saved as a theme template")
        #expect(L17ProjSaveWords.copy(.done, done: done) == done)
        #expect(L17ProjSaveWords.copy(.unconfirmed, done: done).zh == "结果待确认")
        #expect(L17ProjSaveWords.copy(.refused(message: "主题未通过审核，不能另存"), done: done).zh == "主题未通过审核，不能另存")
        #expect(L17ProjSaveWords.copy(.refused(message: "主题未通过审核，不能另存"), done: done).en == "Couldn't finish. Please try again")
        #expect(L17ProjSaveWords.copy(.failed, done: done).zh == "操作失败，请重试")
    }

    @Test func aSecondSaveIsAskedForWithItsOwnQuestion() {
        let live = L17LiveProject(id: 514, kind: "topic", title: "老城厢年份线索", state: "offline", stateText: "", when: "",
                                  address: nil, signups: 0, views: 0, invite: false)
        let dialog: L17Dialog = L17ProjSaveWords.again(L17Live.project(live), laneID: "live-topic-514")
        #expect(dialog.confirmID == "confirm-save-live-topic-514")
        #expect(dialog.title.zh == "再次另存？")
        #expect(dialog.message.zh.contains("两份模板"))
    }

    @Test func aLiveThemeCardOffersSaveAsTemplateOnlyWhereItCanBeSent() {
        let live = L17LiveProject(id: 512, kind: "topic", title: "老城厢年份线索", state: "offline", stateText: "", when: "",
                                  address: nil, signups: 0, views: 0, invite: false)
        L17LiveCache.projectRefs["live-topic-512"] = ("topic", 512)
        defer { L17LiveCache.projectRefs["live-topic-512"] = nil }
        let project: L17Project = L17Live.project(live)
        let session: Binding<L17Session> = .constant(L17Session(pageState: "normal"))
        let names: (Bool) -> [String] = { (save: Bool) -> [String] in
            L17ProjOps.actions(for: project, session: session, writes: true, cancel: false, save: save)
                .map { $0.id.components(separatedBy: "-").first ?? "" }
        }
        #expect(names(true).contains("save"))
        #expect(!names(false).contains("save"))
    }

    @Test func withoutTheAppsRecordTheReviewEntryKeepsThePageSheet() {
        L17LiveCache.projectRefs["live-topic-513"] = ("topic", 513)
        defer { L17LiveCache.projectRefs["live-topic-513"] = nil }
        #expect(L17ProjReview.target("live-topic-513") == nil)
        #expect(L17ProjReview.picked("live-review-live-topic-513") == nil)
        #expect(L17ProjReview.picked("confirm-save-live-topic-513") == nil)
    }
}
