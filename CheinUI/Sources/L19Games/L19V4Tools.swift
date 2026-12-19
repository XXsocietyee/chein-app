import CheinDesign
import CheinRoute
import SwiftUI
#if os(iOS)
import UIKit
#endif

// v4 play-session 更多 (owner 12-19, `CheinFeature.v4Review1219`). Prototype `play-session` states menu, menu-free,
// contact, team-pos, board, holding, station, broadcast, team-broadcast, broadcast-off
// (proto/pages/gameplay/zzz-1219c-play-menu.js, zz-team-broadcast.js). Rows follow the mini-program tools sheet
// (chengyinhub-xcx pages/play/index.wxml): 队伍广播, 联系主办 / 联系商家, 同行者榜, 暂停这一局 (tap) / hold 3 s to end,
// 队伍位置 n/m, 切换章节, 旅程手记, 我的权益 · 入场码, then 扫码到达 and the 自动记录足迹 / 到点提醒 switches.
// Pop-ups: 联系 → A alert → system call; 队伍位置 / 队伍广播 D; 同行者榜 / station card / 队员广播已关闭 C.

struct L19V4Sent: Equatable {
    let reached: Int
    let text: String
}

struct L19V4State: Equatable {
    /// The contact the A alert will dial.
    var call: L19PlayContactInfo?
    /// The finished stop the station card shows.
    var stationID: String?
    /// zz-team-broadcast.js: 5 per player per session (the sample starts with 4 left), 本场全部 once every 10 minutes.
    var broadcastLeft = 4
    var allAt: Date?
    var sent: L19V4Sent?
    var reviewOpened = false
}

