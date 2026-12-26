import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Native r2 games: the one shell every game kit uses (templates 1–6, both halves).
// Spec: docs/design/native-r2/games.md §1 on design/native-r2-games.
// Apple references: Fitness workout (one live value, one prominent action),
// Settings / Health forms (answer inputs), Maps place card (result and hint sheets).

/// The one prominent action of a game screen. It sits in the bottom safe-area bar.
struct NativeGameSubmit {
    var title: Text
    var enabled: Bool
    var busy = false
    var identifier: String
    var action: () -> Void
    /// G5-kits: spoken label when it differs from the title (MP cooldown aria `冷却中 {N} 秒`).
    var accessibilityLabel: Text? = nil
}

/// "第 n/N 题" for kits that ask more than one question.
struct NativeGameProgress: Equatable {
    let current: Int
    let total: Int
}

/// What the result sheet offers after the server answered.
struct NativeGameResultActions {
    var canRetry = false
    var canContinue = false
    var retry: () -> Void = {}
    var continueStory: () -> Void = {}
}

/// Pushed / sheet: an inset-grouped `List` with toolbar and bottom bar.
/// Embedded (inside the story page): no list, no toolbar; the story page owns those.
enum NativeGameShellStyle: Equatable { case list, embedded }

/// The play host hands the hint ladder down so the shell can show it as a toolbar button.
struct NativeGameHelpContext {
    let model: PlayHelpLadderModel
    var teamPool: TeamPoolHintModel? = nil
    var approvedArtworkHosts: Set<String> = []
    var onPoolTrimmed: () -> Void = {}
}

private struct NativeGameHelpKey: EnvironmentKey { static let defaultValue: NativeGameHelpContext? = nil }

extension EnvironmentValues {
    /// Set by the play host when the server enabled the hint ladder for this stop.
    var nativeGameHelp: NativeGameHelpContext? {
        get { self[NativeGameHelpKey.self] }
        set { self[NativeGameHelpKey.self] = newValue }
    }
}

/// NavigationStack (optional) → List(.insetGrouped) → kit sections → wrong reply → inline result.
/// Toolbar: close (sheet), hint (when enabled). Bottom bar: the one design-system L primary button.
/// A fresh result also opens the verdict sheet (`CYSheet`) with retry / continue pinned at its bottom.
/// G11: the stage is theme play; with a route look every DS component inside takes the look.
@MainActor struct NativeGameShell<Controls: View, Outcome: View>: View {
    let title: Text
    let style: NativeGameShellStyle
    /// Sort: the list stays in edit mode so rows show the system drag handles.
    let reorderable: Bool
    let wrapsInNavigationStack: Bool
    let close: (() -> Void)?
    let progress: NativeGameProgress?
    let wrongReply: String?
    /// r17-L18 (G2 #8): the reply answers an author-marked intermediate answer (`PlayKitWrongReply.isKeepGoing`):
    /// neutral half-circle, no red, no error haptic (mini program playkit-qa ◐, same contract).
    let wrongReplyKeepGoing: Bool
    let submit: NativeGameSubmit?
    /// The server verdict (nil until one exists). A fresh `.passed` plays the success feedback (G-007).
    let verdict: PlayGameOutcome?
    /// A server-reported score; the result sheet rolls it up from zero (G-009).
    let score: Int?
    /// Components r1: server values for the live HUD (score, tries); the shell adds progress and hint counts.
    let hud: NativeGameHUDModel
    let help: NativeGameHelpContext?
    let analyticsNodeID: Int?
    let analyticsKit: String?
    let identifier: String
    /// The black task page, or light paper; a route look overrides it (look-tokens.wxss `--pk-embed-*`).
    let skin: NativeGameSkin.Name
    /// G8-kits: MP `stage.win(text)` — the kit's one line under 通过 (e.g. 全找到了 / 一字不差). Nil = none.
    let verdictText: String?
    /// G8-kits: MP `stage.fail(timedOut)` — a fail after the round's time limit ran out reads 时间到, otherwise 失败.
    let timedOut: Bool
    @Binding var resultPresented: Bool
    let resultActions: NativeGameResultActions
    let controls: Controls
    let outcome: Outcome
    @State private var hintShown = false
    /// Bumped when a fresh pass arrives; drives the verdict symbol bounce.
    @State private var celebration = 0
    /// What the result sheet shows; rolls from 0 to `score` when the sheet appears.
    @State private var shownScore = 0
    /// design-r2-play P16: when this result was read, for the record's date line.
    @State private var recordedAt = Date()
    /// MP play-stage `nudge()`: a wrong answer flashes a light red rim once (no shaking); off under Reduce Motion.
    @State private var wrongFlash = false
    /// Spoken override the kit may set. Nil keeps 退出这个玩法.
    @StateObject private var closeSpeech = NativeGameCloseSpeech()
    /// Motion spec §6.3 答错: bumped on each new wrong reply; the red line shakes 8 / 6 / 4 once (not under Reduce Motion).
    @State private var wrongShake = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @Environment(\.cyThemeLook) private var look

