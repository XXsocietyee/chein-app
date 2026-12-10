#if DEBUG
import SwiftUI

/// G8-shots: DEBUG-only screens for the MP-vs-app screenshot comparison (`.github/workflows/parity-shots.yml`).
/// Every fixture mounts the REAL view over a synthetic, in-memory transport (no network, no real account, route or
/// user data). Reachable with `--design-fixture shots-<name>`; the screen list is in `docs/parity-g8/shots.md`.
/// - `shots-story-stardust|paper|survival|cyber`: `ChapterStoryView` for one synthetic chapter. G10-looks: the route look
///   arrives the product way, as `look` (the topic's look_json string) inside the synthetic `/api/play/nodes` reply.
/// - `shots-dock-clue`: the play HUD dock (`PlayHUDBar`) over the map scaffold with the clue drawer
///   (`PlayHelpLadderPanel`) open as the same resizable sheet the play page uses.
/// - `shots-game-qa|qa-result|sort|compass|photo|scratch`: `PlayKitScreen` for one kit on a synthetic advanced state,
///   started through an in-memory recovery journal (the default journal is unavailable outside the app, which left
///   every kit on 当前任务已不可用 in the first run).
/// - `shots-game-hangman`: the UG-01 hangman (`PlayKitHangmanView`, 字池 mode) on the same synthetic advanced state.
/// - `shots-play-map`: the real play page (`PlayExperienceFixtureHostView`) with no gathering team, so the run map and
///   its HUD show instead of the gathering curtain.
/// - `shots-play-hud`: the HUD close-up (下一站 card, run primary, dock) over the map scaffold, with no debug rows.
/// - `shots-station`: the city-orientation station half-sheet (`CityOrientationPunchSheet`) open on stop 2 of a
///   synthetic three-stop route: cover, story lede, task and the arrival section.
/// G11-modes (roam / fog / free explore / City Monopoly). Each mounts an existing host under a `shots-` id:
/// - `shots-roam-live`: the real `RoamLiveSessionView` on the synthetic `RoamLiveFixture` controller (`d6-real-live`).
/// - `shots-roam-fog`: the fog engine over the dark basemap, about 25 % explored (`roam-fog-engine`).
/// - `shots-free-explore`: the real play page; launch with `--uitesting-play-experience-scenario mode2` for the
///   synthetic free-explore run (card pack). Add `-nativeR2.freeExploreMapHome YES` for the map-first home, where a
///   tap on `playFree.store.701` opens the place card.
/// - `shots-monopoly-board`: the City Monopoly board list (`city-board`).
/// - `shots-monopoly-property`: the City Monopoly map with the property sheet open (`city-property-open`).
/// - `shots-monopoly-panel`: the in-play city game panel (`CityGameFixtureHost`); 确认 opens the review sheet.
enum ParityShotsFixtures {
    @MainActor static func make(_ name: String) -> AnyView? {
        guard name.hasPrefix("shots-") else { return nil }
        switch name {
        case "shots-story-stardust": return wrap(ParityShotsStoryHost(look: ParityShotsData.lookStardust))
        case "shots-story-paper": return wrap(ParityShotsStoryHost(look: ParityShotsData.lookPaper))
        case "shots-story-survival": return wrap(ParityShotsStoryHost(look: ParityShotsData.lookSurvival))
        case "shots-story-cyber": return wrap(ParityShotsStoryHost(look: ParityShotsData.lookCyber))
        case "shots-dock-clue": return wrap(ParityShotsDockClueHost())
        case "shots-play-map": return wrap(PlayExperienceFixtureHostView(designLocalized: true, teamGathering: false))
        case "shots-play-hud": return wrap(ParityShotsHUDHost())
        case "shots-station": return wrap(ParityShotsStationHost())
        case "shots-play-merchant": return wrap(PlayStoreDayMerchantFixtureHost(scenario: "default"))
        case "shots-roam-live": return wrap(D6RealLiveHost())
        case "shots-roam-fog": return RoamFixtures.make("roam-fog-engine")
        case "shots-free-explore": return wrap(PlayExperienceFixtureHostView(designLocalized: true, teamGathering: false))
        case "shots-monopoly-board": return CityKitFixtures.make("city-board")
        case "shots-monopoly-property": return CityKitFixtures.make("city-property-open")
        case "shots-monopoly-panel": return wrap(CityGameFixtureHost())
        case "shots-game-qa": return wrap(ParityShotsGameHost(kind: .qa, segment: ParityShotsData.qa))
        case "shots-game-qa-result": return wrap(ParityShotsGameHost(kind: .qa, segment: ParityShotsData.qaResult))
        case "shots-game-hangman": return wrap(ParityShotsHangmanHost())
        case "shots-game-sort": return wrap(ParityShotsGameHost(kind: .sort, segment: ParityShotsData.sort))
        case "shots-game-compass": return wrap(ParityShotsGameHost(kind: .compass, segment: ParityShotsData.compass))
        case "shots-game-photo": return wrap(ParityShotsGameHost(kind: .photoCheck, segment: ParityShotsData.photoCheck))
        case "shots-game-scratch": return wrap(ParityShotsGameHost(kind: .scratchCard, segment: ParityShotsData.scratchCard))
        case "shots-club_home": return wrap(ParityShotsClubHomeHost())
        case "shots-club_detail": return wrap(ParityShotsClubDetailHost())
        case "shots-club_coop_list": return wrap(ParityShotsClubCoopListHost())
        case "shots-club_coop_invite_detail": return wrap(ParityShotsClubCoopInviteDetailHost())
        case "shots-club_team_detail": return wrap(ParityShotsClubTeamHost(invitation: nil))
        case "shots-club_team_join": return wrap(ParityShotsClubTeamHost(invitation: "SYNTHETIC-TEAM"))
        default: return nil
        }
    }

