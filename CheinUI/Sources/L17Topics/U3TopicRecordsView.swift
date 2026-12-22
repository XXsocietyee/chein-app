import SwiftUI
import CheinDesign
import CheinRoute

// u3 · 12-22 topic-records (走过的记录) — phone 1 of handoff/u3b/topic-records.html. Pushed from the theme page's
// 我走过 N 次 row with param `id` (the theme: lane id `live-12`, or `12`). Each run is named by the ending it reached.
// States: normal, many (paging), only-unfinished, empty, loading, error, more-error, signed-out, offline,
// plus unavailable (release without a provider).

// MARK: - Theme of the page

/// The theme the runs belong to: server id, name and picture, from the lane's live cache (the theme page read them).
struct U3TopicRecordsTheme: Equatable {
    let laneID: String?
    let serverID: Int
    let title: CheinCopy
    let picture: String?

    @MainActor init(params: [String: String]) {
        let raw = params["id"] ?? params["topic"] ?? params["topicId"]
        let lane = raw.map { Int($0) != nil ? "live-\($0)" : $0 }
        laneID = lane
        if let lane, let id = L17Live.serverID(lane) {
            serverID = id
            let name = L17LiveCache.topics[lane]?.title.zh ?? params["title"] ?? ""
            title = L17LiveCache.topics[lane]?.title ?? L17Copy(name, name)
            picture = L17LiveCache.covers[lane]
            return
        }
        #if DEBUG
        if CheinData.samplesAllowed {
            serverID = U3TopicRecordsSamples.topicID
            if let lane, L17Data.topics.contains(where: { $0.id == lane }) {
                let topic = L17Data.topic(lane)
                title = topic.title
                picture = topic.cover
            } else {
                title = U3TopicRecordsSamples.themeTitle
                picture = U3TopicRecordsSamples.themePicture
            }
            return
        }
        #endif
        serverID = 0
        title = L17Copy("", "")
        picture = nil
    }
}

/// A run opened from the list (the zoom source id is the session id).
struct U3TopicRecordsOpen: Hashable, Identifiable {
    let sessionID: Int
    let title: String?
    /// The run ended without success (本局结束 when the card has no title).
    var ended = false
    var id: Int { sessionID }
}

/// The game page a run opens (continue, or after a replay).
struct U3TopicRecordsPlay: Hashable, Identifiable {
    let id = UUID()
    let page: AnyView
    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension U3TopicRecordsStore {
    /// The page's store for a review state: live data, or (DEBUG, no live session) the drawing's runs.
    static func make(state: String, topicID: Int) -> U3TopicRecordsStore {
        let source = U3TopicRecordsSource.resolve(state: state)
        if case .live = source { return U3TopicRecordsStore(topicID: topicID, source: source) }
        #if DEBUG
        let store = U3TopicRecordsStore(topicID: topicID, source: source, frozen: state == "loading")
        switch state {
        case "error": store.preset(.failed)
        case "signed-out": store.preset(.signedOut)
        case "offline": store.preset(.loaded, offline: true, list: U3TopicRecordsSamples.loaded(U3TopicRecordsSamples.drawn))
        case "more-error": store.preset(.loaded, moreFailed: true, list: U3TopicRecordsSamples.loaded(U3TopicRecordsSamples.many))
        default: break
        }
        return store
        #else
        return U3TopicRecordsStore(topicID: topicID, source: source)
        #endif
    }
}

// MARK: - Page

struct U3TopicRecordsView: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @StateObject private var store: U3TopicRecordsStore
    @State private var opened: U3TopicRecordsOpen?
    @State private var playing: U3TopicRecordsPlay?
    @State private var titleShown = false
    /// A game was opened from here (接着走, or 再走一次 on a record): read the runs again on the way back.
    @State private var needsRefresh = false
    @Environment(\.cheinMe) private var me
    @Namespace private var zoom
    private let theme: U3TopicRecordsTheme