    init(title: Text,
         style: NativeGameShellStyle = .list,
         reorderable: Bool = false,
         wrapsInNavigationStack: Bool = false,
         close: (() -> Void)? = nil,
         progress: NativeGameProgress? = nil,
         wrongReply: String? = nil,
         wrongReplyKeepGoing: Bool = false,
         submit: NativeGameSubmit? = nil,
         verdict: PlayGameOutcome? = nil,
         score: Int? = nil,
         hud: NativeGameHUDModel = NativeGameHUDModel(),
         help: NativeGameHelpContext? = nil,
         analyticsNodeID: Int? = nil,
         analyticsKit: String? = nil,
         identifier: String,
         skin: NativeGameSkin.Name = .page,
         verdictText: String? = nil,
         timedOut: Bool = false,
         resultPresented: Binding<Bool>,
         resultActions: NativeGameResultActions = NativeGameResultActions(),
         @ViewBuilder controls: () -> Controls,
         @ViewBuilder outcome: () -> Outcome) {
        self.title = title; self.style = style; self.reorderable = reorderable; self.wrapsInNavigationStack = wrapsInNavigationStack
        self.close = close; self.progress = progress; self.wrongReply = wrongReply; self.wrongReplyKeepGoing = wrongReplyKeepGoing; self.submit = submit
        self.verdict = verdict; self.score = score; self.hud = hud
        self.help = help; self.analyticsNodeID = analyticsNodeID; self.analyticsKit = analyticsKit
        self.identifier = identifier; self._resultPresented = resultPresented; self.resultActions = resultActions
        self.skin = skin; self.verdictText = verdictText; self.timedOut = timedOut
        self.controls = controls(); self.outcome = outcome()
    }

    var body: some View {
        stage.cyThemePlay(look)
    }

    @ViewBuilder private var stage: some View {
        if wrapsInNavigationStack { NavigationStack { framed } } else { framed }
    }

    @ViewBuilder private var framed: some View {
        if style == .embedded { embeddedBody } else { listBody }
    }

