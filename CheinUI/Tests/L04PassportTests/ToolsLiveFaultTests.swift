import Foundation
import Testing
import CheinRoute
@testable import L04Passport

/// Source guards and rules for the faults a player met with live data on 今日城市签, 探索目标, 导出 and 月度回顾 (12-26).
private func l04Source(_ file: String, from start: String, to end: String) throws -> Substring {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/L04Passport").appendingPathComponent(file)
    let text = try String(contentsOf: url, encoding: .utf8)
    let first = try #require(text.range(of: start), "\(start) is not in \(file)")
    let last = try #require(text.range(of: end, range: first.upperBound..<text.endIndex), "\(end) is not in \(file)")
    return text[first.lowerBound..<last.lowerBound]
}

/// 重拍 and 投进信箱 without a photo open the camera over the note: its ✕ returns there with the line still written.
@Test func cityStampCameraReturnsToTheNote() throws {
    let camera = try l04Source("CityStampPage.swift", from: "private func retake()", to: "private func dropIn()")
    #expect(camera.contains("if live != nil { openCameraFromNote() }"))
    #expect(camera.contains("guard backToNote else {"))
    let drop = try l04Source("CityStampPage.swift", from: "private func dropIn()", to: "private func sendLive(")
    #expect(drop.contains("openCameraFromNote()"))
}

/// The camera refused in the system's own question shows 需要相机权限, not a finder that looks ready.
@Test func cityStampSaysTheCameraWasRefused() throws {
    let sheet = try l04Source("CityStampPage.swift", from: ".modifier(L04CameraSheet(", to: ".onAppear {")
    #expect(sheet.contains("if live != nil && L04CameraAccess.current == .denied { mode = \"cam-denied\" }"))
}

/// A live ticket without a picture address never shows the prototype's photo as the other player's.
@Test func cityStampTicketHasNoStockPhoto() throws {
    let picture = try l04Source("L04CityStampCamera.swift", from: "struct L04RemotePicture", to: "struct L04CameraSheet")
    #expect(picture.contains("CheinPicture(") == false)
}

/// 保存到相册: Photos refused opens 需要相册权限, a ticket without a picture says there is none; neither says 请重试.
@Test func cityStampSaveNamesWhyItDidNotSave() throws {
    let save = try l04Source("CityStampPage.swift", from: "private func savePhoto()", to: "private struct DashLine")
    #expect(save.contains("ticket?.picture.isEmpty == true"))
    let refused = try #require(save.range(of: "} else if L04PhotosAccess.refused {"))
    let generic = try #require(save.range(of: "session.say(L04Copy.saveFailed)"))
    #expect(refused.lowerBound < generic.lowerBound)
    #expect(save[refused.upperBound..<generic.lowerBound].contains("askPhotos = true"))
}

/// 月度回顾 and 那年今日: the server may send no title; the card still says what it is.
@MainActor @Test func recordsWithoutATitleAreStillNamed() throws {
    let named = L04LiveMemory(id: "1", topicID: "7", title: "外滩夜行", completedAt: "2025-12-26 14:00", yearsAgo: 1)
    #expect(AnniversaryPage.title(named).zh == "外滩夜行")
    for title in [nil, ""] {
        let bare = L04LiveMemory(id: "2", topicID: "7", title: title, completedAt: "2025-12-26 14:00", yearsAgo: 1)
        #expect(AnniversaryPage.title(bare).zh == "这条路线")
    }
    let items = try l04Source("ToolsPages.swift", from: "private var items: [(String, CheinCopy)]", to: "private var rows: some View")
    #expect(items.contains("row.title.isEmpty ? kindCopy.text(lang) : row.title"))
}

/// 那年今日: a next page that answers after 换一天 is dropped, not added under the other day.
@Test func anniversaryDropsAPageOfTheOtherDay() throws {
    let more = try l04Source("ToolsPages.swift", from: "let picked = livePicked", to: "private func liveLine(")
    let fence = try #require(more.range(of: "guard liveCursor == cursor, livePicked == picked, monthDay == pair else { return }"))
    let append = try #require(more.range(of: "liveItems = current + "))
    #expect(fence.lowerBound < append.lowerBound)
}

@MainActor private final class GoalsReadLog {
    var asked = 0
    var cancelled = false
}

/// 探索目标: a page that leaves during its read does not cancel it, and one that opens meanwhile waits for the same answer.
@MainActor @Test func goalsReadOutlivesItsPageAndIsShared() async {
    let reads = L04GoalsRead()
    let seen = GoalsReadLog()
    let read: @MainActor () async -> CheinLoad<[L04LiveGoal]> = {
        seen.asked += 1
        try? await Task.sleep(for: .milliseconds(80))
        seen.cancelled = Task.isCancelled
        return .empty
    }
    let page = Task { @MainActor in await reads.value(read) }
    while seen.asked == 0 { await Task.yield() }
    page.cancel()
    let again = await reads.value(read)
    _ = await page.value
    #expect(seen.asked == 1)
    #expect(seen.cancelled == false)
    if case .empty = again {} else { Issue.record("the second page did not get the answer") }
    _ = await reads.value(read)
    #expect(seen.asked == 2)
}

