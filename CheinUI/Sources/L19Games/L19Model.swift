import CheinRoute
import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

extension L19Stop: Identifiable {}

struct L19Look: Equatable, Codable {
    var family: String
    var palette: String
    var font: String
    var background: String
    var size: Int
    var reduceMotion: Bool

    private var valid: Bool {
        (14...22).contains(size) && L19LookTable.families.contains { $0.0 == family }
            && L19LookTable.palettes(for: family).contains { $0.0 == palette }
            && L19LookTable.fonts.contains { $0.0 == font }
            && L19LookTable.backgrounds.contains { $0.0 == background }
    }

    func save(for themeID: String, in defaults: UserDefaults = .standard) -> Bool {
        guard valid, let data = try? JSONEncoder().encode(self) else { return false }
        defaults.set(data, forKey: "local.game.look.\(themeID)")
        return Self.saved(for: themeID, in: defaults) == self
    }

    static func saved(for themeID: String, in defaults: UserDefaults = .standard) -> Self? {
        guard let data = defaults.data(forKey: "local.game.look.\(themeID)"),
              let look = try? JSONDecoder().decode(Self.self, from: data), look.valid else { return nil }
        return look
    }

    static func author(for theme: L19Theme) -> L19Look {
        L19Look(family: theme.family, palette: theme.palette, font: theme.font, background: "auto", size: 17, reduceMotion: false)
    }
}

/// One in-lane step, pushed onto the navigation stack so the system back pops just that step (NATIVE-RULES R1).
struct L19Frame: Hashable {
    var id = UUID()
    var pageID: String
    var state: String
    var params: [String: String] = [:]
}

enum L19Sheet: String, Identifiable {
    case share
    case playShare
    case tools
    case bag
    case stop
    case qr
    case guide
    case chapters
    case cast
    case hints
    case clues
    case peers
    case record
    case music
    case evidence
    case lightbox
    case mappop
    case card
    case item
    case freeMenu
    case broadcast
    case broadcastOff
    case teamPos
    case board
    case station

    var id: String { rawValue }

    var prefersLarge: Bool {
        switch self {
        case .lightbox, .mappop, .tools, .bag, .guide, .stop, .qr, .evidence, .playShare, .broadcast, .teamPos, .freeMenu: return true
        default: return false
        }
    }

    var pops: Bool { self == .item }

    /// Sheets titled like the prototype's `<h4>`: one centred line beside Close instead of the large title under it.
    var inlineTitle: Bool { self == .board || self == .station || self == .broadcastOff }
}

struct L19Seal: Identifiable, Equatable {
    let id = UUID()
    var sub: CheinCopy
}

enum L19DialogKind {
    case clearXmas
    case leaveStory
    case pauseRound
    case replay
    case resetLook
    case leaveHunt
    case scanLocked
    case dropItem
    case call
}

struct L19Dialog: Identifiable {
    let id = UUID()
    let kind: L19DialogKind
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    let cancel: CheinCopy
}

struct L19ChatLine: Identifiable {
    let id = UUID()
    let mine: Bool
    let text: CheinCopy
}

struct L19Item: Identifiable {
    let id = UUID()
    let name: CheinCopy
    /// The story rules' item id when the item came from a station rule (`L19StoryRules`).
    var ruleID: String? = nil
}

enum L19Prizes {
    static let all: [CheinCopy] = [
        CheinCopy(zh: "一块桂花糕", en: "A piece of osmanthus cake"),
        CheinCopy(zh: "旧明信片", en: "An old postcard"),
        CheinCopy(zh: "猫爪贴纸", en: "A paw-print sticker"),
        CheinCopy(zh: "一杯热茶", en: "A cup of hot tea"),
        CheinCopy(zh: "铜钥匙", en: "A brass key"),
        CheinCopy(zh: "老电影票", en: "An old cinema ticket"),
        CheinCopy(zh: "梧桐叶书签", en: "A plane-leaf bookmark"),
        CheinCopy(zh: "胶片一卷", en: "A roll of film"),
    ]
    /// Prototype backpack labels. The bag shows the name. The leading mark is an icon, not a picture.
    static let marked: [CheinCopy] = [
        CheinCopy(zh: "🍡 一块桂花糕", en: "A piece of osmanthus cake"),
        CheinCopy(zh: "📮 旧明信片", en: "An old postcard"),
        CheinCopy(zh: "🐾 猫爪贴纸", en: "A paw-print sticker"),
        CheinCopy(zh: "🍵 一杯热茶", en: "A cup of hot tea"),
        CheinCopy(zh: "🔑 铜钥匙", en: "A brass key"),
        CheinCopy(zh: "🎫 老电影票", en: "An old cinema ticket"),
        CheinCopy(zh: "🌿 梧桐叶书签", en: "A plane-leaf bookmark"),
        CheinCopy(zh: "📷 胶片一卷", en: "A roll of film"),
    ]
}

enum L19Shops {
    static let all: [(name: CheinCopy, detail: CheinCopy, image: String, status: String)] = [
        (L19Copy.catCafe, L19Copy.shopCat, "ch-9914611", "done"),
        (L19Copy.bakery, L19Copy.queueAdvice, "ch-9914612", "crowded"),
        (L19Copy.florist, L19Copy.page48, "ch-9914613", "open"),
        (L19Copy.bookshop, L19Copy.unknownRoad, "cover-9913601", "locked"),
        (L19Copy.studio, L19Copy.photoTogether, "cover-9914301", "open"),
        (L19Copy.teaRoom, L19Copy.unknownRoad, "cover-9914001", "locked"),
    ]

    static func statusCopy(_ status: String) -> CheinCopy {
        switch status {
        case "done": return L19Copy.doneStamp
        case "crowded": return L19Copy.inLine
        case "locked": return L19Copy.unknownRoad
        default: return L19Copy.openNow
        }
    }
}

@MainActor
final class L19Session: ObservableObject {
    @Published var pageID: String
    @Published var state: String
    /// Params for a page another lane owns (prototype `data-params`), passed to `CheinRoutedPage`.
    @Published var routeParams: [String: String] = [:]
    /// The invitation the opened play link carried (`L19PlayEntry.inviteCode`), until its one try. Memory only, and
    /// never part of `routeParams`, so no other page gets it.
    var inviteCode: String?
    /// Steps pushed from this page; each is its own page (`L19Pushed`) with a session copied from this one.
    @Published var pushes: [L19Frame] = []
    /// Set while the page is pushed (by another lane or an earlier step): back pops that page, not the frame.
    var leave: (() -> Void)?
    @Published var covered: [L19Sheet] = []
    @Published var sheet: L19Sheet? {
        didSet {
            if sheetGuard { return }
            if sheet == nil, let back = covered.popLast() {
                sheetGuard = true
                sheet = back
                sheetGuard = false
                return
            }
            if let old = oldValue, let sheet, old != sheet {
                covered.append(old)
            }
        }
    }
    @Published var dialog: L19Dialog?
    @Published var seal: L19Seal?
    /// A picture is being saved to Photos (a second tap waits for it).
    @Published var savingPicture = false
    private var sheetGuard = false
    @Published var outcome: CheinCopy?
    @Published var outcomeTick = 0
    @Published var haptic: CheinHaptic = .selection
    @Published var hapticTick = 0
    @Published var themeIndex = 0
    @Published var selectedTheme = 0
    @Published var look: L19Look
    @Published var authorLook: L19Look
    @Published var chapterIndex = 0
    @Published var doneStops: Set<String> = []
    @Published var solved: Set<String> = []
    @Published var kitResults: [String: CheinCopy] = [:]
    @Published var pendingPrize: CheinCopy?
    @Published var items: [L19Item] = []
    @Published var points = 0
    @Published var packOpen = false
    @Published var paused = false
    @Published var bagTab = 0
    @Published var currentStopID: String?
    @Published var arrived = false
    @Published var storyStopID: String?
    @Published var listenOn = false
    @Published var footprints = true
    @Published var reminderOn = true
    @Published var musicOn = true
    @Published var narration = false
    /// The language the narrator reads in (set by the sheet that turns narration on).
    var narratorLang: CheinLang = .zh
    @Published var motionOn = true
    @Published var chatDraft = ""
    @Published var chat: [L19ChatLine] = []
    @Published var evidenceKept = false
    @Published var xmasCityID = "sh"
    @Published var xmasRoute = 0
    @Published var xmasStep = 0
    @Published private var xmasGotByCity: [String: Int] = [:]
    var xmasGot: Int { xmasGotByCity[xmasCityID, default: 0] }
    @Published var xmasResume = true
    @Published var xmasLit: [String: Int] = ["sh": 2, "hk": 5]
    @Published var seat = 1
    @Published var busy = false
    @Published var itemPrompt: L19Item?
    @Published var ambientOn = true
    /// play-session play menu (zz-team-broadcast / zzz-1219c-play-menu): broadcasts left, target, draft, last sent.
    @Published var broadcastLeft = 4
    @Published var broadcastTo = "team"
    @Published var broadcastText = ""
    @Published var broadcastSent: L19BroadcastSent?
    /// 暂停这一局 is being held (review state `holding` draws it 55 % in).
    @Published var holdingEnd = false

