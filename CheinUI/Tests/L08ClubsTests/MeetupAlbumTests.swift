import Foundation
import ImageIO
import UniformTypeIdentifiers
import Testing
import CheinDesign
@testable import L08Clubs

// meetup-album: the rules behind the page (filter, counts, who may remove what, the meetup window, the upload queue)
// and the privacy promise that a photo leaves the phone without location data.

private enum MeetupAlbumFixture {
    static let me = "u-me"

    /// Flags as the server sends them: own photo deletable, others' deletable only by the host, take-down on others'.
    static func photo(_ id: String, by who: String, host: Bool = false, expires: Date? = nil) -> MeetupAlbumPhoto {
        let url = URL(string: "https://example.invalid/\(id).jpg")!
        let mine = who == me
        return MeetupAlbumPhoto(id: id, preview: .remote(url), original: mine ? .remote(url) : nil, takenBy: who,
                                stop: CheinCopy(zh: "第 1 站", en: "Stop 1"), mine: mine, canDelete: mine || host,
                                canRequestTakedown: !mine, urlExpiresAt: expires)
    }

    static func album(role: MeetupAlbumRole = .participant) -> MeetupAlbum {
        let host = role == .host
        return MeetupAlbum(
            meetup: MeetupAlbumMeetup(id: "m1", name: CheinCopy(zh: "老楼散步", en: "Walk"),
                                      dateLine: CheinCopy(zh: "12月19日 周六", en: "Sat, Dec 19"),
                                      cover: nil, start: nil, end: nil),
            people: [
                MeetupAlbumPerson(id: me, name: "林然", avatar: ""),
                MeetupAlbumPerson(id: "u-a", name: "乔乔", avatar: ""),
                MeetupAlbumPerson(id: "u-b", name: "周也", avatar: ""),
                MeetupAlbumPerson(id: "u-c", name: "小满", avatar: ""),
                MeetupAlbumPerson(id: "u-d", name: "没拍照", avatar: "")
            ],
            photos: [
                photo("p1", by: "u-a", host: host), photo("p2", by: me), photo("p3", by: "u-b", host: host), photo("p4", by: "u-a", host: host),
                photo("p5", by: "u-c", host: host), photo("p6", by: "u-b", host: host), photo("p7", by: me), photo("p8", by: "u-c", host: host),
                photo("p9", by: me)
            ],
            viewerID: me,
            role: role
        )
    }

    static func date(_ text: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: text)!
    }
}

// MARK: filter by person

@Test func meetupAlbumFilterShowsOnlyThatPersonsPhotos() {
    let album = MeetupAlbumFixture.album()
    #expect(album.photos(by: "u-a").map(\.id) == ["p1", "p4"])
    #expect(album.photos(by: nil).count == 9)
}

@Test func meetupAlbumTappingThePersonAgainShowsEveryone() {
    let first = MeetupAlbum.toggled(nil, tapped: "u-a")
    #expect(first == "u-a")
    #expect(MeetupAlbum.toggled(first, tapped: "u-a") == nil)
    #expect(MeetupAlbum.toggled(first, tapped: "u-b") == "u-b")
}

@Test func meetupAlbumPeopleRowListsOnlyPeopleWithPhotos() {
    let album = MeetupAlbumFixture.album()
    #expect(album.photographers.map(\.id) == [MeetupAlbumFixture.me, "u-a", "u-b", "u-c"])
}

// MARK: count after removal

@Test func meetupAlbumCountDropsAfterRemoval() {
    let album = MeetupAlbumFixture.album()
    #expect(album.coverLine(.zh) == "12月19日 周六 · 9 张 · 4 个人拍的")
    let after = album.removing("p4", filter: nil)
    #expect(after.album.photos.count == 8)
    #expect(after.album.photos.contains { $0.id == "p4" } == false)
    #expect(after.album.coverLine(.zh) == "12月19日 周六 · 8 张 · 4 个人拍的")
}

@Test func meetupAlbumPeopleCountDropsWhenTheirLastPhotoGoes() {
    var album = MeetupAlbumFixture.album()
    album = album.removing("p1", filter: nil).album
    let after = album.removing("p4", filter: "u-a")
    #expect(after.album.coverLine(.zh) == "12月19日 周六 · 7 张 · 3 个人拍的")
    // The filtered person has nothing left, so the grid goes back to everyone.
    #expect(after.filter == nil)
}

@Test func meetupAlbumFilterStaysWhileThePersonStillHasPhotos() {
    let after = MeetupAlbumFixture.album().removing("p1", filter: "u-a")
    #expect(after.filter == "u-a")
    #expect(after.album.photos(by: "u-a").map(\.id) == ["p4"])
}

