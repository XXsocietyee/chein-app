import SwiftUI
import Combine
import CoreLocation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// MARK: - Island feed (route, alert and hint events for the Dynamic Island lane)

/// The ONE observable model the Dynamic Island / Live Activity lane (`feature/cloud-1205-monopoly-island`) reads.
/// This lane only publishes; the island lane owns how navigation, hints and alerts are presented. Priority follows
/// mono17 `islMode`: alerts, then guided steps, then navigation, then passing tips.
///
/// While no island presenter is attached (`islandAttached == false`) the game screen shows a plain in-app fallback
/// for alerts and hints so nothing is lost.
@MainActor final class CityMonoIslandFeed: ObservableObject {
    static let shared = CityMonoIslandFeed()

    /// Navigation to one shop (mono17 nav mode).
    struct Route: Equatable {
        let shopID: String
        let shopName: String
        /// `CityMonoType` raw value, or "chance".
        let typeKey: String
        /// "导航 · 咖啡".
        let typeName: String
        let latitude: Double
        let longitude: Double
        /// Owner line ("小周的店" / "你的店" / "无人持有") and what arriving means ("到了打卡付 7 城币").
        let ownerLine: String
        let arrivalLine: String
        /// Metres when the route started (at least 40) and now.
        let totalMetres: Double
        var remainingMetres: Double
        var walking: Bool
        var minutes: Int { CityMonoRules.walkMinutes(remainingMetres) }
        var arrived: Bool { remainingMetres <= CityMonoRules.checkinRange }
        var progress: Double { min(max(1 - remainingMetres / max(totalMetres, 1), 0), 1) }
    }

    /// A banner (mono17 `banner`): icon, title, one line, an optional amount; shown 3.6 s.
    struct Alert: Equatable, Identifiable {
        let id: Int
        let symbol: String
        let title: String
        let sub: String
        let amount: String?
        /// `CityMonoType` raw value, "chance", "gold" or nil (graphite).
        let tintKey: String?
        let until: Date
    }

    /// A guided step ("1/3" …) or a passing tip (TipKit style, 7 s).
    struct Hint: Equatable {
        let step: String?
        let title: String
        let sub: String
        let isTip: Bool
    }

    enum Mode: Equatable { case alert, coach, nav, tip }

    @Published private(set) var route: Route?
    @Published private(set) var alert: Alert?
    @Published private(set) var hint: Hint?
    /// Set by the island lane while its presenter is on screen.
    @Published var islandAttached = false

    /// Actions the island's buttons trigger (route-x, route-go); set by the game screen.
    var onEndRoute: (() -> Void)?
    var onStartWalking: (() -> Void)?

    private var alertCount = 0
    private var alertTask: Task<Void, Never>?
    private var tipTask: Task<Void, Never>?

    var mode: Mode? {
        if alert != nil { return .alert }
        if let hint, !hint.isTip { return .coach }
        if route != nil { return .nav }
        if hint != nil { return .tip }
        return nil
    }

    func startRoute(_ route: Route) { self.route = route }
    func updateRoute(remainingMetres: Double, walking: Bool? = nil) {
        guard var current = route else { return }
        current.remainingMetres = remainingMetres
        if let walking { current.walking = walking }
        route = current
    }
    func endRoute() { route = nil }

    func post(symbol: String, title: String, sub: String, amount: String? = nil, tintKey: String? = nil) {
        alertCount += 1
        let next = Alert(id: alertCount, symbol: symbol, title: title, sub: sub, amount: amount, tintKey: tintKey,
                         until: Date().addingTimeInterval(3.6))
        alert = next
        alertTask?.cancel()
        alertTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(3600))
            guard !Task.isCancelled, self?.alert?.id == next.id else { return }
            self?.alert = nil
        }
    }
    func dismissAlert() { alert = nil }

    func showHint(_ hint: Hint) {
        self.hint = hint
        tipTask?.cancel()
        // With the island attached a tip waits in its compact pill until 好 (owner 12-05).
        guard hint.isTip, !islandAttached else { return }
        tipTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(7))
            guard !Task.isCancelled, self?.hint == hint else { return }
            self?.hint = nil
        }
    }
    func clearHint() { hint = nil; tipTask?.cancel() }
}

// MARK: - Island bridge (feed → CityIslandModel)

