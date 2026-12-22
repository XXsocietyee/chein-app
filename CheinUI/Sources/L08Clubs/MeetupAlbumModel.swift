import Foundation
import CheinDesign

// MARK: - meetup-album (聚会相册): values and rules
//
// Prototype: proto/pages/zz-bets-clubs/zz-meetup-album.js (PR #684), spec handoff/ui2-1222/r2-phones.html #al, rules
// handoff/ui2-1222/R2-RULES.md (12-22 review: no save-all, appeal in the app, only the host shares).
// Everything here is plain logic so the unit tests can run it without a view. The server decides what each person may
// do with a photo (`canDelete`, `canRequestTakedown`); the page only turns those flags into buttons.

/// Where a picture comes from. Remote pictures are signed server links that expire (`urlExpiresAt`); `asset` is a bundled
/// prototype picture used by the DEBUG sample only; `file` is a photo this phone just exported for upload.
enum MeetupAlbumPicture: Hashable, Sendable {
    case remote(URL)
    case asset(String)
    case file(URL)
}

struct MeetupAlbumPhoto: Identifiable, Hashable, Sendable {
    let id: String
    /// `previewUrl`: grid, strip and viewer.
    var preview: MeetupAlbumPicture
    /// `originalUrl`: only on the viewer's own photos, for 存到手机.
    var original: MeetupAlbumPicture?
    /// `photographer.memberId`.
    var takenBy: String
    /// `stop.name` (第 3 站 · 新天地), or the meetup day when the photo matched no stop.
    var stop: CheinCopy
    var stopID: String?
    var takenAt: Date?
    var width: Int?
    var height: Int?
    var mine: Bool
    var canDelete: Bool
    var canRequestTakedown: Bool
    /// The preview / original links stop working after this.
    var urlExpiresAt: Date?

    init(id: String, preview: MeetupAlbumPicture, original: MeetupAlbumPicture? = nil, takenBy: String, stop: CheinCopy,
         stopID: String? = nil, takenAt: Date? = nil, width: Int? = nil, height: Int? = nil, mine: Bool = false,
         canDelete: Bool = false, canRequestTakedown: Bool = false, urlExpiresAt: Date? = nil) {
        self.id = id
        self.preview = preview
        self.original = original
        self.takenBy = takenBy
        self.stop = stop
        self.stopID = stopID
        self.takenAt = takenAt
        self.width = width
        self.height = height
        self.mine = mine
        self.canDelete = canDelete
        self.canRequestTakedown = canRequestTakedown
        self.urlExpiresAt = urlExpiresAt
    }
}

struct MeetupAlbumPerson: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    /// Remote URL or bundled prototype path; empty draws the first letter.
    var avatar: String
}

/// What the viewer is in this meetup. Only participants see the album at all.
enum MeetupAlbumRole: Hashable, Sendable {
    case participant
    case host
}

struct MeetupAlbumMeetup: Hashable, Sendable {
    /// `activityId`.
    let id: String
    var name: CheinCopy
    var dateLine: CheinCopy
    /// The meetup picture, used as the cover while the album is empty.
    var cover: MeetupAlbumPicture?
    var start: Date?
    var end: Date?
}

/// A share link the host made (`/share/create`). It opens only for people who took part and can be withdrawn.
struct MeetupAlbumShareLink: Hashable, Sendable {
    let shareID: String
    let token: String
    /// The link to send; nil until the app knows the share base URL (then there is nothing to send yet).
    let url: URL?
    let expiresAt: Date?
}

/// One of the viewer's own photos that was hidden after a take-down request (`/mine`). Only the photographer sees it.
struct MeetupAlbumHidden: Identifiable, Hashable, Sendable {
    enum Review: Hashable, Sendable {
        case pending
        case keptHidden(reason: String)
        case restored
    }

    var photo: MeetupAlbumPhoto
    var canAppeal: Bool
    /// The appeal text, once sent.
    var appeal: String?
    var review: Review?
    var id: String { photo.id }

