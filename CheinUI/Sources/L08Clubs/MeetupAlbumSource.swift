import Foundation
import CheinDesign
import CheinRoute

// MARK: - meetup-album data
//
// Shaped after the album routes (all POST, signed in): /api/meetup/album/list, /upload, /delete, /takedown, /appeal, /mine,
// /share/create, /share/revoke, /share/open. They are a draft on the test server and switched off, so nothing calls them
// yet: a real build gets `MeetupAlbumNotOpen`, which answers "not open yet" for every call, and the page shows one honest
// state. The app registers a real source with `CheinData.register(MeetupAlbumSource.self, …)` once the routes are on;
// `MeetupAlbumWire` already decodes their rows and maps their errors. The sample lives inside `#if DEBUG`.

enum MeetupAlbumLoad: Sendable {
    case ready(MeetupAlbum)
    /// `403 ALBUM_NOT_ALLOWED`: the album is private to people who took part.
    case notParticipant(MeetupAlbumMeetup?)
    case signedOut
    /// `404 ALBUM_FEATURE_OFF`.
    case notOpen
    case failed
}

enum MeetupAlbumPageLoad: Sendable {
    case rows([MeetupAlbumPhoto], hasMore: Bool)
    case notOpen
    case failed
}

enum MeetupAlbumWrite: Sendable, Equatable {
    case done
    case failed
    case notOpen
}

enum MeetupAlbumUploadResult: Sendable {
    case done(MeetupAlbumPhoto)
    case failed
    /// Over 15 MB or 40 MP.
    case tooLarge
    /// 100 photos per person.
    case limitReached
    case notOpen
}

/// One cleaned photo ready to send: a JPEG on disk with no location data (`MeetupAlbumExport.cleanJPEG`).
struct MeetupAlbumOutgoing: Sendable, Hashable {
    let id: String
    let file: URL
    let takenAt: Date?
    /// The stop it belongs to, when the author picked one; the server matches by time otherwise.
    var nodeID: String?
}

@MainActor
protocol MeetupAlbumSource: AnyObject {
    /// The meetup, the first page of `/list` and the viewer's own hidden photos (`/mine`).
    func load(activityID: String?) async -> MeetupAlbumLoad
    /// `/list` page `pageNum` (page size ≤ 50).
    func more(activityID: String, pageNum: Int) async -> MeetupAlbumPageLoad
    /// `/delete` (own photo, or the host on any photo) or `/takedown` (hides it for everybody at once on the server).
    func remove(photoID: String, kind: MeetupAlbumRemoval) async -> MeetupAlbumWrite
    /// `/appeal`: one text of 1–500 characters per hidden photo.
    func appeal(photoID: String, text: String) async -> MeetupAlbumWrite
    /// `/upload`: one JPEG; `progress` gets 0…1.
    func upload(_ photo: MeetupAlbumOutgoing, activityID: String, progress: @escaping @MainActor (Double) -> Void) async -> MeetupAlbumUploadResult
    /// `/share/create` (host only).
    func createShare(activityID: String, expiresInHours: Int) async -> MeetupAlbumShareLink?
    /// `/share/revoke`.
    func revokeShare(shareID: String) async -> MeetupAlbumWrite
}

/// Live implementation while the routes are switched off: everything is "not open yet".
@MainActor
final class MeetupAlbumNotOpen: MeetupAlbumSource {
    func load(activityID: String?) async -> MeetupAlbumLoad { .notOpen }
    func more(activityID: String, pageNum: Int) async -> MeetupAlbumPageLoad { .notOpen }
    func remove(photoID: String, kind: MeetupAlbumRemoval) async -> MeetupAlbumWrite { .notOpen }
    func appeal(photoID: String, text: String) async -> MeetupAlbumWrite { .notOpen }
    func upload(_ photo: MeetupAlbumOutgoing, activityID: String, progress: @escaping @MainActor (Double) -> Void) async -> MeetupAlbumUploadResult { .notOpen }
    func createShare(activityID: String, expiresInHours: Int) async -> MeetupAlbumShareLink? { nil }
    func revokeShare(shareID: String) async -> MeetupAlbumWrite { .notOpen }
}

@MainActor
enum MeetupAlbumSources {
    /// The registered source; in DEBUG without a live session the sample for `state`; otherwise "not open yet".
    static func current(state: String) -> MeetupAlbumSource {
        if let live = CheinData.resolve(MeetupAlbumSource.self) { return live }
        #if DEBUG
        if CheinData.samplesAllowed { return MeetupAlbumSample(state: state) }
        #endif
        return MeetupAlbumNotOpen()
    }
}