    var theme: L19Theme { L19Content.theme(themeIndex) }
    var city: L19XmasCity? { L19Content.city(xmasCityID) }
    var playable: [L19Chapter] { theme.playable }
    var chapter: L19Chapter {
        let list = playable
        guard !list.isEmpty else { return theme.chapters[0] }
        return list[min(chapterIndex, list.count - 1)]
    }

    var currentStop: L19Stop? {
        guard let currentStopID else { return nil }
        return theme.stops.first { $0.id == currentStopID }
    }

    var storyStop: L19Stop? {
        guard let storyStopID else { return theme.orderedStops.first }
        return theme.stops.first { $0.id == storyStopID } ?? theme.orderedStops.first
    }

    var xmasRouteValue: L19XmasRoute? {
        guard let city, !city.routes.isEmpty else { return nil }
        return city.routes[min(xmasRoute, city.routes.count - 1)]
    }

    var finishPoints: Int { points == 0 && livePlay == nil ? 480 : points }
    var finishLit: Int {
        if !doneStops.isEmpty { return doneStops.count }
        if state == "ended" { return 5 }
        return theme.orderedStops.count
    }

    /// play-session live gate (wave 2): the last real play read for `routeParams`' `activityId` / `topicId`.
    /// nil while nothing is registered, no scope was passed, or the read has not finished.
    @Published private(set) var livePlay: L19PlayRead?
    /// 票夹已读取的这一局。只随本次展示存活，不跨账号、页面或报名复用。
    var ticketStory: L19StoryRunHost?
    weak var visibleStory: L19StoryRunHost?
    /// True while play-session shows a state decided by the live read (signed out, sign-up, empty, ended, error,
    /// loading) instead of the live run.
    @Published private(set) var livePlayGated = false
    /// L11: the open station sheet of the live run.
    @Published var liveStop: L19LiveStopRef?
    /// 铺满的那道题（七种题之一）。和 `liveStop` 同一时刻只有一个。
    @Published var liveQuestion: L19OpenQuestion?
    /// 正在取题的那一站。
    @Published private(set) var liveOpening: Int?
    /// 弹层收完以后接着开哪一站：到站以后直接进题，题做完还剩基础题，新画面起不来走原来的。
    private(set) var liveNext: L19NextStop?
    /// 题开着时读到的新进度，关了题再用：不然做完最后一站，回应还没看就翻页了。
    private var heldRead: L19PlayRead?
    /// 这一次打开里，特殊玩法那道题已经走完的站。
    private var kitsPlayed: Set<Int> = []
    /// The station whose command is in flight; one command at a time.
    @Published var liveBusy: Int?
    /// ui-1 play-chapter: the open chapter page (a cover over the live run).
    @Published var liveChapter: L19LiveChapterRef?
    /// Chapters the server unlocked during the run, waiting for the play page to be in front and free.
    private(set) var chapterUnlocks = L19ChapterUnlocks()
    /// Pages of this run on screen (the live run, the finished page; `L19ChapterCover`). A count, so the order of one
    /// page's onDisappear and the next one's onAppear does not matter.
    var livePagesInFront = 0
    /// The chapter page closes for 本局回顾; the report opens once its cover is gone.
    private(set) var recapWanted = false
    /// 再玩一次 is on its way.
    @Published private(set) var replayBusy = false
    /// What the last 再玩一次 came to, kept over the finish page's reload.
    @Published private(set) var replayNote: L19ReplayNote?
    /// Reading position per chapter (paragraph index), memory only, while this run is open.
    var chapterMarks: [Int: Int] = [:]
    /// What the last command of the open station came to, shown in its sheet (the page's banner sits under the sheet).
    @Published var liveNotice: L19LiveNotice?
    /// O5: the account key and content version the live read was made for (memory only).
    private(set) var liveAccount: String?
    /// signed-out: true when this page had an account and lost it (登录已过期), false for a guest (登录后查看).
    @Published private(set) var signInExpired = false
    private(set) var liveVersion: String?
    /// O5: the newer version the player has not accepted yet (recover-version).
    private(set) var offeredVersion: String?
    /// O5: when the app went to the background with this page open.
    private(set) var backgroundedAt: Date?
    /// O5: the run's clock and on-site actions are held until the player continues (never resumed silently).
    @Published private(set) var clockHeld = false
    /// O5: stations already reported done this run; a re-read receipt never reports (or rewards) twice.
    private(set) var ledger = L19RewardLedger()
    /// O5: the closed / unsafe station behind station-closed.
    private(set) var closedStationID: Int?
    /// O5: the last save-and-exit could not be confirmed; the next tap leaves anyway (never trapped).
    private(set) var saveFailed = false
    /// O5: bumping it re-creates the embedded web game (recover-web → reload).
    @Published private(set) var webReloadTick = 0
    /// A live provider is registered (the signed-in app).
    var liveRegistered: Bool { CheinData.resolve(L19GamesData.self) != nil }
    /// A creator's 本地试玩 of a theme: no real play behind it, nothing reaches the server.
    var themePreview: Bool { L19PlayScope.from(params: routeParams) == nil && routeParams["theme"] != nil }
    /// Only previews score on the phone; a real play's progress comes from the server.
    var localScoring: Bool { !liveRegistered || themePreview }
    /// The embedded local game may run: a theme's 本地试玩, or previews / CheinHost (Debug without a live session).
    /// Release and the signed-in TEST app never run it for a real play.
    var localGameAllowed: Bool { themePreview || CheinData.samplesAllowed || L19FixtureWorld.active }
    /// 城市大富翁 / 城市迷雾 / 城市定向 opened as themselves: also for a signed-in player in a TestFlight build, under the
    /// 本地试玩 label (owner 12-22). Never used by play-session: a real play does not fall back to a local game.
    var cityGameAllowed: Bool { localGameAllowed || CheinCityGames.previewBuild }
    /// play-session shows the server-driven run instead of the embedded local game.
    var liveRun: Bool { livePlay?.availability == .active && !livePlayGated }

    init(pageID: String, state: String, cityID: String? = nil, params: [String: String] = [:]) {
        let link = CheinLink.to(pageID)
        // A scoped real play opened from a hosted game entry runs on the server, never the local game.
        let id = L19Games.localGames.contains(link) && L19PlayScope.from(params: params) != nil && !CheinData.samplesAllowed
            ? "play-session" : link
        self.pageID = id
        self.state = L19Session.known(id, state)
        self.routeParams = params.filter { $0.key != "inviteCode" }
        self.inviteCode = id == "play-session" ? L19PlayEntry.inviteCode(params) : nil
        // CheinHost / DEBUG `--look`: theme N in its own look (`themeN`) or an explicit one (`fam.pal.font.tN`).
        let launch = L19LaunchLook.current
        let index = min(max(0, launch?.themeIndex ?? 0), L19Content.themes.count - 1)
        let author = L19Look.author(for: L19Content.theme(index))
        self.look = launch?.look ?? author
        self.authorLook = author
        self.themeIndex = index
        self.selectedTheme = index
        self.chat = []
        if id == "xmas-hunt", let cityID, L19Content.city(cityID) != nil { xmasCityID = cityID }
        gatePlaySession()
        if id == "play-session" { restoreStory() }
    }

    /// play-session waits for the live read instead of drawing the local game for a frame.
    private func gatePlaySession() {
        guard pageID == "play-session", !localGameAllowed else { return }
        livePlay = nil
        livePlayGated = true
        state = "loading"
    }

