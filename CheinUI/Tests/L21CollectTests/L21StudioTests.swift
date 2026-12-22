import CoreGraphics
import Foundation
import Testing
@testable import L21Collect

// sc-make (L21Studio): the rules the page must keep, checked against the server's own rules
// (chengyin CollectiblePolicy.java, branch feature/collectible-items).

private let shanghai = TimeZone(identifier: "Asia/Shanghai")!
private let losAngeles = TimeZone(identifier: "America/Los_Angeles")!

private func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

// MARK: text limits, counted the way the server counts

@Test func textIsTrimmedAndSpacesCollapsedLikeJava() {
    #expect(L21StudioText.normalized("  河畔\t\t铜壶 \n ") == "河畔 铜壶")
    // Java's \s is ASCII only: the ideographic space stays and counts.
    #expect(L21StudioText.normalized("河畔\u{3000}铜壶") == "河畔\u{3000}铜壶")
    #expect(L21StudioText.count("河畔\u{3000}铜壶") == 5)
}

@Test func countIsCodePointsNotCharacters() {
    // One emoji with a skin tone = one Character, two code points (the server counts two).
    #expect("👍🏽".count == 1)
    #expect(L21StudioText.count("👍🏽") == 2)
    #expect(L21StudioText.count(String(repeating: "壶", count: 20)) == 20)
}

@Test func typingStopsAtTheLimit() {
    let long = String(repeating: "壶", count: 25)
    #expect(L21StudioText.count(L21StudioText.clipped(long, limit: L21StudioText.nameLimit)) == 20)
    // Spaces the server collapses do not use up the limit.
    let spaced = String(repeating: "壶", count: 18) + "    " + "壶"
    #expect(L21StudioText.clipped(spaced, limit: 20) == spaced)
    #expect(L21StudioText.count(L21StudioText.clipped(String(repeating: "a", count: 130), limit: L21StudioText.storyLimit)) == 120)
}

@Test func theCountShowsOnlyNearTheLimit() {
    #expect(L21StudioText.remaining(String(repeating: "壶", count: 16), limit: L21StudioText.nameLimit) == nil)
    #expect(L21StudioText.remaining(String(repeating: "壶", count: 17), limit: L21StudioText.nameLimit) == 3)
    #expect(L21StudioText.remaining(String(repeating: "壶", count: 90), limit: L21StudioText.storyLimit) == nil)
    #expect(L21StudioText.remaining(String(repeating: "壶", count: 100), limit: L21StudioText.storyLimit) == 20)
    #expect(L21StudioText.remaining(String(repeating: "壶", count: 40), limit: L21StudioText.hintLimit) == 0)
}

@Test func thePriceRuleMatchesTheServerPattern() {
    #expect(L21StudioText.looksPromotional("今天 8 折"))
    #expect(L21StudioText.looksPromotional("¥39 一杯"))
    #expect(L21StudioText.looksPromotional("第二杯半价，满减优惠"))
    #expect(L21StudioText.looksPromotional("20% OFF this week"))
    #expect(L21StudioText.looksPromotional("Use the COUPON"))
    #expect(!L21StudioText.looksPromotional("老板从苏州河边的旧货摊淘来，每天第一壶都用它。"))
    #expect(!L21StudioText.looksPromotional("1998 年开张"))
    // Java's \d is ASCII: full-width digits do not count as a price.
    #expect(!L21StudioText.looksPromotional("８折纸"))
}

@Test func theSentenceTheServerSentBackIsMarked() {
    let story = "老板从苏州河边的旧货摊淘来。今天 8 折！每天第一壶都用它。"
    let marks = L21StudioText.flagged(story).map { String(story[$0]) }
    #expect(marks == ["今天 8 折！"])
    #expect(L21StudioText.sentences("没有句号").map { String("没有句号"[$0]) } == ["没有句号"])
}

// MARK: dates and hours

@Test func theseDaysCountBothEndsAndStopAt120() {
    let start = L21StudioDay(year: 2027, month: 1, day: 1)
    var when = L21StudioWhen(kind: .days, from: start, to: start.adding(days: 119))
    let now = date("2026-12-22T00:00:00Z")
    #expect(when.dayCount == 120)
    #expect(when.issue(now: now, zone: shanghai) == nil)
    when.to = start.adding(days: 120)
    #expect(when.issue(now: now, zone: shanghai) == .tooLong)
    when.to = start
    #expect(when.dayCount == 1)
    #expect(when.issue(now: now, zone: shanghai) == nil)
    when.to = start.adding(days: -1)
    #expect(when.issue(now: now, zone: shanghai) == .endBeforeStart)
}

@Test func theWindowIsShopLocalMidnightToMidnight() {
    let day = L21StudioDay(year: 2027, month: 1, day: 20)
    let when = L21StudioWhen(kind: .days, from: day, to: L21StudioDay(year: 2027, month: 2, day: 12))
    let window = when.window(in: shanghai)
    #expect(window?.start == date("2027-01-19T16:00:00Z"))
    #expect(window?.end == date("2027-02-12T16:00:00Z"))
}

