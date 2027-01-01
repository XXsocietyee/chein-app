import CheinDesign
import CheinRoute
import Foundation
import L22StoryRun
import Observation
import SRCore
import SRQuestions
import SRStory
import SwiftUI

// 掷骰的一局在真的游玩里怎么摆：骰子问 `RunStore`，走站、到站、答题还是现有的那一套（`L19Session`、`L19QuestionDesk`）。
// 明确没开掷骰的故事也用站卡、回看和全屏题。还不知道开没开时不先露正文。

/// 主机只引 `L19Games` 就能写那三个方法，不用再引 `SRCore`。
public typealias L19RunRequest = RunRequest

/// 某一站此刻在哪。`bearing`：手机正前方的哪边，度，顺时针。
public struct L19StopSpot: Sendable, Equatable {
    public var meters: Int?, bearing: Double?, latitude: Double, longitude: Double
    /// 玩家在哪，和站点同一套坐标。没有定位是 nil。
    public var player: Point?
    /// 手机朝着哪边：度，正北是 0。
    public var heading: Double?
    public struct Point: Sendable, Equatable {
        public var latitude: Double, longitude: Double
        public init(latitude: Double, longitude: Double) { self.latitude = latitude; self.longitude = longitude }
    }
    public init(meters: Int?, bearing: Double?, latitude: Double, longitude: Double, player: Point? = nil, heading: Double? = nil) {
        self.meters = meters; self.bearing = bearing; self.latitude = latitude; self.longitude = longitude; self.player = player; self.heading = heading
    }
}

/// 页面出现叫 `start`，走时叫 `stop`。`read` 给服务器的站点编号；站没有坐标是 nil。
public struct L19StopFinder {
    public let start: () -> Void, stop: () -> Void, read: (Int) -> L19StopSpot?
    public var facts: () -> L19StoryFacts = { L19StoryFacts() }
    public var rememberSession: (String?) -> Void = { _ in }
    /// The story switch shares the live account's existing narration preference.
    public var audioPreference: () -> Bool? = { nil }
    public var setAudio: (Bool) -> Void = { _ in }
    public var walkingVoice: (Int?, Bool) -> L19WalkingVoice? = { _, _ in nil }
    public init(start: @escaping () -> Void, stop: @escaping () -> Void, read: @escaping (Int) -> L19StopSpot?) {
        self.start = start; self.stop = stop; self.read = read
    }
}

/// 掷骰接口从现有的主机发出去。换了账号，旧的那一局什么都不再发。
private struct L19RunWire: RunTransport {
    let scope: L19PlayScope, account: String?

    func call(_ request: RunRequest) async throws -> Data {
        guard let body = await send(request) else { throw RunFailure.offline }
        return body
    }

    @MainActor private func send(_ request: RunRequest) async -> Data? {
        guard let data = CheinData.resolve(L19GamesData.self), data.l19AccountKey == account else { return nil }
        return request.method == .get ? await data.l19RunState(scope: scope, request: request) : await data.l19RunSend(scope: scope, request: request)
    }
}

/// 一个账号的一局一个，`RunStore` 跟着它走。
@MainActor @Observable final class L19StoryRunHost: StoryRunSource {
    static let notDone = CheinCopy(zh: "没做成，可以再试", en: "That didn’t go through. Try again")

    let key: String
    let store: RunStore
    let finder: L19StopFinder?
    let outbox = L19QuestionDesk.makeOutbox()
    @ObservationIgnored var lang = CheinLang.zh
    /// 正在用、丢的那一件。
    private(set) var using: StoryThing.Source?

    private var play: L19PlayRead?
    private var tools: StoryToolsRead?
    private var toolStations: [Int] = []
    private var voice: StoryWalkingVoice?
    private var facts: L19StoryFacts { finder?.facts() ?? L19StoryFacts() }
    private var checking: Int?
    /// 取好的题，键是服务器的站点编号。做完也留着：没送到的那份还要从它重发。
    private var desks: [Int: L19OpenQuestion] = [:]
    /// 位置没有通知，两秒看一次，变了才让画面重画。
    private var steps: Int?

    @ObservationIgnored private weak var model: L19Session?
    private let account: String?
    /// 特殊玩法那道题已经走完的站。
    @ObservationIgnored private var played: Set<Int> = []
    /// 刚被退回过一次的站。
    @ObservationIgnored private var returned: Set<Int> = []
    /// 特殊玩法刚做完，还剩基础那一步的站。
    @ObservationIgnored private var unfinished: Int?

    init(scope: L19PlayScope, account: String?, model: L19Session) {
        key = L19StoryToolsPlan.key(account: account, scope: scope)
        self.account = account; self.model = model
        var run = RunScope(topicId: "", pet: model.livePlay?.pet.flatMap(Pet.init(rawValue:)) ?? .peng)
        switch scope {
        case .topic(let id): run.topicId = String(id)
        case .activity(let id): run.activityId = String(id)
        }
        store = RunStore(service: RemoteRunService(scope: run, transport: L19RunWire(scope: scope, account: account)))
        finder = CheinData.resolve(L19GamesData.self)?.l19StopFinder(scope: scope)
    }

