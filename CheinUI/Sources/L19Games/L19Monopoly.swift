import CheinDesign
import CheinRoute
import CoreLocation
import MapKit
import SwiftUI

// 城市大富翁 (City Monopoly), native. The owner's finished board (proto/games/monopoly.html, v9+ design in
// pages/gameplay/monopoly.js) on a dark flat MapKit map: shops are photo tiles under awnings with houses / hotel,
// owner badge and name; own shops carry a gold rent bubble; 机会格 is a warm-gold star; me is a purple core with a
// breathing glow; the bottom has one round camera button. Economy (owner 12-04 / decision #60): a visitor pays rent
// (coins destroyed, the system pays the holder) and earns 声望; no daily tolls (tolls only in the weekly 城市局);
// buyout is an offer the holder accepts within 24 h; a take-over is both players' d20s. Never mixed with 迷雾.

// MARK: - Board data

struct L19MonoShop: Identifiable, Equatable {
    static let levels = ["空地", "一栋房", "两栋房", "三栋房", "酒店"]
    static let levelsEN = ["Empty lot", "1 house", "2 houses", "3 houses", "Hotel"]
    static let multipliers: [Double] = [1, 1.5, 2.2, 3, 4.5]

    let id: String
    var name: String
    var type: String
    var x: Double
    var y: Double
    var owner: String?
    var ownerAvatar: String?
    var level = 0
    var image = ""
    var meters = 0
    var price = 0
    var base = 5
    var days = 0
    var rent = 0
    var chance = false
    var far = false

    var mine: Bool { owner == "me" }
    var rival: Bool { owner != nil && owner != "me" }
    var weathered: Bool { days >= 7 }
    var rentValue: Int {
        let mult = L19MonoShop.multipliers[min(max(level, 0), 4)]
        return Int((Double(base) * mult * (weathered ? 0.5 : 1)).rounded())
    }
    var levelName: String { L19MonoShop.levels[min(max(level, 0), 4)] }
    var coordinate: CLLocationCoordinate2D { L19Geo.board(x, y) }
    var distance: String { meters >= 1000 ? String(format: "%.1f 公里", Double(meters) / 1000) : "\(meters) m" }
    var walkMinutes: Int { max(1, Int((Double(meters) / 80).rounded())) }
}

struct L19MonoLedger: Equatable { let who: String; let shop: String; let coins: Int; let when: String }
struct L19MonoNote: Equatable { let who: String; let text: String; let when: String }
struct L19MonoRank: Equatable { let name: String; let avatar: String; let coins: Int; let shops: Int }

struct L19MonoBoard: Equatable {
    var balance: Int
    var rep: Int
    var repLevel: Int
    var showMe: Bool
    var meX: Double
    var meY: Double
    var selected: String
    var shops: [L19MonoShop]
    var ledger: [L19MonoLedger]
    var wall: [L19MonoNote]
    var rank: [L19MonoRank]

    var me: CLLocationCoordinate2D { L19Geo.board(meX, meY) }
    var mine: [L19MonoShop] { shops.filter(\.mine) }
    var boardShops: [L19MonoShop] { shops.filter { !$0.chance } }
    var near: L19MonoShop? { shops.filter { !$0.chance && $0.meters <= 40 }.min { $0.meters < $1.meters } }
    var pendingRent: Int { mine.reduce(0) { $0 + $1.rent } }

    func shop(_ id: String) -> L19MonoShop { shops.first { $0.id == id } ?? shops[0] }

    /// The fixture's `data.mono` when CheinHost bundles it; else the prototype board (previews / CheinHost only).
    static func load() -> L19MonoBoard? {
        if let raw = L19ModeFixture.mono, let board = L19MonoBoard(json: raw) { return board }
        return CheinData.samplesAllowed ? .prototype : nil
    }

    init(balance: Int, rep: Int, repLevel: Int, showMe: Bool, meX: Double, meY: Double, selected: String,
         shops: [L19MonoShop], ledger: [L19MonoLedger], wall: [L19MonoNote], rank: [L19MonoRank]) {
        self.balance = balance
        self.rep = rep
        self.repLevel = repLevel
        self.showMe = showMe
        self.meX = meX
        self.meY = meY
        self.selected = selected
        self.shops = shops
        self.ledger = ledger
        self.wall = wall
        self.rank = rank
    }

