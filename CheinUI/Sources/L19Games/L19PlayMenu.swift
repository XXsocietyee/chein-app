import CheinDesign
import CheinRoute
import MapKit
import SwiftUI

/// The play-session review states drawn over the embedded theme-world game (proto gameplay/zz-team-broadcast.js and
/// zzz-1219c-play-menu.js): the glass 广播 pill and a received broadcast pinned on top, plus the sheets each state opens —
/// broadcast (compose), menu / menu-free / contact / holding (the tools sheet), team-pos, board / board-empty, station.
enum L19PlayMenuState {
    static let states = ["broadcast", "team-broadcast", "broadcast-off", "menu", "menu-free", "contact", "team-pos", "board", "board-empty", "holding", "station"]

    /// The sheet a review state opens on arrival.
    static func sheet(for state: String) -> L19Sheet? {
        switch state {
        case "broadcast": return .broadcast
        case "menu", "contact", "holding": return .tools
        case "menu-free": return .freeMenu
        case "team-pos": return .teamPos
        case "board", "board-empty": return .board
        case "station": return .station
        default: return nil
        }
    }

    static func isNav(_ state: String) -> Bool { state.hasPrefix("nav") }
}

enum L19PlayMenuCopy {
    static let broadcast = CheinCopy(zh: "广播", en: "Broadcast")
    static let teamBroadcast = CheinCopy(zh: "队伍广播", en: "Team broadcast")
    static let broadcastSub = CheinCopy(zh: "外滩夜行 · 霓虹拾光 · 你在三队", en: "Bund Night Walk · you are in Team 3")
    static let broadcastOff = CheinCopy(zh: "导演关掉了队员广播，现在只有导演和队长能发", en: "The director turned player broadcasts off — only the director and leaders can send now")
    static let broadcastOffSheet = CheinCopy(zh: "导演关掉了队员广播，现在只有导演和队长能发。需要通知全队时，请找队长。", en: "The director turned player broadcasts off — only the director and leaders can send now. Ask your leader to tell the team.")
    static let ok = CheinCopy(zh: "知道了", en: "OK")
    static let sendTo = CheinCopy(zh: "发给", en: "Send to")
    static let message = CheinCopy(zh: "内容", en: "Message")
    static let placeholder = CheinCopy(zh: "对全队说一句…", en: "Say something to everyone…")
    static let leftThisSession = CheinCopy(zh: "本场还能发", en: "Left this session")
    static let willReach = CheinCopy(zh: "会收到", en: "Will reach")
    static let notSent = CheinCopy(zh: "这次没发", en: "Not sent to")
    static let note = CheinCopy(zh: "每人每场最多 5 条，发给本场全部每 10 分钟 1 条。广播会置顶在收到的人的游玩页，导演都看得到，也可以关掉队员广播。内容会经过安全检查。", en: "Up to 5 per player per session; to the whole session at most once every 10 minutes. A broadcast is pinned on the receivers’ play screen. The director sees every broadcast and can turn player broadcasts off. Messages go through a content check.")
    static let send = CheinCopy(zh: "发送", en: "Send")
    static let sent = CheinCopy(zh: "已发出", en: "Sent")
    static let done = CheinCopy(zh: "完成", en: "Done")
    static let quick: [CheinCopy] = [
        CheinCopy(zh: "我们到第 3 站了", en: "We reached stop 3"), CheinCopy(zh: "等等我，马上到", en: "Wait for me, almost there"),
        CheinCopy(zh: "这一题有人会吗？", en: "Anyone know this one?"), CheinCopy(zh: "先去下一站，回头再补", en: "Go on to the next stop, we’ll come back"),
    ]
    static let pinWho = CheinCopy(zh: "阿柚 · 二队", en: "Ayou · Team 2")
    static let pinText = CheinCopy(zh: "我们到邮政大楼了，雕像一共 6 座，后面的队别数错", en: "We’re at the Post Office — 6 statues, don’t miscount")
    static let reply = CheinCopy(zh: "回一句", en: "Reply")
    static let contactHost = CheinCopy(zh: "联系主办", en: "Contact the host")
    static let contactShop = CheinCopy(zh: "联系商家", en: "Contact the shop")
    static let hostName = CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk club")
    static let shopName = CheinCopy(zh: "一只猫咖啡", en: "One Cat Café")
    static let dialNote = CheinCopy(zh: "拨号不代表已接听或救援已受理；不上传你的位置。", en: "Dialling does not mean the call was answered or that help is on the way. Your location is not uploaded.")
    static let call = CheinCopy(zh: "拨打", en: "Call")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let pauseRun = CheinCopy(zh: "暂停这一局", en: "Pause this run")
    static let resumeRun = CheinCopy(zh: "继续这一局", en: "Resume this run")
    static let pauseSub = CheinCopy(zh: "计时停下，进度保留 · 长按 3 秒结束这一局", en: "Stops the clock, keeps progress · hold 3 s to end")
    static let resumeSub = CheinCopy(zh: "计时从暂停处接着走 · 长按 3 秒结束这一局", en: "The clock picks up where it stopped · hold 3 s to end")
    static let samePath = CheinCopy(zh: "同路的人", en: "People on this route")
    static let samePathSub = CheinCopy(zh: "正在走这条线的人 · 打个招呼", en: "People walking this route now · say hi")
    static let rankTwo = CheinCopy(zh: "第 2 名", en: "No. 2")
    static let teamPos = CheinCopy(zh: "队伍位置", en: "Team positions")
    static let teamPosRowSub = CheinCopy(zh: "三队 · 苏河 · 第 4 站", en: "Team 3 · Suhe · stop 4")
    static let teamPosSub = CheinCopy(zh: "三队 · 苏河 · 3/4 人已到第 4 站", en: "Team 3 · Suhe · 3/4 at stop 4")
    static let live = CheinCopy(zh: "实时 · 每 15 秒更新", en: "Live · every 15 s")
    static let myTeam = CheinCopy(zh: "我的队伍 · 3/4", en: "My team · 3/4")
    static let teamFoot = CheinCopy(zh: "位置只在本场进行中给队友、队长和导演看，只显示出发前同意共享位置的人；本场结束后不再显示。", en: "Positions are shown only while this session runs, only to your team, the leader and the director, and only for people who agreed before starting. Nothing is shown after the session ends.")
    static let here = CheinCopy(zh: "已到", en: "Here")
    static let onTheWay = CheinCopy(zh: "在路上", en: "On the way")
    static let ticket = CheinCopy(zh: "我的权益 · 入场码", en: "My perks · entry code")
    static let ticketFree = CheinCopy(zh: "入场码", en: "Entry code")
    static let ticketSub = CheinCopy(zh: "这条线附带的优惠和入场凭证", en: "Perks and entry passes that come with this route")
    static let freeTitle = CheinCopy(zh: "自由探索 · 游玩工具", en: "Free explore · tools")
    static let board = CheinCopy(zh: "同行者榜", en: "Leaderboard")
    static let boardEmpty = CheinCopy(zh: "这一场还没人上榜，你走一关就是第一名", en: "Nobody is on the board yet. Finish one stop to be first.")
    static let boardFoot = CheinCopy(zh: "按完成的关数排，同分先完成的人靠前。", en: "Ranked by stops completed; on a tie, whoever finished first ranks higher.")
    static let sayHi = CheinCopy(zh: "打个招呼", en: "Say hi")
    static let me = CheinCopy(zh: "我", en: "Me")
    static let ended = CheinCopy(zh: "已结束这一局", en: "Run ended")

