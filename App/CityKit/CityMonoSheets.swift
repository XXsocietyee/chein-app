import SwiftUI
import MapKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// Pop-ups and sheets of the City Monopoly game screen (mono11 goals, mono12 today/deeds, mono13 HUD pop-up and confirm,
// mono14 settings, mono15 search/my places/friends, mono16 invite). All opaque graphite, radius 36 to 40.

// MARK: - Confirm pop-up (centred, the map dims but never shrinks)

struct CityMonoModal: Identifiable {
    enum Tone { case plain, positive, negative }
    struct Row: Identifiable { let id = UUID(); let symbol: String; let label: String; let value: String; var tone: Tone = .plain }
    let id = UUID()
    let symbol: String
    let title: String
    var body: String = ""
    var rows: [Row] = []
    let ok: String
    let run: () -> Void
}

struct CityMonoModalView: View {
    let modal: CityMonoModal
    let onClose: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        VStack(spacing: 16) {
            Image(systemName: modal.symbol).font(.largeTitle).foregroundStyle(CYCityPalette.monoText)
                .frame(width: 72, height: 72).background(CYCityPalette.monoInner, in: Circle()).accessibilityHidden(true)
            Text(verbatim: modal.title).cyText(.sheetTitle).foregroundStyle(CYCityPalette.monoText).multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if !modal.body.isEmpty {
                Text(verbatim: modal.body).cyText(.body).foregroundStyle(CYCityPalette.monoTextSecondary).multilineTextAlignment(.center)
            }
            if !modal.rows.isEmpty {
                VStack(spacing: 0) {
                    ForEach(modal.rows) { row in
                        HStack(spacing: 12) {
                            Image(systemName: row.symbol).foregroundStyle(CYCityPalette.monoTextSecondary).frame(width: 24).accessibilityHidden(true)
                            Text(verbatim: row.label).cyText(.body).foregroundStyle(CYCityPalette.monoTextSecondary)
                            Spacer(minLength: 8)
                            Text(verbatim: row.value).cyText(.bodyMedium, monospacedDigit: true).foregroundStyle(tone(row.tone))
                        }
                        .frame(minHeight: 44)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 12)
                .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            VStack(spacing: 8) {
                CityMonoPill(title: modal.ok) { modal.run(); onClose() }
                CityMonoPill(title: copy("取消", "Cancel"), kind: .secondary, action: onClose)
            }
        }
        .padding(24)
        .frame(maxWidth: 360)
        .background(CityMonoGraphite(radius: 40))
        .padding(.horizontal, 16)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func tone(_ tone: CityMonoModal.Tone) -> Color {
        switch tone {
        case .plain: return CYCityPalette.monoText
        case .positive: return CYCityPalette.monoPositive
        case .negative: return CYCityPalette.monoNegative
        }
    }
}

// MARK: - The 'today' pop-up behind the HUD chip (mono13 hudPop + mono15 friends row)

enum CityMonoMenuItem { case today, goals, deeds, friends }

struct CityMonoTodayMenu: View {
    @ObservedObject var game: CityMonoGame
    let onPick: (CityMonoMenuItem) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let goal = game.goalNow
        VStack(spacing: 0) {
            row(.today, "figure.walk", copy("今日路线", "Today's route"), "\(game.todaySeen)/\(game.todayList().count)")
            row(.goals, "trophy", goal.title(chinese: copy.chinese), "\(min(goal.value, goal.target))/\(goal.target)")
            row(.deeds, "photo.on.rectangle", copy("地契册", "Deeds"), "\(game.local.deeds.count)")
            row(.friends, "person.2", copy("好友", "Friends"), "\(game.local.friends.count)", dot: !game.local.requests.isEmpty)
        }
        .padding(8)
        .frame(width: 280)
        .background(CityMonoGraphite(radius: 28))
        .accessibilityElement(children: .contain)
    }

    private func row(_ item: CityMonoMenuItem, _ symbol: String, _ title: String, _ value: String, dot: Bool = false) -> some View {
        Button { onPick(item) } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(CYCityPalette.monoText).frame(width: 26).accessibilityHidden(true)
                Text(verbatim: title).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText).lineLimit(2)
                if dot { Circle().fill(CYCityPalette.monoNegative).frame(width: 8, height: 8).accessibilityHidden(true) }
                Spacer(minLength: 8)
                Text(verbatim: value).cyText(.bodyMedium, monospacedDigit: true).foregroundStyle(CYCityPalette.monoTextSecondary)
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(CYCityPalette.monoTextSecondary).accessibilityHidden(true)
            }
            .padding(.horizontal, 12).frame(minHeight: 52).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Sheet routes

enum CityMonoSheet: Identifiable {
    case today, goals, deeds, places, friends, settings, search, intro, ledger
    case dwell(String)
    case challenge(String)
    /// The reviewed server flows (claim, challenge, shield, upgrade, property detail).
    case server(CitySheetRoute)