    @ObservationIgnored fileprivate var prepared = false
    func consumeTicketRead() -> Bool {
        defer { prepared = false }
        return prepared && isCurrent
    }

    fileprivate var isCurrent: Bool {
        guard let data = CheinData.resolve(L19GamesData.self), data.l19SignedIn,
              let model, let scope = L19PlayScope.from(params: model.routeParams) else { return false }
        return data.l19AccountKey == account && model.liveAccount == account
            && key == L19StoryToolsPlan.key(account: account, scope: scope)
    }

    enum Answer: Equatable { case dice, plain, unknown }

    /// 这一局开没开掷骰。接口不在（404）、说没开，都是没开；没送到、服务器出错是不知道，不能当没开。
    var answer: Answer {
        switch (store.snapshot, store.failure) {
        case (.on?, _): .dice
        case (.off?, _): .plain
        // 回来的不是我们的格式：接口还没上。开过掷骰的局不会没有接口，是中间那一段坏了。
        case (nil, .unreadable?): Memory.read(key) == true ? .unknown : .plain
        case (nil, .refused(let code, _)?): code.hasPrefix("HTTP_5") || code == "HTTP_429" || code == "HTTP_408" ? .unknown : .plain
        case (nil, _): .unknown
        }
    }

    /// 上一次问到的。没开过的主题下次不用等；开过的断网也不会先露正文。
    enum Memory {
        private static func name(_ key: String) -> String { "l19.dice." + key }
        static func read(_ key: String, in defaults: UserDefaults = .standard) -> Bool? { defaults.object(forKey: name(key)) as? Bool }
        static func save(_ key: String, _ hasDice: Bool, in defaults: UserDefaults = .standard) { defaults.set(hasDice, forKey: name(key)) }
    }

    /// 进一局先问，没问到再问两次。
    func ask(pauses: [Double] = [1, 2]) async -> Answer {
        await store.reload()
        for pause in pauses where answer == .unknown {
            guard (try? await Task.sleep(for: .seconds(pause))) != nil else { return .unknown }
            await store.reload()
        }
        if store.snapshot != nil { Memory.save(key, answer == .dice) }
        return answer
    }

    /// 走完最后一站以后还有结尾那一掷和结局，`completed` 也归这里；重读和断网时留在原地。没报名、换账号、打烊那几页照旧。
    func shows(_ model: L19Session) -> Bool {
        let topic: Int?
        if case .topic(let id) = model.livePlay?.scope { topic = id } else { topic = nil }
        guard StoryTrail.active(topic: topic, carol: facts.carol) else { return false }
        if let read = model.livePlay { return L19Recovery.of(model.state) == nil && [.active, .completed].contains(read.availability) }
        return ["normal", "loading", "error"].contains(model.state)
    }

    // MARK: 站号

    /// 站号是这一站在作者排的全部站里的位置，看不见的站也占着号，而 `L19PlayRead` 里没有它们。
    /// 服务器说过号的（走完的、该去的）照它，别的接着上一站往下数。
    static func numbers(_ stations: [L19PlayStation], run: RunState?) -> [Int: Int] {
        var said: [Int: Int] = [:], out: [Int: Int] = [:], last = 0
        for one in run?.answers ?? [] { if let id = Int(one.nodeId) { said[id] = one.stop } }
        if let road = run?.road, road.now > 0, let id = road.nodeId.flatMap({ Int($0) }) { said[id] = road.now }
        for station in stations {
            last = said[station.id] ?? last + 1
            out[station.id] = last
        }
        return out
    }

    private var numbers: [Int: Int] { Self.numbers(play?.stations ?? [], run: store.run) }
    private func station(_ stop: Int) -> L19PlayStation? {
        let numbers = numbers
        return play?.stations.first { numbers[$0.id] == stop }
    }

    // MARK: 这一页