/// Connects the game screen's `CityMonoIslandFeed` to the island lane's `CityIslandModel`: routes, guided steps, tips and
/// alerts go to the Dynamic Island / Live Activity, and the island's buttons come back as the screen's own actions.
/// `feed.islandAttached` is true only while the in-app island can present (`IslandCenter.isEnabled`); otherwise the
/// screen keeps its in-app fallback for alerts and hints.
@MainActor final class CityMonoIslandBridge {
    private let game: CityMonoGame
    private let feed: CityMonoIslandFeed
    private let island: CityIslandModel
    private var subscriptions: Set<AnyCancellable> = []
    private var path: [RoamCoordinate] = []
    private var lastRouteShop: String?
    private var lastWalking = false
    private var lastAlertID: Int?
    private var lastHint: CityMonoIslandFeed.Hint?

    /// 带我过去 on the island's step 1/3: starts the same walking route as the in-app pill.
    var onTakeMe: ((CityMonoShop) -> Void)?

    init(game: CityMonoGame, feed: CityMonoIslandFeed, island: CityIslandModel? = nil) {
        self.game = game
        self.feed = feed
        self.island = island ?? .shared
    }

    func attach() {
        guard subscriptions.isEmpty else { return }
        feed.islandAttached = IslandCenter.isEnabled
        island.onAction = { [weak self] action in self?.perform(action) ?? false }
        feed.$route.removeDuplicates().sink { [weak self] in self?.routeChanged($0) }.store(in: &subscriptions)
        feed.$hint.removeDuplicates().sink { [weak self] in self?.hintChanged($0) }.store(in: &subscriptions)
        feed.$alert.removeDuplicates().sink { [weak self] in self?.alertChanged($0) }.store(in: &subscriptions)
        game.$me.removeDuplicates().sink { [weak self] me in
            guard let self, let me, self.feed.route != nil else { return }
            self.island.updateLocation(me)
        }.store(in: &subscriptions)
    }

    /// The screen left: nothing of this game stays in the island.
    func detach() {
        subscriptions.removeAll()
        island.onAction = nil
        island.endRoute()
        island.endGuide()
        feed.islandAttached = false
        lastRouteShop = nil
        lastHint = nil
        lastAlertID = nil
        path = []
    }

    /// The walking path once MapKit returns it (straight line until then).
    func setPath(_ coordinates: [CLLocationCoordinate2D]) {
        path = coordinates.compactMap { RoamCoordinate(latitude: $0.latitude, longitude: $0.longitude) }
        if let route = feed.route { sendRoute(route) }
    }

    // MARK: Feed → island

    private func routeChanged(_ route: CityMonoIslandFeed.Route?) {
        guard let route else {
            if lastRouteShop != nil { island.endRoute() }
            lastRouteShop = nil
            lastWalking = false
            path = []
            return
        }
        if route.shopID != lastRouteShop {
            if lastRouteShop != nil { path = [] }
            lastRouteShop = route.shopID
            lastWalking = route.walking
            sendRoute(route)
        }
        if route.walking != lastWalking {
            lastWalking = route.walking
            island.setWalking(route.walking)
        }
    }

    private func sendRoute(_ route: CityMonoIslandFeed.Route) {
        guard let shopPoint = RoamCoordinate(latitude: route.latitude, longitude: route.longitude) else { return }
        let shop = game.shop(id: route.shopID)
        var input = CityIslandRouteInput(shopID: route.shopID, shopName: route.shopName, type: Self.islandType(route.typeKey),
                                         owner: .house, ownerName: nil, ownerMark: nil, ownerHex: nil, visitPrice: nil,
                                         path: path.count > 1 ? path : [game.me, shopPoint].compactMap { $0 }, shop: shopPoint)
        switch shop?.owner {
        case .me?: input.owner = .mine
        case .player(let name)?:
            input.owner = .other
            input.ownerName = name
            input.ownerMark = name.isEmpty ? nil : String(name.prefix(1))
            if let shop { input.visitPrice = Int(game.visitPrice(shop)) }
        default: input.owner = .house
        }
        island.startRoute(input, from: game.me)
        if route.walking { island.setWalking(true) }
    }

