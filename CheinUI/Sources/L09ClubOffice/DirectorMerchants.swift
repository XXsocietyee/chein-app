import CheinAssets
import CheinDesign
import SwiftUI

// MARK: - club-director 商家 · 邀请商家 (`club-director.js` merchantsSheet / inviteSheet, forms-1219g `club-director`)
//
// 商家 (D sheet): the recruiting summary, the stops with who takes them, the application received and the direct
// invitations; 邀请商家 opens the invite sheet: step 1 picks a nearby merchant (photo cards), 下一步 pushes the kit form
// (商家 · 站点 · 每人结算价 · 留言) whose 发送邀请 asks on the centred confirm card. Close is leading
// (`.cancellationAction`) in both sheets. All rows are prototype samples (no live provider for the console yet).

struct L09DirShop: Identifiable {
    let id: String
    let name: CheinCopy
    let category: CheinCopy
    let distance: String
    let rating: String
    let photo: String
    /// Already takes a stop (已合作): shown, not pickable.
    let partner: Bool
}

struct L09DirStop: Identifiable {
    enum Taken { case taken, invited, open }
    let id: String
    let title: CheinCopy
    let detail: CheinCopy
    let taken: Taken
}

struct L09DirInvite: Identifiable {
    enum Status { case invited, declined, expired, accepted }
    let id: String
    let shop: CheinCopy
    let detail: CheinCopy
    let status: Status

    var label: (CheinCopy, Color) {
        switch status {
        case .invited: (CheinCopy(zh: "已邀请", en: "Invited"), CheinColor.warning)
        case .declined: (CheinCopy(zh: "已拒绝", en: "Declined"), CheinColor.textSecondary)
        case .expired: (CheinCopy(zh: "已过期", en: "Expired"), CheinColor.textSecondary)
        case .accepted: (CheinCopy(zh: "已接受", en: "Accepted"), CheinColor.success)
        }
    }

    var action: CheinCopy? {
        switch status {
        case .invited: CheinCopy(zh: "撤回", en: "Withdraw")
        case .declined: CheinCopy(zh: "再邀别人", en: "Invite another")
        case .expired: CheinCopy(zh: "再邀一次", en: "Invite again")
        case .accepted: nil
        }
    }
}

extension L09DirInvite {
    /// The sheet's rows as invitation-book entries (reply window from the recruiting deadline, not tracked here).
    var bookEntry: L09MerchantInvite {
        let state: L09MerchantInvite.Status = switch status {
        case .invited: .pending
        case .declined: .declined
        case .expired: .expired
        case .accepted: .accepted
        }
        return L09MerchantInvite(id: id, merchantID: shop.zh, stopID: id, status: state,
                                 sentAt: .distantPast, replyBy: .distantFuture)
    }
}

enum L09DirMerchantFixture {
    static let deadline = CheinCopy(zh: "8月30日", en: "Aug 30")

    #if DEBUG
    static let shops: [L09DirShop] = [
        L09DirShop(id: "m0", name: CheinCopy(zh: "拾光咖啡", en: "Shiguang Coffee"), category: CheinCopy(zh: "咖啡", en: "Café"),
                   distance: "120 m", rating: "4.9", photo: "home-search/shop.jpg", partner: true),
        L09DirShop(id: "m1", name: CheinCopy(zh: "街角酒馆", en: "Corner Tavern"), category: CheinCopy(zh: "酒馆", en: "Bar"),
                   distance: "80 m", rating: "4.7", photo: "home-search/mer1.jpg", partner: false),
        L09DirShop(id: "m2", name: CheinCopy(zh: "夜泊小馆", en: "Night Mooring Bistro"), category: CheinCopy(zh: "餐馆", en: "Bistro"),
                   distance: "150 m", rating: "4.6", photo: "midlife-day.jpg", partner: false),
        L09DirShop(id: "m3", name: CheinCopy(zh: "渡口书店", en: "Ferry Bookshop"), category: CheinCopy(zh: "书店", en: "Bookshop"),
                   distance: "220 m", rating: "4.8", photo: "shanghai-slice.jpg", partner: false),
        L09DirShop(id: "m4", name: CheinCopy(zh: "幸会咖啡", en: "Xinghui Coffee"), category: CheinCopy(zh: "咖啡", en: "Café"),
                   distance: "300 m", rating: "4.5", photo: "home-search/friends.jpg", partner: false),
        L09DirShop(id: "m5", name: CheinCopy(zh: "苏河面馆", en: "Suhe Noodles"), category: CheinCopy(zh: "面馆", en: "Noodles"),
                   distance: "90 m", rating: "4.7", photo: "flavor-tour.jpg", partner: false)
    ]