    static func holding(_ left: Int) -> CheinCopy {
        left > 0 ? CheinCopy(zh: "还有 \(left) 站未完成 · 松开取消", en: left == 1 ? "1 stop not done · let go to cancel" : "\(left) stops not done · let go to cancel") : CheinCopy(zh: "松开取消", en: "Let go to cancel")
    }

    static func broadcastRow(_ left: Int) -> CheinCopy {
        left > 0 ? CheinCopy(zh: "对你的队伍或本场说一句 · 还能发 \(left) 条", en: "Say something to your team or the session · \(left) left")
            : CheinCopy(zh: "本场的广播次数用完了", en: "No broadcasts left in this session")
    }

    static func stationDone(_ n: Int) -> CheinCopy { CheinCopy(zh: "第 \(n) 站 · 已完成", en: "Stop \(n) · done") }
    static func goTo(_ name: CheinCopy) -> CheinCopy { CheinCopy(zh: "去\(name.zh)", en: "Go to \(name.en)") }
    static func callAsk(_ name: CheinCopy) -> CheinCopy { CheinCopy(zh: "拨打「\(name.zh)」的电话？", en: "Call \(name.en)?") }
}

/// Mock companions (proto TEAM / BOARD), the review data of these sheets.
enum L19PlayMenuData {
    struct Mate {
        let name: CheinCopy
        let tag: CheinCopy
        let here: Bool
        let time: String
        let color: Color
        let offset: (Double, Double)
    }

