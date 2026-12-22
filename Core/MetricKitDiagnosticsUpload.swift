import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Pure half of the L09 MetricKit reporter (`App/MetricKitReporter.swift`): payload normalization, batching, the
/// request, the reply rule and the on-disk buffer. Contract: chengyin `docs/api/diagnostics.md`
/// (`feature/platform-diagnostics`, PR #423), `POST /api/app/diagnostics`.
public enum MetricKitDiagnosticsUpload {
    public static let path = "api/app/diagnostics"
    /// `POST /api/config/features` key. Upload happens only when it is exactly `true`.
    public static let featureKey = "appDiagnostics"

    /// Server limits: 5 payloads per request, 512 KB per body, 256 KB per normalized payload.
    public static let maxPayloadsPerRequest = 5
    public static let maxBodyBytes = 524_288
    public static let maxPayloadBytes = 262_144

    /// The keys the server keeps (`timeStampBegin`, `timeStampEnd` and the five diagnostic arrays). Every other
    /// top-level key of `jsonRepresentation()` is dropped on the device too.
    public static let diagnosticArrays: [String] = ["crashDiagnostics", "hangDiagnostics", "cpuExceptionDiagnostics",
                                                    "diskWriteExceptionDiagnostics", "appLaunchDiagnostics"]
    static let timestampKeys: Set<String> = ["timeStampBegin", "timeStampEnd"]

    /// One `MXDiagnosticPayload.jsonRepresentation()` as a `payloads[]` item (a JSON object, never base64), or nil
    /// when the server would refuse it: not an object, no non-empty diagnostic array, an array element that is not
    /// an object, a non-array diagnostic key, or more than 256 KB.
    public static func payload(_ json: Data) -> Data? {
        guard let object = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return nil }
        var kept: [String: Any] = [:]
        var diagnostics = 0
        for key in diagnosticArrays {
            guard let value = object[key] else { continue }
            guard let array = value as? [Any], array.allSatisfy({ $0 is [String: Any] }) else { return nil }
            kept[key] = array.map(scrubbed)
            diagnostics += array.count
        }
        guard diagnostics > 0 else { return nil }
        for key in timestampKeys { if let stamp = object[key] as? String { kept[key] = stamp } }
        guard let data = try? JSONSerialization.data(withJSONObject: kept, options: [.sortedKeys]),
              data.count <= maxPayloadBytes else { return nil }
        return data
    }

    /// Keys whose values are app-composed text rather than diagnostics: an Objective-C exception's `composedMessage` and
    /// `arguments` can echo whatever the app put in the reason (a name, typed text). They are removed at any depth; the
    /// exception `name`, `type`, `className` and `formatString` stay.
    static let scrubbedKeys: Set<String> = ["composedMessage", "arguments"]

    static func scrubbed(_ value: Any) -> Any {
        if let object = value as? [String: Any] {
            var kept: [String: Any] = [:]
            for (key, child) in object where !scrubbedKeys.contains(key) { kept[key] = scrubbed(child) }
            return kept
        }
        if let array = value as? [Any] { return array.map(scrubbed) }
        return value
    }

    /// Batch-level facts. Each is checked against the server rule and left out when it does not match, so a bad
    /// value never rejects the whole batch.
    public struct AppFacts: Equatable, Sendable {
        public let appVersion: String?
        public let osVersion: String?
        public let deviceModel: String?
        public let region: String?
        public let testBuild: Bool

        public init(shortVersion: String?, build: String?, osVersion: String?, deviceModel: String?, region: String?, testBuild: Bool) {
            let version = [shortVersion, build].compactMap { $0?.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                .joined(separator: "+")
            appVersion = Self.match(version, #"^[0-9A-Za-z][0-9A-Za-z.+_-]{0,31}$"#)
            self.osVersion = osVersion.flatMap { value in
                (1...64).contains(value.count) && value.unicodeScalars.allSatisfy({ (0x20...0x7E).contains($0.value) }) ? value : nil
            }
            self.deviceModel = Self.match(deviceModel ?? "", #"^[A-Za-z0-9,._-]{1,32}$"#)
            self.region = Self.match((region ?? "").uppercased(), #"^[A-Z]{2}$"#)
            self.testBuild = testBuild
        }

        /// Fields shared with `/api/analytics/events/batch` (platform-metrics.md §1); `osVersion` and
        /// `deviceModel` belong to diagnostics only.
        public var batchFields: [String: Any] {
            var fields: [String: Any] = ["platform": "ios", "testBuild": testBuild]
            if let appVersion { fields["appVersion"] = appVersion }
            if let region { fields["region"] = region }
            return fields
        }

        var diagnosticFields: [String: Any] {
            var fields = batchFields
            if let osVersion { fields["osVersion"] = osVersion }
            if let deviceModel { fields["deviceModel"] = deviceModel }
            return fields
        }

        private static func match(_ value: String, _ pattern: String) -> String? {
            value.range(of: pattern, options: .regularExpression) != nil ? value : nil
        }
    }

    /// `{platform, appVersion?, osVersion?, deviceModel?, region?, testBuild, payloads: [...]}`.
    public static func body(payloads: [Data], facts: AppFacts) throws -> Data {
        let objects = try payloads.map { try JSONSerialization.jsonObject(with: $0) }
        var root = facts.diagnosticFields
        root["payloads"] = objects
        return try JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])
    }

    /// The oldest payloads that fit one request: at most 5, body at most 512 KB. Always at least one when any is
    /// pending (a single payload is at most 256 KB, so it fits).
    public static func nextBatch(sizes: [Int]) -> Int {
        var count = 0, total = 1024 // envelope headroom
        for size in sizes.prefix(maxPayloadsPerRequest) {
            guard count == 0 || total + size + 1 <= maxBodyBytes else { break }
            total += size + 1; count += 1
        }
        return count
    }

    public static func request(baseURL: URL, token: String, body: Data) -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent(path), cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 30)
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.httpBody = body
        return request
    }

    public enum Outcome: Equatable {
        /// 200: delete the batch (accepted and duplicates both).
        case sent
        /// 503 flag off, 500 login required or rate-limited, network or server trouble: keep and retry later.
        case keep
        /// 413: split; one payload alone that is too large is dropped.
        case split
        /// 400: rejected as a whole; unchanged it never succeeds.
        case drop
    }

    /// The `code` is in the `AjaxResult` body (HTTP 200); a gateway may also answer with the HTTP status itself.
    public static func outcome(status: Int?, body: Data?) -> Outcome {
        guard let status else { return .keep }
        let json = body.flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] }
        let code = (json?["code"] as? Int) ?? (json?["code"] as? String).flatMap(Int.init)
        let effective = (200..<300).contains(status) ? (code ?? status) : status
        switch effective {
        case 200..<300: return .sent
        case 413: return .split
        case 400: return .drop
        default: return .keep // 401/500/503/429/408/network: never lose a crash for a transient reason.
        }
    }
}

