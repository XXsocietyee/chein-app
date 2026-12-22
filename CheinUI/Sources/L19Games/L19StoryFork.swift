import CheinDesign
import CheinRoute
import SwiftUI

// ui-1 play-story, phone A1 (design/ui1-1222 `ui1-play/index.html` · 岔路).
// The station's branch playkit (`branch:choose` → `CHOOSE` with the option id of the server's current step). The
// station page (`L19LiveKitSheet`) already carries this kit through the playkit runtime; this card presents that same
// kit and sends through that same runtime (`L19GamesData.l19ChooseFork`), never a second submit path. The server
// decides where the player goes. Options, texts, pictures and lock reasons are the server's only. One submit at a
// time; a retry after an unknown result keeps the original idempotency key (the runtime's frozen pending command); a
// version conflict reads again and lets the player choose again. No promise the server does not make.

/// One option of the server's current step.
public struct L19StoryForkOption: Sendable, Equatable, Identifiable {
    public let id: String
    public let text: String
    /// The server's picture; nil draws a text card.
    public let imageURL: URL?
    /// The server's reason when this option cannot be taken; nil when it can.
    public let lockReason: String?

    public init(id: String, text: String, imageURL: URL? = nil, lockReason: String? = nil) {
        self.id = id
        self.text = text
        self.imageURL = imageURL
        self.lockReason = lockReason
    }
}

/// The fork as the card needs it.
public struct L19StoryForkRead: Sendable, Equatable {
    public let stationID: Int
    public let title: String
    public let body: String
    public let options: [L19StoryForkOption]
    /// The branch has ended (terminal step); the card closes and the station shows as the server says.
    public let ended: Bool
    /// A command from earlier is still unsettled: the card offers only the exact retry.
    public let unsettled: Bool

    public init(stationID: Int, title: String, body: String, options: [L19StoryForkOption], ended: Bool = false, unsettled: Bool = false) {
        self.stationID = stationID
        self.title = title
        self.body = body
        self.options = options
        self.ended = ended
        self.unsettled = unsettled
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

/// The fork as a system sheet: Close leading, the step title in the middle, the server's text, the options and 走这边.
struct L19StoryForkSheet: View {
    let stationID: Int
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

    private var card: some View {
        CheinNavigationRoot {
            ScrollView {
                content
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
            }
            .background(CheinColor.sheet)
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { close }
            }
        }
        .cheinOwnsNavigation()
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
            ContentUnavailableView(L19StoryForkCopy.unavailable.text(lang), systemImage: "arrow.triangle.branch")
        case .failed:
            ContentUnavailableView {
                Label(L19StoryForkCopy.loadFailed.text(lang), systemImage: "wifi.exclamationmark")
            } actions: {
                Button(L19StoryForkCopy.retryLoad.text(lang)) { Task { await reload() } }
                    .frame(minHeight: CheinHit.minimum)
            }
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
        VStack(alignment: .leading, spacing: 14) {
            if !read.body.isEmpty {
                L19Text(text: read.body)
            }
            options(read)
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
        }
    }

    /// Two options side by side when there is room, stacked at accessibility sizes (ViewThatFits).
    private func options(_ read: L19StoryForkRead) -> some View {
        let pictures = read.options.contains { $0.imageURL != nil }
        let cards = ForEach(read.options) { option in optionCard(option, pictures: pictures, picked: pick != nil) }
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 10) { cards }
            VStack(spacing: 10) { cards }
        }
    }

    private func optionCard(_ option: L19StoryForkOption, pictures: Bool, picked: Bool) -> some View {
        let selected = pick == option.id
        let locked = option.lockReason != nil
        return Button {
            guard !locked, !busy, !self.locked else { return }
            if reduceMotion { pick = option.id } else { withAnimation(.easeOut(duration: 0.2)) { pick = option.id } }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                if pictures {
                    AsyncImage(url: option.imageURL) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            CheinColor.strong
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 128)
                    .clipped()
                    .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    L19Text(text: option.text, style: .body, weight: .semibold)
                    if let reason = option.lockReason {
                        L19Text(text: reason, style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .topLeading)
            .background(CheinColor.raised, in: CheinRadius.continuous(18))
            .clipShape(CheinRadius.continuous(18))
            .overlay(CheinRadius.continuous(18).strokeBorder(CheinColor.textPrimary, lineWidth: selected ? 3 : 0))
            .opacity(locked || (self.locked && !selected) ? 0.45 : (picked && !selected ? 0.5 : 1))
        }
        .buttonStyle(.plain)
        .disabled(locked || busy || self.locked)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(option.lockReason ?? "")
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
        guard let data = CheinData.resolve(L19GamesData.self), let scope = model.livePlay?.scope else { load = .empty; return }
        let next = await data.l19StoryFork(scope: scope, stationID: stationID)
        if case .loaded(let read) = next {
            switch L19StoryForkPresentation.of(read) {
            case .stationPage:
                if let page = model.liveStationPage(stationID) { stationPage = page } else { dismiss() }
                return
            case .card(locked: true):
                // An earlier choice is unsettled: show why, keep the options locked, offer only the exact retry.
                if note == nil { note = .unknown }
            case .card(locked: false):
                if let pick, !read.options.contains(where: { $0.id == pick && $0.lockReason == nil }) { self.pick = nil }
            }
        }
        load = next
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
            moved += 1
            dismiss()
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
    static let go = CheinCopy(zh: "走这边", en: "Go this way")
    static let notNow = CheinCopy(zh: "先不选", en: "Not now")
    static let sending = CheinCopy(zh: "正在提交", en: "Sending")
    static let retry = CheinCopy(zh: "再试一次", en: "Try again")
    static let unknown = CheinCopy(zh: "没收到结果。再试一次只会重发刚才的选择。", en: "No answer yet. Trying again resends the same choice.")
    static let conflict = CheinCopy(zh: "故事刚更新过，请再选一次", en: "The story just changed. Please choose again.")
    static let refused = CheinCopy(zh: "这次没选上，请再选一次", en: "That choice didn’t go through. Please choose again.")
    static let unavailable = CheinCopy(zh: "现在不能在这里选", en: "You can’t choose here right now")
    static let loadFailed = CheinCopy(zh: "岔路没有读到", en: "Couldn’t load the fork")
    static let retryLoad = CheinCopy(zh: "重试", en: "Retry")
    static let entryHint = CheinCopy(zh: "还没选，点开继续", en: "Not chosen yet. Tap to continue.")
}