enum L19V4Copy {
    static let more = CheinCopy(zh: "更多", en: "More")
    static let moreLabel = CheinCopy(zh: "更多 · 游玩工具", en: "More · play tools")
    static let freeTools = CheinCopy(zh: "自由探索 · 游玩工具", en: "Free explore · tools")
    static let contactHost = CheinCopy(zh: "联系主办", en: "Contact the host")
    static let contactShop = CheinCopy(zh: "联系商家", en: "Contact the shop")
    static let dialNote = CheinCopy(zh: "拨号不代表已接听或救援已受理；不上传你的位置。",
                                    en: "Dialling does not mean the call was answered or that help is on the way. Your location is not uploaded.")
    static let dial = CheinCopy(zh: "拨打", en: "Call")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let board = CheinCopy(zh: "同行者榜", en: "Leaderboard")
    static let samePath = CheinCopy(zh: "同路的人", en: "People on this route")
    static let samePathSub = CheinCopy(zh: "正在走这条线的人 · 打个招呼", en: "People walking this route now · say hi")
    static let boardEmpty = CheinCopy(zh: "这一场还没人上榜，你走一关就是第一名", en: "Nobody is on the board yet. Finish one stop to be first.")
    static let boardRule = CheinCopy(zh: "按完成的关数排，同分先完成的人靠前。", en: "Ranked by stops completed; on a tie, whoever finished first ranks higher.")
    static let boardFailed = CheinCopy(zh: "同行者榜没读到，稍后再试", en: "Could not load the leaderboard — try again later")
    static let sayHi = CheinCopy(zh: "打个招呼", en: "Say hi")
    static let me = CheinCopy(zh: "我", en: "Me")
    static let pause = CheinCopy(zh: "暂停这一局", en: "Pause this run")
    static let resume = CheinCopy(zh: "继续这一局", en: "Resume this run")
    static let pauseSub = CheinCopy(zh: "计时停下，进度保留 · 长按 3 秒结束这一局", en: "Stops the clock, keeps progress · hold 3 s to end")
    static let resumeSub = CheinCopy(zh: "计时从暂停处接着走 · 长按 3 秒结束这一局", en: "The clock picks up where it stopped · hold 3 s to end")
    static let letGo = CheinCopy(zh: "松开取消", en: "Let go to cancel")
    static let paused = CheinCopy(zh: "已暂停 · 计时停下", en: "Paused · clock stopped")
    static let resumed = CheinCopy(zh: "已继续", en: "Resumed")
    static let ended = CheinCopy(zh: "已结束这一局", en: "Run ended")
    static let teamPos = CheinCopy(zh: "队伍位置", en: "Team positions")
    static let myTeam = CheinCopy(zh: "我的队伍", en: "My team")
    static let live15 = CheinCopy(zh: "实时 · 每 15 秒更新", en: "Live · every 15 s")
    static let posNote = CheinCopy(zh: "位置只在本场进行中给队友、队长和导演看，只显示出发前同意共享位置的人；本场结束后不再显示。",
                                   en: "Positions are shown only while this session runs, only to your team, the leader and the director, and only for people who agreed before starting. Nothing is shown after the session ends.")
    static let posMissing = CheinCopy(zh: "队友的实时位置还没开放，先看谁已到站。", en: "Live positions of team-mates are not available yet — see who has arrived.")
    static let here = CheinCopy(zh: "已到", en: "Here")
    static let onWay = CheinCopy(zh: "在路上", en: "On the way")
    static let leader = CheinCopy(zh: "队长", en: "Leader")
    static let member = CheinCopy(zh: "队员", en: "Member")
    static let done = CheinCopy(zh: "完成", en: "Done")
    static let noTeam = CheinCopy(zh: "这一场没有队伍", en: "No team in this session")
    static let teamFailed = CheinCopy(zh: "队伍位置没读到，稍后再试", en: "Could not load team positions — try again later")
    static let unavailable = CheinCopy(zh: "暂未开放", en: "Not available yet")
    static let switchChapter = CheinCopy(zh: "切换章节", en: "Switch chapter")
    static let journal = CheinCopy(zh: "旅程手记", en: "Journey notes")
    static let journalSub = CheinCopy(zh: "照片、留言和路过的站", en: "Photos, notes and the stops you passed")
    static let perks = CheinCopy(zh: "我的权益 · 入场码", en: "My perks · entry code")
    static let entry = CheinCopy(zh: "入场码", en: "Entry code")
    static let perksSub = CheinCopy(zh: "这条线附带的优惠和入场凭证", en: "Perks and entry passes that come with this route")
    static let scan = CheinCopy(zh: "扫码到达", en: "Scan to arrive")
    static let scanSub = CheinCopy(zh: "到站后扫现场的码", en: "Scan the code at the stop when you get there")
    static let trail = CheinCopy(zh: "自动记录足迹", en: "Record my trail")
    static let trailSub = CheinCopy(zh: "走过的路线画进手记", en: "Draws the route you walked into your notes")
    static let remind = CheinCopy(zh: "到点提醒", en: "Arrival alert")
    static let remindSub = CheinCopy(zh: "快到下一站时轻震一下", en: "A light buzz when you are near the next stop")
    // 队伍广播
    static let broadcast = CheinCopy(zh: "队伍广播", en: "Team broadcast")
    static let broadcastPill = CheinCopy(zh: "广播", en: "Broadcast")
    static let broadcastOff = CheinCopy(zh: "导演关掉了队员广播，现在只有导演和队长能发", en: "The director turned player broadcasts off — only the director and leaders can send now")
    static let broadcastOffLong = CheinCopy(zh: "导演关掉了队员广播，现在只有导演和队长能发。需要通知全队时，请找队长。",
                                            en: "The director turned player broadcasts off — only the director and leaders can send now. Ask your leader to tell the team.")
    static let broadcastUsedUp = CheinCopy(zh: "本场的广播次数用完了", en: "No broadcasts left in this session")
    static let sendTo = CheinCopy(zh: "发给", en: "Send to")
    static let message = CheinCopy(zh: "内容", en: "Message")
    static let toTeam = CheinCopy(zh: "我的队伍", en: "My team")
    static let toAll = CheinCopy(zh: "本场全部", en: "Whole session")
    static let allLocked = CheinCopy(zh: "10 分钟后可再发给本场", en: "Session again in 10 min")
    static let placeholder = CheinCopy(zh: "对全队说一句…", en: "Say something to everyone…")
    static let left = CheinCopy(zh: "本场还能发", en: "Left this session")
    static let reach = CheinCopy(zh: "会收到", en: "Will reach")
    static let notSent = CheinCopy(zh: "这次没发", en: "Not sent to")
    static let send = CheinCopy(zh: "发送", en: "Send")
    static let sent = CheinCopy(zh: "已发出", en: "Sent")
    static let ok = CheinCopy(zh: "知道了", en: "OK")
    static let reply = CheinCopy(zh: "回一句", en: "Reply")
    static let rules = CheinCopy(zh: "每人每场最多 5 条，发给本场全部每 10 分钟 1 条。广播会置顶在收到的人的游玩页，导演都看得到，也可以关掉队员广播。内容会经过安全检查。",
                                 en: "Up to 5 per player per session; to the whole session at most once every 10 minutes. A broadcast is pinned on the receivers’ play screen. The director sees every broadcast and can turn player broadcasts off. Messages go through a content check.")
    static let playerOnlyLeader = CheinCopy(zh: "现在只有队长能发队伍广播。需要通知全队时，请找队长。", en: "Only the leader can send a team broadcast for now. Ask your leader to tell the team.")
    static let sendUnknown = CheinCopy(zh: "没确认是否发出，请先别重复发送", en: "Not sure it was sent — please don’t send it again yet")
    static let quick: [CheinCopy] = [
        CheinCopy(zh: "我们到第 3 站了", en: "We reached stop 3"),
        CheinCopy(zh: "等等我，马上到", en: "Wait for me, almost there"),
        CheinCopy(zh: "这一题有人会吗？", en: "Anyone know this one?"),
        CheinCopy(zh: "先去下一站，回头再补", en: "Go on to the next stop, we’ll come back"),
    ]
    // station card
    static let seeResult = CheinCopy(zh: "去看本局结果", en: "See this run’s result")
}

// MARK: - Session actions

extension L19Session {
    static let v4HoldMilliseconds: UInt64 = 3000
    static let v4TapMilliseconds: UInt64 = 180
    static let v4BroadcastMax = 50

