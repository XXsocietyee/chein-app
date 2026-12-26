import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// ui-1 play-story, phone A1 (design/ui1-1222 `ui1-play/index.html` · 岔路).
// The station's branch playkit (`branch:choose` → `CHOOSE` with the option id of the server's current step). The
// station page (`L19LiveKitSheet`) already carries this kit through the playkit runtime; this card presents that same
// kit and sends through that same runtime (`L19GamesData.l19ChooseFork`), never a second submit path. The server
// decides where the player goes. Options and texts are the server's only: a step has `title`, `body` and 1–12
// options, an option has `id` and `label` (no picture, no lock; score / effects stay on the server). One submit at a
// time; a retry after an unknown result keeps the original idempotency key (the runtime's frozen pending command); a
// version conflict reads again and lets the player choose again. No promise the server does not make.

/// One option of the server's current step (`id`, `label`), in server order.
public struct L19StoryForkOption: Sendable, Equatable, Identifiable {
    public let id: String
    public let text: String

    public init(id: String, text: String) {
        self.id = id
        self.text = text
    }
}

/// The fork as the card needs it.
public struct L19StoryForkRead: Sendable, Equatable {
    public let stationID: Int
    public let title: String
    public let body: String
    public let options: [L19StoryForkOption]
    /// The branch has ended (terminal step); the station page (base task, other kits) takes over in the same sheet.
    public let ended: Bool
    /// A command from earlier is still unsettled: the card offers only the exact retry.
    public let unsettled: Bool
    /// The station has other playkit parts besides the branch: the card links to the full station page so they stay
    /// reachable while the branch is open.
    public let otherKits: Bool
    /// The option the unsettled command sent (its frozen `CHOOSE` payload), when the read knows it; nil otherwise.
    public let sentOptionID: String?

    public init(stationID: Int, title: String, body: String, options: [L19StoryForkOption], ended: Bool = false, unsettled: Bool = false,
                otherKits: Bool = false, sentOptionID: String? = nil) {
        self.stationID = stationID
        self.title = title
        self.body = body
        self.options = options
        self.ended = ended
        self.unsettled = unsettled
        self.otherKits = otherKits
        self.sentOptionID = sentOptionID
    }
}

/// What one CHOOSE (or its exact retry) came to.
public enum L19StoryForkOutcome: Sendable, Equatable {
    /// The server took the choice; read the play again to see where it leads.
    case moved
    /// The reply was lost: the same command (same key) can only be retried, never re-chosen.
    case unknown
    /// The run moved on (version conflict): read again and let the player choose again.
    case conflict
    /// The server refused; its words, verbatim (may be empty).
    case refused(String)
    /// Nothing was sent (signed out, no write grant, not this build).
    case unavailable

    /// One reading of the playkit runtime after a CHOOSE or its exact retry. A server refusal is shown in the
    /// server's words even when the durable store keeps the command (and its key) for an exact retry.
    public static func settle(sent: Bool, refusal: String?, stale: Bool, unavailable: Bool, unsettled: Bool) -> Self {
        if sent { return .moved }
        if let refusal { return .refused(refusal) }
        if stale { return .conflict }
        if unsettled { return .unknown }
        return unavailable ? .unavailable : .unknown
    }
}

/// How the fork sheet shows a read (pure, so it is testable).
public enum L19StoryForkPresentation: Equatable {
    /// The branch has ended: the station's own page follows (its base task is still open).
    case stationPage
    /// The card. `locked`: an earlier choice is unsettled, so no option can be picked; only the exact retry is offered.
    case card(locked: Bool)

    public static func of(_ read: L19StoryForkRead) -> Self {
        read.ended ? .stationPage : .card(locked: read.unsettled)
    }
}

/// One row of the server's decision log (`PlayRouteState.decisionLog`), as plain data for the run report.
public struct L19StoryDecision: Sendable, Equatable {
    public let fromStationID: Int
    public let toStationID: Int
    /// The server's time text, verbatim; nil when the row has none.
    public let time: String?

    public init(fromStationID: Int, toStationID: Int, time: String?) {
        self.fromStationID = fromStationID
        self.toStationID = toStationID
        self.time = time
    }
}

