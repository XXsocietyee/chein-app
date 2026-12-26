import CheinRoute
import CheinDesign
import SwiftUI
#if os(iOS)
import UIKit.UIGestureRecognizerSubclass
#endif

/// Prototype timings that CheinMotion does not tokenise.
enum L01Time {
    /// Template carousel in `proto/pages/core/roots.js`.
    static let carousel: TimeInterval = 3
    /// Pointer-down pause before the template carousel moves again.
    static let carouselPause: TimeInterval = 5
    /// Seal hold in `proto/pages/onboarding/onboarding.js`.
    static let stampHold: TimeInterval = 0.9
    /// Avatar long-press in `proto/proto.js`.
    static let statusHold: TimeInterval = 0.45
    /// Row long-press in `proto/pages/core/zz-ix.js`.
    static let pressHold: TimeInterval = 0.48
    /// Post button fan in `proto/pages/core/zz-ix.js`.
    static let fanHold: TimeInterval = 0.42
    /// Passport tile zoom in `proto/pages/roam-journey/passport.js`.
    static let passportOpen: TimeInterval = 0.56
    /// Follow-through after a sheet has travelled off with `CheinMotion.sheet`.
    static let sheetTravel: TimeInterval = 0.33
    /// `CheinMotion.push` (response 0.36, damping 0.86) has visibly settled by then.
    static let pushSettle: TimeInterval = 0.5
    /// After a location grant, the prototype moves on by itself.
    static let allowAdvance: TimeInterval = 1.3
    static let allowAdvanceReduced: TimeInterval = 0.9
}

enum L01Presence: String, CaseIterable, Identifiable {
    case online, idle, dnd, invisible
    var id: String { rawValue }
    var title: CheinCopy {
        switch self {
        case .online: CheinCopy(zh: "在线", en: "online")
        case .idle: CheinCopy(zh: "闲置", en: "Idle")
        case .dnd: CheinCopy(zh: "请勿打扰", en: "Do not disturb")
        case .invisible: CheinCopy(zh: "隐身", en: "Invisible")
        }
    }

    /// L01-1: the status menu sends nothing and nothing reads it, so the live app has no menu and no presence dot; the
    /// avatar only opens 我的. Previews and the review host keep the approved menu.
    static var offered: Bool { CheinData.samplesAllowed }
}

/// The thing a 分享 sheet sends: its name, a short text and its own public link (nil without a share base).
struct L01ShareTarget: Equatable {
    let name: String
    let text: String
    let link: String?
}

enum L01Sheet: Identifiable, Equatable {
    case qr
    case share
    case impactCard
    case account(String)
    case playerCode
    case shareProfile
    case server
    case invite
    case userBg
    case collab

    var id: String {
        switch self {
        case .qr: "qr"
        case .share: "share"
        case .impactCard: "impact-card"
        case .account(let key): "account-\(key)"
        case .playerCode: "player-code"
        case .shareProfile: "share-profile"
        case .server: "dc-server"
        case .invite: "dc-invite"
        case .userBg: "user-bg"
        case .collab: "collab"
        }
    }
}

struct L01MenuItem: Identifiable {
    var symbol: String? = nil
    let id = UUID()
    let title: CheinCopy
    var destructive = false
    let action: () -> Void
}

struct L01Menu: Identifiable {
    let id = UUID()
    var title: CheinCopy? = nil
    var message: CheinCopy? = nil
    let items: [L01MenuItem]
}

struct L01Ask: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    var destructive = false
    let action: () -> Void
}

struct L01Undo: Identifiable {
    let id = UUID()
    let message: CheinCopy
    let restore: () -> Void
}

final class L01Session: ObservableObject {
    @Published var rootID = "home" {
        didSet {
            if oldValue != rootID {
                feedOffset = 0
                plusVisible = false
            }
        }
    }
    private var feedOffset: CGFloat = 0
    @Published var posts = CheinPostSession()
    @Published var stack: [String] = [] {
        didSet {
            syncExit()
            let next = L01FrameStack.fit(entries, to: stack, params: params, states: states, left: leftEntries)
            leftEntries = next.left
            entries = next.entries
        }
    }
    /// The params and state of each page on the stack, entry by entry (`L01StackEntry`), in step with `stack`.
    @Published private(set) var entries: [L01StackEntry] = []
    /// Entries that left the stack, by route, for a page that is still sliding out (`L01FrameStack.fit`).
    private(set) var leftEntries: [L01FrameRoute: L01StackEntry] = [:]

    /// The params and state of the page `id` at `index` on the stack (`L01FrameStack.entry`).
    func entry(at index: Int, id: String) -> L01StackEntry {
        L01FrameStack.entry(at: index, id: id, entries: entries, left: leftEntries, params: params, states: states)
    }

    /// QA-349: a frame page a lane opened (`L01FrameShell(page:hosted:)`, the route resolver's `.frame` case) is a page
    /// of that lane's stack, not a second app: leaving its first page pops the page around it (`hostedLeave`) and it
    /// never falls through to its own root tabs.
    var hosted = false
    /// A hosted frame that a lane opened on a root page on purpose (`me`, `channel`, `roam`, ...) shows that root.
    var hostsRoot = false
    /// Pops the page around a hosted frame (set by `L01FrameShell` from its environment).
    var hostedLeave: (() -> Void)?
    /// The app's tab switch (`cheinRootTab` of the frame below, set by `L01FrameShell`): a hosted frame's jump to a
    /// root tab switches the app's tab instead of leaving.
    var hostedRootTab: ((String) -> Void)?

    /// The frame's exit is registered while it has pushed pages (`CheinRoute.setExit(_:for:)`), so a lane page at
    /// its own root pops this frame's top page. A frame that is gone never counts (owners are weak, reads prune).
    func syncExit() {
        if stack.isEmpty {
            CheinRoute.removeExit(for: self)
        } else {
            CheinRoute.setExit({ [weak self] in self?.back() }, for: self)
        }
    }

    /// A hosted frame's first page leaves by popping the page around it.
    private var leavesHostedPage: Bool {
        hosted && (stack.isEmpty || (stack.count == 1 && !hostsRoot))
    }

    /// A popped page can live on for a moment (`NavigationStack` may keep the view): a hosted frame drops its exit
    /// before it leaves, and while it is off screen (`L01FrameShell` onDisappear / onAppear), so the frame below is in force.
    func leaveHosted() {
        dropHostedExit()
        hostedLeave?()
    }

