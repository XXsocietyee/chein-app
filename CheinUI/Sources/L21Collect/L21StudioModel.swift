import Foundation

// MARK: - sc-make (L21Studio): the rules of the shop's collectible
//
// Spec: handoff/ui2-1222/r4-phones.html #mk and proto/pages/scan-collectible/zzzzz-sc-make.js (branch
// proto/ui2-sc-make-1222). Server: chengyin `docs/api/collectibles.md` and `CollectiblePolicy.java` on branch
// `feature/collectible-items` (switch `collectibles`, off by default). Everything here is plain Foundation so the
// unit tests run on macOS.

// MARK: Text, counted the way the server counts it

enum L21StudioText {
    static let nameLimit = 20
    static let storyLimit = 120
    static let hintLimit = 40

    /// The count appears only near the limit (same thresholds as the HTML page).
    static func nearLimit(_ limit: Int) -> Int {
        switch limit {
        case nameLimit: return 16
        case storyLimit: return 90
        default: return 32
        }
    }

    /// Java `String.trim()` (every char ≤ U+0020) then `replaceAll("\\s+", " ")` with Java's ASCII `\s`.
    static func normalized(_ text: String) -> String {
        let scalars = Array(text.unicodeScalars)
        var start = 0
        var end = scalars.count
        while start < end, scalars[start].value <= 0x20 { start += 1 }
        while end > start, scalars[end - 1].value <= 0x20 { end -= 1 }
        var out = String.UnicodeScalarView()
        var inSpace = false
        for scalar in scalars[start..<end] {
            if javaSpace(scalar) {
                if !inSpace { out.append(" ") }
                inSpace = true
            } else {
                out.append(scalar)
                inSpace = false
            }
        }
        return String(out)
    }

    private static func javaSpace(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x20, 0x09, 0x0A, 0x0B, 0x0C, 0x0D: return true
        default: return false
        }
    }

    /// `codePointCount` of the normalized text.
    static func count(_ text: String) -> Int { normalized(text).unicodeScalars.count }

    /// Drops whole characters from the end until the server would accept the length; typing past the limit stops.
    static func clipped(_ text: String, limit: Int) -> String {
        var out = text
        while count(out) > limit, !out.isEmpty { out.removeLast() }
        return out
    }

    /// 还能写 N 字 near the limit (negative = over it while the person is still typing); nil otherwise.
    static func remaining(_ text: String, limit: Int) -> Int? {
        let n = count(text)
        return n > nearLimit(limit) ? limit - n : nil
    }

    /// `CollectiblePolicy.PROMO`, with Java's ASCII `\d` and `\s` written out (ICU would also match other digits).
    static let promoPattern = "[¥￥$€£]|[0-9]+[ \\t\\n\\x{0B}\\f\\r]*(元|块|折|%)|优惠|促销|打折|折扣|特价|满减|团购|下单|买一送一|代金券|优惠券"
        + "|(?i:\\bdiscount\\b|\\bcoupon\\b|\\bon sale\\b|\\bpromo\\b|% off|\\bbuy one\\b)"
    private static let promo = try? NSRegularExpression(pattern: promoPattern)

    static func looksPromotional(_ text: String) -> Bool {
        guard let promo else { return false }
        return promo.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    /// Sentences end at 。！？!?；; or a line break (the end mark stays with its sentence).
    static func sentences(_ text: String) -> [Range<String.Index>] {
        let ends: Set<Character> = ["。", "！", "？", "!", "?", "；", ";", "\n"]
        var out: [Range<String.Index>] = []
        var start = text.startIndex
        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(after: index)
            if ends.contains(text[index]) {
                out.append(start..<next)
                start = next
            }
            index = next
        }
        if start < text.endIndex { out.append(start..<text.endIndex) }
        return out
    }

    /// The sentences the server's price / offer rule hits: the page marks these after a `COLLECTIBLE_TEXT_REJECTED`.
    static func flagged(_ text: String) -> [Range<String.Index>] {
        sentences(text).filter { looksPromotional(String(text[$0])) }
    }
}

// MARK: When people can find it

/// A calendar day (no time, no zone): the two dates of 这几天.
struct L21StudioDay: Codable, Hashable, Comparable, Sendable {
    var year: Int
    var month: Int
    var day: Int