    init(session: Binding<L17Session>) {
        _session = session
        let theme = U3TopicRecordsTheme(params: session.wrappedValue.params)
        self.theme = theme
        _store = StateObject(wrappedValue: U3TopicRecordsStore.make(state: session.wrappedValue.pageState, topicID: theme.serverID))
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: U3TopicRecordsMetrics.cardGap) {
                U3TopicRecordsHero(picture: theme.picture, height: U3TopicRecordsMetrics.listHero) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(theme.title.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                        if store.phase == .loaded {
                            Text(store.list.countText(english: lang == .en))
                                .font(.chein(.largeTitle, weight: .heavy))
                                .foregroundStyle(CheinColor.textPrimary)
                                .contentTransition(.numericText())
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .modifier(U3TopicRecordsTitleTracker(shown: $titleShown, threshold: U3TopicRecordsMetrics.listHero - CheinSpace.rowHeight))
        .ignoresSafeArea(edges: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .refreshable { await store.refresh() }
        .navigationTitle(titleShown ? theme.title.text(lang) : "")
        .l17InlineTitle()
        .l17NavEdge(titleShown)
        .l17HidesTabBar()
        .task { await store.start() }
        .navigationDestination(item: $opened) { open in
            U3TopicRecordsRecordView(theme: theme, sessionID: open.sessionID, titleHint: open.title, ended: open.ended, state: "normal",
                                     session: $session, onReplay: { needsRefresh = true })
                .modifier(U3TopicRecordsZoomDestination(id: open.sessionID, namespace: zoom))
        }
        .navigationDestination(item: $playing) { play in play.page }
        // Back from the game or from a record that started a replay: the open run may be finished, a new one may exist.
        .onChange(of: playing == nil) { _, back in if back { refreshIfNeeded() } }
        .onChange(of: opened == nil) { _, back in if back { refreshIfNeeded() } }
        .onAppear { refreshIfNeeded() }
        // Signed in on the login page, signed out, or another account: drop what is shown and read again.
        // Only the name: the shell drops and reloads `avatarData` each time the app comes back to the front.
        .onChange(of: me?.nickname) { _, _ in Task { await store.reload() } }
        .animation(CheinMotion.push, value: store.list)
        .animation(CheinMotion.glass, value: store.phase)
    }

    // MARK: States

    @ViewBuilder
    private var content: some View {
        switch store.phase {
        case .loading:
            U3TopicRecordsSkeleton()
        case .failed:
            ContentUnavailableView {
                Label(text(store.offline ? L17Copy("没有网络连接", "No internet connection") : L17Copy("没加载出来", "Couldn't load")),
                      systemImage: store.offline ? "wifi.slash" : "exclamationmark.triangle")
            } actions: {
                Button(text(L17Copy("重试", "Try again"))) { Task { await store.retry() } }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        case .signedOut:
            ContentUnavailableView {
                Label(text(L17Copy("登录后看你走过的记录", "Sign in to see your runs")), systemImage: "person.crop.circle")
            } actions: {
                Button(text(L17Copy("登录", "Sign in"))) { session.go(CheinLink.to("login")) }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        case .empty:
            ContentUnavailableView {
                Label(text(L17Copy("还没有走过", "No runs yet")), systemImage: "clock")
            } actions: {
                // The theme page is this page's parent, so going back opens it.
                Button(text(L17Copy("去看看这个主题", "See this theme"))) { session.back() }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        case .unavailable:
            ContentUnavailableView(text(L17Copy("这里暂时看不了", "This isn't available")), systemImage: "clock")
        case .loaded:
            if store.offline {
                Label(text(L17Copy("没有网络连接 · 这是上次加载的记录", "Offline · showing what was loaded last")), systemImage: "wifi.slash")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, U3TopicRecordsMetrics.textSide)
            }
            ForEach(store.list.runs) { run in
                card(run)
                    .onAppear { store.loadMoreIfNeeded(at: run.sessionID) }
            }
            footer
        }
    }

    @ViewBuilder
    private func card(_ run: U3TopicRecordsRun) -> some View {
        if run.isUnfinished {
            Button { play(run) } label: {
                U3TopicRecordsOpenCard(run: run)
            }
            .buttonStyle(.cheinCard)
            .accessibilityHint(text(L17Copy("回到游戏", "Back into the game")))
            .padding(.horizontal, CheinSpace.side)
        } else {
            Button { opened = U3TopicRecordsOpen(sessionID: run.sessionID, title: run.endingTitle, ended: run.outcome == .ended) } label: {
                U3TopicRecordsRunCard(run: run)
            }
            .buttonStyle(.cheinCard)
            .modifier(U3TopicRecordsZoomSource(id: run.sessionID, namespace: zoom))
            .contextMenu {
                Button { opened = U3TopicRecordsOpen(sessionID: run.sessionID, title: run.endingTitle, ended: run.outcome == .ended) } label: {
                    Label(text(L17Copy("打开这一次", "Open this run")), systemImage: "doc.text")
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if store.loadingMore {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .accessibilityLabel(text(L17Copy("正在加载", "Loading")))
        } else if store.moreFailed && !store.offline {
            Button { Task { await store.loadMore() } } label: {
                Text(text(L17Copy("更早的没加载出来 · 重试", "Older runs didn't load · Try again")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.cheinRow)
        }
    }

    /// 接着走: the app's game page for this theme when the provider has one, else the play route.
    private func play(_ run: U3TopicRecordsRun) {
        needsRefresh = true
        if let page = store.source.playPage(topicID: theme.serverID) {
            playing = U3TopicRecordsPlay(page: page)
        } else {
            session.go(CheinLink.to("play-session"), params: ["topic": String(theme.serverID), "session": String(run.sessionID)])
        }
    }

    private func refreshIfNeeded() {
        guard needsRefresh, playing == nil, opened == nil else { return }
        needsRefresh = false
        Task { await store.refresh() }
    }

    private func text(_ copy: CheinCopy) -> String { copy.text(lang) }
}

// MARK: - Pieces shared by both pages

enum U3TopicRecordsMetrics {
    /// Picture heights of the two phones (280 / 300 pt). Pictures, not text: they do not scale.
    static let listHero: CGFloat = 280
    static let recordHero: CGFloat = 300
    /// The drawing's 20 pt text margin (ending, numbers) and 18 pt card / header text inset.
    static let textSide: CGFloat = 20
    static let cardInset: CGFloat = 18
    static let cardGap: CGFloat = 10
    static var cardShape: RoundedRectangle { RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous) }
}

/// The theme picture fading into the page ground, with text on its lower edge. It grows with its text (AX sizes).
struct U3TopicRecordsHero<Overlay: View>: View {
    let picture: String?
    let height: CGFloat
    @ViewBuilder var overlay: () -> Overlay

    var body: some View {
        overlay()
            .padding(.horizontal, U3TopicRecordsMetrics.cardInset)
            .padding(.bottom, CheinRadius.xs)
            .padding(.top, height / 2)
            .frame(maxWidth: .infinity, minHeight: height, alignment: .bottomLeading)
            .background {
                L17TdArt(symbol: "book.pages", picture: picture)
                    .overlay {
                        LinearGradient(stops: [
                            .init(color: CheinColor.ground.opacity(0.45), location: 0),
                            .init(color: CheinColor.ground.opacity(0), location: 0.35),
                            .init(color: CheinColor.ground, location: 0.98),
                        ], startPoint: .top, endPoint: .bottom)
                    }
            }
            .clipped()
    }
}

/// The open run: the one white card (scene · 还没走完, 接着走, play button).
struct U3TopicRecordsOpenCard: View {
    let run: U3TopicRecordsRun
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .title3) private var button: CGFloat = 40

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: 3) {
                Text(meta)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.primaryText.opacity(0.62))
                Text(L17Copy("接着走", "Continue").text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "play.fill")
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.primaryFill)
                .frame(width: max(button, CheinHit.minimum - 4), height: max(button, CheinHit.minimum - 4))
                .background(CheinColor.primaryText, in: Circle())
                .accessibilityHidden(true)
        }
        .padding(.vertical, CheinSpace.side)
        .padding(.leading, U3TopicRecordsMetrics.cardInset)
        .padding(.trailing, CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.primaryFill, in: U3TopicRecordsMetrics.cardShape)
        .contentShape(U3TopicRecordsMetrics.cardShape)
        .accessibilityElement(children: .combine)
    }

    private var meta: String {
        let open = L17Copy("还没走完", "not finished").text(lang)
        guard let scene = run.scene else { return open }
        return scene + " · " + open
    }
}

/// A finished run: scene and date, the ending large, one or two lines of summary.
struct U3TopicRecordsRunCard: View {
    let run: U3TopicRecordsRun
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            meta
            Text(U3TopicRecordsCopy.title(run.endingTitle, ended: run.outcome == .ended, lang: lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.leading)
            if let summary = run.summary {
                Text(summary)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.top, 1)
            }
        }
        .padding(.vertical, CheinSpace.side)
        .padding(.horizontal, U3TopicRecordsMetrics.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: U3TopicRecordsMetrics.cardShape)
        .contentShape(U3TopicRecordsMetrics.cardShape)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var meta: some View {
        let date = run.endedOn.map { $0.text(english: lang == .en, currentYear: Calendar.current.component(.year, from: Date())) }
        if run.scene != nil || date != nil {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: CheinRadius.s))
            layout {
                if let scene = run.scene {
                    Text(scene).frame(maxWidth: .infinity, alignment: .leading)
                }
                if let date { Text(date) }
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
        }
    }
}

enum U3TopicRecordsCopy {
    /// The ending's name; when the server sent none, 走完了 for a success and 本局结束 for a run that ended without one.
    static func title(_ ending: String?, ended: Bool = false, lang: CheinLang) -> String {
        if let ending { return ending }
        return (ended ? L17Copy("本局结束", "Ended") : L17Copy("走完了", "Finished")).text(lang)
    }

    /// 我走过 3 次 / I've played it 3 times (1 time; a plus while more pages may exist).
    static func playedRow(_ count: Int, more: Bool, lang: CheinLang) -> String {
        let plus = more ? "+" : ""
        if lang == .en { return count == 1 && !more ? "I've played it 1 time" : "I've played it \(count)\(plus) times" }
        return "我走过 \(count)\(plus) 次"
    }

    /// Neutral text that only gives the grey loading bars their length.
    static func filler(_ count: Int) -> String { String(repeating: "口", count: count) }
}

/// Grey cards in the run cards' shape while the first page loads (static: no looping shimmer).
struct U3TopicRecordsSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: U3TopicRecordsMetrics.cardGap) {
            ForEach(0..<3, id: \.self) { _ in
                U3TopicRecordsRunCard(run: U3TopicRecordsRun(sessionID: 1, scene: U3TopicRecordsCopy.filler(8), outcome: .titled(U3TopicRecordsCopy.filler(6)),
                                                             summary: U3TopicRecordsCopy.filler(16), endedOn: nil))
                    .redacted(reason: .placeholder)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("正在加载", "Loading").text(lang)))
    }
}