    var id: String {
        switch self {
        case .today: return "today"
        case .goals: return "goals"
        case .deeds: return "deeds"
        case .places: return "places"
        case .friends: return "friends"
        case .settings: return "settings"
        case .search: return "search"
        case .intro: return "intro"
        case .ledger: return "ledger"
        case .dwell(let id): return "dwell-" + id
        case .challenge(let id): return "challenge-" + id
        case .server(let route): return "server-" + route.id
        }
    }
}

/// Opaque graphite sheet chrome with a real grabber (plan §6.2).
extension View {
    func cityMonoSheetChrome(detents: Set<PresentationDetent> = [.medium, .large]) -> some View {
        self
            .presentationDetents(detents)
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(38)
            .presentationBackground { CityMonoGraphite(radius: 38).ignoresSafeArea() }
            .environment(\.colorScheme, .dark)
    }
}

/// Floating card that hugs its content (owner rule 12-05: a pop-up is as tall as what it shows). Same measure-then-detent
/// pattern as `CYSheet`'s hug mode; content taller than the screen scrolls inside the system's largest height.
private struct CityMonoFittedSheetChrome: ViewModifier {
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        ScrollView {
            content
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .cityMonoSheetChrome(detents: height > 0 ? [.height(height)] : [.medium])
    }
}

extension View {
    func cityMonoFittedSheetChrome() -> some View { modifier(CityMonoFittedSheetChrome()) }
}

/// 收租明细 on the game screen: the N28 ledger's data in the game's graphite style, sized to its rows.
struct CityMonoLedgerSheet: View {
    @ObservedObject var store: CityBoardStore
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let events = store.revenue?.events ?? []
        VStack(alignment: .leading, spacing: 16) {
            CityMonoSheetHead(title: copy("收租明细", "Rent ledger"))
            HStack(spacing: 0) {
                total(store.revenue?.todayPending, copy("今天待入账", "Pending today"))
                total(store.revenue?.todayAvailable, copy("今天已入账", "Settled today"))
                total(store.revenue?.threshold, copy("每日上限", "Daily threshold"))
            }
            .padding(.vertical, 16)
            .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            VStack(spacing: 0) {
                if events.isEmpty {
                    Text(verbatim: copy("今天还没有人来你的地盘打卡。", "Nobody has checked in at your places today."))
                        .cyText(.body).foregroundStyle(CYCityPalette.monoTextSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
                }
                ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                    if index > 0 { Divider().overlay(CYDS.Tone.onMedia.opacity(0.08)).padding(.leading, 70) }
                    row(event, copy: copy)
                }
            }
            .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            Text(verbatim: copy("租金实时记为待入账，每天 03:00 核对后可以使用。", "Rent shows as pending at once and becomes usable after the 03:00 check."))
                .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
        }
        .padding(20)
        .task { await store.loadRevenue() }
        .accessibilityIdentifier("city.mono.ledger")
    }

    private func total(_ value: Int64?, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value.map { "\($0)" } ?? PageTemplateVoiceOver.dash).cyText(.dataXL).foregroundStyle(CYCityPalette.monoText)
            Text(verbatim: label).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func row(_ event: CityYieldEvent, copy: CityCopy) -> some View {
        let place = store.place(id: event.propertyId)
        return HStack(spacing: 12) {
            CityDeedPhoto(url: place?.photoURL, corner: 10).frame(width: 44, height: 44)
                .overlay(alignment: .leading) { Rectangle().fill(CityTokens.district(place?.districtIndex ?? 0)).frame(width: 3) }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: place.map { copy.title($0) } ?? copy("我的地盘", "My place")).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText)
                Text(verbatim: [event.visitorMasked, event.createdAt.map { copy.clock($0.date) }].compactMap { $0 }.joined(separator: " · "))
                    .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(verbatim: "+\(event.granted)").cyText(.numericBody).foregroundStyle(CYCityPalette.monoText)
                Text(verbatim: stateLabel(event.yieldState, copy: copy)).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func stateLabel(_ state: CityYieldState?, copy: CityCopy) -> String {
        switch state {
        case .pending: return copy("待入账", "Pending")
        case .available: return copy("已入账", "Settled")
        case .void: return copy("已作废", "Voided")
        case nil: return "—"
        }
    }
}

/// Sheet head: small caption, big title, a prize line (`gg-head`).
struct CityMonoSheetHead: View {
    var caption: String? = nil
    let title: String
    var prizeSymbol: String? = nil
    var prize: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let caption { Text(verbatim: caption).cyText(.meta).foregroundStyle(CYCityPalette.monoTextSecondary) }
            Text(verbatim: title).cyText(.pageTitle).foregroundStyle(CYCityPalette.monoText).accessibilityAddTraits(.isHeader)
            if let prize {
                HStack(spacing: 8) {
                    if let prizeSymbol { Image(systemName: prizeSymbol).foregroundStyle(CYCityPalette.monoGold).accessibilityHidden(true) }
                    Text(verbatim: prize).cyText(.label).foregroundStyle(CYCityPalette.monoText)
                }
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Section title (`gsect`): bold left, secondary right.
struct CityMonoSection: View {
    let title: String
    var detail: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(verbatim: title).cyText(.sectionTitle).foregroundStyle(CYCityPalette.monoText).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let detail { Text(verbatim: detail).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).multilineTextAlignment(.trailing) }
        }
        .padding(.top, 8)
    }
}

/// A progress bar (`gg-bar`).
struct CityMonoBar: View {
    let progress: Double
    var height: CGFloat = 6
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(CYCityPalette.monoSecondary)
                Capsule().fill(CYCityPalette.monoText).frame(width: proxy.size.width * min(max(progress, 0), 1))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Row with a photo thumb (`td-row`, `vs-row`).
struct CityMonoShopRow: View {
    let shop: CityMonoShop
    @ObservedObject var game: CityMonoGame
    let subtitle: String
    var trailing: String? = nil
    var done = false
    let action: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                CityMonoPhoto(shop: shop, deedFile: game.local.deeds[shop.id]?.file)
                    .frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: shop.place.title ?? CityCopy(locale: locale)("城市地产", "City place")).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText).lineLimit(2)
                    HStack(spacing: 5) {
                        CityMonoTypeDot(shop: shop, size: 7)
                        Text(verbatim: subtitle).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).lineLimit(2)
                    }
                }
                Spacer(minLength: 8)
                if let trailing {
                    Text(verbatim: trailing).cyText(.label, weight: .bold).foregroundStyle(done ? Color.black : CYCityPalette.monoText)
                        .frame(minWidth: 36, minHeight: 36).background(done ? CYCityPalette.monoText : CYCityPalette.monoSecondary, in: Circle())
                } else {
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(CYCityPalette.monoTextSecondary).accessibilityHidden(true)
                }
            }
            .padding(12)
            .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(QuestifyCardButtonStyle())
    }
}

