import CheinDesign
import CheinRoute
import SwiftUI

// wave-1224 O5 — a game must never lose progress or trap the player.
//
// Rules this file encodes (each one has a unit test in Tests/L19GamesTests/Resilience.swift):
// - Every return (relaunch, back from the background, reconnect, another account) reads the server first.
//   Nothing is replayed automatically; an unsettled answer is confirmed from its receipt, or the player chooses to
//   send the same journaled command again (same request id) when the runtime allows it.
// - Timers and on-site actions never continue silently: going to the background pauses the clock and closes the
//   open station, and a long absence asks before the run goes on.
// - A station is reported done once per run, however many times the same receipt is read back (no double reward).
// - A content version change mid-play never mixes versions: the player chooses to continue on the new version or
//   to save and exit.
// - Every dead end (permission refused, model unavailable, embedded game crashed or failed, place closed or unsafe,
//   location sharing stopped) has a safe continue path and a 'save and exit'.

/// The play-session recovery screens. Each raw value is a play-session state (Catalog) and a CheinHost state.
public enum L19Recovery: String, CaseIterable, Sendable {
    /// A submitted answer / arrival / code whose outcome the server has not settled (offline, app killed).
    case pending = "recover-pending"
    /// Back after a relaunch or a long absence: the server was read first; the run waits for the player.
    case resumed = "recover-resumed"
    /// Another account signed in while the run was open: nothing of the old account is shown or sent.
    case account = "recover-account"
    /// The play's content changed version mid-play.
    case version = "recover-version"
    /// Location or camera refused.
    case permission = "recover-permission"
    /// The on-device / AI model a station needs is unavailable.
    case model = "recover-model"
    /// The embedded web game crashed or failed to load (Monopoly, Mist, Orienteering, the theme world).
    case web = "recover-web"
    /// The station's place is closed or unsafe right now.
    case closed = "station-closed"
    /// Left the team or location was revoked: this phone stopped sharing its position.
    case sharingOff = "sharing-off"

    /// Recovery states every embedded game page carries (the web wrapper's crash / load failure).
    static let webPages: Set<String> = ["monopoly", "city-fog", "orienteering", "orient-world", "play-session"]

    static func of(_ state: String) -> L19Recovery? { L19Recovery(rawValue: state) }
}

/// What brought the player back to a running play.
public enum L19ResumeTrigger: Sendable, Equatable {
    /// Cold launch with a play open (killed in the background, crash, update).
    case relaunch
    /// Back to the foreground after `seconds` away.
    case foreground(seconds: TimeInterval)
    /// The network came back.
    case reconnected
}

/// What to do on a return. `readFirst` is always true and `replay` always false: the server decides, the phone never
/// re-sends on its own.
public struct L19ResumePlan: Sendable, Equatable {
    public let readFirst: Bool
    public let replay: Bool
    /// The run's clock and on-site actions stay paused until the player continues.
    public let holdClock: Bool
    /// The open station sheet closes: an arrival fix or a scan from before the absence is stale.
    public let closeStation: Bool
    /// Ask before the run goes on (a long absence).
    public let askToContinue: Bool
}

public enum L19ResumePolicy {
    /// A short trip to another app (a message, the camera) keeps the open station.
    public static let shortAway: TimeInterval = 60
    /// From this absence on (the 30-minute case) the run asks before it goes on.
    public static let longAway: TimeInterval = 30 * 60

    public static func plan(_ trigger: L19ResumeTrigger) -> L19ResumePlan {
        switch trigger {
        case .relaunch:
            // A cold open of a play is the same as a relaunch mid-play: the read decides; a pending command asks.
            return L19ResumePlan(readFirst: true, replay: false, holdClock: true, closeStation: true, askToContinue: false)
        case .foreground(let seconds):
            let away = max(0, seconds)
            return L19ResumePlan(readFirst: true, replay: false, holdClock: away >= shortAway,
                                 closeStation: away >= shortAway, askToContinue: away >= longAway)
        case .reconnected:
            return L19ResumePlan(readFirst: true, replay: false, holdClock: false, closeStation: false, askToContinue: false)
        }
    }