    func dropHostedExit() {
        guard hosted else { return }
        CheinRoute.removeExit(for: self)
    }
    /// `data-params` of the last push of each page (e.g. `topic-detail` → `["id": "t1"]`), handed to the owning lane.
    @Published var params: [String: [String: String]] = [:]
    @Published var states: [String: String] = [:]
    @Published var tab: CheinTab = .home
    @Published var menuExpanded = false
    @Published var dockCollapsed = false
    @Published var contentScrolled = false
    @Published var homeInFeed = false
    @Published var plusVisible = false
    /// Whose `postWritingClosed` is; kept here, so the page opens with the last answer and not with 发帖 for a moment.
    var postWritingFor: Int?
    /// 帖文: the server closed community writing for this player, so the page offers no 发帖. Its bar then folds on a
    /// scroll as on the other tabs, because no + takes its place.
    @Published var postWritingClosed = false {
        didSet {
            guard rootID == "post-feed", postWritingClosed != oldValue else { return }
            plusVisible = false
            dockCollapsed = false
        }
    }
    @Published var outcome: CheinCopy?
    @Published var sheet: L01Sheet?
    /// 新建帖文 is a system sheet (R3), not a pushed page.
    @Published var composePresented = false
    @Published var composeParams: [String: String] = [:]
    /// Sheets sitting under the top one. The top one scales these to 0.92.
    @Published var coveredSheets: [L01Sheet] = []
    /// Set when a hold wins, so the button's tap does not also run.
    var suppressTap = false
    @Published var menu: L01Menu?
    @Published var ask: L01Ask?
    @Published var undo: L01Undo?
    @Published var presence: L01Presence = .online
    @Published var statusOpen = false
    @Published var playing = false
    @Published var formNote: String?

    @Published var clubsTab = 0
    @Published var postTab = 0
    @Published var meTab = 0
    @Published var roamTab = 0
    @Published var firstPassport = false
    @Published var templateTab = 0
    @Published var templateChip = 0
    @Published var carousel = 0
    private var carouselHeld = false
    private var carouselPauseToken = 0
    @Published var channelQuery = ""
    @Published var hiddenChannels: Set<String> = []
    @Published var channelServer = "c1"
    @Published var closedRooms: Set<String> = []
    @Published var leftServers: Set<String> = []
    @Published var mutedServers: Set<String> = []
    @Published var readRooms: Set<String> = []
    @Published var mutedRooms: Set<String> = []
    @Published var pinnedDirects: [String] = []
    @Published var hiddenDirects: Set<String> = []
    @Published var readDirects: Set<String> = []
    @Published var mutedDirects: Set<String> = []
    @Published var unmutedDirects: Set<String> = []
    @Published var showAllChannels = true
    @Published var channelFromClub = false
    @Published var hiddenInbox: Set<String> = []
    @Published var readInbox: Set<String> = []
    @Published var inviteQuery = ""
    @Published var passportTile: String?
    @Published var burstPost: String?
    @Published var liked: Set<String> = []
    @Published var followed: Set<String> = []
    @Published var reposted: Set<String> = []
    @Published var loginPhone = ""
    @Published var loginCode = ""
    @Published var preciseOn = true
    @Published var locationOnce = false
    @Published var autoAdvance = false
    @Published var districtIndex = 0
    @Published var holdHint: CheinCopy?
    @Published var safetyPick = 0
    @Published var safetyDur = 0
    @Published var seeBattery = true
    @Published var seeETA = true
    @Published var sharing = false
    /// What the 分享 sheet shares; nil is the app itself (name and base link).
    @Published var shareTarget: L01ShareTarget?
    @Published var shareEnds: Date?
    @Published var shareStops = 0
    @Published var nearbyWho = 0
    @Published var hideNight = true
    @Published var hideRoam = false
    @Published var memoryEra = 0
    @Published var memoryID: String?
    @Published var creditAnonymous = false
    @Published var withdrawn = false
    private var preview = false
    @Published var booted = false
    private var undoToken = UUID()
    private var carouselToken = 0

    var currentID: String { stack.last ?? rootID }

    func state(for id: String) -> String { states[id] ?? "normal" }

    /// The page's state; on the stack it is the top entry of that page that changes (the page on screen).
    func setState(_ id: String, _ value: String) {
        states[id] = value
        if let index = entries.lastIndex(where: { $0.id == id }) { entries[index].state = value }
    }

    var showsMiniPlayer: Bool {
        // The bar is the prototype's fixed 外滩夜行 run; nothing live feeds it yet, so Release never shows it.
        guard CheinData.showsSample("mini-player") else { return false }
        guard stack.isEmpty, !rootID.hasPrefix("onb-") else { return false }
        if rootID == "roam", roamTab == 1 { return false }
        if dockCollapsed { return true }
        // 漫游 shows no bar over 附近活动 in the approved page (parity 12-20 round 2); it appears with the collapsed dock.
        if rootID == "home" { return homeInFeed }
        return false
    }

    /// NATIVE-RULES R2, named exception (coordinator's review of batch 25, 12-24): a pushed page never shows the tab
    /// bar, as in the approved HTML; the five tab pages do. The bar leaves with the push and returns with the pop.
    var hidesDock: Bool {
        !stack.isEmpty || rootHidesDock
    }

    /// FRAME-STACK-29: the bar is part of the tab page's layer (the stack's root), so a push covers it and the pop
    /// brings it back with the page; this is only what the tab page itself hides it for.
    var rootHidesDock: Bool {
        if rootID.hasPrefix("onb-") { return true }
        if (rootID == "post-feed" || rootID == "template") && plusVisible { return true }
        return false
    }

    var district: L01Fixtures.District { L01Fixtures.districts[districtIndex] }

    func boot(page: String, state: String, preview: Bool = false) {
        guard !booted else { return }
        booted = true
        self.preview = preview
        states[page] = state
        if L01Frame.rootIDs.contains(page) {
            rootID = page
            stack = []
            syncTab(page)
        } else {
            rootID = "home"
            stack = [page]
        }
        if preview, page == "safety-share", state == "sharing" {
            safetyDur = 1
            sharing = true
            shareEnds = Date().addingTimeInterval(58 * 60)
        }
        if preview, page == "privacy-nearby", state == "visible" { nearbyWho = 1 }
        applyPageState(page, state)
    }

    func stopSharing(_ message: CheinCopy) {
        guard sharing else { return }
        sharing = false
        shareEnds = nil
        setState("safety-share", "normal")
        shareStops += 1
        toast(message)
    }

    func applyPageState(_ page: String, _ state: String) {
        switch page {
        case "login":
            // Reference login@error: ten digits typed, so the 11-digit hint shows and 获取验证码 stays disabled.
            #if DEBUG
            if state == "error" { loginPhone = "138 0000 00" }
            if state == "submitting" { loginPhone = "138 0000 0000" }
            #else
            break
            #endif
        case "onb-account" where preview:
            let key = state == "normal" ? "save" : String(state.dropFirst(5))
            sheet = .account(key)
        case "impact-memory":
            memoryID = state == "mine-empty" ? nil : "m8"
        case "channel":
            switch state {
            case "dm":
                channelServer = "dm"
                mutedServers.remove("c1")
            case "muted":
                channelServer = "c1"
                mutedServers.insert("c1")
            case "live": channelServer = "101"
            case "live-dm": channelServer = "dm"
            case "empty", "offline", "normal", "loading", "signed-out":
                channelServer = "c1"
                mutedServers.remove("c1")
            default: break
            }
        default: break
        }
    }