    var page: StoryRunPage {
        guard let play else { return StoryRunPage(title: "", chapters: []) }
        let run = store.run, numbers = numbers
        var body = play.chapters.filter { chapter in play.stations.contains { $0.chapterID == chapter.id } || chapter.open }
        var ending: StoryEnding?
        if play.availability == .completed {
            // 最后一章没有站，就是走完才开的结局那一章。
            let last = body.last.flatMap { chapter in !chapter.open || play.stations.contains { $0.chapterID == chapter.id } ? nil : chapter }
            if last != nil { body.removeLast() }
            ending = StoryEnding(id: run?.ending?.endingId ?? last.map { String($0.id) } ?? "", name: tools?.ending ?? last?.title ?? "",
                                 blocks: last.map { Self.text($0) } ?? [], perfect: nil)
        }
        var placed = Set<Int>()
        let stations = Dictionary(uniqueKeysWithValues: play.stations.map { ($0.id, $0) })
        var chapters = body.map { chapter in
            let id = String(chapter.id)
            let content = Self.text(chapter) { node in
                guard let station = stations[node], station.chapterID == chapter.id, placed.insert(node).inserted else { return [] }
                return blocks(station, number: numbers[node] ?? 0, chapter: id, run: run)
            }
            return Self.storyChapter(chapter, blocks: content)
        }
        if chapters.isEmpty { chapters = [StoryChapter(id: "0", number: 1, name: play.title, blocks: [])] }
        var at = 0
        for station in play.stations {
            // 没写章的站跟着上一站。
            at = chapters.firstIndex { $0.id == station.chapterID.map { String($0) } } ?? at
            guard !placed.contains(station.id) else { continue }
            chapters[at].blocks += blocks(station, number: numbers[station.id] ?? 0, chapter: chapters[at].id, run: run)
        }
        let echoes = run?.echo ?? []
        let said = { (echo: RunState.Echo) in StorySaid(text: echo.text, after: echo.after.joined(separator: "\n")) }
        var page = StoryRunPage(title: play.title, facts: [StoryFact(.stops, Double(play.stations.count))],
                            firstStop: play.stations.first.map {
                                StoryFirstStop(name: $0.name, address: facts.stops[$0.id]?.hidden == false ? $0.address : "")
                            },
                            chapterImages: body.compactMap(\.pictureURL), summary: play.summary, chapters: chapters, ending: ending,
                            said: echoes.last { $0.stop != 0 }.map(said), sideSaid: echoes.last { $0.stop == 0 }.map(said),
                            isFinished: play.availability == .completed, account: account, run: run?.sessionId ?? facts.session ?? tools?.sessionID,
                            card: StoryCardExtras(date: run?.card?.completedAt, chapters: chapters.map { $0.readable ? $0.name : "" }), tools: toolsRead)
        page.routeStops = play.stations.filter { !$0.skipped }.map { station in
            SRRouteStop(id: station.id, name: RunPassport.place(station.name),
                        latitude: station.place?.latitude, longitude: station.place?.longitude,
                        isDone: station.done, hasRoll: numbers[station.id] == run?.place.afterStop && run != nil)
        }
        return page
    }

    private static func text(_ chapter: L19PlayChapter, station: (Int) -> [StoryBlock] = { _ in [] }) -> [StoryBlock] {
        guard chapter.open else { return [] }
        let cover = chapter.pictureURL.map {
            StoryBlock(id: StoryWeave.blockID(chapter: String(chapter.id), key: "picture"),
                       kind: .image($0, alt: chapter.title ?? "", aspect: 4.0 / 3))
        }
        return L19ChapterFlow.blocks(chapter: String(chapter.id), entries: chapter.entries,
                                     fallback: chapter.pieces, cover: cover, station: station)
    }

    // 与 buildChapterCards 一致，章名来自游玩数据。正文和回看各自检查是否已开。
    private static func storyChapter(_ chapter: L19PlayChapter, blocks: [StoryBlock]) -> StoryChapter {
        var result = StoryChapter(id: String(chapter.id), number: chapter.number, name: chapter.title ?? "", blocks: blocks)
        result.readable = chapter.open
        return result
    }

    private func blocks(_ station: L19PlayStation, number: Int, chapter: String, run: RunState?) -> [StoryBlock] {
        func block(_ key: String, _ kind: StoryBlock.Kind) -> StoryBlock { StoryBlock(id: StoryWeave.blockID(chapter: chapter, key: "\(station.id).\(key)"), kind: kind) }
        let stop = block("stop", .stop(StoryStop(id: number, name: station.name, state: state(station, number: number, run: run))))
        // 做完以前，这一站自己的话由 `stopExtra` 在到了以后说。
        guard station.done else { return [stop] }
        return [stop] + [("story", station.story), ("passed", station.passed)].compactMap { key, text in L19StoryToolsPlan.clean(text).map { block(key, .text($0)) } }
    }

    private func state(_ station: L19PlayStation, number: Int, run: RunState?) -> StoryStop.State {
        if station.done { return .done(answer(station, number: number, run: run)) }
        if checking == station.id { return .checking }
        if station.locked { return .locked(station.lockReason ?? L19LiveCopy.locked.text(lang)) }
        return desks[station.id] == nil ? .open : .arrived
    }

    /// 服务器存着的那份，只认得出剧情选择的话和站点自己的选项。
    private func answer(_ station: L19PlayStation, number: Int, run: RunState?) -> StoryAnswer {
        let said = (run?.echo ?? []).filter { $0.stop == number }.map { StorySaid(text: $0.text, after: $0.after.joined(separator: "\n")) }
        if !said.isEmpty { return .said(said) }
        guard case .object(let sent)? = run?.answers.first(where: { $0.stop == number })?.payload, case .string(let id)? = sent["optionId"],
              let option = station.options.first(where: { $0.id == id }) else { return .none }
        return .text(option.text)
    }

