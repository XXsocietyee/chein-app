import CheinDesign
import CheinRoute
import SwiftUI

/// L11: play-session for a real play. Stations, arrival and answers come from the server-authoritative runtime
/// (`L19GamesData`); nothing on this page scores, unlocks or completes locally. Layout follows the play-session
/// `normal` stream (node cards) with the server's stations in place of the theme-world sample.
struct L19LivePlay: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.cheinSystemBack) private var systemBack

    var body: some View {
        if let read = model.livePlay {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    // QA-097: while the run asks before leaving, the bar's Close (L19RunClose) is the only way out, so
                    // the page's own back steps aside (`cheinSystemBack` hides it, as on a pushed page).
                    L19TopBar(title: read.title, trailing: L19LiveCopy.refresh.text(lang), trailingAction: refresh, back: { model.back() })
                        .environment(\.cheinSystemBack, read.asksBeforeLeaving ? true : systemBack)
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        // r17 L15: the 队伍 chip sits on the progress line, so while it is hidden it takes no row of its own.
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            L19Text(text: "\(L19LiveCopy.lit.text(lang)) \(read.doneCount)/\(read.stations.count)", style: .title2, weight: .bold)
                                .accessibilityIdentifier("play.live.progress")
                            Spacer(minLength: 0)
                            if let team = model.liveTeamEntry() { team }
                        }
                        if read.playUntil != nil {
                            TimelineView(.periodic(from: .now, by: 30)) { timeline in
                                if let minutes = L19EndCountdown.minutesLeft(until: read.playUntil, now: timeline.date) {
                                    L19Text(text: L19LiveCopy.endsIn(minutes, inGrace: read.inGrace).text(lang), style: .footnote, weight: .semibold, color: CheinColor.warning)
                                        .accessibilityIdentifier("play.live.endsIn")
                                }
                            }
                        }
                        if !read.summary.isEmpty {
                            L19Text(text: read.summary, style: .footnote, color: CheinColor.textSecondary, lines: 3)
                        }
                        L19RunLayer(read: read)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if let submission = read.submission {
                        submissionBanner(submission)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    if read.offline {
                        L19Banner(text: L19LiveCopy.offline.text(lang), icon: "wifi.slash", actionTitle: L19LiveCopy.retry.text(lang), action: checkAgain)
                            .padding(.horizontal, CheinSpace.side)
                            .accessibilityIdentifier("play.live.offline")
                    } else if !read.canSubmit {
                        L19Banner(text: L19LiveCopy.readOnly.text(lang), tone: CheinColor.textSecondary, icon: "eye")
                            .padding(.horizontal, CheinSpace.side)
                    }
                    ForEach(read.stations.filter(\.showsForkEntry), id: \.id) { station in
                        L19StoryForkEntry(station: station) { model.openLiveStop(station.id) }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    ForEach(read.stations, id: \.id) { station in
                        stationCard(station, submission: read.submission)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    // ui-1 play-chapter: the chapters to read again, and the locked ones ahead.
                    L19ChapterSection(chapters: read.chapters)
                    L19IssueButton()
                        .padding(.horizontal, CheinSpace.side)
                    Color.clear.frame(height: CheinSpace.rowHeight)
                }
            }
            .background(CheinColor.settingsGround)
            .refreshable { await model.loadLivePlay() }
            // r17 L06: distance and 「你到了：X」 only while this page is in front.
            .task(id: "\(model.liveTarget?.id ?? 0)|\(scenePhase == .active)") {
                if scenePhase == .active { await model.watchLiveTarget() }
            }
            .onChange(of: model.liveCue) { _, id in
                if let id, let station = model.liveStation(id) {
                    AccessibilityNotification.Announcement(L19LiveCopy.youAreHere(station.name).text(lang)).post()
                }
            }
            .modifier(L19RunLayerTasks())
            .overlay { model.liveWalkLines() }
            .sheet(item: $model.liveStop, onDismiss: stopClosed) { ref in
                if let station = model.liveStation(ref.id), station.fork, !station.done {
                    L19StoryForkSheet(stationID: ref.id)
                        .environmentObject(model)
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                } else if let page = model.liveStationPage(ref.id),
                          model.liveStation(ref.id)?.kit == true || model.liveStation(ref.id)?.task == .other {
                    L19LiveKitSheet(page: page)
                        .environmentObject(model)
                        .presentationDetents([.large])
                } else {
                    L19LiveStopSheet(stationID: ref.id)
                        .environmentObject(model)
                        .environment(\.cheinSystemBack, false)
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                }
            }
            // ui-1 play-chapter: the chapter page (cover, leading Close) and opening an unlocked chapter on a free page.
            .modifier(L19ChapterCover())
            // QA-097: a started, unfinished run hides the host's back and asks 离开这一局？ from the bar's Close.
            .modifier(L19RunClose(running: read.asksBeforeLeaving, message: L19Copy.leaveMessage))
        }
    }

    private func refresh() {
        Task { await model.loadLivePlay() }
    }

    /// A chapter unlocked while the station sheet was up opens now (if nothing else is open), then the page reads again.
    private func stopClosed() {
        model.openWaitingChapter()
        refresh()
    }

    private func checkAgain() {
        Task { await model.resumeLive(.reconnected) }
    }

    @ViewBuilder
    private func submissionBanner(_ submission: L19Submission) -> some View {
        switch submission {
        case .checking:
            L19Banner(text: L19LiveCopy.checking.text(lang), icon: "clock.arrow.circlepath")
                .accessibilityIdentifier("play.live.pending")
        case .pending:
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Banner(text: L19LiveCopy.waiting.text(lang), icon: "clock", actionTitle: L19RecoveryCopy.checkAgain.text(lang), action: checkAgain)
                    .accessibilityIdentifier("play.live.pending")
                if model.livePlay?.retryAllowed == true {
                    // O5: the player's choice only; the page never re-sends on its own.
                    CheinButton(L19RecoveryCopy.sendSame.text(lang), kind: .secondary, enabled: model.liveBusy == nil, haptic: .light,
                                identifier: "play.live.retrySame") {
                        Task { await model.liveRetryPending() }
                    }
                }
            }
        case .confirmed:
            L19Banner(text: L19LiveCopy.confirmed.text(lang), tone: CheinColor.success, icon: "checkmark.seal")
                .accessibilityIdentifier("play.live.confirmed")
        case .failed(_, let message):
            L19Banner(text: message.isEmpty ? L19LiveCopy.rejected.text(lang) : message, tone: CheinColor.destructive, icon: "exclamationmark.triangle")
        }
    }

    private func stationCard(_ station: L19PlayStation, submission: L19Submission?) -> some View {
        Button {
            model.openLiveStop(station.id)
        } label: {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                Image(systemName: station.done ? "checkmark.circle.fill" : (station.locked ? "lock.fill" : "mappin.circle"))
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(station.done ? CheinColor.success : CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CheinSpace.side / 2) {
                    L19Text(text: station.name, style: .body, weight: .bold)
                    if !station.address.isEmpty {
                        L19Text(text: station.address, style: .footnote, color: CheinColor.textSecondary, lines: 2)
                    }
                    if station.start { L19WalkToStart(stationID: station.id) }
                    L19Text(text: status(station, submission: submission), style: .caption, weight: .semibold,
                            color: station.done ? CheinColor.success : CheinColor.textSecondary)
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .opacity(station.locked ? 0.6 : 1)
        }
        .buttonStyle(L19Press())
        .accessibilityIdentifier(station.done ? "play.live.station.done" : "play.live.station")
    }

    private func status(_ station: L19PlayStation, submission: L19Submission?) -> String {
        if station.done { return L19LiveCopy.done.text(lang) }
        if station.locked { return station.lockReason ?? L19LiveCopy.locked.text(lang) }
        if station.closed { return station.closedReason.isEmpty ? L19RecoveryCopy.title(.closed).text(lang) : station.closedReason }
        if let submission, submission.stationID == station.id {
            switch submission {
            case .checking: return L19LiveCopy.checking.text(lang)
            case .pending: return L19LiveCopy.waiting.text(lang)
            default: break
            }
        }
        if station.arrived { return L19LiveCopy.arrived.text(lang) }
        return L19LiveCopy.open.text(lang)
    }
}

