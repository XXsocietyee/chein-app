import CheinDesign
import Foundation
import Testing
@testable import L06Messages

// UI-3 12-22: the post editor as approved (threads.js 新建帖文). What is shown in which state, the counter and
// the who-can-see icon.

@Test func aNewPostShowsTheWholeEditor() {
    let live = U3PostEditorLayout.make(editing: false, extras: false, failed: false)
    #expect(live.drafts)
    #expect(live.pictures)
    #expect(live.icons)
    #expect(live.options)
    #expect(live.audience)
    #expect(!live.failed)
    #expect(live.action.zh == "发布")
}

@Test func whatTheLiveCallDoesNotSendStaysOutOfALiveBuild() {
    let live = U3PostEditorLayout.make(editing: false, extras: false, failed: false)
    // ⋯ holds only 添加地点 / 关联活动 / 发到俱乐部, none of which is sent: it is left out with them.
    #expect(!live.more)
    #expect(!live.target)
    #expect(!live.moreIcon)
    let preview = U3PostEditorLayout.make(editing: false, extras: true, failed: false)
    #expect(preview.more)
    #expect(preview.target)
    #expect(preview.moreIcon)
}

@Test func anEditShowsTheTextOnly() {
    for extras in [false, true] {
        let edit = U3PostEditorLayout.make(editing: true, extras: extras, failed: false)
        #expect(!edit.drafts)
        #expect(!edit.more)
        #expect(!edit.target)
        #expect(!edit.pictures)
        #expect(!edit.icons)
        #expect(!edit.audience)
        #expect(!edit.options)
        #expect(edit.action.zh == "保存")
    }
    #expect(U3PostEditorLayout.title(editing: true).zh == "编辑帖文")
    #expect(U3PostEditorLayout.title(editing: false).zh == "新建帖文")
}

@Test func theFailedLineFollowsThePublishResult() {
    #expect(U3PostEditorLayout.make(editing: false, extras: false, failed: true).failed)
    #expect(U3PostEditorLayout.make(editing: true, extras: false, failed: true).failed)
    #expect(!U3PostEditorLayout.make(editing: false, extras: false, failed: false).failed)
}

@Test func theCounterCountsAgainstThePublishLimit() {
    #expect(U3PostEditorLayout.counter(0) == "0/\(L06PostComposeRules.maxBody)")
    #expect(U3PostEditorLayout.counter(12) == "12/\(L06PostComposeRules.maxBody)")
    #expect(U3PostEditorLayout.counter(9_999) == "\(L06PostComposeRules.maxBody)/\(L06PostComposeRules.maxBody)")
    #expect(U3PostEditorLayout.counter(-3, limit: 8000) == "0/8000")
}

@Test func onlyMeShowsTheLockAndEveryOtherChoiceTheGlobe() {
    #expect(U3PostAudience.onlyMe.systemImage == "lock")
    #expect(U3PostAudience.everyone.systemImage == "globe")
    #expect(U3PostAudience.followers.systemImage == "globe")
    #expect(U3PostAudience.clubMembers.systemImage == "globe")
    #expect(U3PostAudience.everyone.title.zh == "公开")
}

@Test func clubMembersIsOfferedOnlyWhereNothingIsSent() {
    #expect(U3PostAudience.choices(extras: false) == [.everyone, .followers, .onlyMe])
    #expect(U3PostAudience.choices(extras: true) == U3PostAudience.allCases)
    // Without the community grant only 公开 can be sent, so only 公开 is offered.
    #expect(U3PostAudience.choices(extras: false, limited: false) == [.everyone])
    #expect(U3PostAudience.choices(extras: false, limited: true) == [.everyone, .followers, .onlyMe])
    #expect(U3PostAudience.followers.live == .followers)
    #expect(U3PostAudience.onlyMe.live == .onlyMe)
}

@Test func theTargetButtonNamesTheTopicThenTheClub() {
    var extras = U3PostExtras()
    #expect(extras.isEmpty)
    #expect(extras.targetTitle == nil)
    extras.club = "夜行者俱乐部"
    #expect(extras.targetTitle == "夜行者俱乐部")
    extras.topic = "#外滩夜行"
    #expect(extras.targetTitle == "#外滩夜行")
    #expect(!extras.isEmpty)
}

