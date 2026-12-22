import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
import CheinRoute
@testable import L18Publish

// studio2-site · 去现场看过: expiry, opening hours, voided checks, answer gone, and the photo on disk.

private func studio2SitePlace(_ name: String = "圆明园路", latitude: Double = 31.2425, longitude: Double = 121.4878) -> Studio2Place {
    Studio2Place(name: name, address: "近北京东路", latitude: latitude, longitude: longitude, radius: 30)
}

private func studio2SiteChapter(id: String = "c3", place: Studio2Place? = studio2SitePlace(), question: String? = nil) -> Studio2Chapter {
    var blocks: [Studio2Block] = [.placeGate]
    if let question { blocks.append(.puzzle(Studio2Puzzle(question: question, answers: ["21"]))) }
    return Studio2Chapter(id: id, title: "靠窗的位子", place: place, blocks: blocks)
}

private func studio2SiteBerlin() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}

// MARK: expiry

@Test func studio2SiteExpiresAfterThirtyDaysAcrossAClockChange() throws {
    let calendar = studio2SiteBerlin()
    // 10 March 10:00 in Berlin; clocks go forward at the end of March.
    let checked = try #require(calendar.date(from: DateComponents(year: 2027, month: 3, day: 10, hour: 10)))
    let until = Studio2SiteLogic.expiry(of: checked, calendar: calendar)
    let parts = calendar.dateComponents([.month, .day, .hour, .minute], from: until)
    #expect(parts.month == 4 && parts.day == 9 && parts.hour == 10 && parts.minute == 0)
    // Thirty calendar days, not 30 × 24 hours: one hour shorter because of the clock change.
    #expect(until.timeIntervalSince(checked) == 30 * 86_400 - 3_600)

    let chapter = studio2SiteChapter()
    let check = Studio2SiteCheck(chapterID: "c3", placeKey: Studio2SiteLogic.placeKey(chapter.place!), checkedAt: checked,
                                 photoFile: nil, answers: [.crowd: true])
    #expect(Studio2SiteLogic.status(of: chapter, check: check, now: until.addingTimeInterval(-1), calendar: calendar) == .checked(until: until))
    #expect(Studio2SiteLogic.status(of: chapter, check: check, now: until, calendar: calendar) == .expired)
    #expect(Studio2SiteLogic.untilText(until, english: false, calendar: calendar) == "4月9日前")
    #expect(Studio2SiteLogic.untilText(until, english: true, calendar: calendar) == "Apr 9")
}

@Test func studio2SiteExpiresAfterThirtyDaysWhenClocksGoBack() throws {
    let calendar = studio2SiteBerlin()
    // Clocks go back on the last Sunday of October (31 October 2027).
    let checked = try #require(calendar.date(from: DateComponents(year: 2027, month: 10, day: 10, hour: 23, minute: 30)))
    let until = Studio2SiteLogic.expiry(of: checked, calendar: calendar)
    let parts = calendar.dateComponents([.month, .day, .hour, .minute], from: until)
    #expect(parts.month == 11 && parts.day == 9 && parts.hour == 23 && parts.minute == 30)
    #expect(until.timeIntervalSince(checked) == 30 * 86_400 + 3_600)
}

// MARK: opening hours

@Test func studio2SiteClosedDaysWithABreakAndPastMidnight() {
    var days: [Studio2SiteDay?] = Array(repeating: Studio2SiteDay(open: 600, close: 1260), count: 7)
    days[0] = Studio2SiteDay(open: 600, close: 1320, breakStart: 840, breakEnd: 1020) // Mon 10–22, break 14–17
    days[4] = Studio2SiteDay(open: 1080, close: 1560)                                  // Fri 18:00 – 次日 2:00
    days[6] = nil                                                                      // Sun closed

    // 15:00: Monday is on its break, Friday not open yet, Sunday closed.
    #expect(Studio2SiteLogic.closedDays(days, at: 900) == [0, 4, 6])
    #expect(Studio2SiteLogic.hoursTitle(days, at: 900) == "周一、五、日未营业")
    // The break ends at 17:00 exactly.
    #expect(Studio2SiteLogic.isOpen(days, weekday: 0, at: 1019) == false)
    #expect(Studio2SiteLogic.isOpen(days, weekday: 0, at: 1020))
    // Friday night at 1:00 (minute 1500 of Friday) is open; so is Saturday 1:00 (Friday's night running over).
    #expect(Studio2SiteLogic.isOpen(days, weekday: 4, at: 1500))
    #expect(Studio2SiteLogic.isOpen(days, weekday: 5, at: 60))
    #expect(Studio2SiteLogic.isOpen(days, weekday: 5, at: 120) == false) // closes at 2:00
    // Late evening: only Friday is open.
    #expect(Studio2SiteLogic.hoursTitle(days, at: 1350) == "仅周五营业")
    #expect(Studio2SiteLogic.hoursTitle(days, at: 1350, english: true) == "Open Fri only")
    // Nothing is open at 7:00 on any day (Friday's night ended at 2:00).
    #expect(Studio2SiteLogic.hoursTitle(days, at: 420) == "全周未营业")
    #expect(Studio2SiteLogic.hoursTitle(Array(repeating: Studio2SiteDay(open: 540, close: 1320), count: 7), at: 720) == "每天营业")
    // The axis grows to the latest closing time so the night shows.
    #expect(Studio2SiteLogic.axis(days) == 480...1560)
    #expect(Studio2SiteLogic.clock(1500) == "次日 1:00")
    #expect(Studio2SiteLogic.clock(920) == "15:20")
}