/// Bounded on-disk buffer of normalized payloads (one file each). Past 20 files or 2 MB the oldest are dropped.
public struct MetricKitPendingStore {
    public static let defaultLimit = 20
    public static let defaultMaxBytes = 2 * 1024 * 1024
    public let directory: URL
    public let limit: Int
    public let maxBytes: Int
    public init(directory: URL, limit: Int = MetricKitPendingStore.defaultLimit, maxBytes: Int = MetricKitPendingStore.defaultMaxBytes) {
        self.directory = directory; self.limit = limit; self.maxBytes = maxBytes
    }

    @discardableResult
    public func save(_ body: Data, now: Date = Date()) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let name = String(format: "%013.0f-%@.json", now.timeIntervalSince1970 * 1000, UUID().uuidString)
        let url = directory.appendingPathComponent(name)
        try body.write(to: url, options: .atomic)
        trim()
        return url
    }

    /// Oldest first.
    public func pending() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    public func size(_ url: URL) -> Int {
        ((try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? NSNumber)?.intValue ?? 0
    }

    public func remove(_ url: URL) { try? FileManager.default.removeItem(at: url) }

    /// Drops the oldest files until both bounds hold.
    public func trim() {
        var files = pending()
        var total = files.reduce(0) { $0 + size($1) }
        while !files.isEmpty, files.count > limit || total > maxBytes {
            let oldest = files.removeFirst()
            total -= size(oldest)
            remove(oldest)
        }
    }
}