    /// The screen to show after the read that a return triggered. `previousAccount` / `previousVersion` are what the
    /// page held before; nil means it held nothing yet (first read).
    public static func screen(after read: L19PlayRead, plan: L19ResumePlan, previousVersion: String?) -> L19Recovery? {
        guard read.availability == .active else { return nil }
        if versionChanged(from: previousVersion, to: read.contentVersion) { return .version }
        switch read.submission {
        case .checking?, .pending?: return .pending
        default: break
        }
        return plan.askToContinue ? .resumed : nil
    }

    /// True only when both versions are known and differ; an unknown version never blocks a run.
    public static func versionChanged(from previous: String?, to next: String?) -> Bool {
        guard let previous = previous?.trimmingCharacters(in: .whitespaces), !previous.isEmpty,
              let next = next?.trimmingCharacters(in: .whitespaces), !next.isEmpty else { return false }
        return previous != next
    }

    /// A different signed-in account than the one the page read for. Unknown keys never count as a switch.
    public static func accountChanged(from previous: String?, to next: String?) -> Bool {
        guard let previous, !previous.isEmpty else { return false }
        return previous != (next ?? "")
    }
}

/// Stations this run already reported done. A receipt read back twice (retry, relaunch, refresh) reports once.
public struct L19RewardLedger: Sendable, Equatable {
    private(set) var reported: Set<Int> = []

    public init(done: [Int] = []) {
        reported = Set(done)
    }

    /// True the first time `stationID` lands as done; false for every later readback of the same station.
    public mutating func first(_ stationID: Int) -> Bool {
        reported.insert(stationID).inserted
    }

    public func has(_ stationID: Int) -> Bool {
        reported.contains(stationID)
    }

    /// Adopt the server's done set without reporting (first read, relaunch).
    public mutating func adopt(_ read: L19PlayRead) {
        reported.formUnion(read.stations.filter { $0.done }.map(\.id))
    }

    public mutating func reset() {
        reported = []
    }
}

enum L19RecoveryCopy {
    static let saveAndExit = CheinCopy(zh: "保存并退出", en: "Save and exit")
    static let saved = CheinCopy(zh: "已保存，下次从这里继续", en: "Saved. Continue here next time")
    static let savedLocal = CheinCopy(zh: "已退出，进度保存在本机", en: "Exited. Progress saved on this device")
    static let saveFailed = CheinCopy(zh: "保存未确认，计时可能未保存。可重试，再点一次直接退出",
                                      en: "Save not confirmed. The timer may not be saved. Try again, or tap again to exit")
    static let leftUnsaved = CheinCopy(zh: "已退出，计时可能未保存", en: "Exited. The timer may not be saved")
    static let checkAgain = CheinCopy(zh: "再核对一次", en: "Check again")
    static let sendSame = CheinCopy(zh: "重新发送同一个答案", en: "Send the same answer again")
    static let viewStops = CheinCopy(zh: "先看站点", en: "See the stops")
    static let continueRun = CheinCopy(zh: "继续这一局", en: "Continue this game")
    static let reload = CheinCopy(zh: "重新读取", en: "Reload")
    static let exit = CheinCopy(zh: "退出", en: "Exit")
    static let newVersion = CheinCopy(zh: "用新版本继续", en: "Continue on the new version")
    static let openSettings = CheinCopy(zh: "去设置打开", en: "Open Settings")
    static let useCode = CheinCopy(zh: "改用现场编号", en: "Use the on-site number")
    static let continueWithout = CheinCopy(zh: "不用它继续", en: "Continue without it")
    static let reloadGame = CheinCopy(zh: "重新载入游戏", en: "Reload the game")
    /// recover-web without a play scope: nothing is known about progress.
    static let reloadShort = CheinCopy(zh: "重新载入", en: "Reload")
    static let otherStop = CheinCopy(zh: "换一站", en: "Pick another stop")
    static let skipSafely = CheinCopy(zh: "安全跳过这一站", en: "Skip this stop safely")
    static let continueSolo = CheinCopy(zh: "自己继续", en: "Continue on my own")
    static let notSent = CheinCopy(zh: "待你确认，尚未发送", en: "Awaiting your confirmation. Not sent")
    static let sameSent = CheinCopy(zh: "已重新发送，不会重复计分", en: "Resent. It won't score twice")