@Test func studio2SiteIgnoresABrokenBreak() {
    let reversed = Studio2SiteDay(open: 600, close: 1260, breakStart: 900, breakEnd: 800)
    #expect(reversed.segments == [600...1259])
    let outside = Studio2SiteDay(open: 600, close: 1260, breakStart: 1300, breakEnd: 1400)
    #expect(outside.segments == [600...1259])
    #expect(Studio2SiteDay(open: 600, close: 600).segments.isEmpty)
}

@Test func studio2SiteArrivalSnapsInsideTheAxis() {
    #expect(Studio2SiteLogic.snappedArrival(923, axis: 480...1380) == 920)
    #expect(Studio2SiteLogic.snappedArrival(100, axis: 480...1380) == 500)
    #expect(Studio2SiteLogic.snappedArrival(2000, axis: 480...1380) == 1360)
}

// MARK: a changed place voids the check

@Test func studio2SiteChangedPlaceVoidsTheCheck() {
    let before = studio2SiteChapter()
    let check = Studio2SiteCheck(chapterID: "c3", placeKey: Studio2SiteLogic.placeKey(before.place!), checkedAt: Date(),
                                 photoFile: "c3-a.jpg", answers: [.crowd: true, .sign: true, .wheelchair: true])
    #expect(Studio2SiteLogic.status(of: before, check: check, now: Date()).counts)

    // Moved about 50 m: never visited.
    let moved = studio2SiteChapter(place: studio2SitePlace(latitude: 31.2429))
    #expect(Studio2SiteLogic.status(of: moved, check: check, now: Date()) == .never)
    // Renamed: never visited.
    let renamed = studio2SiteChapter(place: studio2SitePlace("圆明园路 21 号"))
    #expect(Studio2SiteLogic.status(of: renamed, check: check, now: Date()) == .never)
    // Same place, only the reach changed: still checked.
    var wider = before
    wider.place?.radius = 120
    #expect(Studio2SiteLogic.status(of: wider, check: check, now: Date()).counts)
    // A check of another chapter never counts here.
    #expect(Studio2SiteLogic.status(of: studio2SiteChapter(id: "c4"), check: check, now: Date()) == .never)
    // Place removed: no door at all.
    #expect(Studio2SiteLogic.status(of: studio2SiteChapter(place: nil), check: check, now: Date()) == .never)

    // Pruning drops the void check, its hours and names its photo for deletion.
    var file = Studio2SiteFile()
    file.checks["c3"] = check
    file.hours["c3"] = .init(placeKey: check.placeKey, hours: .fresh)
    let draft = Studio2Draft(id: "d1", title: "雨夜的来信", chapters: [moved])
    let dropped = file.prune(to: draft)
    #expect(dropped == ["c3-a.jpg"])
    #expect(file.checks.isEmpty && file.hours.isEmpty)
    #expect(file.hours(for: moved) == .fresh)
}

// MARK: answer gone

@Test func studio2SiteAsksTheSameThreeQuestionsAtEveryDoor() {
    // A chapter refers to a gameplay template; a puzzle in it adds no question at the door.
    #expect(Studio2SiteLogic.questions(for: studio2SiteChapter(question: "门牌上写的是几号？")) == [.crowd, .sign, .wheelchair])
    #expect(Studio2SiteLogic.questions(for: studio2SiteChapter()) == [.crowd, .sign, .wheelchair])
}

