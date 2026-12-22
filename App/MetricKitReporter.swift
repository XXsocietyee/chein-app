import Foundation
import MetricKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// L09: MetricKit subscriber. Each `MXDiagnosticPayload.jsonRepresentation()` is normalized into a `payloads[]` item
/// and kept in a bounded on-disk buffer (20 payloads / 2 MB). It is posted to `POST api/app/diagnostics`
/// (chengyin #423) only for a signed-in member, only when `/api/config/features` says `appDiagnostics: true`, and only
/// where the route capability offers the path. A 503 (flag off), login-required or rate-limited reply keeps the buffer.
/// See docs/questify-2026/METRICKIT.md.
final class MetricKitReporter: NSObject, MXMetricManagerSubscriber, @unchecked Sendable {
    static let shared = MetricKitReporter()

    /// Everything one upload pass needs, captured on the main actor.
    struct Upload: Sendable {
        let baseURL: URL
        let token: String
        let facts: MetricKitDiagnosticsUpload.AppFacts
    }

    private let store: MetricKitPendingStore
    private let queue = DispatchQueue(label: "Questify.MetricKitReporter", qos: .utility)
    private var flushing = false

    init(directory: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MetricKitPending", isDirectory: true)) {
        store = MetricKitPendingStore(directory: directory)
    }

    func start() {
        MXMetricManager.shared.add(self)
        queue.async { self.store.trim() }
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        let jsons = payloads.map { $0.jsonRepresentation() }
        queue.async {
            for json in jsons {
                guard let payload = MetricKitDiagnosticsUpload.payload(json) else { continue }
                try? self.store.save(payload)
            }
        }
    }

    /// Sends the buffer, oldest first, in batches the server accepts. Stops at the first reply that says keep.
    func upload(_ upload: Upload) {
        queue.async {
            // Nothing is uploaded before the usage agreement, after a refusal, or after a withdrawal; the queue stays on disk.
            guard !self.flushing, UsageConsentEnvironment.policy.granted else { return }
            let files = self.store.pending()
            guard !files.isEmpty else { return }
            self.flushing = true
            self.send(files[...], single: false, upload)
        }
    }

    /// Runs on `queue`.
    private func send(_ files: ArraySlice<URL>, single: Bool, _ upload: Upload) {
        guard !files.isEmpty else { flushing = false; return }
        let count = single ? 1 : MetricKitDiagnosticsUpload.nextBatch(sizes: files.prefix(MetricKitDiagnosticsUpload.maxPayloadsPerRequest).map(store.size))
        let batch = Array(files.prefix(max(count, 1)))
        let payloads = batch.compactMap { try? Data(contentsOf: $0) }
        guard payloads.count == batch.count,
              let body = try? MetricKitDiagnosticsUpload.body(payloads: payloads, facts: upload.facts) else {
            batch.forEach(store.remove) // unreadable or no longer JSON: it can never be sent
            send(files.dropFirst(batch.count), single: single, upload)
            return
        }
        let request = MetricKitDiagnosticsUpload.request(baseURL: upload.baseURL, token: upload.token, body: body)
        URLSession.shared.dataTask(with: request) { data, response, _ in
            self.queue.async {
                let status = (response as? HTTPURLResponse)?.statusCode
                switch MetricKitDiagnosticsUpload.outcome(status: status, body: data) {
                case .sent:
                    batch.forEach(self.store.remove)
                    self.send(files.dropFirst(batch.count), single: single, upload)
                case .split, .drop:
                    if batch.count > 1 {
                        // Too large, or one bad payload refused the whole batch: retry these one at a time.
                        self.send(files, single: true, upload)
                    } else {
                        batch.forEach(self.store.remove)
                        self.send(files.dropFirst(batch.count), single: single, upload)
                    }
                case .keep:
                    self.flushing = false
                }
            }
        }.resume()
    }

    /// Hardware identifier (`iPhone16,1`), never the user-set device name.
    static func deviceModel() -> String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }

    static func osVersion() -> String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "iOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    /// TestFlight and debug builds count as test builds (`testBuild`, `is_test_account` on the server).
    static var isTestBuild: Bool {
        #if DEBUG
        return true
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }
}

/// Cold start interval: from `QuestifyApp.init` to the first root `onAppear`.
enum ColdStartSignpost {
    private static var interval: JourneyInterval?
    static func begin() { if interval == nil { interval = JourneySignposts.begin(.coldStart) } }
    static func end() { interval?.end() }
}