    /// The review states open their sheet once, after the page settles (proto `decorate()`: 300 ms).
    func v4ApplyReviewState() {
        guard v4Menu, !v4.reviewOpened else { return }
        let target: L19Sheet?
        switch state {
        case "menu", "menu-free", "contact", "holding": target = .tools
        case "team-pos": target = .v4TeamPos
        case "board": target = .v4Board
        case "station": target = .v4Station
        case "broadcast": target = .v4Broadcast
        default: target = nil
        }
        guard let target else { return }
        v4.reviewOpened = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard let self, self.sheet == nil else { return }
            self.sheet = target
            if self.state == "contact" {
                self.v4Contact(L19V4Sample.contact(free: false, lang: .zh))
            }
        }
    }

    /// 联系主办 / 联系商家: close the sheet, then the A alert 拨打「…」的电话？ (zzz-1219c-play-menu.js `PM.call`).
    func v4Contact(_ contact: L19PlayContactInfo) {
        v4.call = contact
        shutSheets()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard let self, self.v4.call == contact else { return }
            self.ask(
                .callContact,
                title: contact.merchant ? L19V4Copy.contactShop : L19V4Copy.contactHost,
                message: CheinCopy(zh: "拨打「\(contact.name)」的电话？", en: "Call \(contact.name)?"),
                confirm: L19V4Copy.dial,
                cancel: L19V4Copy.cancel
            )
        }
    }

    /// The system call, only after the A alert. Nothing about the player's location is sent.
    func dialPending() {
        guard let contact = v4.call else { return }
        v4.call = nil
        let digits = contact.phone.filter { "0123456789+".contains($0) }
        guard !digits.isEmpty, let url = URL(string: "tel:\(digits)") else { return }
        #if os(iOS)
        UIApplication.shared.open(url)
        #endif
        pulse(.light)
    }

    /// Tap (< 180 ms) on 暂停这一局: pause / resume. Local clock only — the live run keeps its server-side clock.
    func v4TogglePause() {
        paused.toggle()
        report(paused ? L19V4Copy.paused : L19V4Copy.resumed, haptic: .medium)
    }

    /// Held 3 s: end the run (the hold is the confirmation, as in the mini-program) and open the run's result.
    func v4EndRun() {
        shutSheets()
        pulse(.heavy)
        report(L19V4Copy.ended, haptic: nil)
        go("play-recap")
    }

    /// Station card 「去<下一站> ›」: the next stop's ahead sheet.
    func v4Next(_ stopID: String) {
        currentStopID = stopID
        arrived = false
        shutSheets()
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 320_000_000)
            self?.sheet = .stop
        }
    }

    var v4StopsLeft: Int { theme.orderedStops.filter { !doneStops.contains($0.id) }.count }

    /// 本场全部 at most once every 10 minutes.
    var v4AllLocked: Bool {
        guard let at = v4.allAt else { return false }
        return Date().timeIntervalSince(at) < 600
    }

    /// Director's 允许队员广播 is off (review state `broadcast-off`; no endpoint carries the switch yet).
    var v4BroadcastOff: Bool { state == "broadcast-off" }
}

// MARK: - 更多 pill and pinned broadcast (over the game / the live run)

struct L19V4PlayOverlay: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var pinned: L19TeamRead?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear.allowsHitTesting(false)
            if model.state == "team-broadcast" || pinned?.broadcast != nil {
                VStack {
                    banner
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.rowHeight * 2)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            pill
                .padding(.leading, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
        }
        .onAppear { model.v4ApplyReviewState() }
        .task(id: model.routeParams) { await loadPinned() }
    }

    private var pill: some View {
        Button {
            model.sheet = .tools
            model.pulse()
        } label: {
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "ellipsis")
                    .font(.chein(.body, weight: .semibold))
                Text(L19V4Copy.more.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(.ultraThinMaterial, in: Capsule())
        }
        .buttonStyle(L19Press())
        .accessibilityLabel(Text(L19V4Copy.moreLabel.text(lang)))
        .accessibilityIdentifier("play.v4.more")
    }

    private var banner: some View {
        let sample = L19V4Sample.team(lang: lang)
        let text = pinned?.broadcast ?? sample.broadcast ?? ""
        let from = pinned?.broadcastFrom ?? (pinned == nil ? sample.broadcastFrom : nil) ?? L19V4Copy.leader.text(lang)
        return HStack(alignment: .center, spacing: CheinRadius.s) {
            Text(L19V4Copy.broadcastPill.text(lang))
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, CheinRadius.xs / 2)
                .background(CheinColor.accent, in: CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L19Text(text: from, style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                L19Text(text: text, style: .subhead, lines: 3)
            }
            Button {
                model.sheet = model.v4BroadcastOff ? .v4BroadcastOff : .v4Broadcast
            } label: {
                Text(L19V4Copy.reply.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L19Press())
        }
        .padding(CheinRadius.s)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.updatesFrequently)
    }

    /// The leader's pinned text from `team-progress.broadcast` (live). Samples show only in the review state.
    private func loadPinned() async {
        guard let data = model.toolsData, let scope = model.playScope else { return }
        if case .loaded(let read) = await data.l19Team(scope: scope) { pinned = read }
    }
}

// MARK: - Tools sheet

