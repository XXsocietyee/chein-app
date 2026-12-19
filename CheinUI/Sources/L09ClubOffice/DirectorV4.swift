import CheinDesign
import CheinRoute
import SwiftUI

// v4 (owner 12-19, `CheinFeature.v4Review1219`): club-director 商家 as a D sheet with 邀请商家 (pick merchant → stop →
// 邀约承接 → 发出邀约; invited / accepted / declined / expired / withdrawn, 撤回 A alert), 更多 with 允许队员广播, and the
// 队伍与答题 entry (club-live-board). Prototype: proto/pages/clubs-b/club-director.js (branch proto/integrated-1218, § R2-3).
// Words: mini-program pages/topic/components/project-host (招商 drawer), pages/coop (invite statuses).
//
// Endpoints (not wired yet — the console itself has no live provider): POST api/project/home (host.recruitChapters,
// host.recruit), POST api/merchant/chapter-application/invitable (nearby merchants), .../invite (send),
// .../invite/revoke (withdraw), .../owner-list (invitation log), .../audit (confirm an application).
// Missing: the director switch 允许队员广播 (no field, no endpoint). See handoff/NATIVE-V4-PLAY.md.

/// What the merchants sheet reads and writes. No live implementation yet: the Debug review build uses `L09DirV4Sample`.
@MainActor
public protocol L09DirectorRecruitData: AnyObject {
    func l09Recruit(topicID: Int) async -> CheinLoad<L09DirRecruitRead>
    func l09Invite(chapterID: Int, merchantMemberID: Int) async -> Bool
    func l09Revoke(applicationID: Int) async -> Bool
    func l09ConfirmApplication(applicationID: Int) async -> Bool
}

public struct L09DirRecruitRead: Sendable, Equatable {
    public init() {}
}

struct L09DirStop: Identifiable, Equatable {
    let id: String
    let no: Int
    let name: CheinCopy
    let tier: CheinCopy
    let terms: CheinCopy
    var taker: CheinCopy?
    var contact: String?
}

struct L09DirShop: Identifiable, Equatable {
    let id: String
    let initial: String
    let name: CheinCopy
    let sub: CheinCopy
    var partner = false
}

enum L09DirInviteStatus: Equatable {
    case invited, accepted, declined, withdrawn, expired

    var label: CheinCopy {
        switch self {
        case .invited: CheinCopy(zh: "已邀请", en: "Invited")
        case .accepted: CheinCopy(zh: "已接受", en: "Accepted")
        case .declined: CheinCopy(zh: "已拒绝", en: "Declined")
        case .withdrawn: CheinCopy(zh: "已撤回", en: "Withdrawn")
        case .expired: CheinCopy(zh: "已过期", en: "Expired")
        }
    }

    var tone: L09DirTone {
        switch self {
        case .invited: .warn
        case .accepted: .ok
        default: .plain
        }
    }
}

struct L09DirInvite: Identifiable, Equatable {
    let id: String
    let shop: String
    let stop: String
    var status: L09DirInviteStatus
    var when: CheinCopy
}

/// club-director.js STOPS / SHOPS / INV (prototype sample, Debug review only).
@MainActor
final class L09DirRecruit: ObservableObject {
    static let deadline = CheinCopy(zh: "8月30日", en: "Aug 30")