    var title: CheinCopy {
        review == .restored ? CheinCopy(zh: "照片已恢复", en: "Photo restored") : CheinCopy(zh: "一张照片已隐藏", en: "A photo was hidden")
    }

    var status: CheinCopy {
        switch review {
        case .pending: return CheinCopy(zh: "申诉正在看", en: "Appeal under review")
        case .keptHidden: return CheinCopy(zh: "不恢复", en: "Stays hidden")
        case .restored: return CheinCopy(zh: "已恢复", en: "Restored")
        case nil: return canAppeal ? CheinCopy(zh: "可以申诉", en: "You can appeal") : CheinCopy(zh: "已隐藏", en: "Hidden")
        }
    }

    /// After an appeal is sent the review is pending; one appeal per photo.
    func appealed(_ text: String) -> MeetupAlbumHidden {
        var next = self
        next.appeal = MeetupAlbumAppeal.trimmed(text)
        next.canAppeal = false
        next.review = .pending
        return next
    }
}

/// The appeal text: 1 to 500 characters after trimming, once per hidden photo.
enum MeetupAlbumAppeal {
    static let limit = 500

    static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isValid(_ text: String) -> Bool {
        let t = trimmed(text)
        return !t.isEmpty && t.count <= limit
    }
}

/// Upload limits from the server contract.
enum MeetupAlbumLimits {
    static let maxBytes = 15 * 1024 * 1024
    static let maxPixels = 40_000_000
    static let perPerson = 100
    static let pageSize = 50

    /// How many more photos this person may add.
    static func remaining(alreadyAdded: Int) -> Int { max(0, perPerson - alreadyAdded) }

    static func accepts(bytes: Int, width: Int, height: Int) -> Bool {
        bytes > 0 && bytes <= maxBytes && width > 0 && height > 0 && width * height <= maxPixels
    }
}

/// What the ⋯ menu offers for one photo.
struct MeetupAlbumPhotoActions: Hashable, Sendable {
    /// 存到手机: own photos only, and only when the server sent the original.
    var save: Bool
    var removal: MeetupAlbumRemoval?

    var isEmpty: Bool { !save && removal == nil }

    /// Other people's photos can only be looked at: no save. The server's flags decide removal: delete on your own
    /// photo, remove for the host on someone else's, ask for a take-down otherwise.
    static func of(_ photo: MeetupAlbumPhoto) -> MeetupAlbumPhotoActions {
        let removal: MeetupAlbumRemoval?
        if photo.canDelete {
            removal = photo.mine ? .delete : .hostRemove
        } else if photo.canRequestTakedown, !photo.mine {
            removal = .takeDown
        } else {
            removal = nil
        }
        return MeetupAlbumPhotoActions(save: photo.mine && photo.original != nil, removal: removal)
    }
}

struct MeetupAlbum: Hashable, Sendable {
    var meetup: MeetupAlbumMeetup
    var people: [MeetupAlbumPerson]
    var photos: [MeetupAlbumPhoto]
    /// The signed-in viewer's member id.
    var viewerID: String
    var role: MeetupAlbumRole
    /// The viewer's own hidden photos with their appeal state.
    var hidden: [MeetupAlbumHidden] = []
    /// More pages on the server (`hasMore`).
    var hasMore = false
    var nextPage = 2
    /// The host's live share link, if any.
    var share: MeetupAlbumShareLink?

    func person(_ id: String) -> MeetupAlbumPerson? { people.first { $0.id == id } }

    /// Only the host shares the album.
    var canShare: Bool { role == .host }

    /// How many photos the viewer already added (for the 100-per-person limit).
    var mineCount: Int { photos.filter(\.mine).count + hidden.filter { $0.review != .restored }.count }