/// How the fork card goes away. It fades out first (`L19StoryForkCard.leave`); then its presenter takes the cover away.
enum L19StoryForkExit: Equatable {
    /// Close, the escape gesture or a tap on the dark area: nothing is sent, the entry card stays in the story.
    case closed
    /// The branch has ended, or the player asked for 这一站的其他内容: the station's own page follows as a sheet,
    /// once the card has gone.
    case stationPage
}

/// proto play-story.js A1 (`.ps1-shd`, `.ps1-fk`, `.ps1-op`, `.ps1-go`, `.ps1-note`) in numbers.
enum L19StoryForkLayout {
    /// `.ps1-shd`: the story behind, black at 60 %.
    static let dim = 0.6
    /// `.ps1-fk` left / right 18.
    static let side: CGFloat = 18
    /// `.ps1-fk` border-radius 28 (continuous).
    static let corner = CheinRadius.l
    /// `.ps1-fk` padding 12 / 14 / 16.
    static let top: CGFloat = 12
    static let inset: CGFloat = 14
    static let bottom: CGFloat = 16
    /// `.ps1-fk p` padding 14 above and under the server's text.
    static let text: CGFloat = 14
    /// `.ps1-op` gap 10.
    static let optionGap: CGFloat = 10
    /// `.ps1-op button` min-height 52, radius 18, `.on` ring 3, the others at half strength.
    static let optionHeight = CheinSpace.cta
    static let optionCorner: CGFloat = 18
    static let ring: CGFloat = 3
    static let dimmed = 0.5
    /// `.ps1-go` margin-top 14.
    static let button: CGFloat = 14
    /// The card's fade-out before the cover goes (as the invitation card, `L01InviteTiming.close`).
    static let leave = Duration.milliseconds(220)
}

/// Which presentation shows `L19Session.liveStop`, the one source of truth for an open station. The route is decided
/// when the stop opens and kept until it closes, so a read that changes under an open card never swaps it for a
/// sheet: a fork that is not done opens the centred card, every other station its sheet as before. The station's own
/// page asked for from the card (branch ended, 这一站的其他内容) opens as a sheet only after the card's cover has gone,
/// so two presentations are never on screen together and the station page is never lost.
struct L19LiveStopFlow: Equatable {
    enum Route: Equatable {
        /// The fork card (a clear full-screen cover, `l19ForkCover`).
        case card
        /// The station sheet (L19LiveKitSheet or L19LiveStopSheet), as before.
        case sheet
        /// The station's own page (L19LiveKitSheet), after the card.
        case stationPage
    }

    struct Shown: Equatable {
        let id: Int
        var route: Route
        /// The card is on its way out; what follows it.
        var leaving: L19StoryForkExit?
    }

    private(set) var shown: Shown?

    /// A fork that is not done goes to the card; every other station (and a stop with no read) to the sheet.
    static func route(for station: L19PlayStation?) -> Route {
        if let station, station.fork, !station.done { return .card }
        return .sheet
    }

    /// `liveStop` changed: a stop opens when nothing is shown. A change while something is shown takes that
    /// presentation away first (`card` / `sheet` answer nil); the next stop opens in `dismissed`'s caller.
    mutating func opened(_ stop: L19LiveStopRef?, station: L19PlayStation?) {
        guard shown == nil, let stop else { return }
        shown = Shown(id: stop.id, route: Self.route(for: station))
    }

    /// The item of the card's cover.
    func card(_ stop: L19LiveStopRef?) -> L19LiveStopRef? {
        guard let stop, let shown, shown.id == stop.id, shown.route == .card, shown.leaving == nil else { return nil }
        return stop
    }

    /// The item of the station sheet (also the station page after the card).
    func sheet(_ stop: L19LiveStopRef?) -> L19LiveStopRef? {
        guard let stop, let shown, shown.id == stop.id, shown.route != .card else { return nil }
        return stop
    }

    /// The sheet shows the station's own page (it follows the card).
    func showsStationPage(_ stop: L19LiveStopRef) -> Bool {
        shown?.id == stop.id && shown?.route == .stationPage
    }