@Test func aWindowOverDaylightSavingIsCheckedInSeconds() {
    // 120 calendar days across the spring change in Los Angeles are one hour short of 120 × 24 h: fine.
    let from = L21StudioDay(year: 2027, month: 1, day: 1)
    let ok = L21StudioWhen(kind: .days, from: from, to: from.adding(days: 119))
    #expect(ok.issue(now: date("2026-12-22T00:00:00Z"), zone: losAngeles) == nil)
    // Across the autumn change they are one hour long: the server would refuse it.
    let autumn = L21StudioDay(year: 2027, month: 9, day: 1)
    let long = L21StudioWhen(kind: .days, from: autumn, to: autumn.adding(days: 119))
    #expect(long.issue(now: date("2026-12-22T00:00:00Z"), zone: losAngeles) == .tooLong)
}

@Test func daysThatAreOverCannotBeSent() {
    let day = L21StudioDay(year: 2026, month: 12, day: 1)
    let when = L21StudioWhen(kind: .days, from: day, to: day.adding(days: 3))
    #expect(when.issue(now: date("2026-12-22T00:00:00Z"), zone: shanghai) == .over)
}

@Test func hoursMayPassMidnightButNotBeEqual() {
    let day = L21StudioDay(year: 2027, month: 1, day: 1)
    var when = L21StudioWhen(kind: .hours, from: day, to: day, fromHour: 23, toHour: 2)
    #expect(when.passesMidnight)
    #expect(when.fromMinute == 1380)
    #expect(when.toMinute == 120)
    #expect(when.issue(now: Date(), zone: shanghai) == nil)
    #expect(L21StudioHours.label(from: 23, to: 2, english: false) == "23:00 到 次日 2:00")
    #expect(L21StudioHours.label(from: 20, to: 24, english: false) == "20:00 到 24:00")
    when.fromHour = 20; when.toHour = 24
    #expect(!when.passesMidnight)
    #expect(when.toMinute == 1440)
    when.fromHour = 5; when.toHour = 5
    #expect(when.issue(now: Date(), zone: shanghai) == .sameHour)
    when.toHour = 6
    when.hint = String(repeating: "提", count: 41)
    #expect(when.issue(now: Date(), zone: shanghai) == .hintTooLong)
}

@Test func whenMapsToTheServersRarity() {
    let day = L21StudioDay(year: 2027, month: 1, day: 1)
    #expect(L21StudioWhen(kind: .always, from: day, to: day).rarity == "COMMON")
    #expect(L21StudioWhen(kind: .days, from: day, to: day).rarity == "LIMITED")
    #expect(L21StudioWhen(kind: .hours, from: day, to: day).rarity == "HIDDEN")
}

// MARK: what may be sent

private let shop = L21StudioShop(id: "5", name: "河畔咖啡", timeZone: "Asia/Shanghai", cityName: "上海", districtName: "静安",
                                 lat: 31.2421, lng: 121.4605, coordSystem: "WGS84", radiusM: 100)

private func filledDraft() -> L21StudioDraft {
    var draft = L21StudioDraft(today: L21StudioDay(year: 2026, month: 12, day: 22))
    draft.name = "  河畔铜壶 "
    draft.story = "老板从苏州河边的旧货摊淘来，\n每天第一壶都用它。"
    draft.model = L21StudioModelFile(relativePath: "a/model.usdz", displayName: "河畔铜壶", bytes: 8_000_000, origin: .scan)
    draft.when = L21StudioWhen(kind: .hours, from: draft.when.from, to: draft.when.to, fromHour: 20, toHour: 24, hint: " 晚上 8 点以后 ")
    return draft
}

@Test func sendingNeedsANameAStoryAModelAndAShop() {
    let now = date("2026-12-22T04:00:00Z")
    var draft = L21StudioDraft(today: L21StudioDay(year: 2026, month: 12, day: 22))
    #expect(draft.missing(now: now, zone: shanghai, hasShop: true) == [.name, .story, .model])
    draft = filledDraft()
    #expect(draft.missing(now: now, zone: shanghai, hasShop: true).isEmpty)
    #expect(draft.missing(now: now, zone: shanghai, hasShop: false) == [.shop])
    draft.story = "   "
    #expect(draft.missing(now: now, zone: shanghai, hasShop: true) == [.story])
    // Typing is not cut while a word is composed; text over the limit only blocks sending until the field is left.
    draft.story = String(repeating: "壶", count: 121)
    #expect(draft.missing(now: now, zone: shanghai, hasShop: true) == [.tooLong])
    #expect(L21StudioText.remaining(draft.story, limit: L21StudioText.storyLimit) == -1)
}

@Test func theBodyCarriesNormalizedTextAndNoPictures() {
    var draft = filledDraft()
    _ = draft.beginAttempt()
    draft.modelAssetID = 100
    draft.thumbnailAssetID = 101
    let body = L21StudioBody.make(draft, shop: shop, now: date("2026-12-22T04:00:00Z"))
    #expect(body?.name == "河畔铜壶")
    #expect(body?.story == "老板从苏州河边的旧货摊淘来， 每天第一壶都用它。")
    #expect(body?.rarity == "HIDDEN")
    #expect(body?.fromMinute == 1200)
    #expect(body?.toMinute == 1440)
    #expect(body?.hiddenHint == "晚上 8 点以后")
    #expect(body?.windowStart == nil)
    #expect(body?.modelAssetID == 100)
    #expect(body?.thumbnailAssetID == 101)
    #expect(body?.requestID == draft.pendingRequestID)
    #expect(body?.version == nil)
    #expect(L21StudioBody.make(draft, shop: nil, now: Date()) == nil)
}

