import Foundation
import CheinRoute
import CheinDesign

// ui-1 live-report: live data for the 本局战报 page (`journey-report`, `JourneyReportPage`).
//
// The app registers `JourneyReportData` (App/CheinDataL05JourneyReportLive.swift). It reads what the older
// `App/JourneyReportViews.swift` reads, through the same Core clients:
//   head    `JourneyLoopSource.report` → `PlayerJourneyProjection.report`      (GET /api/play/player-journey/report)
//   memory  `JourneyLoopSource.memory` → `PlayerJourneyProjection.memory`      (本局回忆, the stop times)
//   play    `PlayExperienceService.nodes`                                      (stop coordinates + own route state)
//   nearby  `ProductionPlayFinishRouteReader` + `PlayFinishRouteCard.pick`     (only when `finishNearbyRoute` is on)
// Each part loads alone and fails alone. The head (title + three numbers) never waits for the others.
// A value the server does not send stays nil and is left out of the page. Nothing here is a sample.

/// Which run the page shows. Built only from the page's own link params; ids are plain decimal ids.
public struct JourneyReportAsk: Hashable, Sendable {
    public var activityID: String?
    public var topicID: String?
    public var runID: String?

    public init(activityID: String? = nil, topicID: String? = nil, runID: String? = nil) {
        self.activityID = activityID
        self.topicID = topicID
        self.runID = runID
    }

    /// The link params this page reads (`journey-report?activityId=…&topicId=…&runId=…`). batch 28: `registrationId`
    /// only opens 同行席位 (journey-seats); it never selects the run.
    public static let paramKeys = ["activityId", "topicId", "runId", "registrationId"]

    /// Only the keys this page reads; the hosted root passes these through.
    public static func params(_ raw: [String: String]) -> [String: String] {
        raw.filter { paramKeys.contains($0.key) }
    }

    /// Nil when the link names neither an activity nor a topic (the page's `missing-param` state).
    /// An id that is not a plain decimal id drops the whole ask rather than reading another run.
    public static func from(_ params: [String: String]) -> JourneyReportAsk? {
        var ask = JourneyReportAsk()
        for (key, value) in params where key != "registrationId" {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            guard isID(trimmed) else { return nil }
            switch key {
            case "activityId": ask.activityID = trimmed
            case "topicId": ask.topicID = trimmed
            case "runId": ask.runID = trimmed
            default: break
            }
        }
        guard ask.activityID != nil || ask.topicID != nil else { return nil }
        return ask
    }

    /// Same rule as Core `JourneyLoopSource.isID`: 1–19 digits, no leading zero.
    static func isID(_ value: String) -> Bool {
        guard (1...19).contains(value.utf8.count), value.utf8.first != 48 else { return false }
        return value.utf8.allSatisfy { (48...57).contains($0) }
    }
}

/// Why a part did not load. The raw value is the page state it shows (`CheinLoad.failed(message:)`).
public enum JourneyReportFailure: String, Sendable, CaseIterable {
    case signedOut = "signed-out"
    case missing = "missing-param"
    case gone = "gone"
    case noPermission = "no-permission"
    case error = "error"
    /// This build cannot read runs (outside the China market): no retry.
    case unavailable = "unavailable"

    /// A refused run with the server's sentence behind its state. Only a Chinese sentence travels: a code or an empty
    /// answer leaves the page's own line.
    public static func refused(_ sentence: String?) -> String {
        guard let line = L05ServerLine.chinese(sentence) else { return noPermission.rawValue }
        return noPermission.rawValue + separator + line
    }

    /// The server's sentence of `refused(_:)`; nil for every other message.
    public static func refusal(_ message: String) -> String? {
        let head = noPermission.rawValue + separator
        guard message.hasPrefix(head) else { return nil }
        return String(message.dropFirst(head.count))
    }

    private static let separator = ":"

    /// Unknown messages read as `error`.
    public static func state(_ message: String) -> String {
        if refusal(message) != nil { return noPermission.rawValue }
        return (JourneyReportFailure(rawValue: message) ?? .error).rawValue
    }
}

// MARK: - Head (report)

public struct JourneyReportLiveNode: Sendable, Equatable {
    public enum Assist: String, Sendable { case skipped, revealed }
    public var id: String
    public var name: String?
    public var assist: Assist?
    /// Nil: this stop is not scored (never 0).
    public var score: Int?
    /// The player's own photo at this stop (https only; anything else is dropped by the mapping).
    public var photoURL: String?