    func open(_ id: String, params: [String: String] = [:]) {
        let linked = CheinLink.to(id)
        let dest = Self.tabPage[linked] ?? linked
        statusOpen = false
        // QA-349: a hosted frame never shows a root tab the person did not open; it leaves the page around it.
        // With the app's tab switch below, the jump switches the app's tab; without one, it leaves the page around it.
        if hosted, (L01Frame.rootIDs.contains(dest) || dest == "im-list" || (preview && dest == "notifications")),
           !(hostsRoot && dest == rootID) {
            let tab = L01Frame.rootIDs.contains(dest) ? dest : "channel"
            if let hostedRootTab { hostedRootTab(tab) } else { leaveHosted() }
            return
        }
        if (preview && dest == "notifications") || dest == "im-list" {
            channelFromClub = false
            channelServer = "dm"
            rootID = "channel"
            stack = []
            syncTab("channel")
            dockCollapsed = false
            menuExpanded = false
            return
        }
        if L01Frame.rootIDs.contains(dest) {
            channelFromClub = dest == "channel" && rootID == "clubs"
            if ["home", "roam", "clubs", "post-feed"].contains(dest) { menuExpanded = false }
            rootID = dest
            stack = []
            syncTab(dest)
            dockCollapsed = false
            return
        }
        if dest == "post-compose" {
            sheet = nil
            coveredSheets.removeAll()
            composeParams = params
            if states[dest] == nil { states[dest] = "normal" }
            applyPageState(dest, state(for: dest))
            composePresented = true
            return
        }
        self.params[dest] = params
        if states[dest] == nil { states[dest] = "normal" }
        // The folded bar is the tab page's scroll state; it stays with that page under the push (root layer).
        stack.append(dest)
        applyPageState(dest, state(for: dest))
    }

    func switchRoot(_ id: String, _ state: String?, _ message: CheinCopy?) {
        guard L01Frame.rootIDs.contains(id) else { return }
        if id == "me", state == "signed-out" {
            // 设置 › 退出登录 lands here: the same path as a sign-out from anywhere else.
            signedOut()
            if let message { toast(message) }
            return
        }
        closeSheets()
        if id == "roam" { roamTab = 0 }
        if let state { states[id] = state }
        open(id)
        if let message { toast(message) }
    }

    /// Decision 5 (12-24): the one sign-out path, for 退出登录 and for an account that ended anywhere else (signed in
    /// on another device, account deleted): every sheet, menu and pushed page closes, the player's cached personal
    /// data goes, and 我的 opens signed out. An expired sign-in takes `signInExpired()` instead. A hosted frame leaves
    /// this to the app's own frame.
    func signedOut() {
        heldAccountID = nil
        closeSheets()
        menu = nil
        ask = nil
        undo = nil
        statusOpen = false
        posts = CheinPostSession()
        liked = []
        followed = []
        reposted = []
        shareTarget = nil
        loginPhone = ""
        loginCode = ""
        states["me"] = "signed-out"
        open("me")
    }

    /// An expired sign-in while the app holds the open pages (`ExpiredPageHold`): the page and what was typed in it
    /// stay while the person signs in again or goes on as a guest. The stack, the open sheet and `posts` stay; only
    /// 我的 is signed out and the account's likes, follows and reposts go. No jump to 我的.
    func signInExpired() {
        liked = []
        followed = []
        reposted = []
        states["me"] = "signed-out"
    }

    /// Whose pages stay open after an expired sign-in (`signInExpired`), until somebody signs in or the frame signs out.
    private var heldAccountID: Int?

    /// The host's account changed. A signed-in account that became nil signs the frame out, or, when the app holds
    /// the open pages after an expiry (`pagesHeld`), only drops the account's own marks. A direct change to another
    /// account (linking a phone number) drops the old account's likes, follows and reposts. Signing in
    /// changes nothing, except when another person signs in over held pages: those are the first person's, so they
    /// close as on a sign-out and the new person's 我的 opens. The prototype's unbound account changes nothing here.
    func accountChanged(from old: L01AccountSource, to new: L01AccountSource, pagesHeld: Bool = false) {
        guard !hosted else { return }
        switch (old, new) {
        case (.signedIn(let before), .signedOut):
            if pagesHeld {
                heldAccountID = before.id
                signInExpired()
            } else {
                signedOut()
            }
        case (.signedOut, .signedIn(let after)):
            let owner = heldAccountID
            heldAccountID = nil
            guard let first = owner, first != after.id else { return }
            outcome = nil
            signedOut()
            states["me"] = "normal"
        case (.signedIn(let before), .signedIn(let after)) where before.id != after.id:
            liked = []
            followed = []
            reposted = []
        default:
            break
        }
    }

    func back() {
        if leavesHostedPage {
            leaveHosted()
            return
        }
        guard !stack.isEmpty else { return }
        stack.removeLast()
    }

    /// FRAME-STACK-29: the system popped `count` pages (back button, edge swipe, long press on back): what `back()` does,
    /// that many times, in one change. A hosted frame's first page is the root of its system stack: the stack around
    /// it pops that one (and its own back still goes through `leaveHosted`).
    func systemPop(_ count: Int) {
        let kept = L01FrameStack.firstPushed(stack: stack, hosted: hosted, hostsRoot: hostsRoot)
        let drop = min(count, stack.count - kept)
        guard drop > 0 else { return }
        stack.removeLast(drop)
    }

    /// The root of the frame's system stack and its pushed path (`L01FrameStack`).
    var stackRoot: String { L01FrameStack.root(stack: stack, rootID: rootID, hosted: hosted, hostsRoot: hostsRoot) }
    var stackPath: [L01FrameRoute] { L01FrameStack.path(stack: stack, hosted: hosted, hostsRoot: hostsRoot) }
    /// The stack's root is the tab page (`rootID`), not a hosted frame's first page.
    var rootIsTab: Bool { L01FrameStack.firstPushed(stack: stack, hosted: hosted, hostsRoot: hostsRoot) == 0 }

    /// The system wrote `next` into the stack's path.
    func systemPath(_ next: [L01FrameRoute]) {
        systemPop(L01FrameStack.popCount(stack: stack, hosted: hosted, hostsRoot: hostsRoot, next: next))
    }

    func consumeTap(_ action: () -> Void) {
        if suppressTap {
            suppressTap = false
            return
        }
        action()
    }

    func presentSheet(_ next: L01Sheet) {
        if sheet == next { return }
        if let current = sheet {
            coveredSheets.removeAll { $0 == next }
            coveredSheets.append(current)
        }
        sheet = next
    }

    /// Pops the top sheet; the one it covered comes back.
    func dismissSheet() {
        guard sheet != nil else { return }
        sheet = coveredSheets.popLast()
    }

    /// The native sheet at `depth` was swiped away: drop it and every sheet stacked on it.
    func popSheets(to depth: Int) {
        var layers = coveredSheets + (sheet.map { [$0] } ?? [])
        guard layers.count > depth else { return }
        layers.removeLast(layers.count - depth)
        sheet = layers.popLast()
        coveredSheets = layers
    }