/// Player row with an add-friend button (`frPill`).
struct CityMonoPlayerRow: View {
    let name: String
    let subtitle: String
    @ObservedObject var game: CityMonoGame
    var request = false
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        HStack(spacing: 12) {
            Text(verbatim: String(name.prefix(1))).cyText(.bodyMedium, weight: .bold).foregroundStyle(CYCityPalette.monoText)
                .frame(width: 40, height: 40).background(CYCityPalette.monoOther, in: Circle()).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: name).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText)
                Text(verbatim: subtitle).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).lineLimit(2)
            }
            Spacer(minLength: 8)
            if request {
                small(copy("接受", "Accept"), primary: true) { game.acceptFriend(name) }
                small(copy("忽略", "Ignore"), primary: false) { game.ignoreFriend(name) }
            } else if game.isFriend(name) {
                Label { Text(verbatim: copy("好友", "Friend")) } icon: { Image(systemName: "checkmark") }
                    .cyText(.caption, weight: .semibold).foregroundStyle(CYCityPalette.monoTextSecondary)
            } else if game.requested(name) {
                Text(verbatim: copy("已申请", "Requested")).cyText(.caption, weight: .semibold).foregroundStyle(CYCityPalette.monoTextSecondary)
            } else {
                small(copy("加好友", "Add friend"), primary: false, symbol: "person.badge.plus") { game.addFriend(name) }
            }
        }
        .padding(12)
        .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func small(_ title: String, primary: Bool, symbol: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
                Text(verbatim: title)
            }
            .cyText(.caption, weight: .semibold)
            .foregroundStyle(primary ? Color.black : CYCityPalette.monoText)
            .padding(.horizontal, 12).frame(minHeight: 32)
            .background(primary ? CYCityPalette.monoText : CYCityPalette.monoSecondary, in: Capsule())
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 今日路线 (mono12 todaySheet)

struct CityMonoTodaySheet: View {
    @ObservedObject var game: CityMonoGame
    let onGo: (String) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let list = game.todayList()
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CityMonoSheetHead(caption: copy("今日路线", "Today's route"), title: copy("\(game.todaySeen) / \(list.count) 家", "\(game.todaySeen) / \(list.count) shops"),
                                  prizeSymbol: "gift.fill", prize: copy("三家都走到：今天多抽 1 张机会卡", "Reach all three: one extra chance card today"))
                VStack(spacing: 8) {
                    ForEach(list) { shop in
                        let seen = game.todaySeen(shop)
                        CityMonoShopRow(shop: shop, game: game, subtitle: "\(shop.typeName(chinese: copy.chinese)) · \(kind(shop, copy)) · \(game.distanceText(shop))",
                                        trailing: seen ? "✓" : copy("去", "Go"), done: seen) { onGo(shop.id) }
                    }
                }
                Text(verbatim: copy("每天早上换三家，都在走路能到的范围里", "Three new shops every morning, all within walking distance"))
                    .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).frame(maxWidth: .infinity)
            }
            .padding(20)
        }
    }

    private func kind(_ shop: CityMonoShop, _ copy: CityCopy) -> String {
        switch shop.owner {
        case .me: return copy("回自己的店看看", "Visit your own shop")
        case .none: return copy("去一家空店打卡", "Check in at an empty shop")
        case .player(let name): return copy("去\(name)的店打卡", "Check in at \(name)'s shop")
        }
    }
}

// MARK: - 本季目标 (mono11 goalsSheet)

struct CityMonoGoalsSheet: View {
    @ObservedObject var game: CityMonoGame
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let day = game.seasonDay
        let left = day.map { CityMonoRules.seasonDays - $0 }
        let next = game.repNext()
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CityMonoSheetHead(caption: copy("本赛季 · 第 \(CityMonoRules.dash(day))/\(CityMonoRules.seasonDays) 天", "This season · day \(CityMonoRules.dash(day))/\(CityMonoRules.seasonDays)"),
                                  title: copy("还剩 \(CityMonoRules.dash(left)) 天", "\(CityMonoRules.dash(left)) days left"),
                                  prizeSymbol: "trophy.fill", prize: copy("三个目标都完成：街区之王称号 + ✦500 城币", "All three goals: the King of the Block title + ✦500 coins"))
                VStack(spacing: 8) {
                    ForEach(game.goals) { goal in
                        HStack(spacing: 12) {
                            Image(systemName: goal.symbol).font(.title3).foregroundStyle(CYCityPalette.monoText).frame(width: 34).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(verbatim: goal.title(chinese: copy.chinese)).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText)
                                CityMonoBar(progress: Double(min(goal.value, goal.target)) / Double(goal.target))
                            }
                            Text(verbatim: goal.done ? "✓" : "\(min(goal.value, goal.target))/\(goal.target)").cyText(.bodyMedium, monospacedDigit: true)
                                .foregroundStyle(CYCityPalette.monoText)
                        }
                        .padding(12)
                        .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .accessibilityElement(children: .combine)
                    }
                }
                CityMonoSection(title: copy("同类店集齐", "Colour sets"), detail: copy("同一街区同类店全归你 → 每家租金 ×2", "Own every shop of a type in a district → rent ×2 each"))
                VStack(spacing: 8) {
                    ForEach(Array(game.sets.prefix(4))) { set in
                        HStack(spacing: 8) {
                            Circle().fill(set.type.color).frame(width: 9, height: 9).accessibilityHidden(true)
                            Text(verbatim: "\(set.shops.first.map { game.area($0) } ?? set.districtName) · \(set.type.name(chinese: copy.chinese))")
                                .cyText(.label).foregroundStyle(CYCityPalette.monoText)
                            Spacer(minLength: 8)
                            HStack(spacing: 3) {
                                ForEach(set.shops) { member in
                                    Circle().fill(member.owner == .me ? set.type.color : member.owner == .none ? Color.clear : CYCityPalette.monoOther)
                                        .overlay(Circle().strokeBorder(set.type.color, lineWidth: 1.5)).frame(width: 9, height: 9)
                                }
                            }
                            .accessibilityHidden(true)
                            Text(verbatim: "\(set.mine)/\(set.shops.count)").cyText(.label, weight: .bold, monospacedDigit: true).foregroundStyle(CYCityPalette.monoText)
                        }
                        .padding(12)
                        .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    if game.sets.isEmpty {
                        Text(verbatim: "—").cyText(.body).foregroundStyle(CYCityPalette.monoTextSecondary)
                    }
                }
                CityMonoSection(title: copy("声望 Lv\(game.repLevel)", "Reputation Lv\(game.repLevel)"),
                                detail: next.left > 0 ? copy("再 \(next.left) 声望 → \(next.unlock)", "\(next.left) more → \(next.unlock)") : copy("已满级", "Max level"))
                CityMonoBar(progress: next.progress, height: 10)
            }
            .padding(20)
        }
    }
}