    static func < (a: L21StudioDay, b: L21StudioDay) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    /// The day `date` falls on in `zone`.
    init(_ date: Date, in zone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year ?? 2000, month: c.month ?? 1, day: c.day ?? 1)
    }

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Midnight at the start of this day in `zone`.
    func start(in zone: TimeZone) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    func adding(days: Int) -> L21StudioDay {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        guard let start = start(in: calendar.timeZone), let next = calendar.date(byAdding: .day, value: days, to: start) else { return self }
        return L21StudioDay(next, in: calendar.timeZone)
    }

    /// Whole days from `self` to `other` (negative when `other` is earlier).
    func days(to other: L21StudioDay) -> Int {
        let utc = TimeZone(identifier: "UTC") ?? .current
        guard let a = start(in: utc), let b = other.start(in: utc) else { return 0 }
        return Int((b.timeIntervalSince(a) / 86_400).rounded())
    }
}

struct L21StudioWhen: Codable, Equatable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        /// 一直都在 → `COMMON`
        case always
        /// 这几天 → `LIMITED` with a window
        case days
        /// 这几点 → `HIDDEN` with `TIME_OF_DAY`
        case hours
    }

    static let maxDays = 120

    var kind: Kind = .always
    var from: L21StudioDay
    var to: L21StudioDay
    /// 0…23
    var fromHour = 20
    /// 1…24 (24 = midnight at the end of the day)
    var toHour = 24
    var hint = ""

    init(kind: Kind = .always, from: L21StudioDay, to: L21StudioDay, fromHour: Int = 20, toHour: Int = 24, hint: String = "") {
        self.kind = kind
        self.from = from
        self.to = to
        self.fromHour = fromHour
        self.toHour = toHour
        self.hint = hint
    }

    /// Two weeks from today: the starting value of 这几天.
    static func starting(today: L21StudioDay) -> L21StudioWhen {
        L21StudioWhen(from: today, to: today.adding(days: 13))
    }

    enum Issue: Equatable, Sendable {
        case endBeforeStart
        case tooLong
        case over
        case sameHour
        case hintTooLong
    }

    /// Days counted with both ends (从 1月20日 到 1月20日 = 1 day).
    var dayCount: Int { from.days(to: to) + 1 }

    /// 这几点 passes midnight (e.g. 23:00 到 次日 2:00).
    var passesMidnight: Bool { toHour <= fromHour }

    var fromMinute: Int { min(max(fromHour, 0), 23) * 60 }
    var toMinute: Int { min(max(toHour, 1), 24) * 60 }

    /// The window the server stores: the first day's midnight to the midnight after the last day, shop-local.
    func window(in zone: TimeZone) -> (start: Date, end: Date)? {
        guard let start = from.start(in: zone), let end = to.adding(days: 1).start(in: zone) else { return nil }
        return (start, end)
    }

    /// What blocks sending (nil = fine). `now` decides whether 这几天 is already over.
    func issue(now: Date, zone: TimeZone) -> Issue? {
        switch kind {
        case .always:
            return nil
        case .days:
            if to < from { return .endBeforeStart }
            guard let w = window(in: zone) else { return .endBeforeStart }
            // The server compares seconds: a daylight-saving shift can make 120 days one hour too long.
            if dayCount > Self.maxDays || w.end.timeIntervalSince(w.start) > Double(Self.maxDays) * 86_400 { return .tooLong }
            if w.end <= now { return .over }
            return nil
        case .hours:
            if fromMinute == toMinute { return .sameHour }
            if L21StudioText.count(hint) > L21StudioText.hintLimit { return .hintTooLong }
            return nil
        }
    }

    /// The time as the server stored it (a sent-back or draft item): rarity, window, hidden rule and hint.
    static func taken(rarity: String, windowStart: Date?, windowEnd: Date?, fromMinute: Int?, toMinute: Int?, hint: String,
                      zone: TimeZone, today: L21StudioDay) -> L21StudioWhen {
        var when = L21StudioWhen.starting(today: today)
        switch rarity {
        case "LIMITED":
            when.kind = .days
            if let start = windowStart, let end = windowEnd, end > start {
                when.from = L21StudioDay(start, in: zone)
                // The window ends at the midnight after the last day.
                when.to = L21StudioDay(end.addingTimeInterval(-1), in: zone)
            }
        case "HIDDEN":
            when.kind = .hours
            if let from = fromMinute, let to = toMinute {
                when.fromHour = min(max(from / 60, 0), 23)
                when.toHour = min(max(to / 60, 1), 24)
            }
            when.hint = hint
        default:
            when.kind = .always
        }
        return when
    }

    var rarity: String {
        switch kind {
        case .always: return "COMMON"
        case .days: return "LIMITED"
        case .hours: return "HIDDEN"
        }
    }
}