    public init(id: String, name: String?, assist: Assist?, score: Int?, photoURL: String?) {
        self.id = id
        self.name = name
        self.assist = assist
        self.score = score
        self.photoURL = photoURL
    }
}

public struct JourneyReportLive: Sendable, Equatable {
    public enum Result: String, Sendable { case cleared, assisted, ended, inProgress, notStarted }

    /// The account this report was read for. The page drops it when the signed-in account changes.
    public var account: String
    public var legacy: Bool
    public var result: Result?
    public var finished: Bool
    public var inProgress: Bool
    public var dateText: String?
    /// "3/5" as the server projection writes it.
    public var nodesText: String?
    public var elapsedText: String?
    public var score: Int?
    public var rank: Int?
    /// "-30" (only when scored and above 0).
    public var penaltyText: String?
    public var backpackItems: Int?
    public var runID: String?
    public var activityID: String?
    public var topicID: String?
    public var nodes: [JourneyReportLiveNode]
    /// The public topic link (`PlayerJourneyShare.url`); nil hides Share.
    public var shareURL: URL?
    /// When the run finished (`completedAt`, else `endedAt`, as the server sent it). Formatted on the phone in the
    /// page's language; `dateText` (server text, Chinese) is used only when this is nil.
    public var finishedAt: Date?

    public init(
        account: String, legacy: Bool, result: Result?, finished: Bool, inProgress: Bool,
        dateText: String?, nodesText: String?, elapsedText: String?, score: Int?, rank: Int?,
        penaltyText: String?, backpackItems: Int?, runID: String?, activityID: String?, topicID: String?,
        nodes: [JourneyReportLiveNode], shareURL: URL?, finishedAt: Date? = nil
    ) {
        self.account = account
        self.legacy = legacy
        self.result = result
        self.finished = finished
        self.inProgress = inProgress
        self.dateText = dateText
        self.nodesText = nodesText
        self.elapsedText = elapsedText
        self.score = score
        self.rank = rank
        self.penaltyText = penaltyText
        self.backpackItems = backpackItems
        self.runID = runID
        self.activityID = activityID
        self.topicID = topicID
        self.nodes = nodes
        self.shareURL = shareURL
        self.finishedAt = finishedAt
    }
}

// MARK: - Memory (本局回忆)

public struct JourneyReportLiveMoment: Sendable, Equatable {
    public var id: String
    public var dayText: String?
    /// The stop's name; the ruler takes its time by this name (`JourneyReportRoute.timed(by:)`).
    public var place: String?
    public var timeText: String?
    public var text: String?
    public var pictureURL: URL?

    public init(id: String, dayText: String?, place: String?, timeText: String?, text: String?, pictureURL: URL?) {
        self.id = id
        self.dayText = dayText
        self.place = place
        self.timeText = timeText
        self.text = text
        self.pictureURL = pictureURL
    }
}

public struct JourneyReportLiveMemory: Sendable, Equatable {
    public var participants: Int?
    public var moments: [JourneyReportLiveMoment]

    public init(participants: Int?, moments: [JourneyReportLiveMoment]) {
        self.participants = participants
        self.moments = moments
    }
}

// MARK: - Play (stop coordinates + own choices)

public struct JourneyReportLiveStop: Sendable, Equatable {
    public var nodeID: Int
    public var name: String?
    public var latitude: Double?
    public var longitude: Double?

