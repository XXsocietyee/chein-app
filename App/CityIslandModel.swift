import ActivityKit
import Foundation
import Observation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// One walking route on the City Monopoly board, as the City screen knows it. Minimal adapter (cloud-1205 monopoly-island):
/// the base branch has no City route / alert / hint model yet, so the City screen (monopoly-app lane) hands its events here.
struct CityIslandRouteInput: Equatable {
    var shopID: String
    var shopName: String
    var type: CityIslandShopType?
    var owner: CityIslandOwner
    var ownerName: String?
    /// One-character avatar mark and the holder's colour (prototype `PEOPLE[...].s` / `.c`).
    var ownerMark: String?
    var ownerHex: UInt32?
    /// 城币 to check in at another player's shop; nil when unknown.
    var visitPrice: Int?
    /// Walking path from the start to the shop.
    var path: [RoamCoordinate]
    var shop: RoamCoordinate
}

/// City Monopoly's island owner (prototype v26, `mono17.js`): navigation, guided steps, passing tips and alerts share one
/// island with the priority alerts > guided steps > navigation > tips (`CityIslandMode.resolve`).
///
/// - Background / Lock Screen: one `CityIslandActivityAttributes` Live Activity, updated only when something visible changes
///   (`CityIslandContent.showsSame`), distance-only changes at most every `CityIslandThrottle.minInterval` seconds.
/// - Foreground: iOS never shows an app's own Live Activity in the Dynamic Island while that app is open, so the same
///   content is mirrored into the in-app island (`IslandCenter`, one `dedupeKey`) that already replaces toasts.
/// - While navigation is in the island, `hidesRouteBar` is true and the City screen drops its in-app route bar.
/// City Monopoly only: the Mist fog game never calls this.
@MainActor @Observable final class CityIslandModel {
    static let shared = CityIslandModel()
    static let dedupeKey = "city.island"

    private(set) var mode: CityIslandMode?
    private(set) var route: CityIslandRouteInput?
    private(set) var walking = false
    private(set) var distanceMeters: Int?
    private(set) var guide: CityIslandGuide?
    private(set) var guideIsTip = false
    private(set) var alert: CityIslandAlert?

    /// The in-app route bar is removed while the island carries navigation (owner decision, prototype `.groute { display: none }`).
    var hidesRouteBar: Bool { IslandCenter.isEnabled && route != nil }

    /// Installed by the City screen while it is up: 结束导航 / 开始走 / 带我过去 / 知道了 run the same code as its own controls.
    /// Return true when taken; otherwise the model applies the island-side default (end / walk / close the step).
    @ObservationIgnored var onAction: ((CityIslandAction) -> Bool)?

    @ObservationIgnored private var me: RoamCoordinate?
    @ObservationIgnored private var totalMeters = CityIslandNav.arrivalMeters
    @ObservationIgnored private var activity: Activity<CityIslandActivityAttributes>?
    @ObservationIgnored private var lastSent: CityIslandContent?
    @ObservationIgnored private var lastSentAt = Date.distantPast
    @ObservationIgnored private var pendingSend: Task<Void, Never>?
    @ObservationIgnored private var alertExpiry: Task<Void, Never>?
    @ObservationIgnored private var tipExpiry: Task<Void, Never>?
    @ObservationIgnored private var navCollapse: Task<Void, Never>?
    @ObservationIgnored private var demo: Task<Void, Never>?
    @ObservationIgnored private var alertCount = 0
    /// What the in-app island last presented: a new identity presents again, the same one updates in place.
    @ObservationIgnored private var mirroredIdentity: String?
    /// The shop whose route already opened the in-app island once (it opens again only for a new route).
    @ObservationIgnored private var openedNavShop: String?
    @ObservationIgnored private var started = false

    private init() {}

    // MARK: Launch

    /// After the first frame (`ColdStartAfterFirstFrame.open`): installs the intent handler and removes island activities
    /// left by an earlier process (it has no route to keep them in sync).
    func start() {
        guard !started else { return }
        started = true
        CityIslandActionRouter.handler = { [weak self] action in self?.perform(action) ?? false }
        for leftover in Activity<CityIslandActivityAttributes>.activities {
            Task { await leftover.end(nil, dismissalPolicy: .immediate) }
        }
        #if DEBUG
        if let state = UserDefaults.standard.string(forKey: "cityIsland.demo") { runDemo(state) }
        #endif
    }