@Test func meetupAlbumEmptyAlbumSaysSo() {
    var album = MeetupAlbumFixture.album()
    album.photos = []
    #expect(album.coverLine(.zh) == "12月19日 周六 · 还没有照片")
    #expect(album.photographers.isEmpty)
}

// MARK: who may remove what (and save)

@Test func meetupAlbumPhotographerSavesAndDeletesOwnPhoto() {
    let album = MeetupAlbumFixture.album()
    let actions = MeetupAlbumPhotoActions.of(album.photos.first { $0.id == "p2" }!)
    #expect(actions.removal == .delete)
    #expect(actions.save)
}

@Test func meetupAlbumOtherPeoplesPhotosCanOnlyBeLookedAtOrTakenDown() {
    let album = MeetupAlbumFixture.album()
    let actions = MeetupAlbumPhotoActions.of(album.photos.first { $0.id == "p1" }!)
    #expect(actions.removal == .takeDown)
    #expect(actions.save == false)
}

@Test func meetupAlbumHostRemovesAnyPhoto() {
    let album = MeetupAlbumFixture.album(role: .host)
    for photo in album.photos where photo.takenBy != MeetupAlbumFixture.me {
        #expect(MeetupAlbumPhotoActions.of(photo).removal == .hostRemove)
        #expect(MeetupAlbumPhotoActions.of(photo).save == false)
    }
    // The host's own photo is still a plain delete.
    #expect(MeetupAlbumPhotoActions.of(album.photos.first { $0.id == "p7" }!).removal == .delete)
}

@Test func meetupAlbumNoFlagsNoMenu() {
    let photo = MeetupAlbumPhoto(id: "x", preview: .asset("a.jpg"), takenBy: "u-a", stop: CheinCopy(zh: "", en: ""))
    #expect(MeetupAlbumPhotoActions.of(photo).isEmpty)
    // An own photo without an original link offers no save.
    var mine = photo
    mine.mine = true
    mine.canDelete = true
    #expect(MeetupAlbumPhotoActions.of(mine) == MeetupAlbumPhotoActions(save: false, removal: .delete))
}

@Test func meetupAlbumTakeDownNeverNamesWhoAsked() {
    let lines = MeetupAlbumRemoval.takeDown.sheetLines(photographer: "乔乔").map(\.zh).joined()
    #expect(lines.contains("乔乔会收到通知"))
    #expect(lines.contains("不会知道是谁提的"))
    #expect(lines.contains("林然") == false)
}

// MARK: share (host only)

@Test func meetupAlbumOnlyTheHostShares() {
    #expect(MeetupAlbumFixture.album().canShare == false)
    #expect(MeetupAlbumFixture.album(role: .host).canShare)
}

// MARK: appeal

@Test func meetupAlbumAppealIsOneToFiveHundredCharacters() {
    #expect(MeetupAlbumAppeal.isValid("") == false)
    #expect(MeetupAlbumAppeal.isValid("   \n ") == false)
    #expect(MeetupAlbumAppeal.isValid("是我自己的背影"))
    #expect(MeetupAlbumAppeal.isValid(String(repeating: "字", count: 500)))
    #expect(MeetupAlbumAppeal.isValid(String(repeating: "字", count: 501)) == false)
    #expect(MeetupAlbumAppeal.trimmed("  好  ") == "好")
}

@Test func meetupAlbumAppealIsSentOnceAndThenUnderReview() {
    let photo = MeetupAlbumFixture.photo("p7", by: MeetupAlbumFixture.me)
    let hidden = MeetupAlbumHidden(photo: photo, canAppeal: true, appeal: nil, review: nil)
    #expect(hidden.status.zh == "可以申诉")
    let sent = hidden.appealed("  是我自己的背影 ")
    #expect(sent.canAppeal == false)
    #expect(sent.review == .pending)
    #expect(sent.appeal == "是我自己的背影")
    #expect(sent.status.zh == "申诉正在看")
    #expect(MeetupAlbumHidden(photo: photo, canAppeal: false, review: .keptHidden(reason: "不同意")).status.zh == "不恢复")
    #expect(MeetupAlbumHidden(photo: photo, canAppeal: false, review: .restored).title.zh == "照片已恢复")
}

// MARK: links expire, pages, limits

@Test func meetupAlbumReloadsWhenLinksHaveExpired() {
    let now = Date()
    var album = MeetupAlbumFixture.album()
    #expect(album.needsReload(now: now) == false)
    album.photos[0] = MeetupAlbumFixture.photo("p1", by: "u-a", expires: now.addingTimeInterval(600))
    #expect(album.needsReload(now: now) == false)
    album.photos[1] = MeetupAlbumFixture.photo("p2", by: MeetupAlbumFixture.me, expires: now.addingTimeInterval(-1))
    #expect(album.needsReload(now: now))
}

