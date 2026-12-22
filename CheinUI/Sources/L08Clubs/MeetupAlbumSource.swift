import Foundation
import CheinDesign
import CheinRoute

// MARK: - meetup-album data
//
// The album routes are not on the server yet (see the PR, "Needs from the server"). The page reads through
// `MeetupAlbumSource`: the app registers a real one with `CheinData.register(MeetupAlbumSource.self, …)` once the
// routes exist. Until then a real build gets `MeetupAlbumNotOpen`, which reports "not open yet" for every call, so the
// page shows one honest state and never a sample photo or a success that did not happen. The sample source lives
// inside `#if DEBUG` and only runs in previews and CheinHost.

enum MeetupAlbumLoad: Sendable {
    case ready(MeetupAlbum)
    /// The album is private to people who took part.
    case notParticipant(MeetupAlbumMeetup?)
    case signedOut
    case notOpen
    case failed
}

enum MeetupAlbumWrite: Sendable, Equatable {
    case done
    case failed
    case notOpen
}

/// One cleaned photo ready to send: a JPEG on disk with no location data (`MeetupAlbumExport.cleanJPEG`).
struct MeetupAlbumOutgoing: Sendable, Hashable {
    let id: String
    let file: URL
    let takenAt: Date?
}

@MainActor
protocol MeetupAlbumSource: AnyObject {
    func load(meetupID: String?) async -> MeetupAlbumLoad
    /// Delete (own photo), host remove, or take-down request. A take-down hides the photo for everybody at once on
    /// the server; the photographer is told, never who asked.
    func remove(photoID: String, kind: MeetupAlbumRemoval, meetupID: String) async -> MeetupAlbumWrite
    /// Sends one photo. `progress` gets 0…1. Returns the album photo, or nil when it did not arrive.
    func upload(_ photo: MeetupAlbumOutgoing, meetupID: String, progress: @escaping @MainActor (Double) -> Void) async -> MeetupAlbumPhoto?
}

/// Live implementation until the server has the album routes: everything is "not open yet".
@MainActor
final class MeetupAlbumNotOpen: MeetupAlbumSource {
    func load(meetupID: String?) async -> MeetupAlbumLoad { .notOpen }
    func remove(photoID: String, kind: MeetupAlbumRemoval, meetupID: String) async -> MeetupAlbumWrite { .notOpen }
    func upload(_ photo: MeetupAlbumOutgoing, meetupID: String, progress: @escaping @MainActor (Double) -> Void) async -> MeetupAlbumPhoto? { nil }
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

    private static func photo(_ id: String, _ path: String, _ who: String, _ zh: String, _ en: String) -> MeetupAlbumPhoto {
        MeetupAlbumPhoto(id: id, thumb: .asset(path), full: .asset(path), takenBy: who, stop: CheinCopy(zh: zh, en: en), takenAt: nil)
    }

    static let photos: [MeetupAlbumPhoto] = [
        photo("p1", "home-bg.jpg", "u-qiao", "第 1 站 · 老商会", "Stop 1 · Old guild hall"),
        photo("p2", "city-camera.jpg", "u-lin", "第 3 站 · 新天地", "Stop 3 · Xintiandi"),
        photo("p3", "shanghai-slice.jpg", "u-zhou", "第 2 站 · 老公寓", "Stop 2 · Old apartments"),
        photo("p4", "midlife-day.jpg", "u-qiao", "第 3 站 · 新天地", "Stop 3 · Xintiandi"),
        photo("p5", "fe-night.jpg", "u-man", "第 4 站 · 外滩源", "Stop 4 · Rockbund"),
        photo("p6", "flavor-tour.jpg", "u-zhou", "去第 2 站的路上", "On the way to stop 2"),
        photo("p7", "heat-escape.jpg", "u-lin", "第 2 站 · 老公寓", "Stop 2 · Old apartments"),
        photo("p8", "treasure-hunter.jpg", "u-man", "第 1 站 · 老商会", "Stop 1 · Old guild hall"),
        photo("p9", "club_apply_hero.jpg", "u-lin", "第 4 站 · 外滩源", "Stop 4 · Rockbund")
    ]

    static let meetup: MeetupAlbumMeetup = {
        let start = MeetupAlbumSample.date("2026-12-19 14:00")
        return MeetupAlbumMeetup(
            id: "m1219",
            name: CheinCopy(zh: "老楼散步", en: "Old buildings walk"),
            dateLine: CheinCopy(zh: "12月19日 周六", en: "Sat, Dec 19"),
            cover: .asset("shanghai-slice.jpg"),
            start: start,
            end: start?.addingTimeInterval(3.5 * 3600),
            shareURL: nil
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

    func load(meetupID: String?) async -> MeetupAlbumLoad {
        switch state {
        case "loading":
            try? await Task.sleep(nanoseconds: 60 * 1_000_000_000)
            return .failed
        case "error": return .failed
        case "not-participant": return .notParticipant(Self.meetup)
        case "not-open": return .notOpen
        default: break
        }
        var photos = Self.photos
        var role = MeetupAlbumRole.participant
        var hidden: [MeetupAlbumPhoto] = []
        switch state {
        case "empty": photos = []
        case "one-person": photos = photos.filter { $0.takenBy == Self.me }
        case "removed": photos.removeAll { $0.id == "p4" }
        case "host": role = .host
        case "notice":
            hidden = photos.filter { $0.id == "p7" }
            photos.removeAll { $0.id == "p7" }
        default: break
        }
        return .ready(MeetupAlbum(meetup: Self.meetup, people: Self.people, photos: photos, viewerID: Self.me, role: role, hiddenMine: hidden))
    }

    func remove(photoID: String, kind: MeetupAlbumRemoval, meetupID: String) async -> MeetupAlbumWrite {
        try? await Task.sleep(nanoseconds: 400_000_000)
        return .done
    }

    func upload(_ photo: MeetupAlbumOutgoing, meetupID: String, progress: @escaping @MainActor (Double) -> Void) async -> MeetupAlbumPhoto? {
        // upload-failed: the second photo fails once, then goes through on retry.
        let failsNow = state == "upload-failed" && photo.id.hasSuffix("#1") && !failedOnce.contains(photo.id)
        for step in 1...10 {
            try? await Task.sleep(nanoseconds: 120_000_000)
            if Task.isCancelled { return nil }
            if failsNow, step == 4 {
                failedOnce.insert(photo.id)
                return nil
            }
            progress(Double(step) / 10)
        }
        return MeetupAlbumPhoto(id: "up-\(photo.id)", thumb: .file(photo.file), full: .file(photo.file), takenBy: Self.me,
                                stop: CheinCopy(zh: "聚会那天", en: "Meetup day"), takenAt: photo.takenAt)
    }
}
#endif
