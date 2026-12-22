import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L19Games

// ui-1 city-pet (phones B1-B3): the pet screen's rules and what it keeps on this phone.

private func story(theme: String = "9914601", done: Int = 6, total: Int = 8, next: String? = "嘉澜庭") -> CheinCityStory {
    CheinCityStory(themeID: theme, themeName: "白袜团长", chapter: "第二章", stopsDone: done, stopsTotal: total, nextStop: next,
                   character: "白袜团长", opening: "开场", questions: ["问一", "问二"], replies: ["答一", "答二", "答三"])
}

@MainActor private func freshStore() -> L19CityPetStore {
    let name = "city-pet-tests-\(UUID().uuidString)"
    return L19CityPetStore(defaults: UserDefaults(suiteName: name)!)
}

@Test func themeMapsToTheOwnersFigure() {
    #expect(L19CityPetRules.figure(themeID: "9914601") == .cat)
    #expect(L19CityPetRules.figure(themeID: "9913301") == .postman)
    #expect(L19CityPetRules.figure(themeID: "9913601") == .clock)
    #expect(L19CityPetRules.figure(themeID: "9914001") == .grandpa)
    #expect(L19CityPetRules.figure(themeID: "9914301") == .meter)
    // An unknown theme (圣诞寻树 and anything new): name and lines, no figure.
    #expect(L19CityPetRules.figure(themeID: "xmas-sh-1") == nil)
    #expect(L19CityPetRules.figure(themeID: nil) == nil)
    #expect(L19CityPetRules.picture(.cat, pose: .walk) == "city-pet/cat2.png")
    #expect(L19CityPetRules.picture(.meter, pose: .walk) == "city-pet/meter0.png")
}

@Test func linesComeOnlyFromTheStoryInTheOwnersOrder() {
    let s = story()
    #expect(L19CityPetRules.line(s, said: 0) == "开场")
    #expect(L19CityPetRules.line(s, said: 1) == "答一")
    #expect(L19CityPetRules.line(s, said: 3) == "答三")
    #expect(L19CityPetRules.line(s, said: 4) == "答一")
    let silent = CheinCityStory(themeID: "x", themeName: "x", chapter: "", stopsDone: 0, stopsTotal: 1, nextStop: "a",
                                character: "c", opening: "只有开场", questions: [], replies: [])
    #expect(L19CityPetRules.line(silent, said: 5) == "只有开场")
}

@Test func noStoryMeansNoQuestionAndNoLetterButton() {
    #expect(L19CityPetRules.question(stopsDone: 0, askedAt: nil, done: []) == nil)
    #expect(!L19CityPetRules.finished(story()))
}

@Test func lastStopOffersTheLetter() {
    #expect(L19CityPetRules.finished(story(done: 8, total: 8, next: nil)))
    #expect(!L19CityPetRules.finished(story(done: 8, total: 8, next: "还有")))
}

@Test func atMostOneQuestionPerFinishedStop() {
    #expect(L19CityPetRules.question(stopsDone: 1, askedAt: nil, done: [])?.id == "quiet")
    #expect(L19CityPetRules.question(stopsDone: 3, askedAt: 3, done: []) == nil)
    #expect(L19CityPetRules.question(stopsDone: 4, askedAt: 3, done: ["quiet"])?.id == "stairs")
    let all = Set(L19CityPetRules.questions.map(\.id))
    #expect(L19CityPetRules.question(stopsDone: 9, askedAt: 1, done: all) == nil)
    for q in L19CityPetRules.questions {
        #expect((2...3).contains(q.answers.count), "\(q.id)")
    }
}

@Test func shelfFitsWithoutScrollingSideways() {
    // 390 pt phone: 390 - 68 = 322 pt → three places: two finds and the end place.
    #expect(L19CityPetShelfFit.slots(width: 322) == 3)
    #expect(L19CityPetShelfFit.shown(count: 0, width: 322) == (0, false))
    #expect(L19CityPetShelfFit.shown(count: 2, width: 322) == (2, false))
    #expect(L19CityPetShelfFit.shown(count: 12, width: 322) == (2, true))
    #expect(L19CityPetShelfFit.slots(width: 10) == 2)
}

@Test func letterWithAndWithoutDistance() {
    let with = L19CityPetLetter(day: "2026-12-22", character: "白袜团长", stopsDone: 6, stopsTotal: 8, meters: 1_240)
    let zh = L19CityPetRules.letter(with, lang: .zh)
    #expect(zh.first == ["走了 1.24 公里，", "八站去了六站。"])
    #expect(zh.second == ["剩下两站不会跑。", "哪天想来，再来。"])
    let without = L19CityPetLetter(day: "2026-12-22", character: "白袜团长", stopsDone: 6, stopsTotal: 8, meters: nil)
    #expect(L19CityPetRules.letter(without, lang: .zh).first == ["八站去了六站。"])
    #expect(L19CityPetRules.letter(without, lang: .en).first == ["6 of 8 stops done."])
    let done = L19CityPetLetter(day: "2026-12-22", character: "c", stopsDone: 8, stopsTotal: 8, meters: 0)
    #expect(L19CityPetRules.letter(done, lang: .zh).first == ["八站都走完了。"])
    #expect(L19CityPetRules.postmark("2026-12-02") == "12.2")
    #expect(L19CityPetRules.chinese(12) == "十二")
}