    /// People who have at least one photo, in the album's people order.
    var photographers: [MeetupAlbumPerson] {
        let ids = Set(photos.map(\.takenBy))
        return people.filter { ids.contains($0.id) }
    }

    /// Tapping a person shows only their photos; nil shows all.
    func photos(by personID: String?) -> [MeetupAlbumPhoto] {
        guard let personID else { return photos }
        return photos.filter { $0.takenBy == personID }
    }

    /// Tap a person to filter, tap the same person again to show all.
    static func toggled(_ current: String?, tapped: String) -> String? {
        current == tapped ? nil : tapped
    }

    /// The cover line: 12月19日 周六 · 9 张 · 4 个人拍的.
    func coverLine(_ lang: CheinLang) -> String {
        let date = meetup.dateLine.text(lang)
        if photos.isEmpty {
            return lang == .en ? "\(date) · No photos yet" : "\(date) · 还没有照片"
        }
        let n = photos.count
        let k = photographers.count
        let more = hasMore ? "+" : ""
        if lang == .en {
            return "\(date) · \(n)\(more) \(n == 1 ? "photo" : "photos") · by \(k) \(k == 1 ? "person" : "people")"
        }
        return "\(date) · \(n)\(more) 张 · \(k) 个人拍的"
    }

    /// Signed links last 10 minutes: reload the list once any shown link has expired.
    func needsReload(now: Date) -> Bool {
        photos.contains { ($0.urlExpiresAt ?? .distantFuture) <= now }
    }

    /// The next page appended, without duplicates. `advance: false` re-reads a page already counted (after a removal
    /// shifted the server's pages) and keeps the page number.
    func appending(_ rows: [MeetupAlbumPhoto], hasMore: Bool, advance: Bool = true) -> MeetupAlbum {
        var next = self
        let known = Set(photos.map(\.id))
        next.photos += rows.filter { !known.contains($0.id) }
        next.hasMore = hasMore
        if advance { next.nextPage += 1 }
        return next
    }

    /// The photo leaves the album for everybody. Returns the new album; the filter falls back to all when the
    /// filtered person has no photo left.
    func removing(_ photoID: String, filter: String?) -> (album: MeetupAlbum, filter: String?) {
        var next = self
        next.photos.removeAll { $0.id == photoID }
        let keep = filter.flatMap { id in next.photos.contains { $0.takenBy == id } ? id : nil }
        return (next, keep)
    }
}

/// Delete (own photo), host remove, or take-down request. A take-down hides the photo for everybody at once; the
/// photographer is told, never who asked.
enum MeetupAlbumRemoval: Hashable, Sendable {
    case delete
    case hostRemove
    case takeDown

    var menuTitle: CheinCopy {
        switch self {
        case .delete: CheinCopy(zh: "删除", en: "Delete")
        case .hostRemove: CheinCopy(zh: "移除", en: "Remove")
        case .takeDown: CheinCopy(zh: "照片里有我，请撤下", en: "I'm in it, take it down")
        }
    }

    var sheetTitle: CheinCopy {
        switch self {
        case .delete: CheinCopy(zh: "删除这张照片？", en: "Delete this photo?")
        case .hostRemove: CheinCopy(zh: "移除这张照片？", en: "Remove this photo?")
        case .takeDown: CheinCopy(zh: "撤下这张照片？", en: "Take this photo down?")
        }
    }

    func sheetLines(photographer name: String) -> [CheinCopy] {
        switch self {
        case .delete:
            return [CheinCopy(zh: "大家都看不到了。", en: "Nobody will see it anymore.")]
        case .hostRemove:
            return [CheinCopy(zh: "大家马上看不到它。", en: "It's hidden from everyone right away."),
                    CheinCopy(zh: "\(name)会收到通知。", en: "\(name) will be told.")]
        case .takeDown:
            return [CheinCopy(zh: "大家马上看不到它。", en: "It's hidden from everyone right away."),
                    CheinCopy(zh: "\(name)会收到通知，不会知道是谁提的。", en: "\(name) will be told, but not who asked.")]
        }
    }