@Test func onlyAModelWithinTheLimitMayGoUp() {
    #expect(L21StudioFiles.checkModel(name: "kettle.usdz", bytes: 8_000_000) == .fine)
    #expect(L21StudioFiles.checkModel(name: "kettle.GLB", bytes: 10 * 1024 * 1024) == .fine)
    #expect(L21StudioFiles.checkModel(name: "kettle.usdz", bytes: 10 * 1024 * 1024 + 1) == .tooLarge(bytes: 10 * 1024 * 1024 + 1))
    // Capture pictures are never a model.
    #expect(L21StudioFiles.checkModel(name: "IMG_0001.HEIC", bytes: 3_000_000) == .wrongType)
    #expect(L21StudioFiles.checkModel(name: "kettle.obj", bytes: 1_000) == .wrongType)
}

@Test func freeSpaceIsCheckedBeforeScanning() {
    #expect(!L21StudioFiles.hasRoomForCapture(free: 500 * 1024 * 1024))
    #expect(L21StudioFiles.hasRoomForCapture(free: 3 * 1024 * 1024 * 1024))
}

// MARK: one request id per attempt

@Test func oneRequestIDPerAttempt() {
    var draft = filledDraft()
    let first = draft.beginAttempt()
    #expect(L21StudioRequestID.isValid(first))
    // No answer (network): the same attempt goes again with the same id.
    draft.ended(.offline)
    #expect(draft.beginAttempt() == first)
    // Refused for good (nothing was created): the next attempt is a new one.
    draft.ended(.textRejected("…"))
    let second = draft.beginAttempt()
    #expect(second != first)
    // Landed: the item exists; later writes are updates with the version, no request id.
    draft.landed(itemID: 42, version: 0)
    #expect(draft.pendingRequestID == nil)
    let body = L21StudioBody.make(draft, shop: shop, now: date("2026-12-22T04:00:00Z"))
    #expect(body?.requestID == nil)
    #expect(body?.itemID == 42)
    #expect(body?.version == 0)
}

@Test func requestIDsFollowTheServerShape() {
    #expect(L21StudioRequestID.isValid("6f1c2d9e-make-001"))
    #expect(!L21StudioRequestID.isValid("short"))
    #expect(!L21StudioRequestID.isValid("has space in it"))
    #expect(!L21StudioRequestID.isValid(String(repeating: "a", count: 65)))
}

// MARK: each status to its page; nothing before the review

@Test func eachStatusOpensItsPage() {
    #expect(L21StudioStatus.draft.page == "details")
    #expect(L21StudioStatus.review.page == "submitted")
    #expect(L21StudioStatus.live.page == "counter")
    #expect(L21StudioStatus.paused.page == "paused")
    #expect(L21StudioStatus.rejected.page == "rejected")
    #expect(L21StudioStatus.retired.page == "retired")
    let pages = Set(L21StudioStatus.allCases.map(\.page))
    let declared = Set(L21Collect.pages.first { $0.id == "sc-make" }?.states ?? [])
    #expect(pages.isSubset(of: declared.union(["counter", "paused", "retired"])))
}

@Test func noCodeOrNumberBeforeTheReview() {
    for status in [L21StudioStatus.draft, .review, .rejected] {
        #expect(!status.showsCode)
        #expect(!status.showsNumbers)
    }
    #expect(L21StudioStatus.live.showsCode)
    #expect(L21StudioStatus.paused.showsCode)
    #expect(!L21StudioStatus.retired.showsCode)
    #expect(L21StudioStatus.retired.showsNumbers)
}

@Test func failuresOpenTheirPages() {
    #expect(L21StudioFailure.from(code: 404, errorCode: "COLLECTIBLE_DISABLED", message: "").page == "not-open")
    #expect(L21StudioFailure.from(code: 401, errorCode: "COLLECTIBLE_LOGIN_REQUIRED", message: "").page == "signed-out")
    #expect(L21StudioFailure.from(code: 403, errorCode: nil, message: "无权限").page == "no-permission")
    #expect(L21StudioFailure.from(code: 422, errorCode: "COLLECTIBLE_TEXT_REJECTED", message: "不带价格").page == "f-error")
    #expect(L21StudioFailure.from(code: 409, errorCode: "COLLECTIBLE_VERSION_CONFLICT", message: "") == .versionConflict)
    #expect(L21StudioFailure.from(code: 409, errorCode: "COLLECTIBLE_LIMIT_REACHED", message: "").page == "limit")
    #expect(!L21StudioFailure.offline.refusedForGood)
    #expect(L21StudioFailure.limitReached.refusedForGood)
}

// MARK: the draft survives a restart