    static let team: [Mate] = [
        Mate(name: CheinCopy(zh: "阿柚", en: "Ayou"), tag: CheinCopy(zh: "队长", en: "Leader"), here: true, time: "14:32", color: L19LookColor.rgb(48, 209, 88), offset: (0.0002, -0.0003)),
        Mate(name: CheinCopy(zh: "我", en: "Me"), tag: CheinCopy(zh: "我", en: "Me"), here: true, time: "14:34", color: L19LookColor.rgb(10, 132, 255), offset: (0, 0)),
        Mate(name: CheinCopy(zh: "小满", en: "Xiaoman"), tag: CheinCopy(zh: "队员", en: "Member"), here: true, time: "14:35", color: L19LookColor.rgb(48, 209, 88), offset: (-0.0002, -0.0004)),
        Mate(name: CheinCopy(zh: "林野", en: "Lin Ye"), tag: CheinCopy(zh: "队员", en: "Member"), here: false, time: "3", color: L19LookColor.rgb(255, 159, 10), offset: (0.0006, 0.0011)),
    ]

    static let board: [(CheinCopy, Int, String)] = [
        (CheinCopy(zh: "林野", en: "Lin Ye"), 6, "0:38"), (CheinCopy(zh: "阿青", en: "A Qing"), 5, "0:35"),
        (CheinCopy(zh: "小满", en: "Xiaoman"), 5, "0:41"), (CheinCopy(zh: "阿柚", en: "Ayou"), 4, "0:29"),
    ]

    /// 一猫三主 route on 永嘉路 (station order), for the team map.
    static let route: [CLLocationCoordinate2D] = [
        CLLocationCoordinate2D(latitude: 31.21195, longitude: 121.45445), CLLocationCoordinate2D(latitude: 31.21165, longitude: 121.45250),
        CLLocationCoordinate2D(latitude: 31.21120, longitude: 121.45060), CLLocationCoordinate2D(latitude: 31.21080, longitude: 121.44870),
        CLLocationCoordinate2D(latitude: 31.20960, longitude: 121.44860), CLLocationCoordinate2D(latitude: 31.20850, longitude: 121.44960),
        CLLocationCoordinate2D(latitude: 31.20800, longitude: 121.45180),
    ]
}

