import Foundation
import MetricKit
import UIKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// L09: MetricKit subscriber. Crash and hang diagnostics plus the daily metric aggregates (launch,
/// hang rate, journey signposts) are queued on disk and posted to `api/app/diagnostics/metrickit`
/// only when Info.plist `QuestifyMetricKitUpload` is true. Default off until the backend route
/// exists; see docs/questify-2026/METRICKIT.md.
final class MetricKitReporter: NSObject, MXMetricManagerSubscriber, @unchecked Sendable {
    static let shared = MetricKitReporter()

    private let store: MetricKitPendingStore
    private let endpoint: URL?
    private let queue = DispatchQueue(label: "Questify.MetricKitReporter", qos: .utility)
    private var flushing = false

    init(info: [String: Any] = Bundle.main.infoDictionary ?? [:],
         directory: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MetricKitPending", isDirectory: true)) {
        store = MetricKitPendingStore(directory: directory)
        endpoint = MetricKitDiagnosticsUpload.endpoint(info: info)
    }

    func start() {
        MXMetricManager.shared.add(self)
        queue.async { self.flush() }
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        enqueue(payloads.map { $0.jsonRepresentation() }, kind: .diagnostic)
    }

    func didReceive(_ payloads: [MXMetricPayload]) {
        enqueue(payloads.map { $0.jsonRepresentation() }, kind: .metric)
    }

    private func enqueue(_ payloads: [Data], kind: MetricKitDiagnosticsUpload.Kind) {
        let app = Self.appFacts()
        queue.async {
            for json in payloads {
                guard let payload = MetricKitDiagnosticsUpload.filtered(json, kind: kind),
                      let body = try? MetricKitDiagnosticsUpload.envelope(kind: kind, payload: payload, app: app) else { continue }
                try? self.store.save(body)
            }
            self.flush()
        }
    }

    /// Runs on `queue`. Sends oldest first, one at a time; stops at the first failure to retry next launch.
    private func flush() {
        // Nothing is uploaded before the usage agreement, after a refusal, or after a withdrawal; the queue stays on disk.
        guard let endpoint, !flushing, UsageConsentEnvironment.policy.granted else { return }
        let files = store.pending()
        guard !files.isEmpty else { return }
        flushing = true
        send(files[...], to: endpoint)
    }

    private func send(_ files: ArraySlice<URL>, to endpoint: URL) {
        guard let file = files.first, let body = try? Data(contentsOf: file) else { flushing = false; return }
        let request = MetricKitDiagnosticsUpload.request(endpoint: endpoint, body: body)
        URLSession.shared.dataTask(with: request) { _, response, _ in
            self.queue.async {
                switch MetricKitDiagnosticsUpload.outcome(status: (response as? HTTPURLResponse)?.statusCode) {
                case .sent, .drop:
                    self.store.remove(file)
                    self.send(files.dropFirst(), to: endpoint)
                case .keep:
                    self.flushing = false
                }
            }
        }.resume()
    }

    private static func appFacts() -> [String: String] {
        let info = Bundle.main.infoDictionary ?? [:]
        var system = utsname()
        uname(&system)
        let model = withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        return ["version": info["CFBundleShortVersionString"] as? String ?? "",
                "build": info["CFBundleVersion"] as? String ?? "",
                "market": info["QuestifyMarket"] as? String ?? "",
                "os": ProcessInfo.processInfo.operatingSystemVersionString,
                "model": model]
    }
}

/// Cold start interval: from `QuestifyApp.init` to the first root `onAppear`.
enum ColdStartSignpost {
    private static var interval: JourneyInterval?
    static func begin() { if interval == nil { interval = JourneySignposts.begin(.coldStart) } }
    static func end() { interval?.end() }
}
