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

/// The fork as a system sheet: Close leading, the step title in the middle, the server's text, the options and 确认选择.
struct L19StoryForkSheet: View {
    let stationID: Int
    /// CheinHost / previews only (`L19StoryHostPage`): a fixed read instead of the live one; nothing is sent.
    var sample: L19StoryForkRead? = nil
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var load: CheinLoad<L19StoryForkRead> = .loading
    @State private var pick: String?
    @State private var busy = false
    @State private var note: Note?
    @State private var moved = 0
    @State private var stationPage: AnyView?

    enum Note: Equatable {
        case unknown, conflict, refused(String), unavailable
    }

    var body: some View {
        if let stationPage {
            // The branch ended; the station's page (base task) takes over in this same sheet.
            L19LiveKitSheet(page: stationPage)
        } else {
            card
        }
    }

    /// proto play-story.js `.ps1` A1: the title is a normal centred title in the bar (`CheinSheetRoot`, inline), and
    /// the sheet is as tall as its text, options and button (`cheinSheetBody` + `cheinPresentation(.medium)`): 16 pt
    /// from the text to the options, 10 pt between options, 14 pt to the button, 16 pt under it. Twelve options or
    /// large text outgrow the sheet: it then opens large and scrolls, the button last.
    private var card: some View {
        CheinSheetRoot {
            VStack(alignment: .leading, spacing: 14) {
                content
                if case .loaded = load { footer }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
            .cheinSheetBody()
            .background(CheinColor.sheet.ignoresSafeArea())
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { close }
            }
        }
        .cheinPresentation(.medium)
        .task { await reload() }
        .sensoryFeedback(.success, trigger: moved)
    }

    private var title: String {
        if case .loaded(let read) = load { return read.title }
        return L19StoryForkCopy.fork.text(lang)
    }

    @ViewBuilder private var content: some View {
        switch load {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 160)
        case .empty:
            // The sheet's state box (proto `stateBox`, as play-story's error state): icon, one short title, one button.
            L19Empty(title: L19StoryForkCopy.unavailable.text(lang), detail: "", actionTitle: L19StoryForkCopy.close.text(lang),
                     icon: "arrow.triangle.branch") { dismiss() }
                .accessibilityIdentifier("play.story.fork.empty")
        case .failed:
            L19Empty(title: L19StoryForkCopy.loadFailed.text(lang), detail: "", actionTitle: L19StoryForkCopy.retryLoad.text(lang),
                     icon: "wifi.exclamationmark") { Task { await reload() } }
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

    private func fork(_ read: L19StoryForkRead) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if !read.body.isEmpty {
                L19Text(text: read.body)
            }
            VStack(spacing: 10) {
                ForEach(read.options) { option in optionRow(option) }
            }
        }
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

    private func openStationPage() {
        if let page = model.liveStationPage(stationID) { stationPage = page }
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
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .background(CheinColor.raised, in: CheinRadius.continuous(18))
                .overlay(CheinRadius.continuous(18).strokeBorder(CheinColor.textPrimary, lineWidth: selected ? 3 : 0))
                .opacity(pick != nil && !selected ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(busy || locked)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityIdentifier("play.story.fork.option")
    }

    @ViewBuilder private var close: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close) { dismiss() }
        } else {
            Button(L19StoryForkCopy.notNow.text(lang)) { dismiss() }
        }
    }

    /// Closing without choosing leaves the fork open; the live page shows its entry card.
    private func dismiss() { model.liveStop = nil }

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
                if let page = model.liveStationPage(stationID) { stationPage = page } else { dismiss() }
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
            settle(await data.l19ChooseFork(scope: scope, stationID: stationID, optionID: pick))
        }
    }

    private func retry() {
        guard !busy, let data = CheinData.resolve(L19GamesData.self), let scope = model.livePlay?.scope else { return }
        busy = true
        note = nil
        Task {
            settle(await data.l19RetryFork(scope: scope, stationID: stationID))
        }
    }

    private func settle(_ outcome: L19StoryForkOutcome) {
        busy = false
        switch outcome {
        case .moved:
            // Read again: a choice that ended the branch opens the station page (base task) in this sheet; a branch
            // that goes on shows its next step. Never a closed sheet with nothing to do.
            moved += 1
            pick = nil
            Task { await reload() }
        case .unknown:
            note = .unknown
        case .conflict:
            note = .conflict
            pick = nil
            Task { await reload() }
        case .refused(let message):
            note = .refused(message)
            Task { await reload() }
        case .unavailable:
            note = .unavailable
        }
    }

    private func text(_ note: Note) -> String {
        switch note {
        case .unknown: return L19StoryForkCopy.unknown.text(lang)
        case .conflict: return L19StoryForkCopy.conflict.text(lang)
        case .refused(let message): return message.isEmpty ? L19StoryForkCopy.refused.text(lang) : message
        case .unavailable: return L19StoryForkCopy.unavailable.text(lang)
        }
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
                    L19Text(text: "\(L19StoryForkCopy.fork.text(lang)) · \(station.name)", style: .body, weight: .semibold)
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
    static let unavailable = CheinCopy(zh: "暂时无法选择", en: "Choices aren’t available right now")
    static let loadFailed = CheinCopy(zh: "岔路加载失败", en: "Couldn’t load the fork")
    static let retryLoad = CheinCopy(zh: "重试", en: "Retry")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let entryHint = CheinCopy(zh: "待选择", en: "Choose to continue")
    static let stationPage = CheinCopy(zh: "这一站的其他内容", en: "More at this stop")
}

// MARK: - CheinHost pages (play-story, play-chapter)

/// `--page play-story --state fork|chapter` and `--page play-chapter`: the fork sheet and the chapter page (with its
/// narration bar) on the design's sample (theme 一猫三主). Samples exist only in a Debug build and only where
/// `CheinData.samplesAllowed` (CheinHost, previews); everywhere else these ids show 链接已失效.
struct L19StoryHostPage: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var forkShown = true

    static let ids: Set<String> = ["play-story", "play-chapter"]

    var body: some View {
        #if DEBUG
        if CheinData.samplesAllowed {
            sample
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
            // proto `.ps1-bg` + `.ps1-shd`: the story's photo, shaded, behind the fork. The app shows the story page
            // there; the sample uses the chapter sample's picture (CheinAssets), never a black ground.
            ZStack {
                CheinColor.ground
                CheinPicture(L19StorySamples.chapterPicture)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .accessibilityHidden(true)
                CheinColor.ground.opacity(0.6)
            }
            .ignoresSafeArea()
            .sheet(isPresented: $forkShown) {
                L19StoryForkSheet(stationID: L19StorySamples.fork.stationID,
                                  sample: model.state == "fork-one" ? L19StorySamples.forkOne : L19StorySamples.fork)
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