    init?(json: [String: Any]) {
        guard let rawShops = json["shops"] as? [[String: Any]], !rawShops.isEmpty else { return nil }
        let shops: [L19MonoShop] = rawShops.compactMap { s in
            guard let id = s.modeStr("id") else { return nil }
            return L19MonoShop(
                id: id, name: s.modeStr("n") ?? id, type: s.modeStr("t") ?? "", x: s.modeNum("x") ?? 50, y: s.modeNum("y") ?? 50,
                owner: s.modeStr("own"), ownerAvatar: s.modeStr("ownAv").map { $0.replacingOccurrences(of: "assets/", with: "") },
                level: s.modeInt("lv") ?? 0, image: s.modeStr("img") ?? "", meters: s.modeInt("m") ?? 0, price: s.modeInt("price") ?? 0,
                base: s.modeInt("base") ?? 5, days: s.modeInt("days") ?? 0, rent: s.modeInt("rent") ?? 0,
                chance: s.modeFlag("chance"), far: s.modeFlag("far")
            )
        }
        let me = json["me"] as? [String: Any]
        let sel = json.modeInt("sel") ?? 0
        func rows(_ key: String) -> [[Any]] { json[key] as? [[Any]] ?? [] }
        func text(_ row: [Any], _ i: Int) -> String { i < row.count ? (row[i] as? String) ?? (row[i] as? NSNumber)?.stringValue ?? "" : "" }
        func number(_ row: [Any], _ i: Int) -> Int { i < row.count ? (row[i] as? NSNumber)?.intValue ?? 0 : 0 }
        self.init(
            balance: json.modeInt("bal") ?? 0, rep: json.modeInt("rep") ?? 0, repLevel: json.modeInt("repLv") ?? 1,
            showMe: (json["showMe"] as? NSNumber)?.boolValue ?? true,
            meX: me?.modeNum("x") ?? 47, meY: me?.modeNum("y") ?? 58,
            selected: shops[min(max(sel, 0), shops.count - 1)].id,
            shops: shops,
            ledger: rows("ledger").map { L19MonoLedger(who: text($0, 0), shop: text($0, 1), coins: number($0, 2), when: text($0, 3)) },
            wall: rows("wall").map { L19MonoNote(who: text($0, 0), text: text($0, 1), when: text($0, 2)) },
            rank: rows("rank").map { L19MonoRank(name: text($0, 0), avatar: text($0, 1).replacingOccurrences(of: "assets/", with: ""), coins: number($0, 2), shops: number($0, 3)) }
        )
    }