    func stopExtra(_ stop: StoryStop) -> StoryStopExtra {
        guard let station = station(stop.id) else { return StoryStopExtra() }
        let info = facts
        let wire = info.stops[station.id]
        var detail = StoryStopDetail(number: stop.id, address: L19StoryToolsPlan.clean(station.address))
        detail.addressHidden = wire?.hidden ?? true
        detail.validationMethod = wire?.method
        detail.locationRequired = wire?.required
        detail.runStartMode = info.mode
        detail.pin = station.place.map { StoryGeo(latitude: $0.latitude, longitude: $0.longitude) }
        return StoryStopExtra(detail: detail, lines: L19PlayChapter.paragraphs(station.story))
    }

    // MARK: 读

    func refresh() async {
        guard let model else { return }
        if model.liveQuestion != nil { model.leaveQuestion() }
        // 从后台回来时 `L19ScenePhaseResume` 自己会读一次。两个一起读，先开始的那个会作废、读成不能提交的样子：等它。
        var waited = false
        while !Task.isCancelled, model.backgroundedAt != nil || model.state == "loading" {
            waited = true
            try? await Task.sleep(for: .milliseconds(50))
        }
        // 刚进来，手上那份就是新的。
        if !waited, play != nil || model.livePlay == nil { await read() }
        play = model.livePlay ?? play
        if let id = unfinished {
            unfinished = nil
            await finishBase(id)
        }
        await loadTools()
    }

    private func read() async {
        guard let model else { return }
        if let gate = model.questionGate(0) {
            if case .loaded(let read) = await gate.data.l19Play(scope: gate.scope) { model.hold(read) }
        } else if model.livePlay == nil, L19Recovery.of(model.state) == nil {
            await model.loadLivePlay()
        }
    }

    // MARK: 到站

    func arrive(_ stop: Int) async {
        guard let model, let id = station(stop)?.id, checking == nil else { return }
        checking = id
        defer { checking = nil }
        if model.livePlay == nil { await read() }
        guard model.questionGate(id) != nil, let station = model.liveStation(id) else {
            if L19Recovery.of(model.state) == nil { model.report(Self.notDone, haptic: .warning) }
            return
        }
        if needsWalk(station) { guard await walk(id) else { return } }
        guard let now = model.liveStation(id), !now.done else { return }
        if let open = await open(now) { desks[id] = open } else { openOther(stop) }
    }

    /// 特殊玩法不等到站，先做它；基础那一步才要到站。
    private func needsWalk(_ station: L19PlayStation) -> Bool {
        (!station.kit || played.contains(station.id)) && !station.done && !station.arrived && (station.task == .arrive || station.needsArrival)
    }

    /// 核对到没到。到了（或者到了就算做完）回 true；没到的话已经说过。
    private func walk(_ id: Int) async -> Bool {
        guard let model, let gate = model.questionGate(id) else { return false }
        func isHere() -> Bool { model.liveStation(id).map { $0.arrived || $0.done } ?? false }
        var outcome: L19CommandOutcome?
        if model.livePlay?.submission?.isOpen == true {
            // 上一次还没有结果：先问清楚，没结果只重放原来那一条（同一个编号），不新发。
            await read()
            play = model.livePlay ?? play
            if isHere() { await store.reload(); return true }
            if let now = model.livePlay, let last = now.submission, last.isOpen {
                outcome = now.retryAllowed && last.stationID == id ? await gate.data.l19RetryPending(scope: gate.scope) : .pending(nil)
            }
        }
        if outcome == nil { outcome = await gate.data.l19Arrive(scope: gate.scope, stationID: id) }
        switch outcome {
        case .confirmed(let read)?: model.hold(read)
        case .rejected(let why, let read)?:
            if let read { model.hold(read) }
            model.report(L19LiveCopy.refusal(why, fallback: L19LiveCopy.rejected), haptic: .warning)
        case .pending(let read)?:
            if let read { model.hold(read) }
            model.report(Self.notDone, haptic: .warning)
        case .unavailable(let why)?:
            let words = L19LiveCopy.refusal(why, fallback: L19LiveCopy.unavailable)
            model.report(words, haptic: .warning)
            // 要扫码、没有定位：现有的弹层里能扫、能填现场编号。
            if why == .scanRequired || why == .locationOff {
                model.liveNotice = L19LiveNotice(text: words, failed: true)
                model.liveStop = L19LiveStopRef(id: id)
            }
        case nil: break
        }
        play = model.livePlay ?? play
        await store.reload()
        return isHere()
    }

    /// 特殊玩法做完了：基础那一步是到站的替他核对，别的打开现有的画面。
    private func finishBase(_ id: Int) async {
        guard let model, let station = model.liveStation(id), !station.done else { return }
        if needsWalk(station) { _ = await walk(id) }
        if model.liveStation(id)?.done == false { model.liveStop = L19LiveStopRef(id: id) }
    }