@Test func theDraftSurvivesARestart() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    var draft = filledDraft()
    _ = draft.beginAttempt()
    let key = L21StudioDraftStore.key(account: "a1", shop: "5")
    L21StudioDraftStore(directory: folder).save(draft, key: key)
    // A new store on the same folder = the app after a restart.
    let read = L21StudioDraftStore(directory: folder).load(key)
    #expect(read == draft)
    #expect(read?.pendingRequestID == draft.pendingRequestID)
    L21StudioDraftStore(directory: folder).clear(key)
    #expect(L21StudioDraftStore(directory: folder).load(key) == nil)
}

@Test func filesStayInsideTheirFolder() {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-root-" + UUID().uuidString, isDirectory: true)
    defer { L21StudioFiles.removeAll(in: root) }
    let session = L21StudioFiles.newSession(in: root)
    #expect(FileManager.default.fileExists(atPath: session.appendingPathComponent("Images").path))
    let model = session.appendingPathComponent("model.usdz")
    let relative = L21StudioFiles.relativePath(of: model, in: root)
    #expect(L21StudioFiles.url(for: relative, in: root).standardizedFileURL == model.standardizedFileURL)
    L21StudioFiles.removeAll(in: root)
    #expect(!FileManager.default.fileExists(atPath: session.path))
}

// MARK: the marked field is the one that has the price

@MainActor @Test func onlyTheFieldWithThePriceIsMarked() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-mark-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let flow = L21StudioFlow(initial: "details", source: L21StudioNotOpen(), store: L21StudioDraftStore(directory: folder), canScan: false)
    flow.draft.name = "河畔铜壶 8折"
    flow.draft.story = "老板从苏州河边的旧货摊淘来。"
    flow.markFields()
    #expect(flow.flaggedFields == [.name])
    #expect(flow.flagged(.story).isEmpty)
    #expect(flow.hasMarks)
    // Edited away: the mark goes.
    flow.draft.name = "河畔铜壶"
    flow.clearTextFlag()
    #expect(flow.flaggedFields.isEmpty)
    #expect(!flow.hasMarks)
    // A hint counts only while 这几点 is chosen.
    flow.draft.when.hint = "满减"
    flow.markFields()
    #expect(flow.flaggedFields.isEmpty)
    flow.draft.when.kind = .hours
    flow.markFields()
    #expect(flow.flaggedFields == [.hint])
}

@MainActor @Test func textOverTheLimitIsKeptAndOnlyBlocksSending() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-long-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let flow = L21StudioFlow(initial: "details", source: L21StudioNotOpen(), store: L21StudioDraftStore(directory: folder), canScan: false,
                             builder: L21StudioBuilder())
    // 200 characters pasted: all of them stay; nothing cuts them when the field is left.
    let pasted = String(repeating: "壶", count: 200)
    flow.draft.story = pasted
    #expect(flow.draft.story == pasted)
    #expect(flow.missing.contains(.tooLong))
    #expect(!flow.canSend)
    #expect(L21StudioText.remaining(flow.draft.story, limit: L21StudioText.storyLimit) == -80)
}

// MARK: the sample follows the server (DEBUG only)

#if DEBUG
@MainActor @Test func theSampleRefusesAPriceAndReturnsTheSameDraftForTheSameRequest() async {
    let sample = L21StudioSample()
    var draft = filledDraft()
    _ = draft.beginAttempt()
    var body = L21StudioBody.make(draft, shop: shop, now: date("2026-12-22T04:00:00Z"))!
    guard case .done(let first) = await sample.create(body) else { Issue.record("create failed"); return }
    guard case .done(let again) = await sample.create(body) else { Issue.record("repeat failed"); return }
    #expect(first.id == again.id)
    #expect(first.shopCode == nil)
    body.requestID = L21StudioRequestID.make()
    body.story = "今天 8 折。"
    guard case .failed(let failure) = await sample.create(body) else { Issue.record("price accepted"); return }
    #expect(failure.page == "f-error")
}

@MainActor @Test func aStaleVersionIsAConflict() async {
    let sample = L21StudioSample()
    sample.items = [L21StudioSample.item(.live)]
    guard case .failed(let failure) = await sample.pause(itemID: 42, version: 1) else { Issue.record("stale write accepted"); return }
    #expect(failure == .versionConflict)
    guard case .done(let paused) = await sample.pause(itemID: 42, version: 5) else { Issue.record("pause failed"); return }
    #expect(paused.status == .paused)
    #expect(paused.version == 6)
}
#endif

// MARK: review 788 · 1 · sent back keeps the shop's work

private func sentBack(modelReview: String = "APPROVED", thumbnailReview: String = "APPROVED") -> L21StudioItem {
    L21StudioItem(id: 42, status: .rejected, version: 7, name: "河畔铜壶", story: "老板从苏州河边的旧货摊淘来。",
                  rarity: "HIDDEN", fromMinute: 1200, toMinute: 1440, hiddenHint: "晚上 8 点以后",
                  reviewReason: "故事里有优惠信息", modelAssetID: 100, modelReview: modelReview,
                  thumbnailAssetID: 101, thumbnailReview: thumbnailReview)
}