// MARK: - wire format (for the live source once the routes are on)

enum MeetupAlbumWire {
    static let base = "/api/meetup/album"

    enum Route: String, CaseIterable {
        case list = "/list"
        case upload = "/upload"
        case delete = "/delete"
        case takedown = "/takedown"
        case appeal = "/appeal"
        case mine = "/mine"
        case shareCreate = "/share/create"
        case shareRevoke = "/share/revoke"
        case shareOpen = "/share/open"

        var path: String { MeetupAlbumWire.base + rawValue }
    }

    struct Person: Decodable, Sendable {
        let memberId: String
        let nickname: String?
        let avatar: String?
    }

    struct Stop: Decodable, Sendable {
        let nodeId: String?
        let name: String?
    }

    struct Photo: Decodable, Sendable {
        let photoId: String
        let activityId: String
        let photographer: Person
        let stop: Stop?
        let width: Int?
        let height: Int?
        let createTime: String?
        let state: String?
        let mine: Bool?
        let previewUrl: String
        let originalUrl: String?
        let urlExpiresAt: String?
        let canDelete: Bool?
        let canRequestTakedown: Bool?
    }

    struct ListPage: Decodable, Sendable {
        let rows: [Photo]
        let hasMore: Bool?
    }

    struct Review: Decodable, Sendable {
        let status: String
        let reason: String?
        let decidedAt: String?
    }

    /// A `/mine` row: the photo's fields plus its review.
    struct Mine: Decodable, Sendable {
        let photo: Photo
        let review: Review?
        let appeal: String?
        let canAppeal: Bool?

        private enum Keys: String, CodingKey { case review, appeal, canAppeal }

        init(from decoder: Decoder) throws {
            photo = try Photo(from: decoder)
            let c = try decoder.container(keyedBy: Keys.self)
            review = try c.decodeIfPresent(Review.self, forKey: .review)
            canAppeal = try c.decodeIfPresent(Bool.self, forKey: .canAppeal)
            // `appeal` may be the text or an object with a `text` field.
            if let text = try? c.decodeIfPresent(String.self, forKey: .appeal) {
                appeal = text
            } else if let object = try? c.decodeIfPresent([String: String].self, forKey: .appeal) {
                appeal = object["text"]
            } else {
                appeal = nil
            }
        }
    }

    struct Share: Decodable, Sendable {
        let shareId: String
        let token: String
        let expiresAt: String?
    }

    enum Failure: Equatable, Sendable {
        case featureOff
        case notAllowed
        case signedOut
        case failed
    }

    static func failure(status: Int, code: String?) -> Failure {
        if status == 404, code == "ALBUM_FEATURE_OFF" { return .featureOff }
        if status == 403, code == "ALBUM_NOT_ALLOWED" { return .notAllowed }
        if status == 401 { return .signedOut }
        return .failed
    }

    static func date(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        if let d = iso.date(from: raw) { return d }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = iso.date(from: raw) { return d }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f.date(from: raw)
    }

    static func photo(_ row: Photo, noStop: CheinCopy) -> MeetupAlbumPhoto? {
        guard let preview = URL(string: row.previewUrl) else { return nil }
        let stopName = row.stop?.name.flatMap { $0.isEmpty ? nil : $0 }
        return MeetupAlbumPhoto(
            id: row.photoId,
            preview: .remote(preview),
            original: (row.mine ?? false) ? row.originalUrl.flatMap(URL.init(string:)).map { .remote($0) } : nil,
            takenBy: row.photographer.memberId,
            stop: stopName.map { CheinCopy(zh: $0, en: $0) } ?? noStop,
            stopID: row.stop?.nodeId,
            takenAt: date(row.createTime),
            width: row.width,
            height: row.height,
            mine: row.mine ?? false,
            canDelete: row.canDelete ?? false,
            canRequestTakedown: row.canRequestTakedown ?? false,
            urlExpiresAt: date(row.urlExpiresAt)
        )
    }

    static func person(_ row: Person) -> MeetupAlbumPerson {
        MeetupAlbumPerson(id: row.memberId, name: row.nickname ?? "", avatar: row.avatar ?? "")
    }

    static func review(_ row: Review?) -> MeetupAlbumHidden.Review? {
        guard let row else { return nil }
        switch row.status.uppercased() {
        case "PENDING": return .pending
        case "KEPT_HIDDEN": return .keptHidden(reason: row.reason ?? "")
        case "RESTORED": return .restored
        default: return nil
        }
    }