    /// pages/gameplay/monopoly.js `P.data.mono` (the same values the fixture exports).
    static let prototype = L19MonoBoard(
        balance: 1286, rep: 42, repLevel: 2, showMe: true, meX: 47, meY: 58, selected: "s3",
        shops: [
            L19MonoShop(id: "s1", name: "老麦咖啡馆", type: "咖啡", x: 38, y: 50, image: "ch-9914611", meters: 28, price: 120, base: 5),
            L19MonoShop(id: "s2", name: "老街炸串", type: "小吃", x: 64, y: 40, image: "ch-9914612", meters: 90, price: 60, base: 3),
            L19MonoShop(id: "s3", name: "转角奶茶", type: "饮品", x: 55, y: 66, owner: "小周", ownerAvatar: "member/memoji-3.webp", level: 1, image: "cover-9914301", meters: 36, price: 120, base: 5, days: 2),
            L19MonoShop(id: "s4", name: "梧桐书店", type: "书店", x: 76, y: 56, owner: "阿兰", ownerAvatar: "member/memoji-2.webp", level: 3, image: "cover-9913601", meters: 320, price: 160, base: 6, days: 1),
            L19MonoShop(id: "s5", name: "巷子面馆", type: "餐厅", x: 28, y: 70, owner: "me", level: 2, image: "cover-9914001", meters: 60, price: 120, base: 5, days: 6, rent: 26),
            L19MonoShop(id: "s6", name: "武康大楼", type: "地标", x: 70, y: 80, owner: "me", level: 4, image: "cover-9914601", meters: 1200, price: 400, base: 12, days: 9, rent: 54),
            L19MonoShop(id: "c1", name: "机会格", type: "机会", x: 46, y: 36, meters: 200, chance: true),
            L19MonoShop(id: "s7", name: "湖南路 105 号", type: "里弄", x: 86, y: 26, image: "ch-9914613", meters: 480, price: 240, base: 8, far: true),
            L19MonoShop(id: "s8", name: "安福路面包", type: "烘焙", x: 14, y: 30, owner: "林林", level: 1, image: "cover-9913301", meters: 640, price: 120, base: 5, far: true),
            L19MonoShop(id: "s9", name: "永康路酒馆", type: "酒吧", x: 90, y: 72, image: "cover-9914301", meters: 900, price: 120, base: 5, far: true),
        ],
        ledger: [
            L19MonoLedger(who: "Mika", shop: "巷子面馆", coins: 26, when: "刚刚"), L19MonoLedger(who: "阿兰", shop: "武康大楼", coins: 54, when: "10:12"),
            L19MonoLedger(who: "林林", shop: "巷子面馆", coins: 26, when: "09:40"), L19MonoLedger(who: "小周", shop: "武康大楼", coins: 54, when: "昨天"),
        ],
        wall: [L19MonoNote(who: "Mika", text: "面很好吃，老板人超好", when: "2 小时前"), L19MonoNote(who: "阿兰", text: "下雨天来最舒服", when: "昨天")],
        rank: [
            L19MonoRank(name: "阿兰", avatar: "member/memoji-2.webp", coins: 3420, shops: 7), L19MonoRank(name: "我", avatar: "avatar.jpg", coins: 2860, shops: 6),
            L19MonoRank(name: "小周", avatar: "member/memoji-3.webp", coins: 2410, shops: 5), L19MonoRank(name: "林林", avatar: "member/memoji-1.webp", coins: 1980, shops: 4),
            L19MonoRank(name: "Mika", avatar: "member/memoji-2.webp", coins: 1220, shops: 2),
        ]
    )
}

/// Both players' d20s (owner: a take-over is the challenger's gold d20 + 声望 bonus against the holder's white d20 +
/// house level; natural 20 wins, natural 1 loses — decision #19).
struct L19MonoRoll: Equatable {
    var mine: Int
    var theirs: Int
    static let bonus = 3

    func holderBonus(_ shop: L19MonoShop) -> Int { max(shop.level, 1) }
    func wins(_ shop: L19MonoShop) -> Bool {
        if mine == 20 { return true }
        if mine == 1 { return false }
        return mine + L19MonoRoll.bonus > theirs + holderBonus(shop)
    }

    static let won = L19MonoRoll(mine: 14, theirs: 9)
    static let lost = L19MonoRoll(mine: 5, theirs: 13)
}

// MARK: - Page