@Test func aSentBackItemBringsBackModelPictureAndTime() {
    var draft = L21StudioDraft(today: L21StudioDay(year: 2026, month: 12, day: 22))
    let redo = draft.take(sentBack(), zone: shanghai, today: L21StudioDay(year: 2026, month: 12, day: 22))
    #expect(redo.isEmpty)
    #expect(draft.itemID == 42)
    #expect(draft.version == 7)
    #expect(draft.modelAssetID == 100)
    #expect(draft.thumbnailAssetID == 101)
    #expect(draft.when.kind == .hours)
    #expect(draft.when.fromHour == 20)
    #expect(draft.when.toHour == 24)
    #expect(draft.when.hint == "晚上 8 点以后")
    // Nothing has to be made again: one sentence can be changed and sent.
    #expect(draft.missing(now: date("2026-12-22T04:00:00Z"), zone: shanghai, hasShop: true).isEmpty)
}

@Test func aRefusedFileHasToBeMadeAgain() {
    var draft = L21StudioDraft(today: L21StudioDay(year: 2026, month: 12, day: 22))
    #expect(draft.take(sentBack(modelReview: "REJECTED"), zone: shanghai, today: draft.when.from) == [.model])
    #expect(draft.modelAssetID == nil)
    #expect(draft.missing(now: date("2026-12-22T04:00:00Z"), zone: shanghai, hasShop: true) == [.model])
    var other = L21StudioDraft(today: L21StudioDay(year: 2026, month: 12, day: 22))
    #expect(other.take(sentBack(thumbnailReview: "REJECTED"), zone: shanghai, today: other.when.from) == [.picture])
    #expect(other.modelAssetID == 100)
    #expect(other.thumbnailAssetID == nil)
    #expect(other.missing(now: date("2026-12-22T04:00:00Z"), zone: shanghai, hasShop: true) == [.model])
}

@Test func aLimitedWindowComesBackAsTheSameDays() {
    let when = L21StudioWhen.taken(rarity: "LIMITED", windowStart: date("2027-01-19T16:00:00Z"), windowEnd: date("2027-02-12T16:00:00Z"),
                                   fromMinute: nil, toMinute: nil, hint: "", zone: shanghai, today: L21StudioDay(year: 2026, month: 12, day: 22))
    #expect(when.kind == .days)
    #expect(when.from == L21StudioDay(year: 2027, month: 1, day: 20))
    #expect(when.to == L21StudioDay(year: 2027, month: 2, day: 12))
    #expect(L21StudioWhen.taken(rarity: "COMMON", windowStart: nil, windowEnd: nil, fromMinute: nil, toMinute: nil, hint: "",
                                zone: shanghai, today: when.from).kind == .always)
}

// MARK: review 788 · 2 · a model built while the shop was away is still there

#if DEBUG
@MainActor @Test func aModelBuiltWhileAwayOpensItsPreview() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-built-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let builder = L21StudioBuilder()
    builder.setForTests(.done(L21StudioFiles.root.appendingPathComponent("scan-1/model.usdz")), key: "a1-5")
    let flow = L21StudioFlow(initial: "normal", source: L21StudioNotOpen(), store: L21StudioDraftStore(directory: folder), canScan: true, builder: builder)
    flow.open(key: "a1-5")
    #expect(flow.startPage == "preview")
    #expect(flow.candidate?.relativePath == "scan-1/model.usdz")
    #expect(flow.draft.model == nil)
    builder.setForTests(.failed, key: "a1-5")
    #expect(flow.startPage == "process-error")
    builder.setForTests(.building, key: "a1-5")
    #expect(flow.startPage == "processing")
    builder.setForTests(.idle)
    #expect(flow.startPage == "intro")
}
#endif

// MARK: review 788 · 3 · scanning again keeps the good model until 用这个

@MainActor @Test func theOldModelStaysUntilTheNewOneIsChosen() throws {
    let store = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-keep-" + UUID().uuidString, isDirectory: true)
    let oldFolder = L21StudioFiles.newSession()
    let newFolder = L21StudioFiles.newSession()
    defer { try? FileManager.default.removeItem(at: store); try? FileManager.default.removeItem(at: oldFolder); try? FileManager.default.removeItem(at: newFolder) }
    let oldURL = oldFolder.appendingPathComponent("model.usdz"); try Data([1]).write(to: oldURL)
    let newURL = newFolder.appendingPathComponent("model.usdz"); try Data([2]).write(to: newURL)
    let flow = L21StudioFlow(initial: "details", source: L21StudioNotOpen(), store: L21StudioDraftStore(directory: store), canScan: true, builder: L21StudioBuilder())
    flow.use(model: L21StudioModelFile(relativePath: L21StudioFiles.relativePath(of: oldURL), displayName: "old", bytes: 1, origin: .scan))
    // A new scan that is thrown away: the old model is untouched.
    flow.candidate = L21StudioModelFile(relativePath: L21StudioFiles.relativePath(of: newURL), displayName: "new", bytes: 1, origin: .scan)
    flow.dropCandidate()
    #expect(FileManager.default.fileExists(atPath: oldURL.path))
    #expect(!FileManager.default.fileExists(atPath: newURL.path))
    #expect(flow.draft.model?.displayName == "old")
    // A new one chosen with 用这个: only now does the old one go.
    try FileManager.default.createDirectory(at: newFolder, withIntermediateDirectories: true)
    try Data([2]).write(to: newURL)
    flow.candidate = L21StudioModelFile(relativePath: L21StudioFiles.relativePath(of: newURL), displayName: "new", bytes: 1, origin: .scan)
    flow.useCandidate()
    #expect(flow.draft.model?.displayName == "new")
    #expect(!FileManager.default.fileExists(atPath: oldURL.path))
    #expect(FileManager.default.fileExists(atPath: newURL.path))
}