    static func title(_ recovery: L19Recovery) -> CheinCopy {
        switch recovery {
        case .pending: return CheinCopy(zh: "上次提交还没确认", en: "Your last submission isn't confirmed")
        case .resumed: return CheinCopy(zh: "欢迎回来", en: "Welcome back")
        case .account: return CheinCopy(zh: "已切换账号", en: "You switched accounts")
        case .version: return CheinCopy(zh: "这一局更新了版本", en: "This game has a new version")
        case .permission: return CheinCopy(zh: "权限未开启", en: "Permission is off")
        case .model: return CheinCopy(zh: "识别暂不可用", en: "Recognition unavailable")
        case .web: return L19Copy.gameFailed
        case .closed: return CheinCopy(zh: "本站暂不可前往", en: "This stop is closed for now")
        case .sharingOff: return CheinCopy(zh: "已停止共享位置", en: "Location sharing stopped")
        }
    }

    /// At most one short fact, or none (empty: the screen draws no line). `.model` and `.closed` are also read alone
    /// (L19LivePlay, L19LivePlayGate), so they keep a fact.
    static func detail(_ recovery: L19Recovery) -> CheinCopy {
        switch recovery {
        case .pending:
            return CheinCopy(zh: "重发不会重复计分。", en: "Resending won't score twice.")
        case .resumed:
            return CheinCopy(zh: "计时和现场任务已暂停。", en: "The timer and on-site tasks are paused.")
        case .account:
            return CheinCopy(zh: "不显示上一个账号的进度。", en: "The other account's progress isn't shown.")
        case .version:
            return CheinCopy(zh: "已完成的站点会保留。", en: "Finished stops are kept.")
        case .permission, .web:
            return noDetail
        case .model:
            return CheinCopy(zh: "可以手动作答。", en: "You can type the answer.")
        case .closed:
            return CheinCopy(zh: "场地已打烊或暂不安全。", en: "The place is closed or unsafe now.")
        case .sharingOff:
            return CheinCopy(zh: "队友不会再收到你的新位置。", en: "Your teammates won't get your new position anymore.")
        }
    }

    private static let noDetail = CheinCopy(zh: "", en: "")

    static func icon(_ recovery: L19Recovery) -> String {
        switch recovery {
        case .pending: return "clock.arrow.circlepath"
        case .resumed: return "pause.circle"
        case .account: return "person.crop.circle.badge.exclamationmark"
        case .version: return "arrow.triangle.2.circlepath"
        case .permission: return "location.slash"
        case .model: return "sparkles"
        case .web: return "exclamationmark.triangle"
        case .closed: return "xmark.octagon"
        case .sharingOff: return "location.slash.circle"
        }
    }
}

/// One recovery screen: what happened, a safe way on, and 'save and exit'. Player side (dark ground).
struct L19PlayRecoveryView: View {
    let recovery: L19Recovery
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    /// The card replaces the game in place, so VoiceOver is moved to its title (no sheet does it for us).
    @AccessibilityFocusState private var titleFocused: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            CheinColor.settingsGround.ignoresSafeArea()
            L19FitPage {
                L19Card {
                    Image(systemName: L19RecoveryCopy.icon(recovery))
                        .font(.chein(.title2, weight: .semibold))
                        .foregroundStyle(tone)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                    L19Text(text: L19RecoveryCopy.title(recovery).text(lang), style: .title3, weight: .bold, align: .center)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($titleFocused)
                    let detail = L19RecoveryCopy.detail(recovery).text(lang)
                    if !detail.isEmpty {
                        L19Text(text: detail, style: .footnote, color: CheinColor.textSecondary, align: .center)
                    }
                    actions
                }
                .padding(CheinSpace.side)
                .accessibilityIdentifier("play.recover.\(recovery.rawValue)")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // One way out: every card ends with 保存并退出 / 退出. The system back would leave without saving.
        .cheinHidesSystemBack()
        .onAppear { titleFocused = true }
    }

    private var tone: Color {
        switch recovery {
        // A closed stop is a state, not an error: grey. Only a game that failed to load is red.
        case .web: return CheinColor.destructive
        case .closed: return CheinColor.textSecondary
        case .resumed, .sharingOff: return CheinColor.textPrimary
        default: return CheinColor.warning
        }
    }

    private var busy: Bool { model.liveBusy != nil }

    /// A real play: the server keeps its progress. Without one (本地试玩, the city games) nothing is known about progress.
    private var scoped: Bool { model.livePlay?.scope != nil || L19PlayScope.from(params: model.routeParams) != nil }