struct L19MonopolyPage: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var board: L19MonoBoard?
    @State private var roll: L19MonoRoll?

    static let cardStates: Set<String> = ["place", "place-mine", "place-rival", "wall", "buyout", "buyout-sent", "pay", "offer-in", "chance", "claim", "challenge"]
    static let listStates: Set<String> = ["my-shops", "rent", "weekly", "season", "season-end", "list", "settings"]
    static let fullStates: Set<String> = ["dice", "dice-win", "dice-lose", "deed"]

    var body: some View {
        Group {
            if model.state == "unavailable" {
                L19Empty(title: L19ModeCopy.monoClosed.text(lang), detail: L19ModeCopy.monoClosedDetail.text(lang), actionTitle: L19Copy.back.text(lang), icon: "building.2") {
                    model.back(quietly: true)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let board {
                L19MonoStage(board: binding(board), roll: $roll)
            } else {
                CheinUnavailable(actionTitle: L19Copy.back) { model.back() }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .background(L19ModeColor.board.ignoresSafeArea())
        .modifier(L19RunClose(running: true, message: L19Copy.localRunLost))
        .onAppear {
            guard board == nil, var loaded = L19MonoBoard.load() else { return }
            L19MonoStage.select(for: model.state, in: &loaded)
            if model.state == "privacy-off" { loaded.showMe = false }
            board = loaded
        }
    }

    private func binding(_ fallback: L19MonoBoard) -> Binding<L19MonoBoard> {
        Binding(get: { board ?? fallback }, set: { board = $0 })
    }
}

/// The board plus whatever the state lays over it.
struct L19MonoStage: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Binding var board: L19MonoBoard
    @Binding var roll: L19MonoRoll?

    private var state: String { model.state }
    private var nav: L19NavPhase? { L19NavPhase.of(pageID: "monopoly", state: state) }
    private var showsCamera: Bool {
        !L19MonopolyPage.cardStates.contains(state) && !L19MonopolyPage.fullStates.contains(state) && nav == nil && state != "empty" && state != "loading"
    }

    /// monopoly.js render: which shop a state opens on.
    static func select(for state: String, in board: inout L19MonoBoard) {
        switch state {
        case "place": board.selected = "s1"
        case "place-mine": board.selected = "s5"
        case "place-rival", "challenge", "buyout", "buyout-sent":
            if !board.shop(board.selected).rival { board.selected = "s3" }
        default: break
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            if state == "loading" {
                L19ModeColor.board.ignoresSafeArea()
                VStack(spacing: CheinSpace.cardGap) {
                    L19BlockSkeleton(height: 200)
                    L19BlockSkeleton(height: 120)
                    L19BlockSkeleton(height: 160)
                }
                .opacity(0.5)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 120)
            } else {
                L19MonoMap(board: board, empty: state == "empty", focus: nav == nil ? nil : board.shop("s3")) { shop in open(shop) } collect: { shop in collect(shop) }
                    .ignoresSafeArea()
            }
            L19MonoHUD(board: board, open: { model.show($0) })
                .padding(.horizontal, CheinSpace.side)
            if state == "empty" {
                L19MonoEmptyCard { model.report(L19ModeCopy.pickDistrict) }
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            if showsCamera {
                L19MonoControls(board: board, list: { model.show("list") }, locate: {
                    model.report(L19ModeCopy.located)
                }, camera: camera)
            }
            if let nav {
                L19TurnSheet(
                    phase: nav, preset: L19ModePresets.shop, onEnd: endNav, onBegin: beginNav, onResume: { model.show("nav") },
                    onPause: { model.show(nav == .paused ? "nav" : "nav-paused") }, onHint: { model.report(L19ModeCopy.navHint) },
                    mapLayer: AnyView(L19ModeRouteMap(from: board.me, to: board.shop("s3").coordinate, phase: nav))
                )
            }
            if L19MonopolyPage.fullStates.contains(state) {
                L19MonoFull(board: $board, roll: $roll)
                    .transition(.opacity)
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(L19ModeCopy.monoTitle.text(lang))
                    .font(.chein(.title3, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ToolbarItem(placement: .primaryAction) {
                Button { model.show("settings") } label: {
                    Image(systemName: "gearshape")
                }
                .tint(CheinColor.textPrimary)
                .accessibilityLabel(Text(L19ModeCopy.settings.text(lang)))
            }
        }
        .sheet(item: sheetItem) { item in
            L19MonoSheet(state: item.id, board: $board, roll: $roll)
                .environmentObject(model)
        }
        .animation(CheinMotion.sheet, value: state)
    }

    private var sheetItem: Binding<L19ModeSheetItem?> {
        Binding(
            get: {
                L19MonopolyPage.cardStates.contains(state) || L19MonopolyPage.listStates.contains(state) ? L19ModeSheetItem(id: state) : nil
            },
            set: { next in
                if next == nil, L19MonopolyPage.cardStates.contains(model.state) || L19MonopolyPage.listStates.contains(model.state) {
                    model.show("normal")
                }
            }
        )
    }

    private func open(_ shop: L19MonoShop) {
        board.selected = shop.id
        model.pulse(.selection)
        model.show(shop.chance ? "chance" : shop.mine ? "place-mine" : shop.rival ? "place-rival" : "place")
    }

    private func collect(_ shop: L19MonoShop) {
        guard let index = board.shops.firstIndex(where: { $0.id == shop.id }), board.shops[index].rent > 0 else { return }
        let coins = board.shops[index].rent
        board.balance += coins
        board.shops[index].rent = 0
        model.report(CheinCopy(zh: "收租 ✦\(coins)", en: "Rent collected ✦\(coins)"), haptic: .success)
    }

    /// monopoly.js mono-cam: within 40 m a photo check-in (claim an empty shop, pay rent at a rival's, refresh your own).
    private func camera() {
        let selected = board.shop(board.selected)
        guard let target = selected.meters <= 40 && !selected.chance ? selected : board.near else {
            model.report(L19ModeCopy.photoSaved)
            return
        }
        board.selected = target.id
        if target.mine {
            if let i = board.shops.firstIndex(where: { $0.id == target.id }) { board.shops[i].days = 0 }
            model.report(L19ModeCopy.refreshed)
            model.show("place-mine")
        } else if target.rival {
            board.balance -= target.rentValue
            board.rep += 3
            model.pulse(.success)
            model.show("pay")
        } else {
            model.show("claim")
        }
    }

    private func endNav() {
        model.show("normal")
        model.report(CheinCopy(zh: "导航已结束", en: "Navigation ended"))
    }

    private func beginNav() {
        model.pulse(.success)
        board.selected = "s3"
        model.show("place-rival")
    }
}

struct L19ModeSheetItem: Identifiable, Equatable { let id: String }

enum L19ModePresets {
    /// The board's walk to 转角奶茶 (monopoly.html `?nav=`): 50 m on 湖南路街区, about a minute.
    static let shop = L19NavPreset(dest: "转角奶茶", chapter: "走到店门口", street: "湖南路街区", glyph: "↑", turnMeters: 50, remainMeters: 50, minutes: 1)
    /// orienteering.js turnNav patch: next checkpoint A · 永嘉路路牌.
    static let orient = L19NavPreset(dest: "永嘉路路牌", chapter: "检查点 A", street: "永嘉路", glyph: "↑", turnMeters: 90, remainMeters: 162, minutes: 3)
}

// MARK: - Map

private struct L19MonoMap: View {
    let board: L19MonoBoard
    var empty = false
    var focus: L19MonoShop?
    let open: (L19MonoShop) -> Void
    let collect: (L19MonoShop) -> Void

    var body: some View {
        L19ModeMap(center: L19Geo.board(50, 54), distance: 1500) {
            if !empty {
                ForEach(board.shops) { shop in
                    Annotation(shop.name, coordinate: L19Geo.display(shop.coordinate), anchor: .bottom) {
                        L19MonoPin(shop: shop, selected: shop.id == board.selected, open: { open(shop) }, collect: { collect(shop) })
                    }
                    .annotationTitles(.hidden)
                }
            }
            if board.showMe {
                Annotation("", coordinate: L19Geo.display(board.me), anchor: .center) {
                    L19MonoMe()
                }
                .annotationTitles(.hidden)
            }
        }
        .overlay(alignment: .top) {
            // monopoly.js .mono9-plane::after: the top of the board darkens under the HUD.
            LinearGradient(colors: [Color.black.opacity(0.72), Color.black.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: 220)
                .allowsHitTesting(false)
        }
    }
}

private struct L19MonoPin: View {
    let shop: L19MonoShop
    var selected: Bool
    let open: () -> Void
    let collect: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 4) {
            if shop.mine, shop.rent > 0 {
                Button(action: collect) {
                    L19MonoCoinBubble(text: "+\(shop.rent)")
                }
                .buttonStyle(L19Press())
                .accessibilityLabel(Text(CheinCopy(zh: "收取租金 \(shop.rent) 城币", en: "Collect \(shop.rent) coins rent").text(lang)))
            }
            Button(action: open) {
                VStack(spacing: 4) {
                    marker
                    Text(shop.name)
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(Color.white)
                        .shadow(color: .black, radius: 2, y: 1)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .buttonStyle(L19Press())
            .accessibilityLabel(Text(label))
        }
    }

    @ViewBuilder private var marker: some View {
        if shop.chance {
            L19MonoStar(size: 34)
        } else if shop.far {
            Circle()
                .fill(shop.owner == nil ? Color.white.opacity(0.85) : L19ModeColor.awning)
                .frame(width: 14, height: 14)
                .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
                .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                .frame(minWidth: CheinHit.minimum, minHeight: 24)
        } else {
            L19MonoTile(shop: shop, width: 46)
                .scaleEffect(selected ? 1.18 : 1, anchor: .bottom)
                .animation(CheinMotion.pop, value: selected)
        }
    }

    private var label: String {
        if shop.chance { return CheinCopy(zh: "机会格，距你 \(shop.distance)", en: "Chance square, \(shop.distance) away").text(lang) }
        let who = shop.owner == nil ? "空店，可以占" : shop.mine ? "你的店，\(shop.levelName)" : "\(shop.owner ?? "")的店，\(shop.levelName)"
        return "\(shop.name)，\(who)，距你 \(shop.distance)\(shop.weathered ? "，已风化" : "")"
    }
}

/// `.mono9-tile`: white tile, striped awning, photo, houses on the awning, owner badge, a tail onto the pin point.
struct L19MonoTile: View {
    let shop: L19MonoShop
    var width: CGFloat = 46

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white)
                L19Photo(name: shop.image)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .padding(.horizontal, 3)
                    .padding(.top, width * 0.26)
                    .padding(.bottom, 3)
                L19MonoAwning()
                    .frame(height: width * 0.3)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8, style: .continuous))
                houses
                    .offset(y: -width * 0.14)
            }
            .frame(width: width, height: width * 1.1)
            .overlay(alignment: .bottomTrailing) { badge.offset(x: 7, y: 7) }
            .opacity(shop.weathered ? 0.75 : 1)
            Triangle()
                .fill(Color.white)
                .frame(width: 12, height: 7)
        }
        .shadow(color: .black.opacity(0.35), radius: 6, y: 4)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var houses: some View {
        if shop.owner != nil {
            HStack(spacing: 2) {
                if shop.level >= 4 {
                    RoundedRectangle(cornerRadius: 2).fill(L19ModeColor.hotel).frame(width: 16, height: 9)
                } else {
                    ForEach(0..<max(shop.level, 0), id: \.self) { _ in
                        L19MonoHouse().fill(L19ModeColor.house).frame(width: 9, height: 9)
                    }
                }
            }
        }
    }

    @ViewBuilder private var badge: some View {
        if let owner = shop.owner {
            ZStack {
                Circle().fill(owner == "me" ? L19ModeColor.me : L19ModeColor.graphiteInner)
                if owner == "me" {
                    Text("我").font(.chein(.caption, weight: .heavy)).foregroundStyle(Color.white)
                } else if let avatar = shop.ownerAvatar {
                    L19Photo(name: avatar).clipShape(Circle())
                } else {
                    Text(String(owner.prefix(1))).font(.chein(.caption, weight: .heavy)).foregroundStyle(Color.white)
                }
            }
            .frame(width: 22, height: 22)
            .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
        }
    }
}

private struct L19MonoAwning: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<8, id: \.self) { i in
                Rectangle().fill(i.isMultiple(of: 2) ? L19ModeColor.awning : Color.white)
            }
        }
    }
}