// MARK: review 788 · 4 · an old answer cannot win

@Test func aRepeatedRequestAfterAnEditNeedsAnUpdate() {
    let now = date("2026-12-22T04:00:00Z")
    var draft = filledDraft()
    draft.modelAssetID = 100
    draft.thumbnailAssetID = 101
    _ = draft.beginAttempt()
    let first = L21StudioBody.make(draft, shop: shop, now: now)!
    draft.noteSent(first)
    // The answer is lost; the shop changes a sentence; the attempt goes again with the same id.
    draft.ended(.offline)
    draft.story = "老板从苏州河边的旧货摊淘来。"
    #expect(draft.beginAttempt() == first.requestID)
    let second = L21StudioBody.make(draft, shop: shop, now: now)!
    draft.noteSent(second)
    #expect(second.requestID == first.requestID)
    #expect(draft.needsUpdate(after: second))
    // Unchanged text: the first draft is the right one.
    #expect(!draft.needsUpdate(after: first))
    draft.landed(itemID: 42, version: 0)
    #expect(draft.pendingFingerprint == nil)
}

#if DEBUG
@MainActor @Test func theSubmittedTextIsTheLatestAfterALostAnswer() async {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-stale-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let sample = L21StudioSample()
    let flow = L21StudioFlow(initial: "details", source: sample, store: L21StudioDraftStore(directory: folder), canScan: false,
                             builder: L21StudioBuilder(), now: { date("2026-12-22T04:00:00Z") })
    await flow.load(routeByServer: false)
    var draft = filledDraft()
    draft.model = nil
    draft.modelAssetID = 100
    draft.thumbnailAssetID = 101
    // The first attempt reached the server, but its answer never came back.
    _ = draft.beginAttempt()
    let first = L21StudioBody.make(draft, shop: L21StudioSample.shop, now: date("2026-12-22T04:00:00Z"))!
    draft.noteSent(first)
    _ = await sample.create(first)
    draft.ended(.offline)
    draft.story = "老板从苏州河边的旧货摊淘来。"
    flow.draft = draft
    await flow.send { nil }
    #expect(sample.items.first?.story == "老板从苏州河边的旧货摊淘来。")
    #expect(sample.items.first?.status == .review)
}
#endif


// MARK: review 788 · 5 · one draft per account and shop

@Test func anotherAccountOrShopNeverSeesTheDraft() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-owner-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let store = L21StudioDraftStore(directory: folder)
    var draft = filledDraft()
    draft.itemID = 42
    store.save(draft, key: L21StudioDraftStore.key(account: "a1", shop: "5"))
    #expect(store.load(L21StudioDraftStore.key(account: "a1", shop: "5"))?.itemID == 42)
    #expect(store.load(L21StudioDraftStore.key(account: "a2", shop: "5")) == nil)
    #expect(store.load(L21StudioDraftStore.key(account: "a1", shop: "6")) == nil)
    // No path tricks from an id.
    #expect(!L21StudioDraftStore.key(account: "../x", shop: "5").contains("/"))
}

#if DEBUG
@MainActor @Test func nothingIsShownBeforeAccountAndShopAreKnown() async {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-before-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let store = L21StudioDraftStore(directory: folder)
    var other = filledDraft()
    other.name = "别人的壶"
    store.save(other, key: L21StudioDraftStore.key(account: "a1", shop: "5"))
    // Signed out: no draft, the signed-out page.
    let out = L21StudioFlow(initial: "normal", source: L21StudioSample(), store: store, canScan: false, builder: L21StudioBuilder(), account: { nil })
    #expect(out.draft.name.isEmpty)
    await out.load(routeByServer: true)
    #expect(out.state == "signed-out")
    #expect(out.draft.name.isEmpty)
    // Another account of the same shop: an empty draft of its own.
    let second = L21StudioFlow(initial: "normal", source: L21StudioSample(), store: store, canScan: false, builder: L21StudioBuilder(), account: { "a2" })
    await second.load(routeByServer: true)
    #expect(second.draft.name.isEmpty)
    // The owner of the draft gets it back.
    let first = L21StudioFlow(initial: "normal", source: L21StudioSample(), store: store, canScan: false, builder: L21StudioBuilder(), account: { "a1" })
    await first.load(routeByServer: true)
    #expect(first.draft.name == "别人的壶")
}
#endif

// MARK: review 788 · 6 · the shared card follows the code

@Test func theSharedCardIsRedrawnWhenTheCodeChanges() {
    let before = L21StudioPrint.key(face: .code("AB3C9D"), hasPicture: true, lang: .zh)
    #expect(before != L21StudioPrint.key(face: .code("XY7K2M"), hasPicture: true, lang: .zh))
    #expect(before != L21StudioPrint.key(face: .code("AB3C9D"), hasPicture: true, lang: .en))
    #expect(before == L21StudioPrint.key(face: .code("AB3C9D"), hasPicture: true, lang: .zh))
}