    static let stops: [L09DirStop] = [
        L09DirStop(id: "s1", title: CheinCopy(zh: "第 1 站 · 老巷口咖啡", en: "Stop 1 · Old Lane Café"),
                   detail: CheinCopy(zh: "拾光咖啡 · 陈姐 · 138****5621", en: "Shiguang Coffee · Chen · 138****5621"), taken: .taken),
        L09DirStop(id: "s2", title: CheinCopy(zh: "第 2 站 · 老码头补给站", en: "Stop 2 · Old Wharf supply stop"),
                   detail: CheinCopy(zh: "老码头补给站 · 阿强 · 186****2210", en: "Old Wharf supply stop · Aqiang · 186****2210"), taken: .taken),
        L09DirStop(id: "s3", title: CheinCopy(zh: "第 3 站 · 钟楼下", en: "Stop 3 · Under the clock tower"),
                   detail: CheinCopy(zh: "已邀请 街角酒馆，待对方确认", en: "Invited Corner Tavern, waiting for a reply"), taken: .invited),
        L09DirStop(id: "s4", title: CheinCopy(zh: "第 4 站 · 苏河湾", en: "Stop 4 · Suhe Bay"),
                   detail: CheinCopy(zh: "引流 · 不结算，只把玩家带到店里", en: "Traffic · No payout — players are sent to the shop"), taken: .open)
    ]

    static let invites: [L09DirInvite] = [
        L09DirInvite(id: "i1", shop: CheinCopy(zh: "街角酒馆", en: "Corner Tavern"),
                     detail: CheinCopy(zh: "第 3 站 · 钟楼下 · 今天 10:12 发出 · 8月30日前回复", en: "Stop 3 · Under the clock tower · Sent today 10:12 · reply by Aug 30"), status: .invited),
        L09DirInvite(id: "i2", shop: CheinCopy(zh: "夜泊小馆", en: "Night Mooring Bistro"),
                     detail: CheinCopy(zh: "第 4 站 · 苏河湾 · 对方已拒绝", en: "Stop 4 · Suhe Bay · Declined"), status: .declined),
        L09DirInvite(id: "i3", shop: CheinCopy(zh: "渡口书店", en: "Ferry Bookshop"),
                     detail: CheinCopy(zh: "第 4 站 · 苏河湾 · 未回复", en: "Stop 4 · Suhe Bay · No reply"), status: .expired),
        L09DirInvite(id: "i0", shop: CheinCopy(zh: "拾光咖啡", en: "Shiguang Coffee"),
                     detail: CheinCopy(zh: "第 1 站 · 老巷口咖啡 · 8月20日 接受", en: "Stop 1 · Old Lane Café · Accepted Aug 20"), status: .accepted)
    ]

    /// 收到的申请: 苏河面馆 for 第 4 站.
    static let application: (shop: CheinCopy, stop: CheinCopy)? = (
        CheinCopy(zh: "苏河面馆", en: "Suhe Noodles"), CheinCopy(zh: "第 4 站 · 苏河湾", en: "Stop 4 · Suhe Bay")
    )

    /// The open stop's line once the application above is accepted.
    static let acceptedDetail: CheinCopy? = CheinCopy(zh: "苏河面馆 · 老苏 · 139****7730", en: "Suhe Noodles · Lao Su · 139****7730")