    func closeSheets() {
        coveredSheets.removeAll()
        sheet = nil
        composePresented = false
    }

    /// Opens a tab at its root, from the bar or from a button on a page. The folded bar opens by its own tap
    /// (`collapsedTab`), so a button on a scrolled page never needs a second tap.
    func select(tab next: CheinTab) {
        let id: String
        switch next {
        case .home: id = "home"
        case .roam: id = "roam"
        case .clubs: id = "clubs"
        case .posts: id = "post-feed"
        }
        open(id)
    }

    func tapAvatar() {
        dockCollapsed = false
        if rootID != "me" || !stack.isEmpty {
            open("me")
            menuExpanded = true
        } else if !menuExpanded {
            menuExpanded = true
        } else if L01Presence.offered {
            statusOpen.toggle()
        }
    }

    /// The dock calls the template page 发布, and the post feed 帖文.
    private static let tabPage = ["publish": "template", "posts": "post-feed"]

    func syncTab(_ id: String) {
        switch id {
        case "home": tab = .home
        case "roam": tab = .roam
        case "clubs": tab = .clubs
        case "post-feed": tab = .posts
        default: break
        }
    }

    func updateScroll(_ y: CGFloat) {
        guard stack.isEmpty else { return }
        let scrolled = y < -CheinSpace.hit
        contentScrolled = scrolled
        if rootID == "post-feed" && !postWritingClosed {
            // proto.js restores the dock when scrolling back, even far from the top.
            let distance = -y
            let delta = distance - feedOffset
            // Accumulate small samples from the last turning point on high-refresh displays.
            if plusVisible {
                if delta < -CheinSpace.postScrollDelta || distance < CheinSpace.postLauncherSide {
                    plusVisible = false
                    feedOffset = distance
                } else {
                    feedOffset = max(feedOffset, distance)
                }
            } else if delta > CheinSpace.postScrollDelta && distance > CheinSpace.postLauncher {
                plusVisible = true
                feedOffset = distance
            } else {
                feedOffset = min(feedOffset, distance)
            }
        } else if rootID == "template" {
            plusVisible = scrolled
            dockCollapsed = false
        } else {
            dockCollapsed = scrolled
            plusVisible = false
            // The expanded avatar menu spans the dock; on 主页 any scroll folds it so rows behind it stay reachable.
            if scrolled || (rootID == "me" && y < 0) { menuExpanded = false }
        }
    }

    func noteFeed(_ minY: CGFloat) {
        guard rootID == "home", stack.isEmpty else { return }
        homeInFeed = minY < CheinSpace.rowHeight * 6
    }

    func toast(_ copy: CheinCopy) { outcome = copy }

    /// 分享: `target` is what the sheet shares (a post's own name and link); nil shares the app.
    func presentShare(_ target: L01ShareTarget? = nil) {
        shareTarget = target
        presentSheet(.share)
    }

    func askConfirm(_ ask: L01Ask) { self.ask = ask }

    func offerUndo(_ message: CheinCopy, restore: @escaping () -> Void) {
        let box = L01Undo(message: message, restore: restore)
        undo = box
        undoToken = box.id
        let token = box.id
        DispatchQueue.main.asyncAfter(deadline: .now() + CheinUndo.window) { [weak self] in
            guard let self, self.undoToken == token else { return }
            self.undo = nil
        }
    }

    func performUndo() {
        undo?.restore()
        undoToken = UUID()
        undo = nil
        toast(CheinCopy(zh: "已撤销", en: "Undone"))
    }

    /// Live 模板 carousel size (L01FrameData); nil keeps the prototype's three cards.
    var carouselCount: Int? = nil