// MARK: - 地契册 (mono12 deedsSheet)

struct CityMonoDeedView: View {
    let shop: CityMonoShop
    let deed: CityMonoLocal.Deed
    let area: String
    var big = false
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Circle().fill(shop.ink).frame(width: 7, height: 7).accessibilityHidden(true)
                Text(verbatim: shop.typeName(chinese: copy.chinese))
                Spacer(minLength: 4)
                Text(verbatim: area)
            }
            .cyText(.caption, weight: .semibold)
            .foregroundStyle(shop.ink)
            .padding(.horizontal, 10).frame(height: big ? 30 : 24)
            .background(shop.tint)
            CityMonoPhoto(shop: shop, deedFile: deed.file).frame(height: big ? 220 : 110)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: shop.place.title ?? copy("城市地产", "City place")).cyText(big ? .cardTitle : .label, weight: .semibold).foregroundStyle(CYCityPalette.monoText).lineLimit(2)
                Text(verbatim: copy("第 \(deed.count) 次到访 · 赛季第 \(CityMonoRules.dash(deed.seasonDay)) 天", "Visit \(deed.count) · season day \(CityMonoRules.dash(deed.seasonDay))"))
                    .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
            }
            .padding(10).frame(maxWidth: .infinity, alignment: .leading)
            .background(CYCityPalette.monoInner)
        }
        .clipShape(RoundedRectangle(cornerRadius: big ? 24 : 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct CityMonoDeedsSheet: View {
    @ObservedObject var game: CityMonoGame
    let onGo: (String) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let all = game.shops.filter { !$0.isChance }
        let districts = Dictionary(grouping: all, by: \.districtKey).sorted { $0.key < $1.key }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CityMonoSheetHead(caption: copy("地契册", "Deeds"), title: copy("\(game.local.deeds.count) / \(all.count) 张", "\(game.local.deeds.count) / \(all.count)"),
                                  prizeSymbol: "camera.fill", prize: copy("每次拍照打卡，你拍的那张照片就是这家店的地契", "Every photo check-in: your photo becomes that shop's deed"))
                ForEach(districts, id: \.key) { entry in
                    let shops = entry.value.sorted { (game.local.deeds[$0.id] != nil ? 0 : 1) < (game.local.deeds[$1.id] != nil ? 0 : 1) }
                    let got = shops.filter { game.local.deeds[$0.id] != nil }.count
                    CityMonoSection(title: shops.first.map { game.districtName($0) } ?? "—", detail: "\(got)/\(shops.count)")
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(shops) { shop in
                            Button { onGo(shop.id) } label: {
                                if let deed = game.local.deeds[shop.id] {
                                    CityMonoDeedView(shop: shop, deed: deed, area: game.area(shop))
                                } else {
                                    VStack(alignment: .leading, spacing: 4) {
                                        CityMonoTypeDot(shop: shop)
                                        Text(verbatim: shop.place.title ?? copy("城市地产", "City place")).cyText(.label, weight: .semibold).foregroundStyle(CYCityPalette.monoText).lineLimit(2)
                                        Text(verbatim: copy("\(shop.typeName(chinese: true)) · 还没来过", "\(shop.typeName(chinese: false)) · not visited yet"))
                                            .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
                                    }
                                    .padding(12).frame(maxWidth: .infinity, minHeight: 150, alignment: .bottomLeading)
                                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(shop.tint.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                                }
                            }
                            .buttonStyle(QuestifyCardButtonStyle())
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}

// MARK: - 我的地盘 (mono15 assetsSheet): who left their mark, then my shops

struct CityMonoPlacesSheet: View {
    @ObservedObject var game: CityMonoGame
    let onGo: (String) -> Void
    let onFriends: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let mine = game.mine
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(verbatim: copy("我的地盘", "My places")).cyText(.pageTitle).foregroundStyle(CYCityPalette.monoText).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button(action: onFriends) {
                        HStack(spacing: 4) {
                            Image(systemName: "person.2").accessibilityHidden(true)
                            Text(verbatim: copy("好友 \(game.local.friends.count)", "Friends \(game.local.friends.count)"))
                            if !game.local.requests.isEmpty { Circle().fill(CYCityPalette.monoNegative).frame(width: 7, height: 7).accessibilityHidden(true) }
                        }
                        .cyText(.caption, weight: .semibold).foregroundStyle(CYCityPalette.monoText)
                        .padding(.horizontal, 12).frame(minHeight: 32).background(CYCityPalette.monoSecondary, in: Capsule())
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                HStack(spacing: 8) {
                    stat(game.store.points?.pending.map { "+\($0)" } ?? "—", copy("待收租金", "Rent waiting"), gold: true)
                    stat("\(mine.count)/\(CityMonoRules.shopCap)", copy("我的店", "My shops"))
                    stat("Lv\(game.repLevel)", copy("声望", "Reputation"))
                }
                CityMonoSection(title: copy("谁来过", "Who came by"), detail: copy("在你店里打卡、留言的人", "People who checked in or left a note"))
                if game.local.visitors.isEmpty {
                    Text(verbatim: copy("还没有人来过 · 有人打卡后会出现在这里", "Nobody yet · visitors appear here after they check in"))
                        .cyText(.body).foregroundStyle(CYCityPalette.monoTextSecondary).frame(maxWidth: .infinity).padding(.vertical, 12)
                } else {
                    VStack(spacing: 8) {
                        ForEach(game.local.visitors.prefix(8)) { visit in
                            CityMonoPlayerRow(name: visit.who, subtitle: copy("在 \(visit.shopName) \(visit.what) · \(CityCopy(locale: locale).clock(visit.at))",
                                                                              "\(visit.what) at \(visit.shopName) · \(CityCopy(locale: locale).clock(visit.at))"), game: game)
                        }
                    }
                }
                CityMonoSection(title: copy("我的店", "My shops"), detail: copy("还能圈 \(max(0, CityMonoRules.shopCap - mine.count)) 家", "\(max(0, CityMonoRules.shopCap - mine.count)) more to claim"))
                VStack(spacing: 8) {
                    ForEach(mine) { shop in
                        let days = game.daysLeft(shop).map(String.init) ?? "—"
                        CityMonoShopRow(shop: shop, game: game,
                                        subtitle: "\(shop.typeName(chinese: copy.chinese)) · " + (shop.weathered ? copy("\(days) 天后褪色", "fades in \(days) d") : copy("\(days) 天内回来", "back within \(days) d"))) { onGo(shop.id) }
                    }
                }
            }
            .padding(20)
        }
    }

    private func stat(_ value: String, _ label: String, gold: Bool = false) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value).cyText(.numericTitle).foregroundStyle(gold ? CYCityPalette.monoGold : CYCityPalette.monoText)
            Text(verbatim: label).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 好友 (mono15 friendsSheet)

struct CityMonoFriendsSheet: View {
    @ObservedObject var game: CityMonoGame
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let others = game.players.filter { !game.isFriend($0) && !game.local.requests.contains($0) }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CityMonoSheetHead(title: copy("好友", "Friends"))
                if !game.local.requests.isEmpty {
                    CityMonoSection(title: copy("好友申请", "Friend requests"))
                    ForEach(game.local.requests, id: \.self) { name in
                        CityMonoPlayerRow(name: name, subtitle: copy("\(game.shopsOf(name)) 家店 · 想加你为好友", "\(game.shopsOf(name)) shops · wants to be friends"), game: game, request: true)
                    }
                }
                CityMonoSection(title: copy("我的好友", "My friends"), detail: copy("\(game.local.friends.count) 人", "\(game.local.friends.count)"))
                if game.local.friends.isEmpty {
                    Text(verbatim: copy("还没有好友", "No friends yet")).cyText(.body).foregroundStyle(CYCityPalette.monoTextSecondary)
                } else {
                    ForEach(game.local.friends, id: \.self) { name in
                        let first = game.shops.first { $0.owner.playerName == name }
                        let place = first?.name ?? ""
                        CityMonoPlayerRow(name: name, subtitle: first == nil ? copy("还没有店", "No shops yet") : copy("最近在 \(place)", "Lately at \(place)"), game: game)
                    }
                }
                if !others.isEmpty {
                    CityMonoSection(title: copy("附近的玩家", "Players nearby"))
                    ForEach(others, id: \.self) { name in
                        CityMonoPlayerRow(name: name, subtitle: copy("\(game.shopsOf(name)) 家店", "\(game.shopsOf(name)) shops"), game: game)
                    }
                }
                Text(verbatim: copy("好友之间能在地图上看到彼此（对方没有隐身时）", "Friends see each other on the map (unless hidden)"))
                    .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).frame(maxWidth: .infinity)
            }
            .padding(20)
        }
    }
}