    /// `samples`: the review nav states of the city games draw sample streets, minutes and metres (`L19NavPreset`), so
    /// outside previews and CheinHost (TestFlight, App Store) they fall back to the page's first state.
    static func known(_ id: String, _ state: String, samples: Bool = CheinData.samplesAllowed) -> String {
        guard let spec = L19Games.pages.first(where: { $0.id == id }) else { return state }
        if !samples, L19Games.cityGamePages.contains(id), L19NavPhase.of(pageID: id, state: state) != nil {
            return spec.states.first ?? "normal"
        }
        return spec.states.contains(state) ? state : (spec.states.first ?? "normal")
    }

    func pulse(_ haptic: CheinHaptic = .selection) {
        self.haptic = haptic
        hapticTick += 1
    }

    func report(_ copy: CheinCopy, haptic: CheinHaptic? = .light) {
        outcome = copy
        outcomeTick += 1
        if let haptic { pulse(haptic) }
    }

    func show(_ next: String) {
        state = L19Session.known(pageID, next)
    }

    func shutSheets() {
        covered.removeAll()
        sheet = nil
    }

    func showSeal() {
        seal = L19Seal(sub: theme.name)
        pulse(.heavy)
    }

    func hideSeal() {
        seal = nil
    }

    func go(_ id: String, state: String = "normal", params: [String: String] = [:], outcome: CheinCopy? = nil) {
        let target = CheinLink.to(id)
        shutSheets()
        dialog = nil
        seal = nil
        pushes.append(L19Frame(pageID: target, state: L19Session.known(target, state), params: params))
        if let outcome { report(outcome) }
    }

    func back(quietly: Bool = false) {
        dialog = nil
        seal = nil
        shutSheets()
        if let leave { leave(); return }
        // An exit route pops the page; without one nothing is left, so nothing is said (never 已离开这一页).
        CheinRoute.exitRoute()
    }

    /// Pops `frame` and every step pushed above it.
    func pop(_ frame: L19Frame) {
        guard let index = pushes.firstIndex(of: frame) else { return }
        pushes.removeSubrange(index...)
    }

    /// The session of a step pushed from this page: the same theme, look, progress and settings, its own page.
    func child(_ frame: L19Frame) -> L19Session {
        let next = L19Session(pageID: frame.pageID, state: frame.state, cityID: xmasCityID, params: frame.params)
        next.themeIndex = themeIndex
        next.selectedTheme = selectedTheme
        next.look = look
        next.authorLook = authorLook
        next.chapterIndex = chapterIndex
        next.doneStops = doneStops
        next.solved = solved
        next.kitResults = kitResults
        next.items = items
        next.points = points
        next.listenOn = listenOn
        next.footprints = footprints
        next.reminderOn = reminderOn
        next.musicOn = musicOn
        next.narration = narration
        next.narratorLang = narratorLang
        next.motionOn = motionOn
        next.ambientOn = ambientOn
        next.xmasCityID = xmasCityID
        next.xmasRoute = xmasRoute
        next.xmasStep = xmasStep
        next.xmasGotByCity = xmasGotByCity
        next.xmasResume = xmasResume
        next.xmasLit = xmasLit
        next.seat = seat
        return next
    }

    func leaveGame() {
        L19Narrator.shared.sync(run: nil, enabled: false, lang: narratorLang)
        report(L19Copy.leftGame)
        back(quietly: true)
    }

    func ask(_ kind: L19DialogKind, title: CheinCopy, message: CheinCopy, confirm: CheinCopy, cancel: CheinCopy) {
        dialog = L19Dialog(kind: kind, title: title, message: message, confirm: confirm, cancel: cancel)
        pulse(.warning)
    }

    func cancelDialog() {
        dialog = nil
        report(CheinCopy(zh: "先留着", en: "Left it as it is"))
    }

    func dismissDialog() {
        dialog = nil
    }

    func confirmDialog() {
        guard let dialog else { return }
        switch dialog.kind {
        case .clearXmas:
            xmasResume = false
            xmasStep = 0
            self.dialog = nil
            report(L19Copy.progressCleared, haptic: .success)
        case .leaveStory:
            self.dialog = nil
            back()
        case .call:
            self.dialog = nil
            report(CheinCopy(zh: "正在呼叫…", en: "Calling…"), haptic: .light)
        case .pauseRound:
            paused.toggle()
            if paused { storyRun?.narrationPause() } else { storyRun?.narrationResume() }
            syncNarrator()
            self.dialog = nil
            report(paused ? L19Copy.pausedToast : L19Copy.resumedToast, haptic: .medium)
        case .replay:
            storyRun?.reset()
            resetPlay()
            show("intro")
            self.dialog = nil
            report(L19Copy.newRoundStarted, haptic: .success)
        case .resetLook:
            look = authorLook
            show("normal")
            self.dialog = nil
            report(L19Copy.restored, haptic: .success)
        case .leaveHunt:
            self.dialog = nil
            report(L19Copy.progressSaved, haptic: .success)
            back(quietly: true)
        case .scanLocked:
            self.dialog = nil
            report(L19Copy.noCode, haptic: .warning)
        case .dropItem:
            if let itemPrompt, let ruleID = itemPrompt.ruleID, let run = storyRun {
                run.drop(ruleID)
                syncStoryItems(run)
            } else if let itemPrompt, let index = items.firstIndex(where: { $0.id == itemPrompt.id }) {
                items.remove(at: index)
            }
            itemPrompt = nil
            shutSheets()
            self.dialog = nil
            report(L19Copy.dropped, haptic: .warning)
        }
    }

    func selectTheme(_ index: Int) {
        selectedTheme = index
        let name = L19Content.theme(index).name
        report(CheinCopy(zh: "已换到\(name.zh)", en: "Switched to \(name.en)"))
    }

    func pickTheme(_ index: Int) {
        themeIndex = index
        selectedTheme = index
        let theme = self.theme
        authorLook = L19Look.author(for: theme)
        look = authorLook
        resetPlay()
        go("play-session", state: "intro", outcome: CheinCopy(zh: "已进入\(theme.name.zh)", en: "Entered \(theme.name.en)"))
    }

    func editTheme(_ index: Int) {
        themeIndex = index
        selectedTheme = index
        authorLook = L19Look.author(for: theme)
        look = authorLook
        go("theme-editor", outcome: CheinCopy(zh: "正在改\(theme.name.zh)的外观", en: "Editing the look of \(theme.name.en)"))
    }

    func setFamily(_ id: String) {
        look.family = id
        let allowed = Set(L19LookTable.palettes(for: id).map(\.0))
        if !allowed.contains(look.palette) || (look.palette == "xmas" && id != "stardust") {
            look.palette = L19LookTable.defaultPalette(id)
        }
        pulse()
    }

    func setPalette(_ id: String) {
        look.palette = id
        pulse()
    }

    func setFont(_ id: String) {
        look.font = id
        pulse()
    }

    func setBackground(_ id: String) {
        look.background = id
        pulse()
    }

    /// 14 and 22 are the prototype's body-size bounds, kept as content. Layout still uses CheinTextStyle.
    func stepSize(_ delta: Int) {
        let next = min(22, max(14, look.size + delta))
        guard next != look.size else { return }
        look.size = next
        pulse()
    }

    func toggleReduceMotion() {
        look.reduceMotion.toggle()
        report(look.reduceMotion ? L19Copy.reduced : L19Copy.motionRestored)
    }

    func beginSave() {
        guard state != "submitting" else { return }
        show("submitting")
    }

    func finishSave() async {
        do {
            try await Task.sleep(nanoseconds: 900_000_000)
        } catch {
            return
        }
        guard pageID == "theme-editor", state == "submitting" else { return }
        show("success")
        report(L19Copy.lookSaved, haptic: .success)
    }

    func resetPlay() {
        chapterIndex = 0
        doneStops = []
        solved = []
        items = []
        points = 0
        packOpen = false
        paused = false
        currentStopID = nil
        arrived = false
        storyStopID = nil
        listenOn = false
        evidenceKept = false
        chatDraft = ""
        chat = []
        seat = 1
        busy = false
        restoreStory()
    }

    // MARK: Story rules (backpack, checks, gates, narration)