/// allin3-02: the server's Chinese sentence stays on the Chinese page; the English page shows its own line.
@Test func aRefusalSpeaksThePagesLanguage() {
    #expect(L04ServerLine.copy("已有进行中的目标").zh == "已有进行中的目标")
    #expect(L04ServerLine.copy("已有进行中的目标").en == "Not accepted")
    #expect(L04ServerLine.copy("Dates are invalid").en == "Dates are invalid")
    #expect(L04ServerLine.copy(" ").zh == "未通过")
}

/// allin3-02: a read that still runs for the account before is never the answer for the next one.
@MainActor @Test func goalsReadIsNotSharedBetweenAccounts() async {
    let reads = L04GoalsRead()
    let seen = GoalsReadLog()
    let first = Task { @MainActor in
        await reads.value(account: 1) {
            seen.asked += 1
            try? await Task.sleep(for: .milliseconds(80))
            return .failed(message: "before")
        }
    }
    while seen.asked == 0 { await Task.yield() }
    let next = await reads.value(account: 2) {
        seen.asked += 1
        return .empty
    }
    _ = await first.value
    #expect(seen.asked == 2)
    if case .empty = next {} else { Issue.record("the next account got the answer of the one before") }
}

/// allin3-02: every roam tool reads again when the signed-in account changes.
@Test func theToolsReadAgainWhenTheAccountChanges() throws {
    let pages = [("struct MonthlyPage", "struct GoalsPage"), ("struct GoalsPage", "struct AnniversaryPage"),
                 ("struct AnniversaryPage", "struct ExportPage"), ("struct ExportPage", "private func readLabel(")]
    for (start, end) in pages {
        let page = try l04Source("ToolsPages.swift", from: start, to: end)
        #expect(page.contains("private var accountEpoch: Int { liveData?.l04AccountEpoch ?? 0 }"))
        #expect(page.contains(".onChange(of: accountEpoch)") || page.contains("-\\(accountEpoch)\")"))
    }
}

/// 探索目标: the form opened during the first read stays open, over the player's own goals and never the prototype's.
@Test func goalsFormStaysWhileTheListIsRead() throws {
    let page = try l04Source("ToolsPages.swift", from: "struct GoalsPage", to: "struct AnniversaryPage")
    #expect(page.contains("if live { _goals = State(initialValue: []) }"))
    #expect(page.contains("let editing = mode == \"creating\""))
    #expect(page.contains("if !editing { mode = data.l04GoalPending ? \"pending\" : \"normal\" }"))
    #expect(page.contains("if !editing { mode = data.l04GoalPending ? \"pending\" : \"empty\" }"))
    #expect(page.contains("guard listed.isEmpty, liveData == nil || liveGoals != nil else { return false }"))
}

/// 探索目标: the open form outlives an expired sign-in; two known, different names are two people.
@Test func goalFormBelongsToOnePerson() {
    #expect(L04GoalForm.sameOwner("阿柚", "阿柚"))
    #expect(L04GoalForm.sameOwner("阿柚", "林深") == false)
    #expect(L04GoalForm.sameOwner("阿柚", nil))
    #expect(L04GoalForm.sameOwner("", "林深"))
    #expect(L04GoalForm.sameOwner(nil, "林深"))
}

/// 探索目标: 取消此目标 and 以原操作重试 send once, and a goal that left the list never makes another one the target.
@Test func goalWritesAreSentOnce() throws {
    let page = try l04Source("ToolsPages.swift", from: "struct GoalsPage", to: "struct AnniversaryPage")
    #expect(page.contains("if let selectedGoalID { return goals.first(where: { $0.id == selectedGoalID }) }"))
    #expect(page.contains("guard let goal = selectedGoal, cancelling == false else { return }"))
    #expect(page.contains("guard retrying == false else { return }"))
    #expect(page.contains("L04SpinButton(title: L04Copy.retryOriginal, loading: retrying)"))
    let button = try l04Source("ToolsPages.swift", from: "struct L04SpinButton", to: "private struct L04SheetCloseKey")
    #expect(button.contains("guard waits == false, enabled else { return }"))
    #expect(button.contains("if CheinData.samplesAllowed { session.succeed() }"))
}

/// 探索目标: a date picked by hand turns the 本周 / 本月 / 30 天 chip off.
@Test func goalPeriodChipFollowsTheDates() throws {
    let sheet = try l04Source("ToolsPages.swift", from: "private var goalDateLayer", to: "private func detail(")
    #expect(sheet.contains("period = -1"))
}