@Test func studio2SiteOldVisitWithAnAnswerVisibilityStillReads() throws {
    // Written by an earlier build: an extra answer key and an answerGone flag. Both are ignored.
    let json = """
    {"chapterID":"c3","placeKey":"k","checkedAt":"2026-12-20T10:00:00Z","photoFile":"c3-a.jpg",
     "answers":{"answerVisible":false,"crowd":true,"wheelchair":false},"answerGone":true}
    """
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let check = try decoder.decode(Studio2SiteCheck.self, from: Data(json.utf8))
    #expect(check.answers == [.crowd: true, .wheelchair: false])
    #expect(check.photoFile == "c3-a.jpg")
    // It counts by its date like any other visit.
    let chapter = studio2SiteChapter()
    var fresh = check
    fresh.placeKey = Studio2SiteLogic.placeKey(chapter.place!)
    #expect(Studio2SiteLogic.status(of: chapter, check: fresh, now: check.checkedAt.addingTimeInterval(60)).counts)
    // Written again, only the known answers remain.
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    let again = try decoder.decode(Studio2SiteCheck.self, from: encoder.encode(check))
    #expect(again == check)
    #expect(String(decoding: try encoder.encode(check), as: UTF8.self).contains("answerVisible") == false)
}

@Test func studio2SiteVisitWalksEveryQuestion() {
    var visit = Studio2SiteVisit(chapterID: "c4", number: 4, title: "外白渡桥", questions: [.crowd, .sign, .wheelchair])
    visit.photo = Data([1])
    visit.step = 1
    visit.answer(true)
    visit.answer(false)
    visit.answer(true)
    #expect(visit.isDone)
    #expect(visit.answers == [.crowd: true, .sign: false, .wheelchair: true])
    visit.retake()
    #expect(visit.step == 0 && visit.photo == nil && visit.answers.isEmpty)
}

// MARK: the photo on disk

@Test func studio2SiteStoredPhotoHasNoMetadata() throws {
    // A camera-like JPEG with GPS, EXIF and maker data, rotated by EXIF orientation 6.
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    let context = try #require(CGContext(data: nil, width: 64, height: 48, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                         bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    context.setFillColor(CGColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 64, height: 48))
    let image = try #require(context.makeImage())
    let raw = NSMutableData()
    let destination = try #require(CGImageDestinationCreateWithData(raw as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil))
    let properties: [CFString: Any] = [
        kCGImagePropertyOrientation: 6,
        kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 31.2425, kCGImagePropertyGPSLatitudeRef: "N",
                                        kCGImagePropertyGPSLongitude: 121.4878, kCGImagePropertyGPSLongitudeRef: "E"],
        kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:12:22 12:00:00", kCGImagePropertyExifLensModel: "Test Lens"],
        kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFMake: "TestMaker", kCGImagePropertyTIFFModel: "TestPhone"],
    ]
    CGImageDestinationAddImage(destination, image, properties as CFDictionary)
    #expect(CGImageDestinationFinalize(destination))
    let dirty = raw as Data
    #expect(dirty.range(of: Data("TestPhone".utf8)) != nil)

    let clean = try #require(Studio2SitePhoto.clean(data: dirty))
    // Written and read back through the store, as the page does.
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("studio2-site-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let store = try Studio2SiteStore(accountID: "acct_1", draftID: "d1", root: root)
    let name = try store.savePhoto(clean, chapterID: "c3")
    let stored = try #require(store.photo(name))
    #expect(stored == clean)

    let source = try #require(CGImageSourceCreateWithData(stored as CFData, nil))
    let read = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    #expect(read[kCGImagePropertyGPSDictionary] == nil)
    #expect((read[kCGImagePropertyTIFFDictionary] as? [CFString: Any])?[kCGImagePropertyTIFFMake] == nil)
    #expect((read[kCGImagePropertyTIFFDictionary] as? [CFString: Any])?[kCGImagePropertyTIFFModel] == nil)
    #expect((read[kCGImagePropertyExifDictionary] as? [CFString: Any])?[kCGImagePropertyExifDateTimeOriginal] == nil)
    #expect((read[kCGImagePropertyExifDictionary] as? [CFString: Any])?[kCGImagePropertyExifLensModel] == nil)
    #expect(stored.range(of: Data("TestPhone".utf8)) == nil)
    #expect(stored.range(of: Data("TestMaker".utf8)) == nil)
    // The orientation was applied to the pixels (portrait now), so no orientation flag is needed.
    #expect(read[kCGImagePropertyPixelWidth] as? Int == 48)
    #expect(read[kCGImagePropertyPixelHeight] as? Int == 64)
    #expect((read[kCGImagePropertyOrientation] as? Int ?? 1) == 1)
}