/// The glass 广播 pill (`.tbc-fab`: left 64, top 56, 44 high, 55 % black glass; `.off` at 55 % opacity) and the pinned
/// received broadcast (`.tbc-pin`: 12 pt sides, top 164, 18 pt corners, rgba(22,22,26,.86) glass).
struct L19PlayMenuOverlay: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    private var off: Bool { model.state == "broadcast-off" }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Button {
                model.sheet = off ? .broadcastOff : .broadcast
                model.pulse()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "bubble.left.fill")
                        .font(.chein(.footnote, weight: .semibold))
                        .accessibilityHidden(true)
                    Text(L19PlayMenuCopy.broadcast.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 14)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(CheinColor.separator, lineWidth: 0.5))
                .opacity(off ? 0.55 : 1)
            }
            .buttonStyle(L19Press())
            .accessibilityLabel(Text(off ? CheinCopy(zh: "队伍广播（导演已关掉）", en: "Team broadcast (turned off by the director)").text(lang) : L19PlayMenuCopy.teamBroadcast.text(lang)))
            .padding(.leading, 64)
            .padding(.top, 56)

            if model.state == "team-broadcast" {
                pin
                    .padding(.horizontal, 12)
                    .padding(.top, 148)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea(edges: .top)
    }

    private var pin: some View {
        HStack(spacing: 10) {
            Text(L19PlayMenuCopy.broadcast.text(lang))
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(Color.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(L19LookColor.rgb(10, 132, 255), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(L19PlayMenuCopy.pinWho.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.65))
                Text(L19PlayMenuCopy.pinText.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                model.sheet = .broadcast
                model.pulse()
            } label: {
                Text(L19PlayMenuCopy.reply.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 30)
                    .background(Color.white.opacity(0.16), in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L19Press())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(L19LookColor.rgb(22, 22, 26, 0.86), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.4), radius: 12, y: 8)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Sheet bodies (drawn inside L19SheetHost)

/// `.group` cell: 32 pt tinted round icon, title + sub, trailing value / chevron, on the grouped-cell fill.
struct L19MenuCell: View {
    var icon: String
    var tint: Color
    var title: String
    var sub: String?
    var value: String?
    var chevron = true
    var dim = false
    var subTint: Color?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(minWidth: 30, minHeight: 30)
                .background(tint, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                if let sub, !sub.isEmpty {
                    Text(sub)
                        .font(.chein(.footnote))
                        .foregroundStyle(subTint ?? CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let value {
                Text(value)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
        .opacity(dim ? 0.6 : 1)
    }
}

struct L19MenuGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
    }
}

struct L19MenuFoot: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The top of the tools sheet: 队伍广播 row (or its off note), then 联系主办 / 联系商家 and the dial note.
struct L19MenuHead: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    let free: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !free {
                L19MenuGroup {
                    if model.state == "broadcast-off" {
                        L19MenuCell(icon: "bubble.left.fill", tint: L19LookColor.rgb(58, 58, 60), title: L19PlayMenuCopy.teamBroadcast.text(lang), sub: L19PlayMenuCopy.broadcastOff.text(lang), chevron: false, dim: true)
                    } else {
                        Button {
                            model.sheet = .broadcast
                            model.pulse()
                        } label: {
                            L19MenuCell(icon: "bubble.left.fill", tint: L19LookColor.rgb(10, 132, 255), title: L19PlayMenuCopy.teamBroadcast.text(lang), sub: L19PlayMenuCopy.broadcastRow(model.broadcastLeft).text(lang))
                        }
                        .buttonStyle(L19PressStyle())
                    }
                }
            }
            L19MenuGroup {
                Button { model.askCall(free: free) } label: {
                    L19MenuCell(icon: "phone.fill", tint: L19LookColor.rgb(18, 184, 134), title: (free ? L19PlayMenuCopy.contactShop : L19PlayMenuCopy.contactHost).text(lang), sub: (free ? L19PlayMenuCopy.shopName : L19PlayMenuCopy.hostName).text(lang))
                }
                .buttonStyle(L19PressStyle())
            }
            L19MenuFoot(text: L19PlayMenuCopy.dialNote.text(lang))
        }
    }
}

/// 暂停这一局: tap pauses / resumes; hold 3 s ends the run (no extra confirm — the hold is the confirmation).
struct L19HoldRow: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressing = false

    private var holding: Bool { pressing || model.holdingEnd }
    private var left: Int { max(0, model.theme.orderedStops.count - model.doneStops.count) }

    var body: some View {
        Button {
            model.paused.toggle()
            model.report(model.paused ? CheinCopy(zh: "已暂停 · 计时停下", en: "Paused · clock stopped") : CheinCopy(zh: "已继续", en: "Resumed"), haptic: .medium)
        } label: {
            L19MenuCell(
                icon: model.paused ? "play.fill" : "clock.fill", tint: L19LookColor.rgb(255, 159, 10),
                title: (model.paused ? L19PlayMenuCopy.resumeRun : L19PlayMenuCopy.pauseRun).text(lang),
                sub: holding ? L19PlayMenuCopy.holding(left).text(lang) : (model.paused ? L19PlayMenuCopy.resumeSub : L19PlayMenuCopy.pauseSub).text(lang),
                subTint: holding ? L19LookColor.rgb(255, 105, 97) : nil
            )
            .background(alignment: .leading) {
                GeometryReader { geo in
                    LinearGradient(colors: [L19LookColor.rgb(255, 69, 58, 0.2), L19LookColor.rgb(255, 69, 58, 0.42)], startPoint: .leading, endPoint: .trailing)
                        .frame(width: geo.size.width * (pressing ? 1 : (model.holdingEnd ? 0.55 : 0)))
                        .animation(pressing && !reduceMotion ? .linear(duration: 3) : nil, value: pressing)
                }
            }
            .scaleEffect(holding ? 0.98 : 1)
        }
        .buttonStyle(L19PressStyle())
        .onLongPressGesture(minimumDuration: 3, maximumDistance: 24) {
            pressing = false
            model.endRunByHold()
        } onPressingChanged: { down in
            pressing = down
            if !down { model.holdingEnd = false }
        }
        .accessibilityLabel(Text((model.paused ? CheinCopy(zh: "继续这一局，长按结束本次", en: "Resume this run, hold to end it") : CheinCopy(zh: "暂停这一局，长按结束本次", en: "Pause this run, hold to end it")).text(lang)))
    }
}

