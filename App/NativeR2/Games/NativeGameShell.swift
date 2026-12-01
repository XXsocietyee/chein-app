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
/// Toolbar: close (sheet), hint (when enabled). Bottom bar: one `.borderedProminent` button.
/// A fresh result also opens a `.medium` sheet with retry / continue.
@MainActor struct NativeGameShell<Controls: View, Outcome: View>: View {
    let title: Text
    let style: NativeGameShellStyle
    /// Sort: the list stays in edit mode so rows show the system drag handles.
    let reorderable: Bool
    let wrapsInNavigationStack: Bool
    let close: (() -> Void)?
    let progress: NativeGameProgress?
    let wrongReply: String?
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
    /// G8-kits: MP `cy-play-stage` skin (play-skins.wxss); a route look overrides it (look-tokens.wxss `--pk-embed-*`).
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
         submit: NativeGameSubmit? = nil,
         verdict: PlayGameOutcome? = nil,
         score: Int? = nil,
         hud: NativeGameHUDModel = NativeGameHUDModel(),
         help: NativeGameHelpContext? = nil,
         analyticsNodeID: Int? = nil,
         analyticsKit: String? = nil,
         identifier: String,
         skin: NativeGameSkin.Name = .none,
         verdictText: String? = nil,
         timedOut: Bool = false,
         resultPresented: Binding<Bool>,
         resultActions: NativeGameResultActions = NativeGameResultActions(),
         @ViewBuilder controls: () -> Controls,
         @ViewBuilder outcome: () -> Outcome) {
        self.title = title; self.style = style; self.reorderable = reorderable; self.wrapsInNavigationStack = wrapsInNavigationStack
        self.close = close; self.progress = progress; self.wrongReply = wrongReply; self.submit = submit
        self.verdict = verdict; self.score = score; self.hud = hud
        self.help = help; self.analyticsNodeID = analyticsNodeID; self.analyticsKit = analyticsKit
        self.identifier = identifier; self._resultPresented = resultPresented; self.resultActions = resultActions
        self.skin = skin; self.verdictText = verdictText; self.timedOut = timedOut
        self.controls = controls(); self.outcome = outcome()
    }

    var body: some View {
        if wrapsInNavigationStack { NavigationStack { framed } } else { framed }
    }

    @ViewBuilder private var framed: some View {
        if style == .embedded { embeddedBody } else { listBody }
    }

    private var listBody: some View {
        List {
            if !liveHUD.isEmpty {
                Section { NativeGameHUD(model: liveHUD) }
            }
            controls
            wrongReplySection
            outcome
        }
        .listStyle(.insetGrouped)
        .modifier(NativeGameReorderMode(active: reorderable))
        .scrollDismissesKeyboard(.interactively)
        // G8-kits: the stage paints the kit's skin (or the route look) behind the native rows; system colours follow
        // the skin's light / dark (MP skins never flip with the phone theme: play-skins.wxss「不参与主题翻转」).
        .scrollContentBackground(.hidden)
        .background(palette.bg.swiftUIColor.ignoresSafeArea())
        .overlay { wrongFlashRim }
        .modifier(NativeGameSkinScope(palette: palette))
        .toolbarBackground(palette.bg.swiftUIColor, for: .navigationBar)
        .toolbarColorScheme(palette.colorScheme, for: .navigationBar)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if let close {
                    // MP play-stage back: 退出 (aria 退出这个玩法).
                    Button("nativeGames.exit", action: close)
                        .accessibilityLabel(Text("nativeGames.exit.a11y"))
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
        .animation(reduceMotion ? nil : .smooth, value: wrongReply)
        .modifier(NativeGameFeedback(wrongReply: wrongReply, verdict: verdict, celebrate: celebrate))
        .onChange(of: wrongReply) { _, next in flashWrong(next) }
        .cySheet(isPresented: $resultPresented) { resultSheet }
        .cySheet(isPresented: $hintShown) { hintSheet }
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : .smooth, value: wrongReply)
        .modifier(NativeGameFeedback(wrongReply: wrongReply, verdict: verdict, celebrate: celebrate))
        .accessibilityIdentifier(identifier)
    }

    /// The kit's skin, or the route look when the stop is inside a themed route.
    private var palette: NativeGameSkin { NativeGameSkin.resolve(skin, look: look) }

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
        wrongFlash = true
        withAnimation(.easeOut(duration: 0.42).delay(0.06)) { wrongFlash = false }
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
        if let wrongReply {
            Section {
                Label {
                    Text(verbatim: wrongReply).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "xmark.circle")
                }
                .foregroundStyle(CYColor.dangerText)
                .symbolEffect(.bounce, value: reduceMotion ? nil : wrongReply)
                .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.move(edge: .top).combined(with: .opacity))
                .accessibilityIdentifier("playkit.qa.wrongReply")
            }
        }
    }

    @ViewBuilder private var submitBar: some View {
        if let submit {
            submitButton(submit)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(palette.bg.swiftUIColor.ignoresSafeArea(edges: .bottom))
        }
    }

    private func submitButton(_ submit: NativeGameSubmit) -> some View {
        Button(action: submit.action) {
            CYBusyLabel(busy: submit.busy) { submit.title }
                .frame(maxWidth: .infinity)
        }
        // MP `.g-btn`: one white capsule for every kit (route look: accent fill, look-bg text); disabled = outline in sub.
        .buttonStyle(NativeGamePrimaryButtonStyle(palette: palette, themed: look != nil, active: submit.enabled && !submit.busy))
        .disabled(!submit.enabled || submit.busy)
        // G-006: the spinner sits before the title (CYBusyLabel); VoiceOver keeps the title and hears "sending" as the value.
        .accessibilityLabel(submit.accessibilityLabel ?? submit.title)
        .accessibilityValue(submit.busy ? Text("playkit.sending") : Text(verbatim: ""))
        .accessibilityIdentifier(submit.identifier)
    }

    private var resultSheet: some View {
        NavigationStack {
            List {
                if let verdict { resultHeader(verdict) }
                outcome
                if resultActions.canRetry || resultActions.canContinue {
                    Section {
                        if resultActions.canRetry {
                            Button {
                                resultPresented = false
                                resultActions.retry()
                            } label: {
                                Text("nativeGames.retry").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.large)
                            .accessibilityIdentifier("nativeGames.result.retry")
                        }
                        if resultActions.canContinue {
                            Button {
                                resultPresented = false
                                resultActions.continueStory()
                            } label: {
                                Text("playkit.story.continue").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                            .accessibilityIdentifier("nativeGames.result.continue")
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(palette.bg.swiftUIColor.ignoresSafeArea())
            .modifier(NativeGameSkinScope(palette: palette))
            .navigationTitle(Text("nativeGames.result.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // P16: share sits in the top bar trailing, next to the one Done.
                if verdict == .passed {
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: shareText) { Label("nativeR2.city.finish.share", systemImage: "square.and.arrow.up") }
                            .accessibilityIdentifier("nativeGames.result.share")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("nativeGames.done") { resultPresented = false }
                        .accessibilityIdentifier("nativeGames.result.done")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear(perform: rollScore)
        .accessibilityIdentifier("nativeGames.result.sheet")
    }

    /// design-r2-play P16: the result is a named record. Badge, verdict eyebrow, the game's title, a date line
    /// (MP result-sheet `meta`), the server score rolling up (G-009), then what it took as a label-over-value grid.
    private func resultHeader(_ verdict: PlayGameOutcome) -> some View {
        Section {
            VStack(spacing: 8) {
                // Components r1: badge springs in with one ripple on a pass (MP result-sheet); still under Reduce Motion.
                NativeGameRewardBadge(systemImage: Self.symbol(for: verdict), passed: verdict == .passed, trigger: celebration)
                if let eyebrow = Self.verdictKey(verdict, timedOut: timedOut) {
                    // MP play-verdict: 「失败 / 时间到」 are always red (owner 2026-11-24); 通过 stays quiet.
                    Text(eyebrow).font(.subheadline.weight(.semibold))
                        .foregroundStyle(verdict == .notPassed ? AnyShapeStyle(CYColor.dangerText) : AnyShapeStyle(.secondary))
                        .accessibilityIdentifier("nativeGames.result.word")
                }
                title
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if verdict == .passed, let line = verdictText?.trimmingCharacters(in: .whitespacesAndNewlines), !line.isEmpty {
                    // MP `pv__text`: the kit's own line under the 通过 stamp.
                    Text(verbatim: line).font(.body).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("nativeGames.result.text")
                }
                Text(recordedAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                    .font(.subheadline).foregroundStyle(.secondary)
                    .accessibilityIdentifier("nativeGames.result.date")
                if let score {
                    Text(verbatim: shownScore.formatted(.number.locale(locale)))
                        .font(.largeTitle.bold())
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(shownScore)))
                        .accessibilityLabel(Text("nativeGames.result.score \(score)"))
                        .accessibilityIdentifier("nativeGames.result.score")
                }
                if !resultStats.isEmpty {
                    CYRecordStatGrid(stats: Self.recordStats(resultStats))
                        .padding(.top, 4)
                        .accessibilityIdentifier("nativeGames.result.stats")
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .listRowBackground(Color.clear)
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
            if let score { withAnimation(.smooth(duration: 0.8)) { shownScore = score } }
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
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("playkit.sensor.openSettings")
            }
            if let retry {
                Button("nativeGames.tryAgain", action: retry)
                    .buttonStyle(.bordered)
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
/// `celebrate` for a fresh pass. Haptics are system `.sensoryFeedback` (they respect the system setting).
@MainActor private struct NativeGameFeedback: ViewModifier {
    let wrongReply: String?
    let verdict: PlayGameOutcome?
    let celebrate: @MainActor () -> Void
    func body(content: Content) -> some View {
        content
            .sensoryFeedback(.error, trigger: wrongReply, condition: CYHapticTransition.isSet)
            .sensoryFeedback(.success, trigger: verdict == .passed, condition: CYHapticTransition.turnedOn)
            .onChange(of: wrongReply) { _, next in
                if let next, !next.isEmpty { AccessibilityNotification.Announcement(next).post() }
            }
            .onChange(of: verdict) { old, next in
                if old != .passed && next == .passed { celebrate() }
            }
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

/// MP `pages/playkit/style/play-skins.wxss`: every kit stage has its own face (bg / ink / sub / soft / accent / ok),
/// values copied 1:1. Inside a themed route the player page hands the look down instead
/// (`look-tokens.wxss` `--pk-embed-bg: --lk-bg; ink: --lk-ink; sub: --lk-mute; soft: ink @ .1; accent: --lk-a; ok: success`).
struct NativeGameSkin: Equatable {
    enum Name: String, CaseIterable {
        case estimate, guess, hidden, predict, bingo, draw, qa, qadark, branch, glass
        /// `.skin-none`: no skin given — the qa dark face, never transparent.
        case none
    }
    var bg: CYRGB, ink: CYRGB, sub: CYRGB, soft: CYRGB, accent: CYRGB, ok: CYRGB

    /// `--cy-color-status-danger` #E5484D (play-verdict fail word, `.st__flash`).
    static let danger = CYRGB(hex: 0xE5484D)
    /// `--cy-color-status-success` #22C55E (look `--pk-embed-ok`).
    static let success = CYRGB(hex: 0x22C55E)

    static func named(_ name: Name) -> NativeGameSkin {
        switch name {
        case .estimate: return .init(bg: .init(hex: 0xFCFCFC), ink: .init(hex: 0x111114), sub: .init(hex: 0x6C6C6C), soft: .init(hex: 0xE7E7E7), accent: .init(hex: 0xFC3F3F), ok: .init(hex: 0x12A06F))
        case .guess: return .init(bg: .init(hex: 0x0E0E0E), ink: .init(hex: 0xF0ECE5), sub: .init(hex: 0x8A857D), soft: .init(hex: 0x1B1B1A), accent: .init(hex: 0xE4DDD2), ok: .init(hex: 0x3ECF8E))
        case .hidden: return .init(bg: .init(hex: 0x0D0D10), ink: .init(hex: 0xF8F8F8), sub: .init(hex: 0x919199), soft: .init(hex: 0x1C1C1E), accent: .init(hex: 0x12B886), ok: .init(hex: 0x12B886))
        case .predict: return .init(bg: .init(hex: 0x08080A), ink: .init(hex: 0xF4F4F6), sub: .init(hex: 0x78787F), soft: .init(hex: 0x141418), accent: .init(hex: 0xFFFFFF), ok: .init(hex: 0xFFFFFF))
        case .bingo: return .init(bg: .init(hex: 0xCFE2F5), ink: .init(hex: 0x111114), sub: .init(hex: 0x4D6076), soft: .init(hex: 0xB7D2EC), accent: .init(hex: 0xFC7EBD), ok: .init(hex: 0x3FD2D2))
        case .draw: return .init(bg: .init(hex: 0xE7E7E7), ink: .init(hex: 0x111114), sub: .init(hex: 0x5A5F66), soft: .init(hex: 0xD6D6D6), accent: .init(hex: 0x00BDFC), ok: .init(hex: 0x00BDFC))
        case .qa: return .init(bg: .init(hex: 0xFCFCFC), ink: .init(hex: 0x111114), sub: .init(hex: 0x6C6C6C), soft: .init(hex: 0xECECEC), accent: .init(hex: 0xFC3F3F), ok: .init(hex: 0x12A06F))
        case .branch: return .init(bg: .init(hex: 0x12100E), ink: .init(hex: 0xF2EFE9), sub: .init(hex: 0x8B857A), soft: .init(hex: 0x211E1A), accent: .init(hex: 0xD8A05A), ok: .init(hex: 0xD8A05A))
        case .glass: return .init(bg: .init(hex: 0xF2F4F6), ink: .init(hex: 0x111111), sub: .init(hex: 0x5A5F66), soft: .init(hex: 0xCFD4D9), accent: .init(hex: 0x111111), ok: .init(hex: 0x12A06F))
        case .qadark, .none: return .init(bg: .init(hex: 0x0D0D10), ink: .init(hex: 0xF6F6F8), sub: .init(hex: 0x8A8A92), soft: .init(hex: 0x1B1B20), accent: .init(hex: 0xFF6B6B), ok: .init(hex: 0x3ECF8E))
        }
    }

    /// The skin, or — inside a themed route — the look's colours (`.play[class*="look--"]` sets `--pk-embed-*`).
    static func resolve(_ name: Name, look: CYThemeLook?) -> NativeGameSkin {
        guard let look else { return named(name) }
        let c = look.colors
        return .init(bg: c.bg, ink: c.ink, sub: c.mute, soft: CYRGB(r: c.ink.r, g: c.ink.g, b: c.ink.b, a: 0.1), accent: c.a, ok: success)
    }

    /// Light skins (estimate, bingo, draw, qa, glass; white / paper-yellow looks) put system controls in light.
    var colorScheme: ColorScheme { bg.relativeLuminance > 0.5 ? .light : .dark }

    /// MP `cy-play-stage skin="…"` per kit (playkit-*/index.wxml). Kits without a stage draw their own field and get
    /// the stage default (`skin-none`) around it, except the light-field kits (countdown #fff, diceroll warm floor,
    /// dailysign paper, album #F4F4F6) which sit on the light qa face.
    static func name(for kind: PlayKitScreenKind, qaLight: Bool = false, d20: Bool = false) -> Name {
        switch kind {
        case .qa, .trueFalse, .imageGuess: return qaLight ? .qa : .qadark
        case .estimate: return .estimate
        case .pricePair: return .guess
        case .hiddenObject: return .hidden
        case .predict: return .predict
        case .bingo: return .bingo
        case .random: return .draw
        case .branch: return .branch
        case .stopwatch: return .glass
        case .diceRoll: return d20 ? .qadark : .qa
        case .countdown, .dailySign: return .qa
        case .sort, .match, .classify, .compare, .barter, .mixer, .typeIn, .note, .profile, .photoCheck, .scan, .blindTaste:
            return .qadark
        default: return .none
        }
    }
}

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

private struct NativeGameSkinKey: EnvironmentKey { static let defaultValue: NativeGameSkin? = nil }

extension EnvironmentValues {
    /// The stage skin in effect (nil outside a game shell). Kits that paint their own parts read ink / sub / soft from it.
    var nativeGameSkin: NativeGameSkin? {
        get { self[NativeGameSkinKey.self] }
        set { self[NativeGameSkinKey.self] = newValue }
    }
}

/// MP `.g-btn`: 56 pt capsule, white fill (`--cy-comp-btn-primary-bg` #F8F8F8 / fg #0A0A0A) with a hairline and soft
/// shadow on every skin; in a route look the accent fill with look-bg text. Disabled: transparent outline in `--sub`.
struct NativeGamePrimaryButtonStyle: ButtonStyle {
    let palette: NativeGameSkin
    let themed: Bool
    let active: Bool

    private var fill: Color { themed ? palette.accent.swiftUIColor : CYRGB(hex: 0xF8F8F8).swiftUIColor }
    private var label: Color { themed ? palette.bg.swiftUIColor : CYRGB(hex: 0x0A0A0A).swiftUIColor }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.heavy))
            .foregroundStyle(active ? label : palette.sub.swiftUIColor)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 20)
            .background { Capsule().fill(active ? fill : Color.clear) }
            .overlay {
                Capsule().strokeBorder(active ? Color.black.opacity(0.10) : palette.sub.swiftUIColor, lineWidth: 1)
            }
            .shadow(color: .black.opacity(active ? 0.14 : 0), radius: 10, y: 4)
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.88 : 1)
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