    /// The theme's story run while this phone scores the play itself (previews, CheinHost, the fixture world).
    var storyRun: L19StoryRun? {
        guard localGameAllowed, localScoring else { return nil }
        return L19StoryRun.run(themeID: theme.id, stopIDs: theme.orderedStops.map(\.id))
    }

    /// Takes the saved run's backpack, done stations and chapter (resume after a kill).
    func restoreStory() {
        guard let run = storyRun, run.hasRules else { return }
        let progress = run.progress
        syncStoryItems(run)
        for id in progress.done {
            doneStops.insert(id)
            solved.insert(id)
            if let result = progress.rolls[id] { kitResults[id] = L19Session.outcomeCopy(result.outcome) }
        }
        chapterIndex = max(chapterIndex, progress.chapter)
    }

    func syncStoryItems(_ run: L19StoryRun) {
        guard run.hasRules else { return }
        items = run.progress.backpack.items.map { L19Item(name: run.item($0), ruleID: $0) }
    }

    static func outcomeCopy(_ outcome: L19CheckOutcome) -> CheinCopy {
        switch outcome {
        case .criticalSuccess: return CheinCopy(zh: "大成功", en: "Critical success")
        case .success: return CheinCopy(zh: "成了", en: "Made it")
        case .failure: return CheinCopy(zh: "没过", en: "Missed")
        case .criticalFailure: return CheinCopy(zh: "大失败", en: "Critical failure")
        }
    }

    /// Completes a station through its rule. nil when the station has no rule (it keeps the built-in behaviour).
    private func finishByRule(_ stopID: String, points base: Int) -> (prize: CheinCopy?, result: CheinCopy?)? {
        guard let run = storyRun, run.rules.stations[stopID] != nil, let done = run.finish(stopID) else { return nil }
        doneStops.insert(stopID)
        solved.insert(stopID)
        var result: CheinCopy?
        if let check = done.check {
            result = L19Session.outcomeCopy(check.outcome)
            kitResults[stopID] = result
            switch check.outcome {
            case .criticalSuccess: points += base + base / 2
            case .success: points += base
            case .failure: points += base / 3
            case .criticalFailure: break
            }
        } else {
            points += base
        }
        syncStoryItems(run)
        let names = done.granted.map { run.item($0) }
        let prize = names.isEmpty ? nil : CheinCopy(zh: names.map(\.zh).joined(separator: "、"), en: names.map(\.en).joined(separator: ", "))
        return (prize, result)
    }

    func syncNarrator() {
        L19Narrator.shared.sync(run: storyRun, enabled: narration, lang: narratorLang)
    }

    func openStop(_ id: String, here: Bool) {
        if let run = storyRun, case .missing(let ids) = run.gate(id) {
            let names = ids.map { run.item($0) }
            report(CheinCopy(zh: "需要\(names.map(\.zh).joined(separator: "、"))", en: "Needs \(names.map(\.en).joined(separator: ", "))"), haptic: .warning)
            return
        }
        if let run = storyRun, let stop = theme.stops.first(where: { $0.id == id }) {
            run.queueNarration(stationID: id, story: stop.story)
            syncNarrator()
        }
        currentStopID = id
        arrived = here
        sheet = .stop
        pulse()
    }

    func markArrived() {
        arrived = true
        report(CheinCopy(zh: "已到达这一站", en: "You are at this stop"), haptic: .success)
    }

    func solveStop() {
        guard localScoring, let stop = currentStop, !doneStops.contains(stop.id) else {
            shutSheets()
            show("normal")
            return
        }
        if let ruled = finishByRule(stop.id, points: 30) {
            shutSheets()
            show("normal")
            if let prize = ruled.prize {
                report(CheinCopy(zh: "背包 +1 · \(prize.zh)", en: "Backpack +1 · \(prize.en)"), haptic: .success)
            } else if let result = ruled.result {
                report(result, haptic: .warning)
            }
            return
        }
        doneStops.insert(stop.id)
        solved.insert(stop.id)
        points += 30
        let prize = L19Prizes.all[items.count % L19Prizes.all.count]
        items.append(L19Item(name: prize))
        shutSheets()
        show("normal")
        report(CheinCopy(zh: "背包 +1 · \(prize.zh)", en: "Backpack +1 · \(prize.en)"), haptic: .success)
    }

    func scanArrive() {
        shutSheets()
        report(L19Copy.scanned, haptic: .success)
        if let next = theme.orderedStops.first(where: { !doneStops.contains($0.id) }) {
            currentStopID = next.id
            arrived = true
            sheet = .stop
        }
    }

    func lockWalk() {
        report(L19Copy.lockWalkDone, haptic: .success)
        arrived = true
    }

    func sendChat() {
        let line = chatDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else {
            report(L19Copy.needALine, haptic: .warning)
            return
        }
        chat.append(L19ChatLine(mine: true, text: CheinCopy(zh: line, en: line)))
        chat.append(L19ChatLine(mine: false, text: L19Copy.catReply))
        chatDraft = ""
        report(L19Copy.sentToCat, haptic: .success)
    }

    func jumpChapter(_ index: Int) {
        chapterIndex = index
        storyRun?.enterChapter(index)
        shutSheets()
        show("gate")
        let name = chapter.name
        report(CheinCopy(zh: "已翻到\(name.zh)", en: "Opened \(name.en)"))
    }

    func toggleListen() {
        listenOn.toggle()
        report(listenOn ? L19Copy.listenOn : L19Copy.listenOff)
    }

    func toggleFootprints() {
        footprints.toggle()
        report(footprints ? L19Copy.footprintsOn : L19Copy.footprintsOff)
    }

    func toggleReminder() {
        reminderOn.toggle()
        report(reminderOn ? L19Copy.reminderOn : L19Copy.reminderOff)
    }

    func toggleMusic() {
        musicOn.toggle()
        report(musicOn ? L19Copy.nowPlaying : L19Copy.musicPaused)
    }

    func toggleNarration() {
        narration.toggle()
        syncNarrator()
        report(narration ? L19Copy.narrationOn : L19Copy.narrationOff)
    }

    func toggleMotion() {
        motionOn.toggle()
        report(motionOn ? L19Copy.motionOn : L19Copy.motionOff)
    }

    func toggleAmbient() {
        ambientOn.toggle()
        report(ambientOn ? L19Copy.nowPlaying : L19Copy.musicPaused)
    }

    func openPack() {
        packOpen = true
        show("free")
        report(L19Copy.packOpen, haptic: .success)
    }

    func useItem() {
        guard let itemPrompt, let index = items.firstIndex(where: { $0.id == itemPrompt.id }) else { return }
        let name = itemPrompt.name
        if let ruleID = itemPrompt.ruleID, let run = storyRun {
            guard run.use(ruleID) else {
                self.itemPrompt = nil
                shutSheets()
                report(CheinCopy(zh: "\(name.zh)现在用不上，先收着", en: "\(name.en) is no use yet. Kept it"), haptic: .warning)
                return
            }
            syncStoryItems(run)
        } else {
            items.remove(at: index)
        }
        self.itemPrompt = nil
        shutSheets()
        report(
            CheinCopy(
                zh: "\(L19Copy.usedItem.zh) \(name.zh) · \(L19Copy.staminaUp.zh)",
                en: "\(L19Copy.usedItem.en) \(name.en) · \(L19Copy.staminaUp.en)"
            ),
            haptic: .success
        )
    }

    func keepItem() {
        itemPrompt = nil
        shutSheets()
        report(L19Copy.keptItem)
    }

    func keepEvidence() {
        evidenceKept = true
        shutSheets()
        report(L19Copy.keptClue, haptic: .success)
    }

    func playVoice() {
        report(L19Copy.playingVoice)
    }

    func redeemSeat() {
        guard !busy else { return }
        busy = true
        Task { await self.finishRedeem() }
    }

    func finishRedeem() async {
        try? await Task.sleep(nanoseconds: 800_000_000)
        busy = false
        report(L19Copy.redeemed, haptic: .success)
    }

    func reseat() {
        seat += 1
        report(L19Copy.reseated)
    }

    func advanceChapter() {
        if chapterIndex + 1 >= playable.count {
            show("success")
            report(CheinCopy(zh: "这一章走完了", en: "This chapter is finished"), haptic: .success)
        } else {
            chapterIndex += 1
            show("leg")
            report(CheinCopy(zh: "下一章在前面", en: "The next chapter is ahead"))
        }
    }