private struct L19MonoHouse: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.45))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.45))
            p.closeSubpath()
        }
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}

/// `.mono9-star`: the warm-gold 机会格 with its glow.
struct L19MonoStar: View {
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            Circle().fill(L19ModeColor.gold.opacity(0.28)).frame(width: size * 1.8, height: size * 1.8).blur(radius: 6)
            Circle()
                .fill(RadialGradient(colors: [L19ModeColor.goldSoft, L19ModeColor.gold], center: .center, startRadius: 0, endRadius: size / 2))
                .frame(width: size, height: size)
            Image(systemName: "star.fill")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(Color.white)
        }
        .frame(width: size * 1.8, height: size * 1.3)
        .accessibilityHidden(true)
    }
}

struct L19MonoCoinBubble: View {
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "seal.fill")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(L19ModeColor.goldDeep)
            Text(text)
                .font(.chein(.subhead, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Color.black)
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 30)
        .background(LinearGradient(colors: [L19ModeColor.goldSoft, L19ModeColor.gold], startPoint: .top, endPoint: .bottom), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.7), lineWidth: 1.5))
        .shadow(color: L19ModeColor.gold.opacity(0.45), radius: 8)
    }
}

private struct L19MonoMe: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathe = false

    var body: some View {
        ZStack {
            Circle()
                .fill(L19ModeColor.me.opacity(breathe ? 0.18 : 0.4))
                .frame(width: 64, height: 64)
                .scaleEffect(breathe ? 1.1 : 0.7)
            Circle()
                .fill(L19ModeColor.me)
                .frame(width: 20, height: 20)
                .overlay(Circle().strokeBorder(Color.white, lineWidth: 3))
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { breathe = true }
        }
        .accessibilityLabel(Text("我的位置"))
    }
}

