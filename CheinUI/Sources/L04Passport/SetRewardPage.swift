import CheinAssets
import CheinDesign
import CheinRoute
import CoreImage.CIFilterBuiltins
import SwiftUI

/// set-reward 集齐奖励 — type-F push (prototype `passport.js`): the numbered pin (or postcard) #378 / 500, white or
/// gold card, stock bar, pick a shop, claim (A alert) → pickup pass with code; locked / sold-out / expired.
/// States: normal, claim-gold, locked, claimed, picked-up, sold-out, expired.
///
/// No reward endpoints exist yet (handoff/NATIVE-V4-PASSPORT.md): claiming, changing shop, gifting and giving up
/// only change the Debug review sample locally; Release shows the unavailable state.
struct SetRewardPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var tier = "pin"
    @State private var shop = 0
    @State private var claimAsk = false
    @State private var shopAsk = false
    @State private var giftAsk = false
    @State private var giveUpAsk = false
    @State private var remind = true
    @State private var shown = false
    private let book: L04SeasonBook?
    private let initial: String

    init(state: String, params: [String: String] = [:]) {
        _mode = State(initialValue: state)
        initial = state
        if case .sample = L04SeasonSource.current { book = L04SeasonSample.book } else { book = nil }
    }

    private var gold: Bool { initial == "claim-gold" }
    private var tierName: CheinCopy { tier == "pin" ? L04RewardCopy.pin : L04RewardCopy.postcard }

    var body: some View {
        ZStack {
            L04SeasonGround()
            if let book, let reward = book.reward {
                ScrollView {
                    VStack(spacing: 0) {
                        L04SeasonNav(title: L04RewardCopy.title) { session.pop() }
                        L04SeasonSampleNote()
                        content(book, reward)
                    }
                    .padding(.bottom, CheinSpace.sectionTop)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { dock(book, reward) }
                .cheinAlert(
                    L04RewardCopy.claimTitle(reward).text(lang),
                    message: L04RewardCopy.claimBody(book.shops[shop].name).text(lang),
                    isPresented: $claimAsk,
                    actions: [CheinPopupAction(L04RewardCopy.claim.text(lang)) { withAnimation(CheinMotion.push) { mode = "claimed" } }]
                )
                .cheinActions(
                    L04RewardCopy.changeShop.text(lang),
                    isPresented: $shopAsk,
                    actions: book.shops.enumerated().map { index, item in
                        CheinPopupAction(item.name.text(lang) + " · " + item.distance) {
                            shop = index
                            session.say(L04RewardCopy.changedTo(item.name))
                        }
                    }
                )
                .cheinAlert(
                    L04RewardCopy.giftTitle.text(lang),
                    message: L04RewardCopy.giftBody.text(lang),
                    isPresented: $giftAsk,
                    actions: [CheinPopupAction(L04RewardCopy.chooseFriend.text(lang)) { session.open(CheinLink.to("follow-list")) }]
                )
                .cheinAlert(
                    L04RewardCopy.giveUpTitle.text(lang),
                    message: L04RewardCopy.giveUpBody.text(lang),
                    isPresented: $giveUpAsk,
                    actions: [CheinPopupAction(L04RewardCopy.giveUp.text(lang), role: .destructive) { withAnimation(CheinMotion.push) { mode = "normal" } }],
                    cancel: L04RewardCopy.notNow.text(lang)
                )
            } else {
                VStack(spacing: 0) {
                    L04SeasonNav(title: L04RewardCopy.title) { session.pop() }
                    L04SeasonStateBox(symbol: "gift", title: L04SeasonCopy.unavailableNote, detail: L04SeasonCopy.emptyBody)
                    Spacer(minLength: 0)
                }
            }
        }
        .onAppear { if reduceMotion { shown = true } else { withAnimation(CheinMotion.pop) { shown = true } } }
    }

    @ViewBuilder
    private func content(_ book: L04SeasonBook, _ reward: L04SeasonReward) -> some View {
        switch mode {
        case "claimed", "picked-up":
            pass(book, reward, used: mode == "picked-up")
        case "sold-out", "expired":
            art(reward).opacity(0.45).saturation(0)
            words(mode == "sold-out" ? L04RewardCopy.allGone(reward.total) : L04RewardCopy.expired,
                  mode == "sold-out" ? L04RewardCopy.allGoneBody : L04RewardCopy.expiredBody(reward.number))
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L04RewardCopy.remindNext.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(L04RewardCopy.once.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                Spacer()
                // Local only: there is no season-reminder endpoint (handoff).
                Toggle("", isOn: $remind).labelsHidden()
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + 2)
            .accessibilityElement(children: .combine)
        case "locked":
            art(reward)
            words(L04RewardCopy.limitedItem(book.name, tierName), L04RewardCopy.toGo(book.total - book.got))
            tierPicker
            L04SeasonBar(value: Double(book.got) / Double(max(book.total, 1)))
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.top, CheinSpace.side)
            Text(lockedLine(book))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .l04Wrap(.center)
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.top, CheinRadius.xs)
            stock(reward)
            L04SeasonFairLine { session.say(L04SeasonCopy.rule3Body) }
                .padding(.top, CheinSpace.side)
        default:
            art(reward)
            words(L04RewardCopy.limitedItem(book.name, tierName), L04RewardCopy.yours(gold))
            tierPicker
            tierRow
            stock(reward)
            HStack(alignment: .firstTextBaseline) {
                Text(L04RewardCopy.pickShop.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Text(L04RewardCopy.showCode.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.top, CheinSpace.titleToContent + 2)
            .padding(.bottom, CheinRadius.s)
            shops(book)
        }
    }

    private func lockedLine(_ book: L04SeasonBook) -> String {
        let missing = book.stamps.filter { !$0.earned }.map { $0.name.text(lang) }
        let sep = lang == .zh ? "、" : ", "
        return "\(book.got) / \(book.total) · " + missing.joined(separator: sep)
    }

    // MARK: pieces

    private func art(_ reward: L04SeasonReward) -> some View {
        Group {
            if tier == "pin" {
                L04Pin(kind: .reward(gold: gold), size: 180)
                    .overlay(alignment: .bottom) {
                        Text("#\(reward.number) / \(reward.total)")
                            .font(.chein(.footnote, weight: .bold).monospaced())
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, CheinRadius.xs + 2)
                            .padding(.vertical, 3)
                            .background(CheinColor.primaryFill, in: Capsule())
                            .offset(y: 8)
                    }
            } else {
                postcard(reward)
            }
        }
        .scaleEffect(shown ? 1 : 0.9)
        .opacity(shown ? 1 : 0)
        .frame(maxWidth: .infinity)
        .padding(.top, CheinRadius.m - 2)
        .padding(.bottom, CheinSpace.side + 2)
        .accessibilityHidden(true)
    }

    private func postcard(_ reward: L04SeasonReward) -> some View {
        HStack(spacing: 0) {
            CheinPicture("gameplay/xm-sh.jpg")
                .frame(width: 166)
            VStack(spacing: 6) {
                L04Pin(kind: .reward(gold: gold), size: 44)
                Text(L04SeasonSample.book.name.text(lang))
                    .font(.system(.subheadline, design: .serif).weight(.heavy))
                    .foregroundStyle(L04SeasonTone.paperInk)
                    .multilineTextAlignment(.center)
                Text("#\(reward.number) / \(reward.total)")
                    .font(.chein(.caption).monospaced())
                    .foregroundStyle(L04SeasonTone.paperMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 6)
        }
        .frame(width: 260, height: 172)
        .background(gold ? AnyShapeStyle(LinearGradient(colors: [Color(red: 244 / 255, green: 231 / 255, blue: 196 / 255), Color(red: 214 / 255, green: 178 / 255, blue: 94 / 255)], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Color(red: 244 / 255, green: 241 / 255, blue: 234 / 255)))
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .shadow(color: CheinColor.settingsGround.opacity(0.5), radius: 20, y: 18)
    }

    private func words(_ title: CheinCopy, _ detail: CheinCopy) -> some View {
        VStack(spacing: 6) {
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
            Text(detail.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap(.center)
        }
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.top, CheinRadius.xs)
        .accessibilityElement(children: .combine)
    }

    private var tierPicker: some View {
        Picker(L04RewardCopy.reward.text(lang), selection: $tier) {
            Text(L04RewardCopy.pin.text(lang)).tag("pin")
            Text(L04RewardCopy.postcard.text(lang)).tag("card")
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private var tierRow: some View {
        HStack(spacing: CheinRadius.s) {
            Text((gold ? L04RewardCopy.goldCard : L04RewardCopy.whiteCard).text(lang))
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .padding(.horizontal, CheinRadius.xs + 2)
                .padding(.vertical, 4)
                .background(gold ? L04SeasonTone.gold : CheinColor.primaryFill, in: Capsule())
            VStack(alignment: .leading, spacing: 2) {
                Text((gold ? L04RewardCopy.goldRule : L04RewardCopy.whiteRule).text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text((gold ? L04RewardCopy.goldWhy : L04RewardCopy.whiteWhy).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CheinRadius.m - 2)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private func stock(_ reward: L04SeasonReward) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L04SeasonBar(value: Double(reward.total - reward.left) / Double(max(reward.total, 1)))
            Text(L04RewardCopy.stock(reward).text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.top, CheinSpace.side)
    }

    private func shops(_ book: L04SeasonBook) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(book.shops.enumerated()), id: \.element.id) { index, item in
                Button {
                    withAnimation(CheinMotion.glass) { shop = index }
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: shop == index ? "checkmark.circle.fill" : "circle")
                            .font(.chein(.title3))
                            .foregroundStyle(shop == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                            Text(item.address.text(lang) + " · " + item.distance + " · " + L04RewardCopy.left(item.left).text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textTertiary)
                                .l04Wrap()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L04Press())
                .accessibilityAddTraits(shop == index ? [.isSelected] : [])
                if index < book.shops.count - 1 {
                    Divider().padding(.leading, CheinSpace.side * 3)
                }
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    // MARK: pickup pass (`.bp-pass`)

    private func pass(_ book: L04SeasonBook, _ reward: L04SeasonReward, used: Bool) -> some View {
        let item = book.shops[shop]
        return VStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(spacing: CheinRadius.s) {
                    L04Pin(kind: .reward(gold: gold), size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.name.text(lang) + " · " + tierName.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                        Text("#\(reward.number) / \(reward.total)")
                            .font(.chein(.title2, weight: .bold).monospacedDigit())
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    Spacer()
                    if used {
                        Text(L04RewardCopy.pickedUp.text(lang))
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .padding(.horizontal, CheinRadius.xs + 2)
                            .padding(.vertical, 4)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                }
                HStack(spacing: CheinSpace.side) {
                    L04RewardQR(text: "CHEIN-SEASON-\(book.id)-\(reward.number)")
                        .frame(width: 104, height: 104)
                        .opacity(used ? 0.35 : 1)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L04RewardCopy.pickupCode.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                        Text(verbatim: "739 201")
                            .font(.chein(.title1, weight: .bold).monospacedDigit())
                            .foregroundStyle(CheinColor.textPrimary)
                        Text((used ? L04RewardCopy.pickedUpAt : L04RewardCopy.showInStore).text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l04Wrap()
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(item.address.text(lang) + " · " + item.distance)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                    Text(L04RewardCopy.hours(item.hours).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(CheinSpace.side + 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .opacity(used ? 0.7 : 1)
            if !used {
                VStack(spacing: 0) {
                    passRow(L04RewardCopy.directions) { session.say(L04EarnCopy.walkOpened) }
                    Divider().padding(.leading, CheinSpace.side)
                    passRow(L04RewardCopy.changeShop) { shopAsk = true }
                    Divider().padding(.leading, CheinSpace.side)
                    passRow(L04RewardCopy.gift) { giftAsk = true }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                Button(role: .destructive) { giveUpAsk = true } label: {
                    Text(L04RewardCopy.giveUp.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.destructive)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight - 10)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L04Press())
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
    }

    private func passRow(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight - 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(L04Press())
    }

    // MARK: dock (`.dock-legal`)

    @ViewBuilder
    private func dock(_ book: L04SeasonBook, _ reward: L04SeasonReward) -> some View {
        switch mode {
        case "claimed", "picked-up":
            EmptyView()
        default:
            VStack(spacing: CheinPresentationStyle.dockGap) {
                if mode == "normal" || mode == "claim-gold" || mode == "locked" {
                    Text(L04RewardCopy.terms.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinPresentationStyle.grey)
                        .l04Wrap(.center)
                }
                switch mode {
                case "locked":
                    CheinButton(L04RewardCopy.goCollect.text(lang)) { session.pop() }
                case "sold-out", "expired":
                    CheinButton(L04RewardCopy.otherBooks.text(lang)) { session.open("passport-sets") }
                default:
                    CheinButton(L04RewardCopy.claimNumber(reward.number).text(lang)) { claimAsk = true }
                }
            }
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.top, CheinRadius.s)
            .padding(.bottom, CheinPresentationStyle.dockBottom)
            .background(CheinColor.settingsGround.opacity(0.92).ignoresSafeArea(edges: .bottom))
        }
    }
}

/// Pickup QR (CoreImage, same as the order entry code).
private struct L04RewardQR: View {
    let text: String

    var body: some View {
        Group {
            if let image = Self.render(text) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.none)
                    .aspectRatio(1, contentMode: .fit)
            } else {
                CheinColor.primaryFill
            }
        }
        .padding(6)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        .accessibilityHidden(true)
    }

    static func render(_ text: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        return CIContext().createCGImage(scaled, from: scaled.extent)
    }
}

enum L04RewardCopy {
    static func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

    static let title = c("集齐奖励", "Set reward")
    static let pin = c("珐琅徽章", "Enamel pin")
    static let postcard = c("明信片", "Postcards")
    static let reward = c("奖励", "Reward")
    static let goldCard = c("金卡", "Gold card")
    static let whiteCard = c("白卡", "White card")
    static let goldRule = c("集齐 12 枚 + 隐藏款", "All 12 + the hidden stamp")
    static let whiteRule = c("集齐 12 枚基础印章", "All 12 base stamps")
    static let goldWhy = c("金色款，只看你找没找到隐藏款，不看消费", "Gold depends only on finding the hidden stamp, never on spending")
    static let whiteWhy = c("找到隐藏款可升级为金卡", "Find the hidden stamp to upgrade to Gold")
    static let expired = c("号码已过期", "Number expired")
    static let allGoneBody = c("你的 12 枚基础印章仍在册子里，集齐的记录也在", "Your 12 base stamps and your completed set stay in your book")
    static let remindNext = c("下一季开始时提醒我", "Remind me when next season starts")
    static let once = c("只提醒一次", "Just once")
    static let pickShop = c("选一家店自取", "Pick a shop to collect from")
    static let showCode = c("到店出示取件码", "Show the pickup code in store")
    static let terms = c("免费领取 · 每人限 1 份 · 不能交易，可转赠好友 · 号码保留 14 天", "Free · one per person · can't be traded, can be gifted · number held 14 days")
    static let goCollect = c("去集印章", "Go collect stamps")
    static let otherBooks = c("看看其他印章册", "Browse other stamp books")
    static let claim = c("领取", "Claim")
    static let pickupCode = c("取件码", "Pickup code")
    static let pickedUp = c("已领取", "Claimed")
    static let pickedUpAt = c("12月20日 14:32 已在店内领取", "Picked up in store Dec 20 14:32")
    static let showInStore = c("到店出示给店员 · 保留至 1月1日", "Show it in store · held until Jan 1")
    static let directions = c("导航到店", "Directions to shop")
    static let changeShop = c("换一家店领取", "Pick up at another shop")
    static let gift = c("转赠给好友", "Gift to a friend")
    static let giftTitle = c("转赠给好友？", "Gift to a friend?")
    static let giftBody = c("转赠后取件码会发给好友，你这一份就没有了。不能卖，也不能换。", "Your friend gets the pickup code and yours is gone. It can't be sold or swapped.")
    static let chooseFriend = c("选择好友", "Choose friend")
    static let giveUpTitle = c("放弃领取？", "Give up your reward?")
    static let giveUpBody = c("号码会退回给其他人，之后不能再领这一季的奖励。", "The number goes back to the pool and you can't claim this season's reward again.")
    static let giveUp = c("放弃领取", "Give it up")
    static let notNow = c("再想想", "Not now")

    static func limitedItem(_ book: CheinCopy, _ item: CheinCopy) -> CheinCopy { c("\(book.zh) 限量\(item.zh)", "\(book.en) limited \(item.en.lowercased())") }
    static func toGo(_ n: Int) -> CheinCopy { c("还差 \(n) 枚就能免费领取", "\(n) more stamps to claim it free") }
    static func yours(_ gold: Bool) -> CheinCopy {
        gold ? c("你已集齐 12 枚 + 隐藏款，这一份是你的", "You have all 12 + the hidden stamp — this one's yours")
            : c("你已集齐 12 枚，这一份是你的", "You have all 12 — this one's yours")
    }
    static func allGone(_ total: Int) -> CheinCopy { c("\(total) 份已全部领完", "All \(total) have been claimed") }
    static func expiredBody(_ n: Int) -> CheinCopy { c("#\(n) 保留了 14 天没有领取，已退回给其他人", "#\(n) was held 14 days without pickup and went back to the pool") }
    static func stock(_ r: L04SeasonReward) -> CheinCopy { c("限量 \(r.total) · 已领 \(r.total - r.left) · 还剩 \(r.left)", "Limited \(r.total) · \(r.total - r.left) claimed · \(r.left) left") }
    static func left(_ n: Int) -> CheinCopy { c("剩 \(n) 份", "\(n) left") }
    static func claimNumber(_ n: Int) -> CheinCopy { c("免费领取 #\(n)", "Claim #\(n) free") }
    static func claimTitle(_ r: L04SeasonReward) -> CheinCopy { c("领取 #\(r.number) / \(r.total)？", "Claim #\(r.number) / \(r.total)?") }
    static func claimBody(_ shop: CheinCopy) -> CheinCopy { c("号码为你保留 14 天，到「\(shop.zh)」出示取件码领取。", "We'll hold the number for 14 days. Show the pickup code at \(shop.en) to collect.") }
    static func changedTo(_ shop: CheinCopy) -> CheinCopy { c("已改到 \(shop.zh)", "Changed to \(shop.en)") }
    static func hours(_ h: CheinCopy) -> CheinCopy { c("营业 \(h.zh)", "Open \(h.en)") }
}
