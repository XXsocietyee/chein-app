import Foundation
import CheinDesign

// MARK: - meetup-album (聚会相册): values and rules
//
// Prototype: proto/pages/zz-bets-clubs/zz-meetup-album.js (spec handoff/ui2-1222/r2-phones.html #al).
// Everything here is plain logic so the unit tests can run it without a view: who may remove what, the person
// filter, the counts in the cover line, the meetup time window for the add-photos list and the upload queue.

/// Where a photo comes from. Remote photos come from the server; `asset` is a bundled prototype picture used by the
/// DEBUG sample only; `file` is a photo this phone just exported for upload.
enum MeetupAlbumPicture: Hashable, Sendable {
    case remote(URL)
    case asset(String)
    case file(URL)
}

struct MeetupAlbumPhoto: Identifiable, Hashable, Sendable {
    let id: String
    /// Grid and strip size.
    var thumb: MeetupAlbumPicture
    /// One-photo viewer and save.
    var full: MeetupAlbumPicture
    /// The participant who took it (user id).
    var takenBy: String
    /// Stop label (第 3 站 · 新天地 / 去第 2 站的路上).
    var stop: CheinCopy
    var takenAt: Date?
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
    let id: String
    var name: CheinCopy
    var dateLine: CheinCopy
    /// The meetup picture, used as the cover while the album is empty.
    var cover: MeetupAlbumPicture?
    var start: Date?
    var end: Date?
    /// Album link for the share sheet; nil until the server issues one.
    var shareURL: URL?
}

struct MeetupAlbum: Hashable, Sendable {
    var meetup: MeetupAlbumMeetup
    var people: [MeetupAlbumPerson]
    var photos: [MeetupAlbumPhoto]
    /// The signed-in viewer's user id.
    var viewerID: String
    var role: MeetupAlbumRole
    /// The viewer's own photos that were hidden after a take-down request. Only the photographer sees these, with a
    /// way to appeal; nobody is told who asked.
    var hiddenMine: [MeetupAlbumPhoto] = []

    func person(_ id: String) -> MeetupAlbumPerson? { people.first { $0.id == id } }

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
        if lang == .en {
            return "\(date) · \(n) \(n == 1 ? "photo" : "photos") · by \(k) \(k == 1 ? "person" : "people")"
        }
        return "\(date) · \(n) 张 · \(k) 个人拍的"
    }

    /// The photo leaves the album for everybody. Returns the new album; the filter falls back to all when the
    /// filtered person has no photo left.
    func removing(_ photoID: String, filter: String?) -> (album: MeetupAlbum, filter: String?) {
        var next = self
        next.photos.removeAll { $0.id == photoID }
        let keep = filter.flatMap { id in next.photos.contains { $0.takenBy == id } ? id : nil }
        return (next, keep)
    }

    /// The action the more menu offers for one photo.
    func removal(for photo: MeetupAlbumPhoto) -> MeetupAlbumRemoval {
        MeetupAlbumRemoval.kind(takenBy: photo.takenBy, viewer: viewerID, role: role)
    }
}

/// Who may remove what. The photographer deletes their own photo, the host removes any photo, and anybody else
/// who took part asks for a take-down: hidden from everybody at once, the photographer is told, never who asked.
enum MeetupAlbumRemoval: Hashable, Sendable {
    case delete
    case hostRemove
    case takeDown

    static func kind(takenBy: String, viewer: String, role: MeetupAlbumRole) -> MeetupAlbumRemoval {
        if takenBy == viewer { return .delete }
        return role == .host ? .hostRemove : .takeDown
    }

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
    }

    let id: String
    var phase: Phase = .waiting

    var progress: Double {
        switch phase {
        case .waiting, .failed: 0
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
    var isFinished: Bool { doneCount == items.count }
    var isRunning: Bool {
        items.contains { item in
            switch item.phase {
            case .waiting, .sending: return true
            case .done, .failed: return false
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

    /// Retry puts failed photos back in line; finished photos are not sent twice.
    mutating func retry(_ ids: [String]? = nil) {
        let targets = Set(ids ?? failedIDs)
        for i in items.indices where targets.contains(items[i].id) && items[i].phase == .failed {
            items[i].phase = .waiting
        }
    }
}