@Test func meetupAlbumNextPageAppendsWithoutDuplicates() {
    var album = MeetupAlbumFixture.album()
    album.hasMore = true
    let next = album.appending([MeetupAlbumFixture.photo("p9", by: "u-a"), MeetupAlbumFixture.photo("p10", by: "u-a")], hasMore: false)
    #expect(next.photos.count == 10)
    #expect(next.photos.last?.id == "p10")
    #expect(next.hasMore == false)
    #expect(next.nextPage == 3)
}

@Test func meetupAlbumUploadLimits() {
    #expect(MeetupAlbumLimits.remaining(alreadyAdded: 0) == 100)
    #expect(MeetupAlbumLimits.remaining(alreadyAdded: 97) == 3)
    #expect(MeetupAlbumLimits.remaining(alreadyAdded: 120) == 0)
    #expect(MeetupAlbumLimits.accepts(bytes: 2_000_000, width: 2560, height: 1920))
    #expect(MeetupAlbumLimits.accepts(bytes: 16 * 1024 * 1024, width: 2560, height: 1920) == false)
    #expect(MeetupAlbumLimits.accepts(bytes: 2_000_000, width: 8000, height: 6000) == false)
    #expect(MeetupAlbumFixture.album().mineCount == 3)
}

// MARK: wire format

@Test func meetupAlbumDecodesAListRow() throws {
    let json = Data("""
    {"rows":[{"photoId":"9001","activityId":"m1","photographer":{"memberId":"u-a","nickname":"乔乔","avatar":""},
      "stop":{"nodeId":"n3","name":"第 3 站 · 新天地"},"width":2560,"height":1707,"createTime":"2026-12-19 16:05:00",
      "state":"VISIBLE","mine":false,"previewUrl":"https://example.invalid/p/9001.jpg","originalUrl":"https://example.invalid/o/9001.jpg",
      "urlExpiresAt":"2026-12-22T12:10:00Z","canDelete":false,"canRequestTakedown":true}],"hasMore":true}
    """.utf8)
    let page = try JSONDecoder().decode(MeetupAlbumWire.ListPage.self, from: json)
    #expect(page.hasMore == true)
    let photo = try #require(MeetupAlbumWire.photo(page.rows[0], noStop: CheinCopy(zh: "聚会那天", en: "Meetup day")))
    #expect(photo.id == "9001")
    #expect(photo.takenBy == "u-a")
    #expect(photo.stop.zh == "第 3 站 · 新天地")
    #expect(photo.stopID == "n3")
    // Someone else's photo: the original link is not kept, so it cannot be saved.
    #expect(photo.original == nil)
    #expect(MeetupAlbumPhotoActions.of(photo) == MeetupAlbumPhotoActions(save: false, removal: .takeDown))
    #expect(photo.urlExpiresAt != nil)
    #expect(MeetupAlbumWire.people(page.rows, viewer: "u-me").map(\.name) == ["乔乔"])
}

@Test func meetupAlbumDecodesAHiddenRowWithItsReview() throws {
    let json = Data("""
    {"photoId":"9002","activityId":"m1","photographer":{"memberId":"u-me","nickname":"林然"},"previewUrl":"https://example.invalid/p/9002.jpg",
     "mine":true,"canDelete":true,"canRequestTakedown":false,"review":{"status":"KEPT_HIDDEN","reason":"照片里的人不同意公开"},
     "appeal":{"text":"是我的背影"},"canAppeal":false}
    """.utf8)
    let row = try JSONDecoder().decode(MeetupAlbumWire.Mine.self, from: json)
    let hidden = try #require(MeetupAlbumWire.hidden(row, noStop: CheinCopy(zh: "聚会那天", en: "Meetup day")))
    #expect(hidden.review == .keptHidden(reason: "照片里的人不同意公开"))
    #expect(hidden.appeal == "是我的背影")
    #expect(hidden.canAppeal == false)
    #expect(hidden.photo.stop.zh == "聚会那天")
}