    /// The card has faded out: its cover goes now; `dismissed` then opens what follows.
    mutating func cardLeaves(_ exit: L19StoryForkExit) {
        guard shown?.route == .card else { return }
        shown?.leaving = exit
    }

    /// The card's cover or the sheet has gone. Returns the id of the stop that ended (its `onDismiss` work runs
    /// once, now), or nil when the station's page follows the card for the same stop.
    mutating func dismissed(_ stop: L19LiveStopRef?) -> Int? {
        guard let current = shown else { return nil }
        if current.route == .card, current.leaving == .stationPage, let stop, stop.id == current.id {
            shown = Shown(id: current.id, route: .stationPage)
            return nil
        }
        shown = nil
        return current.id
    }
}

extension View {
    /// The fork card's presentation, the same way as the invitation card (`l01InviteCover` in L01Frame, which this
    /// module may not import): a clear full-screen cover, so the card's own dim reaches over the status bar. The cover
    /// comes and goes without the system slide (its item changes with animations disabled); the card fades and scales
    /// itself in and out. macOS has no full-screen cover: a sheet there.
    @ViewBuilder
    func l19ForkCover<Item: Identifiable, Cover: View>(item: Binding<Item?>, onDismiss: @escaping () -> Void,
                                                       @ViewBuilder cover: @escaping (Item) -> Cover) -> some View {
        #if os(iOS)
        fullScreenCover(item: item, onDismiss: onDismiss) { value in
            cover(value).presentationBackground(.clear)
        }
        #else
        sheet(item: item, onDismiss: onDismiss) { value in cover(value) }
        #endif
    }
}

/// Changes presentation state without the system's presentation animation.
@MainActor func l19Instantly(_ change: () -> Void) {
    var instant = Transaction()
    instant.disablesAnimations = true
    withTransaction(instant, change)
}

/// The fork as a centred card over the darkened story (proto play-story.js A1 `.ps1-shd` + `.ps1-fk`): Close leading,
/// the step title in the middle, the server's text, the options and 确认选择. Shown through `l19ForkCover`.
struct L19StoryForkCard: View {
    let stationID: Int
    /// CheinHost / previews only (`L19StoryHostPage`): a fixed read instead of the live one; nothing is sent.
    var sample: L19StoryForkRead? = nil
    /// Called once, after the card has faded out: the presenter takes the cover away (and opens the station page).
    let finish: (L19StoryForkExit) -> Void
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var load: CheinLoad<L19StoryForkRead> = .loading
    @State private var pick: String?
    @State private var busy = false
    @State private var note: Note?
    @State private var moved = 0
    @State private var shown = false
    @State private var leaving = false

    enum Note: Equatable {
        case unknown, conflict, refused(String), unavailable
    }