    // MARK: Inputs (the City screen)

    /// Navigation to a shop started (prototype: the island opens for 5.2 s).
    func startRoute(_ input: CityIslandRouteInput, from position: RoamCoordinate?) {
        let isNew = route?.shopID != input.shopID
        route = input
        me = position ?? input.path.first
        distanceMeters = me.map { Int(RoamExperienceMath.distanceMeters($0, input.shop).rounded()) }
        if isNew {
            walking = false
            alert = nil
            alertExpiry?.cancel()
            totalMeters = max(CityIslandNav.arrivalMeters, distanceMeters ?? CityIslandNav.arrivalMeters)
        }
        refresh()
    }

    /// The player moved (any rate: updates to the system island are paced here).
    func updateLocation(_ position: RoamCoordinate) {
        guard let route else { return }
        me = position
        distanceMeters = Int(RoamExperienceMath.distanceMeters(position, route.shop).rounded())
        refresh()
    }

    /// 开始走 pressed (prototype `G.walk`).
    func setWalking(_ value: Bool) {
        guard route != nil, walking != value else { return }
        walking = value
        refresh()
    }

    /// Navigation ended (结束导航, arrival handled by the City screen, or the screen left the board).
    func endRoute() {
        guard route != nil else { return }
        route = nil
        me = nil
        walking = false
        distanceMeters = nil
        openedNavShop = nil
        navCollapse?.cancel()
        refresh()
    }

    /// A guided step of the first check-in (prototype `coachStep`): "1/3" … "3/3".
    func showGuide(step: String, title: String, subtitle: String?, primary: CityIslandGuideButton?) {
        tipExpiry?.cancel()
        guide = CityIslandGuide(step: step, title: title, subtitle: subtitle, primary: primary)
        guideIsTip = false
        alert = nil
        alertExpiry?.cancel()
        refresh()
    }