    var confirmTitle: CheinCopy {
        switch self {
        case .delete: CheinCopy(zh: "删除", en: "Delete")
        case .hostRemove: CheinCopy(zh: "移除", en: "Remove")
        case .takeDown: CheinCopy(zh: "照片里有我，撤下", en: "I'm in it, take it down")
        }
    }

    var doneLine: CheinCopy {
        switch self {
        case .delete: CheinCopy(zh: "已删除", en: "Deleted")
        case .hostRemove: CheinCopy(zh: "已移除", en: "Removed")
        case .takeDown: CheinCopy(zh: "已撤下，大家都看不到了", en: "Taken down. Nobody can see it now")
        }
    }
}

/// The meetup time window: photos taken in it are listed first when adding photos.
struct MeetupAlbumWindow: Hashable, Sendable {
    var start: Date
    var end: Date
    /// Photos a little before the start or after the end still count (people arrive early and linger).
    var slack: TimeInterval = 30 * 60

    func contains(_ date: Date) -> Bool {
        date >= start.addingTimeInterval(-slack) && date <= end.addingTimeInterval(slack)
    }

    /// In-window photos first (oldest first, the order they were taken), then the rest (newest first). Photos with no
    /// date go last.
    func ordered<T>(_ items: [T], date: (T) -> Date?) -> (inWindow: [T], other: [T]) {
        var inside: [(T, Date)] = []
        var outside: [(T, Date)] = []
        var undated: [T] = []
        for item in items {
            guard let d = date(item) else { undated.append(item); continue }
            if contains(d) { inside.append((item, d)) } else { outside.append((item, d)) }
        }
        inside.sort { $0.1 < $1.1 }
        outside.sort { $0.1 > $1.1 }
        return (inside.map { $0.0 }, outside.map { $0.0 } + undated)
    }
}

/// One photo on its way up. The queue keeps the order the author picked.
struct MeetupAlbumUpload: Identifiable, Hashable, Sendable {
    enum Phase: Hashable, Sendable {
        case waiting
        case sending(Double)
        case done(MeetupAlbumPhoto)
        case failed
        /// Over 15 MB or 40 MP after export; retry does not help.
        case tooLarge
    }

    let id: String
    var phase: Phase = .waiting

    var progress: Double {
        switch phase {
        case .waiting, .failed, .tooLarge: 0
        case .sending(let p): min(max(p, 0), 1)
        case .done: 1
        }
    }
}

struct MeetupAlbumUploadQueue: Hashable, Sendable {
    var items: [MeetupAlbumUpload]

    init(ids: [String]) {
        items = ids.map { MeetupAlbumUpload(id: $0) }
    }

    var doneCount: Int { items.filter { if case .done = $0.phase { return true } else { return false } }.count }
    var failedIDs: [String] { items.filter { $0.phase == .failed }.map(\.id) }
    /// Done, or rejected for size: nothing more will happen to it.
    var isFinished: Bool { items.allSatisfy { if case .done = $0.phase { return true } else { return $0.phase == .tooLarge } } }
    var isRunning: Bool {
        items.contains { item in
            switch item.phase {
            case .waiting, .sending: return true
            case .done, .failed, .tooLarge: return false
            }
        }
    }
    var added: [MeetupAlbumPhoto] {
        items.compactMap { if case .done(let photo) = $0.phase { return photo } else { return nil } }
    }

    mutating func set(_ id: String, _ phase: MeetupAlbumUpload.Phase) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].phase = phase
    }

    /// Retry puts failed photos back in line; finished or too-large photos are not sent again.
    mutating func retry(_ ids: [String]? = nil) {
        let targets = Set(ids ?? failedIDs)
        for i in items.indices where targets.contains(items[i].id) && items[i].phase == .failed {
            items[i].phase = .waiting
        }
    }
}