// MARK: - 设置 (mono14 settingsSheet)

struct CityMonoSettingsSheet: View {
    @ObservedObject var game: CityMonoGame
    let onIntro: () -> Void
    let onCoach: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let show = game.local.showStatus
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                CityMonoSheetHead(title: copy("设置", "Settings"))
                CityMonoSection(title: copy("隐私", "Privacy"))
                Toggle(isOn: Binding(get: { game.local.showStatus }, set: { game.setShowStatus($0) })) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: copy("在地图上显示我的状态", "Show my status on the map")).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText)
                        Text(verbatim: show ? copy("别的玩家能看到你现在的位置，和你刚去过哪家店", "Other players can see where you are and which shop you just visited")
                                            : copy("已隐身：别人看不到你的位置和刚去过的店。你的店仍会显示店主是你", "Hidden: others can't see your position or recent shop. Your shops still show you as owner"))
                            .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
                    }
                }
                .tint(CYCityPalette.monoPositive)
                .padding(14)
                .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .accessibilityIdentifier("city.mono.settings.show")
                CityMonoSection(title: copy("帮助", "Help"))
                VStack(spacing: 0) {
                    nav("doc.text", copy("玩法介绍", "How to play"), action: onIntro)
                    Divider().overlay(CYDS.Tone.onMedia.opacity(0.08))
                    nav("figure.walk", copy("重新走一遍新手引导", "Replay the guided first check-in"), action: onCoach)
                }
                .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                Text(verbatim: copy("城市大富翁只在城瘾 App 里提供", "City Monopoly is only in the Chein app"))
                    .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).frame(maxWidth: .infinity)
            }
            .padding(20)
        }
    }

    private func nav(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).foregroundStyle(CYCityPalette.monoText).frame(width: 24).accessibilityHidden(true)
                Text(verbatim: title).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(CYCityPalette.monoTextSecondary).accessibilityHidden(true)
            }
            .padding(.horizontal, 14).frame(minHeight: 52).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 搜索 (mono15): a bottom sheet with the system search field, scope pills, distance + walking time