@Test func studio2SiteStoreKeepsChecksPerAccountAndDraftOutOfBackup() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("studio2-site-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let store = try Studio2SiteStore(accountID: "acct_1", draftID: "d1", root: root)
    #expect(try store.load() == Studio2SiteFile())

    var file = Studio2SiteFile()
    let when = Date(timeIntervalSince1970: 1_800_000_000)
    file.checks["c3"] = Studio2SiteCheck(chapterID: "c3", placeKey: "k", checkedAt: when, photoFile: nil,
                                         answers: [.crowd: false, .sign: true])
    var hours = Studio2SiteHours.fresh
    hours.days[2] = nil
    hours.wheelchair = .oneStep
    file.hours["c3"] = .init(placeKey: "k", hours: hours)
    try store.save(file)
    #expect(try store.load() == file)

    // Another account or draft sees nothing.
    #expect(try Studio2SiteStore(accountID: "acct_2", draftID: "d1", root: root).load() == Studio2SiteFile())
    #expect(try Studio2SiteStore(accountID: "acct_1", draftID: "d2", root: root).load() == Studio2SiteFile())

    let values = try store.accountFolder.resourceValues(forKeys: [.isExcludedFromBackupKey])
    #expect(values.isExcludedFromBackup == true)

    // Deleted with the draft.
    _ = try store.savePhoto(Data([0xFF, 0xD8, 0xFF, 0xD9]), chapterID: "c3")
    try Studio2SiteStore.deleteDraft(accountID: "acct_1", draftID: "d1", root: root)
    #expect(!FileManager.default.fileExists(atPath: store.folder.path))
    #expect(try store.load() == Studio2SiteFile())
}

@Test func studio2SiteStoreRefusesUnsafeIdentifiers() {
    #expect(throws: Studio2SiteStore.Failure.invalidIdentifier) { try Studio2SiteStore(accountID: "../x", draftID: "d1") }
    #expect(throws: Studio2SiteStore.Failure.invalidIdentifier) { try Studio2SiteStore(accountID: "a", draftID: "") }
    let store = try? Studio2SiteStore(accountID: "a", draftID: "d", root: FileManager.default.temporaryDirectory)
    #expect(store?.photoURL("../site.json") == nil)
}

// MARK: hours nobody entered

@Test func studio2SiteHoursNobodyEnteredAreUnknown() {
    var hours = Studio2SiteHours.fresh
    #expect(hours.title() == "未填写营业时间")
    #expect(hours.title(english: true) == "Hours not set")
    #expect(hours.closedDays.isEmpty)
    // One day entered: only that day is named, never 每天营业 or 仅….
    hours.days[5] = Studio2SiteDay(open: 540, close: 1320)
    hours.filled = [5]
    #expect(hours.title() == "周六营业")
    hours.days[0] = nil
    hours.filled.insert(0)
    #expect(hours.closedDays == [0])
    #expect(hours.title() == "周一未营业")
    // Five closed but two unknown: no "仅".
    hours.filled = [0, 1, 2, 3, 5]
    hours.days[1] = nil; hours.days[2] = nil; hours.days[3] = nil
    hours.days[5] = nil
    #expect(hours.title() == "周一、二、三、四、六未营业")
}

// MARK: the model: coming back while a write is slow, and the wheelchair answer

@MainActor
private func studio2SiteModelOnDisk() async throws -> (Studio2SiteModel, URL) {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("studio2-site-\(UUID().uuidString)", isDirectory: true)
    let draft = Studio2Draft(id: "d1", title: "雨夜的来信", chapters: [studio2SiteChapter()])
    try Studio2DraftStore(accountID: "acct_1", root: root).save(draft)
    let model = Studio2SiteModel(draftID: "d1", accountID: "acct_1", root: root)
    await model.appear()
    return (model, root)
}