    func startCarousel() {
        carouselToken += 1
        let token = carouselToken
        func tick() {
            DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.carousel) { [weak self] in
                guard let self, self.carouselToken == token, self.currentID == "template" else { return }
                let count = min(3, self.carouselCount ?? L01Fixtures.topics.count)
                guard count > 0 else { return }
                if !self.carouselHeld { self.carousel = (self.carousel + 1) % count }
                tick()
            }
        }
        tick()
    }

    func holdCarousel() {
        carouselHeld = true
        carouselPauseToken += 1
        let token = carouselPauseToken
        DispatchQueue.main.asyncAfter(deadline: .now() + L01Time.carouselPause) { [weak self] in
            guard let self, self.carouselPauseToken == token else { return }
            self.carouselHeld = false
        }
    }

    func finishLogin(authenticated: Bool) {
        guard authenticated, currentID == "login" else { return }
        setState("me", "normal")
        if stack.count >= 2, stack.last == "login" {
            let pending = stack[stack.count - 2]
            back()
            let title = L01Copy.title(pending)
            if title.zh == pending {
                toast(CheinCopy(zh: "已登录，继续刚才的操作", en: "Signed in, continuing your last action"))
            } else {
                toast(CheinCopy(zh: "已登录，继续「\(title.zh)」", en: "Signed in, continuing “\(title.en)”"))
            }
            return
        }
        // QA-349: signed in from a page a lane opened (♡ on a post): back to that page, never a second 我的.
        if hosted {
            back()
            return
        }
        open("me")
    }

    func deleteChannel(_ id: String) {
        hiddenChannels.insert(id)
        hiddenChannels = hiddenChannels
        offerUndo(CheinCopy(zh: "已删除", en: "Deleted")) { [weak self] in
            self?.hiddenChannels.remove(id)
            self?.hiddenChannels = self?.hiddenChannels ?? []
        }
    }

    func deleteDirect(_ id: String) {
        hiddenDirects.insert(id)
        hiddenDirects = hiddenDirects
        offerUndo(CheinCopy(zh: "已删除", en: "Deleted")) { [weak self] in
            self?.hiddenDirects.remove(id)
            self?.hiddenDirects = self?.hiddenDirects ?? []
        }
    }

    var visibleServers: [L01Fixtures.Server] {
        L01Fixtures.servers.filter { !leftServers.contains($0.id) }
    }

    func server(id: String) -> L01Fixtures.Server? {
        L01Fixtures.servers.first { $0.id == id }
    }

    func leaveServer(_ id: String) {
        guard let server = server(id: id) else { return }
        leftServers.insert(id)
        leftServers = leftServers
        if channelServer == id { channelServer = visibleServers.first?.id ?? "dm" }
        toast(CheinCopy(zh: "已退出「\(server.name.zh)」", en: "Left “\(server.name.en)”"))
    }

    func toggleServerMute(_ id: String) {
        if mutedServers.contains(id) {
            mutedServers.remove(id)
            toast(CheinCopy(zh: "已恢复通知", en: "Notifications restored"))
        } else {
            mutedServers.insert(id)
            toast(CheinCopy(zh: "已开启免打扰 · @提及仍会提醒", en: "Do Not Disturb on · @mentions still notify you"))
        }
        mutedServers = mutedServers
    }

    func markServerRead(_ id: String) {
        guard let server = server(id: id) else { return }
        for room in server.groups.flatMap(\.rooms) { readRooms.insert(room.id) }
        readRooms = readRooms
        toast(CheinCopy(zh: "已全部标为已读", en: "All marked as read"))
    }

    func orderedDirects() -> [L01Fixtures.Direct] {
        let rows = L01Fixtures.directs.filter { !hiddenDirects.contains($0.id) }
        return rows.sorted { pinnedDirects.contains($0.id) && !pinnedDirects.contains($1.id) }
    }

    func directMuted(_ row: L01Fixtures.Direct) -> Bool {
        if unmutedDirects.contains(row.id) { return false }
        return row.startsMuted || mutedDirects.contains(row.id)
    }

    func muteDirect(_ row: L01Fixtures.Direct) {
        unmutedDirects.remove(row.id)
        mutedDirects.insert(row.id)
        unmutedDirects = unmutedDirects
        mutedDirects = mutedDirects
        toast(CheinCopy(zh: "已静音，@提及仍会提醒", en: "Muted. @mentions still notify you"))
    }

    func toggleLike(_ id: String) {
        if liked.contains(id) { liked.remove(id) } else { liked.insert(id) }
        liked = liked
    }

    func forceLike(_ id: String) {
        if !liked.contains(id) {
            liked.insert(id)
            liked = liked
        }
        burstPost = id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            guard self?.burstPost == id else { return }
            self?.burstPost = nil
        }
    }

    func toggleFollow(_ id: String) {
        if followed.contains(id) {
            followed.remove(id)
            toast(CheinCopy(zh: "已取消关注", en: "Unfollowed"))
        } else {
            followed.insert(id)
            toast(CheinCopy(zh: "已关注", en: "Following"))
        }
        followed = followed
    }

    func toggleRepost(_ id: String) {
        if reposted.contains(id) {
            reposted.remove(id)
            toast(CheinCopy(zh: "已取消转发", en: "Repost canceled"))
        } else {
            reposted.insert(id)
            toast(CheinCopy(zh: "已转发", en: "Reposted"))
        }
        reposted = reposted
    }

    func shareOutcome(_ index: Int) {
        let copies = [
            CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend"),
            CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments"),
            CheinCopy(zh: "已复制链接", en: "Link copied"),
            CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Touch and hold to save"),
            CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
        ]
        // F10: the sheet has no real share target or link; outside previews say so instead of a fake success.
        toast(CheinData.samplesAllowed ? copies[index] : CheinCopy(zh: "暂时不能分享", en: "Sharing isn't available right now"))
        sheet = nil
    }

    func postMoreMenu() -> L01Menu {
        L01Menu(items: [
            L01MenuItem(title: CheinCopy(zh: "保存", en: "Save")) { [weak self] in
                self?.toast(CheinData.samplesAllowed ? CheinCopy(zh: "已保存", en: "Saved") : CheinCopy(zh: "这条内容暂时不能保存", en: "This post can't be saved right now"))
            },
            L01MenuItem(title: CheinCopy(zh: "复制链接", en: "Copy link")) { [weak self] in
                self?.toast(CheinData.samplesAllowed ? CheinCopy(zh: "链接已复制", en: "Link copied") : CheinCopy(zh: "该内容暂无链接", en: "No link for this post yet"))
            },
            L01MenuItem(title: CheinCopy(zh: "不感兴趣", en: "Not interested")) { [weak self] in self?.toast(CheinCopy(zh: "将减少此类内容", en: "You'll see less of this")) },
            // QA-166: a card with no server id cannot be blocked or reported; outside previews say so instead of a fake success.
            L01MenuItem(title: CheinCopy(zh: "屏蔽", en: "Block")) { [weak self] in
                self?.toast(CheinData.samplesAllowed ? CheinCopy(zh: "已屏蔽", en: "Blocked") : CheinCopy(zh: "这条内容暂时不能屏蔽", en: "This post can't be blocked right now"))
            },
            L01MenuItem(title: CheinCopy(zh: "举报", en: "Report"), destructive: true) { [weak self] in
                self?.toast(CheinData.samplesAllowed ? CheinCopy(zh: "已提交举报", en: "Report submitted") : CheinCopy(zh: "这条内容暂时不能举报", en: "This post can't be reported right now"))
            }
        ])
    }

    func threadRepostMenu() -> L01Menu {
        L01Menu(items: [
            L01MenuItem(title: CheinCopy(zh: "转发", en: "Repost")) { [weak self] in
                self?.toast(CheinData.samplesAllowed ? CheinCopy(zh: "已转发", en: "Reposted") : CheinCopy(zh: "暂时不能转发", en: "Reposting isn't available right now"))
            },
            L01MenuItem(title: CheinCopy(zh: "引用", en: "Quote")) { [weak self] in self?.open("post-compose") }
        ])
    }

    func fabMenu() -> L01Menu {
        L01Menu(items: [
            L01MenuItem(symbol: "pencil", title: CheinCopy(zh: "写帖文", en: "Write a post")) { [weak self] in self?.open("post-compose") },
            L01MenuItem(symbol: "camera.fill", title: CheinCopy(zh: "发照片", en: "Post photos")) { [weak self] in self?.open("post-compose", params: ["photo": "1"]) },
            L01MenuItem(symbol: "sparkle", title: CheinCopy(zh: "发起投票", en: "Start a poll")) { [weak self] in self?.open("post-compose", params: ["poll": "1"]) }
        ])
    }

    func postHoldMenu() -> L01Menu {
        // F10: sample cards only (live posts use their own menu); outside previews only 举报 stays.
        guard CheinData.samplesAllowed else {
            return L01Menu(items: [
                L01MenuItem(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报", en: "Report"), destructive: true) { [weak self] in self?.open("report") }
            ])
        }
        return L01Menu(items: [
            L01MenuItem(symbol: "square.and.arrow.up", title: CheinCopy(zh: "分享", en: "Share")) { [weak self] in self?.presentShare() },
            L01MenuItem(symbol: "star", title: CheinCopy(zh: "收藏", en: "Save")) { [weak self] in self?.toast(CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it in Profile → Saved")) },
            L01MenuItem(symbol: "link", title: CheinCopy(zh: "复制链接", en: "Copy link")) { [weak self] in self?.toast(CheinCopy(zh: "已复制链接", en: "Link copied")) },
            L01MenuItem(symbol: "xmark", title: CheinCopy(zh: "不感兴趣", en: "Not interested")) { [weak self] in self?.toast(CheinCopy(zh: "将减少类似内容", en: "You'll see less like this")) },
            L01MenuItem(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "举报", en: "Report"), destructive: true) { [weak self] in self?.open("report") }
        ])
    }

    /// zz-ix.js: 预览 replays the card's own push, params included.
    func cardHoldMenu(page: String, params: [String: String] = [:]) -> L01Menu {
        // F10: share / save / copy link / not interested have no backend here; outside previews only 预览 stays.
        guard CheinData.samplesAllowed else {
            return L01Menu(items: [
                L01MenuItem(symbol: "eye", title: CheinCopy(zh: "预览", en: "Preview")) { [weak self] in self?.open(page, params: params) }
            ])
        }
        return L01Menu(items: [
            L01MenuItem(symbol: "square.and.arrow.up", title: CheinCopy(zh: "分享", en: "Share")) { [weak self] in self?.presentShare() },
            L01MenuItem(symbol: "star", title: CheinCopy(zh: "收藏", en: "Save")) { [weak self] in self?.toast(CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it in Profile → Saved")) },
            L01MenuItem(symbol: "link", title: CheinCopy(zh: "复制链接", en: "Copy link")) { [weak self] in self?.toast(CheinCopy(zh: "已复制链接", en: "Link copied")) },
            L01MenuItem(symbol: "eye", title: CheinCopy(zh: "预览", en: "Preview")) { [weak self] in self?.open(page, params: params) },
            L01MenuItem(symbol: "xmark", title: CheinCopy(zh: "不感兴趣", en: "Not interested")) { [weak self] in self?.toast(CheinCopy(zh: "将减少类似内容", en: "You'll see less like this")) }
        ])
    }

    /// zz-ix.js: 出示核销码 replays the ticket's own push (`play-hub` with the topic id).
    func ticketHoldMenu(params: [String: String] = [:]) -> L01Menu {
        L01Menu(items: [
            L01MenuItem(symbol: "qrcode", title: CheinCopy(zh: "出示核销码", en: "Show redemption code")) { [weak self] in self?.open("play-hub", params: params) },
            L01MenuItem(symbol: "gift", title: CheinCopy(zh: "转赠好友", en: "Gift to a friend")) { [weak self] in self?.toast(CheinCopy(zh: "选择要转赠的好友", en: "Choose a friend to gift")) },
            L01MenuItem(symbol: "calendar", title: CheinCopy(zh: "加入日历", en: "Add to calendar")) { [weak self] in self?.toast(CheinCopy(zh: "已加入日历 · 开始前 1 小时提醒", en: "Added to Calendar · reminder 1 hour before")) },
            L01MenuItem(symbol: "arrow.uturn.backward", title: CheinCopy(zh: "申请退款", en: "Request refund"), destructive: true) { [weak self] in
                self?.askConfirm(L01Ask(
                    title: CheinCopy(zh: "申请退款？", en: "Request a refund?"),
                    message: CheinCopy(zh: "退款会原路返回，通常 1–3 个工作日到账。", en: "The refund goes back the same way and usually arrives in 1–3 business days."),
                    confirm: CheinCopy(zh: "申请退款", en: "Request refund"),
                    destructive: true,
                    action: { self?.open("refund") }
                ))
            }
        ])
    }

    func channelHoldMenu() -> L01Menu {
        L01Menu(items: [
            L01MenuItem(title: CheinCopy(zh: "标为已读", en: "Mark as read")) { [weak self] in self?.toast(CheinCopy(zh: "已标为已读", en: "Marked as read")) },
            L01MenuItem(title: CheinCopy(zh: "静音频道", en: "Mute channel")) { [weak self] in self?.toast(CheinCopy(zh: "已静音，@提及仍会提醒", en: "Muted. @mentions still notify you")) },
            L01MenuItem(title: CheinCopy(zh: "复制链接", en: "Copy link")) { [weak self] in self?.toast(CheinCopy(zh: "已复制链接", en: "Link copied")) },
            L01MenuItem(title: CheinCopy(zh: "频道设置", en: "Channel settings")) { [weak self] in self?.open("channel-info") }
        ])
    }

    func publishMenu() -> L01Menu {
        var items: [L01MenuItem] = [
            L01MenuItem(title: CheinCopy(zh: "发布主题", en: "Publish theme")) { [weak self] in self?.open("publish-topic") },
            L01MenuItem(title: CheinCopy(zh: "发布玩法模板", en: "Publish game template")) { [weak self] in self?.open("publish-template") }
        ]
        // QA-175 (owner #16 / #50): live opens the app's game import (api/external-game/*); samples keep the prototype.
        if CheinData.showsSample("game-import") || CheinSessionPage.gameImportLive {
            items.append(L01MenuItem(title: CheinCopy(zh: "导入游戏", en: "Import game")) { [weak self] in self?.open("game-import") })
        }
        return L01Menu(
            title: CheinCopy(zh: "发布模板", en: "Publish"),
            message: CheinCopy(zh: "选择你要发布的内容", en: "What would you like to publish?"),
            items: items
        )
    }

    func confirmDelete() {
        askConfirm(L01Ask(
            title: CheinCopy(zh: "删除这条内容？", en: "Delete this?"),
            message: CheinCopy(zh: "删除后其他人将看不到它。", en: "Once deleted, other people can't see it."),
            confirm: CheinCopy(zh: "删除", en: "Delete"),
            destructive: true,
            action: { [weak self] in self?.toast(CheinCopy(zh: "已删除", en: "Deleted")) }
        ))
    }
}

struct L01Text: View {
    @Environment(\.cheinLang) private var lang
    let copy: CheinCopy
    init(_ copy: CheinCopy) { self.copy = copy }
    var body: some View {
        Text(copy.text(lang))
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct L01Button: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var kind: CheinButton.Kind = .primary
    var enabled: Bool = true
    var disabledReason: CheinCopy? = nil
    var haptic: CheinHaptic = .medium
    let action: () -> Void

    var body: some View {
        CheinButton(
            title.text(lang),
            kind: kind,
            enabled: enabled,
            disabledReason: disabledReason?.text(lang),
            haptic: haptic,
            action: action
        )
    }
}

struct L01PressStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L01IconButton: View {
    let system: String
    var label: CheinCopy
    var haptic: CheinHaptic = .selection
    var identifier: String? = nil
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .cheinBarText()
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: 0.9))
        .foregroundStyle(CheinColor.textPrimary)
        .accessibilityShowsLargeContentViewer { Label(label.text(lang), systemImage: system) }
        .accessibilityLabel(Text(label.text(lang)))
        .modifier(L01OptionalIdentifier(id: identifier))
        .cheinHaptic(haptic, trigger: taps)
    }
}

struct L01OptionalIdentifier: ViewModifier {
    let id: String?
    func body(content: Content) -> some View {
        if let id {
            content.accessibilityIdentifier(id)
        } else {
            content
        }
    }
}

struct L01Segments: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    @Binding var index: Int

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(titles.indices, id: \.self) { i in
                    CheinChip(titles[i].text(lang), isOn: index == i) { index = i }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .cheinHaptic(.selection, trigger: index)
    }
}

