import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// The shop card that stands on its pin (mono8 `placeCard16` with the mono12, mono13, mono15 and mono16 layers).
// Front: type tag, photo with owner pill and name, two numbers, one white pill button. Back: one-line reasons whose
// explanation pops up on tap, the colour-set line, 抢夺 / 详情 / 邀请. Tap the card (not a button) to flip.

enum CityMonoCardAction: Equatable {
    case main, close, challenge, details, invite
}

/// The opaque graphite surface (plan §2.2): a three-stop graphite gradient, a thin light edge, no outline.
struct CityMonoGraphite: View {
    var radius: CGFloat = 38
    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(LinearGradient(colors: [CYCityPalette.monoPopTop, CYCityPalette.monoPopMid, CYCityPalette.monoPopBottom],
                                 startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(CYDS.Tone.onMedia.opacity(0.08), lineWidth: 1))
    }
}

/// White pill (54 pt, black text) for the action; the graphite secondary pill for the other choice.
struct CityMonoPill: View {
    enum Kind { case primary, secondary }
    let title: String
    var systemImage: String? = nil
    var kind: Kind = .primary
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage { Image(systemName: systemImage).font(.body.weight(.semibold)).accessibilityHidden(true) }
                Text(verbatim: title).cyText(.button).lineLimit(2).multilineTextAlignment(.center)
            }
            .foregroundStyle(kind == .primary ? Color.black : CYCityPalette.monoText)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 16)
            .background(kind == .primary ? CYCityPalette.monoText : CYCityPalette.monoSecondary, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(QuestifyCardButtonStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}

/// The ownership pill: words, not colour (我的店 / X的店 / 空店 · 可圈 / 已褪色 · 可半价赎回 / 机会格).
struct CityMonoOwnerPill: View {
    let text: String
    let mine: Bool
    var body: some View {
        Text(verbatim: text)
            .cyText(.caption, weight: .semibold)
            .foregroundStyle(mine ? Color.black : CYCityPalette.monoText)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(mine ? CYCityPalette.monoText : Color.black.opacity(0.55), in: Capsule())
    }
}

/// A type-colour dot with the type glyph (colour plus a shape, never colour alone).
struct CityMonoTypeDot: View {
    let shop: CityMonoShop
    var size: CGFloat = 10
    var body: some View {
        Circle().fill(shop.tint).frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// Card photo: the player's own deed photo first, then the server photo, then a type-colour field (no fake art).
struct CityMonoPhoto: View {
    let shop: CityMonoShop
    let deedFile: String?
    var body: some View {
        ZStack {
            shop.tint.opacity(0.28)
            if let image = CityMonoDeedStore.image(deedFile) {
                Image(uiImage: image).resizable().scaledToFill().accessibilityHidden(true)
            } else if let url = shop.photoURL {
                CYAsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: shop.type.symbol).font(.title).foregroundStyle(shop.tint).accessibilityHidden(true)
                }
            } else {
                Image(systemName: shop.type.symbol).font(.title).foregroundStyle(shop.tint).accessibilityHidden(true)
            }
        }
        .clipped()
    }
}

struct CityMonoCard: View {
    let shop: CityMonoShop
    @ObservedObject var game: CityMonoGame
    @Binding var flipped: Bool
    let onAction: (CityMonoCardAction) -> Void

    @State private var openWhy: Int?
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale
    private var copy: CityCopy { CityCopy(locale: locale) }
    private var zh: Bool { copy.chinese }

    static let width: CGFloat = 300

    var body: some View {
        ZStack {
            front
                .opacity(flipped ? 0 : 1)
                .accessibilityHidden(flipped)
            back
                .rotation3DEffect(.degrees(reduceMotion ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                .opacity(flipped ? 1 : 0)
                .accessibilityHidden(!flipped)
        }
        .frame(width: Self.width)
        .background(CityMonoGraphite(radius: 36))
        .rotation3DEffect(.degrees(flipped && !reduceMotion ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .cyMotion(.morph, value: flipped)
        .contentShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
        .onTapGesture { flip() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: shop.place.title ?? copy("城市地产", "City place")))
        .accessibilityAction(named: Text(verbatim: copy("翻面", "Flip card"))) { flip() }
    }

    private func flip() {
        openWhy = nil
        flipped.toggle()
        CYHaptics.impactLight.play()
    }

    // MARK: Front

    private var front: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                CityMonoTypeDot(shop: shop)
                Image(systemName: shop.type.symbol).font(.caption.weight(.semibold)).foregroundStyle(shop.tint).accessibilityHidden(true)
                Text(verbatim: shop.typeName(chinese: zh)).cyText(.caption, weight: .semibold).foregroundStyle(CYCityPalette.monoText)
                Spacer(minLength: 0)
                closeButton
            }
            ZStack(alignment: .bottomLeading) {
                CityMonoPhoto(shop: shop, deedFile: game.local.deeds[shop.id]?.file)
                    .frame(height: 150)
                LinearGradient(colors: [.clear, Color.black.opacity(0.72)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 4) {
                    CityMonoOwnerPill(text: ownerShort, mine: shop.owner == .me)
                    Text(verbatim: shop.place.title ?? copy("城市地产", "City place")).cyText(.cardTitle).foregroundStyle(CYDS.Tone.onMedia).lineLimit(2)
                    Text(verbatim: "\(game.area(shop)) · \(game.distanceText(shop))").cyText(.caption, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.onMedia.opacity(0.72))
                }
                .padding(12)
                Text(verbatim: "↻").cyText(.label, weight: .bold).foregroundStyle(CYDS.Tone.onMedia.opacity(0.8))
                    .padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .accessibilityHidden(true)
            }
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            HStack(spacing: 8) { deal }
            CityMonoPill(title: mainTitle, systemImage: mainSymbol) { onAction(.main) }
                .accessibilityIdentifier("city.mono.card.main")
        }
        .padding(16)
    }

    private var closeButton: some View {
        Button { onAction(.close) } label: {
            Image(systemName: "xmark").font(.footnote.weight(.bold)).foregroundStyle(CYCityPalette.monoTextSecondary)
                .frame(width: 30, height: 30).background(CYCityPalette.monoInner, in: Circle())
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: copy("关闭", "Close")))
    }

    // MARK: Back

    private var back: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: shop.place.title ?? copy("城市地产", "City place")).cyText(.cardTitle).foregroundStyle(CYCityPalette.monoText).lineLimit(2)
                    HStack(spacing: 5) {
                        CityMonoTypeDot(shop: shop, size: 8)
                        Text(verbatim: backLine).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                Text(verbatim: "↻").cyText(.label, weight: .bold).foregroundStyle(CYCityPalette.monoTextSecondary).accessibilityHidden(true)
                closeButton
            }
            VStack(spacing: 6) {
                ForEach(Array(whyRows.enumerated()), id: \.offset) { index, row in
                    VStack(alignment: .leading, spacing: 4) {
                        Button {
                            CYHaptics.selection.play()
                            CYMotion.animate(.snappy, reduceMotion: reduceMotion) { openWhy = openWhy == index ? nil : index }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: row.symbol).font(.body.weight(.semibold)).foregroundStyle(CYCityPalette.monoText)
                                    .frame(width: 30, height: 30).background(CYCityPalette.monoInner, in: Circle()).accessibilityHidden(true)
                                Text(verbatim: row.title).cyText(.label, weight: .semibold).foregroundStyle(CYCityPalette.monoText)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(verbatim: "›").cyText(.label).foregroundStyle(CYCityPalette.monoTextSecondary).accessibilityHidden(true)
                            }
                            .frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(Text(verbatim: row.detail))
                        if openWhy == index {
                            Text(verbatim: row.detail).cyText(.caption).foregroundStyle(CYCityPalette.monoText)
                                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                                .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .transition(.cyEnter(distance: -6, reduceMotion: reduceMotion))
                        }
                    }
                }
            }
            setLine
            HStack(spacing: 8) {
                if shop.owner.playerName != nil {
                    roundButton("dice", shop.place.isProtected(now: Date()) ? copy("保护中", "Protected") : copy("抢夺", "Take"), action: .challenge)
                }
                roundButton("info.circle", copy("详情", "Details"), action: .details)
                if !shop.isChance { roundButton("person.badge.plus", copy("邀请", "Invite"), action: .invite) }
            }
        }
        .padding(16)
    }

    private func roundButton(_ symbol: String, _ title: String, action: CityMonoCardAction) -> some View {
        Button { onAction(action) } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.title3.weight(.semibold)).foregroundStyle(CYCityPalette.monoText)
                    .frame(width: 48, height: 48).background(CYCityPalette.monoSecondary, in: Circle())
                Text(verbatim: title).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(QuestifyCardButtonStyle())
        .accessibilityLabel(Text(verbatim: title))
    }

    @ViewBuilder private var setLine: some View {
        if let members = game.set(of: shop) {
            let held = members.filter { $0.owner == .me }.count
            let done = held == members.count
            let area = game.area(shop), type = shop.typeName(chinese: zh)
            HStack(spacing: 8) {
                HStack(spacing: 3) {
                    ForEach(members) { member in
                        Circle()
                            .fill(member.owner == .me ? shop.tint : member.owner == .none ? Color.clear : CYCityPalette.monoOther)
                            .overlay(Circle().strokeBorder(shop.tint, lineWidth: 1.5))
                            .frame(width: 9, height: 9)
                    }
                }
                .accessibilityHidden(true)
                Text(verbatim: done ? copy("已集齐\(area)的\(type) · 租金 ×2", "\(area) \(type) set complete · rent ×2")
                                    : copy("集齐\(area) \(members.count) 家\(type) → 租金 ×2", "Own all \(members.count) \(type) in \(area) → rent ×2"))
                    .cyText(.caption).foregroundStyle(CYCityPalette.monoText).lineLimit(2)
                Spacer(minLength: 0)
                Text(verbatim: "\(held)/\(members.count)").cyText(.caption, weight: .bold, monospacedDigit: true).foregroundStyle(CYCityPalette.monoText)
            }
            .padding(10)
            .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    // MARK: Copy (verbatim from the prototype)

    /// Front pill after mono13 `SHORT`.
    private var ownerShort: String {
        if shop.isChance { return copy("机会格", "Chance") }
        if game.isLapsed(shop) { return copy("已褪色 · 可半价赎回", "Faded · reclaim at half price") }
        switch shop.owner {
        case .me: return copy("我的店", "My shop")
        case .none: return copy("空店 · 可圈", "Empty · claimable")
        case .player(let name): return copy("\(name)的店", "\(name)'s shop")
        }
    }

    /// Back line: type · owner (first part of `ownerOf`) · level.
    private var backLine: String {
        let owner: String
        if shop.isChance { owner = copy("机会格", "Chance") }
        else if game.isLapsed(shop) { owner = copy("已褪色", "Faded") }
        else {
            switch shop.owner {
            case .me: owner = copy("我的店", "My shop")
            case .none: owner = copy("无人持有", "Unclaimed")
            case .player(let name): owner = copy("\(name)的店", "\(name)'s shop")
            }
        }
        let level = shop.level > 0 ? " · \(CityMonoRules.levelName(shop.level, chinese: zh)) Lv\(shop.level)" : ""
        return "\(shop.typeName(chinese: zh)) · \(owner)\(level)"
    }

    private var here: Bool { game.inRange(shop) }
    private var walkMinutes: Int? { game.distance(shop).map(CityMonoRules.walkMinutes) }
    private var routeTitle: String { copy("路线 · \(CityMonoRules.dash(walkMinutes)) 分钟", "Route · \(CityMonoRules.dash(walkMinutes)) min") }

    private var mainTitle: String {
        guard here else { return routeTitle }
        if shop.isChance { return copy("抽一张机会卡", "Draw a chance card") }
        switch shop.owner {
        case .me: return copy("进店看看", "Go in")
        case .none:
            if game.isLapsed(shop) { return copy("赎回 · ✦\(CityMonoRules.reclaimPrice(shop.type))", "Reclaim · ✦\(CityMonoRules.reclaimPrice(shop.type))") }
            return game.checkedToday(shop) ? copy("圈下 · ✦\(CityMonoRules.claimPrice(shop.type))", "Claim · ✦\(CityMonoRules.claimPrice(shop.type))")
                                           : copy("拍照打卡 · 免费", "Photo check-in · free")
        case .player:
            return game.checkedToday(shop) ? copy("看留言墙", "See the wall") : copy("拍照打卡 · −\(game.visitPrice(shop))", "Photo check-in · −\(game.visitPrice(shop))")
        }
    }
    private var mainSymbol: String? {
        guard here else { return "arrow.turn.up.right" }
        if shop.isChance { return "star.fill" }
        switch shop.owner {
        case .me: return "house.fill"
        case .none: return game.checkedToday(shop) || game.isLapsed(shop) ? "flag.fill" : "camera.fill"
        case .player: return game.checkedToday(shop) ? "text.bubble.fill" : "camera.fill"
        }
    }

    /// mono8 `dealOf`: the two numbers.
    @ViewBuilder private var deal: some View {
        if shop.isChance {
            stat("+15", copy("抽卡奖励", "Card reward"), tone: .gold)
            stat("+1", copy("声望", "Reputation"), tone: .positive)
        } else {
            switch shop.owner {
            case .me:
                let days = game.daysLeft(shop)
                stat("+—", copy("今天收租", "Rent today"), tone: .gold)
                stat(days == nil ? "—" : copy("\(CityMonoRules.dash(days)) 天", "\(CityMonoRules.dash(days)) d"), shop.weathered ? copy("就要失去", "About to lose") : copy("保有期", "Held for"),
                     tone: shop.weathered ? .negative : .plain)
            case .none:
                stat("✦\(CityMonoRules.claimPrice(shop.type))", copy("圈下价", "Claim price"), tone: .plain)
                stat("+\(CityMonoRules.baseRent[shop.type.tier])", copy("以后每次收", "Each visit after"), tone: .gold)
            case .player:
                stat("−\(game.visitPrice(shop))", game.visits(shop) >= 2 ? copy("常客半价", "Regular, half") : copy("打卡付租金", "Rent to check in"), tone: .negative)
                stat("+3", copy("你得声望", "Reputation for you"), tone: .positive)
            }
        }
    }

    private enum Tone { case plain, gold, positive, negative }
    private func stat(_ value: String, _ label: String, tone: Tone) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).cyText(.numericTitle).foregroundStyle(color(tone))
            Text(verbatim: label).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(CYCityPalette.monoInner, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
    private func color(_ tone: Tone) -> Color {
        switch tone {
        case .plain: return CYCityPalette.monoText
        case .gold: return CYCityPalette.monoGold
        case .positive: return CYCityPalette.monoPositive
        case .negative: return CYCityPalette.monoNegative
        }
    }

    /// mono8 `whyRows`: one-line reasons, each explaining itself on tap.
    private struct Why { let symbol: String; let title: String; let detail: String }
    private var whyRows: [Why] {
        let r = game.rent(shop), price = CityMonoRules.claimPrice(shop.type), base = CityMonoRules.baseRent[shop.type.tier]
        if shop.isChance {
            return [Why(symbol: "star", title: copy("每天能抽两张机会卡", "Two chance cards a day"), detail: copy("奖励城币或声望，机会格不能被圈", "Coins or reputation; chance squares can't be claimed")),
                    Why(symbol: "dollarsign.circle", title: copy("固定奖励 +15 城币", "Fixed reward +15 coins"), detail: copy("走到 40 m 内就能抽", "Draw within 40 m"))]
        }
        switch shop.owner {
        case .me:
            let days = game.daysLeft(shop).map(String.init) ?? "—"
            return [Why(symbol: "dollarsign.circle", title: copy("别人来打卡，你收租", "Others check in, you collect rent"), detail: copy("每人 +\(r) 城币", "+\(r) coins each")),
                    Why(symbol: "hourglass", title: copy("\(days) 天内回来一次", "Come back within \(days) days"), detail: copy("7 天不来租金减半，15 天不来就会褪色", "Rent halves after 7 days away; it fades after 15")),
                    Why(symbol: "shield", title: copy("有人来抢就赶过去", "Hurry over when someone attacks"), detail: copy("10 分钟内到店门口掷骰防守", "Reach the door within 10 minutes and roll to defend"))]
        case .none:
            return [Why(symbol: "camera", title: copy("先拍照打卡", "Check in with a photo first"), detail: copy("免费，证明你真的来过", "Free, and proves you were here")),
                    Why(symbol: "flag", title: copy("再在门口待 60 秒", "Then stay 60 s at the door"), detail: copy("花 ✦\(price) 圈下，它就变成你的店", "Pay ✦\(price) to claim it and it's yours")),
                    Why(symbol: "dollarsign.circle", title: copy("以后别人来打卡", "When others check in later"), detail: copy("每次都付你 +\(base) 城币租金", "They pay you +\(base) coins rent each time"))]
        case .player:
            let visits = game.visits(shop)
            return [Why(symbol: "dollarsign.circle", title: copy("付 \(game.visitPrice(shop)) 城币租金", "Pay \(game.visitPrice(shop)) coins rent"),
                        detail: visits >= 2 ? copy("你是常客 · 租金半价", "You're a regular · half rent") : copy("第 \(visits + 1) 次来 · 第 3 次起成常客，租金半价", "Visit \(visits + 1) · from the 3rd you're a regular, half rent")),
                    Why(symbol: "star", title: copy("拿 +3 声望", "Get +3 reputation"), detail: copy("你现在 \(game.local.rep) 声望 · 声望越高，玩法越多", "You have \(game.local.rep) · more reputation, more to do")),
                    Why(symbol: "dice", title: copy("声望能帮你抢店", "Reputation helps you take shops"), detail: copy("现在掷骰抢这家的胜率 \(game.winPercent(shop))%", "Your odds to take it now: \(game.winPercent(shop))%")),
                    Why(symbol: "text.bubble", title: copy("解锁 TA 的留言墙", "Unlock their wall"), detail: copy("看留言，也能贴你的照片", "Read the notes and post your photo"))]
        }
    }
}

/// The tail that points at the pin (`pc-tail`).
struct CityMonoTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