    @Published var stops: [L09DirStop] = [
        L09DirStop(id: "s1", no: 1, name: CheinCopy(zh: "老巷口咖啡", en: "Old Lane Café"), tier: CheinCopy(zh: "权益", en: "Perk"),
                   terms: CheinCopy(zh: "到店玩家饮品 9 折，每人 1 次", en: "10% off drinks for players, once each"),
                   taker: CheinCopy(zh: "拾光咖啡", en: "Shiguang Coffee"), contact: "陈姐 · 138****5621"),
        L09DirStop(id: "s2", no: 2, name: CheinCopy(zh: "老码头补给站", en: "Old Wharf supply stop"), tier: CheinCopy(zh: "计酬", en: "Paid"),
                   terms: CheinCopy(zh: "每核销 1 位玩家 ¥8", en: "¥8 per verified player"),
                   taker: CheinCopy(zh: "老码头补给站", en: "Old Wharf supply stop"), contact: "阿强 · 186****2210"),
        L09DirStop(id: "s3", no: 3, name: CheinCopy(zh: "钟楼下", en: "Under the clock tower"), tier: CheinCopy(zh: "权益", en: "Perk"),
                   terms: CheinCopy(zh: "到店玩家送一杯热饮", en: "A free hot drink for players")),
        L09DirStop(id: "s4", no: 4, name: CheinCopy(zh: "苏河湾", en: "Suhe Bay"), tier: CheinCopy(zh: "引流", en: "Traffic"),
                   terms: CheinCopy(zh: "不结算，只把玩家带到店里", en: "No payout — players are sent to the shop")),
    ]
    let shops: [L09DirShop] = [
        L09DirShop(id: "m0", initial: "拾", name: CheinCopy(zh: "拾光咖啡", en: "Shiguang Coffee"), sub: CheinCopy(zh: "咖啡 · 已承接第 1 站", en: "Café · already takes stop 1"), partner: true),
        L09DirShop(id: "m1", initial: "街", name: CheinCopy(zh: "街角酒馆", en: "Corner Tavern"), sub: CheinCopy(zh: "酒馆 · 离第 3 站 80 米", en: "Bar · 80 m from stop 3")),
        L09DirShop(id: "m2", initial: "夜", name: CheinCopy(zh: "夜泊小馆", en: "Night Mooring Bistro"), sub: CheinCopy(zh: "餐馆 · 离第 4 站 150 米", en: "Bistro · 150 m from stop 4")),
        L09DirShop(id: "m3", initial: "渡", name: CheinCopy(zh: "渡口书店", en: "Ferry Bookshop"), sub: CheinCopy(zh: "书店 · 离第 4 站 220 米", en: "Bookshop · 220 m from stop 4")),
        L09DirShop(id: "m4", initial: "幸", name: CheinCopy(zh: "幸会咖啡", en: "Xinghui Coffee"), sub: CheinCopy(zh: "咖啡 · 离第 3 站 300 米", en: "Café · 300 m from stop 3")),
        L09DirShop(id: "m5", initial: "苏", name: CheinCopy(zh: "苏河面馆", en: "Suhe Noodles"), sub: CheinCopy(zh: "面馆 · 离第 4 站 90 米", en: "Noodles · 90 m from stop 4")),
    ]
    @Published var invites: [L09DirInvite] = [
        L09DirInvite(id: "i1", shop: "m1", stop: "s3", status: .invited, when: CheinCopy(zh: "今天 10:12 发出", en: "Sent today 10:12")),
        L09DirInvite(id: "i2", shop: "m2", stop: "s4", status: .declined, when: CheinCopy(zh: "昨天 21:40 回复", en: "Replied yesterday 21:40")),
        L09DirInvite(id: "i3", shop: "m3", stop: "s4", status: .expired, when: CheinCopy(zh: "8月28日 发出", en: "Sent Aug 28")),
        L09DirInvite(id: "i0", shop: "m0", stop: "s1", status: .accepted, when: CheinCopy(zh: "8月20日 接受", en: "Accepted Aug 20")),
    ]
    /// 收到的申请 (one; the mini-program confirms it in the drawer).
    @Published var application: (shop: String, stop: String)? = ("m5", "s4")
    /// 允许队员广播 (on by default) and the other 更多 switches.
    @Published var playerBroadcast = true
    @Published var openToMerchants = true
    @Published var pinned = false
    @Published var membersOnly = false

    func shop(_ id: String) -> L09DirShop? { shops.first { $0.id == id } }
    func stop(_ id: String) -> L09DirStop? { stops.first { $0.id == id } }
    func pending(_ stopID: String) -> L09DirInvite? { invites.first { $0.stop == stopID && $0.status == .invited } }

    enum StopState { case taken, invited, open }

    func state(_ stop: L09DirStop) -> StopState {
        if stop.taker != nil { return .taken }
        return pending(stop.id) != nil ? .invited : .open
    }