    @ViewBuilder
    private var actions: some View {
        switch recovery {
        case .pending:
            CheinButton(L19RecoveryCopy.checkAgain.text(lang), enabled: !busy, haptic: .light, identifier: "play.recover.check") {
                Task { await model.resumeLive(.reconnected) }
            }
            if model.livePlay?.retryAllowed == true {
                CheinButton(L19RecoveryCopy.sendSame.text(lang), kind: .secondary, enabled: !busy, haptic: .light, identifier: "play.recover.retry") {
                    Task { await model.liveRetryPending() }
                }
            }
            CheinButton(L19RecoveryCopy.viewStops.text(lang), kind: .secondary, enabled: !busy, haptic: .light) { model.continueRun() }
            saveAndExit
        case .resumed:
            CheinButton(L19RecoveryCopy.continueRun.text(lang), haptic: .light, identifier: "play.recover.continue") { model.continueRun() }
            saveAndExit
        case .account:
            CheinButton(L19RecoveryCopy.reload.text(lang), haptic: .light, identifier: "play.recover.reload") {
                Task { await model.loadLivePlay() }
            }
            CheinButton(L19RecoveryCopy.exit.text(lang), kind: .secondary, haptic: .light) { model.leaveGame() }
        case .version:
            CheinButton(L19RecoveryCopy.newVersion.text(lang), haptic: .light, identifier: "play.recover.version") { model.acceptVersion() }
            saveAndExit
        case .permission:
            CheinButton(L19RecoveryCopy.useCode.text(lang), haptic: .light, identifier: "play.recover.code") { model.continueRun(reopenStop: true) }
            #if os(iOS)
            CheinButton(L19RecoveryCopy.openSettings.text(lang), kind: .secondary, haptic: .light) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            #endif
            saveAndExit
        case .model:
            CheinButton(L19RecoveryCopy.continueWithout.text(lang), haptic: .light, identifier: "play.recover.without") { model.continueRun(reopenStop: true) }
            saveAndExit
        case .web:
            if scoped {
                CheinButton(L19RecoveryCopy.reloadGame.text(lang), haptic: .light, identifier: "play.recover.reloadGame") { model.reloadGame() }
                saveAndExit
            } else {
                CheinButton(L19RecoveryCopy.reloadShort.text(lang), haptic: .light, identifier: "play.recover.reloadGame") { model.reloadGame() }
                // Leaves quietly: L19Session.saveAndExit says nothing without a scope.
                CheinButton(L19RecoveryCopy.exit.text(lang), kind: .secondary, enabled: !busy, haptic: .light, identifier: "play.recover.exit") {
                    Task { await model.saveAndExit() }
                }
            }
            L19GameReportButton(pageID: model.pageID) // G6
        case .closed:
            if model.closedStationSkippable {
                CheinButton(L19RecoveryCopy.skipSafely.text(lang), enabled: !busy, haptic: .light, identifier: "play.recover.skip") {
                    Task { await model.liveSkipClosed() }
                }
            }
            CheinButton(L19RecoveryCopy.otherStop.text(lang), kind: model.closedStationSkippable ? .secondary : .primary, haptic: .light,
                        identifier: "play.recover.other") { model.continueRun() }
            saveAndExit
        case .sharingOff:
            CheinButton(L19RecoveryCopy.continueSolo.text(lang), haptic: .light, identifier: "play.recover.solo") { model.continueRun() }
            saveAndExit
        }
    }

    private var saveAndExit: some View {
        CheinButton(L19RecoveryCopy.saveAndExit.text(lang), kind: .secondary, enabled: !busy, haptic: .light, identifier: "play.recover.saveExit") {
            Task { await model.saveAndExit() }
        }
    }
}

/// O5: background → hold the clock; foreground → read the server first (`L19Session.didBecomeActive`).
struct L19ScenePhaseResume: ViewModifier {
    @EnvironmentObject private var model: L19Session
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: model.didEnterBackground()
            case .active: Task { await model.didBecomeActive() }
            default: break
            }
        }
    }
}

#Preview("play-session · recover-pending") {
    L19GamesRoot(pageID: "play-session", state: "recover-pending")
}

#Preview("play-session · recover-web") {
    L19GamesRoot(pageID: "play-session", state: "recover-web")
}

#Preview("play-session · station-closed") {
    L19GamesRoot(pageID: "play-session", state: "station-closed")
}