    static func hidden(_ row: Mine, noStop: CheinCopy) -> MeetupAlbumHidden? {
        guard let photo = photo(row.photo, noStop: noStop) else { return nil }
        return MeetupAlbumHidden(photo: photo, canAppeal: row.canAppeal ?? false, appeal: row.appeal, review: review(row.review))
    }

    /// People in first-photo order, the viewer first.
    static func people(_ rows: [Photo], viewer: String) -> [MeetupAlbumPerson] {
        var seen = Set<String>()
        var out: [MeetupAlbumPerson] = []
        for row in rows where seen.insert(row.photographer.memberId).inserted {
            out.append(person(row.photographer))
        }
        return out.filter { $0.id == viewer } + out.filter { $0.id != viewer }
    }
}

#if DEBUG
/// Previews and CheinHost only: the prototype's album (老楼散步) with bundled prototype pictures.
@MainActor
final class MeetupAlbumSample: MeetupAlbumSource {
    let state: String
    private var failedOnce: Set<String> = []

    init(state: String) { self.state = state }

    static let me = "u-lin"
    static let people = [
        MeetupAlbumPerson(id: "u-lin", name: "林然", avatar: "avatar.jpg"),
        MeetupAlbumPerson(id: "u-qiao", name: "乔乔", avatar: ""),
        MeetupAlbumPerson(id: "u-zhou", name: "周也", avatar: ""),
        MeetupAlbumPerson(id: "u-man", name: "小满", avatar: "")
    ]

    private static func photo(_ id: String, _ path: String, _ who: String, _ zh: String, _ en: String, host: Bool = false) -> MeetupAlbumPhoto {
        let mine = who == me
        return MeetupAlbumPhoto(id: id, preview: .asset(path), original: mine ? .asset(path) : nil, takenBy: who,
                                stop: CheinCopy(zh: zh, en: en), mine: mine, canDelete: mine || host, canRequestTakedown: !mine)
    }

    static func photos(host: Bool) -> [MeetupAlbumPhoto] {
        [
            photo("p1", "home-bg.jpg", "u-qiao", "第 1 站 · 老商会", "Stop 1 · Old guild hall", host: host),
            photo("p2", "city-camera.jpg", "u-lin", "第 3 站 · 新天地", "Stop 3 · Xintiandi", host: host),
            photo("p3", "shanghai-slice.jpg", "u-zhou", "第 2 站 · 老公寓", "Stop 2 · Old apartments", host: host),
            photo("p4", "midlife-day.jpg", "u-qiao", "第 3 站 · 新天地", "Stop 3 · Xintiandi", host: host),
            photo("p5", "fe-night.jpg", "u-man", "第 4 站 · 外滩源", "Stop 4 · Rockbund", host: host),
            photo("p6", "flavor-tour.jpg", "u-zhou", "去第 2 站的路上", "On the way to stop 2", host: host),
            photo("p7", "heat-escape.jpg", "u-lin", "第 2 站 · 老公寓", "Stop 2 · Old apartments", host: host),
            photo("p8", "treasure-hunter.jpg", "u-man", "第 1 站 · 老商会", "Stop 1 · Old guild hall", host: host),
            photo("p9", "club_apply_hero.jpg", "u-lin", "第 4 站 · 外滩源", "Stop 4 · Rockbund", host: host)
        ]
    }

    static let meetup: MeetupAlbumMeetup = {
        let start = MeetupAlbumSample.date("2026-12-19 14:00")
        return MeetupAlbumMeetup(
            id: "m1219",
            name: CheinCopy(zh: "老楼散步", en: "Old buildings walk"),
            dateLine: CheinCopy(zh: "12月19日 周六", en: "Sat, Dec 19"),
            cover: .asset("shanghai-slice.jpg"),
            start: start,
            end: start?.addingTimeInterval(3.5 * 3600)
        )
    }()