    /// The form's 站点 picker (forms-1219g `club-director`).
    static let formStops: [CheinCopy] = [
        CheinCopy(zh: "第 1 站 · 外滩源", en: "Stop 1 · Bund Origin"), CheinCopy(zh: "第 2 站 · 信号塔", en: "Stop 2 · Signal Tower"),
        CheinCopy(zh: "第 3 站 · 老码头", en: "Stop 3 · Old Wharf"), CheinCopy(zh: "第 4 站 · 十六铺", en: "Stop 4 · Shiliupu")
    ]
    #else
    static let shops: [L09DirShop] = []
    static let stops: [L09DirStop] = []
    static let invites: [L09DirInvite] = []
    static let application: (shop: CheinCopy, stop: CheinCopy)? = nil
    static let acceptedDetail: CheinCopy? = nil
    static let formStops: [CheinCopy] = []
    #endif
}

// MARK: - 商家 sheet

struct L09DirMerchantsSheet: View {
    let subtitle: CheinCopy
    let onClose: () -> Void
    let onInvite: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @State private var applied = false
    @State private var withdrawn: Set<String> = []
    @State private var asking: L09DirInvite?
    @State private var confirmWithdraw = false
    /// O10: withdrawals go through the invitation rules and land in the 邀请记录 audit trail.
    @State private var book = L09InviteBook(invites: L09DirMerchantFixture.invites.map(\.bookEntry))