    // MARK: 题

    private func open(_ station: L19PlayStation) async -> L19OpenQuestion? {
        guard let model, let play = model.livePlay,
              case .question(let way) = L19QuestionRoute.of(station, canSubmit: play.canSubmit, kitPlayed: played.contains(station.id)) else { return nil }
        switch await L19QuestionDesk.open(stationID: station.id, source: way, model: model) {
        case .question(let open): return open
        case .kitDone:
            played.insert(station.id)
            if needsWalk(station) { guard await walk(station.id) else { return nil } }
            guard let now = model.liveStation(station.id), !now.done else { return nil }
            return await self.open(now)
        case .old: return way == .kit ? await openByStop(station) : nil
        }
    }

    /// 有掷骰的局，连线、分类按站号逐项判，走 `store`。`l19Question` 只认按站点编号判的那个口子，会说「不能逐项判」，
    /// `L19QuestionDesk.open` 就退回原来的画面；这里照样开，整份还从那张桌子交。
    private func openByStop(_ station: L19PlayStation) async -> L19OpenQuestion? {
        guard store.run != nil, ["match", "classify"].contains(station.questionKit), let model, let gate = model.questionGate(station.id),
              case .loaded(let read) = await gate.data.l19Question(scope: gate.scope, stationID: station.id), !read.unsettled,
              let config = L19QuestionWords.json(read.config),
              let kit = QZKit(read.kit, config: config, id: "\(read.run)-\(station.id).\(read.kit)", title: read.title, canHint: read.canHint),
              kit.passed == nil, [.match, .sorting].contains(kit.question.body.kind) else { return nil }
        let desk = L19QuestionDesk(stationID: station.id, source: .kit, kitName: read.kit, kit: kit, model: model, outbox: outbox, scope: key)
        return L19OpenQuestion(stationID: station.id, source: .kit, kit: kit, judge: nil, scope: key, desk: desk, closesAt: L19OpenQuestion.closing(read.secondsLeft))
    }

    func question(_ stop: Int) -> StoryRunQuestion? {
        guard let id = station(stop)?.id, let open = desks[id] else { return nil }
        return StoryRunQuestion(open.question, missedBefore: open.kit.missedBefore || store.run?.misses["\(stop)"] != nil,
                                passed: open.kit.passed, answer: open.kit.answer, node: String(id))
    }

    func openOther(_ stop: Int) {
        guard let model else { return }
        // 支线没有现有的画面。它不挡结局。
        guard let id = station(stop)?.id else { return model.report(L19StoryMenuCopy.cannot, haptic: .warning) }
        model.liveStop = L19LiveStopRef(id: id)
    }

    func submit(_ stop: Int, _ request: QZSession.Request) async -> QZSubmitResult {
        guard let id = station(stop)?.id, let open = desks[id] else { return .offline }
        let answer = await open.desk.submit(request)
        var trouble = answer.trouble
        switch answer.result {
        case .verdict: returned.remove(id)
        case .offline: break
        case .refused(let retryAt):
            guard trouble == nil, retryAt <= 0 else { break }
            // 新取的那张桌子从头数退回，连着两次要在这里认。
            if returned.insert(id).inserted { await takeAgain(id, open) } else { trouble = "连着两次没收" }
        }
        if let trouble {
            L19QuestionDesk.log(open.kind.rawValue, trouble)
            openOther(stop)
        }
        return answer.result
    }

    /// 题留得久了，服务器那一局可能变了：没收就重新取一次。取不到、换成了别的题，手上这份先留着。
    private func takeAgain(_ id: Int, _ old: L19OpenQuestion) async {
        guard let station = model?.liveStation(id), !station.done, let new = await open(station), new.kit.question.id == old.kit.question.id else { return }
        desks[id] = new
    }

    func hint(_ stop: Int) async -> String? {
        guard let id = station(stop)?.id else { return nil }
        return await desks[id]?.desk.hint()
    }

    func finished(_ stop: Int, _ result: QZFinished) {
        guard let id = station(stop)?.id, let open = desks[id], open.source != .base else { return }
        played.insert(id)
        // 总入口接着会重读，读完再看这一站还剩不剩基础那一步。
        unfinished = id
    }

    // MARK: 距离和方位

    func stopName(_ stop: Int) -> String? { station(stop)?.name }
    func spot(_ stop: Int) -> L19StopSpot? { station(stop).flatMap { finder?.read($0.id) } }
    func metersLeft(_ stop: Int) -> Int? {
        _ = steps
        return spot(stop)?.meters
    }
    func bearing(_ stop: Int) -> Double? { spot(stop)?.bearing }
    /// 这一段路的线手上没有，不为它去请求。
    func radar(_ stop: Int) -> StoryRadarSpot? {
        _ = steps
        if spot(stop) == nil, let point = station(stop)?.place {
            return StoryRadarSpot(player: nil, stop: StoryGeo(latitude: point.latitude, longitude: point.longitude), heading: nil)
        }
        return spot(stop).map { one in
            StoryRadarSpot(player: one.player.map { StoryGeo(latitude: $0.latitude, longitude: $0.longitude) },
                           stop: StoryGeo(latitude: one.latitude, longitude: one.longitude), heading: one.heading)
        }
    }

