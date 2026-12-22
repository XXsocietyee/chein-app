import CheinRoute
import Foundation
import SwiftUI

/// One visit at the door, from the photo to the last answer. Nothing is written until 存好 (or 看不到了).
struct Studio2SiteVisit: Identifiable, Equatable {
    let chapterID: String
    let number: Int
    let title: String
    let questions: [Studio2SiteQuestion]
    /// 0 = the photo; 1…questions.count = that question; past the last = the summary.
    var step = 0
    var photo: Data?
    /// DEBUG sample only: a bundled picture instead of a photo.
    var samplePicture: String?
    var answers: [Studio2SiteQuestion: Bool] = [:]
    var answerGone = false
    var cameraRefused = false

    var id: String { chapterID }
    var hasPhoto: Bool { photo != nil || samplePicture != nil }
    var isDone: Bool { !answerGone && step > questions.count }
    var question: Studio2SiteQuestion? { step >= 1 && step <= questions.count ? questions[step - 1] : nil }

    /// Records an answer and moves on; 看不到了 on the first question ends the visit.
    mutating func answer(_ yes: Bool) {
        guard !answerGone, let question else { return }
        answers[question] = yes
        if question == .answerVisible && !yes {
            answerGone = true
            return
        }
        step += 1
    }

    mutating func retake() {
        step = 0
        photo = nil
        samplePicture = nil
        answers = [:]
        answerGone = false
    }
}

@MainActor
final class Studio2SiteModel: ObservableObject {
    enum Phase: Equatable {
        case loading, ready, signedOut, missing, unreadable
    }

    let draftID: String
    @Published private(set) var phase: Phase = .loading
    @Published private(set) var draft = Studio2Draft()
    @Published private(set) var site = Studio2SiteFile()
    @Published private(set) var now = Date()
    /// The door that was just checked: it is drawn grey first and turns to colour.
    @Published var justChecked: String?
    @Published private(set) var saveFailed = false
    /// DEBUG / CheinHost sample: nothing is written.
    private(set) var isSample = false
    private(set) var samplePictures: [String: String] = [:]
    private var store: Studio2SiteStore?
    private var photos: [String: Data] = [:]

    init(draftID: String) {
        self.draftID = draftID
    }

    // MARK: load

    func load(state: String = "normal") async {
        phase = .loading
        now = Date()
        guard let account = CheinData.resolve(Studio2Account.self) else {
            #if DEBUG
            if CheinData.samplesAllowed {
                showSample(state)
                return
            }
            #endif
            phase = .signedOut
            return
        }
        guard let accountID = account.id() else {
            phase = .signedOut
            return
        }
        guard !draftID.isEmpty else {
            phase = .missing
            return
        }
        do {
            let drafts = try Studio2DraftStore(accountID: accountID)
            let site = try Studio2SiteStore(accountID: accountID, draftID: draftID)
            store = site
            let id = draftID
            let loaded = try await Task.detached { () -> (Studio2Draft?, Studio2SiteFile) in
                (try drafts.load(id), try site.load())
            }.value
            guard let found = loaded.0 else {
                // The draft is gone: its checks and photos go with it.
                try? site.deleteAll()
                phase = .missing
                return
            }
            var file = loaded.1
            let dropped = file.prune(to: found)
            if !dropped.isEmpty || file != loaded.1 {
                dropped.forEach(site.removePhoto)
                try? site.save(file)
            }
            draft = found
            self.site = file
            photos = [:]
            phase = .ready
        } catch {
            phase = .unreadable
        }
    }

    // MARK: reading

    var doors: [Studio2SiteDoor] { Studio2SiteLogic.doors(draft) }

    var missing: Int { Studio2SiteLogic.missing(draft, checks: site.checks, now: now) }

    func status(_ chapter: Studio2Chapter) -> Studio2SiteStatus {
        Studio2SiteLogic.status(of: chapter, check: site.checks[chapter.id], now: now)
    }

    func photo(for chapter: Studio2Chapter) -> Data? {
        guard let name = site.checks[chapter.id]?.photoFile else { return nil }
        if let cached = photos[name] { return cached }
        let data = store?.photo(name)
        if let data { photos[name] = data }
        return data
    }

    func chapter(_ id: String) -> Studio2SiteDoor? {
        doors.first { $0.chapter.id == id }
    }

    func hours(_ chapterID: String) -> Studio2SiteHours {
        guard let chapter = chapter(chapterID)?.chapter else { return .fresh }
        return site.hours(for: chapter)
    }

    func visit(for chapterID: String) -> Studio2SiteVisit? {
        guard let door = chapter(chapterID) else { return nil }
        return Studio2SiteVisit(chapterID: door.chapter.id, number: door.number, title: door.chapter.title,
                                questions: Studio2SiteLogic.questions(for: door.chapter))
    }

    // MARK: writing

    /// Keeps the visit: the cleaned photo, the answers and the time. 看不到了 keeps it too, as not counting.
    /// Returns false when the phone could not write it (the page then says so and keeps the visit open).
    func keep(_ visit: Studio2SiteVisit) async -> Bool {
        guard let door = chapter(visit.chapterID), let place = door.chapter.place else { return false }
        let at = Date()
        var check = Studio2SiteCheck(chapterID: door.chapter.id, placeKey: Studio2SiteLogic.placeKey(place), checkedAt: at,
                                     photoFile: nil, answers: visit.answers, answerGone: visit.answerGone)
        var next = site
        let previous = next.checks[door.chapter.id]?.photoFile
        if isSample {
            check.photoFile = nil
            if let picture = visit.samplePicture { samplePictures[door.chapter.id] = picture }
            next.checks[door.chapter.id] = check
            apply(next, checked: visit.answerGone ? nil : door.chapter.id)
            return true
        }
        guard let store else { return false }
        do {
            let chapterID = door.chapter.id
            let photo = visit.photo
            let name = try await Task.detached { () -> String? in
                try photo.map { try store.savePhoto($0, chapterID: chapterID) }
            }.value
            check.photoFile = name
            next.checks[chapterID] = check
            let file = next
            try await Task.detached { try store.save(file) }.value
            if let previous, previous != name { store.removePhoto(previous) }
            if let name, let photo { photos[name] = photo }
            saveFailed = false
            apply(next, checked: visit.answerGone ? nil : chapterID)
            return true
        } catch {
            saveFailed = true
            return false
        }
    }