    var body: some View {
        ZStack {
            // `.ps1-shd`: a tap on the dark area closes, only while nothing is being sent. VoiceOver closes through
            // Close and the escape gesture (the card is modal).
            Button { if !busy { leave(.closed) } } label: {
                CheinColor.ground.opacity(shown ? L19StoryForkLayout.dim : 0)
                    .ignoresSafeArea()
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
            // Centred, inside the safe area. Large text or many options: the card keeps its header and its button and
            // its middle scrolls.
            ViewThatFits(in: .vertical) {
                card(scrolls: false)
                card(scrolls: true)
            }
            .padding(.horizontal, L19StoryForkLayout.side)
            .padding(.vertical, L19StoryForkLayout.side)
            .scaleEffect(shown || reduceMotion ? 1 : 0.92)
            .opacity(shown ? 1 : 0)
        }
        .task { await reload() }
        .cheinHaptic(.success, trigger: moved)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.pop) { shown = true }
        }
    }

    /// `.ps1-fk`: the sheet colour, corner 28, padding 12 / 14 / 16; 14 pt to the button.
    private func card(scrolls: Bool) -> some View {
        // At the accessibility sizes a long title would leave the options no room: it scrolls with them.
        let titleScrolls = scrolls && typeSize.isAccessibilitySize
        return VStack(spacing: 0) {
            header(titled: !titleScrolls)
            if scrolls {
                ScrollView {
                    VStack(spacing: 0) {
                        if titleScrolls { titleText }
                        content
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            } else {
                content
            }
            if case .loaded = load {
                footer.padding(.top, L19StoryForkLayout.button)
            }
        }
        .padding(.top, L19StoryForkLayout.top)
        .padding(.horizontal, L19StoryForkLayout.inset)
        .padding(.bottom, L19StoryForkLayout.bottom)
        .background(CheinColor.sheet, in: CheinRadius.continuous(L19StoryForkLayout.corner))
        .shadow(color: CheinColor.ground.opacity(L19StoryForkLayout.dim), radius: 30, y: 24)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { leave(.closed) }
        .accessibilityIdentifier("play.story.fork.card")
    }

    /// `.ps1-fk .hd`: Close leading (44 pt round), the title centred and bold, an empty 44 pt column trailing.
    private func header(titled: Bool) -> some View {
        HStack(spacing: 0) {
            CheinGlassClose { leave(.closed) }
                .accessibilityIdentifier("play.story.fork.close")
            if titled {
                titleText
                Color.clear
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
            } else {
                Spacer(minLength: 0)
            }
        }
    }

    private var titleText: some View {
        L19Text(text: title, style: .body, weight: .bold, align: .center)
            .accessibilityAddTraits(.isHeader)
    }

    private var title: String {
        if case .loaded(let read) = load, !read.title.isEmpty { return read.title }
        return L19StoryForkCopy.fork.text(lang)
    }

    @ViewBuilder private var content: some View {
        switch load {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 160)
        case .empty:
            // The card's state box (proto `stateBox`, as play-story's error state): icon, one short title, one button.
            L19Empty(title: L19StoryForkCopy.unavailable.text(lang), detail: "", actionTitle: L19StoryForkCopy.close.text(lang),
                     icon: "arrow.triangle.branch") { dismiss() }
                .accessibilityIdentifier("play.story.fork.empty")
        case .failed:
            L19Empty(title: L19StoryForkCopy.loadFailed.text(lang), detail: "", actionTitle: L19StoryForkCopy.retryLoad.text(lang),
                     icon: "wifi.exclamationmark") {
                // The spinner stands in at once, so a slow read is not asked for twice.
                load = .loading
                Task { await reload() }
            }
                .accessibilityIdentifier("play.story.fork.failed")
        case .loaded(let read):
            fork(read)
        }
    }

    private var locked: Bool {
        if note == .unknown { return true }
        if case .loaded(let read) = load, case .card(locked: true) = L19StoryForkPresentation.of(read) { return true }
        return false
    }

    /// `.ps1-fk p` (padding 14 / 4) and `.ps1-op` (gap 10).
    private func fork(_ read: L19StoryForkRead) -> some View {
        VStack(alignment: .leading, spacing: L19StoryForkLayout.text) {
            if !read.body.isEmpty {
                L19Text(text: read.body)
                    .padding(.horizontal, 4)
            }
            VStack(spacing: L19StoryForkLayout.optionGap) {
                ForEach(read.options) { option in optionRow(option) }
            }
        }
        .padding(.top, L19StoryForkLayout.text)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let note {
                L19Text(text: text(note), style: .footnote, color: isError(note) ? CheinColor.destructive : CheinColor.textSecondary)
                    .accessibilityIdentifier("play.story.fork.note")
            }
            if busy {
                HStack(spacing: 8) {
                    ProgressView()
                    L19Text(text: L19StoryForkCopy.sending.text(lang), style: .footnote, color: CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            } else if locked {
                CheinButton(L19StoryForkCopy.retry.text(lang), haptic: .light, identifier: "play.story.fork.retry") { retry() }
            } else {
                CheinButton(L19StoryForkCopy.go.text(lang), enabled: pick != nil, haptic: .light, identifier: "play.story.fork.go") { choose() }
            }
            if !busy, case .loaded(let read) = load, read.otherKits {
                // The station's other playkit parts stay reachable while the branch is open.
                Button(L19StoryForkCopy.stationPage.text(lang)) { openStationPage() }
                    .buttonStyle(.plain)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .accessibilityIdentifier("play.story.fork.station")
            }
        }
    }

    /// 这一站的其他内容: the card goes, then the station's page opens as a sheet (`L19LiveStopFlow`).
    private func openStationPage() {
        if model.liveStationPage(stationID) != nil { leave(.stationPage) }
    }

    /// A full-width text row: the label on as many lines as it needs, at least 52 pt, white ring when selected.
    private func optionRow(_ option: L19StoryForkOption) -> some View {
        let selected = pick == option.id
        return Button {
            guard !busy, !locked else { return }
            if reduceMotion { pick = option.id } else { withAnimation(.easeOut(duration: 0.2)) { pick = option.id } }
        } label: {
            L19Text(text: option.text, style: .body, weight: .semibold)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, minHeight: L19StoryForkLayout.optionHeight, alignment: .leading)
                .background(CheinColor.raised, in: CheinRadius.continuous(L19StoryForkLayout.optionCorner))
                .overlay(CheinRadius.continuous(L19StoryForkLayout.optionCorner)
                    .strokeBorder(CheinColor.textPrimary, lineWidth: selected ? L19StoryForkLayout.ring : 0))
                .opacity(pick != nil && !selected ? L19StoryForkLayout.dimmed : 1)
        }
        .buttonStyle(.plain)
        .disabled(busy || locked)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .cheinHaptic(.selection, trigger: selected)
        .accessibilityIdentifier("play.story.fork.option")
    }

    /// Closing without choosing leaves the fork open; the live page shows its entry card.
    private func dismiss() { leave(.closed) }

    /// The card fades (and, without Reduce Motion, shrinks) out, then its presenter takes the cover away. Once only.
    private func leave(_ exit: L19StoryForkExit) {
        guard !leaving else { return }
        leaving = true
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : CheinMotion.glass) { shown = false }
        Task { @MainActor in
            try? await Task.sleep(for: L19StoryForkLayout.leave)
            finish(exit)
        }
    }

    private func reload() async {
        if let sample {
            if let only = Self.preselected(sample) { pick = only }
            load = .loaded(sample)
            return
        }
        guard let data = CheinData.resolve(L19GamesData.self), let scope = model.livePlay?.scope else { load = .empty; return }
        let next = await data.l19StoryFork(scope: scope, stationID: stationID)
        if case .loaded(let read) = next {
            switch L19StoryForkPresentation.of(read) {
            case .stationPage:
                // The branch ended: the card goes and the station's page (base task) follows as a sheet.
                leave(model.liveStationPage(stationID) != nil ? .stationPage : .closed)
                return
            case .card(locked: true):
                // An earlier choice is unsettled: show why, keep the options locked, offer only the exact retry. The
                // option that command sent shows selected when the read knows it; otherwise none is.
                if note == nil { note = .unknown }
                pick = Self.preselected(read)
            case .card(locked: false):
                if let pick, !read.options.contains(where: { $0.id == pick }) { self.pick = nil }
                // One option is already selected: the player only taps 确认选择 (as the mini-program).
                if let only = Self.preselected(read) { pick = only }
            }
        }
        load = next
    }

    /// The option shown selected when the card opens. Unsettled: the one the earlier command sent, if the read knows
    /// it and it is still among the options (never a guess). Otherwise a single option is selected for the player.
    static func preselected(_ read: L19StoryForkRead) -> String? {
        if read.unsettled {
            guard let sent = read.sentOptionID, read.options.contains(where: { $0.id == sent }) else { return nil }
            return sent
        }
        return read.options.count == 1 ? read.options[0].id : nil
    }

    private func choose() {
        guard let pick, !busy, let data = CheinData.resolve(L19GamesData.self), let scope = model.livePlay?.scope else { return }
        busy = true
        note = nil
        Task {
            await settle(await data.l19ChooseFork(scope: scope, stationID: stationID, optionID: pick))
        }
    }

    private func retry() {
        guard !busy, let data = CheinData.resolve(L19GamesData.self), let scope = model.livePlay?.scope else { return }
        busy = true
        note = nil
        Task {
            await settle(await data.l19RetryFork(scope: scope, stationID: stationID))
        }
    }

    /// The card stays busy until the read that follows is in: the old step's options must never answer the next step.
    private func settle(_ outcome: L19StoryForkOutcome) async {
        switch outcome {
        case .moved:
            // Read again: a choice that ended the branch hands over to the station page (base task); a branch that
            // goes on shows its next step. Never a closed card with nothing to do.
            moved += 1
            pick = nil
            await reload()
        case .unknown:
            note = .unknown
        case .conflict:
            note = .conflict
            pick = nil
            await reload()
        case .refused(let message):
            await reload()
            note = .refused(message)
        case .unavailable:
            note = .unavailable
        }
        guard !leaving else { return }
        busy = false
        if let note { AccessibilityNotification.Announcement(text(note)).post() }
    }

    private func text(_ note: Note) -> String {
        switch note {
        case .unknown: return L19StoryForkCopy.unknown.text(lang)
        case .conflict: return L19StoryForkCopy.conflict.text(lang)
        case .refused(let message): return Self.refusal(message, locked: locked, lang: lang)
        case .unavailable: return L19StoryForkCopy.unavailable.text(lang)
        }
    }

    /// The server's sentence on a Chinese page; the app's own line on an English page or without a sentence. While the
    /// refused command is kept, only 重试 is offered, so the line does not ask for another choice.
    static func refusal(_ message: String, locked: Bool, lang: CheinLang) -> String {
        if lang != .en, !message.isEmpty { return message }
        return (locked ? L19StoryForkCopy.refusedLocked : L19StoryForkCopy.refused).text(lang)
    }

    private func isError(_ note: Note) -> Bool {
        switch note {
        case .unknown, .refused: return true
        case .conflict, .unavailable: return false
        }
    }
}