    func look(active: Bool, covered: Bool) {
        let target = store.run.flatMap { station($0.road.now) } ?? play?.stations.first { !$0.done && !$0.locked && !$0.skipped }
        let now = active ? target.flatMap { finder?.read($0.id)?.meters } : nil
        if !active || covered || play?.availability != .active {
            voice = nil
        } else if toolsRead != nil, let hit = finder?.walkingVoice(target?.id, L19NarrationPlayer.anyPlaying || L19Narrator.shared.caption != nil) {
            voice = hit
        }
        if now != steps { steps = now }
    }

    // MARK: 背包

    /// 现成的那份没有掷骰局的东西，站序也没算看不见的站，这里补上。
    private var toolsRead: StoryToolsRead? {
        guard let tools, let play, toolStations == play.stations.map(\.id),
              var read = L19FinishedPassport.bind(tools, stations: toolStations, numbers: numbers,
                                                  session: facts.session, run: store.run) else { return nil }
        read.pet = .current(run: store.run, picked: play.pet)
        read.walkingVoice = voice
        _ = steps
        if let current = read.current, let node = station(current.id),
           read.run?.road.nodeId.map({ $0 == String(node.id) }) ?? true,
           let fix = spot(current.id), fix.player != nil {
            read.roadMeters = fix.meters
        }
        return read
    }

    private func loadTools() async {
        guard let play else { return }
        finder?.rememberSession(store.run?.sessionId)
        let desk = L19StoryToolsDesk.shared
        await desk.load(play, from: CheinData.resolve(L19GamesData.self))
        guard self.play == play else { return }
        guard desk.phase(key) == .ready, let read = desk.read(key) else {
            tools = nil
            toolStations = []
            return
        }
        toolStations = play.stations.map(\.id)
        tools = read
    }

    func act(_ act: StoryToolsAct) async {
        guard using == nil, let model, let play else { return }
        switch act {
        case .use(let one), .drop(let one), .take(let one): using = one
        case .recover, .reload, .set: break
        }
        defer { using = nil }
        if let run = act.run {
            guard await store.send(run) else { return model.report(L19StoryMenuCopy.cannot, haptic: .warning) }
            switch store.failure {
            case nil: break
            case .refused(_, let words)?: model.report(L19StoryToolsPlan.clean(words).map { CheinCopy(zh: $0, en: $0) } ?? Self.notDone, haptic: .warning)
            case .offline?, .unreadable?: model.report(Self.notDone, haptic: .warning)
            }
            return
        }
        if case .said(let words) = await L19StoryToolsDesk.shared.send(act, play, to: CheinData.resolve(L19GamesData.self)) { model.report(words, haptic: .warning) }
        tools = L19StoryToolsDesk.shared.read(key) ?? tools
    }
}

/// 取数期间保留票夹。交给正式入口的就是通过 relaunch 校验的 session 和它的故事宿主。
extension L19GamesRoot {
    @MainActor public static func ticketStory(_ params: [String: String]) async throws
        -> (ground: AnyView, page: AnyView, valid: @MainActor () -> Bool)? {
        #if os(iOS)
        guard let data = CheinData.resolve(L19GamesData.self), data.l19SignedIn,
              let scope = L19PlayScope.from(params: params) else { return nil }
        if case .topic(let id) = scope, !StoryTrail.active(topic: id, carol: false) { return nil }
        let account = data.l19AccountKey
        let model = L19Session(pageID: "play-session", state: "normal", params: params)
        await model.resumeLive(.relaunch)
        try Task.checkCancellation()
        guard data.l19SignedIn, account == data.l19AccountKey else { throw CancellationError() }
        if model.state == "error" || model.state == "loading" { throw URLError(.cannotLoadFromNetwork) }
        guard model.liveRun, let play = model.livePlay, play.mode == .story else { return nil }
        let host = L19StoryRunHost(scope: scope, account: account, model: model)
        guard host.shows(model) else { return nil }
        _ = await host.ask()
        try Task.checkCancellation()
        guard host.isCurrent else { throw CancellationError() }
        guard host.store.snapshot != nil else { throw URLError(.badServerResponse) }
        await host.refresh()
        try Task.checkCancellation()
        guard host.isCurrent, host.shows(model), !host.page.chapters.isEmpty else { throw CancellationError() }
        model.ticketStory = host
        host.prepared = true
        let look = L19QuestionLook.look(play.lookFamily ?? model.look.family)
        let palette = L19QuestionLook.palette(play.lookPalette ?? model.look.palette, look: look)
        let ground = StoryScreenBackdrop(look: look, palette: palette)
            .background(StorySkin(look, palette).ground).ignoresSafeArea()
        let page = L19GamesRoot(session: model).cheinPageMarker("play-session")
        return (AnyView(ground), AnyView(page), { host.isCurrent })
        #else
        return nil
        #endif
    }
}