@Test func meetupAlbumMapsServerErrors() {
    #expect(MeetupAlbumWire.failure(status: 404, code: "ALBUM_FEATURE_OFF") == .featureOff)
    #expect(MeetupAlbumWire.failure(status: 403, code: "ALBUM_NOT_ALLOWED") == .notAllowed)
    #expect(MeetupAlbumWire.failure(status: 401, code: nil) == .signedOut)
    #expect(MeetupAlbumWire.failure(status: 404, code: "OTHER") == .failed)
    #expect(MeetupAlbumWire.Route.list.path == "/api/meetup/album/list")
    #expect(MeetupAlbumWire.Route.shareRevoke.path == "/api/meetup/album/share/revoke")
    #expect(MeetupAlbumWire.review(MeetupAlbumWire.Review(status: "PENDING", reason: nil, decidedAt: nil)) == .pending)
    #expect(MeetupAlbumWire.review(MeetupAlbumWire.Review(status: "RESTORED", reason: nil, decidedAt: nil)) == .restored)
}

// MARK: time window

@Test func meetupAlbumWindowListsMeetupPhotosFirst() {
    let window = MeetupAlbumWindow(start: MeetupAlbumFixture.date("2026-12-19 14:00"), end: MeetupAlbumFixture.date("2026-12-19 17:30"))
    struct Shot { let id: String; let at: Date? }
    let shots = [
        Shot(id: "morning", at: MeetupAlbumFixture.date("2026-12-19 09:10")),
        Shot(id: "late", at: MeetupAlbumFixture.date("2026-12-19 17:14")),
        Shot(id: "early-arrival", at: MeetupAlbumFixture.date("2026-12-19 13:40")),
        Shot(id: "night", at: MeetupAlbumFixture.date("2026-12-19 21:00")),
        Shot(id: "first", at: MeetupAlbumFixture.date("2026-12-19 14:12")),
        Shot(id: "undated", at: nil)
    ]
    let ordered = window.ordered(shots) { $0.at }
    #expect(ordered.inWindow.map(\.id) == ["early-arrival", "first", "late"])
    #expect(ordered.other.map(\.id) == ["night", "morning", "undated"])
}

@Test func meetupAlbumWindowKeepsHalfAnHourEitherSide() {
    let window = MeetupAlbumWindow(start: MeetupAlbumFixture.date("2026-12-19 14:00"), end: MeetupAlbumFixture.date("2026-12-19 17:30"))
    #expect(window.contains(MeetupAlbumFixture.date("2026-12-19 13:30")))
    #expect(window.contains(MeetupAlbumFixture.date("2026-12-19 18:00")))
    #expect(window.contains(MeetupAlbumFixture.date("2026-12-19 13:29")) == false)
    #expect(window.contains(MeetupAlbumFixture.date("2026-12-19 18:01")) == false)
}

// MARK: upload queue

@Test func meetupAlbumRetrySendsOnlyFailedPhotosAgain() {
    var queue = MeetupAlbumUploadQueue(ids: ["a", "b", "c"])
    let done = MeetupAlbumFixture.photo("up-a", by: MeetupAlbumFixture.me)
    queue.set("a", .done(done))
    queue.set("b", .failed)
    queue.set("c", .sending(0.4))
    #expect(queue.failedIDs == ["b"])
    #expect(queue.isRunning)
    queue.set("c", .done(MeetupAlbumFixture.photo("up-c", by: MeetupAlbumFixture.me)))
    #expect(queue.isRunning == false)
    #expect(queue.isFinished == false)
    queue.retry()
    #expect(queue.items.map(\.phase) == [.done(done), .waiting, queue.items[2].phase])
    #expect(queue.doneCount == 2)
    queue.set("b", .done(MeetupAlbumFixture.photo("up-b", by: MeetupAlbumFixture.me)))
    #expect(queue.isFinished)
    #expect(queue.added.map(\.id) == ["up-a", "up-c", "up-b"])
}

@Test func meetupAlbumTooLargeIsNotRetried() {
    var queue = MeetupAlbumUploadQueue(ids: ["a", "b"])
    queue.set("a", .tooLarge)
    queue.set("b", .failed)
    queue.retry()
    #expect(queue.items[0].phase == .tooLarge)
    #expect(queue.items[1].phase == .waiting)
    queue.set("b", .done(MeetupAlbumFixture.photo("up-b", by: MeetupAlbumFixture.me)))
    #expect(queue.isFinished)
    #expect(queue.added.count == 1)
}

// MARK: mosaic