/// The theme name moves into the bar once the picture has scrolled away (iOS 18 scroll geometry; before it, always).
struct U3TopicRecordsTitleTracker: ViewModifier {
    @Binding var shown: Bool
    let threshold: CGFloat

    func body(content: Content) -> some View {
        if #available(iOS 18.0, macOS 15.0, *) {
            content.onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > threshold
            } action: { _, past in
                shown = past
            }
        } else {
            content.onAppear { shown = true }
        }
    }
}

/// Card side of the zoom: the tapped card grows into the record. With Reduce Motion on, iOS draws the zoom as a fade.
struct U3TopicRecordsZoomSource: ViewModifier {
    let id: Int
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            content.matchedTransitionSource(id: id, in: namespace)
        } else {
            content
        }
        #else
        content
        #endif
    }
}

struct U3TopicRecordsZoomDestination: ViewModifier {
    let id: Int
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
        }
        #else
        content
        #endif
    }
}

// MARK: - Entry on the theme page

/// 我走过 N 次 on `topic-detail` (one row in its 我的旅程 list). Shown only when this person has at least one run of
/// the theme; hidden while loading, signed out, on any failure, and in release without a provider.
struct U3TopicRecordsEntryRow: View {
    let topicLaneID: String
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinMe) private var me
    /// The number of runs (and whether more pages may exist); the text follows the app language.
    @State private var count: (value: Int, more: Bool)?

    private struct Key: Equatable {
        let topic: String
        /// The name only: `avatarData` is dropped and loaded again each time the app comes back to the front.
        let nickname: String?
    }

    var body: some View {
        // A stack, not a Group: a Group without children never starts its task, so the row would never load.
        VStack(spacing: 0) {
            if let count {
                let text = U3TopicRecordsCopy.playedRow(count.value, more: count.more, lang: lang)
                CheinPaperRow(text, separator: 70, action: {
                    session.go(CheinLink.to("topic-records"), params: ["id": topicLaneID])
                }) {
                    CheinPaperLeadIcon("clock.arrow.circlepath")
                }
                .accessibilityLabel(Text(text))
            }
        }
        // Another account (or none) reads its own runs.
        .task(id: Key(topic: topicLaneID, nickname: me?.nickname)) { await load() }
    }

    private func load() async {
        guard U3TopicRecordsSource.isAvailable else { count = nil; return }
        let theme = U3TopicRecordsTheme(params: ["id": topicLaneID])
        guard theme.serverID > 0 else { count = nil; return }
        let source = U3TopicRecordsSource.resolve(state: "normal")
        guard let page = try? await source.history(topicID: theme.serverID, before: nil), !page.runs.isEmpty else { count = nil; return }
        var list = U3TopicRecordsList()
        list.apply(page)
        count = (list.count, list.hasMore)
    }
}