    private func hintChanged(_ hint: CityMonoIslandFeed.Hint?) {
        defer { lastHint = hint }
        guard let hint else {
            if lastHint != nil { island.endGuide() }
            return
        }
        if hint.isTip {
            island.showTip(title: hint.title, subtitle: hint.sub)
        } else {
            let primary: CityIslandGuideButton?
            switch hint.step ?? "" {
            case "1/3": primary = .takeMe
            case "3/3": primary = .gotIt
            default: primary = nil
            }
            island.showGuide(step: hint.step ?? "", title: hint.title, subtitle: hint.sub, primary: primary)
        }
    }

    private func alertChanged(_ alert: CityMonoIslandFeed.Alert?) {
        guard let alert, alert.id != lastAlertID else { return }
        lastAlertID = alert.id
        island.showAlert(title: alert.title, subtitle: alert.sub, amount: alert.amount,
                         hex: Self.hex(alert.tintKey), symbol: alert.symbol)
    }

    // MARK: Island → game

    private func perform(_ action: CityIslandAction) -> Bool {
        switch action {
        case .endRoute:
            if let end = feed.onEndRoute { end() } else { feed.endRoute() }
            return true
        case .startWalk:
            guard let route = feed.route else { return false }
            feed.updateRoute(remainingMetres: route.remainingMetres, walking: true)
            feed.onStartWalking?()
            return true
        case .guideTakeMe:
            guard let coach = game.coach, let shop = game.shop(id: coach.shopID), let onTakeMe else { return false }
            onTakeMe(shop)
            return true
        case .guideDone:
            if game.coach != nil { game.coachEnd(save: true) } else { feed.clearHint() }
            return true
        }
    }

    // MARK: Mapping

    static func islandType(_ typeKey: String) -> CityIslandShopType? {
        if typeKey == "chance" { return .chance }
        switch CityMonoType(rawValue: typeKey) {
        case .restaurant?: return .restaurant
        case .coffee?: return .cafe
        case .bakery?: return .bakery
        case .bar?: return .bar
        case .books?: return .bookstore
        case .shop?: return .shop
        case .landmark?: return .landmark
        case .park?: return .park
        case .lane?: return .lane
        case nil: return nil
        }
    }

    /// Alert tint: a shop type's colour, gold, chance, or nil (graphite).
    static func hex(_ tintKey: String?) -> UInt32? {
        guard let tintKey else { return nil }
        if tintKey == "gold" { return CityIslandShopType.chance.hex }
        return islandType(tintKey)?.hex
    }
}

// MARK: - Game model

/// The City Monopoly game screen's state: real places, owners, levels and points from `CityBoardStore`, plus the
/// LOCAL MODEL (`CityMonoLocal`) for everything without a backend contract. Writes that have a contract (claim,
/// challenge, shield, upgrade) go through the existing reviewed flows; this model never invents a server value.
@MainActor final class CityMonoGame: ObservableObject {
    /// A short in-app line (prototype `toast`).
    struct Toast: Equatable, Identifiable { let id: Int; let text: String }
    /// The deed that lands after a check-in (mono12 `ddfx`).
    struct DeedReveal: Equatable, Identifiable { let id: Int; let shopID: String; let total: Int }
    /// The guided first check-in (mono12 `COACH`).
    struct Coach: Equatable { let shopID: String; var step: Int }

    let store: CityBoardStore
    let feed: CityMonoIslandFeed
    private let defaults: UserDefaults

    @Published private(set) var local: CityMonoLocal
    @Published private(set) var me: RoamCoordinate?
    @Published private(set) var toast: Toast?
    @Published private(set) var deedReveal: DeedReveal?
    @Published private(set) var coach: Coach?
    /// One light haptic per completed action (rule 4); the screen plays it.
    @Published private(set) var hapticTick = 0

    private var toastCount = 0
    private var revealCount = 0
    private var copyChinese = true

    init(store: CityBoardStore, feed: CityMonoIslandFeed? = nil, defaults: UserDefaults = .standard) {
        self.store = store
        self.feed = feed ?? CityMonoIslandFeed.shared
        self.defaults = defaults
        self.local = CityMonoLocal.load(defaults)
    }

    func setLanguage(chinese: Bool) { copyChinese = chinese }
    private func t(_ zh: String, _ en: String) -> String { copyChinese ? zh : en }

    // MARK: Board