/// r17 L06: how far the start is, once the phone knows where it is.
private struct L19WalkToStart: View {
    let stationID: Int
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let distance = model.liveDistance, distance.stationID == stationID {
            L19Text(text: L19LiveCopy.walk(distance.meters).text(lang), style: .footnote)
                .accessibilityIdentifier("play.live.toStart")
        }
    }
}

/// One live station: arrive (located or by its code), then the server's question. Every button sends one
/// journaled command and waits for the receipt; the page never marks the station itself.
struct L19LiveStopSheet: View {
    let stationID: Int
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var answer = ""
    @State private var code = ""
    @State private var scanning = false
    @State private var hinting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack {
                    // Close leads (UI-STANDARD §4.2).
                    CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) { model.liveStop = nil }
                    Spacer()
                }
                L19PassengerCheck()
                if let station = model.liveStation(stationID) {
                    L19Text(text: station.name, style: .title3, weight: .bold)
                    if !station.address.isEmpty {
                        L19Text(text: station.address, style: .footnote, color: CheinColor.textSecondary)
                    }
                    if station.start { L19WalkToStart(stationID: station.id) }
                    if !station.story.isEmpty {
                        L19Text(text: station.story)
                    }
                    actions(station)
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground)
        .safeAreaInset(edge: .bottom) {
            if let station = model.liveStation(stationID), let narration = model.livePlay?.narration(for: station) {
                L19NarrationBar(narration: narration).padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $scanning) { scanner.environment(\.cheinSystemBack, false) }
        .sheet(isPresented: $hinting, onDismiss: { Task { await model.hintPageClosed(stationID) } }) {
            if let page = model.liveHintPage(stationID) {
                L19LiveKitSheet(page: page, onClose: { hinting = false })
                    .environmentObject(model)
                    .presentationDetents([.large])
            }
        }
    }

    private var busy: Bool { model.liveBusy != nil }
    private var canSubmit: Bool { model.livePlay?.canSubmit == true }

    @ViewBuilder
    private func actions(_ station: L19PlayStation) -> some View {
        if let notice = model.liveNotice, !station.done {
            L19Banner(text: notice.text.text(lang), tone: notice.failed ? CheinColor.destructive : CheinColor.success,
                      icon: notice.failed ? "exclamationmark.triangle" : "checkmark.circle")
                .accessibilityIdentifier("play.live.notice")
        }
        if let line = model.liveLine, !station.done {
            L19SpokenLineCard(line: line)
                .accessibilityIdentifier("play.live.line")
        }
        if station.done {
            L19Banner(text: L19LiveCopy.done.text(lang), tone: CheinColor.success, icon: "checkmark.seal")
                .accessibilityIdentifier("play.live.stopDone")
            if !station.passed.isEmpty {
                L19Text(text: station.passed, color: CheinColor.textSecondary)
            }
        } else if station.locked {
            L19Banner(text: station.lockReason ?? L19LiveCopy.locked.text(lang), tone: CheinColor.textSecondary, icon: "lock")
        } else if station.closed {
            // O5: a closed / unsafe place never gets an arrive or answer button, only safe ways on.
            L19Banner(text: station.closedReason.isEmpty ? L19RecoveryCopy.detail(.closed).text(lang) : station.closedReason,
                      tone: CheinColor.destructive, icon: "xmark.octagon")
                .accessibilityIdentifier("play.live.closed")
            CheinButton(L19RecoveryCopy.otherStop.text(lang), kind: .secondary, haptic: .light, identifier: "play.live.closedOther") {
                model.liveStop = nil
            }
            CheinButton(L19RecoveryCopy.saveAndExit.text(lang), kind: .secondary, enabled: !busy, haptic: .light, identifier: "play.live.closedExit") {
                Task { await model.saveAndExit() }
            }
        } else if model.livePlay?.offline == true {
            L19Banner(text: L19LiveCopy.offline.text(lang), icon: "wifi.slash")
                .accessibilityIdentifier("play.live.offlineStop")
        } else if !canSubmit {
            L19Banner(text: L19LiveCopy.readOnly.text(lang), tone: CheinColor.textSecondary, icon: "eye")
        } else if station.task == .arrive || (station.needsArrival && !station.arrived) {
            arrival(station)
        } else if station.task == .scan {
            scanStep(station)
        } else if station.task == .answer {
            answerStep(station)
        } else {
            // Station page missing: keep arrive / scan / refresh so the player can leave this stop.
            L19Banner(text: L19LiveCopy.other.text(lang), tone: CheinColor.textSecondary, icon: "info.circle")
            if station.needsArrival && !station.arrived {
                arrival(station)
            } else {
                codeEntry(station)
            }
            CheinButton(L19LiveCopy.refresh.text(lang), kind: .secondary, enabled: !busy, identifier: "play.live.otherRefresh") {
                Task { await model.loadLivePlay() }
            }
        }
        if busy {
            HStack(spacing: CheinSpace.side) {
                ProgressView()
                L19Text(text: L19LiveCopy.sending.text(lang), style: .footnote, color: CheinColor.textSecondary)
            }
        }
    }

    private func arrival(_ station: L19PlayStation) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            CheinButton(L19LiveCopy.arrive.text(lang), enabled: !busy, haptic: .light, identifier: "play.live.arrive") {
                Task { await model.liveArrive(station.id) }
            }
            if station.start, let maps = model.liveDirections(station.id) { maps }
            if model.livePlay?.hasStationCodes != false { codeEntry(station) }
        }
    }

    private func scanStep(_ station: L19PlayStation) -> some View {
        codeEntry(station)
    }

    private func codeEntry(_ station: L19PlayStation) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            CheinButton(L19LiveCopy.scan.text(lang), kind: .secondary, enabled: !busy, haptic: .light, identifier: "play.live.scan") {
                scanning = true
            }
            CheinField(L19LiveCopy.typeCode.text(lang), text: $code)
                .accessibilityIdentifier("play.live.codeField")
            CheinButton(L19LiveCopy.sendCode.text(lang), kind: .secondary, enabled: !busy && !code.isEmpty, haptic: .light, identifier: "play.live.sendCode") {
                let value = code
                Task { await model.liveScan(station.id, code: value) }
            }
        }
    }

    /// r17 #9: the server's cost line sits above the answer; its cooldown and used-up tries hold the buttons.
    private func answerStep(_ station: L19PlayStation) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            answerForm(station, wait: L19AnswerGate.secondsLeft(until: station.answerAfter, now: timeline.date))
        }
    }

    private func answerForm(_ station: L19PlayStation, wait: Int) -> some View {
        let open = !busy && wait == 0 && !station.outOfTries
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            if !station.question.isEmpty {
                L19Text(text: station.question, style: .body, weight: .semibold)
            }
            if !station.answerCost.isEmpty {
                L19Text(text: station.answerCost, style: .footnote, color: CheinColor.textSecondary)
                    .accessibilityIdentifier("play.live.answerCost")
            }
            if wait > 0 {
                L19Text(text: L19LiveCopy.answerIn(wait).text(lang), style: .footnote, color: CheinColor.textSecondary)
                    .accessibilityIdentifier("play.live.cooldown")
            }
            if station.options.isEmpty {
                CheinField(L19LiveCopy.yourAnswer.text(lang), text: $answer)
                    .accessibilityIdentifier("play.live.answerField")
                CheinButton(L19LiveCopy.submit.text(lang), enabled: open && !answer.isEmpty, haptic: .light, identifier: "play.live.submit") {
                    let value = answer
                    Task { await model.liveAnswer(station.id, answer: value) }
                }
            } else {
                ForEach(station.options, id: \.id) { option in
                    CheinButton(option.text, kind: .secondary, enabled: open, haptic: .light, identifier: "play.live.option") {
                        Task { await model.liveAnswer(station.id, answer: option.id) }
                    }
                }
            }
            if station.hints {
                CheinButton(L19LiveCopy.hint.text(lang), kind: .secondary, enabled: !busy, haptic: .light, identifier: "play.live.hint") {
                    hinting = true
                }
            }
        }
    }

    @ViewBuilder
    private var scanner: some View {
        if let camera = model.liveScanner(onCode: { raw in
            scanning = false
            Task { await model.liveScan(stationID, code: raw) }
        }) {
            camera
        } else {
            VStack(spacing: CheinSpace.side) {
                L19Text(text: L19LiveCopy.noCamera.text(lang), align: .center)
                CheinButton(L19RecoveryCopy.useCode.text(lang), haptic: .light) { scanning = false }
                CheinButton(L19RecoveryCopy.saveAndExit.text(lang), kind: .secondary, haptic: .light) {
                    scanning = false
                    Task { await model.saveAndExit() }
                }
            }
            .padding(CheinSpace.side)
        }
    }
}

