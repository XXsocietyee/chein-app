import CheinDesign
import CheinRoute
import SwiftUI

// ui-1 lane team-panel (design/ui1-1222, ui1-roam/index.html phones B1 队伍面板 and B2 收到队友的话).
// The theme-world game (城市定向) already has theme choice, Dynamic Island navigation, pause, chapters, journal,
// vouchers, track recording and arrival alerts. Over it the app adds only what the game lacks (owner 12-19):
// 队伍广播, 队伍位置, 联系主办 / 联系商家, 同行者榜 and hold 3 s to end, in ONE round 队伍 button (bottom leading)
// and ONE sheet. Without a team the sheet has only 联系商家 (when a number exists) and hold to end.

// MARK: - Data

struct L19TeamPanelMate: Identifiable, Equatable {
    let id: String
    let name: CheinCopy
    var isMe = false
    var arrived: Bool
    /// Only when the server sends it; never invented.
    var metersAway: Int?
}

struct L19TeamPanelTeam: Equatable {
    /// The team's name; the server's team-progress sends none, so the live panel leaves it out.
    let name: CheinCopy?
    /// The stop the team is heading to / standing at, when known.
    var stop: Int?
    var mates: [L19TeamPanelMate]
    /// 同行者榜 rank, when known.
    var rank: Int?
    /// 会收到: my team, and the whole session when known.
    var teamReach: Int
    var sessionReach: Int?
}

struct L19TeamPanelContact: Equatable {
    enum Kind: Equatable { case host, shop }
    let kind: Kind
    let name: CheinCopy
    let phone: String
}

struct L19TeamPanelMessage: Identifiable, Equatable {
    let id = UUID()
    let from: CheinCopy
    let text: String
}

/// What the panel shows. Live data comes from `L19TeamPanelData` (`L19TeamPanelInfo.live`, L19TeamPanelData.swift);
/// previews, CheinHost and unit tests get the sample of the B1 phone.
struct L19TeamPanelInfo: Equatable {
    var team: L19TeamPanelTeam?
    var contact: L19TeamPanelContact?
    /// The director's 允许队员广播 (samples); live: the server lets me send the team broadcast.
    var broadcastAllowed: Bool
    /// Built from the live provider.
    var live = false
    /// 本场全部 can be chosen. The app has no whole-session broadcast call, so the live panel has none.
    var wholeSession = true
    /// Members open 队伍位置 and the rank row opens 同行者榜. Those sheets hold sample content, so live does not open them.
    var opensSheets = true
    /// Why this player cannot send (live: only the captain sends the team broadcast).
    var senderBlocked: CheinCopy?
    /// Broadcasts left in this session (live, counted on this device); nil uses the review state's count.
    var broadcastLeft: Int?

    static let empty = L19TeamPanelInfo(team: nil, contact: nil, broadcastAllowed: false)

    /// The panel for a play-session review state. `menu-free` is the no-team case.
    static func current(state: String) -> L19TeamPanelInfo {
        guard CheinData.samplesAllowed else { return .empty }
        #if DEBUG
        if state == "menu-free" { return .sampleSolo }
        var info = L19TeamPanelInfo.sample
        info.broadcastAllowed = state != "broadcast-off"
        return info
        #else
        return .empty
        #endif
    }

    /// The message a review state shows (B2); none outside samples.
    static func received(state: String) -> L19TeamPanelMessage? {
        guard CheinData.samplesAllowed, state == "team-broadcast" else { return nil }
        #if DEBUG
        return L19TeamPanelMessage(from: CheinCopy(zh: "阿柚", en: "Ayou"), text: CheinCopy(zh: "我们到了，在亮灯的窗下面", en: "We’re here, under the lit window").zh)
        #else
        return nil
        #endif
    }
}

#if DEBUG
extension L19TeamPanelInfo {
    /// The B1 phone: 三队 · 苏河, four at stop 1, one 210 m away, rank 2 (proto zzzz-team-panel-ui1.js).
    static let sample = L19TeamPanelInfo(
        team: L19TeamPanelTeam(
            name: CheinCopy(zh: "三队 · 苏河", en: "Team 3 · Suhe"),
            stop: 1,
            mates: [
                L19TeamPanelMate(id: "you", name: CheinCopy(zh: "阿柚", en: "Ayou"), arrived: true),
                L19TeamPanelMate(id: "zhou", name: CheinCopy(zh: "老周", en: "Lao Zhou"), arrived: true),
                L19TeamPanelMate(id: "nan", name: CheinCopy(zh: "小南", en: "Xiaonan"), arrived: true),
                L19TeamPanelMate(id: "me", name: CheinCopy(zh: "我", en: "Me"), isMe: true, arrived: true),
                L19TeamPanelMate(id: "chen", name: CheinCopy(zh: "陈", en: "Chen"), arrived: false, metersAway: 210),
            ],
            rank: 2,
            teamReach: 5,
            sessionReach: 18
        ),
        contact: L19TeamPanelContact(kind: .host, name: CheinCopy(zh: "外滩夜行俱乐部", en: "Bund Night Walk club"), phone: "02163210419"),
        broadcastAllowed: true
    )