struct L19V4Tools: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var contact: L19PlayContactInfo?
    @State private var team: L19TeamRead?

    private var free: Bool { model.v4Free }
    private var local: Bool { !model.liveRun }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if free {
                L19Text(text: L19V4Copy.freeTools.text(lang), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            }
            if !free { broadcastRow }
            if let contact { contactGroup(contact) }
            if free {
                row(L19V4Copy.entry, L19V4Copy.perksSub, icon: "ticket") { openEntry() }
                row(L19V4Copy.journal, L19V4Copy.journalSub, icon: "book") { openJournal() }
            } else {
                row(L19V4Copy.samePath, L19V4Copy.samePathSub, icon: "person.2", value: lang == .en ? "No. 2" : "第 2 名") {
                    model.sheet = .v4Board
                }
                L19V4HoldRow()
                if let team {
                    row(L19V4Copy.teamPos, CheinCopy(zh: team.teamName, en: team.teamName), icon: "person.3", value: "\(team.arrived)/\(team.total)") {
                        model.sheet = .v4TeamPos
                    }
                }
                if local {
                    row(L19V4Copy.switchChapter,
                        CheinCopy(zh: "\(L19ChapterWords.title(model.chapterIndex, lang: .zh)) · 共 \(model.playable.count) 章",
                                  en: "\(L19ChapterWords.title(model.chapterIndex, lang: .en)) · \(model.playable.count) in all"),
                        icon: "arrow.triangle.branch") { model.sheet = .chapters }
                }
                row(L19V4Copy.journal, L19V4Copy.journalSub, icon: "book") { openJournal() }
                row(L19V4Copy.perks, L19V4Copy.perksSub, icon: "ticket") { openEntry() }
                L19SectionTitle(text: "")
                if local {
                    row(L19Copy.cast, L19Copy.castDetail, icon: "person.crop.rectangle.stack") { model.sheet = .cast }
                    row(L19Copy.hint, model.currentStop?.name ?? L19Copy.noStop, icon: "lightbulb") { model.sheet = .hints }
                    row(L19Copy.clues, L19Copy.cluesDetail, icon: "magnifyingglass") { model.sheet = .clues }
                    row(L19Copy.rewards, L19Copy.bagAndTasks, icon: "gift") { model.sheet = .bag }
                }
                row(L19V4Copy.scan, L19V4Copy.scanSub, icon: "qrcode.viewfinder") { openScan() }
            }
            toggle(L19V4Copy.trail, L19V4Copy.trailSub, model.footprints) { model.toggleFootprints() }
            toggle(L19V4Copy.remind, L19V4Copy.remindSub, model.reminderOn) { model.toggleReminder() }
            if local && !free {
                toggle(L19Copy.music, L19Copy.musicDetail, model.musicOn) { model.toggleMusic() }
                toggle(L19Copy.narration, L19Copy.narrationDetail, model.narration) { model.toggleNarration() }
                toggle(L19Copy.motion, L19Copy.motionDetail, model.motionOn) { model.toggleMotion() }
            }
        }
        .task { await load() }
    }

    // 队伍广播 (first row; greyed with the reason when the director turned it off)
    @ViewBuilder private var broadcastRow: some View {
        if model.v4BroadcastOff {
            Button { model.sheet = .v4BroadcastOff } label: {
                rowLabel(L19V4Copy.broadcast, L19V4Copy.broadcastOff, icon: "bubble.left", value: nil)
                    .opacity(0.6)
            }
            .buttonStyle(L19PressStyle())
            .accessibilityHint(Text(L19V4Copy.broadcastOff.text(lang)))
        } else if model.v4.broadcastLeft > 0 {
            row(L19V4Copy.broadcast,
                CheinCopy(zh: "对你的队伍或本场说一句 · 还能发 \(model.v4.broadcastLeft) 条",
                          en: "Say something to your team or the session · \(model.v4.broadcastLeft) left"),
                icon: "bubble.left") {
                model.v4.sent = nil
                model.sheet = .v4Broadcast
            }
        } else {
            row(L19V4Copy.broadcast, L19V4Copy.broadcastUsedUp, icon: "bubble.left") {
                model.report(L19V4Copy.broadcastUsedUp)
            }
        }
    }

    private func contactGroup(_ contact: L19PlayContactInfo) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            row(contact.merchant ? L19V4Copy.contactShop : L19V4Copy.contactHost,
                CheinCopy(zh: contact.name, en: contact.name), icon: "phone") {
                model.v4Contact(contact)
            }
            .accessibilityIdentifier("play.v4.contact")
            L19Text(text: L19V4Copy.dialNote.text(lang), style: .footnote, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private func openJournal() {
        if local {
            model.sheet = nil
            model.show("journal")
        } else {
            model.go("journey-report")
        }
    }

    private func openEntry() {
        if local { model.sheet = .qr } else { model.go("ticket-wallet") }
    }

    private func openScan() {
        if local { model.scanArrive() } else { model.go("play-scan") }
    }

    private func load() async {
        let sample = model.v4SamplesAllowed && model.toolsData == nil
        if let data = model.toolsData, let scope = model.playScope {
            contact = await data.l19Contact(scope: scope)
            if !free, case .loaded(let read) = await data.l19Team(scope: scope) { team = read }
        } else if sample {
            contact = L19V4Sample.contact(free: free, lang: lang)
            team = free ? nil : L19V4Sample.team(lang: lang)
        }
    }

    private func row(_ title: CheinCopy, _ detail: CheinCopy, icon: String, value: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) { rowLabel(title, detail, icon: icon, value: value) }
            .buttonStyle(L19PressStyle())
    }

    private func rowLabel(_ title: CheinCopy, _ detail: CheinCopy, icon: String, value: String?) -> some View {
        HStack(spacing: CheinSpace.side) {
            Image(systemName: icon)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L19Text(text: title.text(lang), style: .body, weight: .semibold)
                L19Text(text: detail.text(lang), style: .footnote, color: CheinColor.textSecondary)
            }
            if let value {
                Text(value)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .monospacedDigit()
            }
            Image(systemName: "chevron.right")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .contentShape(Rectangle())
    }

    private func toggle(_ title: CheinCopy, _ detail: CheinCopy, _ isOn: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L19Text(text: title.text(lang), style: .body, weight: .semibold)
                L19Text(text: detail.text(lang), style: .footnote, color: CheinColor.textSecondary)
            }
            Toggle(title.text(lang), isOn: Binding(get: { isOn }, set: { _ in action() }))
                .labelsHidden()
                .tint(CheinColor.success)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

