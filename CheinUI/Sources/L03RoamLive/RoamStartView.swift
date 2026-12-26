import SwiftUI
import CheinDesign
import CheinRoute

struct RoamStartPage: View {
    var state: String
    var isRoot: Bool
    /// Prototype `params.id`: a topic id renames the first route to the topic's title.
    var topicID: String? = nil
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var scenePhase
    @State private var mode: String?
    @State private var picked = 0
    @State private var record = true
    @State private var notify = true
    @State private var background = false
    @State private var sheet: StartSheet?
    @State private var applied = false
    /// Live route choices: 自由漫游 + official routes (nil = sample data: previews, CheinHost, tests).
    @State private var liveChoices: [L03StartChoice]?
    @State private var liveStarted = false
    /// The page shows 登录: the read runs once the account is there, also when sign-in was presented over the page.
    @State private var signInResume: String?
    /// The route read failed: only 自由漫游 is left, and the page says so with 重试.
    @State private var routesFailed = false
    /// QA-154: the open walk's saved distance (live); the banner never shows the sample 1.4 km.
    @State private var liveWalkMeters: Double?
    /// Live: the lines of the official routes picked so far, for the map card.
    @State private var lines: [String: L03WalkRoute] = [:]

    private var isLive: Bool { L03Wire.data != nil }
    /// Live never falls back to the sample routes: until the read answers there are none, and the page shows loading.
    private var choices: [L03StartChoice] { L03StartLive.choices(live: liveChoices, isLive: isLive) }
    private var shown: String { mode ?? L03StartLive.firstState(state, isLive: isLive, loaded: liveChoices != nil) }
    private var blocked: Bool { shown == "no-permission" }