    static let sampleSolo = L19TeamPanelInfo(
        team: nil,
        contact: L19TeamPanelContact(kind: .shop, name: CheinCopy(zh: "一只猫咖啡", en: "One Cat Café"), phone: "02164312291"),
        broadcastAllowed: false
    )
}
#endif

/// 队伍广播 rules (zz-team-broadcast.js, owner 12-19): 50 characters, 5 per player and session, the whole session at
/// most once every 10 minutes, the director can switch player broadcasts off.
enum L19TeamBroadcastRules {
    static let maxLength = 50
    static let perSession = 5
    static let wholeSessionGap: TimeInterval = 10 * 60

    static func clip(_ text: String) -> String { String(text.prefix(maxLength)) }

    static func canSend(_ text: String, left: Int, allowed: Bool) -> Bool {
        allowed && left > 0 && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.count <= maxLength
    }

    static func wholeSessionOpen(lastWholeSession: Date?, now: Date) -> Bool {
        guard let lastWholeSession else { return true }
        return now.timeIntervalSince(lastWholeSession) >= wholeSessionGap
    }

    /// The avatar letter of the B1 phone: 柚 / 周 / 南 for 阿柚 / 老周 / 小南 (the last character in Chinese), the first
    /// letter in English.
    static func initial(_ name: CheinCopy, lang: CheinLang) -> String {
        let text = name.text(lang)
        if lang == .en { return text.first.map(String.init) ?? "" }
        return text.last.map(String.init) ?? ""
    }
}

enum L19TeamPanelCopy {
    static let team = CheinCopy(zh: "队伍", en: "Team")
    static let game = CheinCopy(zh: "城市定向", en: "City Orienteering")
    static let placeholder = CheinCopy(zh: "对全队说一句…", en: "Say something to the team…")
    static let off = CheinCopy(zh: "导演关掉了队员广播", en: "The director turned player broadcasts off")
    static let noneLeft = CheinCopy(zh: "本场的广播次数用完了", en: "No broadcasts left in this session")
    static let noSender = CheinCopy(zh: "队伍广播暂时不能发送", en: "Team broadcasts can’t be sent yet")
    static let leaderOnly = CheinCopy(zh: "队长可以发队伍广播", en: "The team captain can send team broadcasts")
    static let unconfirmed = CheinCopy(zh: "发送未确认，可再发一次", en: "Not confirmed. Send again.")
    static let me = CheinCopy(zh: "我", en: "Me")
    static let teammate = CheinCopy(zh: "队友", en: "Teammate")
    static let captain = CheinCopy(zh: "队长", en: "Captain")
    static let hostName = CheinCopy(zh: "主办", en: "the host")
    static let shopName = CheinCopy(zh: "商家", en: "the shop")
    static let send = CheinCopy(zh: "发送", en: "Send")
    static let sendHint = CheinCopy(zh: "发给我的队伍，按住可选本场全部", en: "Sends to your team; touch and hold to choose the whole session")
    static let teamPositions = CheinCopy(zh: "队伍位置", en: "Team positions")
    static let board = CheinCopy(zh: "同行者榜", en: "Leaderboard")
    static let contactHost = CheinCopy(zh: "联系主办", en: "Contact the host")
    static let contactShop = CheinCopy(zh: "联系商家", en: "Contact the shop")
    static let dialNote = CheinCopy(zh: "拨号不代表已接听或救援已受理；不上传你的位置。", en: "Dialling does not mean the call was answered or that help is on the way. Your location is not uploaded.")
    static let call = CheinCopy(zh: "拨打", en: "Call")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let hold = CheinCopy(zh: "按住结束这一局", en: "Hold to end this run")
    static let holdHint = CheinCopy(zh: "按住 3 秒结束这一局", en: "Touch and hold for 3 seconds to end this run")
    static let endAsk = CheinCopy(zh: "结束这一局？", en: "End this run?")
    static let endKeep = CheinCopy(zh: "进度会保存在这一站。", en: "Progress is kept at this stop.")
    static let end = CheinCopy(zh: "结束", en: "End")
    static let sessionLater = CheinCopy(zh: "10 分钟后可再发给本场", en: "Whole session again in 10 min")
    static let quick: [CheinCopy] = [
        CheinCopy(zh: "等等我，马上到", en: "Wait for me, almost there"),
        CheinCopy(zh: "我们到了", en: "We’re here"),
        CheinCopy(zh: "这一题有人会吗？", en: "Anyone know this one?"),
    ]