    /// Player domain like the other play fixtures. No forced colour scheme: the simulator appearance decides,
    /// and a route look still applies its own scheme where the real screen does.
    @MainActor private static func wrap<V: View>(_ view: V) -> AnyView {
        AnyView(view.themeDomain(.player).cyFixtureAppearance(.dark))
    }
}

/// Synthetic copy and ids only. Place names are generic, never a real route or account.
private enum ParityShotsData {
    static let topicID = 71
    static let chapterID = 81
    static let nodeID = 701

    /// One look_json per route look, as the publish page saves it (MP theme-look.js `serializeLook`). Each names its own
    /// story font so the four shots differ in face as well as colour; paper uses its light 黄 palette.
    /// G11: the HUD, dock and station shots run inside theme play with the STARDUST ("universe") look, as a run of a
    /// STARDUST route does, so the shots show the glass controls and the transparent jelly-glass pop-ups.
    static let playLook = CYThemeLook(style: .stardust)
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

    static let stationID = 702
    static let stops = ["青石小巷", "灯笼庭院", "半掩的门"]
    /// Synthetic three-stop city-orientation route (mode 1). Stop 1 done; stop 2 carries the station-card fields.
    static let route = #"{"topicId":71,"topicName":"灯笼夜行 · 示例路线","mode":1,"registered":true,"playable":true,"total":3,"doneCount":1,"nodes":[{"nodeId":701,"name":"青石小巷","sortId":1,"done":true,"arrived":true,"validationMethod":1,"latitude":30.2536,"longitude":120.149,"xp":10},{"nodeId":702,"name":"灯笼庭院","sortId":2,"done":false,"arrived":false,"validationMethod":1,"latitude":30.2546,"longitude":120.151,"address":"灯笼巷 9 号（示例）","businessTime":"09:00-21:00","description":"庭院里挂满了旧灯笼，门房老人守着一扇半掩的门。","gameTitle":"读出门楣上的字","storyText":"门房老人递给你一张旧纸条。想进去，先读出门楣上的字。","question":"门楣上刻着哪两个字？","xp":20},{"nodeId":703,"name":"半掩的门","sortId":3,"done":false,"validationMethod":1,"latitude":30.2556,"longitude":120.152}]}"#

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
    /// The same question after the server accepted option b: finished, passed, revealed answer and feedback.
    static let qaResult: PlayWireValue = .object([
        "mode": .string("PICK"), "multi": .bool(false), "finished": .bool(true), "passed": .bool(true), "attempts": .int(1),
        "question": .string("庭院门口的石狮子一共有几只？"),
        "options": .array([
            .object(["id": .string("a"), "label": .string("一只")]),
            .object(["id": .string("b"), "label": .string("两只")]),
            .object(["id": .string("c"), "label": .string("三只")]),
            .object(["id": .string("d"), "label": .string("四只")]),
        ]),
        "answerId": .string("b"), "lastOptionId": .string("b"),
        "feedback": .string("答对了，门口一左一右守着两只石狮子。"),
    ])
    /// UG-01 hangman public projection (`playKit.hangman`): slot shapes only, never the answer. 字池 mode with
    /// one prefilled character, three blanks and eight candidates.
    static let hangman: PlayWireValue = .object([
        "title": .string("门楣上刻着哪四个字？"),
        "slots": .array([
            .object(["i": .int(0), "kind": .string("PREFILLED"), "ch": .string("灯")]),
            .object(["i": .int(1), "kind": .string("BLANK")]),
            .object(["i": .int(2), "kind": .string("BLANK")]),
            .object(["i": .int(3), "kind": .string("BLANK")]),
        ]),
        "length": .int(4), "solved": .bool(false), "inputMode": .string("pool"),
        "pool": .array(["火", "庭", "夜", "院", "月", "湖", "照", "门"].map { PlayWireValue.string($0) }),
        "poolRemoved": .int(0),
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
        "title": .string("转身面向庭院的大门"), "bearing": .int(250), "tolerance": .int(15), "holdSeconds": .int(3),
        "done": .bool(false),
    ])
    static let photoCheck: PlayWireValue = .object([
        "title": .string("拍下一盏圆形的灯笼"), "shotNote": .string("画面中有一盏清晰的圆形灯笼"),
        "tries": .int(0), "maxTries": .int(3), "passed": .bool(false),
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
                .cyLookSheetSurface() // G11: the product hint sheet's look surface (CityOrientationHintSheet)
        }
        .task { await help.load() }
        .cyThemePlay(ParityShotsData.playLook) // G11: theme play, STARDUST (glass dock controls, jelly-glass pop-up)
    }
}