@MainActor
@Test func studio2SiteComingBackDuringASlowWriteKeepsTheChange() async throws {
    let (model, root) = try await studio2SiteModelOnDisk()
    defer { try? FileManager.default.removeItem(at: root) }
    #expect(model.phase == .ready)
    model.beforeWrite = { try? await Task.sleep(nanoseconds: 400_000_000) }

    var hours = Studio2SiteHours.fresh
    hours.rainPlace = "二楼走廊"
    hours.days[0] = Studio2SiteDay(open: 600, close: 1260)
    hours.filled = [0]
    // Leaving the hours page starts the save…
    let saving = Task { await model.keepHours(hours, chapterID: "c3") }
    while model.hours("c3") != hours { await Task.yield() }
    // …and the list appears again before the disk has it.
    await model.appear()
    #expect(model.phase == .ready) // no skeleton
    #expect(model.hours("c3") == hours)
    #expect(await saving.value)
    // A second change after coming back is not overwritten by anything older.
    var later = hours
    later.standAt = "门口右手边"
    #expect(await model.keepHours(later, chapterID: "c3"))
    await model.appear()
    #expect(model.hours("c3") == later)
    let disk = try Studio2SiteStore(accountID: "acct_1", draftID: "d1", root: root).load()
    #expect(disk.hours["c3"]?.hours == later)
}

@MainActor
@Test func studio2SiteWheelchairAnswerFillsAnEmptyHoursRow() async throws {
    let (model, root) = try await studio2SiteModelOnDisk()
    defer { try? FileManager.default.removeItem(at: root) }
    var visit = try #require(model.visit(for: "c3"))
    visit.photo = nil
    visit.step = 1
    visit.answer(true)
    visit.answer(true)
    visit.answer(false) // 轮椅进不去
    #expect(visit.isDone)
    #expect(await model.keep(visit))
    #expect(model.hours("c3").wheelchair == .steps)
    #expect(model.status(model.draft.chapters[0]).counts)
    // An answer the author already set is not replaced.
    var set = model.hours("c3")
    set.wheelchair = .oneStep
    #expect(await model.keepHours(set, chapterID: "c3"))
    var again = try #require(model.visit(for: "c3"))
    again.step = 1
    again.answer(true); again.answer(true); again.answer(true)
    #expect(await model.keep(again))
    #expect(model.hours("c3").wheelchair == .oneStep)
    // Nothing was claimed about opening hours.
    #expect(model.hours("c3").filled.isEmpty)
}

@Test func studio2SitePruneSurvivesTwoChaptersWithOneID() {
    var file = Studio2SiteFile()
    let a = studio2SiteChapter(id: "same")
    let b = studio2SiteChapter(id: "same", place: studio2SitePlace("外白渡桥", latitude: 31.2449, longitude: 121.4904))
    file.checks["same"] = Studio2SiteCheck(chapterID: "same", placeKey: Studio2SiteLogic.placeKey(a.place!), checkedAt: Date(), photoFile: nil, answers: [:])
    _ = file.prune(to: Studio2Draft(id: "d1", chapters: [a, b]))
    #expect(file.checks["same"] != nil) // the first chapter wins; no crash
}

// MARK: another account

@MainActor
@Test func studio2SiteAnotherAccountNeverSeesTheOldDoors() async throws {
    let (model, root) = try await studio2SiteModelOnDisk()
    defer { try? FileManager.default.removeItem(at: root) }
    var visit = try #require(model.visit(for: "c3"))
    visit.step = 1
    visit.answer(true); visit.answer(true); visit.answer(true)
    #expect(await model.keep(visit))
    #expect(model.missing == 0)

    // Another account signs in while the page is open; it has no draft d1.
    model.accountOverride = "acct_2"
    #expect(model.accountChanged)
    #expect(await model.keepHours(.fresh, chapterID: "c3") == false) // nothing written into either folder
    await model.appear()
    #expect(model.phase == .missing)
    #expect(model.site == Studio2SiteFile())
    #expect(model.doors.isEmpty)
    #expect(try Studio2SiteStore(accountID: "acct_2", draftID: "d1", root: root).load() == Studio2SiteFile())
    // The first account's check is still on disk, untouched.
    #expect(try Studio2SiteStore(accountID: "acct_1", draftID: "d1", root: root).load().checks["c3"] != nil)

    // Account deletion removes every draft's checks of that account only.
    try Studio2SiteStore.deleteAccount("acct_1", root: root)
    #expect(try Studio2SiteStore(accountID: "acct_1", draftID: "d1", root: root).load() == Studio2SiteFile())
}