    func stopLabel(_ stop: L09DirStop) -> CheinCopy {
        CheinCopy(zh: "第 \(stop.no) 站 · \(stop.name.zh)", en: "Stop \(stop.no) · \(stop.name.en)")
    }

    func send(shop: String, stop: String) {
        invites.insert(L09DirInvite(id: "i\(invites.count + 10)", shop: shop, stop: stop, status: .invited,
                                    when: CheinCopy(zh: "刚刚发出", en: "Sent just now")), at: 0)
    }

    func withdraw(_ id: String) {
        guard let index = invites.firstIndex(where: { $0.id == id }) else { return }
        invites[index].status = .withdrawn
        invites[index].when = CheinCopy(zh: "刚刚撤回", en: "Withdrawn just now")
    }

    func confirmApplication() -> CheinCopy? {
        guard let application, let index = stops.firstIndex(where: { $0.id == application.stop }), let shop = shop(application.shop) else { return nil }
        stops[index].taker = shop.name
        stops[index].contact = "老苏 · 139****7730"
        self.application = nil
        let label = stopLabel(stops[index])
        return CheinCopy(zh: "已确认 \(shop.name.zh) 承接\(label.zh)", en: "\(shop.name.en) now takes \(label.en)")
    }
}

enum L09DirV4Sheet: String, Identifiable {
    case merchants, more
    var id: String { rawValue }
}

/// The 商家 / 更多 / 队伍与答题 shortcuts under the console head (prototype `cdirect-rounds`).
struct L09DirV4Rounds: View {
    let offline: Bool
    @StateObject private var recruit = L09DirRecruit()
    @State private var sheet: L09DirV4Sheet?
    @Environment(\.office) private var office
    @Environment(\.officeParams) private var params
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            round(CheinCopy(zh: "商家", en: "Merchants"), "storefront") { sheet = .merchants }
            round(CheinCopy(zh: "队伍与答题", en: "Teams & answers"), "person.3.sequence") {
                var query = "?state=normal"
                for key in ["clubId", "topicId", "activityId"] { if let value = params[key] { query += "&\(key)=\(value)" } }
                office.open(CheinLink.to("club-live-board") + query)
            }
            round(CheinCopy(zh: "更多", en: "More"), "ellipsis.circle") { sheet = .more }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .opacity(offline ? 0.4 : 1)
        .disabled(offline)
        .clubSheet(item: $sheet, kind: { _ in .tall }) { item in
            switch item {
            case .merchants: L09DirMerchantsSheet(recruit: recruit)
            case .more: L09DirMoreSheet(recruit: recruit)
            }
        }
    }

    private func round(_ title: CheinCopy, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: symbol)
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: Circle())
                    .accessibilityHidden(true)
                Text(title.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(OfficePressStyle())
        .accessibilityLabel(Text(title.text(lang)))
    }
}

// MARK: - 商家 (D)