    /// Every lit place as a shop. City Monopoly has no fog: unlit (fogged) tiles are not shown at all.
    var shops: [CityMonoShop] {
        store.places.filter { $0.ownership != .fogged }.map { CityMonoShop(place: $0, type: CityMonoType.resolve($0), isChance: false) }
    }
    func shop(id: String?) -> CityMonoShop? {
        guard let id, let place = store.place(id: id), place.ownership != .fogged else { return nil }
        return CityMonoShop(place: place, type: CityMonoType.resolve(place), isChance: false)
    }
    var mine: [CityMonoShop] { shops.filter { $0.owner == .me } }

    func updateLocation(_ coordinate: RoamCoordinate?) {
        me = coordinate
        guard let coordinate else { return }
        for shop in mine where CityPresencePreflight.distanceM(coordinate, shop.place.coordinate) <= CityMonoRules.checkinRange {
            ownerArrived(shop)
        }
        routeCheck()
        if let route = feed.route, let target = shop(id: route.shopID) {
            feed.updateRoute(remainingMetres: distance(target) ?? route.remainingMetres)
        }
        if var coach, coach.step == 0, let target = shop(id: coach.shopID), inRange(target) {
            coach.step = 1; self.coach = coach; coachHint()
        }
    }

    func distance(_ shop: CityMonoShop) -> Double? { shop.place.distance(from: me) }
    func inRange(_ shop: CityMonoShop) -> Bool { (distance(shop) ?? .infinity) <= CityMonoRules.checkinRange }
    func distanceText(_ shop: CityMonoShop) -> String { distance(shop).map(CityMonoRules.distanceText) ?? "—" }

    func districtName(_ shop: CityMonoShop) -> String {
        if let name = shop.place.districtName { return name }
        return shop.place.districtIndex > 0 ? t("街区 \(shop.place.districtIndex)", "District \(shop.place.districtIndex)") : t("附近", "Nearby")
    }
    /// The prototype's `area`: the district name without "街区".
    func area(_ shop: CityMonoShop) -> String { districtName(shop).replacingOccurrences(of: t("街区", "District "), with: "") }

    // MARK: Numbers

    func setMultiplier(_ shop: CityMonoShop) -> Double { CityMonoBoard.setMultiplier(shop, in: shops) }
    func rent(_ shop: CityMonoShop) -> Int64 {
        CityMonoRules.rent(type: shop.type, level: shop.level, setMultiplier: setMultiplier(shop), weathered: shop.weathered)
    }
    func visits(_ shop: CityMonoShop) -> Int { local.visits[shop.id] ?? 0 }
    func visitPrice(_ shop: CityMonoShop) -> Int64 { CityMonoRules.visitPrice(rent: rent(shop), previousVisits: visits(shop)) }
    var repLevel: Int { CityMonoRules.repLevel(local.rep) }
    func repNext() -> (progress: Double, left: Int, unlock: String) { CityMonoRules.repNext(local.rep, chinese: copyChinese) }
    func need(_ shop: CityMonoShop) -> Int { CityMonoRules.need(level: shop.level, weathered: shop.weathered, repLevel: repLevel) }
    func winPercent(_ shop: CityMonoShop) -> Int { CityMonoRules.winPercent(need: need(shop)) }

    func checkedToday(_ shop: CityMonoShop) -> Bool { local.checked[shop.id] == CityMonoRules.dayKey() }
    /// Days before the shop fades (15 − days since you were last there). Nil when this device has no record: a dash.
    func daysLeft(_ shop: CityMonoShop) -> Int? {
        guard let last = local.ownerVisits[shop.id] else { return nil }
        let days = Int(Date().timeIntervalSince(last) / 86_400)
        return max(0, CityMonoRules.fadeDays - days)
    }

    /// Softer loss (mono12): a shop you lost to time is 已褪色 for 7 days and can be bought back at half price.
    func isLapsed(_ shop: CityMonoShop) -> Bool {
        guard shop.owner == .none, let lapse = local.lapsed[shop.id] else { return false }
        return Date().timeIntervalSince(lapse.at) < Double(CityMonoRules.reclaimDays) * 86_400
    }
    func lapseDaysLeft(_ shop: CityMonoShop) -> Int {
        guard let lapse = local.lapsed[shop.id] else { return 0 }
        return max(0, CityMonoRules.reclaimDays - Int(Date().timeIntervalSince(lapse.at) / 86_400))
    }
    func lapsedLevel(_ shop: CityMonoShop) -> Int { local.lapsed[shop.id]?.level ?? 0 }