    private var stops: [L09DirStop] { L09DirMerchantFixture.stops }
    private var takenCount: Int { stops.filter { $0.taken == .taken }.count + (applied ? 1 : 0) }
    private var openCount: Int { max(0, stops.filter { $0.taken == .open }.count - (applied ? 1 : 0)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    OfficeText(copy: subtitle, style: .subhead, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                    summary
                        .padding(.top, CheinSpace.side)
                    label(CheinCopy(zh: "站点", en: "Stops"))
                    card { ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in stopRow(stop, first: index == 0) } }
                    if let application = L09DirMerchantFixture.application, !applied {
                        label(CheinCopy(zh: "收到的申请", en: "Applications received"))
                        card {
                            row(title: application.shop,
                                detail: CheinCopy(zh: "申请 \(application.stop.zh)", en: "Applied for \(application.stop.en)"),
                                first: true) {
                                OfficeMiniButton(title: CheinCopy(zh: "确认", en: "Confirm").text(lang)) {
                                    withAnimation(CheinMotion.push) { applied = true }
                                    office.report(CheinCopy(zh: "已确认 \(application.shop.zh) 承接\(application.stop.zh)", en: "\(application.shop.en) now takes \(application.stop.en)"), .success)
                                }
                            }
                        }
                    }
                    label(CheinCopy(zh: "定向邀请", en: "Direct invitations"))
                    VStack(spacing: 0) {
                        ForEach(L09DirMerchantFixture.invites) { invite in inviteRow(invite) }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if !book.audit.isEmpty {
                        label(CheinCopy(zh: "邀请记录", en: "Invitation log"))
                        card {
                            ForEach(Array(book.audit.reversed().enumerated()), id: \.offset) { index, entry in
                                auditRow(entry, first: index == 0)
                            }
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(CheinColor.surface.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "商家", en: "Merchants").text(lang))
            .officeTitleMode(large: true)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(action: onClose) {
                        Image(systemName: "xmark").foregroundStyle(CheinColor.textPrimary)
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                }
            }
            .cheinFormDock {
                OfficeText(copy: CheinCopy(zh: "招商截止 \(L09DirMerchantFixture.deadline.zh)", en: "Recruiting closes \(L09DirMerchantFixture.deadline.en)"),
                           style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                CheinCapsuleButton(CheinCopy(zh: "邀请商家", en: "Invite a merchant").text(lang), action: onInvite)
            }
        }
        .officeAlert(isPresented: $confirmWithdraw) {
            asking.map { invite in
                OfficeDialog(
                    title: CheinCopy(zh: "撤回协作邀约？", en: "Withdraw the invitation?"),
                    message: CheinCopy(zh: "对方会收到撤回通知。撤回后这一站可以再邀其他商家。", en: "The merchant is told it was withdrawn. You can then invite another merchant for this stop."),
                    confirm: CheinCopy(zh: "撤回", en: "Withdraw"),
                    destructive: true,
                    cancelTitle: CheinCopy(zh: "再想想", en: "Not now"),
                    onConfirm: {
                        confirmWithdraw = false
                        // The desk is only reachable with a director grant; the sample console is the owner's.
                        switch book.revoke(invite.id, by: "director", grants: [.owner], at: Date()) {
                        case .success:
                            withdrawn.insert(invite.id)
                            office.report(CheinCopy(zh: "已撤回邀约", en: "Invitation withdrawn"), .success)
                        case .failure:
                            office.report(CheinCopy(zh: "对方已回复，不能撤回", en: "Already answered — can't withdraw"), .error)
                        }
                    }
                )
            }
        }
    }

    /// `.cdirect-sum`: 已招站点 · 待处理申请 · 还没人接.
    private var summary: some View {
        HStack(spacing: CheinRadius.xs) {
            tile("\(takenCount)/\(stops.count)", CheinCopy(zh: "已招站点", en: "Stops taken"))
            tile(applied || L09DirMerchantFixture.application == nil ? "0" : "1", CheinCopy(zh: "待处理申请", en: "Applications"))
            tile("\(openCount)", CheinCopy(zh: "还没人接", en: "Still open"))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func tile(_ value: String, _ caption: CheinCopy) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.chein(.title3, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            Text(caption.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .combine)
    }

    private func label(_ copy: CheinCopy) -> some View {
        OfficeText(copy: copy, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + CheinRadius.xs)
            .padding(.bottom, CheinRadius.xs)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder private func stopRow(_ stop: L09DirStop, first: Bool) -> some View {
        let taken: L09DirStop.Taken = stop.taken == .open && applied ? .taken : stop.taken
        let detail = stop.taken == .open && applied
            ? (L09DirMerchantFixture.acceptedDetail ?? stop.detail)
            : stop.detail
        row(title: stop.title, detail: detail, first: first) {
            switch taken {
            case .taken:
                OfficeText(copy: CheinCopy(zh: "已承接", en: "Taken"), style: .subhead, weight: .semibold, color: CheinColor.success)
            case .invited:
                OfficeText(copy: CheinCopy(zh: "已邀请", en: "Invited"), style: .subhead, weight: .semibold, color: CheinColor.warning)
            case .open:
                OfficeMiniButton(title: CheinCopy(zh: "邀请商家", en: "Invite").text(lang), action: onInvite)
                    .accessibilityLabel(Text(CheinCopy(zh: "为\(stop.title.zh)邀请商家", en: "Invite a merchant for \(stop.title.en)").text(lang)))
            }
        }
    }

    private func row<Trailing: View>(title: CheinCopy, detail: CheinCopy, first: Bool, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: 3) {
                OfficeText(copy: title, style: .body, weight: .semibold)
                OfficeText(copy: detail, style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: 68)
        .overlay(alignment: .top) {
            if !first { Rectangle().fill(CheinColor.textPrimary.opacity(0.10)).frame(height: 0.5).padding(.leading, CheinSpace.side) }
        }
    }

    private func auditRow(_ entry: L09InviteAudit, first: Bool) -> some View {
        let shop = L09DirMerchantFixture.invites.first { $0.id == entry.inviteID }?.shop ?? CheinCopy(zh: "商家", en: "Merchant")
        let time = entry.at.formatted(date: .omitted, time: .shortened)
        let who: CheinCopy = switch entry.actor {
        case .director: CheinCopy(zh: "你", en: "You")
        case .merchant: shop
        case .system: CheinCopy(zh: "系统", en: "System")
        }
        return row(title: CheinCopy(zh: "\(entry.action.copy.zh) · \(shop.zh)", en: "\(entry.action.copy.en) · \(shop.en)"),
                   detail: CheinCopy(zh: "\(who.zh) · \(time)", en: "\(who.en) · \(time)"), first: first) { EmptyView() }
            .accessibilityElement(children: .combine)
    }

    private func inviteRow(_ invite: L09DirInvite) -> some View {
        let gone = withdrawn.contains(invite.id)
        let tag: (CheinCopy, Color) = gone ? (CheinCopy(zh: "已撤回", en: "Withdrawn"), CheinColor.textSecondary) : invite.label
        return HStack(alignment: .center, spacing: CheinRadius.s) {
            OfficeMark(name: invite.shop.zh, diameter: 40)
            VStack(alignment: .leading, spacing: 3) {
                OfficeText(copy: invite.shop, style: .body, weight: .semibold)
                OfficeText(copy: gone ? CheinCopy(zh: "你已撤回", en: "You withdrew it") : invite.detail, style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 4) {
                OfficeText(copy: tag.0, style: .subhead, weight: .semibold, color: tag.1)
                if !gone, let action = invite.action {
                    OfficeMiniButton(title: action.text(lang), prominent: false) {
                        if invite.status == .invited {
                            asking = invite
                            confirmWithdraw = true
                        } else {
                            onInvite()
                        }
                    }
                }
            }
        }
        .frame(minHeight: 68)
    }
}

// MARK: - 邀请商家 sheet: step 1 (nearby merchants) → step 2 (the kit form, pushed)

struct L09DirInviteSheet: View {
    let onClose: () -> Void
    let onSent: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @State private var query = ""
    @State private var picked: String?
    @State private var next = false

    private var shops: [L09DirShop] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return L09DirMerchantFixture.shops }
        return L09DirMerchantFixture.shops.filter { ($0.name.zh + " " + $0.name.en).lowercased().contains(q) }
    }

    private var pickedShop: L09DirShop? { L09DirMerchantFixture.shops.first { $0.id == picked } }

    var body: some View {
        NavigationStack {
            pickPage
                .navigationDestination(isPresented: $next) {
                    L09DirInviteForm(
                        initial: "f-empty",
                        presetShop: pickedShop,
                        asPage: false,
                        onBack: { next = false },
                        onSent: onSent
                    )
                }
        }
    }

    private var pickPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                search
                HStack(spacing: CheinRadius.xs) {
                    OfficeText(copy: CheinCopy(zh: "附近商家", en: "Nearby"), style: .title3, weight: .bold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    OfficeMiniButton(title: CheinCopy(zh: "招商码", en: "Code").text(lang)) {
                        office.report(CheinCopy(zh: "已打开这一站的招商码", en: "Showing this stop’s recruit code"), .selection)
                    }
                    OfficeMiniButton(title: CheinCopy(zh: "分享", en: "Share").text(lang)) {
                        office.report(CheinCopy(zh: "已打开分享，把位置卡发给好友", en: "Share opened — send the location card"), .selection)
                    }
                }
                if shops.isEmpty {
                    OfficeText(copy: CheinCopy(zh: "没有找到商家", en: "No merchants found"), style: .subhead, color: CheinColor.textTertiary, alignment: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, CheinSpace.sectionTop)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(shops) { shop in
                            L09DirShopCard(shop: shop, selected: picked == shop.id) {
                                withAnimation(CheinMotion.glass) { picked = shop.id }
                            }
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text(CheinCopy(zh: "附近商家", en: "Nearby merchants").text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CheinColor.surface.ignoresSafeArea())
        .navigationTitle(CheinCopy(zh: "邀请商家", en: "Invite a merchant").text(lang))
        .officeTitleMode(large: false)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: onClose) {
                    Image(systemName: "xmark").foregroundStyle(CheinColor.textPrimary)
                }
                .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
            }
        }
        .cheinFormDock {
            CheinCapsuleButton(CheinCopy(zh: "下一步", en: "Next").text(lang), haptic: .light) { next = true }
                .disabled(picked == nil)
        }
    }

    private var search: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
            TextField(CheinCopy(zh: "搜索商家", en: "Search merchants").text(lang), text: $query)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .submitLabel(.search)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.hit)
        .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.s))
    }
}