struct L09DirMerchantsSheet: View {
    @ObservedObject var recruit: L09DirRecruit
    @State private var inviting: L09DirInviteFlow?
    @State private var withdrawID: String?
    @State private var asking = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    var body: some View {
        OfficeTallSheet(title: CheinCopy(zh: "商家", en: "Merchants"), subtitle: L09DirFixture.title) {
            summary
            L09DirGroupTitle(copy: CheinCopy(zh: "站点", en: "Stops"), inset: false)
            VStack(spacing: 0) {
                ForEach(recruit.stops) { stop in stopRow(stop) }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            if let application = recruit.application, let shop = recruit.shop(application.shop), let stop = recruit.stop(application.stop) {
                L09DirGroupTitle(copy: CheinCopy(zh: "收到的申请", en: "Applications received"), inset: false)
                line(title: shop.name, sub: CheinCopy(zh: "申请 \(recruit.stopLabel(stop).zh)", en: "Applied for \(recruit.stopLabel(stop).en)")) {
                    OfficeMiniButton(title: CheinCopy(zh: "确认", en: "Confirm").text(lang)) {
                        if let done = recruit.confirmApplication() { office.report(done, .success) }
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            L09DirGroupTitle(copy: CheinCopy(zh: "定向邀请", en: "Direct invitations"), inset: false)
            VStack(spacing: 0) {
                ForEach(recruit.invites) { invite in inviteRow(invite) }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            OfficeText(copy: CheinCopy(zh: "联系方式在商家接受合作后才下发；未确认的商家不展示手机号。",
                                       en: "Contact details are shared only after a merchant accepts; unconfirmed merchants show no phone number."),
                       style: .footnote, color: CheinColor.textTertiary)
        } dock: {
            VStack(spacing: CheinRadius.xs) {
                CheinButton(CheinCopy(zh: "邀请商家", en: "Invite a merchant").text(lang), haptic: .light) { inviting = L09DirInviteFlow(stop: nil) }
                OfficeText(copy: CheinCopy(zh: "招商截止 \(L09DirRecruit.deadline.zh) · 截止前没回复的邀约会过期",
                                           en: "Recruiting closes \(L09DirRecruit.deadline.en) · invitations without a reply expire then"),
                           style: .caption, color: CheinColor.textTertiary, alignment: .center)
            }
        }
        .sheet(item: $inviting) { flow in
            L09DirInviteSheet(recruit: recruit, flow: flow) { sent in
                inviting = nil
                if sent { office.report(CheinCopy(zh: "已发出邀约，等对方确认", en: "Invitation sent — waiting for the merchant"), .success) }
            }
            .cheinPresentation(.tall)
        }
        .officeAlert(isPresented: $asking) {
            OfficeDialog(
                title: CheinCopy(zh: "撤回协作邀约？", en: "Withdraw the invitation?"),
                message: CheinCopy(zh: "对方会收到撤回通知。撤回后这一站可以再邀其他商家。", en: "The merchant is told it was withdrawn. You can then invite another merchant for this stop."),
                confirm: CheinCopy(zh: "撤回", en: "Withdraw"),
                destructive: true,
                cancelTitle: CheinCopy(zh: "再想想", en: "Not now"),
                onConfirm: {
                    asking = false
                    if let withdrawID { recruit.withdraw(withdrawID) }
                    office.report(CheinCopy(zh: "已撤回邀约", en: "Invitation withdrawn"), .success)
                }
            )
        }
    }

    private var summary: some View {
        let taken = recruit.stops.filter { $0.taker != nil }.count
        let open = recruit.stops.filter { recruit.state($0) == .open }.count
        return HStack(spacing: CheinRadius.xs) {
            OfficeStat(value: "\(taken)/\(recruit.stops.count)", label: CheinCopy(zh: "已招站点", en: "Stops taken").text(lang))
            OfficeStat(value: "\(recruit.application == nil ? 0 : 1)", label: CheinCopy(zh: "待处理申请", en: "Applications").text(lang))
            OfficeStat(value: "\(open)", label: CheinCopy(zh: "还没人接", en: "Still open").text(lang))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "招商概况", en: "Recruiting summary").text(lang)))
    }

    @ViewBuilder private func stopRow(_ stop: L09DirStop) -> some View {
        switch recruit.state(stop) {
        case .taken:
            line(title: recruit.stopLabel(stop), sub: CheinCopy(zh: "\(stop.taker?.zh ?? "") · \(stop.contact ?? "")", en: "\(stop.taker?.en ?? "") · \(stop.contact ?? "")")) {
                status(CheinCopy(zh: "已承接", en: "Taken"), .ok)
            }
        case .invited:
            let name = recruit.pending(stop.id).flatMap { recruit.shop($0.shop) }?.name ?? CheinCopy(zh: "", en: "")
            line(title: recruit.stopLabel(stop), sub: CheinCopy(zh: "已邀请 \(name.zh)，待对方确认", en: "Invited \(name.en), waiting for a reply")) {
                status(CheinCopy(zh: "已邀请", en: "Invited"), .warn)
            }
        case .open:
            line(title: recruit.stopLabel(stop), sub: CheinCopy(zh: "\(stop.tier.zh) · \(stop.terms.zh)", en: "\(stop.tier.en) · \(stop.terms.en)")) {
                OfficeMiniButton(title: CheinCopy(zh: "邀请商家", en: "Invite").text(lang), prominent: false) {
                    inviting = L09DirInviteFlow(stop: stop.id)
                }
                .accessibilityLabel(Text(CheinCopy(zh: "为第 \(stop.no) 站邀请商家", en: "Invite a merchant for stop \(stop.no)").text(lang)))
            }
        }
    }

    @ViewBuilder private func inviteRow(_ invite: L09DirInvite) -> some View {
        if let shop = recruit.shop(invite.shop), let stop = recruit.stop(invite.stop) {
            let label = recruit.stopLabel(stop)
            let open = recruit.state(stop) == .open
            switch invite.status {
            case .invited:
                line(title: shop.name, sub: CheinCopy(zh: "\(label.zh) · \(invite.when.zh) · \(L09DirRecruit.deadline.zh)招商截止前没回复就过期",
                                                       en: "\(label.en) · \(invite.when.en) · expires if there is no reply by \(L09DirRecruit.deadline.en)"), initial: shop.initial) {
                    status(invite.status.label, invite.status.tone)
                    OfficeMiniButton(title: CheinCopy(zh: "撤回", en: "Withdraw").text(lang), prominent: false) {
                        withdrawID = invite.id
                        asking = true
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "撤回协作邀约", en: "Withdraw the invitation").text(lang)))
                }
            case .declined:
                line(title: shop.name, sub: CheinCopy(zh: "\(label.zh) · 对方已拒绝，可再邀其他商家。", en: "\(label.en) · Declined. You can invite another merchant."), initial: shop.initial) {
                    status(invite.status.label, invite.status.tone)
                    if open {
                        OfficeMiniButton(title: CheinCopy(zh: "再邀别人", en: "Invite another").text(lang), prominent: false) { inviting = L09DirInviteFlow(stop: stop.id) }
                    }
                }
            case .expired:
                line(title: shop.name, sub: CheinCopy(zh: "\(label.zh) · 招商截止前没回复，邀约已过期", en: "\(label.en) · No reply before the deadline — expired"), initial: shop.initial) {
                    status(invite.status.label, invite.status.tone)
                    if open {
                        OfficeMiniButton(title: CheinCopy(zh: "再邀一次", en: "Invite again").text(lang), prominent: false) {
                            inviting = L09DirInviteFlow(stop: stop.id, shop: shop.id, step: 3)
                        }
                    }
                }
            case .withdrawn:
                line(title: shop.name, sub: CheinCopy(zh: "\(label.zh) · 你已撤回", en: "\(label.en) · You withdrew it"), initial: shop.initial) {
                    status(invite.status.label, invite.status.tone)
                }
            case .accepted:
                line(title: shop.name, sub: CheinCopy(zh: "\(label.zh) · \(invite.when.zh)", en: "\(label.en) · \(invite.when.en)"), initial: shop.initial) {
                    status(invite.status.label, invite.status.tone)
                }
            }
        }
    }

    private func status(_ copy: CheinCopy, _ tone: L09DirTone) -> some View {
        Text(copy.text(lang))
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(tone.color)
    }

    private func line<Trailing: View>(title: CheinCopy, sub: CheinCopy, initial: String? = nil, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            if let initial {
                OfficeMark(name: initial, diameter: CheinSpace.hit)
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                OfficeText(copy: title, style: .body, weight: .semibold)
                OfficeText(copy: sub, style: .footnote, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: CheinRadius.xs) { trailing() }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight)
    }
}

// MARK: - 邀请商家 (D, stacked): ① 选商家 → ② 选站点 → ③ 邀约承接

struct L09DirInviteFlow: Identifiable {
    let id = UUID()
    var stop: String?
    var shop: String?
    var step = 1
    var fromStop: Bool { stop != nil }
}

struct L09DirInviteSheet: View {
    @ObservedObject var recruit: L09DirRecruit
    @State var flow: L09DirInviteFlow
    let onDone: (Bool) -> Void
    @State private var query = ""
    @State private var sending = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang
    private let presetStop: Bool