// MARK: - 暂停这一局: tap pauses / resumes, hold 3 s ends (red fill 还有 n 站未完成 · 松开取消)

struct L19V4HoldRow: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var down = false
    @State private var holding = false
    @State private var fill: CGFloat = 0
    @State private var fired = false
    @State private var press = 0

    private var title: CheinCopy { model.paused ? L19V4Copy.resume : L19V4Copy.pause }

    private var sub: String {
        if holding || model.state == "holding" && !model.v4.reviewOpened {
            let left = model.v4StopsLeft
            return left > 0
                ? CheinCopy(zh: "还有 \(left) 站未完成 · 松开取消", en: "\(left) stops not done · let go to cancel").text(lang)
                : L19V4Copy.letGo.text(lang)
        }
        return (model.paused ? L19V4Copy.resumeSub : L19V4Copy.pauseSub).text(lang)
    }

    var body: some View {
        HStack(spacing: CheinSpace.side) {
            Image(systemName: model.paused ? "play.fill" : "clock")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.warning.opacity(0.8), in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L19Text(text: title.text(lang), style: .body, weight: .semibold)
                L19Text(text: sub, style: .footnote, color: holding ? CheinColor.destructive : CheinColor.textSecondary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .background(alignment: .leading) {
            GeometryReader { geo in
                CheinColor.destructive.opacity(0.28)
                    .frame(width: geo.size.width * fill)
            }
            .allowsHitTesting(false)
        }
        .background(CheinColor.surface)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in begin() }
                .onEnded { _ in end() }
        )
        .cheinHaptic(.heavy, trigger: press)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text(model.paused
            ? CheinCopy(zh: "继续这一局，长按结束本次", en: "Resume this run, hold to end it").text(lang)
            : CheinCopy(zh: "暂停这一局，长按结束本次", en: "Pause this run, hold to end it").text(lang)))
        .accessibilityAction { model.v4TogglePause() }
        .accessibilityAction(named: Text(CheinCopy(zh: "结束这一局", en: "End this run").text(lang))) { model.v4EndRun() }
        .onAppear {
            // Review state `holding`: the bar half filled, as the prototype shows it.
            if model.state == "holding" { fill = 0.55 }
        }
    }

    private func begin() {
        guard !down else { return }
        down = true
        fired = false
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: L19Session.v4TapMilliseconds * 1_000_000)
            guard down else { return }
            holding = true
            fill = 0
            let total = L19Session.v4HoldMilliseconds
            if reduceMotion {
                fill = 1
            } else {
                withAnimation(.linear(duration: Double(total) / 1000)) { fill = 1 }
            }
            try? await Task.sleep(nanoseconds: total * 1_000_000)
            guard down, holding else { return }
            fired = true
            press += 1
            down = false
            holding = false
            model.v4EndRun()
        }
    }

    private func end() {
        let wasHolding = holding
        down = false
        holding = false
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) { fill = 0 }
        if !wasHolding && !fired { model.v4TogglePause() }
    }
}

// MARK: - 同行者榜 (C)

