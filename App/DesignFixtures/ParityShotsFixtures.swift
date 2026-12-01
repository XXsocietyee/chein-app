#if DEBUG
import SwiftUI

/// G8-shots: DEBUG-only screens for the MP-vs-app screenshot comparison (`.github/workflows/parity-shots.yml`).
/// Every fixture mounts the REAL view over a synthetic, in-memory transport (no network, no real account, route or
/// user data). Reachable with `--design-fixture shots-<name>`; the screen list is in `docs/parity-g8/shots.md`.
/// - `shots-story-stardust|paper|survival|cyber`: `ChapterStoryView` for one synthetic chapter. G10-looks: the route look
///   arrives the product way, as `look` (the topic's look_json string) inside the synthetic `/api/play/nodes` reply.
/// - `shots-dock-clue`: the play HUD dock (`PlayHUDBar`) over the map scaffold with the clue drawer
///   (`PlayHelpLadderPanel`) open as the same resizable sheet the play page uses.
/// - `shots-game-qa|sort|hangman|compass|photo|scratch`: `PlayKitScreen` for one kit on a synthetic advanced state.
enum ParityShotsFixtures {
    @MainActor static func make(_ name: String) -> AnyView? {
        guard name.hasPrefix("shots-") else { return nil }
        switch name {
        case "shots-story-stardust": return wrap(ParityShotsStoryHost(look: ParityShotsData.lookStardust))
        case "shots-story-paper": return wrap(ParityShotsStoryHost(look: ParityShotsData.lookPaper))
        case "shots-story-survival": return wrap(ParityShotsStoryHost(look: ParityShotsData.lookSurvival))
        case "shots-story-cyber": return wrap(ParityShotsStoryHost(look: ParityShotsData.lookCyber))
        case "shots-dock-clue": return wrap(ParityShotsDockClueHost())
        case "shots-game-qa": return wrap(ParityShotsGameHost(kind: .qa, segment: ParityShotsData.qa))
        case "shots-game-hangman": return wrap(ParityShotsGameHost(kind: .qa, segment: ParityShotsData.hangman))
        case "shots-game-sort": return wrap(ParityShotsGameHost(kind: .sort, segment: ParityShotsData.sort))
        case "shots-game-compass": return wrap(ParityShotsGameHost(kind: .compass, segment: ParityShotsData.compass))
        case "shots-game-photo": return wrap(ParityShotsGameHost(kind: .photoCheck, segment: ParityShotsData.photoCheck))
        case "shots-game-scratch": return wrap(ParityShotsGameHost(kind: .scratchCard, segment: ParityShotsData.scratchCard))
        default: return nil
        }
    }

    /// Player domain like the other play fixtures. No forced colour scheme: the simulator appearance decides,
    /// and a route look still applies its own scheme where the real screen does.
    @MainActor private static func wrap<V: View>(_ view: V) -> AnyView {
        AnyView(view.themeDomain(.player))
    }
}

/// Synthetic copy and ids only. Place names are generic, never a real route or account.
private enum ParityShotsData {
    static let topicID = 71
    static let chapterID = 81
    static let nodeID = 701

    /// One look_json per route look, as the publish page saves it (MP theme-look.js `serializeLook`). Each names its own
    /// story font so the four shots differ in face as well as colour; paper uses its light 黄 palette.
    static let lookStardust = #"{"style":"STARDUST","storyFont":"KAI"}"#
    static let lookPaper = #"{"style":"PAPER","palette":"YELLOW","storyFont":"SONG"}"#
    static let lookSurvival = #"{"style":"SURVIVAL","params":{"climate":"CLEAR","volatility":"CALM"},"storyFont":"HEI"}"#
    static let lookCyber = #"{"style":"CYBER","params":{"neon":"CYAN_PINK"},"storyFont":"BOLD"}"#

    /// The nodes reply with `look` as the server sends it: the look_json as one JSON string.
    static func story(look: String) -> String {
        let escaped = look.replacingOccurrences(of: "\"", with: "\\\"")
        let head = "{\"look\":\"" + escaped + "\","
        return head + String(storyBody.dropFirst())
    }