/// 队伍广播 compose / sent.
struct L19BroadcastSheet: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var busy = false

    private var teamCount: Int { model.broadcastTo == "all" ? 18 : 5 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L19PlayMenuCopy.broadcastSub.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
            if let sent = model.broadcastSent {
                sentView(sent)
            } else {
                compose
            }
        }
    }

    private var compose: some View {
        VStack(alignment: .leading, spacing: 0) {
            label(L19PlayMenuCopy.sendTo)
            HStack(spacing: 10) {
                target("team", L19PlayMenuCopy.myTeamTitle, CheinCopy(zh: "三队 · 苏河 · 5 人", en: "Team 3 · Suhe · 5 people"))
                target("all", CheinCopy(zh: "本场全部", en: "Whole session"), CheinCopy(zh: "4 队 · 18 人", en: "4 teams · 18 people"))
            }
            label(L19PlayMenuCopy.message)
            ZStack(alignment: .bottomTrailing) {
                TextField(L19PlayMenuCopy.placeholder.text(lang), text: Binding(get: { model.broadcastText }, set: { model.broadcastText = String($0.prefix(50)) }), axis: .vertical)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(3...5)
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, 26)
                    .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                    .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                Text("\(model.broadcastText.count)/50")
                    .font(.chein(.caption).monospacedDigit())
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.trailing, 12)
                    .padding(.bottom, 8)
            }
            L19FlowChips(items: L19PlayMenuCopy.quick.map { $0.text(lang) }) { text in
                model.broadcastText = String(text.prefix(50))
                model.pulse()
            }
            .padding(.top, 10)
            VStack(spacing: 0) {
                fact(L19PlayMenuCopy.leftThisSession, lang == .en ? "\(model.broadcastLeft)" : "\(model.broadcastLeft) 条")
                fact(L19PlayMenuCopy.willReach, lang == .en ? (teamCount == 1 ? "1 person" : "\(teamCount) people") : "\(teamCount) 人")
            }
            .padding(.top, 16)
            L19MenuFoot(text: L19PlayMenuCopy.note.text(lang))
                .padding(.top, 10)
            CheinButton(L19PlayMenuCopy.send.text(lang), enabled: !busy && !model.broadcastText.trimmingCharacters(in: .whitespaces).isEmpty, haptic: .success) {
                send()
            }
            .padding(.top, 24)
        }
    }

    private func sentView(_ sent: L19BroadcastSent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 4) {
                Image(systemName: "checkmark")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 52, height: 52)
                    .background(L19LookColor.rgb(18, 184, 134), in: Circle())
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
                Text(L19PlayMenuCopy.sent.text(lang)).font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                Text(lang == .en ? (sent.count == 1 ? "1 person" : "\(sent.count) people") : "\(sent.count) 人").font(.chein(.subhead)).foregroundStyle(CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 18)
            VStack(spacing: 0) {
                fact(L19PlayMenuCopy.willReach, lang == .en ? (sent.count == 1 ? "1 person" : "\(sent.count) people") : "\(sent.count) 人")
                fact(L19PlayMenuCopy.notSent, lang == .en ? "0 people" : "0 人")
                fact(L19PlayMenuCopy.leftThisSession, lang == .en ? "\(model.broadcastLeft)" : "\(model.broadcastLeft) 条")
            }
            .padding(.top, 16)
            Text(sent.text)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(alignment: .leading) { Rectangle().fill(L19LookColor.rgb(10, 132, 255)).frame(width: 3) }
                .padding(.top, 14)
            CheinButton(L19PlayMenuCopy.done.text(lang)) {
                model.broadcastSent = nil
                model.sheet = nil
            }
            .padding(.top, 24)
        }
    }

    private func label(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textTertiary)
            .padding(.top, 14)
            .padding(.bottom, 8)
    }

    private func target(_ id: String, _ title: CheinCopy, _ sub: CheinCopy) -> some View {
        let on = model.broadcastTo == id
        return Button {
            model.broadcastTo = id
            model.pulse()
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(title.text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text(sub.text(lang)).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(on ? CheinColor.secondaryFill : CheinColor.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(on ? CheinColor.textPrimary : .clear, lineWidth: 1.5))
        }
        .buttonStyle(L19PressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func fact(_ key: CheinCopy, _ value: String) -> some View {
        HStack {
            Text(key.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
            Spacer()
            Text(value).font(.chein(.body).monospacedDigit()).foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func send() {
        let text = model.broadcastText.trimmingCharacters(in: .whitespaces)
        guard !busy, !text.isEmpty else { return }
        busy = true
        let count = teamCount
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            busy = false
            model.broadcastLeft = max(0, model.broadcastLeft - 1)
            model.broadcastSent = L19BroadcastSent(count: count, text: text)
            model.broadcastText = ""
            model.pulse(.success)
        }
    }
}

extension L19PlayMenuCopy {
    static let myTeamTitle = CheinCopy(zh: "我的队伍", en: "My team")
}

struct L19BroadcastSent: Equatable {
    let count: Int
    let text: String
}

/// Wrapping quick-reply chips (`.tbc-quick`: 8 pt gaps, 30 pt capsules on the cell fill).
struct L19FlowChips: View {
    let items: [String]
    let pick: (String) -> Void

    var body: some View {
        L19Flow(spacing: 8) {
            ForEach(items, id: \.self) { item in
                Button { pick(item) } label: {
                    Text(item)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 30)
                        .background(CheinColor.surface, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L19PressStyle())
            }
        }
    }
}

/// A left-aligned wrapping row layout.
struct L19Flow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { y += row + spacing; x = 0; row = 0 }
            x += size.width + spacing
            row = max(row, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX { y += row + spacing; x = bounds.minX; row = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}

struct L19BroadcastOffSheet: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(L19PlayMenuCopy.broadcastOffSheet.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton(L19PlayMenuCopy.ok.text(lang)) { model.sheet = nil }
        }
    }
}

/// 队伍位置: the team on a MapKit map of the route, then the roster.
struct L19TeamPosSheet: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    private var me: CLLocationCoordinate2D { L19PlayMenuData.route[3] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L19PlayMenuCopy.teamPosSub.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
            ZStack(alignment: .topLeading) {
                map
                Text(L19PlayMenuCopy.live.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(L19LookColor.rgb(18, 184, 134, 0.9), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(10)
            }
            .frame(height: 300)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.top, 16)
            Text(L19PlayMenuCopy.myTeam.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, 16)
                .padding(.top, 24)
                .padding(.bottom, 8)
            L19MenuGroup {
                ForEach(Array(L19PlayMenuData.team.enumerated()), id: \.offset) { _, mate in
                    mateRow(mate)
                }
            }
            L19MenuFoot(text: L19PlayMenuCopy.teamFoot.text(lang)).padding(.top, 8)
            CheinButton(L19PlayMenuCopy.done.text(lang), kind: .secondary) { model.sheet = nil }
                .padding(.top, 16)
        }
    }

    private var map: some View {
        Map(initialPosition: .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 31.2102, longitude: 121.4515), latitudinalMeters: 700, longitudinalMeters: 700)), interactionModes: [.pan, .zoom]) {
            MapPolyline(coordinates: Array(L19PlayMenuData.route.prefix(4)))
                .stroke(L19LookColor.rgb(242, 230, 207), lineWidth: 4)
            MapPolyline(coordinates: Array(L19PlayMenuData.route.suffix(from: 3)))
                .stroke(Color.white.opacity(0.22), lineWidth: 4)
            ForEach(Array(L19PlayMenuData.route.enumerated()), id: \.offset) { index, point in
                Annotation("", coordinate: point) {
                    Text("\(index + 1)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(index <= 2 ? Color.black : Color.white)
                        .frame(minWidth: 16, minHeight: 16)
                        .background(index <= 2 ? L19LookColor.rgb(242, 230, 207) : L19LookColor.rgb(30, 30, 34, 0.92), in: Circle())
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.2))
                }
            }
            ForEach(Array(L19PlayMenuData.team.enumerated()), id: \.offset) { _, mate in
                Annotation("", coordinate: CLLocationCoordinate2D(latitude: me.latitude + mate.offset.0, longitude: me.longitude + mate.offset.1)) {
                    Text(String(mate.name.text(lang).prefix(1)))
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(mate.color, in: Circle())
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
                }
            }
        }
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .environment(\.colorScheme, .dark)
        .cheinFrameMeter(.map)
        .accessibilityLabel(Text(CheinCopy(zh: "队伍位置地图", en: "Map of team positions").text(lang)))
    }

    private func mateRow(_ mate: L19PlayMenuData.Mate) -> some View {
        HStack(spacing: 12) {
            Text(String(mate.name.text(lang).prefix(1)))
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(Color.white)
                .frame(minWidth: 30, minHeight: 30)
                .background(mate.color, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(mate.name.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text(mate.tag.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(CheinColor.secondaryFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                Text(mate.here
                    ? CheinCopy(zh: "已到第 4 站 · \(mate.time)", en: "At stop 4 · \(mate.time)").text(lang)
                    : CheinCopy(zh: "去往第 4 站 · 约 \(mate.time) 分钟", en: "Heading to stop 4 · about \(mate.time) min").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text((mate.here ? L19PlayMenuCopy.here : L19PlayMenuCopy.onTheWay).text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: CheinSpace.rowHeight)
    }
}

/// 同行者榜 (board / board-empty): ranked by stops done; my own row under the list.
struct L19BoardSheet: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    private var empty: Bool { model.state == "board-empty" }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            L19MenuGroup {
                if empty {
                    Text(L19PlayMenuCopy.boardEmpty.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 18)
                        .frame(maxWidth: .infinity)
                } else {
                    ForEach(Array(L19PlayMenuData.board.enumerated()), id: \.offset) { index, entry in
                        boardRow(rank: "\(index + 1)", name: entry.0.text(lang), line: lang == .en ? "\(entry.1) stops · \(entry.2)" : "\(entry.1) 关 · \(entry.2)", first: index == 0, chat: entry.0.zh)
                    }
                }
            }
            L19MenuGroup {
                boardRow(rank: empty ? "—" : "2", name: L19PlayMenuCopy.me.text(lang), line: empty ? (lang == .en ? "0 stops" : "0 关") : (lang == .en ? "5 stops · 0:42" : "5 关 · 0:42"), first: false, chat: nil)
            }
            L19MenuFoot(text: L19PlayMenuCopy.boardFoot.text(lang))
        }
    }

    private func boardRow(rank: String, name: String, line: String, first: Bool, chat: String?) -> some View {
        HStack(spacing: 10) {
            Text(rank)
                .font(.chein(.body, weight: .bold).monospacedDigit())
                .foregroundStyle(first ? L19LookColor.rgb(255, 214, 10) : CheinColor.textSecondary)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text(line).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if first {
                Image(systemName: "star.fill")
                    .font(.chein(.footnote))
                    .foregroundStyle(L19LookColor.rgb(255, 214, 10))
                    .accessibilityHidden(true)
            }
            if let chat {
                Button {
                    model.go("im-chat", params: ["id": chat])
                } label: {
                    Text(L19PlayMenuCopy.sayHi.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 30)
                        .background(CheinColor.secondaryFill, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L19PressStyle())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .frame(minHeight: CheinSpace.rowHeight)
    }
}

/// Station card: story + 「去<下一站> ›」, for the theme the session is on (`--look themeN` picks it).
struct L19StationSheet: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    private var stops: [L19Stop] { model.theme.orderedStops }
    private var stop: L19Stop? { stops.first { model.doneStops.contains($0.id) } ?? stops.first }

    var body: some View {
        if let stop {
            let index = stops.firstIndex { $0.id == stop.id } ?? 0
            let next = index + 1 < stops.count ? stops[index + 1] : nil
            VStack(alignment: .leading, spacing: 0) {
                Text(stop.name.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(stop.address.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
                Text(stop.story.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                Button {
                    if let next {
                        model.currentStopID = next.id
                        model.arrived = false
                        model.sheet = .stop
                    } else {
                        model.go("play-recap")
                    }
                } label: {
                    Text((next.map { L19PlayMenuCopy.goTo($0.name) } ?? CheinCopy(zh: "去看本局结果", en: "See this run’s result")).text(lang) + " ›")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(L19PressStyle())
                .padding(.top, 14)
            }
        }
    }
}

extension L19Session {
    func askCall(free: Bool) {
        let name = free ? L19PlayMenuCopy.shopName : L19PlayMenuCopy.hostName
        ask(.call, title: free ? L19PlayMenuCopy.contactShop : L19PlayMenuCopy.contactHost, message: L19PlayMenuCopy.callAsk(name), confirm: L19PlayMenuCopy.call, cancel: L19PlayMenuCopy.cancel)
    }

    func endRunByHold() {
        holdingEnd = false
        shutSheets()
        pulse(.heavy)
        report(L19PlayMenuCopy.ended, haptic: .heavy)
        go("play-recap")
    }

    /// Opens the sheet a play-menu review state starts with.
    func openPlayMenuState() {
        guard pageID == "play-session" else { return }
        holdingEnd = state == "holding"
        if let sheet = L19PlayMenuState.sheet(for: state), self.sheet == nil {
            self.sheet = sheet
        }
        if state == "contact", dialog == nil {
            // zzz-1219c-play-menu.js: the dial confirmation opens 350 ms after the tools sheet, over it.
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 600_000_000)
                guard let self, self.state == "contact", self.dialog == nil else { return }
                self.askCall(free: false)
            }
        }
    }
}
