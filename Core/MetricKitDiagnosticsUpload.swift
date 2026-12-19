import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Pure half of the L09 MetricKit reporter (`App/MetricKitReporter.swift`): flag, payload
/// filtering, the on-disk queue and the upload request. Contract: docs/questify-2026/METRICKIT.md.
public enum MetricKitDiagnosticsUpload {
    public static let path = "api/app/diagnostics/metrickit"
    /// Info.plist boolean. Absent means off; the backend route does not exist yet.
    public static let enabledInfoKey = "QuestifyMetricKitUpload"
    public static let schemaVersion = 1

    public enum Kind: String, Sendable { case diagnostic, metric }

    /// Only crash and hang diagnostics leave the device; CPU, disk-write and launch exceptions stay local.
    static let diagnosticKeys: Set<String> = ["timeStampBegin", "timeStampEnd", "crashDiagnostics", "hangDiagnostics"]
    /// Aggregates only: launch/responsiveness histograms, journey signposts and device metadata.
    static let metricKeys: Set<String> = ["timeStampBegin", "timeStampEnd", "metaData", "applicationLaunchMetrics",
                                          "applicationResponsivenessMetrics", "signpostMetrics"]

    /// The enabled upload URL, or nil when the flag is off or the base URL is unusable.
    public static func endpoint(info: [String: Any]) -> URL? {
        let flag = info[enabledInfoKey]
        let enabled = (flag as? Bool) ?? ((flag as? String).map { ["1", "yes", "true"].contains($0.lowercased()) } ?? false)
        guard enabled, let raw = info["QuestifyAPIBaseURL"] as? String,
              let base = URL(string: raw.hasSuffix("/") ? raw : raw + "/"),
              base.scheme == "https", base.host?.isEmpty == false else { return nil }
        return URL(string: path, relativeTo: base)?.absoluteURL
    }

    /// Keeps only the allowed top-level keys of a MetricKit `jsonRepresentation()`. Returns nil when a
    /// diagnostic payload carries no crash and no hang, so nothing is queued for it.
    public static func filtered(_ json: Data, kind: Kind) -> [String: Any]? {
        guard let object = try? JSONSerialization.jsonObject(with: json) as? [String: Any] else { return nil }
        let allowed = kind == .diagnostic ? diagnosticKeys : metricKeys
        let kept = object.filter { allowed.contains($0.key) }
        if kind == .diagnostic {
            let crashes = (kept["crashDiagnostics"] as? [Any])?.count ?? 0
            let hangs = (kept["hangDiagnostics"] as? [Any])?.count ?? 0
            guard crashes + hangs > 0 else { return nil }
        }
        return kept.isEmpty ? nil : kept
    }

    /// Anonymous envelope: app version/build, OS and device model; no account, device id or location.
    public static func envelope(kind: Kind, payload: [String: Any], app: [String: String]) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["schema": schemaVersion, "kind": kind.rawValue,
                                                    "app": app, "payload": payload], options: [.sortedKeys])
    }

    public static func request(endpoint: URL, body: Data) -> URLRequest {
        var request = URLRequest(url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        return request
    }

    public enum Outcome: Equatable { case sent, drop, keep }
    /// 2xx sent; 4xx other than 408/429 will never succeed, so drop; anything else retries next launch.
    public static func outcome(status: Int?) -> Outcome {
        guard let status else { return .keep }
        if (200..<300).contains(status) { return .sent }
        if (400..<500).contains(status), status != 408, status != 429 { return .drop }
        return .keep
    }
}

/// Bounded on-disk queue of envelopes waiting for upload. Oldest files are dropped past `limit`.
public struct MetricKitPendingStore {
    public let directory: URL
    public let limit: Int
    public init(directory: URL, limit: Int = 20) { self.directory = directory; self.limit = limit }

    @discardableResult
    public func save(_ body: Data, now: Date = Date()) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let name = String(format: "%013.0f-%@.json", now.timeIntervalSince1970 * 1000, UUID().uuidString)
        let url = directory.appendingPathComponent(name)
        try body.write(to: url, options: .atomic)
        for old in pending().dropLast(limit) { remove(old) }
        return url
    }

    /// Oldest first.
    public func pending() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    public func remove(_ url: URL) { try? FileManager.default.removeItem(at: url) }
}