    /// A passing tip (prototype `tipOnce`): closes itself after 7 s. Never replaces a guided step.
    func showTip(title: String, subtitle: String?) {
        guard guide == nil || guideIsTip else { return }
        guide = CityIslandGuide(step: nil, title: title, subtitle: subtitle)
        guideIsTip = true
        refresh()
        tipExpiry?.cancel()
        // In the app a tip waits in the compact pill until 好 (owner 12-05); only the Live Activity alone lets it lapse.
        guard !IslandCenter.isEnabled else { return }
        tipExpiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(CityIslandThrottle.tipLifetime))
            guard !Task.isCancelled, let self, self.guideIsTip else { return }
            self.endGuide()
        }
    }

    /// The step or tip is done (知道了 / 跳过 / close).
    func endGuide() {
        guard guide != nil else { return }
        tipExpiry?.cancel()
        guide = nil
        guideIsTip = false
        refresh()
    }

    /// Sign-out or another account: the last person's route, step and alert leave the Lock Screen and the Dynamic Island.
    func accountChanged() {
        alertExpiry?.cancel()
        alert = nil
        endRoute()
        endGuide()
        refresh()
    }

    /// Someone checked in at your shop, an attack, a set completed (prototype `banner`): on top of everything for 3.6 s.
    func showAlert(title: String, subtitle: String?, amount: String?, hex: UInt32?, mark: String? = nil, symbol: String? = nil) {
        alertCount += 1
        alert = CityIslandAlert(id: alertCount, title: title, subtitle: subtitle, amount: amount, hex: hex, mark: mark, symbol: symbol)
        refresh()
        alertExpiry?.cancel()
        let id = alertCount
        alertExpiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(CityIslandAlert.lifetime))
            guard !Task.isCancelled, let self, self.alert?.id == id else { return }
            self.alert = nil
            self.refresh()
        }
    }

    // MARK: Island buttons

    private func perform(_ action: CityIslandAction) -> Bool {
        if onAction?(action) == true { return true }
        switch action {
        case .endRoute: endRoute(); return true
        case .startWalk: setWalking(true); return true
        case .guideDone: endGuide(); return true
        case .guideTakeMe: return false
        }
    }

    // MARK: Content

    private func content() -> CityIslandContent? {
        let resolved = CityIslandMode.resolve(alert: alert != nil, guide: guide != nil && !guideIsTip,
                                              navigating: route != nil, tip: guide != nil && guideIsTip)
        mode = resolved
        guard let resolved else { return nil }
        return CityIslandContent(mode: resolved, nav: navContent(), guide: guide, alert: alert)
    }

    private func navContent() -> CityIslandNav? {
        guard let route else { return nil }
        let origin = route.shop
        func local(_ c: RoamCoordinate) -> (x: Double, y: Double) {
            let radians = Double.pi / 180
            return ((c.longitude - origin.longitude) * cos(origin.latitude * radians) * 111_320,
                    -(c.latitude - origin.latitude) * 110_540)
        }
        let projection = CityIslandMapGeometry.project(path: route.path.map(local), me: me.map(local), shop: local(route.shop))
        return CityIslandNav(shopName: route.shopName, type: route.type, owner: route.owner, ownerName: route.ownerName,
                             ownerMark: route.ownerMark, ownerHex: route.ownerHex, visitPrice: route.visitPrice,
                             distanceMeters: distanceMeters, totalMeters: totalMeters, walking: walking,
                             route: projection.route, walkedIndex: projection.walkedIndex,
                             me: projection.me, destination: projection.destination)
    }

    private func refresh() {
        // allin9 root (4): the Live Activity follows the rollout flag; the in-app mirror needs the island's window.
        guard NativeR2Flags.island else { return }
        let next = content()
        if IslandCenter.isEnabled { mirror(next) }
        send(next)
    }

    // MARK: System Live Activity

    private func send(_ content: CityIslandContent?) {
        guard let content else {
            pendingSend?.cancel()
            lastSent = nil
            if let activity {
                self.activity = nil
                Task { await activity.end(nil, dismissalPolicy: .immediate) }
            }
            return
        }
        guard !content.showsSame(as: lastSent) else { return }
        // Mode or identity changes go now; distance and map changes at most every `minInterval` seconds.
        let urgent = lastSent?.mode != content.mode || lastSent?.nav?.shopName != content.nav?.shopName
            || lastSent?.nav?.arrived != content.nav?.arrived || lastSent?.nav?.walking != content.nav?.walking
        let wait = CityIslandThrottle.minInterval - Date().timeIntervalSince(lastSentAt)
        if urgent || wait <= 0 {
            pendingSend?.cancel()
            deliver(content)
            return
        }
        guard pendingSend == nil else { return }
        pendingSend = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, let self else { return }
            self.pendingSend = nil
            if let latest = self.content(), !latest.showsSame(as: self.lastSent) { self.deliver(latest) }
        }
    }

    private func deliver(_ content: CityIslandContent) {
        // ui-1 live-activity: no Monopoly card while a run holds the only Live Activity. `lastSent` is cleared, so the
        // first refresh after the run delivers even when nothing visible changed (`send` skips content equal to it).
        guard !QuestLiveActivityCenter.shared.isRunActive else { lastSent = nil; return }
        // A card the run (or the person) ended is dropped, so this update requests a new one.
        if let ended = activity, ended.activityState == .ended || ended.activityState == .dismissed { activity = nil }
        lastSent = content
        lastSentAt = Date()
        if let activity {
            Task { await activity.update(ActivityContent(state: content, staleDate: nil)) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        activity = try? Activity.request(attributes: CityIslandActivityAttributes(),
                                         content: ActivityContent(state: content, staleDate: nil), pushType: nil)
    }

    // MARK: In-app island (foreground)

    private func mirror(_ content: CityIslandContent?) {
        let center = IslandCenter.shared
        guard let content else {
            mirroredIdentity = nil
            center.withdraw(dedupeKey: Self.dedupeKey)
            return
        }
        let copy = CityCopy(locale: AppLanguageRuntime.active?.locale ?? .current)
        let identity: String
        let item: IslandItem
        var opensNav = false
        switch content.mode {
        case .nav:
            guard let nav = content.nav else { return }
            identity = "nav." + nav.shopName
            opensNav = openedNavShop != nav.shopName
            let title = nav.arrived ? copy("到了 · \(nav.shopName)", "Arrived · \(nav.shopName)") : copy("去 \(nav.shopName)", "To \(nav.shopName)")
            let trailing: String = nav.arrived ? copy("到了", "Here") : CityIslandText.distance(nav.distanceMeters)
            let compact = IslandCompactStyle(leadingSymbol: nil, leadingHex: nav.type?.hex ?? CityIslandStyle.unknownHex, trailing: trailing)
            // Compact tap = 开始走 until walking; then it reopens the card.
            var walkTap: (@MainActor () -> Void)?
            if !nav.walking, !nav.arrived { walkTap = { [weak self] in _ = self?.perform(.startWalk) } }
            item = IslandItem(kind: .arrival, title: .verbatim(title), subtitle: .verbatim(Self.navLine(nav, copy: copy)),
                              systemImage: "arrow.turn.up.right",
                              actions: [IslandAction(title: .verbatim(copy("结束导航", "End navigation")), systemImage: "xmark") { [weak self] in
                                            _ = self?.perform(.endRoute)
                                        },
                                        IslandAction(title: .verbatim(copy("开始走", "Start walking")), systemImage: "figure.walk",
                                                     prominent: true, keepsIsland: true) { [weak self] in
                                            _ = self?.perform(.startWalk)
                                        }],
                              lifetime: nil, dedupeKey: Self.dedupeKey, startsExpanded: opensNav,
                              compactStyle: compact, autoCollapse: Self.openMoment, compactTap: walkTap)
        case .alert:
            guard let alert = content.alert else { return }
            identity = "alert.\(alert.id)"
            let title = [alert.title, alert.amount].compactMap { $0 }.joined(separator: "  ")
            let alertCompact = IslandCompactStyle(leadingSymbol: alert.symbol ?? "bell.fill", leadingHex: alert.hex, trailing: alert.amount)
            item = IslandItem(kind: .status(.info), title: .verbatim(title), subtitle: alert.subtitle.map { IslandText.verbatim($0) },
                              systemImage: alert.symbol ?? "bell.fill", lifetime: nil, dedupeKey: Self.dedupeKey,
                              startsExpanded: true, compactStyle: alertCompact, autoCollapse: Self.openMoment)
        case .guide, .tip:
            guard let guide = content.guide else { return }
            identity = "guide.\(guide.step ?? "tip").\(guide.title)"
            var actions: [IslandAction] = []
            if let primary = guide.primary {
                let label = primary == .takeMe ? copy("带我过去", "Take me there") : copy("知道了", "Got it")
                actions.append(IslandAction(title: .verbatim(label), prominent: true) { [weak self] in
                    _ = self?.perform(primary == .takeMe ? .guideTakeMe : .guideDone)
                })
            }
            if guide.primary != .gotIt {
                let label = content.mode == .tip ? copy("好", "OK") : copy("跳过", "Skip")
                actions.append(IslandAction(title: .verbatim(label)) { [weak self] in _ = self?.perform(.guideDone) })
            }
            let title = guide.step.map { "\($0)  \(guide.title)" } ?? guide.title
            // Compact tap = the step's main action (带我过去 / 知道了); a tip or a step without one reopens the card.
            var mainAction: (@MainActor () -> Void)?
            if let primary = guide.primary {
                let action: CityIslandAction = primary == .takeMe ? .guideTakeMe : .guideDone
                mainAction = { [weak self] in _ = self?.perform(action) }
            }
            let guideCompact = IslandCompactStyle(leadingSymbol: content.mode == .tip ? "lightbulb.fill" : "flag.checkered",
                                                  leadingHex: CityIslandShopType.chance.hex, trailing: guide.step)
            item = IslandItem(kind: .hint, title: .verbatim(title), subtitle: guide.subtitle.map { IslandText.verbatim($0) },
                              actions: actions, lifetime: nil, dedupeKey: Self.dedupeKey, startsExpanded: true,
                              compactStyle: guideCompact, autoCollapse: Self.openMoment, compactTap: mainAction)
        }
        if mirroredIdentity == identity {
            let update = item
            center.update(dedupeKey: Self.dedupeKey) { current in
                current.title = update.title; current.subtitle = update.subtitle; current.actions = update.actions
            }
            return
        }
        let replacesShown = center.current?.dedupeKey == Self.dedupeKey
        mirroredIdentity = identity
        center.show(item)
        // `IslandCenter` plays one light impact for a new presentation or an in-place re-expansion, and folds the card back
        // to the compact pill after `openMoment` (Maps / Timer style).
        // Back to navigation after an alert or a step: the pill, not the card (prototype `ISL.open = !!ISL.coach`).
        if replacesShown, content.mode == .nav, !opensNav { center.collapse() }
        if opensNav, let nav = content.nav { openedNavShop = nav.shopName }
    }

    /// How long a new route, step, tip or alert stays expanded before folding to the compact pill (Maps / Timer style).
    static let openMoment: Duration = .seconds(4)

    /// "8 分钟 · 640 m · 正在走" (the flip minutes and the distance line of the system island in one line).
    static func navLine(_ nav: CityIslandNav, copy: CityCopy) -> String {
        if nav.arrived { return copy("就在门口", "Right at the door") }
        let minutes = nav.minutes.map { copy("\($0) 分钟", "\($0) min") } ?? "—"
        let state = nav.walking ? copy("正在走", "Walking") : copy("点右下角开始走", "Tap Start walking")
        return "\(minutes) · \(CityIslandText.distance(nav.distanceMeters)) · \(state)"
    }

    // MARK: Debug demo (launch argument `-cityIsland.demo nav|walk|guide|hint|alert`)

    #if DEBUG
    private func runDemo(_ state: String) {
        // A public point in central Shanghai; the route is synthetic (an L of about 640 m).
        guard let start = RoamCoordinate(latitude: 31.2304, longitude: 121.4737) else { return }
        var path: [RoamCoordinate] = []
        for i in 0...10 { if let c = RoamCoordinate(latitude: 31.2304, longitude: 121.4737 + Double(i) * 0.00038) { path.append(c) } }
        for i in 1...10 { if let c = RoamCoordinate(latitude: 31.2304 + Double(i) * 0.00023, longitude: 121.4775) { path.append(c) } }
        guard let shop = path.last else { return }
        let walk = path
        let chinese = ChannelCopy.isChinese(AppLanguageRuntime.active?.locale ?? .current)
        let input = CityIslandRouteInput(shopID: "demo.cafe", shopName: chinese ? "街角咖啡" : "Corner Café", type: .cafe,
                                         owner: .other, ownerName: "Mika", ownerMark: "M", ownerHex: CityIslandStyle.demoMikaHex,
                                         visitPrice: 6, path: path, shop: shop)
        let copy = CityCopy(locale: AppLanguageRuntime.active?.locale ?? .current)
        switch state {
        case "nav":
            startRoute(input, from: start)
        case "walk":
            startRoute(input, from: start)
            demo = Task { [weak self] in
                try? await Task.sleep(for: .seconds(1.2))
                self?.setWalking(true)
                for point in walk.dropFirst() {
                    try? await Task.sleep(for: .seconds(3))
                    guard !Task.isCancelled, let self, self.route != nil else { return }
                    self.updateLocation(point)
                }
            }
        case "guide":
            showGuide(step: "1/3", title: copy("走到「巷子面馆」门口", "Walk to the door of Alley Noodles"),
                      subtitle: copy("离你 320 m · 走进 40 m 就能打卡", "320 m away · check in within 40 m"), primary: .takeMe)
        case "hint":
            showTip(title: copy("有人来你的店打卡了", "Someone checked in at your shop"),
                    subtitle: copy("点店上的金币气泡收租", "Tap the coin bubble on the shop to collect rent"))
        case "alert":
            startRoute(input, from: start)
            demo = Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                self?.showAlert(title: copy("小周 在你的 巷子面馆 打卡", "Zhou checked in at your Alley Noodles"),
                                subtitle: copy("去点店上的金币气泡收租", "Tap the coin bubble on the shop to collect rent"),
                                amount: "+7", hex: CityIslandStyle.demoZhouHex,
                                mark: String(copy("周", "Zhou").prefix(1)))
            }
        default:
            break
        }
    }
    #endif
}