    /// play-session with a live provider and a real `activityId` / `topicId`: read the play through the
    /// server-authoritative runtime and show the live run. Without a scope or a provider the local game runs only
    /// where `localGameAllowed` (a theme's 本地试玩, previews); everywhere else the page says the link is incomplete.
    ///
    /// `keepsPage` (pull to refresh, a closed station sheet, 刷新 in a station): while the run is on screen the page
    /// stays up during the read (scroll position, map pictures and the refresh task are kept). A failed read, or the
    /// runtime's last good read without a network, keeps what the page shows and says so; a loaded read is accepted as
    /// always. Something newer that landed during the read (a receipt, a return, an account switch, a recovery screen)
    /// wins: the older answer is then dropped without a message. Elsewhere it reads as without `keepsPage`.
    func loadLivePlay(keepsPage: Bool = false) async {
        guard pageID == "play-session" else { return }
        guard let data = CheinData.resolve(L19GamesData.self), let scope = L19PlayScope.from(params: routeParams) else {
            livePlay = nil
            livePlayGated = !localGameAllowed
            if livePlayGated { show("missing-param") }
            return
        }
        guard data.l19SignedIn else {
            signInExpired = liveAccount != nil
            dropQuestion()
            livePlay = nil
            livePlayGated = true
            show("signed-out")
            return
        }
        let account = data.l19AccountKey
        let inPlace = (keepsPage || liveQuestion != nil) && !livePlayGated && state == "normal" && livePlay?.availability == .active
            && livePlay?.scope == scope && !L19ResumePolicy.accountChanged(from: liveAccount, to: account)
        if inPlace {
            liveAccount = account
            let shown = livePlay
            let result: CheinLoad<L19PlayRead> = await data.l19Play(scope: scope)
            guard pageID == "play-session", L19PlayScope.from(params: routeParams) == scope else { return }
            // An older answer never wins over what arrived during the read.
            guard !livePlayGated, state == "normal", livePlay == shown else { return }
            // An expired sign-in takes the account key with it: signed-out is said before the keys are compared.
            guard data.l19SignedIn else { emptyRead(data); return }
            guard data.l19AccountKey == account else { return }
            switch result {
            case .loading:
                return
            case .empty:
                emptyRead(data)
            case .failed:
                report(L19Copy.networkBlip, haptic: .warning)
            case .loaded(let read):
                if read.showsLastGoodRead {
                    // No network: the runtime gave back its last good read; the page keeps what it shows.
                    report(L19Copy.networkBlip, haptic: .warning)
                } else {
                    hold(read)
                }
            }
            return
        }
        livePlayGated = true
        show("loading")
        if L19ResumePolicy.accountChanged(from: liveAccount, to: account) {
            // Another account: forget the old run's view before reading for the new one.
            livePlay = nil; liveVersion = nil; offeredVersion = nil; ledger.reset(); liveStop = nil
            dropQuestion(); kitsPlayed = []
            liveChapter = nil; chapterUnlocks.reset(); chapterMarks = [:]
        }
        liveAccount = account
        let result: CheinLoad<L19PlayRead> = await data.l19Play(scope: scope)
        guard pageID == "play-session", L19PlayScope.from(params: routeParams) == scope else { return }
        switch result {
        case .loading:
            return
        case .empty:
            emptyRead(data)
        case .failed:
            livePlay = nil
            show("error")
        case .loaded(let read):
            accept(read)
            if read.showsLastGoodRead { report(L19Copy.networkBlip, haptic: .warning) }
        }
    }

    /// An empty read: the play cannot be opened, or the sign-in expired during the read (`.unauthorized` reads empty
    /// and the app signs the player out), which shows signed-out (登录已过期), not 链接已失效.
    private func emptyRead(_ data: L19GamesData) {
        // The read started signed in, so a sign-in that is gone now has expired.
        dropQuestion()
        signInExpired = !data.l19SignedIn
        livePlay = nil
        livePlayGated = true
        show(data.l19SignedIn ? "missing-param" : "signed-out")
    }

    /// Progress on the live run changes only here, from a server read or a receipt's readback.
    private func accept(_ read: L19PlayRead) {
        if read.availability == .active, L19ResumePolicy.versionChanged(from: liveVersion, to: read.contentVersion) {
            // Never mix versions: keep the old view until the player chooses.
            offeredVersion = read.contentVersion
            liveStop = nil
            liveChapter = nil; chapterUnlocks.reset()
            livePlayGated = true
            livePlay = read
            show(L19Recovery.version.rawValue)
            return
        }
        if liveVersion == nil { liveVersion = read.contentVersion }
        // ui-1 play-chapter: a chapter the server unlocked since the last read of this run waits to open by itself.
        if let previous = livePlay?.scope, previous != read.scope { chapterUnlocks.reset() }
        // The last stop can complete the run and open the ending in the same read: completed reads count too.
        if read.availability == .active || read.availability == .completed { chapterUnlocks.read(read.chapters) }
        livePlay = read
        ledger.adopt(read)
        doneStops = Set(read.stations.filter { $0.done }.map { String($0.id) })
        // Online the dice follow the server's seed (the kit D20 rolls on the active run).
        if let seed = read.rollSeed, !seed.isEmpty {
            _ = L19StoryRun.online(themeID: "play.\(read.scope)", seed: seed, stopIDs: read.stations.map { String($0.id) })
        }
        switch read.availability {
        case .active:
            replayNote = nil
            livePlayGated = false
            show("normal")
            openWaitingChapter()
        case .completed:
            liveStop = nil
            livePlayGated = true
            show("success")
            // The ending chapter opens once over the finished page (it has no 章节), before the page is used.
            openWaitingChapter()
        case .registrationRequired:
            livePlayGated = true
            show("signup")
        case .ticketRequired:
            liveStop = nil
            livePlayGated = true
            show("need-pass")
        case .unavailable:
            livePlayGated = true
            // A play that has not started, is paused or was withdrawn is not over: the server's line, 重新加载 and 返回.
            show(read.over ? "ended" : "empty")
        case .empty, .unknown:
            livePlayGated = true
            show("empty")
        }
    }

    func liveStation(_ id: Int) -> L19PlayStation? {
        livePlay?.stations.first { $0.id == id }
    }

    #if DEBUG
    /// CheinHost / previews only (`L19LiveSampleHost`): a fixed read on the real play's pages; nothing is read or sent.
    func showLiveSample(_ read: L19PlayRead) {
        guard CheinData.samplesAllowed else { return }
        livePlay = read
        livePlayGated = false
    }
    #endif

    /// An open chapter of the live run, else nil (a locked chapter never opens).
    func liveChapterRead(_ id: Int) -> L19PlayChapter? {
        livePlay?.chapters.first { $0.id == id && $0.open }
    }

    /// 章节 row: the player opens that chapter.
    func openLiveChapter(_ id: Int) {
        guard liveChapterRead(id) != nil, liveStop == nil else { return }
        // Opened by hand: a waiting copy of the same chapter must not open again after Close.
        chapterUnlocks.opened(id)
        liveChapter = L19LiveChapterRef(id: id)
        pulse()
    }

    /// Close (leading) on the chapter page: back to the play page.
    func closeLiveChapter() {
        liveChapter = nil
    }

    /// 本局回顾 for this play (journey-report). From the chapter page its cover closes first.
    func openRecap() {
        guard liveChapter == nil else {
            recapWanted = true
            liveChapter = nil
            return
        }
        recapWanted = false
        go("journey-report", params: L19FinishRecordView.reportParams(routeParams))
    }

    /// The chapter page's cover has gone.
    func chapterCoverClosed() {
        if recapWanted { openRecap() } else { openWaitingChapter() }
    }