// MARK: Status → page

enum L21StudioStatus: String, Codable, Sendable, CaseIterable {
    case draft = "DRAFT", review = "REVIEW", live = "LIVE", paused = "PAUSED", rejected = "REJECTED", retired = "RETIRED"

    /// The page state each server status opens.
    var page: String {
        switch self {
        case .draft: return "details"
        case .review: return "submitted"
        case .live: return "counter"
        case .paused: return "paused"
        case .rejected: return "rejected"
        case .retired: return "retired"
        }
    }

    /// The six characters exist only after the review said yes (and stop with 下架).
    var showsCode: Bool { self == .live || self == .paused }
    /// The two numbers, exactly as the server sends them, only after the review said yes.
    var showsNumbers: Bool { self == .live || self == .paused || self == .retired }
    /// Text and model can be changed (update) only here.
    var editable: Bool { self == .draft || self == .rejected }
}

// MARK: Failures (errorCode → what the page shows)

enum L21StudioFailure: Equatable, Sendable {
    case notOpen
    case signedOut
    case noPermission
    /// 422 COLLECTIBLE_TEXT_REJECTED: the server's msg, verbatim.
    case textRejected(String)
    case mediaInvalid(String)
    case badRequest(String)
    case limitReached
    /// 422 COLLECTIBLE_THUMBNAIL_NOT_PNG at submit: the small picture must be a PNG (an older draft of ours).
    case thumbnailNotPNG
    case stateConflict
    case versionConflict
    case inFlight
    case notFound
    /// No answer (network): the same attempt may be sent again with the same request id.
    case offline
    case server(String)

    /// From the RuoYi envelope: `code` + `errorCode` + `msg`.
    static func from(code: Int, errorCode: String?, message: String) -> L21StudioFailure {
        switch errorCode {
        case "COLLECTIBLE_DISABLED": return .notOpen
        case "COLLECTIBLE_LOGIN_REQUIRED": return .signedOut
        case "COLLECTIBLE_TEXT_REJECTED": return .textRejected(message)
        case "COLLECTIBLE_MEDIA_INVALID": return .mediaInvalid(message)
        case "COLLECTIBLE_BAD_REQUEST": return .badRequest(message)
        case "COLLECTIBLE_LIMIT_REACHED": return .limitReached
        case "COLLECTIBLE_THUMBNAIL_NOT_PNG": return .thumbnailNotPNG
        case "COLLECTIBLE_STATE_CONFLICT": return .stateConflict
        case "COLLECTIBLE_VERSION_CONFLICT": return .versionConflict
        case "COLLECTIBLE_IN_FLIGHT": return .inFlight
        case "COLLECTIBLE_NOT_FOUND": return .notFound
        default:
            // The merchant permission check answers 401/403 with a msg only.
            if code == 401 { return .signedOut }
            if code == 403 { return .noPermission }
            return .server(message)
        }
    }

    /// A page of its own; nil = the message is shown on the page the person is on.
    var page: String? {
        switch self {
        case .notOpen: return "not-open"
        case .signedOut: return "signed-out"
        case .noPermission: return "no-permission"
        case .textRejected: return "f-error"
        case .limitReached: return "limit"
        default: return nil
        }
    }

    /// Nothing was created: the next attempt gets a new request id. (Offline and in-flight keep the id.)
    var refusedForGood: Bool {
        switch self {
        case .offline, .inFlight: return false
        default: return true
        }
    }
}

// MARK: Request ids

enum L21StudioRequestID {
    /// 8–64 of `[A-Za-z0-9_-]`, unique per shop.
    static func make() -> String { "scmake-" + UUID().uuidString.lowercased() }