// MARK: review 788 · 9 · 清空 clears everything

@MainActor @Test func clearingTheDraftClearsTimeAndAssets() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-clear-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let flow = L21StudioFlow(initial: "details", source: L21StudioNotOpen(), store: L21StudioDraftStore(directory: folder), canScan: false,
                             builder: L21StudioBuilder())
    var draft = filledDraft()
    draft.model = nil
    draft.modelAssetID = 100
    draft.thumbnailAssetID = 101
    draft.itemID = 42
    draft.version = 3
    flow.draft = draft
    flow.clearDraft()
    #expect(flow.draft.name.isEmpty)
    #expect(flow.draft.story.isEmpty)
    #expect(flow.draft.when.kind == .always)
    #expect(flow.draft.modelAssetID == nil)
    #expect(flow.draft.thumbnailAssetID == nil)
    #expect(flow.draft.itemID == 42)
    #expect(flow.draft.version == 3)
    #expect(flow.message(.noPermission) == "只有店主和店长能做")
}

// MARK: review 788 (2nd) · 1 · the small picture is a PNG with a clear ground

private func picture(clearCorners: Bool, alpha: Bool) -> CGImage {
    let side = 32
    let info = alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
    let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: info)!
    context.clear(CGRect(x: 0, y: 0, width: side, height: side))
    context.setFillColor(CGColor(red: 0.8, green: 0.5, blue: 0.3, alpha: 1))
    context.fill(clearCorners ? CGRect(x: 8, y: 8, width: 16, height: 16) : CGRect(x: 0, y: 0, width: side, height: side))
    return context.makeImage()!
}

@Test func onlyAPictureWithAClearGroundIsUsed() {
    #expect(L21StudioThumbnail.isClear(picture(clearCorners: true, alpha: true)))
    // Opaque: no alpha channel, or a filled square.
    #expect(!L21StudioThumbnail.isClear(picture(clearCorners: true, alpha: false)))
    #expect(!L21StudioThumbnail.isClear(picture(clearCorners: false, alpha: true)))
}

@Test func theSmallPictureIsWrittenAsPNGWithItsAlpha() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-png-" + UUID().uuidString, isDirectory: true)
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = L21StudioThumbnail.writePNG(picture(clearCorners: true, alpha: true), to: folder.appendingPathComponent("thumbnail.png"))
    #expect(url?.pathExtension == "png")
    let read = L21StudioThumbnail.image(at: url)
    #expect(read.map(L21StudioThumbnail.isClear) == true)
}

// MARK: review 788 (2nd) · 2 · each account and shop has its own files

@Test func sendingInOneShopLeavesAnotherShopsScan() {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-files-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let shopA = L21StudioFiles.root(for: L21StudioDraftStore.key(account: "a1", shop: "5"), in: root)
    let shopB = L21StudioFiles.root(for: L21StudioDraftStore.key(account: "a1", shop: "6"), in: root)
    let scanA = L21StudioFiles.newSession(in: shopA)
    let scanB = L21StudioFiles.newSession(in: shopB)
    L21StudioFiles.removeAll(in: shopA)
    #expect(!FileManager.default.fileExists(atPath: scanA.path))
    #expect(FileManager.default.fileExists(atPath: scanB.path))
}

@Test func removingAFolderStaysInsideTheRoot() {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-prefix-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: base) }
    let root = base.appendingPathComponent("L21Studio", isDirectory: true)
    let sibling = base.appendingPathComponent("L21Studio2/x", isDirectory: true)
    try? FileManager.default.createDirectory(at: sibling, withIntermediateDirectories: true)
    // A path that only starts with the root's name is not inside it.
    L21StudioFiles.removeFolder(of: L21StudioModelFile(relativePath: "../L21Studio2/x/model.usdz", displayName: "x", bytes: 1, origin: .file), in: root)
    #expect(FileManager.default.fileExists(atPath: sibling.path))
    // The root itself is never removed this way.
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    L21StudioFiles.removeFolder(of: L21StudioModelFile(relativePath: "model.usdz", displayName: "x", bytes: 1, origin: .file), in: root)
    #expect(FileManager.default.fileExists(atPath: root.path))
}


// MARK: review 788 (2nd) · 3 · a scan belongs to the one who made it

#if DEBUG
@MainActor @Test func anotherAccountDoesNotSeeTheBuild() {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-whose-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let builder = L21StudioBuilder()
    builder.setForTests(.done(L21StudioFiles.root.appendingPathComponent("a1-5/scan/model.usdz")), key: "a1-5")
    let other = L21StudioFlow(initial: "normal", source: L21StudioNotOpen(), store: L21StudioDraftStore(directory: folder), canScan: true, builder: builder)
    other.open(key: "a2-5")
    #expect(!other.ownsBuild)
    #expect(other.myBuild == .idle)
    #expect(other.startPage == "intro")
    #expect(other.candidate == nil)
    // Throwing away or sending in the other account leaves the owner's build alone.
    other.discardBuild()
    other.giveUpFiles()
    #expect(builder.key == "a1-5")
    if case .done = builder.phase {} else { Issue.record("the owner's build was reset") }
}
#endif