struct CityMonoSearchSheet: View {
    enum Scope: String, CaseIterable { case all, mine, free, friends }
    @ObservedObject var game: CityMonoGame
    let onPick: (String) -> Void
    @State private var query = ""
    @State private var scope: Scope = .all
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let copy = CityCopy(locale: locale)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        ForEach(Scope.allCases, id: \.self) { item in
                            Button { CYHaptics.selection.play(); scope = item } label: {
                                Text(verbatim: title(item, copy)).cyText(.label, weight: .semibold)
                                    .foregroundStyle(scope == item ? Color.black : CYCityPalette.monoText)
                                    .padding(.horizontal, 14).frame(minHeight: 34)
                                    .background(scope == item ? CYCityPalette.monoText : CYCityPalette.monoSecondary, in: Capsule())
                                    .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(scope == item ? [.isSelected] : [])
                        }
                    }
                    let people = playerHits
                    if !people.isEmpty {
                        Text(verbatim: copy("玩家", "Players")).cyText(.meta).foregroundStyle(CYCityPalette.monoTextSecondary)
                        ForEach(people, id: \.self) { name in
                            CityMonoPlayerRow(name: name, subtitle: copy("\(game.shopsOf(name)) 家店", "\(game.shopsOf(name)) shops"), game: game)
                        }
                    }
                    let shops = shopHits
                    if !shops.isEmpty {
                        Text(verbatim: query.isEmpty ? copy("附近", "Nearby") : copy("店", "Shops")).cyText(.meta).foregroundStyle(CYCityPalette.monoTextSecondary)
                        VStack(spacing: 0) {
                            ForEach(shops) { shop in row(shop, copy) }
                        }
                        .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    } else if people.isEmpty {
                        Text(verbatim: copy("没有找到「\(query)」\n试试店名、街区、类型或玩家", "Nothing for \"\(query)\"\nTry a shop, district, type or player"))
                            .cyText(.body).foregroundStyle(CYCityPalette.monoTextSecondary).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity).padding(.vertical, 24)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(verbatim: copy("店名、街区或玩家", "Shop, district or player")))
            .navigationTitle(Text(verbatim: copy("搜索", "Search")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Text(verbatim: copy("取消", "Cancel")) }
                }
            }
        }
    }

    private func title(_ scope: Scope, _ copy: CityCopy) -> String {
        switch scope {
        case .all: return copy("全部", "All")
        case .mine: return copy("我的", "Mine")
        case .free: return copy("空店", "Empty")
        case .friends: return copy("好友的", "Friends'")
        }
    }

    private var needle: String { query.trimmingCharacters(in: .whitespaces).lowercased() }

    private var shopHits: [CityMonoShop] {
        let q = needle
        return game.shops.filter { shop in
            let fields = [shop.place.title ?? "", game.districtName(shop), shop.owner.playerName ?? "", shop.typeName(chinese: true), shop.typeName(chinese: false)]
            let hit = q.isEmpty || fields.contains { $0.lowercased().contains(q) }
            let inScope: Bool
            switch scope {
            case .all: inScope = true
            case .mine: inScope = shop.owner == .me
            case .free: inScope = shop.owner == .none && !shop.isChance
            case .friends: inScope = shop.owner.playerName.map { game.isFriend($0) } ?? false
            }
            return hit && inScope
        }
        .sorted { (game.distance($0) ?? .infinity) < (game.distance($1) ?? .infinity) }
        .prefix(12).map { $0 }
    }

    private var playerHits: [String] {
        let q = needle
        guard !q.isEmpty else { return [] }
        return game.players.filter { $0.lowercased().contains(q) }
    }

    private func row(_ shop: CityMonoShop, _ copy: CityCopy) -> some View {
        let owner: String
        if shop.isChance { owner = copy("每天能抽卡", "Daily card") } else {
            switch shop.owner {
            case .none: owner = copy("空店", "Empty")
            case .me: owner = copy("我的店", "My shop")
            case .player(let name): owner = copy("\(name)的店", "\(name)'s shop")
            }
        }
        let metres = game.distance(shop)
        return Button { onPick(shop.id) } label: {
            HStack(spacing: 12) {
                Image(systemName: "mappin").font(.body.weight(.bold)).foregroundStyle(shop.ink)
                    .frame(width: 34, height: 34).background(shop.tint, in: Circle()).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: shop.place.title ?? copy("城市地产", "City place")).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText).lineLimit(1)
                    Text(verbatim: "\(shop.typeName(chinese: copy.chinese)) · \(owner)").cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: metres.map(CityMonoRules.distanceText) ?? "—").cyText(.label, weight: .semibold, monospacedDigit: true).foregroundStyle(CYCityPalette.monoText)
                    Text(verbatim: copy("步行 \(CityMonoRules.dash(metres.map(CityMonoRules.walkMinutes))) 分钟", "\(CityMonoRules.dash(metres.map(CityMonoRules.walkMinutes))) min walk"))
                        .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
                }
            }
            .padding(.horizontal, 12).frame(minHeight: 60).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 玩法介绍 (mono11 INTRO, kept in settings)

struct CityMonoIntroSheet: View {
    let onDone: () -> Void
    @State private var index = 0
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let slides: [(String, String, String)] = [
            ("camera.fill", copy("到别人的店拍照打卡", "Check in at other people's shops"), copy("走到 40 m 内拍一张照。付一点租金给店主，你拿声望，还能看 TA 的留言墙。", "Walk within 40 m and take a photo. Pay the owner a little rent, earn reputation and read their wall.")),
            ("flag.fill", copy("把空店圈下来", "Claim empty shops"), copy("无人持有的店：先免费打卡，再在门口待 60 秒，它就是你的。", "An unclaimed shop: check in for free, stay 60 s at the door, and it's yours.")),
            ("dollarsign.circle.fill", copy("等别人来交租", "Collect rent"), copy("别人来你的店打卡，你就收租。15 天内回来一次才能保住；有人来抢，赶过去掷骰防守。", "When others check in at your shop you collect rent. Come back within 15 days to keep it; when someone attacks, hurry over and roll to defend.")),
            ("trophy.fill", copy("集齐同类店，租金翻倍", "Complete a set, double the rent"), copy("同一街区的同类店全归你，每家租金 ×2。本季目标：拥有 5 家店。", "Own every shop of one type in a district and each earns ×2. Season goal: own 5 shops."))]
        let slide = slides[index]
        VStack(spacing: 20) {
            HStack { Spacer(); Button { onDone() } label: { Text(verbatim: copy("跳过", "Skip")).cyText(.label).foregroundStyle(CYCityPalette.monoTextSecondary).frame(minWidth: 44, minHeight: 44) }.buttonStyle(.plain) }
            Spacer()
            Image(systemName: slide.0).font(.system(.largeTitle, design: .rounded)).imageScale(.large).foregroundStyle(CYCityPalette.monoText)
                .frame(width: 140, height: 140).background(CYCityPalette.monoInner, in: Circle()).accessibilityHidden(true)
            Text(verbatim: slide.1).cyText(.pageTitle).foregroundStyle(CYCityPalette.monoText).multilineTextAlignment(.center)
            Text(verbatim: slide.2).cyText(.body).foregroundStyle(CYCityPalette.monoTextSecondary).multilineTextAlignment(.center)
            Spacer()
            HStack(spacing: 6) {
                ForEach(0..<slides.count, id: \.self) { i in
                    Capsule().fill(i == index ? CYCityPalette.monoText : CYCityPalette.monoSecondary).frame(width: i == index ? 18 : 6, height: 6)
                }
            }
            .accessibilityHidden(true)
            CityMonoPill(title: index == slides.count - 1 ? copy("开始玩", "Start playing") : copy("下一步", "Next")) {
                CYHaptics.impactLight.play()
                if index == slides.count - 1 { onDone() } else { CYMotion.animate(.smooth, reduceMotion: reduceMotion) { index += 1 } }
            }
        }
        .padding(24)
        .id(index)
    }
}

