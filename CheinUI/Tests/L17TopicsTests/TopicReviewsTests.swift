import CheinDesign
import CheinRoute
import Foundation
import Testing
@testable import L17Topics

private func review(_ id: String, text: String = "好玩") -> L17LiveReview {
    L17LiveReview(id: id, commentID: Int(id.dropFirst()), author: "阿柚", when: "2026-12-07", rating: 5, verified: true,
                  text: text, spoiler: false, photos: [])
}

@Test func theCountReadsInBothLanguages() {
    #expect(L17ReviewRules.count(1) == CheinCopy(zh: "1 条评价", en: "1 review"))
    #expect(L17ReviewRules.count(12) == CheinCopy(zh: "12 条评价", en: "12 reviews"))
    #expect(L17ReviewRules.showAll(nil) == CheinCopy(zh: "全部评价", en: "All reviews"))
    #expect(L17ReviewRules.showAll(23) == CheinCopy(zh: "全部 23 条", en: "All 23"))
}

@Test func aNextPageAddsOnlyNewRowsInOrder() {
    let shown: [L17LiveReview] = [review("c1"), review("c2")]
    let merged: [L17LiveReview] = L17ReviewRules.merge(shown, [review("c2"), review("c3"), review("c3")])
    #expect(merged.map(\.id) == ["c1", "c2", "c3"])
}

@Test func aPageThatAddsNothingEndsTheList() {
    let full = L17LiveReviewPage(reviews: [review("c1")], more: true)
    #expect(L17ReviewRules.hasMore(page: full, added: 1))
    #expect(!L17ReviewRules.hasMore(page: full, added: 0))
    #expect(!L17ReviewRules.hasMore(page: L17LiveReviewPage(reviews: [review("c2")], more: false), added: 1))
}

@Test func postingNeedsStarsTextAndNoUploadInFlight() {
    #expect(!L17ReviewRules.ready(stars: 0, text: "好玩", uploading: false))
    #expect(!L17ReviewRules.ready(stars: 4, text: "  \n", uploading: false))
    #expect(!L17ReviewRules.ready(stars: 4, text: "好玩", uploading: true))
    #expect(L17ReviewRules.ready(stars: 4, text: "好玩", uploading: false))
}

@Test func theTextStopsAtTheServerLimitWithoutSplittingACharacter() {
    let long = String(repeating: "好", count: 299) + "😀"
    let clipped = L17ReviewRules.clipped(long)
    #expect(clipped.utf16.count == 299)
    #expect(L17ReviewRules.clipped("短评") == "短评")
}

@Test func closingAsksOnlyWhenSomethingWasEntered() {
    #expect(!L17ReviewRules.asksBeforeClose(stars: 0, text: " ", photos: 0))
    #expect(L17ReviewRules.asksBeforeClose(stars: 3, text: "", photos: 0))
    #expect(L17ReviewRules.asksBeforeClose(stars: 0, text: "写了", photos: 0))
    #expect(L17ReviewRules.asksBeforeClose(stars: 0, text: "", photos: 1))
}

@Test func onlyTheServersYesIsSilentAndEveryOtherAnswerUsesOurWords() {
    #expect(L17ReviewRules.line(.posted) == nil)
    let others: [L17ReviewWriteResult] = [.signIn, .refused(reason: nil), .unconfirmed, .already, .unavailable]
    for result in others {
        let line: CheinCopy? = L17ReviewRules.line(result)
        #expect(line != nil)
        #expect(!(line?.en.isEmpty ?? true))
    }
}

@Test func theReportMenuKeepsTheSampleReasons() {
    let menu: L17Menu = L17ReviewRules.reportMenu(review("c9"))
    #expect(menu.items.map(\.id) == ["tdt-review-spam", "tdt-review-false", "tdt-review-abuse", "tdt-review-other"])
    for item in menu.items { #expect(L17ReviewRules.reportReason(item.id) != nil) }
    #expect(L17ReviewRules.reportReason("tdt-report-false") == nil)
}

@Test func aStopPointMustBeOneTheMapCanShow() {
    #expect(L17StopMapRules.usable(latitude: 31.2304, longitude: 121.4737))
    #expect(!L17StopMapRules.usable(latitude: nil, longitude: 121.4737))
    #expect(!L17StopMapRules.usable(latitude: 0, longitude: 121.4737))
    #expect(!L17StopMapRules.usable(latitude: 91, longitude: 121.4737))
    #expect(!L17StopMapRules.usable(latitude: .nan, longitude: 121.4737))
}

/// A refusal keeps its reason on the Chinese page; the English page asks to edit; codes and errors never show.
@Test func aRefusedReviewSaysWhy() {
    #expect(L17ReviewRules.refusal("内容含有不当用语").zh == "内容含有不当用语")
    #expect(L17ReviewRules.refusal("内容含有不当用语").en == "Your review wasn't accepted. Edit it and post again.")
    #expect(L17ReviewRules.refusal("系统异常 SQLException").zh == "评价未通过，请修改后再发布")
    #expect(L17ReviewRules.refusal("").zh == "评价未通过，请修改后再发布")
    #expect(L17ReviewRules.refusal(nil).zh == "评价没有发布，请稍后再试")
}