struct L19V4Board: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var load: CheinLoad<L19BoardRead> = .loading

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            switch load {
            case .loading:
                ProgressView().frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            case .failed:
                L19Text(text: L19V4Copy.boardFailed.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
            case .empty:
                L19Text(text: L19V4Copy.unavailable.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
            case .loaded(let read):
                if read.rows.isEmpty {
                    L19Text(text: L19V4Copy.boardEmpty.text(lang), style: .subhead, color: CheinColor.textSecondary, align: .center)
                        .padding(.vertical, CheinSpace.side)
                } else {
                    VStack(spacing: 0) {
                        ForEach(read.rows) { row in
                            boardRow(row, first: row.rank == 1, mine: false)
                        }
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                if let me = read.me {
                    boardRow(L19BoardRow(id: me.id, rank: me.rank, name: L19V4Copy.me.text(lang), score: me.score, time: me.time), first: false, mine: true)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                L19Text(text: L19V4Copy.boardRule.text(lang), style: .footnote, color: CheinColor.textSecondary)
            }
        }
        .task { await read() }
    }

    private func boardRow(_ row: L19BoardRow, first: Bool, mine: Bool) -> some View {
        HStack(spacing: CheinRadius.s) {
            Text(row.rank.map(String.init) ?? "—")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(first ? CheinColor.d20Light : CheinColor.textSecondary)
                .monospacedDigit()
                .frame(minWidth: CheinSpace.titleToContent)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L19Text(text: row.name, style: .body, weight: .semibold)
                L19Text(text: CheinCopy(zh: "\(row.score) 关", en: "\(row.score) stops").text(lang) + (row.time.map { " · \($0)" } ?? ""),
                        style: .footnote, color: CheinColor.textSecondary)
            }
            if first {
                Image(systemName: "star.fill").foregroundStyle(CheinColor.d20Light).accessibilityHidden(true)
            }
            if !mine {
                Button {
                    model.go("im-chat", params: ["id": row.name])
                } label: {
                    Text(L19V4Copy.sayHi.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L19Press())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func read() async {
        if let data = model.toolsData, let scope = model.playScope {
            load = await data.l19Board(scope: scope)
        } else if model.v4SamplesAllowed {
            load = .loaded(model.state == "board-empty" ? L19V4Sample.emptyBoard : L19V4Sample.board(lang: lang))
        } else {
            load = .empty
        }
    }
}

// MARK: - 队伍位置 (D): dark map + member list

struct L19V4TeamPositions: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var load: CheinLoad<L19TeamRead> = .loading

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            switch load {
            case .loading:
                ProgressView().frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
            case .failed:
                L19Text(text: L19V4Copy.teamFailed.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
            case .empty:
                L19Text(text: L19V4Copy.noTeam.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
            case .loaded(let team):
                L19Text(text: CheinCopy(zh: "\(team.teamName) · \(team.arrived)/\(team.total) 人已到", en: "\(team.teamName) · \(team.arrived)/\(team.total) here").text(lang),
                        style: .footnote, color: CheinColor.textSecondary)
                map(team)
                L19Text(text: "\(L19V4Copy.myTeam.text(lang)) · \(team.arrived)/\(team.total)", style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                VStack(spacing: 0) {
                    ForEach(team.members) { member in
                        memberRow(member)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                L19Text(text: L19V4Copy.posNote.text(lang), style: .footnote, color: CheinColor.textSecondary)
                CheinButton(L19V4Copy.done.text(lang), kind: .secondary) { model.sheet = nil }
            }
        }
        .task { await read() }
        .task(id: model.playScope) { await poll() }
    }

    private func map(_ team: L19TeamRead) -> some View {
        let located = team.members.filter { $0.x != nil && $0.y != nil }
        return ZStack(alignment: .topLeading) {
            L19Photo(name: L19Media.map)
            GeometryReader { geo in
                ForEach(Array(L19V4Sample.pins.enumerated()), id: \.offset) { index, pin in
                    Text("\(index + 1)")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(index < 3 ? CheinColor.success : CheinColor.primaryFill, in: Circle())
                        .position(x: geo.size.width * pin.x / 100, y: geo.size.height * pin.y / 100)
                        .accessibilityHidden(true)
                }
                ForEach(located) { member in
                    Text(String(member.name.prefix(1)))
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(member.me ? CheinColor.accent : (member.arrived ? CheinColor.success : CheinColor.warning), in: Circle())
                        .overlay(Circle().stroke(CheinColor.textPrimary, lineWidth: 2))
                        .position(x: geo.size.width * (member.x ?? 0) / 100, y: geo.size.height * (member.y ?? 0) / 100)
                        .accessibilityHidden(true)
                }
            }
            Text(L19V4Copy.live15.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, CheinRadius.xs / 2)
                .background(CheinColor.success.opacity(0.9), in: Capsule())
                .padding(CheinRadius.s)
            if located.isEmpty {
                VStack {
                    Spacer(minLength: 0)
                    L19Text(text: L19V4Copy.posMissing.text(lang), style: .footnote, color: CheinColor.textPrimary, align: .center)
                        .padding(CheinRadius.s)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                        .padding(CheinRadius.s)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(height: CheinSpace.rowHeight * 5)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "队伍位置地图", en: "Map of team positions").text(lang)))
    }

    private func memberRow(_ member: L19TeamMember) -> some View {
        HStack(spacing: CheinRadius.s) {
            Text(String(member.name.prefix(1)))
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                .background(member.me ? CheinColor.accent : (member.arrived ? CheinColor.success : CheinColor.warning), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                HStack(spacing: CheinRadius.xs) {
                    Text(member.name).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text((member.me ? L19V4Copy.me : member.leader ? L19V4Copy.leader : L19V4Copy.member).text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinRadius.xs)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                }
                if let detail = member.detail {
                    L19Text(text: detail.text(lang), style: .footnote, color: CheinColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text((member.arrived ? L19V4Copy.here : L19V4Copy.onWay).text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(member.arrived ? CheinColor.success : CheinColor.textSecondary)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }

    private func read() async {
        if let data = model.toolsData, let scope = model.playScope {
            load = await data.l19Team(scope: scope)
        } else if model.v4SamplesAllowed {
            load = .loaded(L19V4Sample.team(lang: lang))
        } else {
            load = .empty
        }
    }

    /// 实时 · 每 15 秒更新: re-read while the sheet is open (live only).
    private func poll() async {
        guard model.toolsData != nil else { return }
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            guard !Task.isCancelled else { return }
            await read()
        }
    }
}

// MARK: - 队伍广播 (D): compose / sent

struct L19V4Broadcast: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var toAll = false
    @State private var text = ""
    @State private var sending = false
    @State private var team: L19TeamRead?
    @State private var refusal: String?

    private var teamCount: Int { team?.total ?? 5 }
    private var allCount: Int { 18 }
    private var reach: Int { toAll ? allCount : teamCount }
    private var live: Bool { model.toolsData != nil && model.playScope != nil }
    /// Live: only the leader has an endpoint (to the own team). Players see why instead of a send that cannot work.
    private var canSend: Bool { !live || team?.isLeader == true }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: CheinCopy(zh: "外滩夜行 · 霓虹拾光 · 你在三队", en: "Bund Night Walk · you are in Team 3").text(lang),
                    style: .footnote, color: CheinColor.textSecondary)
            if let sent = model.v4.sent {
                sentView(sent)
            } else {
                compose
            }
        }
        .task { await loadTeam() }
    }

    @ViewBuilder private var compose: some View {
        L19Text(text: L19V4Copy.sendTo.text(lang), style: .caption, color: CheinColor.textSecondary)
        HStack(spacing: CheinRadius.s) {
            target(false, L19V4Copy.toTeam, CheinCopy(zh: "\(teamCount) 人", en: "\(teamCount) people"), disabled: false)
            target(true, L19V4Copy.toAll,
                   model.v4AllLocked ? L19V4Copy.allLocked : CheinCopy(zh: "4 队 · \(allCount) 人", en: "4 teams · \(allCount) people"),
                   disabled: model.v4AllLocked || live)
        }
        .accessibilityElement(children: .contain)
        L19Text(text: L19V4Copy.message.text(lang), style: .caption, color: CheinColor.textSecondary)
        ZStack(alignment: .bottomTrailing) {
            TextField(L19V4Copy.placeholder.text(lang), text: Binding(get: { text }, set: { text = String($0.prefix(L19Session.v4BroadcastMax)) }), axis: .vertical)
                .lineLimit(3...5)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
                .cheinFieldBackground(CheinRadius.continuous(CheinRadius.m))
                .accessibilityLabel(Text(CheinCopy(zh: "广播内容", en: "Broadcast message").text(lang)))
            Text("\(text.count)/\(L19Session.v4BroadcastMax)")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .monospacedDigit()
                .padding(CheinRadius.s)
        }
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.s) {
                ForEach(Array(L19V4Copy.quick.enumerated()), id: \.offset) { _, phrase in
                    CheinChip(phrase.text(lang), isOn: text == phrase.text(lang)) {
                        text = String(phrase.text(lang).prefix(L19Session.v4BroadcastMax))
                    }
                }
            }
        }
        VStack(spacing: 0) {
            fact(L19V4Copy.left, CheinCopy(zh: "\(model.v4.broadcastLeft) 条", en: "\(model.v4.broadcastLeft)").text(lang))
            fact(L19V4Copy.reach, CheinCopy(zh: "\(reach) 人", en: "\(reach) people").text(lang))
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        L19Text(text: (canSend ? L19V4Copy.rules : L19V4Copy.playerOnlyLeader).text(lang), style: .footnote, color: CheinColor.textSecondary)
        if let refusal {
            L19Text(text: refusal, style: .footnote, color: CheinColor.destructive)
        }
        CheinButton(sending ? CheinCopy(zh: "正在发出…", en: "Sending…").text(lang) : L19V4Copy.send.text(lang),
                    enabled: canSend && !sending && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    haptic: .light) {
            Task { await send() }
        }
    }

    private func sentView(_ sent: L19V4Sent) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(spacing: CheinRadius.xs) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinColor.success)
                    .accessibilityHidden(true)
                L19Text(text: L19V4Copy.sent.text(lang), style: .title2, weight: .bold, align: .center)
                L19Text(text: CheinCopy(zh: "\(sent.reached) 人", en: "\(sent.reached) people").text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
            }
            .frame(maxWidth: .infinity)
            VStack(spacing: 0) {
                fact(L19V4Copy.reach, CheinCopy(zh: "\(sent.reached) 人", en: "\(sent.reached) people").text(lang))
                fact(L19V4Copy.notSent, CheinCopy(zh: "0 人", en: "0 people").text(lang))
                fact(L19V4Copy.left, CheinCopy(zh: "\(model.v4.broadcastLeft) 条", en: "\(model.v4.broadcastLeft)").text(lang))
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            L19Text(text: sent.text, style: .body)
                .padding(CheinSpace.side)
                .overlay(alignment: .leading) { CheinColor.accent.frame(width: 3) }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            CheinButton(L19V4Copy.done.text(lang)) {
                model.v4.sent = nil
                model.sheet = nil
            }
        }
    }

    private func target(_ all: Bool, _ title: CheinCopy, _ sub: CheinCopy, disabled: Bool) -> some View {
        let on = toAll == all
        return Button {
            toAll = all
            model.pulse()
        } label: {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                Text(title.text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text(sub.text(lang)).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
            }
            .padding(CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(on ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay(CheinRadius.continuous(CheinRadius.m).stroke(on ? CheinColor.primaryFill : .clear, lineWidth: 1.5))
        }
        .buttonStyle(L19Press())
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func fact(_ key: CheinCopy, _ value: String) -> some View {
        HStack {
            L19Text(text: key.text(lang), style: .body, weight: .semibold)
            Text(value).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).monospacedDigit()
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
    }

    private func loadTeam() async {
        if let data = model.toolsData, let scope = model.playScope {
            if case .loaded(let read) = await data.l19Team(scope: scope) { team = read }
        } else if model.v4SamplesAllowed {
            team = L19TeamRead(teamName: "", arrived: 0, total: 5, isLeader: false, members: [], broadcast: nil)
        }
    }

    private func send() async {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty, !sending, canSend else { return }
        sending = true
        refusal = nil
        defer { sending = false }
        if let data = model.toolsData, let scope = model.playScope {
            switch await data.l19Broadcast(scope: scope, text: body) {
            case .sent(let reached):
                finish(body, reached: reached)
            case .refused(let message):
                refusal = message
                model.pulse(.warning)
            case .unknown:
                refusal = L19V4Copy.sendUnknown.text(lang)
                model.pulse(.warning)
            case .unavailable:
                refusal = L19V4Copy.playerOnlyLeader.text(lang)
            }
        } else {
            // Debug review sample: no server write, the sent view only.
            try? await Task.sleep(nanoseconds: 600_000_000)
            finish(body, reached: reach)
        }
    }

    private func finish(_ body: String, reached: Int) {
        model.v4.broadcastLeft = max(0, model.v4.broadcastLeft - 1)
        if toAll { model.v4.allAt = Date() }
        model.v4.sent = L19V4Sent(reached: reached, text: body)
        text = ""
        model.pulse(.success)
    }
}

// MARK: - 队员广播已关闭 (C)

struct L19V4BroadcastOffSheet: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: L19V4Copy.broadcastOffLong.text(lang), style: .body, color: CheinColor.textSecondary)
            CheinButton(L19V4Copy.ok.text(lang)) { model.sheet = nil }
        }
    }
}

// MARK: - Station card (C): 第 n 站 · 已完成, story, result, 去<下一站> ›

struct L19V4Station: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let stops = model.theme.orderedStops
        let id = model.v4.stationID ?? stops.first(where: { model.doneStops.contains($0.id) })?.id ?? stops.first?.id
        if let index = stops.firstIndex(where: { $0.id == id }) {
            let stop = stops[index]
            let next = index + 1 < stops.count ? stops[index + 1] : nil
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                L19Text(text: stop.name.text(lang), style: .title2, weight: .bold)
                L19Text(text: stop.address.text(lang), style: .footnote, color: CheinColor.textSecondary)
                L19Text(text: stop.story.text(lang), style: .body)
                    .padding(.top, CheinRadius.s)
                if let result = model.kitResults[stop.id] {
                    L19Text(text: "✓ \(result.text(lang))", style: .footnote, color: CheinColor.textSecondary)
                }
                Button {
                    if let next { model.v4Next(next.id) } else { model.go("play-recap") }
                } label: {
                    Text(next.map { CheinCopy(zh: "去\($0.name.zh) ›", en: "Go to \($0.name.en) ›").text(lang) } ?? "\(L19V4Copy.seeResult.text(lang)) ›")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L19Press())
                .padding(.top, CheinRadius.s)
            }
        }
    }
}

extension L19Sheet {
    /// v4 sheet titles (the host draws them with the round ×).
    @MainActor
    func v4Title(_ model: L19Session, lang: CheinLang) -> String? {
        switch self {
        case .v4Board: return L19V4Copy.board.text(lang)
        case .v4TeamPos: return L19V4Copy.teamPos.text(lang)
        case .v4Broadcast, .v4BroadcastOff: return L19V4Copy.broadcast.text(lang)
        case .v4Station:
            let stops = model.theme.orderedStops
            let id = model.v4.stationID ?? stops.first(where: { model.doneStops.contains($0.id) })?.id ?? stops.first?.id
            let number = stops.first(where: { $0.id == id })?.number ?? 1
            return CheinCopy(zh: "第 \(number) 站 · 已完成", en: "Stop \(number) · done").text(lang)
        case .tools where model.v4Menu && model.v4Free:
            return L19V4Copy.freeTools.text(lang)
        default: return nil
        }
    }
}