/// A playkit station (MP advanced-game, then the base task) in the app's full station page, in its own stack.
struct L19LiveKitSheet: View {
    let page: AnyView
    /// Nil closes the open station.
    var onClose: (() -> Void)? = nil
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinNavigationRoot {
            page
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { close }
                }
        }
        .cheinOwnsNavigation()
    }

    @ViewBuilder private var close: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close) { leave() }
        } else {
            Button(L19LiveCopy.close.text(lang)) { leave() }
        }
    }

    private func leave() {
        if let onClose { onClose() } else { model.liveStop = nil }
    }
}

enum L19AnswerGate {
    /// Whole seconds left of the server's cooldown, rounded up so the button never opens early.
    static func secondsLeft(until: Date?, now: Date) -> Int {
        guard let until else { return 0 }
        return max(0, Int(until.timeIntervalSince(now).rounded(.up)))
    }
}

/// A character's line: the speaker, then the words, as the server sent them.
struct L19SpokenLineCard: View {
    let line: L19SpokenLine

    var body: some View {
        L19Card {
            if !line.speaker.isEmpty {
                L19Text(text: line.speaker, style: .caption, weight: .semibold, color: CheinColor.textSecondary)
            }
            L19Text(text: line.text)
        }
        .accessibilityElement(children: .combine)
    }
}

/// r17 D8: shown only in the last two hours; when the time is up the server decides, not this page.
enum L19EndCountdown {
    static let shownWithin: TimeInterval = 2 * 3600

    static func minutesLeft(until: Date?, now: Date) -> Int? {
        guard let left = until?.timeIntervalSince(now), left > 0, left <= shownWithin else { return nil }
        return max(1, Int((left / 60).rounded(.up)))
    }
}

extension L19PlayRead {
    /// QA-097: a live run that is started and not finished asks 离开这一局？ before the run page closes.
    var asksBeforeLeaving: Bool {
        availability == .active && doneCount < stations.count
    }
}