    private var listBody: some View {
        List {
            if !liveHUD.isEmpty {
                Section {
                    NativeGameHUD(model: liveHUD)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowSeparator(.hidden)
                }
            }
            controls.environment(\.nativeGameCloseSpeech, closeSpeech)
            wrongReplySection
            outcome
            Section {
                PlayKitIssueReportMenu(nodeID: analyticsNodeID, kit: analyticsKit, subtle: true)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, CYDS.Space.x1)
                    .padding(.bottom, CYDS.Space.x6)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.insetGrouped)
        .safeAreaPadding(.bottom, CYDS.Space.x6)
        .modifier(NativeGameReorderMode(active: reorderable))
        .scrollDismissesKeyboard(.interactively)
        // G8-kits: the stage paints the kit's skin (or the route look) behind the native rows; system colours follow
        // the skin's light / dark (MP skins never flip with the phone theme: play-skins.wxss「不参与主题翻转」).
        .scrollContentBackground(.hidden)
        .background { stageBackdrop }
        .overlay { wrongFlashRim }
        .modifier(NativeGameSkinScope(palette: palette))
        .toolbarBackground(palette.bg.swiftUIColor, for: .navigationBar)
        .toolbarColorScheme(palette.colorScheme, for: .navigationBar)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if let close {
                    // MP play-stage back: 退出 (aria 退出这个玩法), unless this kit set a spoken override.
                    Button("nativeGames.exit", action: close)
                        .accessibilityLabel(closeSpeech.text.map { Text(verbatim: $0) } ?? Text("nativeGames.exit.a11y"))
                        .accessibilityIdentifier("playkit.close")
                }
            }
            ToolbarItem(placement: .primaryAction) {
                if help != nil {
                    Button { hintShown = true } label: { Label("nativeGames.hint", systemImage: "lightbulb") }
                        .accessibilityIdentifier("nativeGames.hint")
                }
            }
        }
        .safeAreaInset(edge: .bottom) { submitBar }
        .animation(reduceMotion ? nil : CYMotion.standard, value: wrongReply)
        .modifier(NativeGameFeedback(wrongReply: wrongReplyKeepGoing ? nil : wrongReply, verdict: verdict, celebrate: celebrate, timedOut: timedOut))
        .onChange(of: wrongReply) { _, next in flashWrong(wrongReplyKeepGoing ? nil : next) }
        .cySheet(isPresented: $resultPresented) { resultSheet }
        .cyLayeredSheet(isPresented: $hintShown) { hintSheet }
        // Native r2 M4: a revealed hint level pops the hint island; "下一条提示" reopens this ladder.
        .islandHints(help?.model) { hintShown = true }
        .accessibilityIdentifier(identifier)
    }

    /// Inside the story page: plain stack, no nested List, ScrollView or toolbar.
    private var embeddedBody: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !liveHUD.isEmpty { NativeGameHUD(model: liveHUD) }
            controls
            wrongReplySection
            outcome
            if let submit { submitButton(submit) }
            PlayKitIssueReportMenu(nodeID: analyticsNodeID, kit: analyticsKit, subtle: true)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : CYMotion.standard, value: wrongReply)
        .modifier(NativeGameFeedback(wrongReply: wrongReplyKeepGoing ? nil : wrongReply, verdict: verdict, celebrate: celebrate, timedOut: timedOut))
        .onChange(of: wrongReply) { _, next in flashWrong(wrongReplyKeepGoing ? nil : next) }
        .accessibilityIdentifier(identifier)
    }

    /// The kit's skin, or the route look when the stop is inside a themed route.
    private var palette: NativeGameSkin { NativeGameSkin.resolve(skin, look: look) }

    /// The stage ground. Page standard (games lead 12-24): plain, with the soft warm-gold / indigo radial wash only
    /// while a theme look is active.
    private var stageBackdrop: some View {
        ZStack {
            palette.bg.swiftUIColor
            if look != nil, palette.colorScheme == .dark {
                RadialGradient(
                    colors: [
                        CYDS.Tone.warning.opacity(0.14),
                        CYDS.Tone.info.opacity(0.08),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.5, y: 0.06),
                    startRadius: 12,
                    endRadius: 340
                )
                RadialGradient(
                    colors: [
                        CYDS.Tone.info.opacity(0.08),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.85, y: 0.68),
                    startRadius: 16,
                    endRadius: 280
                )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// MP `.st__flash`: inset light-red rim, on at once and faded out over 420 ms.
    private var wrongFlashRim: some View {
        Rectangle()
            .strokeBorder(NativeGameSkin.danger.swiftUIColor.opacity(0.55), lineWidth: 24)
            .blur(radius: 18)
            .background(NativeGameSkin.danger.swiftUIColor.opacity(0.08))
            .opacity(wrongFlash ? 1 : 0)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func flashWrong(_ next: String?) {
        guard let next, !next.isEmpty, !reduceMotion else { return }
        wrongShake += 1
        wrongFlash = true
        withAnimation(CYMotion.exit.delay(CYMotion.Delay.beat)) { wrongFlash = false }
    }

    /// The host's server values plus the question progress and the hint ladder's revealed / total layers.
    private var liveHUD: NativeGameHUDModel {
        var model = hud
        model.progress = progress
        if let hints = NativeGameHUDModel.hints(help?.model) {
            model.hintsUsed = hints.used
            model.hintsTotal = hints.total
        }
        return model
    }

    /// Result sheet: what it took (tries, hints); the score itself is the big rolling number above.
    private var resultStats: NativeGameHUDModel {
        var model = liveHUD
        model.score = nil
        model.progress = nil
        return model
    }

    /// The server's reply to a wrong answer, right under the controls (PlayKitWrongReply).
    @ViewBuilder private var wrongReplySection: some View {
        if let wrongReply, wrongReplyKeepGoing {
            Section {
                Label {
                    Text(verbatim: wrongReply).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "arrow.right")
                }
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text("playkit.qa.keepGoing") + Text(verbatim: " \(wrongReply)"))
                .accessibilityIdentifier("playkit.qa.keepGoing")
            }
        } else if let wrongReply {
            Section {
                Label {
                    Text(verbatim: wrongReply).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "xmark.circle")
                }
                .foregroundStyle(CYColor.dangerText)
                .symbolEffect(.bounce, value: reduceMotion ? nil : wrongReply)
                .modifier(NativeGameErrorShake(trigger: wrongShake))
                .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.move(edge: .top).combined(with: .opacity))
                .accessibilityIdentifier("playkit.qa.wrongReply")
            }
        }
    }

    @ViewBuilder private var submitBar: some View {
        if let submit {
            submitButton(submit)
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x2)
                // §6.3: the primary floats over the stage with no bar, gradient or background behind it.
                // It sits outside the stage's skin scope: the button reads the skin's light / dark here too.
                .environment(\.colorScheme, palette.colorScheme)
        }
    }

    private func submitButton(_ submit: NativeGameSubmit) -> some View {
        Button(action: submit.action) { submit.title }
        // G11: the one prominent action is the design-system L primary (52 pt pill; the look's radius, cut and
        // colours inside a route look). Disabled dims it; busy swaps the title for the spinner.
        .buttonStyle(.cy(.primary, isLoading: submit.busy))
        .disabled(!submit.enabled || submit.busy)
        // G-006: VoiceOver keeps the title and hears "sending" as the value while the spinner shows.
        .accessibilityLabel(submit.accessibilityLabel ?? submit.title)
        .accessibilityValue(submit.busy ? Text("playkit.sending") : Text(verbatim: ""))
        .accessibilityIdentifier(submit.identifier)
    }

    /// G11: the verdict sheet is the one `CYSheet` (grab bar, title + ✕, look surface in theme play) with the
    /// result actions pinned at the bottom: 再试一次 (secondary M) and 继续 (primary M), or 完成 when neither is offered.
    private var resultSheet: some View {
        CYSheet("nativeGames.result.title", detents: [.half, .full]) {
            resultBody
        } footer: {
            resultFooter
        }
        .cyThemePlay(look)
        .onAppear(perform: rollScore)
        .accessibilityIdentifier("nativeGames.result.sheet")
    }

    private var resultBody: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            if let verdict { resultHeader(verdict) }
            outcome
            if verdict == .passed { resultShare }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, CYDS.Space.x4)
    }

    /// P16: share stays with the record; a text button, so the sheet keeps one primary.
    private var resultShare: some View {
        ShareLink(item: shareText) {
            Label("nativeR2.city.finish.share", systemImage: "square.and.arrow.up")
        }
        .buttonStyle(.cy(.text))
        .accessibilityIdentifier("nativeGames.result.share")
    }

    private var resultFooter: some View {
        VStack(spacing: CYDS.Space.x2) {
            if resultActions.canContinue {
                CYButton("playkit.story.continue") {
                    resultPresented = false
                    resultActions.continueStory()
                }
                .accessibilityIdentifier("nativeGames.result.continue")
            }
            if resultActions.canRetry {
                CYButton("nativeGames.retry", variant: .secondary) {
                    resultPresented = false
                    resultActions.retry()
                }
                .accessibilityIdentifier("nativeGames.result.retry")
            }
            if !resultActions.canContinue {
                CYButton("nativeGames.done", variant: doneKind) { resultPresented = false }
                    .accessibilityIdentifier("nativeGames.result.done")
            }
        }
    }

    /// 完成 is the sheet's primary only when it is the only button.
    private var doneKind: CYButtonVariant {
        resultActions.canRetry ? .text : .primary
    }

    /// design-r2-play P16: the result is a named record. Badge, verdict eyebrow, the game's title, a date line
    /// (MP result-sheet `meta`), the server score rolling up (G-009), then what it took as a label-over-value grid.
    private func resultHeader(_ verdict: PlayGameOutcome) -> some View {
        let surface = CYDSSurface(look: look)
        let failed = verdict == .notPassed
        return VStack(spacing: CYDS.Space.x2) {
            // Components r1: badge springs in with one ripple on a pass (MP result-sheet); still under Reduce Motion.
            NativeGameRewardBadge(systemImage: Self.symbol(for: verdict), passed: verdict == .passed, trigger: celebration)
            if let eyebrow = Self.verdictKey(verdict, timedOut: timedOut) {
                // MP play-verdict: 「失败 / 时间到」 are always red (owner 2026-11-24); 通过 stays quiet.
                Text(eyebrow)
                    .cyText(.label, weight: .semibold)
                    .foregroundStyle(failed ? surface.danger : surface.text2)
                    .accessibilityIdentifier("nativeGames.result.word")
            }
            title
                .cyText(.pageTitle)
                .cyLookTitle()
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let line = passedLine(verdict) {
                // MP `pv__text`: the kit's own line under the 通过 stamp.
                Text(verbatim: line)
                    .cyText(.body)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("nativeGames.result.text")
            }
            Text(recordedAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                .cyText(.meta)
                .foregroundStyle(surface.text2)
                .accessibilityIdentifier("nativeGames.result.date")
            if let score { resultScore(score) }
            if !resultStats.isEmpty {
                CYRecordStatGrid(stats: Self.recordStats(resultStats))
                    .padding(.top, CYDS.Space.x1)
                    .accessibilityIdentifier("nativeGames.result.stats")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYDS.Space.x1)
    }

    private func passedLine(_ verdict: PlayGameOutcome) -> String? {
        guard verdict == .passed else { return nil }
        let line = verdictText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return line.isEmpty ? nil : line
    }

    /// The server score as the design-system stat number, rolling up from zero (G-009).
    private func resultScore(_ score: Int) -> some View {
        Text(verbatim: shownScore.formatted(.number.locale(locale)))
            .cyStat(.hero)
            .contentTransition(.numericText(value: Double(shownScore)))
            .accessibilityLabel(Text("nativeGames.result.score \(score)"))
            .accessibilityIdentifier("nativeGames.result.score")
    }

    /// MP `cy-play-verdict` heads: 通过 / 失败 (play-stage win / fail), 已记录; no eyebrow while the server has not decided.
    static func verdictKey(_ verdict: PlayGameOutcome, timedOut: Bool = false) -> LocalizedStringKey? {
        switch verdict {
        case .passed: return "playVerdict.passed"
        case .notPassed: return timedOut ? "playVerdict.timeUp" : "playVerdict.failed"
        case .recorded: return "designR2Play.games.verdict.recorded"
        case .noVerdict: return nil
        }
    }

    /// The same server values the live HUD showed, as record cells (tries, attempts, hints).
    static func recordStats(_ model: NativeGameHUDModel) -> [CYRecordStat] {
        var cells: [CYRecordStat] = []
        if let cap = model.triesCap, let left = model.triesLeft {
            cells.append(CYRecordStat(id: "nativeGames.result.tries", label: "designR2Play.games.stat.triesUsed", value: "\(max(0, cap - left))/\(cap)"))
        } else if let attempts = model.attempts {
            cells.append(CYRecordStat(id: "nativeGames.result.attempts", label: "playkit.attempts", value: "\(attempts)"))
        }
        if let total = model.hintsTotal, let used = model.hintsUsed {
            cells.append(CYRecordStat(id: "nativeGames.result.hints", label: "nativeGames.hud.hints", value: "\(used)/\(total)"))
        }
        return cells
    }

    private var shareText: String {
        if let score { return appLocalized("designR2Play.games.share.score \(score)", locale: locale) }
        return appLocalized("designR2Play.games.share.passed", locale: locale)
    }

    /// Runs once the sheet is on screen so the bounce and the numeric roll are visible (Reduce Motion: set instantly).
    private func rollScore() {
        recordedAt = Date()
        if reduceMotion { shownScore = score ?? 0; return }
        shownScore = 0
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            if verdict == .passed { celebration += 1 }
            if let score { withAnimation(CYMotion.revealOver(CYMotion.Duration.countUp)) { shownScore = score } }
        }
    }

    /// A fresh pass: bounce, success haptic (in `NativeGameFeedback`), island and a VoiceOver announcement.
    private func celebrate() {
        celebration += 1
        IslandCenter.shared.status(.key("nativeGames.passed.island"), tone: .success)
        AccessibilityNotification.Announcement(appLocalized("nativeGames.passed.island", locale: locale)).post()
    }

    static func symbol(for verdict: PlayGameOutcome) -> String {
        switch verdict {
        case .passed: return "checkmark.seal.fill"
        case .notPassed: return "arrow.uturn.backward.circle"
        case .recorded: return "bookmark.circle"
        case .noVerdict: return "ellipsis.circle"
        }
    }

    @ViewBuilder private var hintSheet: some View {
        if let help {
            NativeGameHintSheet(model: help.model, teamPool: help.teamPool, approvedArtworkHosts: help.approvedArtworkHosts,
                                onPoolTrimmed: help.onPoolTrimmed, analyticsNodeID: analyticsNodeID, analyticsKit: analyticsKit,
                                close: { hintShown = false })
        }
    }
}