@Test func theDraftRowCountsItsPictures() {
    let entry = U3PostDraftEntry(text: "夜跑", pictures: 2, savedAt: nil)
    #expect(entry.detail(.zh) == "2 张图片")
    #expect(entry.detail(.en) == "2 photos")
    #expect(U3PostDraftEntry(text: "夜跑", pictures: 1, savedAt: nil).detail(.en) == "1 photo")
    #expect(U3PostDraftEntry(text: "夜跑", pictures: 0, savedAt: nil).detail(.zh).isEmpty)
    #expect(U3PostDraftEntry(text: "夜跑", pictures: 1, savedAt: nil, when: CheinCopy(zh: "12月6日", en: "Dec 6")).detail(.zh) == "12月6日 · 1 张图片")
}

@Test func theFailedLineSaysOneReason() {
    #expect(U3PostEditorLayout.failedText(reason: nil).zh == "发布失败，请检查网络")
    #expect(U3PostEditorLayout.failedText(reason: "  ").en == "Couldn't post. Check your connection.")
    // The lane's words (with a code and 失败 again) are never shown: one short sentence of the page.
    let upload = U3PostEditorLayout.failedText(reason: "第 1/3 张图片上传失败：服务器拒绝了上传（代码 503）")
    #expect(upload == CheinCopy(zh: "图片没有上传成功", en: "The photos weren't uploaded"))
    #expect(!upload.zh.contains("503") && !upload.zh.contains("失败"))
}

// all-in 6 reasons, QA-541: a refusal is not the network. The server's sentence on the Chinese page when a player may
// read it, else our own line; English always our own line; another failure a neutral line.
@Test func aRefusedPostSaysWhyAndNotTheNetwork() {
    let refused = L06PostComposeFailure.refused("今日发帖次数已达上限")
    #expect(L06PostComposeFailure(message: refused.message) == refused)
    #expect(L06PostComposeFailure(message: L06PostComposeFailure.refused(nil).message) == .refused(nil))
    #expect(L06PostComposeFailure(message: L06PostComposeFailure.other.message) == .other)
    #expect(L06PostComposeFailure(message: "") == nil)
    #expect(L06PostComposeFailure(message: "第 1/3 张图片上传失败") == nil)
    let line = U3PostEditorLayout.failedText(refused)
    #expect(line.zh == "今日发帖次数已达上限")
    #expect(line.en == "The post wasn't accepted. Edit it and try again.")
    let own = CheinCopy(zh: "发布未通过，请修改后再试", en: "The post wasn't accepted. Edit it and try again.")
    #expect(U3PostEditorLayout.failedText(.refused(nil)) == own)
    #expect(U3PostEditorLayout.failedText(.refused("Post rejected")) == own)
    #expect(U3PostEditorLayout.failedText(.refused("java.lang.IllegalStateException: 内容违规")) == own)
    #expect(U3PostEditorLayout.failedText(.refused(String(repeating: "长", count: 81))) == own)
    let other = U3PostEditorLayout.failedText(.other)
    #expect(other.zh == "发布失败，请稍后再试")
    #expect(!other.zh.contains("网络") && !line.zh.contains("网络"))
}

// Review 12-23 (3): FOLLOWERS is the people who follow me (squareWorkspace.policy.FOLLOWERS = 关注者 / Followers).
@Test func theFollowersChoiceNamesTheFollowers() {
    #expect(U3PostAudience.followers.title.zh == "仅关注者")
    #expect(U3PostAudience.followers.title.en == "Followers only")
    #expect(U3PostAudience.followers.live == .followers)
}

@Test func draftTimesReadAsInTheHTML() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 10, minute: 5))!
    func at(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }
    #expect(U3PostDraftEntry.savedTime(now.addingTimeInterval(-20), now: now, lang: .zh, calendar: calendar) == "刚刚")
    #expect(U3PostDraftEntry.savedTime(at(12, 23, 8, 30), now: now, lang: .zh, calendar: calendar) == "08:30")
    #expect(U3PostDraftEntry.savedTime(at(12, 22, 22, 14), now: now, lang: .zh, calendar: calendar) == "昨天 22:14")
    #expect(U3PostDraftEntry.savedTime(at(12, 22, 22, 14), now: now, lang: .en, calendar: calendar) == "Yesterday 22:14")
    #expect(U3PostDraftEntry.savedTime(at(12, 8, 9, 0), now: now, lang: .zh, calendar: calendar) == "12月8日")
    #expect(U3PostDraftEntry.savedTime(at(12, 8, 9, 0), now: now, lang: .en, calendar: calendar) == "Dec 8")
    #expect(U3PostDraftEntry.savedTime(at(12, 8, 9, 0, year: 2025), now: now, lang: .zh, calendar: calendar) == "2025年12月8日")
}