    // MARK: Colour sets and goals

    var sets: [CityMonoSet] { CityMonoBoard.allSets(shops, districtName: { self.districtName($0) }) }
    func set(of shop: CityMonoShop) -> [CityMonoShop]? { CityMonoBoard.set(of: shop, in: shops) }

    var goals: [CityMonoGoal] {
        [CityMonoGoal(kind: .shops, value: mine.count, target: 5),
         CityMonoGoal(kind: .set, value: sets.filter(\.done).count, target: 1),
         CityMonoGoal(kind: .rep, value: repLevel, target: 3)]
    }
    var goalNow: CityMonoGoal { goals.first { !$0.done } ?? goals[goals.count - 1] }
    var seasonDay: Int? { store.season?.seasonDay }

    // MARK: Today's route (mono12)

    /// One of yours, one of someone else's, one empty, nearest the player; picked once per Shanghai day.
    /// Call when the board or the location changes (never from a view body).
    func refreshToday() {
        let day = CityMonoRules.dayKey()
        guard local.today?.day != day, !shops.isEmpty else { return }
        func nearest(_ filter: (CityMonoShop) -> Bool) -> CityMonoShop? {
            shops.filter { !$0.isChance && filter($0) }.min { (distance($0) ?? .infinity) < (distance($1) ?? .infinity) }
        }
        let picks = [nearest { $0.owner == .me }, nearest { $0.owner.playerName != nil }, nearest { $0.owner == .none && !isLapsed($0) }]
        local.today = CityMonoLocal.Today(day: day, ids: picks.compactMap { $0?.id }, seen: [:], done: false)
        persist()
    }
    func todayList() -> [CityMonoShop] { (local.today?.ids ?? []).compactMap { shop(id: $0) } }
    var todaySeen: Int { todayList().filter { local.today?.seen[$0.id] != nil }.count }
    func todaySeen(_ shop: CityMonoShop) -> Bool { local.today?.seen[shop.id] != nil }