/// Permission denied or sensor missing: one system empty state with Open Settings.
@MainActor struct NativeGamePermissionView: View {
    let title: LocalizedStringKey
    let systemImage: String
    let description: LocalizedStringKey
    var showsSettings = true
    var retry: (() -> Void)? = nil
    @Environment(\.openURL) private var openURL

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(description)
        } actions: { CYStateActions {
            if showsSettings, let url = Self.settingsURL {
                Button("playkit.media.openSettings") { openURL(url) }
                    .buttonStyle(.cy())
                    .accessibilityIdentifier("playkit.sensor.openSettings")
            }
            if let retry {
                Button("nativeGames.tryAgain", action: retry)
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("nativeGames.permission.retry")
            }
        } }
        .accessibilityIdentifier("nativeGames.permission")
    }

    static var settingsURL: URL? {
        #if canImport(UIKit)
        URL(string: UIApplication.openSettingsURLString)
        #else
        nil
        #endif
    }
}

/// G-007 / G-012: error haptic + VoiceOver announcement for a new wrong reply; success haptic and
/// `celebrate` for a fresh pass; a fresh fail with no reply line says 失败 / 时间到. Haptics go through
/// `cyHaptic` (`HapticsService`), so the player's haptics setting applies.
@MainActor private struct NativeGameFeedback: ViewModifier {
    let wrongReply: String?
    let verdict: PlayGameOutcome?
    let celebrate: @MainActor () -> Void
    var timedOut = false
    @Environment(\.locale) var locale
    func body(content: Content) -> some View {
        content
            .cyHaptic(.error, trigger: wrongReply, where: CYHapticTransition.isSet)
            .cyHaptic(.success, trigger: verdict == .passed, where: CYHapticTransition.turnedOn)
            .onChange(of: wrongReply) { _, next in
                if let next, !next.isEmpty { AccessibilityNotification.Announcement(next).post() }
            }
            .onChange(of: verdict) { old, next in
                if old != .passed && next == .passed { celebrate() }
                if let spoken = Self.failAnnouncement(old: old, next: next, wrongReply: wrongReply, timedOut: timedOut) {
                    AccessibilityNotification.Announcement(appLocalized(spoken, locale: locale)).post()
                }
            }
    }
}