    public init(nodeID: Int, name: String?, latitude: Double?, longitude: Double?) {
        self.nodeID = nodeID
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct JourneyReportLiveChoice: Sendable, Equatable {
    public var fromNodeID: Int
    public var toNodeID: Int
    /// `PlayBranchHistoryTime.displayText` as the server sent it.
    public var at: String?

    public init(fromNodeID: Int, toNodeID: Int, at: String?) {
        self.fromNodeID = fromNodeID
        self.toNodeID = toNodeID
        self.at = at
    }
}

public struct JourneyReportLiveTrackPoint: Sendable, Equatable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct JourneyReportLivePlay: Sendable, Equatable {
    public var topicName: String?
    public var stops: [JourneyReportLiveStop]
    /// The signed-in player's own `PlayRouteState.decisionLog` (the route-state read is per account). Empty when
    /// the run kept none, or when the route state belongs to another run than the report.
    public var choices: [JourneyReportLiveChoice]
    /// The saved walking track of this run, oldest first. The app has no such read for a play run today, so the
    /// provider leaves it empty; the line then falls back to a walking route between the stops.
    public var track: [JourneyReportLiveTrackPoint]
    /// The walked distance the server reports; nil today (no field in the report).
    public var walkedMeters: Double?

    public init(topicName: String?, stops: [JourneyReportLiveStop], choices: [JourneyReportLiveChoice],
                track: [JourneyReportLiveTrackPoint] = [], walkedMeters: Double? = nil) {
        self.topicName = topicName
        self.stops = stops
        self.choices = choices
        self.track = track
        self.walkedMeters = walkedMeters
    }
}

/// Whether the route state's choices belong to the report's run. In the backend both ids are
/// `topic_route_session.id` (`PlayerRunReportApplication`: `vo.setRunId(session.getId())`;
/// `TopicRouteRuntimeServiceImpl`: `view.setSessionId(session.getId())`), so they are compared as the same id.
/// Both must be present and equal: a report without a run id (a theme record) never shows a session's choices.
public enum JourneyReportOwnRun {
    public static func matches(sessionID: Int?, runID: String?) -> Bool {
        guard let sessionID, let runID = runID?.trimmingCharacters(in: .whitespacesAndNewlines), !runID.isEmpty else { return false }
        return String(sessionID) == runID
    }
}

// MARK: - Nearby (附近还有一条)

public struct JourneyReportLiveNearby: Sendable, Equatable {
    public var activityID: Int
    public var title: String?
    public var coverURL: String?
    public var distanceMeters: Double?

    public init(activityID: Int, title: String?, coverURL: String?, distanceMeters: Double?) {
        self.activityID = activityID
        self.title = title
        self.coverURL = coverURL
        self.distanceMeters = distanceMeters
    }
}

// MARK: - Provider

@MainActor public protocol JourneyReportData: AnyObject {
    /// The signed-in account id, nil when signed out. A loaded report for another account is never shown.
    var journeyReportAccount: String? { get }

    /// Counts the changes of the signed-in account; read in the page's body (Observation). A report link can open the
    /// app before the saved sign-in is back: the page then stands on 登录后查看战报 and reads again when it changes.
    var journeyReportAccountEpoch: Int { get }

    /// The head: result, numbers, rows and the stop list. `.failed(message:)` carries a `JourneyReportFailure`.
    func journeyReport(_ ask: JourneyReportAsk) async -> CheinLoad<JourneyReportLive>

    /// 本局回忆 for the run the head answered with (`runID`). `.empty` = no moments.
    func journeyReportMemory(_ ask: JourneyReportAsk, runID: String?) async -> CheinLoad<JourneyReportLiveMemory>

    /// Stop coordinates and the player's own choices for this run. `.failed` / `.empty` → no map, no 你走过的路.
    func journeyReportPlay(_ ask: JourneyReportAsk, runID: String?) async -> CheinLoad<JourneyReportLivePlay>

    /// One nearby route, or nil (feature off, nothing open, failed). Called only for a finished run.
    func journeyReportNearby(_ ask: JourneyReportAsk, report: JourneyReportLive, play: JourneyReportLivePlay?) async -> JourneyReportLiveNearby?

    /// The link 分享 hands over, issued on the player's tap (it carries a referral token, as the settle's); the public
    /// topic link when none can be issued. Nil when the report has no link or the account changed meanwhile.
    func journeyReportShareLink(_ report: JourneyReportLive) async -> String?
}

public extension JourneyReportData {
    /// A provider whose account never changes while a page is open (samples, tests).
    var journeyReportAccountEpoch: Int { 0 }

    /// Samples and tests issue nothing: the report's own public link.
    func journeyReportShareLink(_ report: JourneyReportLive) async -> String? { report.shareURL?.absoluteString }
}

// MARK: - Mapping (live values → the page's own models)

/// One photo of the full-screen viewer; `id` is the stop's place in the report (two stops may share one picture).
struct JourneyReportStopPhoto: Identifiable, Equatable {
    let id: Int
    let name: CheinCopy
    let url: URL
}

enum JourneyReportLiveMapping {
    static func text(_ raw: String?) -> String? {
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    static func copy(_ raw: String?) -> CheinCopy? {
        text(raw).map { CheinCopy(zh: $0, en: $0) }
    }

    static func https(_ raw: String?) -> String? {
        guard let value = text(raw), let url = URL(string: value), url.scheme == "https", url.host?.isEmpty == false else { return nil }
        return value
    }

    /// A stop photo the page can show: https only. DEBUG builds also take `samplePhotoPrefix` + a CheinAssets name,
    /// which only the `journey-report@live` picture sample sends; a Release build has no such path.
    static func photo(_ raw: String?) -> String? {
        #if DEBUG
        if let value = text(raw), value.hasPrefix(samplePhotoPrefix) {
            let name = String(value.dropFirst(samplePhotoPrefix.count))
            return name.isEmpty ? nil : name
        }
        #endif
        return https(raw)
    }

    /// The stops of the run whose photo the viewer can open, in the report's order (MP `previewNodePhoto`: the photo
    /// tapped, then the others by swiping). A row opens the viewer only where its stop is in here.
    static func photos(_ report: JourneyReportLive?) -> [JourneyReportStopPhoto] {
        (report?.nodes ?? []).enumerated().compactMap { index, node in
            guard let raw = https(node.photoURL), let url = URL(string: raw) else { return nil }
            return JourneyReportStopPhoto(id: index, name: copy(node.name) ?? stopName(index), url: url)
        }
    }

    static func stopName(_ index: Int) -> CheinCopy {
        CheinCopy(zh: "第 \(index + 1) 站", en: "Stop \(index + 1)")
    }

    #if DEBUG
    /// `journey-report@live` only: marks a bundled CheinAssets picture in place of a stop's https photo.
    static let samplePhotoPrefix = "chein-asset:"
    #endif

    /// The date line: the real finish time formatted in both languages ("12月10日" / "Dec 10"), else the server's
    /// `dateText` as it is (never parsed), else nil.
    static func date(_ report: JourneyReportLive, timeZone: TimeZone = .current) -> CheinCopy? {
        guard let at = report.finishedAt else { return copy(report.dateText) }
        func day(_ locale: String) -> String {
            let formatter = DateFormatter()
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.locale = Locale(identifier: locale)
            formatter.timeZone = timeZone
            formatter.setLocalizedDateFormatFromTemplate("MMMd")
            return formatter.string(from: at)
        }
        return CheinCopy(zh: day("zh-Hans"), en: day("en_US"))
    }

    /// The page state for a loaded head: in-progress / legacy / normal.
    static func state(_ report: JourneyReportLive) -> String {
        if unfinished(report) { return "in-progress" }
        if report.legacy { return "legacy" }
        return "normal"
    }

    /// The run has not ended: also a report opened before the play began (未开始), which stood on the finished page
    /// with 分享 and no 刷新结果. A server state the app does not know is not guessed.
    static func unfinished(_ report: JourneyReportLive) -> Bool {
        if report.inProgress { return true }
        guard !report.finished, !report.legacy else { return false }
        return report.result == .notStarted || report.result == .inProgress
    }

    static func kind(_ assist: JourneyReportLiveNode.Assist?) -> CheinCopy? {
        switch assist {
        case .skipped: return CheinCopy(zh: "已跳过", en: "Skipped")
        case .revealed: return CheinCopy(zh: "已揭晓", en: "Revealed")
        case nil: return nil
        }
    }

    /// Stops in the report's order, with coordinates from the play read (matched by node id) and photos from the
    /// report; times from the memory timeline. Nil when the report has no stop.
    static func route(report: JourneyReportLive, play: JourneyReportLivePlay?, memory: JourneyReportLiveMemory?) -> JourneyReportRoute? {
        guard !report.nodes.isEmpty else { return nil }
        var located: [String: JourneyReportLiveStop] = [:]
        for stop in play?.stops ?? [] where located[String(stop.nodeID)] == nil { located[String(stop.nodeID)] = stop }
        let stops: [JourneyReportStop] = report.nodes.enumerated().map { index, node in
            let play = located[node.id]
            let name = copy(node.name) ?? copy(play?.name) ?? CheinCopy(zh: "第 \(index + 1) 站", en: "Stop \(index + 1)")
            return JourneyReportStop(
                id: node.id, name: name, kind: kind(node.assist), score: node.score,
                point: point(play?.latitude, play?.longitude), time: nil, photo: photo(node.photoURL)
            )
        }
        let track = (play?.track ?? []).compactMap { point($0.latitude, $0.longitude) }
        var route = JourneyReportRoute(stops: stops, track: track, walkedMeters: play?.walkedMeters)
        if let moments = memory?.moments {
            route = route.timed(by: moments.compactMap { moment in
                text(moment.place).map { (place: $0, time: text(moment.timeText)) }
            })
        }
        return route
    }

    /// A coordinate the map can draw: both values, finite, in range, and not the 0,0 placeholder.
    static func point(_ latitude: Double?, _ longitude: Double?) -> JourneyReportPoint? {
        guard let latitude, let longitude, latitude.isFinite, longitude.isFinite,
              (-90...90).contains(latitude), (-180...180).contains(longitude),
              !(latitude == 0 && longitude == 0) else { return nil }
        return JourneyReportPoint(latitude, longitude)
    }

    /// C1 + C2. Choices only from the player's own log, with the play read's stop names, their times in `zone` (the
    /// phone's); nearby only when the provider found one.
    static func extras(play: JourneyReportLivePlay?, nearby: JourneyReportLiveNearby?,
                       zone: TimeZone = CheinZone.player) -> JourneyReportExtras? {
        var names: [Int: CheinCopy] = [:]
        for stop in play?.stops ?? [] { if let name = copy(stop.name), names[stop.nodeID] == nil { names[stop.nodeID] = name } }
        let choices = JourneyReportChoice.rows((play?.choices ?? []).map { ($0.fromNodeID, $0.toNodeID, $0.at) }, names: names, zone: zone)
        let card = nearby.flatMap { live -> JourneyReportNearby? in
            JourneyReportNearby.shown(featureOn: true, card: JourneyReportNearby(
                activityID: live.activityID, title: text(live.title), cover: https(live.coverURL),
                distanceMeters: live.distanceMeters, origin: .lastStop
            ))
        }
        guard !choices.isEmpty || card != nil else { return nil }
        return JourneyReportExtras(choices: choices, nearby: card)
    }

    /// 完成节点 · 用时 · 解谜分. Each one only when the server sent it.
    static func numbers(_ report: JourneyReportLive) -> [JourneyReportNumber] {
        var items: [JourneyReportNumber] = []
        if let nodes = text(report.nodesText) {
            items.append(JourneyReportNumber(value: nodes.replacingOccurrences(of: "/", with: " / "), label: CheinCopy(zh: "完成节点", en: "Stops done")))
        }
        if !report.inProgress, let elapsed = text(report.elapsedText) {
            items.append(JourneyReportNumber(value: elapsed, label: CheinCopy(zh: "用时", en: "Time")))
        }
        if let score = report.score {
            items.append(JourneyReportNumber(value: "\(score)", label: CheinCopy(zh: "解谜分", en: "Puzzle points")))
        }
        return items
    }

    /// Nil when the server sent no result: no pill rather than a guessed one.
    static func pill(_ report: JourneyReportLive) -> CheinCopy? {
        if report.inProgress { return CheinCopy(zh: "进行中", en: "In progress") }
        if report.legacy { return CheinCopy(zh: "主题记录", en: "Theme record") }
        switch report.result {
        case .cleared: return CheinCopy(zh: "通关", en: "Cleared")
        case .assisted: return CheinCopy(zh: "辅助完成", en: "Completed with help")
        case .ended: return CheinCopy(zh: "已结束", en: "Ended")
        case .inProgress: return CheinCopy(zh: "进行中", en: "In progress")
        case .notStarted: return CheinCopy(zh: "未开始", en: "Not started")
        case nil: return nil
        }
    }

    static func rank(_ value: Int?) -> CheinCopy? {
        guard let value, value > 0 else { return nil }
        return CheinCopy(zh: "第 \(value) 名", en: "No. \(value)")
    }

    /// "-30" → "−30 分".
    static func penalty(_ raw: String?) -> CheinCopy? {
        guard let value = text(raw) else { return nil }
        let digits = value.trimmingCharacters(in: CharacterSet(charactersIn: "-−"))
        guard !digits.isEmpty else { return nil }
        return CheinCopy(zh: "−\(digits) 分", en: "−\(digits) pts")
    }

    static func backpack(_ count: Int?) -> CheinCopy? {
        guard let count, count >= 0 else { return nil }
        return CheinCopy(zh: "\(count) 件", en: count == 1 ? "1 item" : "\(count) items")
    }
}