    static func summary(_ team: L19TeamPanelTeam) -> CheinCopy? {
        guard let stop = team.stop else { return nil }
        let here = team.mates.filter(\.arrived).count
        let away = team.mates.count - here
        if away == 0 { return CheinCopy(zh: "全队到了第 \(stop) 站", en: "Everyone is at stop \(stop)") }
        return CheinCopy(zh: "\(here) 人到了第 \(stop) 站，\(away) 人在路上", en: "\(here) at stop \(stop), \(away) on the way")
    }

    static func meters(_ m: Int) -> CheinCopy { CheinCopy(zh: "\(m) 米", en: "\(m) m") }
    static func rank(_ n: Int) -> CheinCopy { CheinCopy(zh: "第 \(n) 名", en: "No. \(n)") }
    static func toTeam(_ n: Int) -> CheinCopy { CheinCopy(zh: "我的队伍 · \(n) 人", en: "My team · \(n) people") }
    static func toSession(_ n: Int?) -> CheinCopy {
        guard let n else { return CheinCopy(zh: "本场全部", en: "Whole session") }
        return CheinCopy(zh: "本场全部 · \(n) 人", en: "Whole session · \(n) people")
    }
    static func sent(_ n: Int) -> CheinCopy { CheinCopy(zh: "已发出 · \(n) 人", en: "Sent · \(n) people") }
    static func callAsk(_ name: CheinCopy) -> CheinCopy { CheinCopy(zh: "拨打「\(name.zh)」的电话？", en: "Call \(name.en)?") }
    static func unread(_ n: Int) -> CheinCopy { CheinCopy(zh: "队伍，\(n) 条新消息", en: "Team, \(n) new message\(n == 1 ? "" : "s")") }
    static func mate(_ mate: L19TeamPanelMate, stop: Int?) -> CheinCopy {
        let name = mate.name
        if mate.arrived, let stop { return CheinCopy(zh: "\(name.zh)，已到第 \(stop) 站", en: "\(name.en), at stop \(stop)") }
        if !mate.arrived, let m = mate.metersAway { return CheinCopy(zh: "\(name.zh)，还有 \(m) 米", en: "\(name.en), \(m) m away") }
        return name
    }
}

// MARK: - State

/// What happens after the sheet has closed: one sheet at a time (NATIVE-RULES R3).
enum L19TeamPanelNext: Equatable {
    case sheet(L19Sheet)
    case endRun
}

@MainActor
final class L19TeamPanelState: ObservableObject {
    @Published var open = false
    @Published var message: L19TeamPanelMessage?
    @Published var unread = 0
    @Published var lastWholeSession: Date?
    @Published var sending = false
    /// The review state `holding` opens the sheet with the hold 55 % in.
    @Published var holdStart: Double = 0
    @Published var focusField = false
    var next: L19TeamPanelNext?
    /// A message that arrived while the sheet was open: its card shows once the sheet has closed.
    var held: L19TeamPanelMessage?
    private var hide: Task<Void, Never>?

    func receive(_ message: L19TeamPanelMessage, reduceMotion: Bool) {
        hide?.cancel()
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { self.message = message }
        unread += 1
        hide = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled, let self else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.26)) { self.message = nil }
        }
    }

    func present() {
        hide?.cancel()
        message = nil
        unread = 0
        open = true
    }

    func close(then next: L19TeamPanelNext?) {
        self.next = next
        open = false
    }
}

// MARK: - Overlay (button + received message)