// MARK: - 界面

/// 走站回复决定是否能进故事，掷骰回复决定故事里有没有骰子。
/// 老页面一出来就是站点和正文，所以答复没到以前先不放它。
struct L19StoryRunFork: ViewModifier {
    enum Shows: Equatable { case dice, plain, waiting, failed }

    @EnvironmentObject private var model: L19Session
    @State private var host: L19StoryRunHost?
    @State private var said: L19StoryRunHost.Answer?
    @State private var round = 0

    private struct Ask: Equatable {
        var account: String?, scope: L19PlayScope, isReady: Bool, round: Int
        var key: String { L19StoryToolsPlan.key(account: account, scope: scope) }
    }

    private var ask: Ask? {
        guard let data = CheinData.resolve(L19GamesData.self), data.l19SignedIn, let scope = L19PlayScope.from(params: model.routeParams) else { return nil }
        // 主题局和走站一起读；活动局要等走站读到是哪个主题。
        if case .topic = scope { return Ask(account: data.l19AccountKey, scope: scope, isReady: true, round: round) }
        return Ask(account: data.l19AccountKey, scope: scope, isReady: model.livePlay != nil, round: round)
    }

    /// 只有老页面要露正文（`liveRun`）时才拦。读取中、没报名、打烊那几页照旧。
    /// - remembered: 上次问到的。开过的不等答复，直接进飞行；没开过的不等，直接放老页面。
    static func shows(_ answer: L19StoryRunHost.Answer?, remembered: Bool?, liveRun: Bool) -> Shows {
        switch answer {
        case .dice: .dice
        case .plain: .plain
        case .unknown: remembered == false || !liveRun ? .plain : remembered == true ? .dice : .failed
        case nil: remembered == true ? .dice : remembered == false || !liveRun ? .plain : .waiting
        }
    }

    /// 历史缓存、无法解析的响应和没有读到一局，都不能代替服务器的关闭确认。
    static func plainStory(_ snapshot: RunSnapshot?, mode: L19PlayMode?) -> Bool {
        snapshot == .off && mode == .story
    }

    func body(content: Content) -> some View {
        let ask = ask
        let ready = model.ticketStory.flatMap { $0.isCurrent ? $0 : nil }
        let current = ready ?? host
        Group {
            #if canImport(UIKit)
            if let ask {
                let isMine = current?.key == ask.key
                switch Self.shows(isMine ? ready?.answer ?? said : nil, remembered: L19StoryRunHost.Memory.read(ask.key), liveRun: model.liveRun) {
                case .dice:
                    if isMine, let host = current, host.shows(model) { L19StoryRunScreen(host: host).id(host.key) } else { content }
                case .plain:
                    if isMine, let host = current, host.shows(model),
                       Self.plainStory(host.store.snapshot, mode: model.livePlay?.mode),
                       L19FinishedPassport.usesReader(story: model.livePlay?.mode == .story, carol: host.finder?.facts().carol == true,
                           playable: model.liveRun || (model.visibleStory === host && model.state == "loading" && host.isCurrent),
                           completed: model.livePlay?.availability == .completed) {
                        L19StoryRunScreen(host: host).id(host.key)
                    } else { content }
                case .waiting: L19StoryRunWait(retry: nil)
                case .failed: L19StoryRunWait { round += 1 }
                }
            } else {
                content
            }
            #else
            content
            #endif
        }
        .task(id: ask) {
            guard ready == nil, let ask, ask.isReady, host?.key != ask.key || said == .unknown else { return }
            let new = L19StoryRunHost(scope: ask.scope, account: ask.account, model: model)
            let known = L19StoryRunHost.Memory.read(ask.key)
            said = nil; host = new
            let answer = await new.ask()
            guard !Task.isCancelled, host === new else { return }
            // 上次没开，老页面已经放出来了：刚开的掷骰下次进来再用，不把读着的正文盖掉。
            said = known == false && answer == .dice ? .plain : answer
        }
    }
}

#if canImport(UIKit)
/// 等掷骰的答复。和老页面读取中一个样子；一直没问到给一个重来。
private struct L19StoryRunWait: View {
    let retry: (() -> Void)?
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let retry {
                L19Empty(title: L19Copy.gameFailed.text(lang), detail: "", actionTitle: L19Copy.reload.text(lang), action: retry)
                    .padding(.top, CheinSpace.rowHeight)
            } else {
                VStack(spacing: CheinSpace.cardGap) {
                    L19BlockSkeleton(height: CheinSpace.rowHeight * 4)
                    L19BlockSkeleton(height: CheinSpace.rowHeight * 2)
                }
                .padding(CheinSpace.side)
                .padding(.top, CheinSpace.rowHeight)
            }
            CheinBackButton { model.back() }
                .padding(CheinSpace.side)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(.content)
    }
}