// MARK: - HUD and controls

/// monopoly.html HUD: 城币 (+ rent waiting), my shops / board shops, 声望 level with progress, season goals.
private struct L19MonoHUD: View {
    let board: L19MonoBoard
    let open: (String) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 6) {
            chip(state: "rent", label: CheinCopy(zh: "城币 \(board.balance)", en: "\(board.balance) coins")) {
                Image(systemName: "seal.fill").foregroundStyle(L19ModeColor.gold)
                Text(board.balance.formatted()).monospacedDigit()
                if board.pendingRent > 0 {
                    Text("+\(board.pendingRent)").font(.chein(.caption, weight: .bold)).foregroundStyle(L19ModeColor.gold)
                }
            }
            chip(state: "my-shops", label: CheinCopy(zh: "我的店 \(board.mine.count)/\(board.boardShops.count)", en: "My shops \(board.mine.count)/\(board.boardShops.count)")) {
                Image(systemName: "house.fill").foregroundStyle(L19ModeColor.awning)
                Text("\(board.mine.count)/\(board.boardShops.count)").monospacedDigit()
            }
            chip(state: "season", label: CheinCopy(zh: "声望 Lv\(board.repLevel)", en: "Reputation Lv\(board.repLevel)")) {
                Image(systemName: "star.fill").foregroundStyle(L19ModeColor.gold)
                Text("Lv\(board.repLevel)")
                Capsule().fill(Color.white.opacity(0.25)).frame(width: 22, height: 4)
                    .overlay(alignment: .leading) { Capsule().fill(Color.white).frame(width: 22 * repProgress, height: 4) }
            }
            chip(state: "season", label: CheinCopy(zh: "赛季目标 0/3", en: "Season goals 0/3")) {
                Image(systemName: "circle.dashed").foregroundStyle(CheinColor.textSecondary)
                Text("0/3").monospacedDigit()
            }
        }
        .font(.chein(.footnote, weight: .bold))
        .foregroundStyle(Color.white)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 声望 levels 0 / 10 / 30 / 60 / 100 / 160 (CITY-MONOPOLY-PLAN §2.4).
    private var repProgress: CGFloat {
        let steps = [0, 10, 30, 60, 100, 160]
        guard let next = steps.first(where: { $0 > board.rep }), let prev = steps.last(where: { $0 <= board.rep }), next > prev else { return 1 }
        return CGFloat(board.rep - prev) / CGFloat(next - prev)
    }

    private func chip<Content: View>(state: String, label: CheinCopy, @ViewBuilder content: () -> Content) -> some View {
        Button { open(state) } label: {
            HStack(spacing: 4) { content() }
                .padding(.horizontal, 10)
                .frame(minHeight: 32)
                .background(Color.black.opacity(0.55), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.85), lineWidth: 1.5))
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L19Press())
        .accessibilityLabel(Text(label.text(lang)))
    }
}