/// The entry card a fork leaves in the story after Close without a choice (phone A1 table · 先不选).
struct L19StoryForkEntry: View {
    let station: L19PlayStation
    let open: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    L19Text(text: Self.title(station.name, lang: lang), style: .body, weight: .semibold)
                    L19Text(text: L19StoryForkCopy.entryHint.text(lang), style: .footnote, color: CheinColor.textSecondary)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(18))
        }
        .buttonStyle(L19Press())
        .accessibilityIdentifier("play.story.fork.entry")
    }

    /// 岔路 · the stop's name; only 岔路 when the server sends no name.
    static func title(_ name: String, lang: CheinLang) -> String {
        let fork = L19StoryForkCopy.fork.text(lang)
        return name.isEmpty ? fork : "\(fork) · \(name)"
    }
}

enum L19StoryForkCopy {
    static let fork = CheinCopy(zh: "岔路", en: "Fork")
    static let go = CheinCopy(zh: "确认选择", en: "Confirm choice")
    static let notNow = CheinCopy(zh: "稍后选择", en: "Not now")
    static let sending = CheinCopy(zh: "正在提交", en: "Sending")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let unknown = CheinCopy(zh: "结果待确认，重试不会重复选择。", en: "Not confirmed yet. Trying again won’t choose twice.")
    static let conflict = CheinCopy(zh: "故事已更新，请重新选择", en: "The story was updated. Choose again.")
    static let refused = CheinCopy(zh: "选择未成功，请重新选择", en: "Your choice didn’t go through. Choose again.")
    static let refusedLocked = CheinCopy(zh: "选择未成功，请重试", en: "Your choice didn’t go through. Try again.")
    static let unavailable = CheinCopy(zh: "暂时无法选择", en: "Choices aren’t available right now")
    static let loadFailed = CheinCopy(zh: "岔路加载失败", en: "Couldn’t load the fork")
    static let retryLoad = CheinCopy(zh: "重试", en: "Retry")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let entryHint = CheinCopy(zh: "待选择", en: "Choose to continue")
    static let stationPage = CheinCopy(zh: "这一站的其他内容", en: "More at this stop")
}