struct L01WideTabs: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    @Binding var index: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    index = i
                } label: {
                    VStack(spacing: 0) {
                        Text(titles[i].text(lang))
                            .font(.chein(.footnote, weight: index == i ? .bold : .medium))
                            .foregroundStyle(index == i ? CheinColor.textPrimary : CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.center)
                        Capsule()
                            .fill(index == i ? CheinColor.textPrimary : Color.clear)
                            .frame(width: CheinSpace.cta, height: CheinRadius.xs / 2)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01PressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: index)
    }
}

struct L01FolderTabs: View {
    @Environment(\.cheinLang) private var lang
    let titles: [CheinCopy]
    let counts: [Int]
    @Binding var index: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    index = i
                } label: {
                    HStack(spacing: CheinSpace.cardGap) {
                        Text(titles[i].text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(counts.indices.contains(i) ? counts[i] : 0)")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, CheinRadius.xs)
                            .frame(minHeight: CheinRadius.l)
                            .background(CheinColor.accent, in: Capsule())
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background(index == i ? CheinColor.ground.opacity(0.55) : Color.clear, in: Capsule())
                }
                .buttonStyle(L01PressStyle())
            }
        }
        .padding(CheinRadius.xs / 2)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.push, value: index)
        .cheinHaptic(.selection, trigger: index)
    }
}