private struct L19MonoControls: View {
    let board: L19MonoBoard
    let list: () -> Void
    let locate: () -> Void
    let camera: () -> Void
    @Environment(\.cheinLang) private var lang

    private var near: L19MonoShop? { board.near }
    private var cameraLabel: CheinCopy {
        guard let near else { return CheinCopy(zh: "拍照", en: "Photo") }
        return near.mine
            ? CheinCopy(zh: "打开我的店 · \(near.name)", en: "Open my shop · \(near.name)")
            : CheinCopy(zh: "拍照打卡 · \(near.name) \(near.meters) m", en: "Photo check-in · \(near.name) \(near.meters) m")
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 10) {
                L19MapGlassButton(system: "magnifyingglass", label: L19ModeCopy.shopList, action: list)
                L19MapGlassButton(system: "location", label: L19ModeCopy.locate, action: locate)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(.trailing, CheinSpace.side)
            .padding(.bottom, 150)
            VStack(spacing: 6) {
                Button(action: camera) {
                    Image(systemName: "camera.fill")
                        .font(.chein(.title2, weight: .semibold))
                        .foregroundStyle(near == nil ? Color.white : Color.black)
                        .frame(width: 74, height: 74)
                        .background {
                            if near == nil {
                                Circle().fill(.ultraThinMaterial)
                                Circle().fill(Color.black.opacity(0.5))
                            } else {
                                Circle().fill(LinearGradient(colors: [L19ModeColor.goldSoft, L19ModeColor.gold], startPoint: .top, endPoint: .bottom))
                            }
                        }
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 3))
                        .shadow(color: (near == nil ? Color.black : L19ModeColor.gold).opacity(0.4), radius: 12, y: 4)
                }
                .buttonStyle(L19Press())
                .accessibilityLabel(Text(cameraLabel.text(lang)))
                Text(cameraLabel.text(lang))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.55), in: Capsule())
                    .accessibilityHidden(true)
            }
            .padding(.bottom, 24)
        }
    }
}