    private func routeCheck() {
        refreshToday()
        let list = todayList()
        guard var today = local.today, !list.isEmpty else { return }
        for shop in list where today.seen[shop.id] == nil {
            if shop.owner == .me ? inRange(shop) : checkedToday(shop) { today.seen[shop.id] = shop.owner == .me ? "mine" : "in" }
        }
        let finished = !today.done && list.allSatisfy { today.seen[$0.id] != nil }
        if finished { today.done = true }
        if today != local.today { local.today = today; persist() }
        if finished {
            local.chanceDraws[CityMonoRules.dayKey(), default: 0] -= 1
            persist()
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(2600))
                guard let self else { return }
                self.feed.post(symbol: "gift.fill", title: self.t("今日路线走完了", "Today's route done"),
                               sub: self.t("奖励：今天多抽 1 张机会卡", "Reward: one extra chance card today"), amount: "+1", tintKey: "chance")
                self.hapticTick += 1
            }
        }
    }

    // MARK: Actions (local model)

    /// A photo check-in (mono4 `doCheckin2` with the mono11, mono12 and mono14 layers, in their order).
    func checkIn(_ shop: CityMonoShop, photo: UIImage?) {
        let theirs = shop.owner.playerName != nil
        let visitNumber = visits(shop) + 1
        let levelBefore = repLevel
        let price = visitPrice(shop)
        local.checked[shop.id] = CityMonoRules.dayKey()
        local.visits[shop.id] = visitNumber
        // 1 · the base check-in: a banner first.
        if shop.owner == .none {
            feed.post(symbol: "flag.fill", title: t("打卡成功", "Checked in"), sub: t("无人持有 · 现在可以圈下", "Unclaimed · you can claim it now"))
        } else if let owner = shop.owner.playerName {
            local.rep += CityMonoRules.visitorRep
            feed.post(symbol: "dollarsign.circle.fill", title: t("在\(owner)的店打卡", "Checked in at \(owner)'s shop"),
                      sub: t("\(owner) 收到 \(price) · 你 声望 +3 · 留言墙已解锁", "\(owner) gets \(price) · you +3 reputation · wall unlocked"),
                      amount: "−\(price)", tintKey: "gold")
            local.visitors.removeAll { $0.shopID == shop.id && $0.who == "me" }
        }
        // 2 · the photo becomes the deed.
        var deed = local.deeds[shop.id] ?? CityMonoLocal.Deed(count: 0, seasonDay: nil, file: nil)
        deed.count += 1
        deed.seasonDay = seasonDay
        if let photo, let file = CityMonoDeedStore.save(photo, shopID: shop.id) { deed.file = file }
        local.deeds[shop.id] = deed
        revealCount += 1
        deedReveal = DeedReveal(id: revealCount, shopID: shop.id, total: local.deeds.count)
        hapticTick += 1
        // 3 · first visit +2, regulars half price (the half is already in `price`).
        if theirs {
            if visitNumber == 1 { local.rep += CityMonoRules.firstVisitRep }
            let next = repNext()
            let message = visitNumber == 1 ? t("首次到访 · 额外 +2 声望", "First visit · +2 reputation")
                : visitNumber >= CityMonoRules.regularFromVisit ? t("常客 · 这次租金半价", "Regular · half rent this time")
                : t("再来 1 次就是常客（租金半价）", "One more visit and you're a regular (half rent)")
            let tail = next.left > 0 ? t("再 \(next.left) 声望解锁「\(next.unlock)」", "\(next.left) more to unlock \"\(next.unlock)\"") : t("声望满级", "Reputation maxed")
            later(1.6) { $0.show(message + " · " + tail) }
            if repLevel > levelBefore { later(0.9) { $0.hapticTick += 1 } }
        }
        // 4 · hidden status: recorded without your name.
        if !local.showStatus { later(3.8) { $0.show($0.t("隐身中 · 这次打卡不显示你的名字", "Hidden · this check-in doesn't show your name")) } }
        persist()
        if var coach, coach.shopID == shop.id { coach.step = 2; self.coach = coach; coachHint() }
        routeCheck()
        later(2.4) { $0.deedReveal = nil }
    }

    /// Arriving at your own shop refreshes the 15-day clock.
    func ownerArrived(_ shop: CityMonoShop) {
        local.ownerVisits[shop.id] = Date()
        persist()
    }

    /// The board lost one of your shops: it fades for 7 days instead of vanishing (local record).
    func recordLapse(_ place: CityPlace) {
        local.lapsed[place.id] = CityMonoLocal.Lapse(level: place.level, at: Date())
        persist()
        feed.post(symbol: "hourglass", title: t("\(place.title ?? "")褪色了", "\(place.title ?? "Your shop") faded"),
                  sub: t("15 天没回去 · 7 天内回来可以半价赎回", "15 days away · reclaim at half price within 7 days"))
    }

    /// An attack on one of your shops (for the server event once it exists). Paced by `CityMonoAttackGate`: at most one
    /// every 5 minutes, one per shop per day. Returns false when the alert was held back.
    @discardableResult
    func attackAlert(shop: CityMonoShop, attacker: String, now: Date = Date()) -> Bool {
        guard CityMonoAttackGate.allows(shopID: shop.id, now: now, state: local) else { return false }
        CityMonoAttackGate.record(shopID: shop.id, now: now, state: &local)
        persist()
        let name = shop.name
        feed.post(symbol: "dice.fill", title: t("\(attacker) 正在去 \(name) 的路上 · 去防守", "\(attacker) is on the way to \(name) · defend it"),
                  sub: t("TA 还在路上 · 10 分钟内到店门口就能防守", "Still on the way · reach the door within 10 minutes to defend"))
        return true
    }

    func setShowStatus(_ on: Bool) {
        local.showStatus = on
        persist()
        hapticTick += 1
        show(on ? t("别人现在能在地图上看到你", "Others can now see you on the map") : t("已隐身 · 别人在地图上看不到你", "Hidden · others can't see you on the map"))
    }

    // Friends (LOCAL MODEL: no friend contract is wired into City Monopoly yet).
    func isFriend(_ name: String) -> Bool { local.friends.contains(name) }
    func requested(_ name: String) -> Bool { local.sent.contains(name) }
    func addFriend(_ name: String) {
        guard !name.isEmpty, !isFriend(name), !requested(name) else { return }
        local.sent.append(name)
        persist()
        hapticTick += 1
        show(t("已向\(name)发送好友申请", "Friend request sent to \(name)"))
    }
    func acceptFriend(_ name: String) {
        local.requests.removeAll { $0 == name }
        if !isFriend(name) { local.friends.append(name) }
        persist()
        hapticTick += 1
        show(t("你和\(name)成为好友了", "You and \(name) are friends now"))
    }
    func ignoreFriend(_ name: String) { local.requests.removeAll { $0 == name }; persist() }
    /// Other players on the board (by nickname only, plan §9.3).
    var players: [String] {
        var seen = Set<String>()
        return shops.compactMap { $0.owner.playerName }.filter { !$0.isEmpty && seen.insert($0).inserted }
    }
    func shopsOf(_ name: String) -> Int { shops.filter { $0.owner.playerName == name }.count }

    /// The tip key is shown once (mono12 `tipOnce`), never during the guided check-in.
    func tipOnce(_ key: String, title: String, sub: String) {
        guard coach == nil, !local.tips.contains(key), feed.hint == nil else { return }
        local.tips.append(key)
        persist()
        feed.showHint(.init(step: nil, title: title, sub: sub, isTip: true))
    }

    // MARK: Guided first check-in (mono12)

    var needsCoach: Bool { !local.coachDone }

    func coachStart() {
        let candidates = shops.filter { !$0.isChance && $0.owner.playerName != nil && !checkedToday($0) }
        guard let target = candidates.min(by: { (distance($0) ?? .infinity) < (distance($1) ?? .infinity) }) else { return }
        coach = Coach(shopID: target.id, step: inRange(target) ? 1 : 0)
        coachHint()
    }
    func coachEnd(save: Bool) {
        coach = nil
        feed.clearHint()
        if save { local.coachDone = true; persist() }
    }
    private func coachHint() {
        guard let coach, let target = shop(id: coach.shopID) else { return }
        switch coach.step {
        case 0:
            feed.showHint(.init(step: "1/3", title: t("走到「\(target.name)」门口", "Walk to \(target.name)"),
                                sub: t("离你 \(distanceText(target)) · 走进 40 m 就能打卡", "\(distanceText(target)) away · check in within 40 m"), isTip: false))
        case 1:
            feed.showHint(.init(step: "2/3", title: t("拍一张照片打卡", "Take a photo to check in"),
                                sub: t("点卡片上的白色按钮「拍照打卡」", "Tap the white button \"Photo check-in\" on the card"), isTip: false))
        default:
            let owner = target.owner.playerName ?? ""
            feed.showHint(.init(step: "3/3", title: t("你拍的照片成了地契", "Your photo became the deed"),
                                sub: t("付了租金给\(owner)，你拿到 +3 声望。再去圈一家空店，等别人来交租。",
                                       "You paid rent to \(owner) and got +3 reputation. Now claim an empty shop and wait for rent."), isTip: false))
        }
    }

    // MARK: Feedback

    func show(_ text: String) {
        toastCount += 1
        let next = Toast(id: toastCount, text: text)
        toast = next
        later(2.6) { if $0.toast?.id == next.id { $0.toast = nil } }
    }

    private func later(_ seconds: Double, _ body: @escaping @MainActor (CityMonoGame) -> Void) {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(Int(seconds * 1000)))
            guard let self else { return }
            body(self)
        }
    }

    private func persist() { local.save(defaults) }
}

// MARK: - Deed photos (LOCAL MODEL: kept on device until a deed upload contract exists)

enum CityMonoDeedStore {
    private static var folder: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let url = base.appendingPathComponent("CityMonoDeeds", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func save(_ image: UIImage, shopID: String) -> String? {
        guard let folder, let data = image.jpegData(compressionQuality: 0.7) else { return nil }
        let name = "deed-" + String(CityMonoRules.stableHash(shopID)) + ".jpg"
        do { try data.write(to: folder.appendingPathComponent(name), options: .atomic); return name } catch { return nil }
    }

    static func image(_ file: String?) -> UIImage? {
        guard let file, let folder else { return nil }
        return UIImage(contentsOfFile: folder.appendingPathComponent(file).path)
    }
}