// MARK: - Play HUD close-up

/// The HUD of `r4-play-hud` (下一站 card, run primary, 提示 / 队伍 / 背包 dock) with the station list in the panel
/// instead of that fixture's debug turn rows. No FIXTURE text anywhere on screen.
@MainActor private struct ParityShotsHUDHost: View {
    var body: some View {
        NavigationStack {
            CYMapScaffold(detent: .medium, map: { CYMapPlaceholder() }, controls: {
                EmptyView()
            }, floating: {
                VStack(spacing: CYDS.Space.x2) {
                    PlayHUDNextStopCard(stop: PlayHUDNextStop(
                        name: "灯笼庭院",
                        distanceText: "180 m",
                        arrowDegrees: 45,
                        elapsedText: "23:10",
                        clues: (3, 6)))
                    HStack(spacing: CYDS.Space.x2) {
                        PlayHUDCompactAction("playx.run.pause", systemImage: "pause.fill") {}
                            .accessibilityIdentifier("playx.run.pause")
                        Spacer(minLength: 0)
                        PlayHUDBar(onHint: {}, onBackpack: {}, team: {
                            Button {} label: { Image(systemName: "bubble.left.and.bubble.right") }
                                .accessibilityLabel(Text("ingame.channel.team"))
                        })
                    }
                }
                .padding(.horizontal, CYSpacing.lg)
            }, panel: {
                List {
                    ForEach(ParityShotsData.stops, id: \.self) { name in Text(verbatim: name) }
                }
                .scrollContentBackground(.hidden)
            })
            .navigationTitle(Text("playx.title"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .cyThemePlay(ParityShotsData.playLook) // G11: theme play, STARDUST
    }
}

// MARK: - Station half-sheet

/// `CityOrientationPunchSheet` open on stop 2 (灯笼庭院) of a synthetic three-stop city-orientation route over the
/// map scaffold. Stop 1 is done, so stop 2 is the current station: cover with 第 2 站, meta line, description,
/// game title + story lede, 要求, 去完成任务, and the 到达 section. The location observer is never started.
@MainActor private struct ParityShotsStationHost: View {
    @State private var model: PlayExperienceCoordinator
    @StateObject private var location = CityOrientationLocationObserver()
    @State private var open = false

    init() {
        let session = try? PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-shots", token: "synthetic-token")
        let recorder = PlayRecoveryRecordingTransport()
        let envelope = PlayExperienceSyntheticFixtures.envelope
        recorder.responses["/fixture/api/play/nodes"] = .reply(envelope(ParityShotsData.route), 200)
        recorder.responses["/fixture/api/play/route-state"] = .reply(envelope("null"), 200)
        recorder.responses["/fixture/api/play/run-session"] = .reply(envelope("null"), 200)
        recorder.responses["/fixture/api/play/ending"] = .reply(envelope(#"{"opener":"","fragments":[]}"#), 200)
        recorder.responses["/fixture/api/play/leaderboard"] = .reply(envelope(PlayExperienceSyntheticFixtures.board), 200)
        recorder.responses["/fixture/api/club/lead/team-progress"] = .reply(envelope("null"), 200)
        let service = PlayExperienceService(configuration: try! APIConfiguration(baseURL: URL(string: "https://example.com/fixture/")!),
                                            transport: recorder, enabled: [.reads])
        _model = State(initialValue: PlayExperienceCoordinator(scope: .activity(41), service: service,
                                                               recovery: PlayMemoryCompletionRecovery(),
                                                               pausedStorage: PlayMemoryPausedStorage(),
                                                               currentSession: { session }))
    }

    var body: some View {
        NavigationStack {
            CYMapScaffold(detent: .medium, map: { CYMapPlaceholder() }, controls: {
                EmptyView()
            }, floating: {
                PlayHUDNextStopCard(stop: PlayHUDNextStop(
                    name: "灯笼庭院",
                    distanceText: "180 m",
                    arrowDegrees: 45,
                    elapsedText: "23:10",
                    clues: (3, 6)))
                    .padding(.horizontal, CYSpacing.lg)
            }, panel: {
                List { ForEach(ParityShotsData.stops, id: \.self) { name in Text(verbatim: name) } }
                    .scrollContentBackground(.hidden)
            })
            .navigationTitle(Text("playx.title"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $open) {
            CityOrientationPunchSheet(model: model, nodeID: ParityShotsData.stationID, location: location,
                                      onOpenTask: { _ in }, onNext: { _ in })
        }
        .task {
            await model.load()
            open = true
        }
        .cyThemePlay(ParityShotsData.playLook) // G11: the station half-sheet as a STARDUST jelly-glass pop-up
    }
}

// MARK: - One mini-game kit

/// One synthetic advanced coordinator. Without an explicit journal the coordinator falls back to the unavailable
/// recovery store and refuses to start, so the fixture passes the in-memory journal the core tests use.
@MainActor private enum ParityShotsAdvanced {
    static let session = try! PlayExperienceSession(accountID: 1, epoch: 1, namespace: "synthetic-shots", token: "synthetic-token")

    static func model(key: String, segment: PlayWireValue) -> PlayAdvancedCoordinator {
        let service = PlayExperienceService(
            configuration: try! APIConfiguration(baseURL: URL(string: "https://example.com")!),
            transport: ParityShotsGameTransport(key: key, segment: segment),
            enabled: [.reads, .advanced]
        )
        let owner = session
        return PlayAdvancedCoordinator(
            activityID: 41,
            topicID: ParityShotsData.topicID,
            nodeID: ParityShotsData.nodeID,
            service: service,
            recovery: PlayMemoryAdvancedRecovery(),
            currentSession: { owner }
        )
    }

    /// Photo check needs a camera seam to show its capture controls. The synthetic provider never opens the camera
    /// (the fixture never taps), and it has no upload closure.
    static func device() -> PlayDeviceCaptureCoordinator {
        let owner = session
        let provider = PlaySyntheticDeviceProvider(supported: [.photo]) { _, _ in .unavailable }
        return PlayDeviceCaptureCoordinator(provider: provider, current: {
            try? PlayDeviceContext(session: owner, scope: .activity(41), nodeID: ParityShotsData.nodeID)
        })
    }
}

@MainActor private struct ParityShotsGameHost: View {
    let kind: PlayKitScreenKind
    @State private var model: PlayAdvancedCoordinator
    @State private var device: PlayDeviceCaptureCoordinator?

    init(kind: PlayKitScreenKind, segment: PlayWireValue) {
        self.kind = kind
        _model = State(initialValue: ParityShotsAdvanced.model(key: kind.rawValue, segment: segment))
        _device = State(initialValue: kind == .photoCheck ? ParityShotsAdvanced.device() : nil)
    }

    var body: some View {
        NavigationStack { PlayKitScreen(model: model, kind: kind, device: device) }
            .task { await model.start() }
    }
}

/// UG-01 hangman as the advanced panel mounts it (`PlayAdvancedView` `.hangman`): the real view on the
/// `playKit.hangman` segment, on the qadark stage. The write closure does nothing; the fixture never taps.
@MainActor private struct ParityShotsHangmanHost: View {
    @State private var model: PlayAdvancedCoordinator

    init() {
        _model = State(initialValue: ParityShotsAdvanced.model(key: "hangman", segment: ParityShotsData.hangman))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let segment = model.state?.playKit["hangman"], segment.object != nil {
                    PlayKitHangmanView(projection: PlayKitHangmanProjection(segment: segment), enabled: model.canInteract,
                                       submit: { _ in }, segment: segment, nodeID: model.state?.nodeID)
                        .padding()
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, CYSpacing.xxl)
                }
            }
            .nativeGameStageSurface(.qadark)
            .navigationTitle(Text("playkit.kind.hangman"))
            .navigationBarTitleDisplayMode(.inline)
        }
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

// MARK: - G11-club screenshot hosts (`shots-club_*`)

@MainActor private struct ParityShotsClubHomeHost: View {
    @StateObject private var reader = ClubFixtureReader(scenario: .owner)
    var body: some View {
        NavigationStack {
            ClubHomeView(reader: reader, community: try? ClubCommunityFixture.context())
        }
    }
}

@MainActor private struct ParityShotsClubDetailHost: View {
    @StateObject private var reader = ClubFixtureReader(scenario: .owner)
    var body: some View {
        NavigationStack {
            ClubDetailView(id: 81, reader: reader, community: try? ClubCommunityFixture.context())
        }
    }
}

@MainActor private struct ParityShotsClubCoopListHost: View {
    @StateObject private var reader = CooperationFixtureReader(scenario: .content)
    var body: some View {
        NavigationStack {
            CooperationBrowserView(reader: reader)
        }
    }
}

@MainActor private struct ParityShotsClubCoopInviteDetailHost: View {
    @StateObject private var reader = CooperationFixtureReader(scenario: .content)
    var body: some View {
        NavigationStack {
            CooperationInviteDetailView(key: CooperationInviteKey(id: 71, direction: .received), reader: reader)
        }
    }
}

@MainActor private struct ParityShotsClubTeamHost: View {
    let invitation: String?
    @State private var env = try? TeamFixtureEnvironment(scenario: .content)
    var body: some View {
        NavigationStack {
            if let env {
                if let code = invitation {
                    TeamDetailView(lookup: .invitation(code), coordinator: env.makeCoordinator(), makeCoordinator: { env.makeCoordinator() })
                } else {
                    TeamDetailView(lookup: .id(4101), coordinator: env.makeCoordinator(), makeCoordinator: { env.makeCoordinator() })
                }
            }
        }
    }
}
#endif