private struct L19MonoEmptyCard: View {
    let pick: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 8) {
            Text(L19ModeCopy.monoEmpty.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(L19ModeCopy.monoEmptyDetail.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
            CheinButton(L19ModeCopy.pickDistrictTitle.text(lang), action: pick)
                .padding(.top, 8)
        }
        .padding(20)
        .modifier(L19ModeSurface())
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, 24)
    }
}

// MARK: - Route map (nav states)

/// The nav sheet's map: MapKit, dark and flat, the walking route in nav blue, me as the blue puck, the destination pin.
struct L19ModeRouteMap: View {
    let from: CLLocationCoordinate2D
    let to: CLLocationCoordinate2D
    let phase: L19NavPhase

    private var route: [CLLocationCoordinate2D] {
        let mid = CLLocationCoordinate2D(latitude: from.latitude - (from.latitude - to.latitude) * 0.55, longitude: from.longitude + (to.longitude - from.longitude) * 0.25)
        return [from, mid, to].map(L19Geo.display)
    }

    private var puck: CLLocationCoordinate2D {
        if phase == .arrive { return L19Geo.display(to) }
        if phase == .reroute { return L19Geo.display(CLLocationCoordinate2D(latitude: from.latitude + 0.0003, longitude: from.longitude + 0.0004)) }
        return L19Geo.display(from)
    }

    var body: some View {
        L19ModeMap(center: CLLocationCoordinate2D(latitude: (from.latitude + to.latitude) / 2, longitude: (from.longitude + to.longitude) / 2), distance: 700) {
            MapPolyline(coordinates: route)
                .stroke(L19ModeColor.navBlue, style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
            Annotation("", coordinate: L19Geo.display(to), anchor: .bottom) {
                Image(systemName: "mappin.circle.fill")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(Color.white, CheinColor.destructive)
                    .accessibilityHidden(true)
            }
            .annotationTitles(.hidden)
            Annotation("", coordinate: puck, anchor: .center) {
                ZStack {
                    Circle().fill(L19ModeColor.navBlue.opacity(0.25)).frame(width: 44, height: 44)
                    Circle().fill(Color.white).frame(width: 24, height: 24)
                    Circle().fill(L19ModeColor.navBlue).frame(width: 16, height: 16)
                }
                .accessibilityLabel(Text("我的位置"))
            }
            .annotationTitles(.hidden)
        }
    }
}
