import CryptoKit
import Foundation

/// One local worksheet for the exact canonical draft. Only scene numbers and directed
/// edges are retained. The source story, answers, map results and coordinates stay out.
struct StudioRouteSurveyRecord: Codable, Equatable {
    typealias Path = StudioRehearsalPlan.Path

    enum Check: String, Codable, CaseIterable {
        case access = "公共通行与使用许可"
        case buffer = "与住宅间距至少 40 米"
        case evidence = "实物、视角与有效照片已核对"
        case obstacle = "无需定位或网络也能继续"
        case stay = "有安全停留区，不影响通行"
        case mobility = "行动不便者可达"
        case fallback = "查档或离线替代已走通"
        case weather = "天气变化时可安全退出"
        case crossing = "绕行及过街已核实，可停下再操作"
    }
    enum Finding: String, Codable, CaseIterable { case unknown = "待核", yes = "是", no = "否" }
    enum Weather: String, Codable, CaseIterable {
        case unknown = "待核", dry = "晴或阴", rain = "雨雪", heat = "高温", inside = "室内", hazard = "有危险"
    }

    struct Row: Identifiable, Equatable {
        let number: Int
        let from: Int?
        let field, archive: Bool
        var id: String { from.map { "\($0)-\(number)" } ?? String(number) }
        var heading: String {
            if let from { return "第 \(from) → \(number) 场步行" }
            return "第 \(number) 场" + (field ? " · 现场候选" : archive ? " · 仅查档" : "")
        }
        var checks: [Check] {
            if from != nil { return [.access, .crossing, .mobility, .weather, .fallback] }
            if field { return [.access, .buffer, .evidence, .stay, .mobility, .weather, .obstacle, .fallback] }
            return [.obstacle, .fallback]
        }
    }

    static func rows(_ path: Path) -> [Row] {
        var rows: [Row] = []
        var last: Int?
        for n in path.numbers {
            let site = path.fieldCandidates.contains(n)
            if site, let last { rows.append(.init(number: n, from: last, field: false, archive: false)) }
            rows.append(.init(number: n, from: nil, field: site, archive: path.archiveOnly.contains(n)))
            if site { last = n }
        }
        return rows
    }

    struct Estimate: Codable, Equatable {
        let minutes, metres: Int
        init?(seconds: Double, distance: Double) {
            guard seconds.isFinite, distance.isFinite, seconds > 0, seconds <= 86_400,
                  distance > 0, distance <= 999_999 else { return nil }
            minutes = Int(ceil(seconds / 60))
            metres = Int(ceil(distance))
        }
    }

    struct Sample: Codable, Equatable {
        var minutes = "", metres = "", opens = "", closes = ""
        var weather = Weather.unknown
        var checks: [Check: Finding] = [:]
        var measuredAt: Date?
        var reviewThrough: Date?
        var estimate: Estimate?

        func current(at now: Date) -> Bool {
            guard let measuredAt, let reviewThrough, measuredAt <= now, measuredAt <= reviewThrough else { return false }
            return now <= reviewThrough
        }
    }

    let digest: String
    var start = "", goal = ""
    var samples: [String: Sample] = [:]

    init(_ story: StudioStory) throws {
        digest = SHA256.hash(data: try story.encodedFile()).map { String(format: "%02x", $0) }.joined()
    }

    static func quantity(_ value: String, limit: Int = 1440) -> Int? {
        guard value.utf8.allSatisfy({ (48...57).contains($0) }), let result = Int(value),
              (1...limit).contains(result) else { return nil }
        return result
    }

    static func clock(_ value: String, end: Bool = false) -> Int? {
        if end && value == "2400" { return 1440 }
        guard value.utf8.count == 4, value.utf8.allSatisfy({ (48...57).contains($0) }),
              let hour = Int(value.prefix(2)), hour < 24, let minute = Int(value.suffix(2)), minute < 60
        else { return nil }
        return hour * 60 + minute
    }

    static func time(_ minutes: Int?) -> String {
        guard let minutes else { return "未知" }
        if minutes > 1440 { return "跨日待核" }
        return String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }

    struct Report {
        var total: Int? = 0
        var distance: Int? = 0
        var pending: [String] = []
        var risks: [String] = []
        var details: [String] = []
        var status: String {
            if !risks.isEmpty { return "存在冲突" }
            return pending.isEmpty ? "自报样本齐全，仍需复核" : "待核实"
        }
        var summary: String {
            let duration = total.map { "\($0) 分钟" } ?? "总时长未知"
            let length = distance.map { "站间 \($0) 米" } ?? "站间距离未知"
            return "\(status) · \(duration) · \(length)"
        }
    }