private struct L19StoryRunScreen: View {
    let host: L19StoryRunHost
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var phase
    @State private var isBagOpen = false
    @AppStorage(StoryWalkingVoice.preference) private var audioEnabled = true

    var body: some View {
        let look = L19QuestionLook.look(model.livePlay?.lookFamily ?? model.look.family)
        let palette = L19QuestionLook.palette(model.livePlay?.lookPalette ?? model.look.palette, look: look)
        StoryRunView(source: host, store: host.store, look: look, palette: palette, picked: model.livePlay?.pet, outbox: host.outbox,
                     obscured: isBagOpen || model.sheet != nil || model.liveStop != nil,
                     bagOpen: isBagOpen || model.sheet == .bag,
                     actions: StoryRunActions(leave: { model.leaveGame() }, menu: { model.sheet = .tools }, map: openMap, notice: { model.report($0) }, home: openWallet, bag: { isBagOpen = true }))
            .disabled(model.state == "loading")
            .cheinHidesSystemBar()
            .cheinHidesSystemBack()
            .sheet(isPresented: $isBagOpen) {
                StoryToolsSheet(kind: .bag, data: host.page.tools, busy: host.using, onClose: { isBagOpen = false }) { act in
                    if act == .recover { isBagOpen = false } else { Task { await host.act(act) } }
                }
                .environment(\.storySkin, StorySkin(look, palette))
                .overlay(alignment: .bottom) { L19OutcomeBanner().environmentObject(model).allowsHitTesting(false) }
            }
            .background {
                Color.clear.sheet(item: $model.liveStop, onDismiss: stopClosed) { L19StoryRunOther(stationID: $0.id).environmentObject(model) }
            }
            .onChange(of: host.store.run?.sessionId, initial: true) { _, id in host.finder?.rememberSession(id) }
            .onAppear {
                model.visibleStory = host
                if let saved = host.finder?.audioPreference() { audioEnabled = saved }
                model.narration = audioEnabled
                model.narratorLang = lang
                model.syncNarrator()
            }
            .onChange(of: audioEnabled) { _, enabled in
                model.narration = enabled
                host.finder?.setAudio(enabled)
                if enabled { model.syncNarrator() }
                else { L19Narrator.shared.sync(run: nil, enabled: false, lang: lang) }
            }
            .onChange(of: lang, initial: true) { _, now in host.lang = now }
            .onChange(of: phase, initial: true) { _, now in if now == .active { host.finder?.start() } else { host.finder?.stop() } }
            .onDisappear {
                if model.visibleStory === host { model.visibleStory = nil }
                host.finder?.stop()
            }
            .task(id: phase) {
                guard phase == .active else { host.look(active: false, covered: true); return }
                while !Task.isCancelled {
                    host.look(active: phase == .active, covered: isBagOpen || model.sheet != nil || model.liveStop != nil)
                    try? await Task.sleep(for: .seconds(2))
                }
            }
    }

    private func openWallet() {
        host.finder?.stop()
        L19Narrator.shared.sync(run: nil, enabled: false, lang: lang)
        model.go("ticket-wallet")
    }

    private func openMap(_ stop: Int) {
        #if canImport(MapKit)
        if let spot = host.radar(stop)?.stop {
            return L19GameMaps.openInAppleMaps(L19MapStop(latitude: spot.latitude, longitude: spot.longitude, name: host.stopName(stop)))
        }
        #endif
        model.report(L19StoryMenuCopy.cannot, haptic: .warning)
    }

    /// 弹层里到了站，会留着「接着进题」，那是老页面用的；这里重读以后点那一站进新画面。
    private func stopClosed() {
        model.leaveQuestion()
        Task {
            await host.store.reload()
            await host.refresh()
        }
    }
}

/// 新题面做不了的站，用现有的画面。先后同 `L19LivePlay` 的弹层。
private struct L19StoryRunOther: View {
    @State private var showsStation = false
    let stationID: Int
    @EnvironmentObject private var model: L19Session

    var body: some View {
        let station = model.liveStation(stationID)
        if station?.fork == true, station?.done == false, !showsStation {
            L19StoryForkCard(stationID: stationID) { exit in
                switch exit {
                case .closed: model.liveStop = nil
                case .stationPage: showsStation = true
                }
            }
            .presentationDetents([.large])
        } else if showsStation || station?.kit == true || station?.task == .other, let page = model.liveStationPage(stationID) {
            L19LiveKitSheet(page: page).presentationDetents([.large])
        } else {
            L19LiveStopSheet(stationID: stationID)
                .environment(\.cheinSystemBack, false)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}
#endif