@MainActor @Test func memoryIsKeptPerAccountAndGoesOnSignOut() {
    let store = freshStore()
    let q = L19CityPetRules.questions[0]
    store.answer(q, q.answers[0], place: "永嘉路", stop: 1, account: "a")
    #expect(store.box("a").memories.count == 1)
    #expect(store.box("b").memories.isEmpty)
    #expect(L19CityPetRules.said(store.box("a").memories[0]).zh == "永嘉路那次你说的")
    // 不说 remembers nothing and is not asked again.
    store.skip(L19CityPetRules.questions[1], account: "a")
    #expect(store.box("a").memories.count == 1)
    #expect(store.box("a").done.contains("stairs"))
    store.forget(store.box("a").memories[0], account: "a")
    #expect(store.box("a").memories.isEmpty)
    store.answer(q, q.answers[1], place: nil, stop: 2, account: "a")
    store.forgetAll(account: "a")
    #expect(store.box("a").memories.isEmpty)
    // Sign-out and account deletion: the whole box goes.
    store.answer(q, q.answers[0], place: nil, stop: 3, account: "a")
    store.forget(account: "a")
    #expect(store.box("a") == L19CityPetBox())
}

@MainActor @Test func aSecondLetterTheSameDayReplacesIt() {
    let store = freshStore()
    store.keep(L19CityPetLetter(day: "2026-12-22", character: "c", stopsDone: 3, stopsTotal: 8, meters: nil), account: "a")
    store.keep(L19CityPetLetter(day: "2026-12-22", character: "c", stopsDone: 5, stopsTotal: 8, meters: nil), account: "a")
    store.keep(L19CityPetLetter(day: "2026-12-23", character: "c", stopsDone: 1, stopsTotal: 8, meters: nil), account: "a")
    let letters = store.box("a").letters
    #expect(letters.count == 2)
    #expect(letters.first { $0.day == "2026-12-22" }?.stopsDone == 5)
}

@MainActor @Test func theFinishedStopIsKeptWithTheAnswer() {
    // Stop A (永嘉路) was next; the story moved on to 慎成里: the question is chosen now and its place is A.
    let before = story(done: 1, next: "永嘉路")
    let after = story(done: 2, next: "慎成里")
    let place = L19CityPetRules.finishedStop(previousNext: before.nextStop, nextNow: after.nextStop)
    #expect(place == "永嘉路")
    let question = L19CityPetRules.question(stopsDone: after.stopsDone, askedAt: 1, done: [])!
    let store = freshStore()
    store.answer(question, question.answers[0], place: place, stop: after.stopsDone, account: "a")
    #expect(L19CityPetRules.said(store.box("a").memories[0]).zh == "永嘉路那次你说的")
    // Not moved, or first seen after the stop: the stop number instead.
    #expect(L19CityPetRules.finishedStop(previousNext: "慎成里", nextNow: "慎成里") == nil)
    #expect(L19CityPetRules.finishedStop(previousNext: nil, nextNow: "慎成里") == nil)
    let unknown = L19CityPetMemory(questionID: "quiet", answerID: "quiet", place: nil, stop: 2)
    #expect(L19CityPetRules.said(unknown).zh == "第 2 站那次你说的")
}

@MainActor @Test func anExpiredSessionKeepsTheBoxSignOutAndDeletionRemoveIt() {
    #expect(!L19CityPetKeepRule.forgets(.expired))
    #expect(L19CityPetKeepRule.forgets(.signedOut))
    #expect(L19CityPetKeepRule.forgets(.deleted))
    let store = freshStore()
    let q = L19CityPetRules.questions[0]
    store.answer(q, q.answers[0], place: "永嘉路", stop: 1, account: "a")
    store.keep(L19CityPetLetter(day: "2026-12-22", character: "c", stopsDone: 3, stopsTotal: 8, meters: nil), account: "a")
    // Expired: the provider leaves the box alone, and the same account finds it again after signing back in.
    if L19CityPetKeepRule.forgets(.expired) { store.forget(account: "a") }
    #expect(store.box("a").memories.count == 1)
    #expect(store.box("a").letters.count == 1)
    // Signed out: gone.
    if L19CityPetKeepRule.forgets(.signedOut) { store.forget(account: "a") }
    #expect(store.box("a") == L19CityPetBox())
}