extension EnvironmentValues {
    @Entry var l01Lift: Binding<L01ChanLift?>? = nil
}

#if os(iOS)
/// Controls inside a card that its hold never starts on: the live 分享 is a `ShareLink`, which cannot ask
/// `suppressTap`, so a hold there would open both the card's menu and the share sheet.
@MainActor enum L01HoldExclusion {
    final class Box {
        weak var view: UIView?
        init(_ view: UIView) { self.view = view }
    }

    private static var boxes: [Box] = []

    static func add(_ view: UIView) {
        boxes.removeAll { $0.view == nil || $0.view === view }
        boxes.append(Box(view))
    }

    /// The touch began inside a registered control that is on screen in the touch's window.
    static func covers(_ touch: UITouch) -> Bool {
        boxes.contains { box in
            guard let view = box.view, let window = view.window, window === touch.window else { return false }
            return view.bounds.contains(touch.location(in: view))
        }
    }
}

/// The 0-touch view behind a control outside the hold; it registers itself with `L01HoldExclusion`.
struct L01OutsideHoldProbe: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.backgroundColor = .clear
        L01HoldExclusion.add(view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

extension View {
    /// This control is outside its card's hold (`L01CardPress`): a press on it never opens the card's menu.
    func l01OutsideHold() -> some View {
        background {
            L01OutsideHoldProbe()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

@available(iOS 18.0, *)
struct L01CardPress: UIGestureRecognizerRepresentable {
    var hold: TimeInterval
    var pressing: (Bool) -> Void
    var activate: () -> Void

    final class Recognizer: UILongPressGestureRecognizer {
        var pressing: (Bool) -> Void = { _ in }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            super.touchesBegan(touches, with: event)
            // A press that starts on a control outside the hold (`l01OutsideHold`, the live 分享) never lifts the card.
            if touches.contains(where: { L01HoldExclusion.covers($0) }) {
                state = .failed
                return
            }
            if state == .possible { pressing(true) }
        }

        override func reset() {
            super.reset()
            pressing(false)
        }
    }

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let gesture = Recognizer()
        gesture.minimumPressDuration = hold
        gesture.allowableMovement = CheinRadius.xs
        gesture.pressing = pressing
        return gesture
    }

    func handleUIGestureRecognizerAction(_ recognizer: Recognizer, context: Context) {
        if recognizer.state == .began {
            pressing(false)
            activate()
        }
    }
}
#endif

// A plain button consumes the press before its enclosing card can lift.
struct L01CardTap: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onTapGesture { configuration.trigger() }
            .accessibilityRepresentation {
                Button { configuration.trigger() } label: { configuration.label }
                    .buttonStyle(.plain)
            }
    }
}

struct L01Hold<Content: View>: View {
    var hold: TimeInterval
    private var make: (() -> L01Menu)?
    private var action: (() -> Void)?
    @ViewBuilder var content: () -> Content
    @EnvironmentObject private var session: L01Session
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.cheinLang) private var lang
    @Environment(\.l01Lift) private var lift
    @GestureState private var legacyDown = false
    @State private var nativeDown = false
    private var down: Bool { legacyDown || nativeDown }
    @State private var lifts = 0

    init(hold: TimeInterval = L01Time.pressHold, make: @escaping () -> L01Menu, @ViewBuilder content: @escaping () -> Content) {
        self.hold = hold
        self.make = make
        self.action = nil
        self.content = content
    }

    init(hold: TimeInterval = L01Time.pressHold, action: @escaping () -> Void, @ViewBuilder content: @escaping () -> Content) {
        self.hold = hold
        self.make = nil
        self.action = action
        self.content = content
    }

    var body: some View {
        L01ChanAnchor { frame in
            let card = content()
                .scaleEffect(down && !reduce ? 0.97 : 1)
                .animation(reduce ? nil : (down && make != nil ? .timingCurve(0.25, 0.1, 0.25, 1, duration: 0.45) : CheinMotion.press), value: down)
            let activate = {
                session.suppressTap = true
                present(at: frame())
            }
            Group {
                #if os(iOS)
                if #available(iOS 18.0, *), make != nil {
                    card.gesture(L01CardPress(hold: hold, pressing: { nativeDown = $0 }, activate: activate))
                } else {
                    fallback(card, activate)
                }
                #else
                fallback(card, activate)
                #endif
            }
                .accessibilityAction(named: Text(CheinCopy(zh: "更多操作", en: "More actions").text(lang))) {
                    present(at: frame())
                }
        }
        .cheinHaptic(.medium, trigger: lifts)
    }

    private func fallback(_ card: some View, _ activate: @escaping () -> Void) -> some View {
        card.simultaneousGesture(
            LongPressGesture(minimumDuration: hold, maximumDistance: CheinRadius.xs)
                .updating($legacyDown) { value, state, _ in state = value }
                .onEnded { _ in activate() }
        )
    }

    private func present(at frame: CGRect) {
        lifts += 1
        guard let make else {
            action?()
            return
        }
        let menu = make()
        guard let lift, !frame.isEmpty else {
            session.menu = menu
            return
        }
        lift.wrappedValue = L01ChanLift(
            frame: frame,
            preview: AnyView(content().frame(width: frame.width).fixedSize(horizontal: false, vertical: true)),
            title: menu.title,
            items: menu.items.map { L01ChanLiftItem(title: $0.title, symbol: $0.symbol, destructive: $0.destructive, run: $0.action) }
        )
    }
}

struct L01RowSwipe<Content: View>: View {
    let actions: [CheinCopy]
    let onAction: (CheinCopy) -> Void
    let onDelete: () -> Void
    @ViewBuilder var content: () -> Content
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L01Session
    @State private var offset: CGFloat = 0

