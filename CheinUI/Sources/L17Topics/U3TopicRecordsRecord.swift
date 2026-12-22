import SwiftUI
import CheinDesign
import CheinRoute

// u3 · 12-22 topic-record (打开一次) — phone 2 of handoff/u3b/topic-records.html. Opened from a run card of
// topic-records (zoom), or routed with params `session` (+ `id` = theme). The ending's name is the largest text.
// Only endings already found are listed, never how many are left (spoiler).
// States: normal, full (道具 / 勋章 / 尾声 / 展品), untitled (走完了, no endings list), loading, error, replaying,
// replay-failed, plus signed-out and unavailable.

/// A page of another lane opened from the record (share sheet page, the game, sign-in).
struct U3TopicRecordsRoute: Hashable, Identifiable {
    let page: String
    let params: [String: String]
    var id: String { page + params.keys.sorted().map { $0 + "=" + (params[$0] ?? "") }.joined(separator: "&") }
}

extension U3TopicRecordsCardStore {
    static func make(state: String, topicID: Int, sessionID: Int) -> U3TopicRecordsCardStore {
        let source = U3TopicRecordsSource.resolve(state: state)
        if case .live = source { return U3TopicRecordsCardStore(topicID: topicID, sessionID: sessionID, source: source) }
        #if DEBUG
        let store = U3TopicRecordsCardStore(topicID: topicID, sessionID: sessionID, source: source, frozen: state == "loading")
        switch state {
        case "error": store.preset(.failed, card: nil, replay: .hidden)
        case "replaying": store.preset(.loaded, card: U3TopicRecordsSamples.card(sessionID), replay: .working)
        case "replay-failed": store.preset(.loaded, card: U3TopicRecordsSamples.card(sessionID), replay: .failed)
        default: break
        }
        return store
        #else
        return U3TopicRecordsCardStore(topicID: topicID, sessionID: sessionID, source: source)
        #endif
    }
}