@Test func meetupAlbumMosaicPutsALargeTileInEveryOtherBlock() {
    let photos = MeetupAlbumFixture.album().photos
    let blocks = MeetupAlbumMosaic.blocks(photos)
    #expect(blocks.count == 3)
    if case .bigLeading(let p) = blocks[0] { #expect(p.map(\.id) == ["p1", "p2", "p3"]) } else { Issue.record("first block") }
    if case .bigTrailing(let p) = blocks[1] { #expect(p.map(\.id) == ["p4", "p5", "p6"]) } else { Issue.record("second block") }
    if case .row(let p) = blocks[2] { #expect(p.count == 3) } else { Issue.record("third block") }
    let tail = MeetupAlbumMosaic.blocks(Array(photos.prefix(4)))
    if case .row(let p) = tail[1] { #expect(p.map(\.id) == ["p4"]) } else { Issue.record("tail") }
}

// MARK: location data is gone from the exported image

private func meetupAlbumJPEGWithLocation() -> Data? {
    let width = 64, height = 48
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    guard let image = context.makeImage() else { return nil }
    let out = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(out as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
    let properties: [CFString: Any] = [
        kCGImagePropertyGPSDictionary: [
            kCGImagePropertyGPSLatitude: 31.2304, kCGImagePropertyGPSLatitudeRef: "N",
            kCGImagePropertyGPSLongitude: 121.4737, kCGImagePropertyGPSLongitudeRef: "E"
        ] as [CFString: Any],
        kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2026:12:19 15:02:00"] as [CFString: Any]
    ]
    CGImageDestinationAddImage(destination, image, properties as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { return nil }
    return out as Data
}

@Test func meetupAlbumExportedPhotoCarriesNoLocation() throws {
    let original = try #require(meetupAlbumJPEGWithLocation())
    #expect(MeetupAlbumExport.hasLocation(original))
    let cleaned = try #require(MeetupAlbumExport.cleanJPEG(original))
    #expect(MeetupAlbumExport.hasLocation(cleaned) == false)
    let source = try #require(CGImageSourceCreateWithData(cleaned as CFData, nil))
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
    #expect(properties[kCGImagePropertyGPSDictionary] == nil)
    let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
    #expect(exif[kCGImagePropertyExifDateTimeOriginal] == nil)
    // Still a picture of the same shape.
    #expect(CGImageSourceGetCount(source) == 1)
    let size = (properties[kCGImagePropertyPixelWidth] as? Int, properties[kCGImagePropertyPixelHeight] as? Int)
    #expect(size.0 == 64 && size.1 == 48)
}

@Test func meetupAlbumTakenTimeIsReadOnThePhoneBeforeStripping() throws {
    let original = try #require(meetupAlbumJPEGWithLocation())
    let taken = try #require(MeetupAlbumExport.takenAt(original))
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    #expect(calendar.component(.hour, from: taken) == 15)
}

@Test func meetupAlbumExportCapsTheLongSide() throws {
    let original = try #require(meetupAlbumJPEGWithLocation())
    let small = try #require(MeetupAlbumExport.cleanJPEG(original, maxPixel: 32))
    let source = try #require(CGImageSourceCreateWithData(small as CFData, nil))
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
    #expect((properties[kCGImagePropertyPixelWidth] as? Int) == 32)
}

// MARK: review @ d2cd4810c

@Test func meetupAlbumReReadingAPageAfterARemovalKeepsThePageNumber() {
    var album = MeetupAlbumFixture.album()
    album.hasMore = true
    album.nextPage = 3
    let reread = album.appending([MeetupAlbumFixture.photo("p9", by: "u-a"), MeetupAlbumFixture.photo("p51", by: "u-a")],
                                 hasMore: true, advance: false)
    #expect(reread.nextPage == 3)
    #expect(reread.photos.map(\.id).suffix(1) == ["p51"])
    #expect(reread.photos.count == 10)
}

@Test func meetupAlbumStagedCopiesAreDeleted() throws {
    let jpeg = try #require(meetupAlbumJPEGWithLocation())
    let first = try MeetupAlbumExport.stage(jpeg, id: "test-a")
    let second = try MeetupAlbumExport.stage(jpeg, id: "test-b")
    #expect(FileManager.default.fileExists(atPath: first.path))
    MeetupAlbumExport.discard(first)
    #expect(FileManager.default.fileExists(atPath: first.path) == false)
    #expect(FileManager.default.fileExists(atPath: second.path))
    MeetupAlbumExport.clearStaged()
    #expect(FileManager.default.fileExists(atPath: second.path) == false)
    #expect(FileManager.default.fileExists(atPath: MeetupAlbumExport.stagingFolder.path) == false)
}

@Test func meetupAlbumDiscardNeverTouchesFilesOutsideTheStagingFolder() throws {
    let outside = FileManager.default.temporaryDirectory.appendingPathComponent("meetup-album-test-outside.jpg")
    try Data([1, 2, 3]).write(to: outside)
    MeetupAlbumExport.discard(outside)
    #expect(FileManager.default.fileExists(atPath: outside.path))
    try? FileManager.default.removeItem(at: outside)
}