    /// 再玩一次, after the player's confirmation: the existing replay request, then the new run from the server.
    func playAgain() async {
        guard !replayBusy, pageID == "play-session", let data = CheinData.resolve(L19GamesData.self), let scope = livePlay?.scope else { return }
        if L19ResumePolicy.accountChanged(from: liveAccount, to: data.l19AccountKey) {
            accountSwitched()
            return
        }
        replayBusy = true
        replayNote = nil
        let outcome = await data.l19Replay(scope: scope)
        replayBusy = false
        guard pageID == "play-session", livePlay?.scope == scope,
              !L19ResumePolicy.accountChanged(from: liveAccount, to: data.l19AccountKey) else { return }
        switch outcome {
        case .started:
            // The new run learns its own chapters, stops and version; nothing of the finished one is carried over.
            liveVersion = nil; offeredVersion = nil; ledger.reset(); liveStop = nil; liveNotice = nil
            liveChapter = nil; chapterUnlocks.reset(); chapterMarks = [:]
            dropQuestion(); kitsPlayed = []
            replayNote = .started
            await loadLivePlay()
        case .unconfirmed:
            replayNote = .unconfirmed
            pulse(.warning)
        case .failed:
            replayNote = .failed
            pulse(.error)
        }
    }

    /// The play page is in front and nothing covers it or plays: no station sheet (camera and answer field live there),
    /// no chapter page, no page sheet, dialog or seal, no pushed page, no gate state, no running narration.
    var chapterPageFree: Bool { chapterGate.free }

    var chapterGate: L19ChapterGate {
        let page: L19ChapterGate.Page
        if liveRun {
            page = .run
        } else if livePlayGated, state == "success", livePlay?.availability == .completed {
            page = .finished
        } else {
            page = .other
        }
        return L19ChapterGate(page: page, inFront: livePagesInFront > 0, stationSheet: liveStop != nil || liveQuestion != nil || liveOpening != nil || liveNext != nil,
                              chapterOpen: liveChapter != nil,
                              otherCover: sheet != nil || dialog != nil || seal != nil || !pushes.isEmpty || recapWanted,
                              narrating: L19NarrationPlayer.anyPlaying)
    }

    /// Opens the chapter the server unlocked, if the page is free now; otherwise it keeps waiting.
    func openWaitingChapter() {
        guard let id = chapterUnlocks.take(pageFree: chapterPageFree) else { return }
        guard liveChapterRead(id) != nil else { return }
        liveChapter = L19LiveChapterRef(id: id)
        pulse(.success)
    }

    func openLiveStop(_ id: Int) {
        liveNotice = nil
        liveNext = nil
        pulse()
        guard liveRoute(id).isQuestion else {
            liveStop = L19LiveStopRef(id: id)
            return
        }
        guard liveOpening == nil else { return }
        liveOpening = id
        Task { await openQuestion(id) }
    }

    /// 这一站现在该开什么。
    func liveRoute(_ id: Int) -> L19QuestionRoute {
        guard let station = liveStation(id) else { return .old }
        return L19QuestionRoute.of(station, canSubmit: livePlay?.canSubmit == true, kitPlayed: kitsPlayed.contains(id))
    }

    /// 取题，开新画面；取不到、不认得，走原来的弹层。
    func openQuestion(_ id: Int) async {
        guard case .question(let source) = liveRoute(id) else {
            liveOpening = nil
            return
        }
        liveOpening = id
        let found = await L19QuestionDesk.open(stationID: id, source: source, model: self)
        guard liveOpening == id else { return }
        liveOpening = nil
        guard liveRun, let station = liveStation(id), !station.done else { return }
        switch found {
        case .question(let open): liveQuestion = open
        case .old: liveStop = L19LiveStopRef(id: id)
        case .kitDone:
            // 特殊玩法那道题早就过了：接着是这一站的基础题。
            kitsPlayed.insert(id)
            openLiveStop(id)
        }
    }

    /// 题交上去之前的几道关，和 `liveCommand` 一样。nil：什么都不发，该翻的页已经翻了。
    func questionGate(_ stationID: Int) -> (data: L19GamesData, scope: L19PlayScope)? {
        guard let data = CheinData.resolve(L19GamesData.self), let scope = livePlay?.scope else { return nil }
        if L19ResumePolicy.accountChanged(from: liveAccount, to: data.l19AccountKey) {
            accountSwitched()
            return nil
        }
        if let station = liveStation(stationID), station.closed, !station.done {
            showClosed(stationID)
            return nil
        }
        return (data, scope)
    }

    /// 服务器的回执带着新进度：先收着，关了题再用。
    func hold(_ read: L19PlayRead) {
        guard read.scope == livePlay?.scope else { return }
        if liveQuestion == nil { accept(read) } else { heldRead = read }
    }

    /// 点了「继续」：关掉题。站还没完（特殊玩法后面还有基础题）就接着开那一步。
    func questionFinished(_ open: L19OpenQuestion) {
        guard liveQuestion?.id == open.id else { return }
        if open.source != .base {
            kitsPlayed.insert(open.stationID)
            // 特殊玩法的回执不带进度，手里这份是做完以前读的：重新读。
            heldRead = nil
        }
        liveNext = L19NextStop(id: open.stationID, old: false)
        liveQuestion = nil
    }

    /// 点了返回：没做完，下次进来还是这道题。
    func leaveQuestion() {
        liveNext = nil
        liveQuestion = nil
    }

    /// 新画面交不了：马上走原来那条路，题一定能做完。
    func questionFellBack(_ open: L19OpenQuestion) {
        guard liveQuestion?.id == open.id else { return }
        liveNext = L19NextStop(id: open.stationID, old: true)
        liveQuestion = nil
    }

    /// 题的那一层收完了。
    func questionClosed() async {
        let next = liveNext
        liveNext = nil
        // 换了账号、站点打烊：那一页已经翻出来了，不要刷掉。
        guard liveRun else { return }
        if let read = heldRead {
            heldRead = nil
            accept(read)
        } else if next?.old != true {
            await loadLivePlay()
        }
        guard let next, liveRun, liveStop == nil, liveQuestion == nil, let station = liveStation(next.id), !station.done else {
            openWaitingChapter()
            return
        }
        if next.old { liveStop = L19LiveStopRef(id: next.id) } else { openLiveStop(next.id) }
    }

    /// 弹层收完了。到站以后要接着进题的，这时候开；true 就别再刷新页面。
    func stopSheetClosed() -> Bool {
        guard let next = liveNext else { return false }
        liveNext = nil
        guard liveRun, liveStation(next.id)?.done == false else { return false }
        openLiveStop(next.id)
        return true
    }

    private func dropQuestion() {
        liveQuestion = nil; liveOpening = nil; liveNext = nil; heldRead = nil
    }

    func liveArrive(_ stationID: Int) async {
        await liveCommand(stationID) { data, scope in await data.l19Arrive(scope: scope, stationID: stationID) }
    }