// MARK: review 788 (2nd) · 4 · pictures without an owner are removed

#if DEBUG
@MainActor @Test func leftOverScansAreRemovedWhenTheDraftOpens() throws {
    let storeFolder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-left-" + UUID().uuidString, isDirectory: true)
    let key = "left" + UUID().uuidString.prefix(8) + "-5"
    let files = L21StudioFiles.root(for: key)
    defer { try? FileManager.default.removeItem(at: storeFolder); L21StudioFiles.removeAll(in: files) }
    let kept = L21StudioFiles.newSession(in: files)
    let modelURL = kept.appendingPathComponent("model.usdz")
    try Data([1]).write(to: modelURL)
    let orphan = L21StudioFiles.newSession(in: files)
    var draft = L21StudioDraft(today: L21StudioDay(year: 2026, month: 12, day: 22))
    draft.model = L21StudioModelFile(relativePath: L21StudioFiles.relativePath(of: modelURL), displayName: "kept", bytes: 1, origin: .scan)
    L21StudioDraftStore(directory: storeFolder).save(draft, key: key)
    // A running build of this key: nothing is touched.
    let builder = L21StudioBuilder()
    builder.setForTests(.building, folder: orphan, key: key)
    let busy = L21StudioFlow(initial: "normal", source: L21StudioNotOpen(), store: L21StudioDraftStore(directory: storeFolder), canScan: true, builder: builder)
    busy.open(key: key)
    #expect(FileManager.default.fileExists(atPath: orphan.path))
    // No build any more (the app was closed): the orphan goes, the draft's model stays.
    builder.setForTests(.idle)
    let later = L21StudioFlow(initial: "normal", source: L21StudioNotOpen(), store: L21StudioDraftStore(directory: storeFolder), canScan: true, builder: builder)
    later.open(key: key)
    #expect(!FileManager.default.fileExists(atPath: orphan.path))
    #expect(FileManager.default.fileExists(atPath: modelURL.path))
    #expect(later.draft.model?.displayName == "kept")
}
#endif

// MARK: server 035ce16b5 · COLLECTIBLE_THUMBNAIL_NOT_PNG

#if DEBUG
@MainActor private func oldPictureDraft(withModel: Bool) -> L21StudioDraft {
    var draft = filledDraft()
    draft.model = withModel ? L21StudioModelFile(relativePath: "x/model.usdz", displayName: "kettle", bytes: 1_000, origin: .scan) : nil
    draft.modelAssetID = 100
    draft.thumbnailAssetID = 999
    return draft
}

@MainActor @Test func anOldNonPNGPictureIsMadeAgainOnceWithoutAsking() async {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-png-send-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let sample = L21StudioSample()
    sample.nonPNGThumbnails = [999]
    let flow = L21StudioFlow(initial: "details", source: sample, store: L21StudioDraftStore(directory: folder), canScan: false,
                             builder: L21StudioBuilder(), now: { date("2026-12-22T04:00:00Z") })
    await flow.load(routeByServer: false)
    flow.draft = oldPictureDraft(withModel: true)
    var made = 0
    await flow.send { made += 1; return folder.appendingPathComponent("thumbnail.png") }
    #expect(made == 1)
    #expect(sample.items.first?.thumbnailAssetID == 101)
    #expect(sample.items.first?.status == .review)
}

@MainActor @Test func withoutTheModelThePersonIsAskedToChooseItAgain() async {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-png-none-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let sample = L21StudioSample()
    sample.nonPNGThumbnails = [999]
    let flow = L21StudioFlow(initial: "details", source: sample, store: L21StudioDraftStore(directory: folder), canScan: false,
                             builder: L21StudioBuilder(), now: { date("2026-12-22T04:00:00Z") })
    await flow.load(routeByServer: false)
    flow.draft = oldPictureDraft(withModel: false)
    await flow.send { nil }
    #expect(flow.note == "无法生成预览图，请重新选择模型")
    #expect(flow.draft.thumbnailAssetID == nil)
    #expect(sample.items.first?.status == .draft)
    #expect(L21StudioFailure.from(code: 422, errorCode: "COLLECTIBLE_THUMBNAIL_NOT_PNG", message: "") == .thumbnailNotPNG)
}
#endif

#if DEBUG
@MainActor @Test func aGLBWithoutAPreviewAsksForAUSDZ() async {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("l21studio-glb-" + UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let flow = L21StudioFlow(initial: "details", source: L21StudioSample(), store: L21StudioDraftStore(directory: folder), canScan: false,
                             builder: L21StudioBuilder(), now: { date("2026-12-22T04:00:00Z") })
    await flow.load(routeByServer: false)
    var draft = filledDraft()
    draft.model = L21StudioModelFile(relativePath: "x/model.glb", displayName: "kettle.glb", bytes: 1_000, origin: .file)
    flow.draft = draft
    await flow.send { nil }
    #expect(flow.note == "无法生成预览图，请使用 USDZ")
}
#endif