// MARK: - 圈下 dwell (base `dwellSheet2`): 60 s at the door before the claim

struct CityMonoDwellSheet: View {
    let shop: CityMonoShop
    @ObservedObject var game: CityMonoGame
    let onNext: () -> Void
    let onCancel: () -> Void
    @State private var held: Double = 0
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let need = Double(CityMonoRules.claimDwellSeconds)
        let here = game.inRange(shop)
        let done = held >= need
        VStack(spacing: 20) {
            Text(verbatim: copy("圈下 \(shop.name)", "Claim \(shop.name)")).cyText(.sheetTitle).foregroundStyle(CYCityPalette.monoText)
                .accessibilityAddTraits(.isHeader)
            ZStack {
                Circle().stroke(CYCityPalette.monoInner, lineWidth: 10)
                Circle().trim(from: 0, to: min(held / need, 1))
                    .stroke(here ? CYCityPalette.monoPositive : CYCityPalette.monoNegative, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .cyMotion(.smooth, value: held)
                VStack(spacing: 2) {
                    Text(verbatim: "\(max(0, Int((need - held).rounded(.up))))s").cyText(.dataXL, monospacedDigit: true).foregroundStyle(CYCityPalette.monoText)
                    Text(verbatim: here ? copy("原地停留", "Stay here") : copy("回到店门口", "Back to the door")).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
                }
            }
            .frame(width: 140, height: 140)
            .accessibilityElement(children: .combine)
            HStack(spacing: 8) {
                fact(game.distanceText(shop), copy("需要 40 m 内", "Within 40 m"))
                fact("✦\(CityMonoRules.claimPrice(shop.type))", copy("占领价", "Claim price"))
                fact("24h", copy("保护", "Protected"))
            }
            CityMonoPill(title: copy("拍一张，圈下它", "Take a photo, claim it"), systemImage: "camera.fill", enabled: done && here, action: onNext)
            Text(verbatim: copy("确认前不扣城币", "No coins are taken before you confirm")).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
        }
        .padding(24)
        .task {
            while !Task.isCancelled && held < need {
                try? await Task.sleep(for: .seconds(1))
                if game.inRange(shop) { held += 1 }
            }
        }
    }

    private func fact(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value).cyText(.numericBody).foregroundStyle(CYCityPalette.monoText)
            Text(verbatim: label).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 挑战 with 加注 ×2 (base `challengeSheet2` + the raise layer)

struct CityMonoChallengeSheet: View {
    let shop: CityMonoShop
    @ObservedObject var game: CityMonoGame
    let onStart: (_ raise: Bool) -> Void
    @State private var raise = false
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let need = game.need(shop)
        let fee = CityMonoRules.challengeFee(shop.type, level: shop.level) * (raise ? CityMonoRules.raiseFactor : 1)
        ScrollView {
            VStack(spacing: 16) {
                Text(verbatim: copy("挑战 \(shop.name)", "Challenge \(shop.name)")).cyText(.sheetTitle).foregroundStyle(CYCityPalette.monoText)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 4) {
                    Text(verbatim: copy("需要掷出 ≥ \(need)", "Roll \(need) or more")).cyText(.numericTitle).foregroundStyle(CYCityPalette.monoText)
                    Text(verbatim: copy("\(21 - need) 个面能赢 · \(CityMonoRules.winPercent(need: need))%", "\(21 - need) winning faces · \(CityMonoRules.winPercent(need: need))%"))
                        .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 10), spacing: 4) {
                    ForEach(1...20, id: \.self) { face in
                        RoundedRectangle(cornerRadius: 4, style: .continuous).fill(face >= need ? CYCityPalette.monoText : CYCityPalette.monoInner).frame(height: 14)
                    }
                }
                .accessibilityHidden(true)
                HStack(spacing: 8) {
                    fact("✦\(fee)", copy("挑战费", "Fee"))
                    fact(game.repLevel >= 3 ? "+1" : "+0", copy("声望加成", "Reputation bonus"))
                }
                Toggle(isOn: $raise) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: copy("加注 ×2", "Raise ×2")).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText)
                        Text(verbatim: copy("输了多付一倍挑战费 · 赢了多升一级", "Lose: pay double · Win: one extra level")).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
                    }
                }
                .tint(CYCityPalette.monoPositive)
                .padding(14)
                .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .cyHaptic(.selection, trigger: raise)
                CityMonoPill(title: copy("开始挑战 · ✦\(fee)", "Start · ✦\(fee)")) { onStart(raise) }
                Text(verbatim: copy("掷出 20 必赢，1 必输 · 输了不退，店获得 12 小时保护", "20 always wins, 1 always loses · no refund; the shop gets 12 h protection"))
                    .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).multilineTextAlignment(.center)
            }
            .padding(24)
        }
    }

    private func fact(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value).cyText(.numericBody).foregroundStyle(CYCityPalette.monoText)
            Text(verbatim: label).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 邀请好友 (mono16): a row that expands into a card with a mini map