    static func date(_ text: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: text)
    }

    /// The prototype's "那天你拍了 6 张" list for the add sheet in previews (no photo library in CheinHost).
    static let day: [(path: String, time: String)] = [
        ("flavor-tour.jpg", "2026-12-19 14:12"), ("home-bg.jpg", "2026-12-19 14:20"), ("shanghai-slice.jpg", "2026-12-19 15:02"),
        ("city-camera.jpg", "2026-12-19 16:05"), ("midlife-day.jpg", "2026-12-19 16:31"), ("heat-escape.jpg", "2026-12-19 17:14")
    ]

    func load(activityID: String?) async -> MeetupAlbumLoad {
        switch state {
        case "loading":
            try? await Task.sleep(nanoseconds: 60 * 1_000_000_000)
            return .failed
        case "error": return .failed
        case "not-participant": return .notParticipant(Self.meetup)
        case "not-open": return .notOpen
        default: break
        }
        let host = state == "host" || state == "host-share"
        var photos = Self.photos(host: host)
        var hidden: [MeetupAlbumHidden] = []
        let p7 = photos.first { $0.id == "p7" }!
        switch state {
        case "empty": photos = []
        case "one-person": photos = photos.filter { $0.takenBy == Self.me }
        case "removed": photos.removeAll { $0.id == "p4" }
        case "notice", "appeal":
            hidden = [MeetupAlbumHidden(photo: p7, canAppeal: true, appeal: nil, review: nil)]
        case "appeal-pending":
            hidden = [MeetupAlbumHidden(photo: p7, canAppeal: false, appeal: "这是我的背影。", review: .pending)]
        case "appeal-kept":
            hidden = [MeetupAlbumHidden(photo: p7, canAppeal: false, appeal: "这是我的背影。", review: .keptHidden(reason: "客服看过：照片里的人不同意公开。"))]
        case "appeal-restored":
            hidden = [MeetupAlbumHidden(photo: p7, canAppeal: false, appeal: "这是我的背影。", review: .restored)]
        default: break
        }
        if hidden.first.map({ $0.review != .restored }) == true { photos.removeAll { $0.id == "p7" } }
        var album = MeetupAlbum(meetup: Self.meetup, people: Self.people, photos: photos, viewerID: Self.me,
                                role: host ? .host : .participant, hidden: hidden)
        if state == "host-share" {
            album.share = MeetupAlbumShareLink(shareID: "s1", token: "k7Q2", url: URL(string: "https://example.invalid/a/k7Q2"),
                                               expiresAt: Date().addingTimeInterval(72 * 3600))
        }
        return .ready(album)
    }

    func more(activityID: String, pageNum: Int) async -> MeetupAlbumPageLoad { .rows([], hasMore: false) }

    func remove(photoID: String, kind: MeetupAlbumRemoval) async -> MeetupAlbumWrite {
        try? await Task.sleep(nanoseconds: 400_000_000)
        return .done
    }

    func appeal(photoID: String, text: String) async -> MeetupAlbumWrite {
        try? await Task.sleep(nanoseconds: 500_000_000)
        return MeetupAlbumAppeal.isValid(text) ? .done : .failed
    }

    func upload(_ photo: MeetupAlbumOutgoing, activityID: String, progress: @escaping @MainActor (Double) -> Void) async -> MeetupAlbumUploadResult {
        // upload-failed: the second photo fails once, then goes through on retry.
        let failsNow = state == "upload-failed" && photo.id.hasSuffix("#1") && !failedOnce.contains(photo.id)
        for step in 1...10 {
            try? await Task.sleep(nanoseconds: 120_000_000)
            if Task.isCancelled { return .failed }
            if failsNow, step == 4 {
                failedOnce.insert(photo.id)
                return .failed
            }
            progress(Double(step) / 10)
        }
        // The page deletes its staged copy after the upload; the sample keeps its own, as a server would.
        let kept = FileManager.default.temporaryDirectory.appendingPathComponent("meetup-album-sample-\(UUID().uuidString).jpg")
        try? FileManager.default.copyItem(at: photo.file, to: kept)
        return .done(MeetupAlbumPhoto(id: "up-\(photo.id)", preview: .file(kept), original: .file(kept), takenBy: Self.me,
                                      stop: CheinCopy(zh: "聚会那天", en: "Meetup day"), takenAt: photo.takenAt, mine: true, canDelete: true))
    }

    func createShare(activityID: String, expiresInHours: Int) async -> MeetupAlbumShareLink? {
        try? await Task.sleep(nanoseconds: 400_000_000)
        return MeetupAlbumShareLink(shareID: "s1", token: "k7Q2", url: URL(string: "https://example.invalid/a/k7Q2"),
                                    expiresAt: Date().addingTimeInterval(Double(expiresInHours) * 3600))
    }

    func revokeShare(shareID: String) async -> MeetupAlbumWrite {
        try? await Task.sleep(nanoseconds: 300_000_000)
        return .done
    }
}
#endif