    static let storyBody = #"{"topicId":71,"topicName":"灯笼夜行 · 示例路线","mode":1,"registered":true,"playable":true,"total":1,"doneCount":0,"nodes":[{"nodeId":701,"chapterId":81,"name":"灯笼庭院","done":false,"arrived":true,"validationMethod":1,"question":"门楣上刻着哪两个字？","hintLocked":true,"hintCost":2,"puzzleHintLevel":0,"puzzleScoreCap":100}],"chapters":[{"chapterId":81,"name":"第一章 · 灯起","description":"示例章节，只用于截图比对。","chapterLocked":false,"blocks":[{"type":"cap","cap":"open","content":"夜色落下，第一盏灯亮了。"},{"type":"text","content":"你沿着青石小巷往里走，墙上的灯笼一盏接一盏地亮起来。巷子尽头是一座安静的庭院。"},{"type":"text","content":"门房老人递给你一张旧纸条：“想进去，先读出门楣上的字。”"},{"type":"text","content":"[手写] 灯亮之前，别敲门。"},{"type":"divider"},{"type":"text","content":"纸条背面画着一盏灯和一扇半掩的门。"},{"type":"node","nodeId":701},{"type":"text","content":"门开了，庭院里的灯一齐亮起。"},{"type":"cap","cap":"end","content":"第一章完。"}]}]}"#

    static let helpView = #"{"runId":9,"nodeId":701,"enabled":true,"remainingFreeUses":2,"layers":[{"level":1,"type":"TEXT","usable":true,"unlocked":false,"free":true,"costPoints":5},{"level":2,"type":"IMAGE","usable":true,"unlocked":false,"free":false,"costPoints":10},{"level":3,"type":"LOCATION","usable":true,"unlocked":false,"free":false,"costPoints":15},{"level":4,"type":"SKIP","usable":true}]}"#

    static let qa: PlayWireValue = .object([
        "mode": .string("PICK"), "multi": .bool(false), "finished": .bool(false), "passed": .bool(false), "attempts": .int(0),
        "question": .string("庭院门口的石狮子一共有几只？"),
        "options": .array([
            .object(["id": .string("a"), "label": .string("一只")]),
            .object(["id": .string("b"), "label": .string("两只")]),
            .object(["id": .string("c"), "label": .string("三只")]),
            .object(["id": .string("d"), "label": .string("四只")]),
        ]),
    ])
    static let hangman: PlayWireValue = .object([
        "mode": .string("TYPE"), "finished": .bool(false),
        "question": .string("门楣上刻着哪两个字？"),
        "letterPool": .object([
            "chars": .array(["灯", "庭", "夜", "院", "月", "湖"].map { PlayWireValue.string($0) }),
            "answerLength": .int(2), "removed": .int(0),
        ]),
    ])
    static let sort: PlayWireValue = .object([
        "title": .string("按你走过的顺序排列这些地点"), "finished": .bool(false), "passed": .bool(false), "attempts": .int(0),
        "items": .array([
            .object(["id": .string("a"), "label": .string("青石小巷")]),
            .object(["id": .string("b"), "label": .string("灯笼庭院")]),
            .object(["id": .string("c"), "label": .string("半掩的门")]),
            .object(["id": .string("d"), "label": .string("门房")]),
        ]),
    ])
    static let compass: PlayWireValue = .object([
        "title": .string("转身面向庭院的大门"), "bearing": .int(250), "finished": .bool(false),
    ])
    static let photoCheck: PlayWireValue = .object([
        "title": .string("拍下一盏圆形的灯笼"), "requirement": .string("画面中有一盏清晰的圆形灯笼"),
        "minConfidence": .int(60), "maxTries": .int(3), "enabled": .bool(true), "finished": .bool(false),
    ])
    static let scratchCard: PlayWireValue = .object([
        "title": .string("门房的旧纸条"), "coverLabel": .string("轻滑刮开纸条背面"),
        "prizeText": .string("纸条背面写着：灯在门后"), "threshold": .number(0.5),
        "revealed": .bool(false), "finished": .bool(false),
    ])
}

// MARK: - Story reader in one route look

@MainActor private struct ParityShotsStoryHost: View {
    @State private var model: PlayExperienceCoordinator