/// 导出: signed in from the page's own 登录, the page leaves the signed-out state.
@Test func exportOpensAfterSignIn() throws {
    let setUp = try l04Source("ToolsPages.swift", from: "private func setUpLive()", to: "private func apply(")
    #expect(setUp.contains("} else if mode == \"signed-out\" {"))
}

/// 导出: one 准备导出 at a time, and the range cannot change under the request.
@Test func exportPreparesOnce() throws {
    let page = try l04Source("ToolsPages.swift", from: "struct ExportPage", to: "enum L04ExportFlow")
    let prepare = try l04Source("ToolsPages.swift", from: "private func prepareLive(", to: "private var percent: Int")
    #expect(prepare.contains("guard preparing == false, choosing else { return }"))
    #expect(prepare.contains("preparing = true"))
    #expect(prepare.contains("preparing = false"))
    #expect(page.components(separatedBy: ".disabled(preparing)").count == 3)
    #expect(page.contains("loading: preparing)"))
}

/// 导出 that fails half way keeps what was read (继续读取); a failed prepare is asked again by 重试.
@Test func exportFailingHalfWayCanGoOn() throws {
    #expect(L04ExportFlow.afterFailure("reading", total: 40) == "incomplete")
    #expect(L04ExportFlow.afterFailure("reading", total: nil) == "error")
    #expect(L04ExportFlow.afterFailure("reading", total: 0) == "error")
    #expect(L04ExportFlow.afterFailure("normal", total: 40) == "error")
    let page = try l04Source("ToolsPages.swift", from: "struct ExportPage", to: "enum L04ExportFlow")
    #expect(page.contains("if let data = liveData { prepareLive(data) } else { mode = \"normal\" }"))
    #expect(page.contains("partRead ?? Task { @MainActor in await data.l04ReadExport() }"))
}

/// 导出: a page shown again while a part is read waits for that part; the answer is dropped only with a new 准备导出.
@Test func exportReadsEachPartOnce() throws {
    let read = try l04Source("ToolsPages.swift", from: "private func readForward()", to: "private func readLabel(")
    let left = try #require(read.range(of: "if Task.isCancelled { return }"))
    let taken = try #require(read.range(of: "partRead = nil"))
    #expect(left.lowerBound < taken.lowerBound)
    #expect(read.components(separatedBy: "l04ReadExport()").count == 2)
    let prepare = try l04Source("ToolsPages.swift", from: "private func prepareLive(", to: "private var percent: Int")
    #expect(prepare.contains("partRead = nil"))
}

/// 月度回顾: a next page that answers after another month or kind was chosen neither ends nor fails the list now shown.
@Test func monthlyDropsAPageOfTheOtherList() throws {
    let more = try l04Source("ToolsPages.swift", from: "private func loadMoreLive(", to: "private var monthBar: some View")
    let fence = try #require(more.range(of: "guard liveMonth == key, kind == recapKind.rawValue, liveRecap?.nextBeforeID == before else { return }"))
    let answer = try #require(more.range(of: "switch result {"))
    #expect(fence.lowerBound < answer.lowerBound)
}

/// 探索目标: + and a card further down a long list bring the form and the open goal, which stand at the top, into sight.
@Test func goalsGoToWhatWasOpened() throws {
    let page = try l04Source("ToolsPages.swift", from: "struct GoalsPage", to: "struct AnniversaryPage")
    #expect(page.contains(".modifier(L04ScrollTop(opened: opened))"))
    #expect(page.contains(".id(L04ScrollTop.anchor)"))
    #expect(page.contains("proxy.scrollTo(Self.anchor, anchor: .top)"))
}

/// 探索目标: the target goes from 1 to 100, as in the approved HTML.
@Test func goalTargetGoesToOneHundred() {
    #expect(L04GoalTarget.step(99, by: 1) == 100)
    #expect(L04GoalTarget.step(100, by: 1) == 100)
    #expect(L04GoalTarget.step(1, by: -1) == 1)
}

/// 那年今日: back from a route the memories read so far stay; only signed out, 换一天 or a refresh reads again.
@Test func anniversaryKeepsItsListOnReturn() throws {
    let page = try l04Source("ToolsPages.swift", from: "struct AnniversaryPage", to: "struct ExportPage")
    #expect(page.contains("if shownTick == liveTick, mode == \"normal\", liveData?.l04SignedIn == true { return }"))
    #expect(page.contains("shownTick = liveTick"))
}

/// The date wheels: the chosen row lies in the middle at every text size, and at normal size nothing moved.
@Test func chosenDateLiesInTheMiddleOfTheWheels() {
    #expect(L04WheelBand.pad(row: 36) == 90)
    for row: CGFloat in [36, 48, 64, 80] {
        #expect(L04WheelBand.pad(row: row) * 2 + row == L04WheelBand.height)
    }
}