extension NativeGameFeedback {
    /// The verdict word VoiceOver hears for a fresh fail; nil when the wrong-reply line is already spoken.
    static func failAnnouncement(old: PlayGameOutcome?, next: PlayGameOutcome?, wrongReply: String?, timedOut: Bool) -> String.LocalizationValue? {
        guard next == .notPassed, old != .notPassed, (wrongReply ?? "").isEmpty else { return nil }
        return timedOut ? "playVerdict.timeUp" : "playVerdict.failed"
    }
}

/// Motion spec §6.3 答错 (Error state shake): one horizontal shake of 8 / 6 / 4 pt on each new trigger value.
/// The error haptic is `NativeGameFeedback`'s. The caller does not bump the trigger under Reduce Motion.
struct NativeGameErrorShake: ViewModifier {
    let trigger: Int

    func body(content: Content) -> some View {
        content.cyErrorShake(trigger: trigger)
    }
}

/// Active edit mode only while a sort kit can be reordered; otherwise the environment is untouched.
private struct NativeGameReorderMode: ViewModifier {
    let active: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if active { content.environment(\.editMode, .constant(.active)) } else { content }
    }
}

// MARK: - G8-kits: stage skin and route look

/// Ink, accent and light / dark for everything inside the stage (MP `.st { color: var(--ink) }`).
private struct NativeGameSkinScope: ViewModifier {
    let palette: NativeGameSkin
    func body(content: Content) -> some View {
        content
            .foregroundStyle(palette.ink.swiftUIColor)
            .tint(palette.accent.swiftUIColor)
            .environment(\.colorScheme, palette.colorScheme)
            .environment(\.nativeGameSkin, palette)
    }
}