// MARK: - CheinHost pages (play-story, play-chapter)

/// `--page play-story --state fork|chapter` and `--page play-chapter`: the fork card and the chapter page (with its
/// narration bar) on the design's sample (theme 一猫三主). Samples exist only in a Debug build and only where
/// `CheinData.samplesAllowed` (CheinHost, previews); everywhere else these ids show 链接已失效.
struct L19StoryHostPage: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    /// The sample fork card (play-story@fork); opened once the chapter page is on screen.
    @State private var forkShown: L19LiveStopRef?

    static let ids: Set<String> = ["play-story", "play-chapter"]

    var body: some View {
        #if DEBUG
        if CheinData.samplesAllowed {
            // native-ok: review page only; the chapter's own Close is its way out, as in the app's cover.
            sample.cheinHidesSystemBack()
        } else {
            unavailable
        }
        #else
        unavailable
        #endif
    }

    private var unavailable: some View {
        L19Empty(title: L19Copy.linkExpired.text(lang), detail: "", actionTitle: L19Copy.back.text(lang), icon: "link") {
            model.back(quietly: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    #if DEBUG
    @ViewBuilder private var sample: some View {
        if model.pageID == "play-story", model.state.hasPrefix("fork") {
            // proto `.ps1-bg` + `.ps1-shd`: the story behind the fork. The card draws the 60 % shade itself, over the
            // chapter page with the chapter sample (as the live run, where the card opens over the story).
            L19ChapterPage(chapter: L19StorySamples.chapter, samplePicture: L19StorySamples.chapterPicture)
                .environmentObject(model)
                .onAppear { l19Instantly { forkShown = L19LiveStopRef(id: L19StorySamples.fork.stationID) } }
                .l19ForkCover(item: $forkShown, onDismiss: {}) { ref in
                    L19StoryForkCard(stationID: ref.id,
                                     sample: model.state == "fork-one" ? L19StorySamples.forkOne : L19StorySamples.fork) { _ in
                        l19Instantly { forkShown = nil }
                    }
                    .environmentObject(model)
                }
        } else {
            L19ChapterPage(chapter: model.state == "no-audio" || model.state == "chapter-no-audio"
                           ? L19StorySamples.chapterNoAudio : L19StorySamples.chapter,
                           samplePicture: L19StorySamples.chapterPicture)
                .environmentObject(model)
        }
    }
    #endif
}

#if DEBUG
/// The design's sample fork and chapter (proto ui1-play/play-story.js, theme 一猫三主). Debug only, never app data.
enum L19StorySamples {
    static let fork = L19StoryForkRead(
        stationID: 1, title: "弄堂口的岔路",
        body: "猫在弄堂口停了一下。左边有人在树下喂它，右边那扇窗里，还有另一只在等。",
        options: [L19StoryForkOption(id: "opt-feeder", text: "跟着喂猫的人"), L19StoryForkOption(id: "opt-window", text: "去窗边看看")]
    )
    static let forkOne = L19StoryForkRead(stationID: fork.stationID, title: fork.title, body: fork.body, options: Array(fork.options.prefix(1)))
    private static let text = """
    每天下午三点，有人提着一只小碗，坐到这棵梧桐树下。
    黑猫先到，后面还跟着两只。它们不急，等碗放稳了才过来。
    碗换过好几只，坐的位置一直没变。
    """
    /// The cover the sample shows: a lane picture already in CheinAssets (the sample has no picture URL that loads).
    static let chapterPicture = "shanghai-slice.jpg"
    /// The design's recording is 2:40 long (proto `CH.dur` 160); its URL never loads, so the length comes with it.
    static let chapter = L19PlayChapter(
        id: 2, number: 2, title: "树下喂猫的人", text: text, pictureURL: nil,
        narration: L19ChapterNarration(id: 2, title: "树下喂猫的人", rawURL: "https://example.invalid/chapter/2.m4a", seconds: 160),
        open: true
    )
    static let chapterNoAudio = L19PlayChapter(
        id: 2, number: 2, title: "树下喂猫的人", text: text, pictureURL: nil, narration: nil, open: true
    )
}
#endif