    func liveAnswer(_ stationID: Int, answer: String) async {
        let text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            report(L19LiveCopy.needAnswer, haptic: .warning)
            return
        }
        // O6 `answer.submit`: the request out → its result applied.
        await CheinPerf.measure(.submitAnswer) {
            await liveCommand(stationID) { data, scope in await data.l19Answer(scope: scope, stationID: stationID, answer: text) }
        }
    }

    func liveScan(_ stationID: Int, code: String) async {
        let text = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            report(L19LiveCopy.needCode, haptic: .warning)
            return
        }
        await liveCommand(stationID) { data, scope in await data.l19Scan(scope: scope, stationID: stationID, code: text) }
    }

    func liveStationPage(_ id: Int) -> AnyView? {
        guard let scope = livePlay?.scope else { return nil }
        return CheinData.resolve(L19GamesData.self)?.l19StationPage(scope: scope, stationID: id)
    }

    func liveScanner(onCode: @escaping (String) -> Void) -> AnyView? {
        CheinData.resolve(L19GamesData.self)?.l19Scanner(onCode: onCode)
    }

    private func liveCommand(_ stationID: Int, _ send: (L19GamesData, L19PlayScope) async -> L19CommandOutcome) async {
        guard liveBusy == nil, let data = CheinData.resolve(L19GamesData.self), let scope = livePlay?.scope else { return }
        // O5: nothing is sent while a recovery screen waits for the player, or as an account the run was not read for.
        guard L19Recovery.of(state) == nil || state == L19Recovery.pending.rawValue || state == L19Recovery.closed.rawValue else { return }
        if L19ResumePolicy.accountChanged(from: liveAccount, to: data.l19AccountKey) {
            accountSwitched()
            return
        }
        if let station = liveStation(stationID), station.closed, !station.done {
            showClosed(stationID)
            return
        }
        liveBusy = stationID
        let outcome = await send(data, scope)
        liveBusy = nil
        guard pageID == "play-session", livePlay?.scope == scope else { return }
        settle(outcome, stationID: stationID)
    }

    /// One command's outcome. A station is reported done once per run (`ledger`), however often it is read back.
    private func settle(_ outcome: L19CommandOutcome, stationID: Int) {
        switch outcome {
        case .confirmed(let read):
            let wasDone = liveStation(stationID)?.done == true
            let fresh = !ledger.has(stationID)
            accept(read)
            guard L19Recovery.of(state) == nil else { return }
            let done = read.stations.first { $0.id == stationID }?.done == true
            // A stop with a success text keeps its sheet, which then shows the text and 继续.
            let told = read.stations.first { $0.id == stationID }?.passed ?? ""
            if done, told.isEmpty, liveStop?.id == stationID { liveStop = nil }
            if !done, liveStop?.id == stationID, liveRoute(stationID).isQuestion {
                // 到了直接进题：先收弹层，收完再开（两层同时换会开不出来）。
                liveNext = L19NextStop(id: stationID, old: false)
                liveStop = nil
            }
            liveNotice = done ? nil : L19LiveNotice(text: L19LiveCopy.confirmedArrived, failed: false)
            if done {
                if fresh, !wasDone { report(L19LiveCopy.confirmedDone, haptic: .success) }
            } else {
                report(L19LiveCopy.confirmedArrived, haptic: .success)
            }
        case .rejected(let refusal, let read):
            if let read { accept(read) }
            notify(L19LiveCopy.refusal(refusal, fallback: L19LiveCopy.rejected))
        case .pending(let read):
            if let read { accept(read) }
            notify(L19LiveCopy.pending)
        case .unavailable(let refusal):
            switch refusal {
            case .locationOff where liveStation(stationID)?.task == .arrive || liveStation(stationID)?.needsArrival == true:
                liveStop = nil
                closedStationID = stationID
                show(L19Recovery.permission.rawValue)
                pulse(.warning)
            case .modelUnavailable:
                liveStop = nil
                closedStationID = stationID
                show(L19Recovery.model.rawValue)
                pulse(.warning)
            case .placeClosed:
                showClosed(stationID)
            case .signedOut:
                livePlay = nil; liveStop = nil; liveNotice = nil
                livePlayGated = true
                signInExpired = true
                show("signed-out")
                pulse(.warning)
            default:
                notify(L19LiveCopy.refusal(refusal, fallback: L19LiveCopy.unavailable))
            }
        }
    }

    // MARK: O5 resilience

    /// Back from the background / a relaunch / the network: read the server first, never replay, hold the clock.
    func resumeLive(_ trigger: L19ResumeTrigger) async {
        guard pageID == "play-session", let data = CheinData.resolve(L19GamesData.self), L19PlayScope.from(params: routeParams) != nil else { return }
        let plan = L19ResumePolicy.plan(trigger)
        if plan.holdClock { clockHeld = true }
        if plan.closeStation { liveStop = nil; liveNotice = nil }
        if plan.askToContinue || trigger == .relaunch { dropQuestion() }
        liveBusy = nil
        if L19ResumePolicy.accountChanged(from: liveAccount, to: data.l19AccountKey) {
            accountSwitched()
            return
        }
        let previousVersion = liveVersion
        await loadLivePlay()
        guard pageID == "play-session", let read = livePlay, L19Recovery.of(state) == nil, !livePlayGated else { return }
        if let screen = L19ResumePolicy.screen(after: read, plan: plan, previousVersion: previousVersion) {
            livePlayGated = true
            show(screen.rawValue)
        } else if !plan.askToContinue {
            clockHeld = false
        }
    }

    /// The app went to the background (scene phase). Local embedded games are paused by the system.
    func didEnterBackground(at now: Date = Date()) {
        guard pageID == "play-session" || L19Recovery.webPages.contains(pageID) else { return }
        backgroundedAt = now
        clockHeld = true
    }

    /// Back to the foreground. Short trips keep the open station; anything else re-reads first.
    func didBecomeActive(at now: Date = Date()) async {
        guard let since = backgroundedAt else { return }
        backgroundedAt = nil
        guard liveRegistered, L19PlayScope.from(params: routeParams) != nil else { clockHeld = false; return }
        await resumeLive(.foreground(seconds: now.timeIntervalSince(since)))
    }

    private func accountSwitched() {
        dropQuestion(); kitsPlayed = []
        livePlay = nil; liveStop = nil; liveNotice = nil; liveBusy = nil
        liveVersion = nil; offeredVersion = nil; ledger.reset(); clockHeld = true
        livePlayGated = true
        show(L19Recovery.account.rawValue)
        pulse(.warning)
    }

    private func showClosed(_ stationID: Int) {
        dropQuestion()
        liveStop = nil
        closedStationID = stationID
        livePlayGated = true
        show(L19Recovery.closed.rawValue)
        pulse(.warning)
    }

    var closedStationSkippable: Bool {
        guard let id = closedStationID else { return false }
        return liveStation(id)?.skippable == true
    }

    /// The player chose to go on: back to the run, with the stop they were on reopened when asked.
    func continueRun(reopenStop: Bool = false) {
        clockHeld = false
        let reopen = reopenStop ? closedStationID : nil
        closedStationID = nil
        if let read = livePlay, read.availability == .active {
            livePlayGated = false
            show("normal")
            if let reopen { openLiveStop(reopen) }
        } else if liveRegistered, L19PlayScope.from(params: routeParams) != nil {
            Task { await loadLivePlay() }
        } else {
            show("normal")
        }
        pulse(.light)
    }

    /// recover-version: continue on the new version (the server's progress is kept; the old view is dropped).
    func acceptVersion() {
        liveVersion = offeredVersion
        offeredVersion = nil
        clockHeld = false
        if let read = livePlay {
            accept(read)
        } else {
            Task { await loadLivePlay() }
        }
    }

    /// recover-pending: the player asked to send the same journaled command again. Never called by the page itself.
    func liveRetryPending() async {
        guard liveBusy == nil, let data = CheinData.resolve(L19GamesData.self), let read = livePlay, read.retryAllowed else { return }
        if L19ResumePolicy.accountChanged(from: liveAccount, to: data.l19AccountKey) { accountSwitched(); return }
        let stationID = read.submission?.stationID ?? 0
        liveBusy = stationID
        let outcome = await data.l19RetryPending(scope: read.scope)
        liveBusy = nil
        guard pageID == "play-session", livePlay?.scope == read.scope else { return }
        show("normal")
        livePlayGated = false
        clockHeld = false
        settle(outcome, stationID: stationID)
        if case .pending = outcome { report(L19RecoveryCopy.sameSent, haptic: .light) }
    }

    /// station-closed: skip the station where the server allows it.
    func liveSkipClosed() async {
        guard liveBusy == nil, let id = closedStationID, liveStation(id)?.skippable == true,
              let data = CheinData.resolve(L19GamesData.self), let scope = livePlay?.scope else { return }
        liveBusy = id
        let outcome = await data.l19SkipClosed(scope: scope, stationID: id)
        liveBusy = nil
        guard pageID == "play-session", livePlay?.scope == scope else { return }
        closedStationID = nil
        show("normal")
        livePlayGated = false
        settle(outcome, stationID: id)
    }

    /// The embedded web game crashed or failed to load: never a black screen.
    func webGameFailed() {
        guard L19Recovery.webPages.contains(pageID) else { return }
        shutSheets()
        clockHeld = true
        show(L19Recovery.web.rawValue)
        pulse(.error)
    }

    /// recover-web: re-create the embedded game (its own progress is in its local storage).
    func reloadGame() {
        webReloadTick += 1
        clockHeld = false
        show("normal")
        pulse(.light)
    }

    /// Every recovery screen's way out: hold the clock, keep the journal, leave. Nothing unsettled is dropped.
    /// The copy says only what is true: saved on the server, saved on this phone (local game), or not confirmed.
    /// A failed save never traps the player: the first failure says so and stays; the next tap leaves anyway.
    func saveAndExit() async {
        dropQuestion()
        liveStop = nil; liveNotice = nil; clockHeld = true
        guard let data = CheinData.resolve(L19GamesData.self), let scope = livePlay?.scope ?? L19PlayScope.from(params: routeParams) else {
            // Without a play scope nothing is known about progress: leave quietly, no "saved".
            if livePlay?.scope ?? L19PlayScope.from(params: routeParams) != nil {
                report(L19RecoveryCopy.savedLocal, haptic: .success)
            }
            back(quietly: true)
            return
        }
        liveBusy = 0
        let saved = await data.l19SaveAndExit(scope: scope)
        liveBusy = nil
        if saved {
            saveFailed = false
            report(L19RecoveryCopy.saved, haptic: .success)
            back(quietly: true)
        } else if !saveFailed {
            saveFailed = true
            report(L19RecoveryCopy.saveFailed, haptic: .warning)
        } else {
            saveFailed = false
            report(L19RecoveryCopy.leftUnsaved, haptic: .warning)
            back(quietly: true)
        }
    }

    /// Team left / location revoked while playing: this phone stopped sharing; the player chooses how to go on.
    func sharingStopped() {
        guard pageID == "play-session" else { return }
        sheet = nil
        show(L19Recovery.sharingOff.rawValue)
        pulse(.warning)
    }

    private func notify(_ copy: CheinCopy) {
        liveNotice = L19LiveNotice(text: copy, failed: true)
        report(copy, haptic: .warning)
    }

    /// Sign-up target for the live 未报名 mask: the real activity when the read named one.
    var liveSignUpParams: [String: String] {
        guard let id = livePlay?.activityID, id > 0 else { return [:] }
        return ["id": String(id)]
    }

    func holdIfNeeded() async {
        guard pageID == "play-session", state == "hold" else { return }
        try? await Task.sleep(nanoseconds: 4_500_000_000)
        guard pageID == "play-session", state == "hold" else { return }
        report(L19Copy.captainReleased, haptic: .success)
        show("gate")
    }

    func openXmas(city id: String, state: String, outcome: CheinCopy) {
        xmasCityID = id
        if state == "normal" {
            xmasRoute = 0
        }
        go("xmas-hunt", state: state, outcome: outcome)
    }

    func openXmasRoute(_ index: Int) {
        xmasRoute = index
        show("detail")
        if let route = xmasRouteValue {
            report(CheinCopy(zh: "看\(route.name.zh)", en: "Looking at \(route.name.en)"))
        }
    }

    func toastTree(_ route: Int, _ stop: Int) {
        guard let city, city.routes.indices.contains(route), city.routes[route].stops.indices.contains(stop) else { return }
        xmasRoute = route
        let place = city.routes[route].stops[stop]
        show("detail")
        report(CheinCopy(zh: "\(place.name.zh)　\(place.say.zh)", en: "\(place.name.en) — \(place.say.en)"))
    }

    func arriveTree() {
        guard !busy else { return }
        busy = true
        let cityID = xmasCityID
        Task { await self.finishArrive(in: cityID) }
    }

    private func finishArrive(in cityID: String) async {
        try? await Task.sleep(nanoseconds: 800_000_000)
        busy = false
        guard pageID == "xmas-hunt", state == "hunting" else { return }
        guard cityID == xmasCityID else { return }
        xmasGotByCity[cityID, default: 0] += 1
        xmasLit[cityID, default: 0] += 1
        xmasStep += 1
        let count = xmasRouteValue?.stops.count ?? 0
        if xmasStep >= count {
            show("xmas-finale")
        } else {
            show("hunting")
        }
        report(L19Copy.photoKept, haptic: .success)
    }

    func flipIfNeeded() async {
        guard pageID == "xmas-hunt", state == "flip" else { return }
        try? await Task.sleep(nanoseconds: 2_600_000_000)
        guard pageID == "xmas-hunt", state == "flip" else { return }
        xmasStep = 0
        show("hunting")
    }

    func startHunt() {
        xmasStep = 0
        show("hunting")
        report(CheinCopy(zh: "开始走这条路线", en: "Started this route"), haptic: .success)
    }

    func anotherRoute() {
        let count = city?.routes.count ?? 1
        xmasRoute = (xmasRoute + 1) % max(count, 1)
        xmasStep = 0
        show("normal")
        report(CheinCopy(zh: "换了一条路线", en: "Switched to another route"))
    }

    func chapterIndex(of stop: L19Stop) -> Int {
        theme.chapters.firstIndex { $0.id == stop.chapterID } ?? 0
    }

    func canRead(_ stop: L19Stop) -> Bool {
        doneStops.contains(stop.id) || chapterIndex(of: stop) <= chapterIndex
    }

    func resultCopy(for stop: L19Stop, ended: Bool) -> CheinCopy {
        if let stored = kitResults[stop.id] { return stored }
        if solved.contains(stop.id) { return L19Copy.solved }
        if doneStops.contains(stop.id) { return L19Copy.skipped }
        return ended ? L19Copy.skipped : L19Copy.solved
    }

    /// Marks the stop the way the prototype does when a kit verdict lands, before 继续 closes the sheet.
    func recordKit(stopID: String, result: CheinCopy, points: Int, grantItem: Bool) {
        guard localScoring, !doneStops.contains(stopID) else { return }
        if let ruled = finishByRule(stopID, points: points) {
            if kitResults[stopID] == nil { kitResults[stopID] = result }
            pendingPrize = grantItem ? ruled.prize : nil
            return
        }
        doneStops.insert(stopID)
        solved.insert(stopID)
        self.points += points
        kitResults[stopID] = result
        guard grantItem else { return }
        let prize = L19Prizes.all[items.count % L19Prizes.all.count]
        items.append(L19Item(name: prize))
        pendingPrize = prize
    }

    func continueKit() {
        let prize = pendingPrize
        pendingPrize = nil
        shutSheets()
        show("normal")
        if let prize {
            report(CheinCopy(zh: "背包 +1 · \(prize.zh)", en: "Backpack +1 · \(prize.en)"), haptic: .success)
        }
    }
}

