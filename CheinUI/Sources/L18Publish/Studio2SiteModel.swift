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
    /// The newest checks and hours. Every change lands here first and is then written in order; nothing read from
    /// disk after the first load ever replaces it.
    @Published private(set) var site = Studio2SiteFile()
    @Published private(set) var now = Date()
    /// The door that was just checked: drawn grey until the list is on screen again, then it turns to colour.
    @Published var justChecked: String?
    @Published private(set) var saveFailed = false
    /// DEBUG / CheinHost sample: nothing is written.
    private(set) var isSample = false
    private(set) var samplePictures: [String: String] = [:]
    private var store: Studio2SiteStore?
    private var drafts: Studio2DraftStore?
    private var photos: [String: Data] = [:]
    private var started = false
    /// The account whose folder is on screen. Another account signing in loads its own folder.
    private var loadedAccount: String?
    /// The write queue: one write at a time, in the order the changes were made.
    private var writes: Task<Void, Never>?
    /// Tests only: the signed-in account instead of the registered `Studio2Account`.
    var accountOverride: String?
    private let root: URL?
    /// Tests only: runs in the write queue before each write (a slow disk).
    var beforeWrite: (@Sendable () async -> Void)?

    /// `accountID` and `root` are for tests; the app uses the registered `Studio2Account` and Application Support.
    init(draftID: String, accountID: String? = nil, root: URL? = nil) {
        self.draftID = draftID
        self.accountOverride = accountID
        self.root = root
    }

    // MARK: load

    /// The page appeared. The first time: load with the skeleton. Coming back (from the hours page, the editor, a
    /// visit): read the draft again quietly, after the pending writes, without touching the checks and hours.
    func appear(state: String = "normal") async {
        if started {
            if accountChanged {
                await load(state: state)
            } else {
                await refresh()
            }
            return
        }
        started = true
        await load(state: state)
    }

    /// The signed-in account now: the test override, the registered `Studio2Account`, or nil.
    private var currentAccount: String? {
        if let accountOverride { return accountOverride }
        return CheinData.resolve(Studio2Account.self)?.id()
    }

    /// True when the doors on screen belong to another account than the one signed in now.
    var accountChanged: Bool {
        guard !isSample, started, phase != .loading else { return false }
        return currentAccount != loadedAccount
    }

    func load(state: String = "normal") async {
        phase = .loading
        now = Date()
        // Nothing of the previous account stays on screen or in memory.
        draft = Studio2Draft()
        site = Studio2SiteFile()
        photos = [:]
        store = nil
        drafts = nil
        justChecked = nil
        loadedAccount = nil
        let accountID: String
        if let accountOverride {
            accountID = accountOverride
        } else {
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
            guard let id = account.id() else {
                phase = .signedOut
                return
            }
            accountID = id
        }
        guard !draftID.isEmpty else {
            phase = .missing
            return
        }
        do {
            let drafts = try Studio2DraftStore(accountID: accountID, root: root)
            let site = try Studio2SiteStore(accountID: accountID, draftID: draftID, root: root)
            store = site
            self.drafts = drafts
            loadedAccount = accountID
            await writes?.value
            let id = draftID
            let loaded = try await Task.detached { () -> (Studio2Draft?, Studio2SiteFile) in
                (try drafts.load(id), try site.load())
            }.value
            guard let found = loaded.0 else {
                draftGone(site)
                return
            }
            draft = found
            self.site = loaded.1
            photos = [:]
            phase = .ready
            prune()
        } catch {
            phase = .unreadable
        }
    }

    /// Coming back: the draft may have changed (a place moved, a chapter deleted). The checks stay as they are in
    /// memory; only what no longer belongs to the draft is dropped.
    func refresh() async {
        guard phase == .ready, !isSample, let drafts, let store else { return }
        await writes?.value
        let id = draftID
        do {
            guard let found = try await Task.detached(operation: { try drafts.load(id) }).value else {
                draftGone(store)
                return
            }
            draft = found
            now = Date()
            prune()
        } catch {
            // Unreadable for a moment: keep showing what is there.
        }
    }

    private func prune() {
        var next = site
        let dropped = next.prune(to: draft)
        guard next != site, let store else { return }
        site = next
        let file = next
        enqueue {
            try store.save(file)
            dropped.forEach(store.removePhoto)
        }
    }

    /// The draft is gone: its checks and photos go with it.
    private func draftGone(_ store: Studio2SiteStore) {
        phase = .missing
        enqueue { try store.deleteAll() }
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

    /// Runs `work` after every earlier write; true when it did not throw.
    @discardableResult
    private func enqueue(_ work: @escaping @Sendable () throws -> Void) -> Task<Bool, Never> {
        let previous = writes
        let hook = beforeWrite
        let task = Task.detached { () -> Bool in
            await previous?.value
            await hook?()
            do {
                try work()
                return true
            } catch {
                return false
            }
        }
        writes = Task { _ = await task.value }
        return task
    }

    /// Keeps the visit: the cleaned photo, the answers and the time. 看不到了 keeps it too, as not counting.
    /// The door changes at once; when the phone cannot write it, the change is taken back and false is returned
    /// (the page then says so and keeps the visit open).
    func keep(_ visit: Studio2SiteVisit) async -> Bool {
        if accountChanged {
            // Never write one account's visit into another account's folder.
            await load()
            return false
        }
        guard let door = chapter(visit.chapterID), let place = door.chapter.place else { return false }
        let chapterID = door.chapter.id
        let key = Studio2SiteLogic.placeKey(place)
        let previousCheck = site.checks[chapterID]
        let previousHours = site.hours[chapterID]
        let name = (visit.photo != nil && !isSample) ? (try? Studio2SiteStore.photoName(chapterID: chapterID)) : nil
        let check = Studio2SiteCheck(chapterID: chapterID, placeKey: key, checkedAt: Date(), photoFile: name,
                                     answers: visit.answers, answerGone: visit.answerGone)
        site.checks[chapterID] = check
        // 轮椅进得去吗？ fills the hours page's 轮椅 when the author has not set it.
        var hours = site.hours(for: door.chapter)
        if hours.wheelchair == nil, let wheel = visit.answers[.wheelchair] {
            hours.wheelchair = wheel ? .level : .steps
            site.hours[chapterID] = .init(placeKey: key, hours: hours)
        }
        if let name, let photo = visit.photo { photos[name] = photo }
        now = Date()
        justChecked = visit.answerGone ? nil : chapterID
        if isSample {
            if let picture = visit.samplePicture { samplePictures[chapterID] = picture }
            return true
        }
        guard let store else {
            undo(chapterID, check: check, previousCheck: previousCheck, previousHours: previousHours)
            return false
        }
        let file = site
        let photo = visit.photo
        let old = previousCheck?.photoFile
        let ok = await enqueue {
            if let name, let photo { try store.savePhoto(photo, named: name) }
            try store.save(file)
            if let old, old != name { store.removePhoto(old) }
        }.value
        if ok {
            saveFailed = false
        } else {
            if let name { photos[name] = nil }
            undo(chapterID, check: check, previousCheck: previousCheck, previousHours: previousHours)
        }
        return ok
    }

    private func undo(_ chapterID: String, check: Studio2SiteCheck, previousCheck: Studio2SiteCheck?, previousHours: Studio2SiteFile.HoursEntry?) {
        // Only what this save changed, and only if nothing newer replaced it meanwhile.
        if site.checks[chapterID] == check {
            site.checks[chapterID] = previousCheck
            site.hours[chapterID] = previousHours
        }
        if justChecked == chapterID { justChecked = nil }
        saveFailed = true
    }

    func keepHours(_ hours: Studio2SiteHours, chapterID: String) async -> Bool {
        if accountChanged {
            await load()
            return false
        }
        guard let door = chapter(chapterID), let place = door.chapter.place else { return false }
        let previous = site.hours[chapterID]
        let entry = Studio2SiteFile.HoursEntry(placeKey: Studio2SiteLogic.placeKey(place), hours: hours)
        site.hours[chapterID] = entry
        if isSample { return true }
        guard let store else {
            site.hours[chapterID] = previous
            saveFailed = true
            return false
        }
        let file = site
        let ok = await enqueue { try store.save(file) }.value
        if ok {
            saveFailed = false
        } else {
            if site.hours[chapterID] == entry { site.hours[chapterID] = previous }
            saveFailed = true
        }
        return ok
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
                                     filled: Studio2SiteLogic.everyDay,
                                     arrive: 15 * 60 + 20, rainPlace: "二楼走廊", standAt: "门口右手边", wheelchair: .oneStep)
        if state == "closed" { hours.arrive = 22 * 60 + 40 }
        site.hours["c3"] = .init(placeKey: Studio2SiteLogic.placeKey(places[2]), hours: hours)
        let pictures = ["c1": "gameplay/xm-sh-bulgari.jpg", "c2": "gameplay/xm-sh-peninsula.jpg",
                        "c3": "gameplay/xm-sh-rockbund.jpg", "c4": "city-camera.jpg"]
        return (draft, site, pictures)
    }
    #endif
}