    static func isValid(_ id: String) -> Bool {
        (8...64).contains(id.count) && id.unicodeScalars.allSatisfy { s in
            ("a"..."z").contains(s) || ("A"..."Z").contains(s) || ("0"..."9").contains(s) || s == "_" || s == "-"
        }
    }
}

// MARK: The draft, kept on this phone

struct L21StudioModelFile: Codable, Equatable, Sendable {
    enum Origin: String, Codable, Sendable { case scan, file }
    /// Path inside the app's caches folder (`L21StudioFiles.root`), so a moved container still finds it.
    var relativePath: String
    var displayName: String
    var bytes: Int64
    var origin: Origin

    var format: String { relativePath.lowercased().hasSuffix(".glb") ? "GLB" : "USDZ" }
}

struct L21StudioDraft: Codable, Equatable, Sendable {
    var id = UUID().uuidString
    var itemID: Int?
    /// The version last read from the server; sent with every write.
    var version: Int?
    var name = ""
    var story = ""
    var when: L21StudioWhen
    var model: L21StudioModelFile?
    var thumbnailPath: String?
    var modelAssetID: Int?
    var thumbnailAssetID: Int?
    /// The request id of the create attempt in progress, kept until the create lands or is refused.
    var pendingRequestID: String?
    /// What was first sent with `pendingRequestID`: a repeat answers with that draft, not with later typing.
    var pendingFingerprint: String?

    init(today: L21StudioDay) {
        when = .starting(today: today)
    }

    /// The id for this attempt: the same id again while the attempt has had no answer, a new one otherwise.
    mutating func beginAttempt() -> String {
        if let id = pendingRequestID { return id }
        let id = L21StudioRequestID.make()
        pendingRequestID = id
        return id
    }

    mutating func landed(itemID: Int, version: Int) {
        self.itemID = itemID
        self.version = version
        pendingRequestID = nil
        pendingFingerprint = nil
    }

    mutating func ended(_ failure: L21StudioFailure) {
        if failure.refusedForGood { pendingRequestID = nil; pendingFingerprint = nil }
    }

    enum Missing: Equatable, Sendable {
        case name, story, model, when(L21StudioWhen.Issue), shop
        /// Longer than the server takes (typing is never cut while a word is being composed; it is cut on leaving the field).
        case tooLong
    }

    /// 交去审核 needs a name, a story, a model and a time that the server accepts.
    func missing(now: Date, zone: TimeZone, hasShop: Bool) -> [Missing] {
        var out: [Missing] = []
        if L21StudioText.count(name) == 0 { out.append(.name) }
        if L21StudioText.count(story) == 0 { out.append(.story) }
        if L21StudioText.count(name) > L21StudioText.nameLimit || L21StudioText.count(story) > L21StudioText.storyLimit { out.append(.tooLong) }
        // A model on the phone, or a model and its picture already on the server.
        if model == nil && (modelAssetID == nil || thumbnailAssetID == nil) { out.append(.model) }
        if let issue = when.issue(now: now, zone: zone) { out.append(.when(issue)) }
        if !hasShop { out.append(.shop) }
        return out
    }
}

/// One JSON file per account and shop in Application Support: the draft outlives a restart, and another account or
/// shop on the same phone never sees it. Pictures and models stay in Caches.
struct L21StudioDraftStore: Sendable {
    let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    /// The owner of a draft: the signed-in account and the shop. Both must be known.
    static func key(account: String, shop: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_")
        let clean: (String) -> String = { String($0.map { allowed.contains($0) ? $0 : "_" }) }
        return clean(account) + "-" + clean(shop)
    }

    func file(_ key: String) -> URL {
        directory.appendingPathComponent("sc-make-draft-\(key).json")
    }

    static var standard: L21StudioDraftStore {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return L21StudioDraftStore(directory: base.appendingPathComponent("L21Studio", isDirectory: true))
    }

    func load(_ key: String) -> L21StudioDraft? {
        guard let data = try? Data(contentsOf: file(key)) else { return nil }
        return try? JSONDecoder().decode(L21StudioDraft.self, from: data)
    }