    var body: some View {
        Group {
            if shown == "signed-out" {
                ScrollView {
                    RoamStatusPanel()
                        .padding(.vertical, 28)
                }
            } else if shown == "loading" {
                loading
            } else {
                form
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinAmbientGround())
        .navigationTitle(L03Text.start.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
        .l03Sheet(item: $sheet, tall: { $0 == .safety }) { sheetView($0) }
        .cheinHaptic(.selection, trigger: picked)
        .onAppear {
            // QA-506: this page stays under the walk page; coming back asks again whether a walk is open.
            if liveChoices != nil, let data = L03Wire.data, data.isSignedIn { showWalk(data) }
            guard !applied else { return }
            applied = true
            if let pick = chrome.preferredPick {
                picked = pick
                chrome.preferredPick = nil
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Back from Settings: the permission may have changed there, and this page has not appeared again.
            guard phase == .active, liveChoices != nil, mode != "loading", let data = L03Wire.data, data.isSignedIn else { return }
            showWalk(data)
        }
        .task { await readOnce() }
        .task(id: pickedRouteID) { await loadLine(pickedRouteID) }
        // Neither `.task` nor `.onAppear` runs again after a sign-in presented over the page (QA-546).
        .cheinResumesAfterSignIn($signInResume) { _ in Task { await readOnce() } }
    }

    /// Whoever comes first, the page's return or the new account, starts the read; the other finds it started.
    private func readOnce() async {
        guard isLive, !liveStarted else { return }
        liveStarted = true
        await loadLive()
    }

    /// Sign-in, the open local walk, location permission, then the official routes as choices.
    private func loadLive() async {
        guard let data = L03Wire.data else { return }
        guard data.isSignedIn else {
            // Read again when this page is back from 登录, or the account arrives while it shows.
            liveStarted = false
            signInResume = "read"
            mode = "signed-out"
            return
        }
        // O1-1224: a warm list (prefetched at launch) opens straight on the form, no skeleton.
        if L03StartPrefetch.warm == nil { mode = "loading" }
        let result: CheinLoad<[L03LiveRoute]> = await L03StartPrefetch.routes()
        routesFailed = L03StartLive.routesFailed(result)
        var rows: [L03StartChoice] = [L03StartLive.free]
        // The walk follows a picked official route on this phone (`L03RoamWalkData.start(presence:route:)`): its line
        // and stops on the walk map, its name as the walk's title.
        if L03StartLive.walkFollowsRoutes, case .loaded(let routes) = result {
            let picks = routes.filter { !$0.isTopic }
            // A route opened from 线路详情 (`params.id`) comes first after 自由漫游 and is pre-picked.
            let ordered = picks.filter { $0.id == topicID } + picks.filter { $0.id != topicID }
            for route in ordered.prefix(3) {
                rows.append(L03StartLive.choice(route, lang: lang))
            }
            if let topicID, picks.contains(where: { $0.id == topicID }) { picked = 1 }
        }
        liveChoices = rows
        if picked >= rows.count { picked = 0 }
        showWalk(data)
    }

    /// The open walk's banner or the plain page, from this phone's own journal (no request).
    private func showWalk(_ data: L03RoamLiveData) {
        let status = data.walkStatus()
        liveWalkMeters = status == .none ? nil : data.unfinishedWalkMeters()
        mode = L03StartLive.state(walk: status, locationAllowed: data.locationAllowed)
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // `RJ.lt('开始漫游', '上海 · 12月11日 · 多云 9°')`: subtitle under the large title.
                Text(isLive ? L03StartLive.today(lang, area: L03Wire.data?.areaLabel) : L03StartCopy.today.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                if shown == "offline" {
                    L03Banner(text: L03StartCopy.offline.text(lang), symbol: "wifi.slash", tone: .warning)
                        .padding(.top, CheinSpace.side)
                }
                if routesFailed {
                    L03Banner(text: L03Text.routeFail.text(lang), symbol: "exclamationmark.triangle", tone: .warning,
                              actionTitle: L03Text.retry.text(lang), action: { Task { await loadLive() } })
                        .padding(.top, CheinSpace.side)
                }
                if shown == "in-progress" {
                    // Prototype: the info banner itself is the way back into the open walk.
                    Button { chrome.go(CheinLink.to("roam-session")) } label: {
                        L03Banner(text: (isLive ? L03StartLive.unfinished(meters: liveWalkMeters) : L03StartCopy.unfinished).text(lang), symbol: "point.topleft.down.to.point.bottomright.curvepath", tone: .info)
                    }
                    .buttonStyle(L03PressStyle())
                    .padding(.top, CheinSpace.side)
                    .accessibilityHint(L03Text.resume.text(lang))
                }
                // `.r4-map`: 220 high, 22 corner.
                map
                    .frame(height: 220)
                    .clipShape(CheinRadius.continuous(22))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side)
                L03R4Header(text: L03StartCopy.route.text(lang))
                L03R4Group {
                    ForEach(Array(choices.enumerated()), id: \.element.id) { index, choice in
                        Button {
                            picked = index
                            let name = choiceName(index, choice).text(lang)
                            let prefix = L03Text.selected.text(lang)
                            chrome.say(lang == .en ? prefix + " " + name : prefix + name)
                        } label: {
                            L03R4Row(
                                lead: .seal(L03StartCopy.glyph(choice, name: choiceName(index, choice).zh), picked == index ? .on : .todo),
                                title: choiceName(index, choice).text(lang),
                                subtitle: choiceDetail(choice).text(lang),
                                tall: true,
                                divider: index > 0,
                                checked: picked == index
                            )
                        }
                        .buttonStyle(L03R4RowStyle())
                        .accessibilityAddTraits(picked == index ? .isSelected : [])
                    }
                }
                // The three switches only change this page's state; the live walk reads none of them, so they are not
                // offered there.
                if !isLive {
                    L03R4Header(text: L03StartCopy.settings.text(lang))
                    VStack(spacing: 0) {
                        toggle(L03Text.record.text(lang), sub: nil, on: $record)
                        toggle(L03Text.notify.text(lang), sub: nil, on: $notify)
                        toggle(L03Text.background.text(lang), sub: nil, on: $background)
                    }
                    .padding(.vertical, 6)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                }
                L03R4Header(text: L03StartCopy.before.text(lang))
                VStack(spacing: 0) {
                    check(L03StartCopy.location.text(lang), symbol: "mappin", sub: nil, value: blocked ? L03Text.off.text(lang) : L03Text.on.text(lang), tint: blocked ? CheinColor.destructive : CheinColor.success) {
                        if blocked {
                            chrome.ask(L03Dialog(title: L03Text.allowTitle, message: L03StartCopy.allowWhy, confirm: L03Text.allow, destructive: false) {
                                if let data = L03Wire.data {
                                    Task {
                                        // Allowed, even when the first position did not come in time.
                                        let located = await data.requestLocation()
                                        if located || data.locationAllowed { mode = "normal" }
                                    }
                                } else {
                                    mode = "normal"
                                }
                            })
                        } else {
                            chrome.say(L03Text.locationOn, lang)
                        }
                    }
                    check(L03Text.safety.text(lang), symbol: "exclamationmark.triangle", sub: nil, value: nil) {
                        sheet = .safety
                    }
                }
                .padding(.vertical, 6)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            L03IconButton(title: L03Text.start.text(lang), symbol: "play.fill", enabled: !blocked, disabledReason: blocked ? L03Text.locationBlocks.text(lang) : nil) {
                // O1-1224: start at once (was a scripted 0.7 s spinner); the walk screen's own map load is the only wait.
                // A picked official route goes along (`params.route`); the walk page reads it and starts with it.
                chrome.go(CheinLink.to("roam-session"), params: L03StartLive.sessionParams(isLive: isLive, picked: choices.indices.contains(picked) ? choices[picked].id : nil))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .cheinBottomFade(overlapping: CheinSpace.side)
        }
    }

    private var loading: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                CheinColor.textPrimary.opacity(0.06)
                    .frame(height: 260)
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    ForEach(0..<4, id: \.self) { row in
                        CheinRadius.continuous(CheinRadius.s)
                            .fill(CheinColor.textPrimary.opacity(0.06))
                            .frame(height: row == 0 ? 28 : row == 1 ? 16 : 120)
                            .containerRelativeFrame(.horizontal) { width, _ in
                                (width - 2 * CheinSpace.side) * (row == 0 ? 0.7 : row == 1 ? 0.5 : 1)
                            }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .accessibilityLabel(L03Text.loading.text(lang))
    }

    /// `RJ.map({ route: 'live', walked: 0, pins: p1–p4, lit: litBy(['c']), viewBox: '40 230 320 470' })`.
    /// Live: the app's real map with the picked route's line and stops, never the drawing of the sample city.
    @ViewBuilder private var map: some View {
        if isLive, let surface = L03WalkWire.map {
            surface.walkMap(L03WalkMapScene(track: [], fix: nil, places: [], route: pickedLine, free: .card, fitsRoute: true)) { _ in }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel((pickedLine.map { CheinCopy(zh: "路线地图 · " + $0.name, en: "Route map · " + $0.name) } ?? L03StartCopy.map).text(lang))
        } else {
            drawnMap
        }
    }

    /// The picked route's line, once its read answered; none for 自由漫游.
    private var pickedLine: L03WalkRoute? {
        guard choices.indices.contains(picked) else { return nil }
        return lines[choices[picked].id]
    }

    private var pickedRouteID: String {
        guard isLive, choices.indices.contains(picked), choices[picked].id != L03StartLive.free.id else { return "" }
        return choices[picked].id
    }

    /// The picked route's stops for the map; a failed read leaves the map without a line (the walk page says it).
    private func loadLine(_ id: String) async {
        guard !id.isEmpty, lines[id] == nil, let data = L03Wire.data else { return }
        let result: CheinLoad<L03LiveRouteDetail> = await data.officialRoute(id: id)
        guard !Task.isCancelled, case .loaded(let detail) = result else { return }
        lines[id] = L03WalkRoute(detail: detail)
    }

    private var drawnMap: some View {
        L03Map(
            lit: isLive ? [] : L03Data.litStart,
            showRoute: !isLive,
            routeProgress: 0,
            pins: isLive ? [] : L03Data.livePOIs.map(L03Data.poi),
            viewport: L03Viewport(x: L03Data.startViewport.x, y: L03Data.startViewport.y, w: L03Data.startViewport.w, h: L03Data.startViewport.h),
            onPin: { sheet = .pin($0.id) }
        )
    }

    private func toggle(_ title: String, sub: String?, on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub {
                    Text(sub)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .toggleStyle(CheinToggleStyle())
        .padding(.horizontal, 18)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func choiceName(_ index: Int, _ choice: L03StartChoice) -> CheinCopy {
        guard !isLive, index == 0, let topicID, let title = L03StartTopics.titles[topicID] else { return choice.name }
        return title
    }

    /// 自由漫游 reads 走到哪亮到哪 in the picker (prototype row copy).
    private func choiceDetail(_ choice: L03StartChoice) -> CheinCopy {
        choice.id == "free" ? L03StartCopy.freeDetail : choice.detail
    }

    private func check(_ title: String, symbol: String, sub: String?, value: String?, tint: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.cardGap) {
                L03CellIcon(symbol: symbol)
                VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                    Text(title)
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let sub {
                        Text(sub)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: L03Measure.tight)
                if let value {
                    Text(value)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinSpace.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(L03PressStyle())
    }

    @ViewBuilder private func sheetView(_ item: StartSheet) -> some View {
        switch item {
        case .safety:
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text(L03Text.safety1.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    Text(L03Text.safety2.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    Text(L03Text.safety3.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    CheinButton(L03Text.gotIt.text(lang)) { sheet = nil }
                }
                .padding(CheinSpace.side)
            }
            .l03SheetBar(L03Text.safety.text(lang)) { sheet = nil }
        case .pin(let id):
            // `pinSheet: 'rjpoi'`: the app-wide pin sheet.
            L03RoamPinSheet(poi: L03Data.poi(id)) { sheet = nil }
        }
    }
}

enum StartSheet: Identifiable, Equatable {
    case safety
    case pin(String)
    var id: String {
        switch self {
        case .safety: "safety"
        case .pin(let id): "pin-\(id)"
        }
    }
}

/// Live roam-start rows and lines.
enum L03StartLive {
    /// The live walk follows an official route (`L03RoamWalkData.start(presence:route:)`, drawn on this phone only).
    static let walkFollowsRoutes = true

    /// The route rows: the live ones once read, none before that on live data, the sample rows otherwise.
    static func choices(live: [L03StartChoice]?, isLive: Bool) -> [L03StartChoice] {
        live ?? (isLive ? [] : L03Data.choices)
    }

    /// No answer about the routes (a failed or dropped read) is not the same as no routes.
    static func routesFailed(_ result: CheinLoad<[L03LiveRoute]>) -> Bool {
        switch result {
        case .failed, .loading: return true
        case .loaded, .empty: return false
        }
    }

    /// The first frame of a live page before its read: loading (never the sample form).
    static func firstState(_ state: String, isLive: Bool, loaded: Bool) -> String {
        isLive && !loaded ? "loading" : state
    }

    /// The live form's state from the open walk and the location permission.
    static func state(walk: L03LiveWalk, locationAllowed: Bool) -> String {
        switch walk {
        case .unfinished, .finishPending: "in-progress"
        case .none: locationAllowed ? "normal" : "no-permission"
        }
    }

    /// roam-session's params for GO: the picked official route, none for 自由漫游 or sample data.
    static func sessionParams(isLive: Bool, picked: String?) -> [String: String] {
        guard isLive, let picked, !picked.isEmpty, picked != free.id else { return [:] }
        return ["route": picked]
    }
    /// The open walk's banner with its saved distance; without a positive distance it claims none.
    static func unfinished(meters: Double?) -> CheinCopy {
        guard let meters, meters.isFinite, meters >= 50 else {
            return L03StartCopy.unfinishedLive
        }
        let km = String(format: "%.1f", meters / 1000)
        return CheinCopy(zh: "上一次漫游还没结束 · 已走 \(km) km", en: "Last roam not finished · \(km) km walked")
    }

    static let free = L03StartChoice(
        id: "free",
        name: CheinCopy(zh: "自由漫游", en: "Free roam"),
        detail: CheinCopy(zh: "走到哪亮到哪", en: "Light up wherever you walk"),
        symbol: "safari",
        tone: .accent
    )

    static func choice(_ route: L03LiveRoute, lang: CheinLang) -> L03StartChoice {
        let official = L03Wire.official(route)
        let zhLine = L03Wire.routeLine(official, lang: .zh, zhUnit: "km") // roam-start HTML: 官方线路 · 4 km
        let enLine = L03Wire.routeLine(official, lang: .en)
        return L03StartChoice(
            id: route.id,
            name: CheinCopy(zh: route.name, en: route.name),
            detail: CheinCopy(zh: zhLine.isEmpty ? "官方线路" : "官方线路 · " + zhLine, en: enLine.isEmpty ? "Official route" : "Official route · " + enLine),
            symbol: "flag",
            tone: .warning
        )
    }

    /// The walk starts today for the player, so 今天 is the phone's day (`CheinZone` rule 1; replaces QA-260's
    /// Shanghai day). A phone in China is on Beijing time and shows the same day as before.
    /// The approved line starts with the city (上海 · 12月11日): the player's roam area when it has a name, else 今天.
    static func today(_ lang: CheinLang, area: String? = nil, now: Date = Date(), zone: TimeZone = CheinZone.player) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: lang == .en ? "en_US" : "zh_CN")
        formatter.timeZone = zone
        formatter.setLocalizedDateFormatFromTemplate(lang == .en ? "MMMd" : "MMMd")
        let date = formatter.string(from: now)
        if let area, !area.isEmpty { return area + " · " + date }
        return lang == .en ? "Today " + date : "今天 " + date
    }
}

/// roam-start copy as the R4 rebuild words it (zzzz-r4-1219f.js `roam-start`).
enum L03StartCopy {
    static let today = CheinCopy(zh: "上海 · 12月11日 · 多云 9°", en: "Shanghai · Dec 11 · cloudy 9°")
    static let route = CheinCopy(zh: "路线", en: "Route")
    static let map = CheinCopy(zh: "地图", en: "Map")
    static let settings = CheinCopy(zh: "设置", en: "Settings")
    static let before = CheinCopy(zh: "出发前", en: "Before you go")
    static let location = CheinCopy(zh: "定位", en: "Location")
    static let freeDetail = CheinCopy(zh: "走到哪亮到哪", en: "Light up wherever you walk")
    static let offline = CheinCopy(zh: "离线 · 轨迹先存在本机", en: "Offline · track saved on this phone")
    static let unfinished = CheinCopy(zh: "上一次漫游还没结束 · 已走 1.4 km", en: "Last roam not finished · 1.4 km walked")
    static let unfinishedLive = CheinCopy(zh: "上一次漫游还没结束", en: "Last roam not finished")
    static let allowWhy = CheinCopy(zh: "用来点亮你走过的街区", en: "To light up the blocks you walk")

    /// Seal glyph per route row: 源 (外滩源一小圈), 游 (自由漫游), 老 (老城慢行); live routes take their first character.
    static func glyph(_ choice: L03StartChoice, name: String) -> String {
        switch choice.id {
        case "live": return name.contains("外滩源") ? "源" : String(name.prefix(1))
        case "free": return "游"
        default: return String(name.prefix(1))
        }
    }
}

/// `P.data.topics` titles (proto/data.js) — roam-start shows the picked topic as its first route.
enum L03StartTopics {
    static let titles: [String: CheinCopy] = [
        "t1": CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"),
        "t2": CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"),
        "t3": CheinCopy(zh: "高温末日逃生", en: "Heatwave Escape"),
        "t4": CheinCopy(zh: "反预制人生实验", en: "Anti-prefab Life Experiment"),
        "t5": CheinCopy(zh: "中年的一天", en: "A day in midlife"),
        "t6": CheinCopy(zh: "城市相机", en: "City Camera")
    ]
}

/// v36 .state-box used by the route picker and the live map.
struct RoamStatusPanel: View {
    var onPermission: (() -> Void)? = nil
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        let locked = onPermission != nil
        VStack(spacing: 14) {
            if locked {
                Image(systemName: "lock.fill")
                    .font(.chein(.title2, weight: .semibold))
                    .frame(width: 56, height: 56)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .accessibilityHidden(true)
            } else {
                // Reference roam-start@signed-out: the proto.js halo tile, no card.
                L03HaloTile(symbol: "person")
            }
            Text((locked ? L03Text.locationOff : L03Text.signInTitle).text(lang))
                .font(.chein(.title3, weight: .bold))
            Text((locked ? L03Text.locationFollow : L03Text.signInDetail).text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: 260)
            Button {
                taps += 1
                if let onPermission { onPermission() }
                else { chrome.go(CheinLink.to("login")) }
            } label: {
                Text((locked ? L03Text.goTurnOn : L03Text.signIn).text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinRadius.card)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L03PressStyle())
            .cheinHaptic(.medium, trigger: taps)
            .padding(.top, 10)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(CheinColor.textPrimary)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinRadius.card)
        .padding(.vertical, 32)
        .background(CheinColor.settingsGround.opacity(locked ? 0.75 : 0), in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(locked ? 0.1 : 0), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
    }
}