    func keepHours(_ hours: Studio2SiteHours, chapterID: String) async -> Bool {
        guard let door = chapter(chapterID), let place = door.chapter.place else { return false }
        var next = site
        next.hours[chapterID] = .init(placeKey: Studio2SiteLogic.placeKey(place), hours: hours)
        if isSample {
            site = next
            return true
        }
        guard let store else { return false }
        do {
            let file = next
            try await Task.detached { try store.save(file) }.value
            site = next
            saveFailed = false
            return true
        } catch {
            saveFailed = true
            return false
        }
    }

    private func apply(_ next: Studio2SiteFile, checked chapterID: String?) {
        now = Date()
        site = next
        justChecked = chapterID
    }

    // MARK: sample (DEBUG / CheinHost only)

    #if DEBUG
    private func showSample(_ state: String) {
        isSample = true
        let sample = Self.sample(state)
        draft = sample.draft
        site = sample.site
        samplePictures = sample.pictures
        now = Date()
        phase = state == "loading" ? .loading : state == "error" ? .unreadable : .ready
    }

    static func sample(_ state: String) -> (draft: Studio2Draft, site: Studio2SiteFile, pictures: [String: String]) {
        func text(_ value: String) -> Studio2Block { .text(Studio2Paragraph(runs: [Studio2Run(value)])) }
        let places = [
            Studio2Place(name: "外滩源 33 号", address: "中山东一路 33 号", latitude: 31.2428, longitude: 121.4893),
            Studio2Place(name: "海关大楼", address: "中山东一路 13 号", latitude: 31.2377, longitude: 121.4906),
            Studio2Place(name: "圆明园路", address: "近北京东路", latitude: 31.2425, longitude: 121.4878, radius: 30),
            Studio2Place(name: "外白渡桥", address: "中山东一路、北苏州路口", latitude: 31.2449, longitude: 121.4904),
        ]
        if state == "no-place" {
            return (Studio2Draft(id: "sample", title: "雨夜的来信", chapters: [Studio2Chapter(id: "c1", title: "序章", blocks: [text("雨停的时候，你捡到一封没有署名的信。")])]), Studio2SiteFile(), [:])
        }
        let draft = Studio2Draft(id: "sample", title: "雨夜的来信", chapters: [
            Studio2Chapter(id: "c1", title: "外滩源", place: places[0], blocks: [.placeGate, text("门口捡到一封没有署名的信。")]),
            Studio2Chapter(id: "c2", title: "钟楼下", place: places[1], blocks: [.placeGate, .puzzle(Studio2Puzzle(question: "楼顶的大钟有几面？", answers: ["4"]))]),
            Studio2Chapter(id: "c3", title: "靠窗的位子", place: places[2], blocks: [.placeGate, .puzzle(Studio2Puzzle(question: "门牌上写的是几号？", answers: ["21"]))]),
            Studio2Chapter(id: "c4", title: "外白渡桥", place: places[3], blocks: [.placeGate, text("桥上的风很大。")]),
        ])
        let day: TimeInterval = 86_400
        func check(_ i: Int, daysAgo: Double) -> Studio2SiteCheck {
            Studio2SiteCheck(chapterID: draft.chapters[i].id, placeKey: Studio2SiteLogic.placeKey(places[i]),
                             checkedAt: Date().addingTimeInterval(-daysAgo * day), photoFile: nil,
                             answers: [.crowd: true, .sign: true, .wheelchair: false])
        }
        var site = Studio2SiteFile()
        site.checks["c1"] = check(0, daysAgo: 3)
        site.checks["c2"] = check(1, daysAgo: 3)
        switch state {
        case "all-checked":
            site.checks["c3"] = check(2, daysAgo: 1)
            site.checks["c4"] = check(3, daysAgo: 1)
        case "expired":
            site.checks["c3"] = check(2, daysAgo: 34)
            site.checks["c4"] = check(3, daysAgo: 2)
        default:
            site.checks["c3"] = check(2, daysAgo: 34)
        }
        var hours = Studio2SiteHours(days: [nil] + Array(repeating: Studio2SiteDay(open: 600, close: 1260), count: 4)
                                         + [Studio2SiteDay(open: 540, close: 1320), Studio2SiteDay(open: 540, close: 1080)],
                                     arrive: 15 * 60 + 20, rainPlace: "二楼走廊", standAt: "门口右手边", wheelchair: .oneStep)
        if state == "closed" { hours.arrive = 22 * 60 + 40 }
        site.hours["c3"] = .init(placeKey: Studio2SiteLogic.placeKey(places[2]), hours: hours)
        let pictures = ["c1": "gameplay/xm-sh-bulgari.jpg", "c2": "gameplay/xm-sh-peninsula.jpg",
                        "c3": "gameplay/xm-sh-rockbund.jpg", "c4": "city-camera.jpg"]
        return (draft, site, pictures)
    }
    #endif
}