    func save(_ draft: L21StudioDraft, key: String) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(draft)
            try data.write(to: file(key), options: .atomic)
        } catch {
            // A full disk keeps the draft in memory for this session; the page still works.
        }
    }

    func clear(_ key: String) {
        try? FileManager.default.removeItem(at: file(key))
    }
}

// MARK: Files (pictures and models in Caches)

enum L21StudioFiles {
    /// The server's upload limit today (`spring.servlet.multipart.max-file-size`).
    static let uploadLimit: Int64 = 10 * 1024 * 1024
    /// Room an Object Capture session needs for its pictures and the model.
    static let neededForCapture: Int64 = 2 * 1024 * 1024 * 1024
    static let modelExtensions: Set<String> = ["usdz", "glb"]

    static var root: URL {
        let caches = (try? FileManager.default.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? FileManager.default.temporaryDirectory
        return caches.appendingPathComponent("L21Studio", isDirectory: true)
    }

    /// The folder of one account and shop (`L21Studio/<storeKey>/`): sending or 清空 in one shop never touches another's.
    static func root(for key: String?, in root: URL = root) -> URL {
        root.appendingPathComponent(key ?? "_unowned", isDirectory: true)
    }

    /// A fresh folder for one capture: `Images/`, `Checkpoint/`, and the model next to them.
    static func newSession(in root: URL = root) -> URL {
        let folder = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        for sub in ["Images", "Checkpoint"] {
            try? FileManager.default.createDirectory(at: folder.appendingPathComponent(sub, isDirectory: true), withIntermediateDirectories: true)
        }
        return folder
    }

    static func relativePath(of url: URL, in root: URL = root) -> String {
        let base = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        return path.hasPrefix(base + "/") ? String(path.dropFirst(base.count + 1)) : url.lastPathComponent
    }

    static func url(for relativePath: String, in root: URL = root) -> URL {
        root.appendingPathComponent(relativePath)
    }

    /// Removes the one folder a model sits in (its capture pictures go with it), never the whole root.
    static func removeFolder(of file: L21StudioModelFile, in root: URL = root) {
        let folder = url(for: file.relativePath, in: root).deletingLastPathComponent().standardizedFileURL
        guard folder.path.hasPrefix(root.standardizedFileURL.path + "/") else { return }
        try? FileManager.default.removeItem(at: folder)
    }

    /// Removes every session folder in `root` except `keep` (pictures left behind when the app was closed between the
    /// finished build and 用这个).
    static func removeLeftovers(in root: URL, keep: [URL]) {
        let kept = Set(keep.map { $0.standardizedFileURL.path })
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        for folder in folders where !kept.contains(folder.standardizedFileURL.path) {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    /// Removes every picture and model of this flow (after sending, or when the person gives up).
    static func removeAll(in root: URL = root) {
        try? FileManager.default.removeItem(at: root)
    }

    static func freeBytes(at url: URL = root) -> Int64? {
        let probe = FileManager.default.fileExists(atPath: url.path) ? url : url.deletingLastPathComponent()
        #if os(iOS) || os(macOS)
        if let values = try? probe.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let bytes = values.volumeAvailableCapacityForImportantUsage {
            return bytes
        }
        #endif
        let attributes = try? FileManager.default.attributesOfFileSystem(forPath: probe.path)
        return (attributes?[.systemFreeSize] as? NSNumber)?.int64Value
    }

    static func hasRoomForCapture(free: Int64?) -> Bool {
        guard let free else { return true }
        return free >= neededForCapture
    }

    enum Check: Equatable, Sendable {
        case fine
        case wrongType
        case tooLarge(bytes: Int64)
    }

    /// What may go to the server: only a model (`.usdz` / `.glb`) or its one small picture, and never over the limit.
    static func checkModel(name: String, bytes: Int64) -> Check {
        let ext = (name as NSString).pathExtension.lowercased()
        guard modelExtensions.contains(ext) else { return .wrongType }
        return bytes > uploadLimit ? .tooLarge(bytes: bytes) : .fine
    }

    static func megabytes(_ bytes: Int64) -> String {
        String(format: "%.1f MB", Double(bytes) / 1_048_576)
    }
}

/// The two kinds of upload. Pictures from the capture are never one of them.
enum L21StudioUploadKind: String, Sendable {
    case model
    case thumbnail
}
