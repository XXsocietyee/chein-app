import CheinDesign
import CheinRoute
import SwiftUI

/// L11: play-session for a real play. Stations, arrival and answers come from the server-authoritative runtime
/// (`L19GamesData`); nothing on this page scores, unlocks or completes locally. Layout follows the play-session
/// `normal` stream (`stream(ci)`: top bar, the current chapter, node cards) with the server's stations in place of the
/// theme-world sample. Parts without server data are left out (L19LivePlayParts.swift).
struct L19LivePlay: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinSystemBack) private var systemBack
    /// CheinHost samples only (L19LiveSamples): a bundled picture for the current chapter, and the design's bundled map
    /// for the open stations' cards.
    var samplePicture: String? = nil
    var sampleMap: String? = nil
    /// The stations' map pictures, made once and kept while this page lives.
    @StateObject private var maps = L19LiveMapShots()
    /// How the open station (`model.liveStop`) is shown: the fork card, its sheet, or the station page after the card.
    @State private var stops = L19LiveStopFlow()
    /// The tools sheet of the top bar (L19LiveTools.swift).
    @State private var toolsOpen = false

    var body: some View {
        if let read = model.livePlay {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    // QA-097: while the run asks before leaving, the bar's Close (L19RunClose) is the only way out, so
                    // the page's own back steps aside (`cheinSystemBack` hides it, as on a pushed page).
                    // play-session.js `hud`: round back, centred title, the progress pill; pull to refresh reads again.
                    L19LiveTopBar(title: read.barTitle, done: read.doneCount, total: read.stations.count, inBar: read.asksBeforeLeaving,
                                  scope: read.scope, openTools: { toolsOpen = true }, back: { model.back() })
                        .environment(\.cheinSystemBack, read.asksBeforeLeaving ? true : systemBack)
                    L19LiveOpening(read: read, samplePicture: samplePicture)
                        .padding(.horizontal, CheinSpace.side)
                    if let submission = read.submission {
                        submissionBanner(submission)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    if !read.canSubmit {
                        L19Banner(text: L19LiveCopy.readOnly.text(lang), tone: CheinColor.textSecondary, icon: "eye")
                            .padding(.horizontal, CheinSpace.side)
                    }
                    ForEach(read.stations.filter(\.showsForkEntry), id: \.id) { station in
                        L19StoryForkEntry(station: station) { model.openLiveStop(station.id) }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    ForEach(read.stations, id: \.id) { station in
                        L19LiveStationFrame(station: station, maps: maps, sampleMap: sampleMap) {
                            stationCard(station, submission: read.submission)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    // ui-1 play-chapter: the chapters to read again, and the locked ones ahead.
                    L19ChapterSection(chapters: read.chapters)
                        .padding(.horizontal, CheinSpace.side)
                    Color.clear.frame(height: CheinSpace.rowHeight)
                }
            }
            .background(CheinColor.settingsGround)
            .refreshable { await model.loadLivePlay(keepsPage: true) }
            // One source of truth, `liveStop`; `stops` keeps how it is shown (L19LiveStopFlow). A fork that is not done
            // opens the centred card (proto play-story A1); every other station its sheet. The station's own page
            // asked for from the card opens as a sheet only after the card's cover has gone.
            .l19ForkCover(item: forkCard, onDismiss: presentationGone) { ref in
                L19StoryForkCard(stationID: ref.id) { exit in
                    l19Instantly { stops.cardLeaves(exit) }
                }
                .environmentObject(model)
            }
            .sheet(item: stationSheet, onDismiss: presentationGone) { ref in
                if stops.showsStationPage(ref), let page = model.liveStationPage(ref.id) {
                    // After the fork card: the branch ended, or the player asked for 这一站的其他内容.
                    L19LiveKitSheet(page: page)
                        .environmentObject(model)
                        .presentationDetents([.large])
                } else if model.liveRoute(ref.id) != .arrive, model.liveNext?.id != ref.id,
                          let page = model.liveStationPage(ref.id),
                          model.liveStation(ref.id)?.kit == true || model.liveStation(ref.id)?.task == .other {
                    L19LiveKitSheet(page: page)
                        .environmentObject(model)
                        .presentationDetents([.large])
                } else {
                    L19LiveStopSheet(stationID: ref.id, sampleNavigates: sampleMap != nil)
                        .environmentObject(model)
                        .environment(\.cheinSystemBack, false)
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                }
            }
            // The tools of this run; closing the sheet reads the play again, as closing a stop does.
            .modifier(L19LiveToolsPresentation(isPresented: $toolsOpen, scope: read.scope, title: read.title, closed: toolsClosed))
            .modifier(L19WalkNotices(covered: toolsOpen || model.liveQuestion != nil))
            .onChange(of: model.liveStop, initial: true) { _, stop in stopChanged(stop) }
            // 七种题铺满全屏，不再出弹框；起不来的走上面原来那条。
            .cheinCover(item: $model.liveQuestion, showsClose: false, onDismiss: questionClosed) { open in
                L19QuestionPage(open: open)
                    .environmentObject(model)
                    .id(open.id)
            }
            // ui-1 play-chapter: the chapter page (cover, leading Close) and opening an unlocked chapter on a free page.
            .modifier(L19ChapterCover())
            // QA-097: a started, unfinished run hides the host's back and asks 离开这一局？ from the bar's Close.
            .modifier(L19RunClose(running: read.asksBeforeLeaving, message: L19Copy.leaveMessage))
        }
    }

    private func refresh() {
        Task { await model.loadLivePlay(keepsPage: true) }
    }

    /// The fork card's cover: only while the open stop is a fork card that is not on its way out.
    private var forkCard: Binding<L19LiveStopRef?> {
        Binding(get: { stops.card(model.liveStop) }, set: { value in
            // A dismissal the system made (macOS sheet): the stop closes. The card's own way out goes through
            // `cardLeaves`, which already took the item away, so a late write here changes nothing.
            if value == nil, stops.card(model.liveStop) != nil { model.liveStop = nil }
        })
    }

    /// The station sheet: every other station, and the station page after the card.
    private var stationSheet: Binding<L19LiveStopRef?> {
        Binding(get: { stops.sheet(model.liveStop) }, set: { value in
            if value == nil, stops.sheet(model.liveStop) != nil { model.liveStop = nil }
        })
    }

    /// `liveStop` changed: a new stop opens (the card without the system slide; it fades and scales in itself).
    private func stopChanged(_ stop: L19LiveStopRef?) {
        let station = stop.flatMap { model.liveStation($0.id) }
        if L19LiveStopFlow.route(for: station) == .card {
            l19Instantly { stops.opened(stop, station: station) }
        } else {
            stops.opened(stop, station: station)
        }
    }

    /// The card's cover or the sheet has gone. The station page after the card keeps the stop open; otherwise this is
    /// the real end, and `stopClosed` runs once. A stop opened meanwhile opens now.
    private func presentationGone() {
        guard let ended = stops.dismissed(model.liveStop) else { return }
        if model.liveStop?.id == ended { model.liveStop = nil }
        stopClosed()
        stopChanged(model.liveStop)
    }

    /// A chapter unlocked while the station sheet was up opens now (if nothing else is open), then the page reads again.
    private func stopClosed() {
        // 刚到站、接着要进题：不刷新页面，不然题会被收走。
        if model.stopSheetClosed() { return }
        model.openWaitingChapter()
        refresh()
    }

    /// The tools sheet has gone. A stop a tool asked for opens now, and closing that stop reads the play again; without
    /// one the play is read here. A stop this run does not show cannot open, and the page says so.
    private func toolsClosed(_ stop: Int?) {
        guard let stop else { return stopClosed() }
        guard model.liveStation(stop) != nil else {
            model.report(L19LiveCopy.notOpen, haptic: .warning)
            return stopClosed()
        }
        model.openLiveStop(stop)
    }

    private func questionClosed() {
        Task { await model.questionClosed() }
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
            L19Banner(text: L19LiveCopy.confirmed.text(lang), tone: CheinColor.textSecondary, icon: "checkmark.seal")
                .accessibilityIdentifier("play.live.confirmed")
        case .failed(_, let message):
            L19Banner(text: L19LiveCopy.serverLine(message, own: L19LiveCopy.rejected, lang: lang), tone: CheinColor.destructive, icon: "exclamationmark.triangle")
        }
    }

    private func stationCard(_ station: L19PlayStation, submission: L19Submission?) -> some View {
        Button {
            model.openLiveStop(station.id)
        } label: {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                Image(systemName: station.done ? "checkmark.circle.fill" : (station.locked ? "lock.fill" : "mappin.circle"))
                    .opacity(model.liveOpening == station.id ? 0 : 1)
                    .overlay { if model.liveOpening == station.id { ProgressView() } }
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(station.done ? CheinColor.success : CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
                // `.gameplay-nx .b`; the card's ground, map and 开始导航 are L19LiveStationFrame's.
                L19LiveStationText(station: station, status: status(station, submission: submission))
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L19Press())
        .accessibilityIdentifier(station.done ? "play.live.station.done" : "play.live.station")
    }

    private func status(_ station: L19PlayStation, submission: L19Submission?) -> String {
        if station.done { return L19LiveCopy.done.text(lang) }
        if station.locked { return station.lockReason ?? L19LiveCopy.locked.text(lang) }
        if station.closed { return L19LiveCopy.serverLine(station.closedReason, own: L19RecoveryCopy.title(.closed), lang: lang) }
        if let submission, submission.stationID == station.id {
            switch submission {
            case .checking: return L19LiveCopy.checking.text(lang)
            case .pending: return L19LiveCopy.waiting.text(lang)
            default: break
            }
        }
        if station.arrived { return L19LiveCopy.arrivedLine(station).text(lang) }
        return L19LiveCopy.open.text(lang)
    }
}

/// One live station: arrive (located or by its code), then the server's question. Every button sends one
/// journaled command and waits for the receipt; the page never marks the station itself.
struct L19LiveStopSheet: View {
    let stationID: Int
    /// CheinHost samples only: 开始导航 is drawn without a place and only taps, as on the sample's cards.
    var sampleNavigates = false
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var answer = ""
    @State private var code = ""
    @State private var scanning = false
    /// games-1226 S: the server offers help at this stop, so 提示 is drawn.
    @State private var helpOffered = false
    @State private var extra: Extra?
    /// The help page changed the run; the play is read again when the page closes.
    @State private var runChanged = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack {
                    // Close leads (UI-STANDARD §4.2).
                    CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) { model.liveStop = nil }
                    Spacer()
                }
                if let station = model.liveStation(stationID) {
                    // play-session.js stop sheet: 第 n 站 · 就在前方, then the name.
                    VStack(alignment: .leading, spacing: CheinSpace.side / 2) {
                        L19Text(text: L19LiveCopy.sheetMark(model.livePlay?.number(of: station) ?? 1, station: station, lang: lang),
                                style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                        L19Text(text: station.name, style: .title3, weight: .bold)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    if !station.address.isEmpty {
                        L19Text(text: station.address, style: .footnote, color: CheinColor.textSecondary)
                    }
                    if !station.story.isEmpty {
                        L19Text(text: station.story)
                    }
                    if let scope, let facts = stopTask?.l19StopFacts(scope: scope, stationID: stationID) { facts }
                    // play-session.js stop sheet: 开始导航 under the story while the player is still on the way.
                    if station.awaitsWalk, station.place != nil || sampleNavigates {
                        L19LiveNavButton(place: station.place)
                    }
                    actions(station)
                    helpLinks(station)
                }
            }
            .padding(CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        // proto.css `.sheet`: the grey sheet surface, so its edge shows on the black page; fields use the sheet's fill.
        .environment(\.cheinSheetDepth, 1)
        .presentationBackground { CheinPresentationSurface() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let station = model.liveStation(stationID), let narration = model.livePlay?.narration(for: station) {
                // K3: the kit fade behind the bar, only with a narration; the bar has no top padding of its own.
                L19NarrationBar(narration: narration).padding(.bottom, 8)
                    .cheinBottomFade(overlapping: 0, ground: CheinColor.surface)
            }
        }
        .sheet(isPresented: $scanning) { scanner.environment(\.cheinSystemBack, false) }
        .sheet(item: $extra, onDismiss: extraClosed) { extra in extraPage(extra).environment(\.cheinSystemBack, false) }
        // On the scroll view, which is always drawn. A new read of the run asks again.
        .task(id: model.livePlay) { await readHelpOffer() }
    }

    // MARK: Hints, report and a refused arrival (games-1226 S)

    private enum Extra: String, Identifiable {
        case hints, report
        var id: String { rawValue }
    }

    private static let hints = CheinCopy(zh: "提示", en: "Hints")
    private static let report = CheinCopy(zh: "遇到问题", en: "Report a problem")
    private static let nextStep = CheinCopy(zh: "到达本站后再试，或使用现场的码", en: "Try again at this stop, or use the code on site")

    private var data: L19GamesData? { CheinData.resolve(L19GamesData.self) }
    private var stopTask: L19StopTaskData? { CheinData.resolve(L19StopTaskData.self) }
    private var scope: L19PlayScope? { model.livePlay?.scope }

    private func awaitsArrival(_ station: L19PlayStation) -> Bool {
        station.task == .arrive || (station.needsArrival && !station.arrived)
    }

    private func readHelpOffer() async {
        guard let data, let scope = model.livePlay?.scope, let station = model.liveStation(stationID), !station.done, !station.locked, !station.closed else {
            helpOffered = false
            return
        }
        let offered = await data.l19OffersHelp(scope: scope, stationID: stationID)
        guard !Task.isCancelled else { return }
        helpOffered = offered
    }

    private func reportPage() -> AnyView? {
        guard let scope = model.livePlay?.scope else { return nil }
        return data?.l19ReportIssue(scope: scope, stationID: stationID) { extra = nil }
    }

    /// kits.js `hintRow`: quiet grey links under the stop's own buttons; under each other when they do not fit.
    @ViewBuilder
    private func helpLinks(_ station: L19PlayStation) -> some View {
        let offersHints = helpOffered && !station.done && !station.locked && !station.closed
        let offersReport = reportPage() != nil
        if offersHints || offersReport {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CheinSpace.cardGap) { links(hints: offersHints, report: offersReport) }
                VStack(alignment: .leading, spacing: 0) { links(hints: offersHints, report: offersReport) }
            }
        }
    }

    @ViewBuilder
    private func links(hints: Bool, report: Bool) -> some View {
        if hints { link(Self.hints, opens: .hints, identifier: "play.live.hints").disabled(busy) }
        if report { link(Self.report, opens: .report, identifier: "play.live.report") }
    }

    private func link(_ title: CheinCopy, opens page: Extra, identifier: String) -> some View {
        Button { extra = page } label: {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.leading)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(L19Press())
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private func extraPage(_ page: Extra) -> some View {
        switch page {
        case .hints:
            if let scope = model.livePlay?.scope,
               let help = data?.l19StopHelp(scope: scope, stationID: stationID, changed: { runChanged = true }, close: { extra = nil }) {
                help
            }
        case .report:
            if let report = reportPage() { report }
        }
    }

    private func extraClosed() {
        guard runChanged else { return }
        runChanged = false
        readAgain()
    }

    private func readAgain() {
        Task { await model.loadLivePlay(keepsPage: true) }
    }

    /// The app's section for a refused arrival; without one, a line that says what to do next.
    @ViewBuilder
    private func refusedArrival(_ station: L19PlayStation) -> some View {
        let open = canSubmit && !station.closed && !station.locked
        let arrives = open && awaitsArrival(station)
        let ways = L19RefusedArrivalWays(
            arriveAgain: arrives ? { Task { await model.liveArrive(station.id) } } : nil,
            scan: arrives || (open && station.task == .scan) ? { scanning = true } : nil,
            refresh: { readAgain() },
            openStation: { model.openLiveStop($0) })
        if let scope = model.livePlay?.scope, let section = data?.l19RefusedArrival(scope: scope, stationID: station.id, ways: ways) {
            section
        } else if arrives, let notice = model.liveNotice, Self.needsNextStep(notice) {
            L19Text(text: Self.nextStep.text(lang), style: .footnote, color: CheinColor.textSecondary)
                .accessibilityIdentifier("play.live.nextStep")
        }
        let startRefused = model.liveNotice.map { Self.refusesStart($0) } ?? false
        if arrives, let scope,
           let another = stopTask?.l19AnotherStart(scope: scope, stationID: station.id, refused: startRefused, changed: { readAgain() }) {
            another
        }
    }

    /// A refusal that names no way on. The other lines already say what to do, or are no refusal (not confirmed yet).
    static func needsNextStep(_ notice: L19LiveNotice) -> Bool {
        let complete = [L19LiveCopy.pending, L19Copy.networkBlip, L19LiveCopy.accuracyLow, L19LiveCopy.locationOff,
                        L19LiveCopy.scanRequired, L19LiveCopy.noCamera]
        return notice.failed && !complete.contains(notice.text)
    }

    /// The arrival did not count: too far, not precise enough, no position. A lost or waiting reply is no refusal.
    static func refusesStart(_ notice: L19LiveNotice) -> Bool {
        notice.failed && ![L19LiveCopy.pending, L19Copy.networkBlip].contains(notice.text)
    }

    private var busy: Bool { model.liveBusy != nil }
    private var canSubmit: Bool { model.livePlay?.canSubmit == true }

    @ViewBuilder
    private func actions(_ station: L19PlayStation) -> some View {
        if let notice = model.liveNotice, !station.done {
            L19Banner(text: notice.text.text(lang), tone: notice.failed ? CheinColor.destructive : CheinColor.textSecondary,
                      icon: notice.failed ? "exclamationmark.triangle" : "checkmark.circle")
                .accessibilityIdentifier("play.live.notice")
        }
        if !station.done {
            refusedArrival(station)
        }
        if station.done {
            L19Banner(text: L19LiveCopy.done.text(lang), tone: CheinColor.textSecondary, icon: "checkmark.seal")
                .accessibilityIdentifier("play.live.stopDone")
            if !station.passed.isEmpty {
                L19Text(text: station.passed, color: CheinColor.textSecondary)
            }
            CheinButton(L19LiveCopy.goOn.text(lang), haptic: .light, identifier: "play.live.goOn") { model.liveStop = nil }
        } else if station.locked {
            L19Banner(text: station.lockReason ?? L19LiveCopy.locked.text(lang), tone: CheinColor.textSecondary, icon: "lock")
        } else if station.closed {
            // O5: a closed / unsafe place never gets an arrive or answer button, only safe ways on.
            L19Banner(text: L19LiveCopy.serverLine(station.closedReason, own: L19RecoveryCopy.detail(.closed), lang: lang),
                      tone: CheinColor.destructive, icon: "xmark.octagon")
                .accessibilityIdentifier("play.live.closed")
            CheinButton(L19RecoveryCopy.otherStop.text(lang), kind: .secondary, haptic: .light, identifier: "play.live.closedOther") {
                model.liveStop = nil
            }
            CheinButton(L19RecoveryCopy.saveAndExit.text(lang), kind: .secondary, enabled: !busy, haptic: .light, identifier: "play.live.closedExit") {
                Task { await model.saveAndExit() }
            }
        } else if model.liveNext?.id == station.id {
            // 到站了，弹层正在收，收完就进题：别闪一下原来的选项。
            EmptyView()
        } else if !canSubmit {
            L19Banner(text: L19LiveCopy.readOnly.text(lang), tone: CheinColor.textSecondary, icon: "eye")
        } else if awaitsArrival(station) {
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
                Task { await model.loadLivePlay(keepsPage: true) }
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
            // play-session.js: 还在路上 (closes, the quiet one) beside 我到了 (the arrive command).
            L19LiveArriveRow(busy: busy, notYet: { model.liveStop = nil }) {
                Task { await model.liveArrive(station.id) }
            }
            codeEntry(station)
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
            // CheinField's look, with return sending through the button's own guard (CheinField keeps 下一项).
            CheinTextField(L19LiveCopy.typeCode.text(lang), text: $code, submitLabel: .send, onSubmit: { sendCode(station) })
                .accessibilityIdentifier("play.live.codeField")
            CheinButton(L19LiveCopy.sendCode.text(lang), kind: .secondary, enabled: !busy && !code.isEmpty, haptic: .light, identifier: "play.live.sendCode") {
                sendCode(station)
            }
        }
    }

    private func answerStep(_ station: L19PlayStation) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if !station.question.isEmpty {
                L19Text(text: station.question, style: .body, weight: .semibold)
            }
            if let scope, let media = stopTask?.l19StopQuestion(scope: scope, stationID: station.id) { media }
            if station.options.isEmpty {
                CheinTextField(L19LiveCopy.yourAnswer.text(lang), text: $answer, submitLabel: .send, onSubmit: { sendAnswer(station) })
                    .accessibilityIdentifier("play.live.answerField")
                CheinButton(L19LiveCopy.submit.text(lang), enabled: !busy && !answer.isEmpty, haptic: .light, identifier: "play.live.submit") {
                    sendAnswer(station)
                }
            } else {
                ForEach(station.options, id: \.id) { option in
                    CheinButton(option.text, kind: .secondary, enabled: !busy, haptic: .light, identifier: "play.live.option") {
                        Task { await model.liveAnswer(station.id, answer: option.id) }
                    }
                }
            }
            if let scope, let note = stopTask?.l19AnswerNote(scope: scope, stationID: station.id) { note }
        }
    }

    /// 发送编号 and the return key: one path, the button's guard.
    private func sendCode(_ station: L19PlayStation) {
        guard !busy, !code.isEmpty else { return }
        let value = code
        Task { await model.liveScan(station.id, code: value) }
    }

    /// 提交 and the return key: one path, the button's guard.
    private func sendAnswer(_ station: L19PlayStation) {
        guard !busy, !answer.isEmpty else { return }
        let value = answer
        Task { await model.liveAnswer(station.id, answer: value) }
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
            Button(role: .close) { model.liveStop = nil }
        } else {
            Button(L19LiveCopy.close.text(lang)) { model.liveStop = nil }
        }
    }
}

extension L19PlayRead {
    /// QA-097: a live run that is started and not finished asks 离开这一局？ before the run page closes.
    var asksBeforeLeaving: Bool {
        availability == .active && doneCount < stations.count
    }
}