struct CityMonoInviteCard: View {
    let shop: CityMonoShop
    @ObservedObject var game: CityMonoGame
    let onFriends: () -> Void
    let onEnd: () -> Void
    @State private var open = true
    @State private var pick: Set<String> = []
    @State private var sending = false
    @State private var sent = false
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale

    var body: some View {
        let copy = CityCopy(locale: locale)
        let name = shop.place.title ?? copy("城市地产", "City place")
        VStack(spacing: 0) {
            Button {
                CYHaptics.selection.play()
                CYMotion.animate(.smooth, reduceMotion: reduceMotion) { open.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "mappin").font(.body.weight(.bold)).foregroundStyle(shop.ink)
                        .frame(width: 36, height: 36).background(shop.tint, in: Circle()).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: copy("邀请好友来 \(name)", "Invite friends to \(name)")).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText).lineLimit(1)
                        Text(verbatim: sent ? copy("等好友回复", "Waiting for replies") : copy("选好友，发出邀请", "Pick friends and send"))
                            .cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(CYCityPalette.monoTextSecondary)
                        .rotationEffect(.degrees(open ? 90 : 0)).accessibilityHidden(true)
                }
                .padding(14).frame(minHeight: 64).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(Text(verbatim: open ? copy("已展开", "Expanded") : copy("已收起", "Collapsed")))
            if open {
                VStack(alignment: .leading, spacing: 12) {
                    Map(initialPosition: .region(MKCoordinateRegion(center: shop.coordinate, latitudinalMeters: 700, longitudinalMeters: 700)),
                        interactionModes: []) {
                        Annotation("", coordinate: shop.coordinate) {
                            Image(systemName: "flag.fill").font(.caption.weight(.bold)).foregroundStyle(shop.ink)
                                .frame(width: 26, height: 26).background(shop.tint, in: Circle())
                                .overlay(Circle().strokeBorder(CYCityPalette.monoText, lineWidth: 2))
                        }
                        .annotationTitles(.hidden)
                    }
                    .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
                    .environment(\.colorScheme, .dark)
                    .frame(height: 140)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .accessibilityLabel(Text(verbatim: copy("路线小地图", "Route mini map")))
                    HStack(spacing: 6) {
                        tag("figure.walk", copy("今天", "Today"))
                        tag(nil, shop.typeName(chinese: copy.chinese), dot: shop.tint)
                        tag("person.2", copy("一起打卡", "Check in together"))
                    }
                    if !sent {
                        if game.local.friends.isEmpty {
                            Button(action: onFriends) {
                                HStack { Text(verbatim: copy("还没有好友 · 先去加好友", "No friends yet · add some first")); Image(systemName: "chevron.right").accessibilityHidden(true) }
                                    .cyText(.label).foregroundStyle(CYCityPalette.monoText).frame(maxWidth: .infinity, minHeight: 44)
                                    .background(CYCityPalette.monoInner, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        } else {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(game.local.friends, id: \.self) { friend in
                                        let on = pick.contains(friend)
                                        Button {
                                            CYHaptics.selection.play()
                                            if on { pick.remove(friend) } else { pick.insert(friend) }
                                        } label: {
                                            HStack(spacing: 6) {
                                                Text(verbatim: String(friend.prefix(1))).cyText(.caption, weight: .bold).foregroundStyle(CYCityPalette.monoText)
                                                    .frame(width: 26, height: 26).background(CYCityPalette.monoOther, in: Circle())
                                                Text(verbatim: friend).cyText(.label).foregroundStyle(on ? Color.black : CYCityPalette.monoText)
                                                if on { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Color.black) }
                                            }
                                            .padding(.horizontal, 10).frame(minHeight: 44)
                                            .background(on ? CYCityPalette.monoText : CYCityPalette.monoSecondary, in: Capsule())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityAddTraits(on ? [.isSelected] : [])
                                    }
                                }
                            }
                        }
                    }
                    HStack(spacing: 8) {
                        if sent {
                            Image(systemName: "checkmark").font(.title3.weight(.bold)).foregroundStyle(Color.black)
                                .frame(maxWidth: .infinity, minHeight: 54).background(CYCityPalette.monoText, in: Capsule())
                                .transition(.scale(scale: 0.6).combined(with: .opacity))
                                .accessibilityLabel(Text(verbatim: copy("已发出", "Sent")))
                        } else {
                            CityMonoPill(title: sending ? "…" : (pick.isEmpty ? copy("发出邀请", "Send invite") : copy("发出邀请 · \(pick.count) 人", "Send invite · \(pick.count)")),
                                         enabled: !pick.isEmpty && !sending) { send() }
                        }
                        Button(action: onEnd) {
                            Image(systemName: "xmark").font(.body.weight(.bold)).foregroundStyle(CYCityPalette.monoText)
                                .frame(width: 54, height: 54).background(CYCityPalette.monoSecondary, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim: copy("取消邀请", "Cancel invite")))
                    }
                }
                .padding(.horizontal, 14).padding(.bottom, 14)
                .transition(.cyEnter(distance: 8, reduceMotion: reduceMotion))
            }
        }
        .background(CityMonoGraphite(radius: 32))
        .cyMotion(.celebrate, value: sent)
    }

    /// The prototype's busy dots then a tick with confetti. Owner rule: no confetti; the tick springs in with one haptic.
    private func send() {
        sending = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            sending = false
            sent = true
            CYHaptics.success.play()
        }
    }

    private func tag(_ symbol: String?, _ text: String, dot: Color? = nil) -> some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).accessibilityHidden(true) }
            if let dot { Circle().fill(dot).frame(width: 7, height: 7).accessibilityHidden(true) }
            Text(verbatim: text)
        }
        .cyText(.caption, weight: .semibold).foregroundStyle(CYCityPalette.monoText)
        .padding(.horizontal, 10).frame(minHeight: 28).background(CYCityPalette.monoInner, in: Capsule())
    }
}