/// The round 队伍 button (`.tmb`: 48 pt, bottom leading, #1C1C1E, white unread badge) and, for 6 s, a teammate's
/// message above it (`.bcb`: 12 pt sides, 22 pt corners, 40 pt initial). Drawn over the three 城市定向 pages.
struct L19TeamPanelOverlay: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var panel = L19TeamPanelState()
    @ObservedObject private var gameBack = L19GameBackState.shared

    /// The live panel once a provider and a play scope exist (never in previews / CheinHost samples).
    @State private var liveInfo: L19TeamPanelInfo?
    @State private var watch = L19TeamMessageWatch()
    /// The server said this player has no team (`.empty`); a failed read never sets it.
    @State private var noTeam = false

    private var provider: L19TeamPanelData? {
        CheinData.samplesAllowed ? nil : CheinData.resolve(L19TeamPanelData.self)
    }

    private var scope: L19PlayScope? { L19PlayScope.from(params: model.routeParams) }

    /// Live: what the provider sent (empty until the first read, so only hold-to-end shows). Else the review state.
    private var info: L19TeamPanelInfo {
        if provider != nil, scope != nil { return liveInfo ?? .empty }
        return L19TeamPanelInfo.current(state: model.state)
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 18) {
            if let message = panel.message {
                messageCard(message)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
            // The place of the channel button: only one of the two is on screen. It goes while a sheet or the panel of the game is open.
            teamButton
                .opacity(gameBack.now.panel ? 0 : 1)
                .allowsHitTesting(!gameBack.now.panel)
                .accessibilityHidden(gameBack.now.panel)
        }
        .padding(.horizontal, L19GameColumn.trailing)
        .padding(.bottom, L19GameColumn.bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .sheet(isPresented: $panel.open, onDismiss: afterClose) {
            L19TeamPanelSheet(panel: panel, info: info, onSend: liveSend)
                .environmentObject(model)
                .environment(\.cheinLang, lang)
                // Refresh every part when the sheet opens.
                .task { await refresh() }
        }
        .task(id: model.state) { arrive(model.state) }
        // Live: the first read for this play; the tasks end when the game closes.
        .task(id: scope) {
            noTeam = false
            watch.reset()
            await refresh()
        }
        // Polls only while the scene is active and a team may exist; a found team starts it again.
        .task(id: pollKey) { await follow(pollKey) }
        // Back from the background: read once (`PlayLeadProgressPollingModifier` restarts its poll the same way).
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refresh() } }
        }
    }

    private var pollKey: L19TeamPolling.Key {
        L19TeamPolling.key(scope: scope, live: provider != nil, active: scenePhase == .active, noTeam: noTeam)
    }

    // MARK: live

    /// Reads every part alone and shows each as it lands: the members never wait for the rank or the contact, and
    /// one part failing leaves the others.
    @MainActor private func refresh() async {
        guard let provider, let scope else { return }
        let ledger = L19TeamBroadcastLedger.shared
        ledger.adopt(owner: provider.l19TeamOwner)
        guard provider.l19TeamOwner != nil else {
            liveInfo = .empty
            watch.reset()
            return
        }
        var parts = L19TeamPanelParts(kept: liveInfo)
        func publish() -> Bool {
            guard !Task.isCancelled, self.scope == scope else { return false }
            liveInfo = parts.info(left: ledger.left(scope))
            return true
        }
        let load = await provider.l19Team(scope: scope)
        parts.take(load)
        guard !Task.isCancelled, self.scope == scope else { return }
        noTeam = L19TeamPolling.noTeam(after: load, was: noTeam)
        // A new captain line first seen here (back from the background, the sheet opening) is shown too.
        if !parts.teamFailed, let message = watch.next(parts.team) { show(message) }
        guard publish() else { return }
        parts.take(contact: await provider.l19TeamContact(scope: scope))
        guard publish() else { return }
        guard parts.team != nil || parts.teamFailed else { return }
        parts.take(rank: await provider.l19TeamRank(scope: scope))
        guard publish() else { return }
        parts.take(positions: await provider.l19TeamPositions(scope: scope))
        _ = publish()
    }

    /// Team progress at the app's own interval while `key.polls`. A failed read keeps polling; the server saying there
    /// is no team stops it (the key changes). A new captain line shows B2 and refreshes the panel.
    @MainActor private func follow(_ key: L19TeamPolling.Key) async {
        guard key.polls, let provider, let scope else { return }
        let interval = max(provider.l19TeamPollSeconds, 4)
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            guard !Task.isCancelled, self.scope == scope else { return }
            let ledger = L19TeamBroadcastLedger.shared
            ledger.adopt(owner: provider.l19TeamOwner)
            guard provider.l19TeamOwner != nil else {
                liveInfo = .empty
                watch.reset()
                return
            }
            let load = await provider.l19Team(scope: scope)
            guard !Task.isCancelled, self.scope == scope else { return }
            let read: L19TeamRead?
            switch load {
            case .loaded(let team): read = team
            case .empty: read = nil
            // A failed poll keeps what is shown; the next tick tries again.
            case .failed, .loading: continue
            }
            if let message = watch.next(read) {
                show(message)
                await refresh()
            } else if let current = liveInfo {
                // Only the team part changes; the rank, the contact and known distances stay until the next full read.
                liveInfo = L19TeamPanelParts.polled(read, keeping: current, left: ledger.left(scope))
            }
            // `.empty` changes the key, which ends this task.
            noTeam = L19TeamPolling.noTeam(after: load, was: noTeam)
        }
    }

    /// One at a time, the same key on a retry, the server's refusal in its own words.
    @MainActor private var liveSend: (@MainActor (String) async -> L19TeamSendOutcome)? {
        guard let provider, let scope, liveInfo?.team != nil, liveInfo?.broadcastAllowed == true else { return nil }
        return { @MainActor text in
            let ledger = L19TeamBroadcastLedger.shared
            ledger.adopt(owner: provider.l19TeamOwner)
            guard provider.l19TeamOwner != nil, ledger.left(scope) > 0, ledger.begin(scope) else { return .unavailable }
            let key = ledger.key(for: text, scope: scope)
            let outcome = await provider.l19TeamBroadcast(scope: scope, text: text, key: key)
            ledger.finish(scope, outcome)
            await refresh()
            return outcome
        }
    }

    @MainActor private func show(_ message: L19TeamPanelMessage) {
        // The sheet covers the card: tell now (haptic, VoiceOver) and show the card when the sheet closes.
        if panel.open {
            panel.held = message
        } else {
            panel.receive(message, reduceMotion: reduceMotion)
        }
        model.pulse(.light)
        #if os(iOS)
        let spoken: String = message.from.text(lang) + "：" + message.text
        AccessibilityNotification.Announcement(spoken).post()
        #endif
    }

    private var teamButton: some View {
        Button {
            model.pulse(.light)
            panel.present()
        } label: {
            Image(systemName: "person.2").frame(width: L19GameColumn.size, height: L19GameColumn.size)
        }
        .buttonStyle(CheinPaperGlassStyle())
        .overlay(alignment: .topTrailing) {
            if panel.unread > 0 {
                Text("\(panel.unread)")
                    .font(.chein(.caption, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color.black)
                    .padding(.horizontal, 5)
                    .frame(minWidth: 19, minHeight: 19)
                    .background(Color.white, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.black, lineWidth: 2))
                    .offset(x: 2, y: -3)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityLabel(Text((panel.unread > 0 ? L19TeamPanelCopy.unread(panel.unread) : L19TeamPanelCopy.team).text(lang)))
    }

    private func messageCard(_ message: L19TeamPanelMessage) -> some View {
        Button {
            model.pulse(.light)
            panel.present()
        } label: {
            HStack(spacing: 11) {
                Text(L19TeamBroadcastRules.initial(message.from, lang: lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(minWidth: 40, minHeight: 40)
                    .background(L19TeamPanelPalette.avatar, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(message.from.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(Color.white)
                    Text(message.text)
                        .font(.chein(.footnote))
                        .foregroundStyle(L19TeamPanelPalette.messageText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, 11)
            .padding(.trailing, 14)
            .padding(.vertical, 11)
            .background(L19TeamPanelPalette.control, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.5), radius: 17, y: 12)
        }
        .buttonStyle(L19Press())
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(L19TeamPanelCopy.team.text(lang)))
    }

    /// A review state opens what it shows (proto zzzz-team-panel-ui1.js).
    private func arrive(_ state: String) {
        guard model.pageID == "play-session" else { return }
        if let message = L19TeamPanelInfo.received(state: state) {
            show(message)
            return
        }
        switch state {
        case "menu", "menu-free", "broadcast", "broadcast-off", "contact", "holding":
            panel.holdStart = state == "holding" ? 0.55 : 0
            panel.focusField = state == "broadcast"
            if model.sheet == nil, !panel.open { panel.present() }
        default:
            break
        }
    }

    private func afterClose() {
        panel.holdStart = 0
        panel.focusField = false
        if let held = panel.held {
            panel.held = nil
            if panel.next == nil { panel.receive(held, reduceMotion: reduceMotion) }
        }
        guard let next = panel.next else { return }
        panel.next = nil
        switch next {
        case .sheet(let sheet):
            model.sheet = sheet
            model.pulse()
        case .endRun:
            model.endRunByHold()
        }
    }
}

// MARK: - Sheet (B1)

struct L19TeamPanelSheet: View {
    @ObservedObject var panel: L19TeamPanelState
    let info: L19TeamPanelInfo
    /// The live sender (`L19TeamPanelData.l19TeamBroadcast`); nil when this player has none.
    var onSend: (@MainActor (String) async -> L19TeamSendOutcome)? = nil
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @FocusState private var fieldFocused: Bool
    @State private var asksCall = false
    @ScaledMetric(relativeTo: .body) private var avatarSize: CGFloat = 48

    var body: some View {
        CheinNavigationRoot {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    if let team = info.team {
                        mates(team)
                        field(team)
                    }
                    group
                    L19TeamHoldToEnd(start: panel.holdStart) { panel.close(then: .endRun) }
                        .padding(.top, 12)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.cardGap)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(L19TeamPanelPalette.sheet)
            .navigationTitle(L19TeamPanelCopy.team.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if #available(iOS 26.0, macOS 26.0, *) {
                        Button(role: .close) { panel.close(then: nil) }
                    } else {
                        Button(L19TeamPanelCopy.close.text(lang)) { panel.close(then: nil) }
                    }
                }
            }
        }
        // a system sheet starts its own presentation: it owns its stack (Close in the bar)
        .cheinOwnsNavigation()
        .tint(Color.white)
        .environment(\.colorScheme, .dark)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .presentationBackground(L19TeamPanelPalette.sheet)
        .alert(callTitle, isPresented: $asksCall) {
            Button(L19TeamPanelCopy.call.text(lang)) { dial() }
            Button(L19TeamPanelCopy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(callMessage)
        }
        .task {
            if model.state == "contact", info.contact != nil {
                try? await Task.sleep(nanoseconds: 450_000_000)
                asksCall = true
            }
            if panel.focusField, info.broadcastAllowed { fieldFocused = true }
        }
    }

    // MARK: header (`.tmh`)

    private var header: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text((info.team?.name ?? L19TeamPanelCopy.game).text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(Color.white)
                .accessibilityAddTraits(.isHeader)
            if let team = info.team, let summary = L19TeamPanelCopy.summary(team) {
                Text(summary.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(L19TeamPanelPalette.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 2)
    }

    // MARK: member row (`.tmr`) — 队伍位置

    private func mates(_ team: L19TeamPanelTeam) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(team.mates.enumerated()), id: \.element.id) { index, mate in
                    if index > 0 { Spacer(minLength: 4) }
                    mateButton(mate, stop: team.stop)
                }
            }
            .padding(.horizontal, 2)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(team.mates) { mate in mateButton(mate, stop: team.stop) }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
            }
        }
        .padding(.top, 14)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(L19TeamPanelCopy.teamPositions.text(lang)))
    }

    @ViewBuilder
    private func mateButton(_ mate: L19TeamPanelMate, stop: Int?) -> some View {
        if info.opensSheets {
            Button {
                panel.close(then: .sheet(.teamPos))
            } label: {
                mateFace(mate)
            }
            .buttonStyle(L19Press())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L19TeamPanelCopy.mate(mate, stop: stop).text(lang)))
            .accessibilityHint(Text(L19TeamPanelCopy.teamPositions.text(lang)))
        } else {
            // Live: no position source yet, so a member is shown, not a link to a map of samples.
            mateFace(mate)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(L19TeamPanelCopy.mate(mate, stop: stop).text(lang)))
        }
    }

    private func mateFace(_ mate: L19TeamPanelMate) -> some View {
            VStack(spacing: 5) {
                Text(L19TeamBroadcastRules.initial(mate.name, lang: lang))
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(mate.arrived ? Color.white : L19TeamPanelPalette.secondary)
                    .frame(width: avatarSize, height: avatarSize)
                    .background(L19TeamPanelPalette.avatar, in: Circle())
                    .padding(4)
                    .overlay(Circle().strokeBorder(mate.arrived ? Color.white : L19TeamPanelPalette.away, lineWidth: 2))
                Text(label(mate).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(mate.arrived ? Color.white : L19TeamPanelPalette.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minWidth: CheinHit.minimum)
    }

    private func label(_ mate: L19TeamPanelMate) -> CheinCopy {
        if !mate.arrived, let m = mate.metersAway { return L19TeamPanelCopy.meters(m) }
        return mate.name
    }

    // MARK: broadcast (`.bcf` + `.qk`)

    private var left: Int { info.broadcastLeft ?? model.broadcastLeft }
    /// Live: the provider's sender (the captain's team broadcast). Previews / CheinHost keep the simulated 12-19 flow.
    /// Never a fake 已发出 with live data.
    private var hasSender: Bool { info.live ? onSend != nil : CheinData.samplesAllowed }

    private var blocked: CheinCopy? {
        if let reason = info.senderBlocked { return reason }
        if !hasSender { return L19TeamPanelCopy.noSender }
        if !info.broadcastAllowed { return L19TeamPanelCopy.off }
        if left <= 0 { return L19TeamPanelCopy.noneLeft }
        return nil
    }

    private var canSend: Bool {
        hasSender && !panel.sending && L19TeamBroadcastRules.canSend(model.broadcastText, left: left, allowed: info.broadcastAllowed)
    }

    @ViewBuilder
    private func field(_ team: L19TeamPanelTeam) -> some View {
        HStack(spacing: 6) {
            TextField(
                (blocked ?? L19TeamPanelCopy.placeholder).text(lang),
                text: Binding(get: { model.broadcastText }, set: { model.broadcastText = L19TeamBroadcastRules.clip($0) }),
                axis: .vertical
            )
            .font(.chein(.subhead))
            .foregroundStyle(Color.white)
            .lineLimit(1...4)
            .focused($fieldFocused)
            .submitLabel(.send)
            .onSubmit { send(.team, team) }
            .disabled(blocked != nil)
            .padding(.vertical, 12)
            .accessibilityLabel(Text(L19PlayMenuCopy.teamBroadcast.text(lang)))
            if !model.broadcastText.isEmpty, blocked == nil {
                Text("\(model.broadcastText.count)/\(L19TeamBroadcastRules.maxLength)")
                    .font(.chein(.caption).monospacedDigit())
                    .foregroundStyle(L19TeamPanelPalette.secondary)
            }
            sendButton(team)
        }
        .padding(.leading, 16)
        .padding(.trailing, 5)
        .frame(minHeight: 46)
        .background(L19TeamPanelPalette.field, in: RoundedRectangle(cornerRadius: 23, style: .continuous))
        .opacity(blocked == nil ? 1 : 0.55)
        .padding(.top, 16)
        if blocked == nil {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(L19TeamPanelCopy.quick, id: \.zh) { line in
                        Button {
                            model.broadcastText = L19TeamBroadcastRules.clip(line.text(lang))
                            model.pulse()
                        } label: {
                            Text(line.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(L19TeamPanelPalette.group, in: Capsule())
                                .frame(minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(L19Press())
                    }
                }
            }
            .padding(.top, 2)
        }
    }

    /// Tap sends to my team; touch and hold opens the system menu with 本场全部 (once per 10 minutes).
    @ViewBuilder
    private func sendButton(_ team: L19TeamPanelTeam) -> some View {
        if info.wholeSession {
            wholeSessionMenu(team)
        } else {
            // Live: the app has no whole-session call, so the send circle only sends to my team.
            Button {
                send(.team, team)
            } label: {
                sendCircle
            }
            .buttonStyle(L19Press())
            .disabled(!canSend)
            .accessibilityLabel(Text(L19TeamPanelCopy.send.text(lang)))
        }
    }

    private var sendCircle: some View {
        Image(systemName: "arrow.up")
            .font(.chein(.body, weight: .bold))
            .foregroundStyle(canSend ? Color.black : L19TeamPanelPalette.secondary)
            .frame(width: 36, height: 36)
            .background(canSend ? Color.white : L19TeamPanelPalette.away, in: Circle())
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .contentShape(Rectangle())
    }

    private func wholeSessionMenu(_ team: L19TeamPanelTeam) -> some View {
        let sessionOpen = L19TeamBroadcastRules.wholeSessionOpen(lastWholeSession: panel.lastWholeSession, now: Date())
        return Menu {
            Button(L19TeamPanelCopy.toTeam(team.teamReach).text(lang)) { send(.team, team) }
            Button((sessionOpen ? L19TeamPanelCopy.toSession(team.sessionReach) : L19TeamPanelCopy.sessionLater).text(lang)) { send(.all, team) }
                .disabled(!sessionOpen)
        } label: {
            sendCircle
        } primaryAction: {
            send(.team, team)
        }
        .disabled(!canSend)
        .accessibilityLabel(Text(L19TeamPanelCopy.send.text(lang)))
        .accessibilityHint(Text(L19TeamPanelCopy.sendHint.text(lang)))
    }

    private enum Target { case team, all }

    /// Same flow as the 12-19 broadcast sheet: one in flight, the count goes down, the draft clears, 已发出 · n 人.
    private func send(_ target: Target, _ team: L19TeamPanelTeam) {
        let text = model.broadcastText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canSend, !text.isEmpty else { return }
        if target == .all, !L19TeamBroadcastRules.wholeSessionOpen(lastWholeSession: panel.lastWholeSession, now: Date()) {
            model.report(L19TeamPanelCopy.sessionLater, haptic: .warning)
            return
        }
        panel.sending = true
        let reach = target == .all ? (team.sessionReach ?? team.teamReach) : team.teamReach
        if info.live {
            guard let onSend, target == .team else { panel.sending = false; return }
            Task { @MainActor in
                let outcome = await onSend(text)
                panel.sending = false
                switch outcome {
                case .sent:
                    model.broadcastSent = L19BroadcastSent(count: reach, text: text)
                    model.broadcastText = ""
                    fieldFocused = false
                    model.report(L19TeamPanelCopy.sent(reach), haptic: .success)
                case .refused(let words):
                    // The server's words, verbatim; the draft stays.
                    let line = words.trimmingCharacters(in: .whitespacesAndNewlines)
                    model.report(line.isEmpty ? L19TeamPanelCopy.noSender : CheinCopy(zh: line, en: line), haptic: .warning)
                case .unknown(let words):
                    // The draft stays; sending it again uses the same key. The server's sentence when it sent one.
                    let line = (words ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    model.report(line.isEmpty ? L19TeamPanelCopy.unconfirmed : CheinCopy(zh: line, en: line), haptic: .warning)
                case .unavailable:
                    model.report(L19TeamPanelCopy.noSender, haptic: .warning)
                }
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            panel.sending = false
            model.broadcastLeft = max(0, model.broadcastLeft - 1)
            if target == .all { panel.lastWholeSession = Date() }
            model.broadcastSent = L19BroadcastSent(count: reach, text: text)
            model.broadcastText = ""
            fieldFocused = false
            model.report(L19TeamPanelCopy.sent(reach), haptic: .success)
        }
    }

    // MARK: rows (`.gl`)

    @ViewBuilder
    private var group: some View {
        let contact = info.contact
        let rank = info.team?.rank
        // Live: the rank row only when the server ranks me (no board sheet of samples to open).
        let showsBoard = info.team != nil && (info.opensSheets || rank != nil)
        if contact != nil || showsBoard {
            VStack(spacing: 0) {
                if let contact {
                    row(symbol: "phone", title: contact.kind == .shop ? L19TeamPanelCopy.contactShop : L19TeamPanelCopy.contactHost, value: nil) {
                        asksCall = true
                        model.pulse(.warning)
                    }
                }
                if showsBoard {
                    if contact != nil { Divider().overlay(L19TeamPanelPalette.field).padding(.leading, 45) }
                    row(symbol: "chart.bar", title: L19TeamPanelCopy.board, value: rank.map { L19TeamPanelCopy.rank($0) },
                        action: info.opensSheets ? { panel.close(then: .sheet(.board)) } : nil)
                }
            }
            .background(L19TeamPanelPalette.group, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.top, 12)
        }
    }

    /// `action` nil: a plain fact row (no chevron), e.g. the live rank, whose board sheet still holds samples.
    @ViewBuilder
    private func row(symbol: String, title: CheinCopy, value: CheinCopy?, action: (() -> Void)?) -> some View {
        if let action {
            Button(action: action) {
                rowContent(symbol: symbol, title: title, value: value, chevron: true)
            }
            .buttonStyle(L19PressStyle())
        } else {
            rowContent(symbol: symbol, title: title, value: value, chevron: false)
                .accessibilityElement(children: .combine)
        }
    }

    private func rowContent(symbol: String, title: CheinCopy, value: CheinCopy?, chevron: Bool) -> some View {
            HStack(spacing: 11) {
                Image(systemName: symbol)
                    .font(.chein(.body))
                    .foregroundStyle(Color.white)
                    .frame(minWidth: 20)
                    .accessibilityHidden(true)
                Text(title.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let value {
                    Text(value.text(lang))
                        .font(.chein(.body).monospacedDigit())
                        .foregroundStyle(L19TeamPanelPalette.secondary)
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(L19TeamPanelPalette.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
    }

    // MARK: 联系主办 / 联系商家: dial only, the number is not shown

    private var callTitle: String {
        guard let contact = info.contact else { return "" }
        return (contact.kind == .shop ? L19TeamPanelCopy.contactShop : L19TeamPanelCopy.contactHost).text(lang)
    }

    private var callMessage: String {
        guard let contact = info.contact else { return "" }
        return L19TeamPanelCopy.callAsk(contact.name).text(lang) + "\n" + L19TeamPanelCopy.dialNote.text(lang)
    }

    private func dial() {
        guard let contact = info.contact else { return }
        let digits = contact.phone.filter { $0.isNumber || $0 == "+" }
        guard !digits.isEmpty, let url = URL(string: "tel:\(digits)") else { return }
        model.pulse(.light)
        openURL(url)
    }
}

// MARK: - Hold to end (`.hde`)

/// 按住结束这一局: holding fills the capsule white over 3 s (bencho Hold to delete); letting go cancels. Reduce Motion
/// shows the full fill at once and still needs the 3 s hold. VoiceOver / Switch Control activate it and confirm once.
struct L19TeamHoldToEnd: View {
    var start: Double = 0
    let onEnd: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var model: L19Session
    @State private var fill: Double = 0
    @State private var asks = false

    var body: some View {
        Button {
            // a short tap only teaches; the hold is the action
            model.report(L19TeamPanelCopy.holdHint, haptic: .light)
        } label: {
            Text(L19TeamPanelCopy.hold.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(Color.white)
                .blendMode(.difference)
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(alignment: .leading) {
                    Rectangle()
                        .fill(Color.white)
                        .scaleEffect(x: fill, y: 1, anchor: .leading)
                }
                .background(L19TeamPanelPalette.group)
                .compositingGroup()
                .clipShape(Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onLongPressGesture(minimumDuration: 3, maximumDistance: 30) {
            model.pulse(.heavy)
            onEnd()
        } onPressingChanged: { down in
            if down {
                model.pulse(.light)
                if reduceMotion { fill = 1 } else { withAnimation(.linear(duration: 3 * (1 - fill))) { fill = 1 } }
            } else {
                if reduceMotion { fill = 0 } else { withAnimation(.easeOut(duration: 0.25)) { fill = 0 } }
            }
        }
        .onAppear { fill = start }
        .accessibilityLabel(Text(L19TeamPanelCopy.hold.text(lang)))
        .accessibilityHint(Text(L19TeamPanelCopy.holdHint.text(lang)))
        .accessibilityAction { asks = true }
        .alert(L19TeamPanelCopy.endAsk.text(lang), isPresented: $asks) {
            Button(L19TeamPanelCopy.end.text(lang), role: .destructive) { onEnd() }
            Button(L19TeamPanelCopy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(L19TeamPanelCopy.endKeep.text(lang))
        }
    }
}

#if DEBUG
#Preview("Team panel") {
    L19GamesRoot(pageID: "play-session", state: "menu")
}

#Preview("Team panel · no team") {
    L19GamesRoot(pageID: "play-session", state: "menu-free")
}

#Preview("Team message") {
    L19GamesRoot(pageID: "play-session", state: "team-broadcast")
}
#endif