    var body: some View {
        let width = CGFloat(max(actions.count, 1)) * CheinSpace.rowHeight
        ZStack(alignment: .trailing) {
            HStack(spacing: 0) {
                ForEach(actions.indices, id: \.self) { index in
                    let title = actions[index]
                    let destructive = title.zh == "删除" || title.zh == "拒绝" || title.zh == "撤回"
                    swipeButton(title, fill: destructive ? CheinColor.swipeDelete : CheinColor.swipeMute) {
                        if title.zh == "删除" {
                            onDelete()
                        } else {
                            onAction(title)
                        }
                    }
                }
            }
            content()
                .offset(x: offset)
                .gesture(
                    DragGesture(minimumDistance: CheinSpace.side)
                        .onChanged { value in
                            let raw = value.translation.width
                            offset = raw > 0 ? raw / 3 : raw
                            if abs(raw) > 8 { session.suppressTap = true }
                        }
                        .onEnded { value in
                            let travel = value.translation.width
                            if travel < -width, actions.contains(where: { $0.zh == "删除" }) {
                                onDelete()
                                offset = 0
                            } else if travel < -width * 0.4 {
                                withAnimation(CheinMotion.swipeBackFinish) { offset = -width }
                            } else {
                                withAnimation(CheinMotion.swipeBackCancel) { offset = 0 }
                            }
                        }
                )
        }
        .clipped()
    }

    private func swipeButton(_ title: CheinCopy, fill: Color, action: @escaping () -> Void) -> some View {
        Button {
            offset = 0
            action()
        } label: {
            Text(title.text(lang))
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
        }
        .buttonStyle(L01PressStyle())
        .background(fill)
    }
}

struct L01Empty: View {
    let title: CheinCopy
    let detail: CheinCopy
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Image(systemName: "sparkles")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
            L01Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(detail)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
            if let actionTitle, let action {
                L01Button(title: actionTitle, action: action)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
    }
}

struct L01Skeleton: View {
    var rows: Int = 4
    var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ForEach(0..<rows, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text("Loading"))
    }
}

struct L01Banner: View {
    let text: CheinCopy
    var symbol: String = "exclamationmark.triangle"
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.warning)
            L01Text(text)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textPrimary)
            Spacer(minLength: CheinSpace.side)
            if let actionTitle, let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    Text(actionTitle.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01PressStyle())
                .cheinHaptic(.light, trigger: taps)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }
}

struct L01SignedOut: View {
    var detail: CheinCopy = CheinCopy(zh: "登录城瘾，同步你的票夹、俱乐部和城市印记", en: "Sign in to Chein to sync your ticket wallet, clubs, and city stamps")
    @EnvironmentObject private var session: L01Session

    /// Reference privacy-nearby@signed-out: the centred proto.js halo box with an auto-width 登录.
    var body: some View {
        L01ClubsStateBox(
            symbol: "person.fill",
            title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
            detail: detail,
            actionTitle: CheinCopy(zh: "登录", en: "Sign in"),
            halo: true
        ) { session.open("login") }
    }
}

struct L01SectionHead: View {
    let title: CheinCopy
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            L01Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Spacer(minLength: CheinSpace.side)
            if let actionTitle, let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    Text(actionTitle.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01PressStyle())
                .cheinHaptic(.selection, trigger: taps)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct L01PushedHeader<Trailing: View>: View {
    let title: CheinCopy
    @ViewBuilder var trailing: () -> Trailing
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinPushedPage) private var pushed

    var body: some View {
        if pushed {
            // FRAME-STACK-29: a system push. The bar carries the back, the title (large, where the HTML has it under
            // the back row) and the trailing control: one bar, one back, one title, and no drawn row under the bar.
            Color.clear
                .frame(height: 0)
                .accessibilityHidden(true)
                .l01SystemTitle(title, trailing: trailing)
        } else {
            drawn
        }
    }

    private var drawn: some View {
        VStack(alignment: .leading, spacing: CheinSpace.titleToContent) {
            HStack {
                CheinBackButton { session.back() }
                Spacer(minLength: CheinSpace.side)
                trailing()
            }
            L01Text(title)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

extension View {
    /// FRAME-STACK-29: the page's title in the system bar as a large title, and its top control in the bar's trailing place.
    func l01SystemTitle<Trailing: View>(_ title: CheinCopy, @ViewBuilder trailing: () -> Trailing) -> some View {
        modifier(L01SystemTitle(title: title, trailing: trailing()))
    }
}

private struct L01SystemTitle<Trailing: View>: ViewModifier {
    let title: CheinCopy
    let trailing: Trailing
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .navigationTitle(title.text(lang))
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if Trailing.self != EmptyView.self {
                    ToolbarItem(placement: .topBarTrailing) { trailing }
                }
            }
        #else
        content.navigationTitle(title.text(lang))
        #endif
    }
}

extension L01PushedHeader where Trailing == EmptyView {
    init(title: CheinCopy) {
        self.title = title
        self.trailing = { EmptyView() }
    }
}

struct L01Card<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L01Scroll<Content: View>: View {
    @EnvironmentObject private var session: L01Session
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            content()
                .background(alignment: .top) {
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: L01OffsetKey.self,
                            value: geo.frame(in: .named("l01scroll")).minY
                        )
                    }
                }
                .padding(.bottom, CheinSpace.rowHeight * 2)
        }
        .coordinateSpace(name: "l01scroll")
        .onPreferenceChange(L01OffsetKey.self) { session.updateScroll($0) }
    }
}

struct L01FeedKey: PreferenceKey {
    /// No report yet means the feed is not on screen (a 0 default read as "scrolled into the feed"
    /// and showed 继续游戏 over the home hero at launch).
    static var defaultValue: CGFloat = .infinity
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct L01OffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// QA-259: the 漫游护照 官方活动 play opens `official-detail` with no event id. Hosted, that is the session's roam
/// official-event entry (`api/official/active-for-roam`, MP onPassportPlayTap('event')), never the checkout lane's
/// id-less 暂时无法查看此活动 page. An `official-detail` that carries its own id keeps the lane route.
enum L01HostedPage {
    static func sessionPath(for id: String, params: [String: String]) -> String? {
        if id == "club-chat", let club = params["id"], CheinSendToChatRequest.isServerID(club) { return CheinSessionPage.clubChat(id: club) }
        guard id == "official-detail", (params["id"] ?? "").isEmpty else { return nil }
        return CheinSessionPage.roamOfficialEvent
    }
}

struct L01LinkedPage: View {
    let id: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinSessionPage) private var sessionPage
    /// The page's own stack entry: a page open twice (member A under member B) keeps its own params and state.
    @Environment(\.l01StackIndex) private var index

    private var params: [String: String] { index.map { session.entry(at: $0, id: id).params } ?? session.params[id] ?? [:] }
    private var state: String { index.map { session.entry(at: $0, id: id).state } ?? session.states[id] ?? "normal" }

    var body: some View {
        if let sessionPage, let hosted = L01HostedPage.sessionPath(for: id, params: params) {
            sessionPage(hosted).id(hosted)
        } else {
            CheinRoutedPage(id: id, state: state, params: params) { laneFallback }
        }
    }

    @ViewBuilder private var laneFallback: some View {
        VStack(alignment: .leading, spacing: CheinSpace.titleToContent) {
            L01PushedHeader(title: L01Copy.title(id))
            L01Text(CheinCopy(zh: "页面暂时无法打开，请稍后重试", en: "This page can't be opened right now. Try again later."))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