struct U3TopicRecordsRecordView: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @StateObject private var store: U3TopicRecordsCardStore
    @State private var asksReplay = false
    @State private var routed: U3TopicRecordsRoute?
    @State private var playing: U3TopicRecordsPlay?
    @State private var titleShown = false
    @State private var failTick = 0
    @Environment(\.cheinMe) private var me
    @Environment(\.cheinSendToChat) private var sendToChat
    private let theme: U3TopicRecordsTheme
    /// The run is still being played (a routed link with `unfinished=1`): no 本局战报.
    private let unfinished: Bool
    /// The ending's name from the list row, shown while the card loads.
    private let titleHint: String?
    /// The run ended without success: 本局结束 when the card has no title.
    private let ended: Bool
    /// The server confirmed a replay (the list reads its runs again when it is back on screen).
    private let onReplay: (() -> Void)?

    init(theme: U3TopicRecordsTheme, sessionID: Int, titleHint: String?, ended: Bool = false, unfinished: Bool = false,
         state: String, session: Binding<L17Session>, onReplay: (() -> Void)? = nil) {
        _session = session
        self.unfinished = unfinished
        self.theme = theme
        self.titleHint = titleHint
        self.ended = ended
        self.onReplay = onReplay
        _store = StateObject(wrappedValue: U3TopicRecordsCardStore.make(state: state, topicID: theme.serverID, sessionID: sessionID))
    }

    /// Routed entry (`topic-record` with params `session`, `id`).
    init(session: Binding<L17Session>) {
        let params = session.wrappedValue.params
        var sessionID = Int(params["session"] ?? params["sessionId"] ?? "") ?? 0
        #if DEBUG
        if sessionID == 0 && CheinData.samplesAllowed { sessionID = 1042 }
        #endif
        let title = params["title"].flatMap { $0.isEmpty ? nil : $0 }
        self.init(theme: U3TopicRecordsTheme(params: params), sessionID: sessionID, titleHint: title,
                  ended: params["ended"] == "1", unfinished: params["unfinished"] == "1", state: session.wrappedValue.pageState, session: session)
    }

    private var endingTitle: String {
        if store.phase == .loaded { return U3TopicRecordsCopy.title(store.card?.title, ended: ended, lang: lang) }
        return titleHint ?? ""
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                U3TopicRecordsHero(picture: theme.picture, height: U3TopicRecordsMetrics.recordHero) {
                    if store.phase == .loaded || titleHint != nil {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            Text(endingTitle)
                                .font(.chein(.largeTitle, weight: .heavy))
                                .foregroundStyle(CheinColor.textPrimary)
                                .accessibilityAddTraits(.isHeader)
                            if store.phase == .loaded, let summary = store.card?.summary {
                                Text(summary)
                                    .font(.chein(.body))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                        }
                        .padding(.horizontal, U3TopicRecordsMetrics.textSide - U3TopicRecordsMetrics.cardInset)
                    }
                }
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .modifier(U3TopicRecordsTitleTracker(shown: $titleShown, threshold: U3TopicRecordsMetrics.recordHero - CheinSpace.rowHeight))
        .ignoresSafeArea(edges: .top)
        .background(CheinColor.ground.ignoresSafeArea())
        .navigationTitle(titleShown ? endingTitle : "")
        .l17InlineTitle()
        .l17NavEdge(titleShown)
        .l17HidesTabBar()
        .toolbar {
            if store.phase == .loaded, canShare {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: share) {
                        Label(text(L17Copy("分享这个主题", "Share this theme")), systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .l17BottomBar { replayBar }
        .task { await store.start() }
        // Signed in on the login page, signed out, or another account: read this run again (or show 登录).
        // Only the name: the shell drops and reloads `avatarData` each time the app comes back to the front.
        .onChange(of: me?.nickname) { _, _ in Task { await store.load() } }
        .alert(text(L17Copy("再走一次？", "Play again?")), isPresented: $asksReplay) {
            Button(text(L17Copy("再走一次", "Play again"))) { Task { await replay() } }
            Button(text(L17Copy("取消", "Cancel")), role: .cancel) {}
        } message: {
            Text(text(L17Copy("这一次的记录会一直留着。", "This run stays in your records.")))
        }
        .navigationDestination(item: $routed) { route in
            CheinRoutedPage(id: route.page, params: route.params) {
                ContentUnavailableView(text(L17Copy("这里暂时看不了", "This isn't available")), systemImage: "exclamationmark.triangle")
            }
        }
        .navigationDestination(item: $playing) { play in play.page }
        .cheinHaptic(.error, trigger: failTick)
        .animation(CheinMotion.glass, value: store.phase)
        .animation(CheinMotion.glass, value: store.replay)
    }

    // MARK: States

    @ViewBuilder
    private var content: some View {
        switch store.phase {
        case .loading:
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                if titleHint == nil {
                    Text(verbatim: U3TopicRecordsCopy.filler(6)).font(.chein(.largeTitle, weight: .heavy))
                }
                Text(verbatim: U3TopicRecordsCopy.filler(16)).font(.chein(.body))
                Text(verbatim: "7 3 2").font(.chein(.title1, weight: .bold)).padding(.top, CheinSpace.side)
            }
            .redacted(reason: .placeholder)
            .padding(.horizontal, U3TopicRecordsMetrics.textSide)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text(L17Copy("正在加载", "Loading")))
        case .failed:
            ContentUnavailableView {
                Label(text(L17Copy("这一次没加载出来", "This run didn't load")), systemImage: "exclamationmark.triangle")
            } actions: {
                Button(text(L17Copy("重试", "Try again"))) { Task { await store.load() } }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        case .signedOut:
            ContentUnavailableView {
                Label(text(L17Copy("登录后看你走过的记录", "Sign in to see your runs")), systemImage: "person.crop.circle")
            } actions: {
                Button(text(L17Copy("登录", "Sign in"))) { routed = U3TopicRecordsRoute(page: "login", params: [:]) }
                    .buttonStyle(CheinButtonStyle(.primary))
            }
        case .unavailable:
            ContentUnavailableView(text(L17Copy("这里暂时看不了", "This isn't available")), systemImage: "clock")
        case .loaded:
            if let card = store.card { loaded(card) }
        }
    }

    @ViewBuilder
    private func loaded(_ card: U3TopicRecordsCard) -> some View {
        if let report = reportParams {
            CheinPaperRow(text(L17Copy("本局战报", "Run report")), minHeight: CheinHit.minimum + 12,
                          action: { routed = U3TopicRecordsRoute(page: "journey-report", params: report) }) {
                CheinPaperLeadIcon("chart.bar.doc.horizontal", size: 30, radius: 8)
            }
            .padding(.horizontal, CheinSpace.side - 16)
            .padding(.top, 18)
        }
        if !card.shownValues.isEmpty {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs, alignment: .leading),
                                     count: typeSize.isAccessibilitySize ? 1 : 3),
                      alignment: .leading, spacing: CheinRadius.s) {
                ForEach(Array(card.shownValues.enumerated()), id: \.offset) { _, value in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(value.value)
                            .font(.chein(.title1, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(name(value.name))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(name(value.name) + " " + value.value))
                }
            }
            .padding(.horizontal, U3TopicRecordsMetrics.textSide)
            .padding(.top, 18)
        }
        counts(L17Copy("道具", "Items"), card.items)
        counts(L17Copy("勋章", "Medals"), card.medals)
        if !card.epilogues.isEmpty {
            U3TopicRecordsSection(title: text(L17Copy("尾声", "Epilogue"))) {
                ForEach(Array(card.epilogues.enumerated()), id: \.offset) { _, epilogue in
                    U3TopicRecordsLine {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(epilogue.name).font(.chein(.body, weight: .semibold))
                            if let line = epilogue.line {
                                Text(line).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                            }
                        }
                    }
                }
            }
        }
        if !card.exhibits.isEmpty {
            U3TopicRecordsSection(title: text(L17Copy("展品", "Exhibits"))) {
                ForEach(Array(card.exhibits.enumerated()), id: \.offset) { _, exhibit in
                    U3TopicRecordsLine { Text(exhibit).font(.chein(.body)) }
                }
            }
        }
        let endings = card.foundEndings(thisRun: card.title)
        if !endings.isEmpty {
            U3TopicRecordsSection(title: text(L17Copy("找到过的结局", "Endings found"))) {
                ForEach(Array(endings.enumerated()), id: \.offset) { _, ending in
                    U3TopicRecordsLine {
                        HStack(spacing: CheinRadius.s) {
                            Image(systemName: "checkmark")
                                .font(.chein(.subhead, weight: .semibold))
                                .accessibilityHidden(true)
                            Text(ending.title)
                                .font(.chein(.body, weight: ending.isThisRun ? .bold : .regular))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            if ending.isThisRun {
                                Text(text(L17Copy("这一次", "This run")))
                                    .font(.chein(.footnote))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    @ViewBuilder
    private func counts(_ title: CheinCopy, _ rows: [U3TopicRecordsCard.Count]) -> some View {
        if !rows.isEmpty {
            U3TopicRecordsSection(title: text(title)) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    U3TopicRecordsLine {
                        HStack {
                            Text(row.name).font(.chein(.body)).frame(maxWidth: .infinity, alignment: .leading)
                            if let quantity = row.quantity {
                                Text("×\(quantity)").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).monospacedDigit()
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: 再走一次

    @ViewBuilder
    private var replayBar: some View {
        if store.phase == .loaded, store.replay != .hidden {
            VStack(spacing: CheinRadius.xs) {
                if store.replay == .failed {
                    Text(text(L17Copy("没能重新开始，稍后再试", "Couldn't start again. Try later.")))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Button { asksReplay = true } label: {
                    ZStack {
                        Text(text(L17Copy("再走一次", "Play again"))).opacity(store.replay == .working ? 0 : 1)
                        if store.replay == .working {
                            ProgressView().accessibilityLabel(text(L17Copy("正在开始", "Starting")))
                        }
                    }
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(store.replay == .working)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
        }
    }

    private func replay() async {
        if await store.startReplay() {
            onReplay?()
            if let page = store.source.playPage(topicID: theme.serverID) {
                playing = U3TopicRecordsPlay(page: page)
            } else {
                routed = U3TopicRecordsRoute(page: "play-session", params: ["topic": String(theme.serverID)])
            }
        } else {
            failTick += 1
        }
    }

    /// 本局战报: a finished run with ids, and only when `journey-report` can be opened.
    private var reportParams: [String: String]? {
        guard CheinRoute.canOpen("journey-report") else { return nil }
        return U3TopicConnect.reportParams(topicID: theme.serverID, runID: store.sessionID, unfinished: unfinished)
    }

    /// 发给朋友 for a live theme (the app root shows the sheet); nothing on screen to close first.
    private var sendRequest: CheinSendToChatRequest? {
        guard sendToChat != nil, case .live = store.source else { return nil }
        return U3TopicConnect.themeRequest(serverID: theme.serverID, title: theme.title.text(lang), picture: theme.picture)
    }

    /// Hidden until `send-to-chat` can be opened, so the button never ends on an empty page.
    private var canShare: Bool { sendRequest != nil || CheinData.samplesAllowed || CheinRoute.canOpen("send-to-chat") }

    /// send-to-chat with the theme only (kind theme, id, title, picture), never the ending.
    private func share() {
        if let request = sendRequest {
            sendToChat?(request)
            return
        }
        var params = ["kind": "theme", "id": String(theme.serverID), "title": theme.title.text(lang)]
        if let picture = theme.picture { params["picture"] = picture }
        routed = U3TopicRecordsRoute(page: "send-to-chat", params: params)
    }

    private func name(_ value: U3TopicRecordsCard.ValueName) -> String {
        switch value {
        case .server(let label): return label
        case .hp: return text(L17Copy("生命值", "HP"))
        case .luck: return text(L17Copy("幸运值", "Luck"))
        case .actions: return text(L17Copy("行动次数", "Actions"))
        case .rescues: return text(L17Copy("获救次数", "Rescues"))
        }
    }

    private func text(_ copy: CheinCopy) -> String { copy.text(lang) }
}

/// A heading and its rows (道具 / 勋章 / 尾声 / 展品 / 找到过的结局).
struct U3TopicRecordsSection<Rows: View>: View {
    let title: String
    @ViewBuilder var rows: () -> Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, 4)
                .padding(.bottom, 4)
                .accessibilityAddTraits(.isHeader)
            rows()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 18)
    }
}

/// One 44 pt row with the hairline under it.
struct U3TopicRecordsLine<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 4)
            .padding(.vertical, CheinRadius.xs)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .overlay(alignment: .bottom) {
                Rectangle().fill(CheinColor.separator).frame(height: 0.5).accessibilityHidden(true)
            }
    }
}