    func report(_ path: Path, now: Date = Date()) -> Report {
        var result = Report()
        var clock = Self.clock(start)
        if clock == nil { result.pending.append("出发时刻未知") }
        if path.fieldCandidates.count < 2 { result.distance = nil }
        if path.fieldCandidates.isEmpty {
            result.pending.append("没有现场候选，无法判断实地可达性")
        }
        for row in Self.rows(path) {
            let value = samples[row.id] ?? Sample()
            let label = row.heading
            if row.archive { result.pending.append(label + "，如需实地请替换绑定并复测") }
            let manual = Self.quantity(value.minutes)
            let estimate = row.from != nil && manual == nil && value.minutes.isEmpty &&
                value.metres.isEmpty && value.measuredAt == nil ? value.estimate : nil
            let minutes = manual ?? estimate.flatMap { (1...1440).contains($0.minutes) ? $0.minutes : nil }
            let arrival = clock
            if let minutes {
                clock = clock.map { $0 + minutes }
                result.total = result.total.map { $0 + minutes }
            } else {
                clock = nil
                result.total = nil
                result.pending.append(label + "时长未知")
            }
            let source: String
            if estimate != nil { source = "Apple 地图估算" }
            else if value.measuredAt == nil { source = "作者预估或未填" }
            else { source = row.field || row.from != nil ? "作者实地自报" : "作者试玩自报" }
            var detail = "\(label)　\(source)　\(Self.time(arrival))–\(Self.time(clock))　" +
                (minutes.map { "\($0) 分钟" } ?? "时长未知")
            if !value.current(at: now) { result.pending.append(label + "缺实测或已到复核期") }
            if let date = value.measuredAt { detail += "　采样 " + date.formatted(date: .numeric, time: .omitted) }
            if let date = value.reviewThrough { detail += "　复核 " + date.formatted(date: .numeric, time: .omitted) }
            if row.from != nil {
                let metres = Self.quantity(value.metres, limit: 999_999) ?? estimate?.metres
                if let metres, (1...999_999).contains(metres) {
                    result.distance = result.distance.map { $0 + metres }
                    detail += "　\(metres) 米"
                } else {
                    result.distance = nil
                    result.pending.append(label + "距离未知")
                }
            }
            if row.field {
                let open = Self.clock(value.opens), close = Self.clock(value.closes, end: true)
                detail += "　开放 \(Self.time(open))–\(Self.time(close))"
                if let open, let close, open < close, let arrival, let clock {
                    if arrival < open || clock > close { result.risks.append(label + "停留超出开放时段") }
                } else { result.pending.append(label + "时段或到离时间待核") }
            }
            if row.field || row.from != nil {
                detail += "　\(value.weather.rawValue)"
                if value.weather == .unknown { result.pending.append(label + "缺天气记录") }
                if value.weather == .hazard { result.risks.append(label + "有天气危险，改走替代方案") }
            }
            for item in row.checks {
                let finding = value.checks[item] ?? .unknown
                detail += "\n  \(item.rawValue)　\(finding.rawValue)"
                if finding == .no { result.risks.append(label + "未满足 · " + item.rawValue) }
            }
            if row.checks.contains(where: { (value.checks[$0] ?? .unknown) == .unknown }) {
                result.pending.append(label + "有未核对项目")
            }
            result.details.append(detail)
        }
        if let clock, clock > 1440 { result.pending.append("跨日开放情况需拆分核验") }
        if let goal = Self.quantity(goal) {
            if let total = result.total, abs(total - goal) * 5 > goal {
                result.risks.append("总时长超出目标 ±20%")
            }
        } else { result.pending.append("目标时长未知") }
        return result
    }

    // No user-authored text or map place data enters this export, even via route labels.
    func checklist(_ paths: [Path], now: Date = Date()) -> String {
        var lines = ["作者自查，非审核结论。仅计首站至末站间步行和各场时长，未计住所往返。缺项待核。",
                     "起始 \(Self.time(Self.clock(start)))　目标 " + (Self.quantity(goal).map { "\($0) 分钟" } ?? "未知")]
        for path in paths {
            let value = report(path, now: now)
            lines += ["", path.id.title, value.summary] + value.risks + value.pending + value.details
        }
        return lines.joined(separator: "\n")
    }

    static var folder: URL { StudioArchive.localFile.deletingLastPathComponent().appending(path: "RouteChecks") }

    func save(in root: URL = Self.folder) throws {
        var directory = root
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try directory.setResourceValues(flags)
        let bytes = try JSONEncoder().encode(self)
        guard bytes.count <= 512 * 1024 else { throw StudioArchive.Failure.storageLimit }
        try bytes.write(to: root.appending(path: digest + ".json"), options: [.atomic, .completeFileProtection])
    }

    static func load(_ story: StudioStory, in root: URL = Self.folder) throws -> Self {
        let blank = try Self(story)
        let url = root.appending(path: blank.digest + ".json")
        guard FileManager.default.fileExists(atPath: url.path) else { return blank }
        let info = try url.resourceValues(forKeys: [.fileSizeKey, .isSymbolicLinkKey, .isRegularFileKey])
        guard info.isRegularFile == true, info.isSymbolicLink != true, (info.fileSize ?? Int.max) <= 512 * 1024
        else { throw StudioArchive.Failure.invalid }
        let data = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        guard data.digest == blank.digest else { throw StudioArchive.Failure.invalid }
        return data
    }
}