/// `.cdinv-pc`: photo with ★ rating and the select ring, ⓘ to the merchant page, name, distance · category
/// (已合作 for a partner, which can't be picked again).
struct L09DirShopCard: View {
    let shop: L09DirShop
    let selected: Bool
    let onPick: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @State private var taps = 0

    var body: some View {
        Button {
            guard !shop.partner else { return }
            taps += 1
            onPick()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                photo
                VStack(alignment: .leading, spacing: 4) {
                    Text(shop.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                    if shop.partner {
                        HStack(spacing: 5) {
                            Circle().fill(CheinColor.success).frame(width: 6, height: 6)
                            Text(CheinCopy(zh: "已合作", en: "Partner").text(lang))
                        }
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.success)
                    } else {
                        Text("\(shop.distance) · \(shop.category.text(lang))")
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .overlay {
                CheinRadius.continuous(CheinRadius.card)
                    .strokeBorder(selected ? CheinColor.textPrimary : Color.clear, lineWidth: 2)
            }
            .opacity(shop.partner ? 0.6 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(OfficePressStyle())
        .disabled(shop.partner)
        .accessibilityLabel(Text(shop.name.text(lang)))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .cheinHaptic(.selection, trigger: taps)
        .overlay(alignment: .topLeading) {
            Button {
                office.open("play-merchant?id=\(shop.id)")
            } label: {
                Image(systemName: "info.circle")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: 30, height: 30)
                    .background(CheinColor.ground.opacity(0.55), in: Circle())
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(OfficePressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "查看\(shop.name.zh)", en: "Open \(shop.name.en)").text(lang)))
            .padding(2)
        }
    }

    private var photo: some View {
        CheinPicture(shop.photo)
            .frame(maxWidth: .infinity)
            .frame(height: 132)
            .clipped()
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 3) {
                    Image(systemName: "star.fill")
                    Text(shop.rating)
                }
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(CheinColor.ground.opacity(0.55), in: Capsule())
                .padding(CheinRadius.xs)
            }
            .overlay(alignment: .topTrailing) {
                ZStack {
                    Circle()
                        .strokeBorder(CheinColor.textPrimary.opacity(0.8), lineWidth: 1.5)
                        .background(Circle().fill(selected ? CheinColor.textPrimary : Color.clear))
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.ground)
                    }
                }
                .frame(width: 22, height: 22)
                .padding(CheinRadius.s)
                .opacity(shop.partner ? 0 : 1)
                .accessibilityHidden(true)
            }
            .accessibilityHidden(true)
    }
}