    init(look: String) {
        let session = try? PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-shots", token: "synthetic-token")
        let recorder = PlayRecoveryRecordingTransport()
        recorder.responses["/fixture/api/play/nodes"] = .reply(PlayExperienceSyntheticFixtures.envelope(ParityShotsData.story(look: look)), 200)
        recorder.responses["/fixture/api/play/route-state"] = .reply(PlayExperienceSyntheticFixtures.envelope("null"), 200)
        recorder.responses["/fixture/api/play/run-session"] = .reply(PlayExperienceSyntheticFixtures.envelope("null"), 200)
        recorder.responses["/fixture/api/play/ending"] = .reply(PlayExperienceSyntheticFixtures.envelope(#"{"opener":"","fragments":[]}"#), 200)
        recorder.responses["/fixture/api/play/leaderboard"] = .reply(PlayExperienceSyntheticFixtures.envelope(PlayExperienceSyntheticFixtures.board), 200)
        recorder.responses["/fixture/api/club/lead/team-progress"] = .reply(PlayExperienceSyntheticFixtures.envelope("null"), 200)
        let service = PlayExperienceService(configuration: try! APIConfiguration(baseURL: URL(string: "https://example.com/fixture/")!),
                                            transport: recorder, enabled: [.reads])
        _model = State(initialValue: PlayExperienceCoordinator(scope: .activity(41), service: service,
                                                               recovery: PlayMemoryCompletionRecovery(),
                                                               pausedStorage: PlayMemoryPausedStorage(),
                                                               currentSession: { session }))
    }

    var body: some View {
        NavigationStack {
            ChapterStoryView(chapterID: ParityShotsData.chapterID, nodeID: ParityShotsData.nodeID, model: model,
                             nodeDestination: { _ in AnyView(EmptyView()) })
        }
        .task { await model.load() }
    }
}

// MARK: - Dock and clue drawer

@MainActor private struct ParityShotsDockClueHost: View {
    @State private var help: PlayHelpLadderModel
    @State private var drawerOpen = true

    init() {
        let identity = PlayHelpIdentity(owner: "synthetic-shots", runID: 9, nodeID: ParityShotsData.nodeID)!
        let view = PlayHelpReply.classify(data: Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + ParityShotsData.helpView + "}").utf8), status: 200)
        let client = PlayHelpClient(identity: identity, view: { view },
                                    use: { _, _ in .unknown }, skip: { _ in .unknown }, receipt: { .unknown })
        _help = State(initialValue: PlayHelpLadderModel(client: client, store: PlayHelpMemoryRequestStore()))
    }

    var body: some View {
        NavigationStack {
            CYMapScaffold(detent: .medium, map: { CYMapPlaceholder() }, controls: {
                EmptyView()
            }, floating: {
                VStack(spacing: CYSpacing.md) {
                    PlayHUDNextStopCard(stop: PlayHUDNextStop(
                        name: "灯笼庭院",
                        distanceText: "180 m",
                        arrowDegrees: 45,
                        elapsedText: "23:10",
                        clues: (3, 6)))
                    PlayHUDBar(onHint: { drawerOpen = true }, onBackpack: {}, team: {
                        Button {} label: { Image(systemName: "bubble.left.and.bubble.right") }
                            .accessibilityLabel(Text("ingame.channel.team"))
                    })
                }
                .padding(.horizontal, CYSpacing.lg)
            }, panel: {
                List { Text(verbatim: "灯笼夜行 · 示例路线") }
                    .scrollContentBackground(.hidden)
            })
            .navigationTitle(Text("playx.title"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .cySheet(isPresented: $drawerOpen) {
            PlayHelpLadderPanel(model: help, close: { drawerOpen = false })
        }
        .task { await help.load() }
    }
}

// MARK: - One mini-game kit

@MainActor private struct ParityShotsGameHost: View {
    let kind: PlayKitScreenKind
    @State private var model: PlayAdvancedCoordinator

    init(kind: PlayKitScreenKind, segment: PlayWireValue) {
        self.kind = kind
        let session = try! PlayExperienceSession(accountID: 1, epoch: 1, namespace: "synthetic-shots", token: "synthetic-token")
        let service = PlayExperienceService(
            configuration: try! APIConfiguration(baseURL: URL(string: "https://example.com")!),
            transport: ParityShotsGameTransport(key: kind.rawValue, segment: segment),
            enabled: [.reads, .advanced]
        )
        _model = State(initialValue: PlayAdvancedCoordinator(
            activityID: 41,
            topicID: ParityShotsData.topicID,
            nodeID: ParityShotsData.nodeID,
            service: service,
            currentSession: { session }
        ))
    }

    var body: some View {
        NavigationStack { PlayKitScreen(model: model, kind: kind) }
            .task { await model.start() }
    }
}

/// Answers every read with one synthetic advanced state; refuses every action, so nothing is ever written.
@MainActor private final class ParityShotsGameTransport: HTTPTransport {
    let key: String
    let segment: PlayWireValue
    init(key: String, segment: PlayWireValue) { self.key = key; self.segment = segment }

    func send(_ request: URLRequest) async throws -> (Data, Int) {
        if request.url?.path.hasSuffix("/action") == true { throw PlayExperienceError.invalidAction }
        let state: PlayWireValue = .object([
            "sessionId": .int(1),
            "activityId": .int(41),
            "topicId": .int(ParityShotsData.topicID),
            "nodeId": .int(ParityShotsData.nodeID),
            "version": .int(1),
            "status": .string("RUNNING"),
            "readyForBase": .bool(false),
            "playKit": .object([key: segment]),
        ])
        return (try JSONEncoder().encode(PlayWireValue.object(["code": .int(200), "data": state])), 200)
    }
}
#endif