/// The timed and sensor kits sit around the shell, outside `NativeGameSkinScope`: they read the same skin from here.
struct NativeGameKitSkin: ViewModifier {
    let name: NativeGameSkin.Name
    @Environment(\.cyThemeLook) private var look
    func body(content: Content) -> some View {
        content.environment(\.nativeGameSkin, NativeGameSkin.resolve(name, look: look))
    }
}

private struct NativeGameSkinKey: EnvironmentKey { static let defaultValue: NativeGameSkin? = nil }

extension EnvironmentValues {
    /// The stage skin in effect (nil outside a game shell). Kits that paint their own parts read ink / sub / soft from it.
    var nativeGameSkin: NativeGameSkin? {
        get { self[NativeGameSkinKey.self] }
        set { self[NativeGameSkinKey.self] = newValue }
    }
}

/// MP `stage.win(text)`: the one line a kit writes under 通过 on the verdict screen. Fixed MP copy or server values
/// only; kits whose MP win is empty (sort, barter, mixer) or neutral (branch) return nil.
enum NativeGameVerdictLine {
    static func text(kind: PlayKitScreenKind, segment: PlayWireValue) -> String? {
        switch kind {
        // playkit-hidden/index.js:64,83
        case .hiddenObject: return appLocalized("playkit.verdict.hiddenAll", locale: .current)
        // playkit-typein/index.js:123,137
        case .typeIn: return appLocalized("playkit.verdict.typeInExact", locale: .current)
        // playkit-ballshake/index.js:340
        case .ballShake: return appLocalized("playkit.verdict.ballShakeFull", locale: .current)
        // G8 sensor: playkit-compass/index.js:368 `对准了，保持了 ' + _holdTotal() + ' 秒`
        case .compass:
            let hold = segment["holdSeconds"].double.flatMap { $0 > 0 && $0.isFinite ? $0 : nil } ?? 3
            return appLocalized("playkit.compass.win \(sensorNumber(hold))", locale: .current)
        // playkit-quiethold/index.js:249 `安静地撑过了 ' + _total() + ' 秒`
        case .quietHold:
            let seconds = segment["seconds"].double.flatMap { $0 > 0 && $0.isFinite ? $0 : nil } ?? 15
            return appLocalized("playkit.quiet.win \(sensorNumber(seconds))", locale: .current)
        // playkit-shout/index.js:217 `连续喊满 ' + _total() + ' 秒`
        case .shout:
            let seconds = segment["seconds"].double.flatMap { $0 > 0 && $0.isFinite ? $0 : nil } ?? 5
            return appLocalized("playkit.shout.goal \(sensorNumber(seconds))", locale: .current)
        // playkit-reaction/index.js:160 `最快 ' + best + ' 毫秒` (server `bestMs`)
        case .reaction:
            guard let best = segment["bestMs"].integer, best > 0 else { return nil }
            return appLocalized("playkit.verdict.reactionBest \(best)", locale: .current)
        // playkit-stopwatch/index.js:185 `tierLabel · detail`; the server keeps |diff| only (`lastDiffMs`), so the
        // early / late word cannot be rebuilt: the tier, plus 正好命中 on an exact stop.
        case .stopwatch:
            guard segment["passed"].bool == true, let diff = segment["lastDiffMs"].integer, diff >= 0 else { return nil }
            let tolerance = Double(segment["toleranceMs"].integer ?? 0) / 1000, seconds = Double(diff) / 1000
            let tier = appLocalized(seconds <= min(0.05, tolerance / 2) ? "playkit.stopwatch.tier.fine" : "playkit.stopwatch.tier.ok", locale: .current)
            return diff == 0 ? tier + " · " + appLocalized("playkit.stopwatch.exact", locale: .current) : tier
        // playkit-walk/index.js:119 `走到了 ' + stepsText + ' 步`
        case .steps:
            guard let steps = segment["todaySteps"].integer, steps > 0 else { return nil }
            return appLocalized("playkit.walk.win \(steps.formatted())", locale: .current)
        // playkit-qa/index.js:662 `stage.win(feedback)` — the server's reply for the right answer (hand mark stripped).
        case .qa:
            guard segment["passed"].bool == true,
                  let reply = PlayKitHandMark.strip(segment["lastFeedback"].text)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !reply.isEmpty else { return nil }
            return reply
        // playkit-estimate/index.js:148 `stage.win(result.detail || result.head)` on a HIT.
        case .estimate:
            guard segment["submitted"].bool == true, segment["tier"].text == "HIT" else { return nil }
            let unit = segment["unit"].text
            if let guess = segment["guess"].double, let answer = segment["answer"].double, guess.isFinite, answer.isFinite {
                let answerText = PlayGameNumber.text(answer, unit: unit)
                if guess == answer { return appLocalized("playkit.estimate.detail.exact \(answerText)", locale: .current) }
                let difference = abs(guess - answer)
                return appLocalized("playkit.estimate.detail.diff \(PlayGameNumber.text(guess, unit: unit)) \(answerText) \(PlayGameNumber.text(difference, unit: unit))",
                                    locale: .current)
            }
            return appLocalized("playkit.estimate.result.hit", locale: .current)
        default: return nil
        }
    }
}

/// A kit drawn outside `NativeGameShell` (hangman's own sheet) still stands on the task page or the route look.
private struct NativeGameStageSurface: ViewModifier {
    let skin: NativeGameSkin.Name
    @Environment(\.cyThemeLook) private var look
    func body(content: Content) -> some View {
        let palette = NativeGameSkin.resolve(skin, look: look)
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(palette.bg.swiftUIColor.ignoresSafeArea())
            .modifier(NativeGameSkinScope(palette: palette))
    }
}

extension View {
    func nativeGameStageSurface(_ skin: NativeGameSkin.Name) -> some View { modifier(NativeGameStageSurface(skin: skin)) }
}

/// Optional spoken label for the shell back control (`playkit.close`). Nil keeps `nativeGames.exit.a11y`.
@MainActor final class NativeGameCloseSpeech: ObservableObject {
    @Published var text: String?
}

private struct NativeGameCloseSpeechKey: EnvironmentKey {
    static let defaultValue: NativeGameCloseSpeech? = nil
}

extension EnvironmentValues {
    var nativeGameCloseSpeech: NativeGameCloseSpeech? {
        get { self[NativeGameCloseSpeechKey.self] }
        set { self[NativeGameCloseSpeechKey.self] = newValue }
    }
}