// MARK: - 邀请商家 form (forms-1219g `club-director`: f-empty · f-focused · f-filled · f-error · f-loading)

struct L09DirInviteForm: View {
    /// f-empty · f-focused · f-filled · f-error · f-loading, or `merchant-confirm` (f-filled with the confirm card up).
    let initial: String
    var presetShop: L09DirShop?
    /// The director's own page (CheinHost f-states): back + help in the bar. Pushed in the invite sheet: system back.
    let asPage: Bool
    let onBack: () -> Void
    let onSent: () -> Void

    @State private var shop: String?
    @State private var shopCode: String?
    @State private var stop: String?
    @State private var price: String
    @State private var message: String
    @State private var forcedError: Bool
    @State private var loading: Bool
    @State private var confirming: Bool
    @State private var helpOpen = false
    @State private var pickShop = false
    @State private var pickStop = false
    @FocusState private var priceFocused: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.office) private var office
    @Environment(\.cheinPushedPage) private var pushed

    init(initial: String, presetShop: L09DirShop? = nil, asPage: Bool, onBack: @escaping () -> Void, onSent: @escaping () -> Void) {
        self.initial = initial
        self.presetShop = presetShop
        self.asPage = asPage
        self.onBack = onBack
        self.onSent = onSent
        let filled = !["f-empty", "f-focused"].contains(initial)
        #if DEBUG
        let sampleShop: String? = filled ? "拾光咖啡" : nil
        let sampleStop: String? = filled ? "第 3 站 · 老码头" : nil
        let samplePrice = initial == "f-error" ? "0.005" : (filled ? "18" : "")
        let sampleMessage = filled ? "周三晚 8 人包团，19:30 前后到店" : ""
        #else
        let sampleShop: String? = nil
        let sampleStop: String? = nil
        let samplePrice = ""
        let sampleMessage = ""
        #endif
        _shop = State(initialValue: presetShop?.name.zh ?? sampleShop)
        _shopCode = State(initialValue: presetShop?.distance ?? (sampleShop == nil ? nil : "120 m"))
        _stop = State(initialValue: sampleStop)
        _price = State(initialValue: samplePrice)
        _message = State(initialValue: sampleMessage)
        _forcedError = State(initialValue: initial == "f-error")
        _loading = State(initialValue: initial == "f-loading")
        _confirming = State(initialValue: initial == "merchant-confirm")
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    private static let priceRule = CheinFieldRule(pattern: .amount, message: CheinCopy(zh: "金额格式不对", en: "Check the amount"))

    private var priceValid: Bool {
        guard Self.priceRule.isValid(price), let value = Double(price.replacingOccurrences(of: " ", with: "")) else { return false }
        return value > 0
    }

    private var valid: Bool { shop != nil && stop != nil && priceValid && !forcedError }

    private var shopOptions: [CheinPickerOption] {
        L09DirMerchantFixture.shops.map { CheinPickerOption(id: $0.id, title: $0.name.text(lang), code: $0.distance) }
    }

    private var selectedShopID: String? {
        shopOptions.first(where: { $0.title == shop })?.id
    }

    private var stopOptions: [CheinPickerOption] {
        L09DirMerchantFixture.formStops.map { CheinPickerOption(title: $0.text(lang)) }
    }

    var body: some View {
        CheinFormPage(t("邀请商家", "Invite a merchant"), subtitle: t("外滩夜行 · 霓虹拾光 · 8月2日 – 8月16日", "Bund Night Walk · Neon Glow · Aug 2 – Aug 16")) {
            CheinPickerField(t("商家", "Merchant"), value: shop, code: shopCode) { pickShop = true }
            CheinPickerField(t("站点", "Stop"), value: stop) { pickStop = true }
            CheinTextField(
                t("每人结算价", "Settlement per player"),
                text: $price,
                helper: t("玩家核销一次结算一次", "Settled once per player redemption"),
                rule: Self.priceRule,
                error: forcedError ? t("金额格式不对", "Check the amount") : nil,
                prefix: "¥",
                keyboard: .decimal,
                focus: $priceFocused
            )
            CheinTextField(t("留言（选填）", "Message (optional)"), text: $message, limit: 200, rule: .optional, multiline: true)
        } dock: {
            CheinCapsuleButton(t("发送邀请", "Send invitation"), isLoading: loading) { confirming = true }
                .disabled(!valid && !loading)
        }
        .onChange(of: price) { _, _ in forcedError = false }
        .navigationTitle("")
        .officeTitleMode(large: false)
        .toolbar {
            if asPage && !pushed {
                ToolbarItem(placement: .officeLead) {
                    CheinBackButton { onBack() }
                }
            }
            ToolbarItem(placement: .officeTrail) {
                CheinHelpButton { helpOpen = true }
            }
        }
        .onAppear { if initial == "f-focused" { priceFocused = true } }
        .cheinConfirmCard(
            isPresented: $confirming,
            spec: CheinConfirmSpec(
                title: t("把邀请发给这家商家？", "Send the invitation to this merchant?"),
                value: shop ?? "",
                badge: t("店", "Shop"),
                legal: t("商家接受后，这一站会显示「到店可核销」。", "Once the merchant accepts, this stop shows “Redeem in store”."),
                confirm: t("发送", "Send"),
                back: t("返回", "Go back")
            )
        ) { send() }
        .cheinInfoSheet(
            isPresented: $helpOpen,
            title: t("商家怎么结算", "How merchants are paid"),
            message: t("玩家到店核销后，按每人结算价由城瘾月结给商家；App 内不发生转账。", "After players redeem in store, Chein pays the merchant monthly at the per-player price; no money moves in the app."),
            button: t("知道了", "Got it")
        )
        .cheinSheet(isPresented: $pickShop, kind: .tall) {
            CheinSearchSheet(title: t("附近商家", "Nearby merchants"), options: shopOptions, selectedID: selectedShopID) { option in
                shop = option.title
                shopCode = option.code
                pickShop = false
            }
        }
        .cheinSheet(isPresented: $pickStop, kind: .tall) {
            CheinSearchSheet(title: t("选择站点", "Choose a stop"), options: stopOptions, selectedID: stop, searchable: false) { option in
                stop = option.title
                pickStop = false
            }
        }
    }

    private func send() {
        confirming = false
        loading = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: OfficeWait.submit)
            loading = false
            office.report(CheinCopy(zh: "邀请已发送", en: "Invitation sent"), .success)
            onSent()
        }
    }
}