enum L19Format {
    static func dateLine(_ lang: CheinLang, name: String) -> String {
        let date = Date()
        let calendar = Calendar(identifier: .gregorian)
        if lang == .en {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US")
            formatter.setLocalizedDateFormatFromTemplate("EEE MMM d")
            return "\(formatter.string(from: date)) · \(name)"
        }
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        let week = calendar.component(.weekday, from: date) - 1
        let marks = Array("日一二三四五六")
        let mark = marks.indices.contains(week) ? String(marks[week]) : ""
        return "\(month)月\(day)日 周\(mark) · \(name)"
    }

    static func chapterWalk(_ count: Int, _ lang: CheinLang) -> String {
        if lang == .en { return "\(count) stops · about \(count * 9) min" }
        return "本章要走 \(count) 站 · 约 \(count * 9) 分钟"
    }

    static func walkMinutes(_ number: Int, _ lang: CheinLang) -> String {
        let minutes = 3 + (number % 4)
        if lang == .en { return "Next stop · stop \(number) · about \(minutes) min on foot" }
        return "下一站 · 第 \(number) 站 · 步行约 \(minutes) 分钟"
    }

    static func paidLine(_ count: Int, _ lang: CheinLang) -> String {
        guard count > 0 else { return "" }
        if lang == .en { return count == 1 ? " · 1 paid stop" : " · \(count) paid stops" }
        return " · 含 \(count) 处收费"
    }

    static func routeMeta(_ route: L19XmasRoute, _ lang: CheinLang) -> String {
        if lang == .en {
            return "Walk \(route.kilometers) km · about \(route.minutes) min · \(route.stops.count) trees"
        }
        return "走路 \(route.kilometers) 公里 · 约 \(route.minutes) 分钟 · \(route.stops.count) 棵树"
    }

    static func fit(_ index: Int, _ lang: CheinLang) -> String {
        switch index % 4 {
        case 0: return L19Copy.fitShort.text(lang)
        case 1: return L19Copy.fitIndoor.text(lang)
        case 2: return L19Copy.fitStroll.text(lang)
        default: return L19Copy.fitNight.text(lang)
        }
    }

    static func letter(_ index: Int) -> String {
        let letters = Array("ABCDE")
        return letters.indices.contains(index) ? String(letters[index]) : "\(index + 1)"
    }

    static func people(_ count: Int, _ lang: CheinLang) -> String {
        if lang == .en { return "\(count) \(L19Copy.playingLine.en)" }
        return "\(count) \(L19Copy.playingLine.zh)"
    }
}

struct L19LiveNotice: Equatable {
    let text: CheinCopy
    let failed: Bool
}