    init(recruit: L09DirRecruit, flow: L09DirInviteFlow, onDone: @escaping (Bool) -> Void) {
        self.recruit = recruit
        self._flow = State(initialValue: flow)
        self.onDone = onDone
        self.presetStop = flow.stop != nil
    }

    var body: some View {
        OfficeTallSheet(title: CheinCopy(zh: "邀请商家", en: "Invite a merchant")) {
            steps
            if flow.step > 1 {
                Button {
                    flow.step = flow.step == 3 && !presetStop ? 2 : 1
                    if flow.step == 1 && !presetStop { flow.stop = nil }
                } label: {
                    Label(CheinCopy(zh: "上一步", en: "Back").text(lang), systemImage: "chevron.left")
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(OfficePressStyle())
            }
            switch flow.step {
            case 1: pickShop
            case 2: pickStop
            default: confirm
            }
        } dock: {
            switch flow.step {
            case 1:
                CheinButton(CheinCopy(zh: "下一步", en: "Next").text(lang), enabled: flow.shop != nil) {
                    flow.step = flow.stop != nil ? 3 : 2
                }
            case 2:
                CheinButton(CheinCopy(zh: "下一步", en: "Next").text(lang), enabled: flow.stop != nil) { flow.step = 3 }
            default:
                CheinButton(sending ? CheinCopy(zh: "正在发出…", en: "Sending…").text(lang) : CheinCopy(zh: "发出邀约", en: "Send invitation").text(lang),
                            enabled: !sending, haptic: .success) { send() }
            }
        }
    }

    private var steps: some View {
        let names = [CheinCopy(zh: "选商家", en: "Merchant"), CheinCopy(zh: "选站点", en: "Stop"), CheinCopy(zh: "发出邀约", en: "Send")]
        return HStack(spacing: CheinRadius.s) {
            ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                let number = index + 1
                HStack(spacing: CheinRadius.xs) {
                    Text(number < flow.step ? "✓" : "\(number)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(number == flow.step ? CheinColor.primaryText : CheinColor.textPrimary)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(number == flow.step ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Circle())
                    Text(name.text(lang))
                        .font(.chein(.footnote, weight: number == flow.step ? .semibold : .regular))
                        .foregroundStyle(number <= flow.step ? CheinColor.textPrimary : CheinColor.textTertiary)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "第 \(flow.step) 步，共 3 步", en: "Step \(flow.step) of 3").text(lang)))
    }

    @ViewBuilder private var pickShop: some View {
        let header = flow.stop.flatMap { recruit.stop($0) }.map { CheinCopy(zh: "为「\($0.name.zh)」找商家", en: "Find a merchant for “\($0.name.en)”") }
            ?? CheinCopy(zh: "附近商家", en: "Nearby merchants")
        HStack(spacing: CheinRadius.s) {
            OfficeText(copy: header, style: .subhead, weight: .semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
            OfficeMiniButton(title: CheinCopy(zh: "招商码", en: "Recruit code").text(lang), prominent: false) {
                office.report(CheinCopy(zh: "已打开这一站的招商码", en: "Showing this stop’s recruit code"), .selection)
            }
            OfficeMiniButton(title: CheinCopy(zh: "发给好友", en: "Send to a friend").text(lang), prominent: false) {
                office.report(CheinCopy(zh: "已打开分享，把位置卡发给好友", en: "Share opened — send the location card"), .selection)
            }
        }
        TextField(CheinCopy(zh: "搜索商家名称", en: "Search merchants").text(lang), text: $query)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .cheinFieldBackground(CheinRadius.continuous(CheinRadius.m))
        let key = query.trimmingCharacters(in: .whitespaces).lowercased()
        let list = recruit.shops.filter { key.isEmpty || "\($0.name.zh) \($0.name.en)".lowercased().contains(key) }
        if list.isEmpty {
            OfficeText(copy: CheinCopy(zh: "附近暂时没有可以邀约的商家", en: "No merchants nearby to invite right now"),
                       style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinSpace.titleToContent)
        } else {
            VStack(spacing: CheinRadius.xs) {
                ForEach(list) { shop in
                    let dup = flow.stop.map { stop in recruit.invites.contains { $0.shop == shop.id && $0.stop == stop && $0.status == .invited } } ?? false
                    let off = shop.partner || dup
                    L09DirChoice(
                        title: shop.name,
                        detail: dup ? CheinCopy(zh: "已邀请过这一站，等对方回复", en: "Already invited for this stop") : shop.sub,
                        selected: flow.shop == shop.id
                    ) {
                        guard !off else { return }
                        flow.shop = shop.id
                    }
                    .opacity(off ? 0.45 : 1)
                    .disabled(off)
                }
            }
        }
        OfficeText(copy: CheinCopy(zh: "还没上平台的店铺：出这一站的招商码，或把位置卡发给好友。", en: "Shops not on the platform yet: show this stop’s recruit code, or send the location card to a friend."),
                   style: .footnote, color: CheinColor.textTertiary)
    }

    @ViewBuilder private var pickStop: some View {
        let shopName = flow.shop.flatMap { recruit.shop($0) }?.name ?? CheinCopy(zh: "", en: "")
        L09DirGroupTitle(copy: CheinCopy(zh: "给 \(shopName.zh) 选一站", en: "Pick a stop for \(shopName.en)"), inset: false)
        VStack(spacing: CheinRadius.xs) {
            ForEach(recruit.stops) { stop in
                let state = recruit.state(stop)
                if state == .open {
                    L09DirChoice(title: recruit.stopLabel(stop), detail: CheinCopy(zh: "\(stop.tier.zh) · \(stop.terms.zh)", en: "\(stop.tier.en) · \(stop.terms.en)"),
                                 selected: flow.stop == stop.id) { flow.stop = stop.id }
                } else {
                    L09DirChoice(title: recruit.stopLabel(stop),
                                 detail: state == .taken
                                    ? CheinCopy(zh: "\(stop.taker?.zh ?? "") 已承接", en: "\(stop.taker?.en ?? "") takes it")
                                    : CheinCopy(zh: "已邀请，等对方回复或撤回后再邀", en: "Invited — wait for a reply or withdraw first")) {}
                        .disabled(true)
                        .opacity(0.45)
                }
            }
        }
        OfficeText(copy: CheinCopy(zh: "只有还没人接、也没有在等回复的站可以邀请。", en: "Only stops nobody takes and with no invitation waiting can be picked."),
                   style: .footnote, color: CheinColor.textTertiary)
    }

    @ViewBuilder private var confirm: some View {
        if let shop = flow.shop.flatMap({ recruit.shop($0) }), let stop = flow.stop.flatMap({ recruit.stop($0) }) {
            L09DirGroupTitle(copy: CheinCopy(zh: "邀约承接", en: "Invitation to take the stop"), inset: false)
            HStack(spacing: CheinRadius.s) {
                OfficeMark(name: shop.initial, diameter: CheinSpace.hit)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    OfficeText(copy: shop.name, style: .body, weight: .semibold)
                    OfficeText(copy: recruit.stopLabel(stop), style: .footnote, color: CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            L09DirGroupTitle(copy: CheinCopy(zh: "这一站的合作方式", en: "Terms for this stop"), inset: false)
            HStack {
                OfficeText(copy: stop.terms, style: .body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(stop.tier.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, CheinRadius.xs / 2)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            L09DirGroupTitle(copy: CheinCopy(zh: "有效期", en: "Valid until"), inset: false)
            OfficeKV(key: CheinCopy(zh: "招商截止前有效", en: "Until recruiting closes").text(lang), value: L09DirRecruit.deadline.text(lang))
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            OfficeText(copy: CheinCopy(zh: "写的就是这一站的档位和条件（只读）；商家只能接受或拒绝，不能换档。截止前没回复会过期。",
                                       en: "The invitation carries this stop’s tier and terms as they are (read-only); the merchant can only accept or decline. It expires if there is no reply by the deadline."),
                       style: .footnote, color: CheinColor.textTertiary)
        }
    }

    private func send() {
        guard !sending, let shop = flow.shop, let stop = flow.stop else { return }
        sending = true
        Task { @MainActor in
            // Review sample: no server write (api/merchant/chapter-application/invite is not wired yet).
            try? await Task.sleep(nanoseconds: 650_000_000)
            recruit.send(shop: shop, stop: stop)
            sending = false
            onDone(true)
        }
    }
}

// MARK: - 更多 (D) with 现场 → 允许队员广播

struct L09DirMoreSheet: View {
    @ObservedObject var recruit: L09DirRecruit
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    var body: some View {
        OfficeTallSheet(title: CheinCopy(zh: "更多", en: "More")) {
            VStack(spacing: 0) {
                link(CheinCopy(zh: "编辑主题内容", en: "Edit topic"), CheinCopy(zh: "名称、封面、剧情、日期、票价都在编辑主题页改。", en: "Name, cover, story, dates and prices are edited on the topic page."))
                link(CheinCopy(zh: "剧情与玩法", en: "Story and play"), CheinCopy(zh: "看这条路线有几章几站、玩法配没配。", en: "See the chapters, stops and play set-up of this route."))
                link(CheinCopy(zh: "核销台账", en: "Redemption ledger"), CheinCopy(zh: "按团看报名与核销，能清退退款。", en: "Sign-ups and redemptions by group, with refunds."))
                link(CheinCopy(zh: "场次管理", en: "Sessions"), CheinCopy(zh: "加日期、改未来场次、取消本场。", en: "Add dates, change future sessions, cancel this one."))
                link(CheinCopy(zh: "退出与暂停规则", en: "Leave and pause rules"), CheinCopy(zh: "玩家退出、队长移交、暂停与退款的判据。", en: "How leaving, leader hand-over, pauses and refunds are decided."))
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            L09DirGroupTitle(copy: CheinCopy(zh: "开放商家对接", en: "Merchant partners"), inset: false)
            toggle(CheinCopy(zh: "开放商家承接", en: "Open to merchants"), CheinCopy(zh: "关掉后本主题不再出现在商家的可承接列表里。", en: "When off, merchants no longer see this topic in their list."), $recruit.openToMerchants)
            L09DirGroupTitle(copy: CheinCopy(zh: "现场", en: "On site"), inset: false)
            toggle(CheinCopy(zh: "允许队员广播", en: "Allow player broadcasts"),
                   CheinCopy(zh: "队员能给自己的队伍或本场发一句话；关掉后只有你和队长能发。", en: "Players can send a line to their team or the session; when off, only you and the leaders can."),
                   $recruit.playerBroadcast)
                .accessibilityIdentifier("director.v4.playerBroadcast")
            L09DirGroupTitle(copy: CheinCopy(zh: "在俱乐部页的展示", en: "On the club page"), inset: false)
            toggle(CheinCopy(zh: "置顶在俱乐部主页", en: "Pin on the club page"), CheinCopy(zh: "俱乐部页「活动」tab 里排在最前。", en: "First in the club page’s Events tab."), $recruit.pinned)
            toggle(CheinCopy(zh: "只对成员可见", en: "Members only"), CheinCopy(zh: "开启后非成员看不到这条主题。", en: "When on, non-members can’t see this topic."), $recruit.membersOnly)
            OfficeText(copy: CheinCopy(zh: "只是想让它不再露出的话，下架就够了 —— 下架在编辑主题页。", en: "To just hide it, unlisting is enough — that is on the edit page."),
                       style: .footnote, color: CheinColor.textTertiary)
        } dock: {
            EmptyView()
        }
    }

    private func link(_ title: CheinCopy, _ sub: CheinCopy) -> some View {
        L09DirRow(title: title, subtitle: sub) {
            office.report(CheinCopy(zh: "\(title.zh) · 审阅版暂不跳转", en: "\(title.en) · not linked in the review build"), .selection)
        }
    }

    private func toggle(_ title: CheinCopy, _ sub: CheinCopy, _ isOn: Binding<Bool>) -> some View {
        HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                OfficeText(copy: title, style: .body, weight: .semibold)
                OfficeText(copy: sub, style: .footnote, color: CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle(title.text(lang), isOn: isOn)
                .labelsHidden()
                .tint(CheinColor.success)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}
