import XCTest
@testable import QuestifyCore

final class MetricKitDiagnosticsUploadTests: XCTestCase {
    private let base = "https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech/"

    func testUploadIsOffUnlessTheFlagIsSet() {
        XCTAssertNil(MetricKitDiagnosticsUpload.endpoint(info: ["QuestifyAPIBaseURL": base]))
        XCTAssertNil(MetricKitDiagnosticsUpload.endpoint(info: ["QuestifyAPIBaseURL": base, "QuestifyMetricKitUpload": false]))
        XCTAssertNil(MetricKitDiagnosticsUpload.endpoint(info: ["QuestifyAPIBaseURL": base, "QuestifyMetricKitUpload": "NO"]))
        XCTAssertNil(MetricKitDiagnosticsUpload.endpoint(info: ["QuestifyMetricKitUpload": true]))
        XCTAssertNil(MetricKitDiagnosticsUpload.endpoint(info: ["QuestifyAPIBaseURL": "http://127.0.0.1:8099", "QuestifyMetricKitUpload": true]))
    }

    func testEndpointJoinsTheGatewayPrefix() {
        XCTAssertEqual(MetricKitDiagnosticsUpload.endpoint(info: ["QuestifyAPIBaseURL": "https://www.chengyinhub.com/prod-api/", "QuestifyMetricKitUpload": true])?.absoluteString,
                       "https://www.chengyinhub.com/prod-api/api/app/diagnostics/metrickit")
        XCTAssertEqual(MetricKitDiagnosticsUpload.endpoint(info: ["QuestifyAPIBaseURL": "https://host.example/prod-api", "QuestifyMetricKitUpload": "YES"])?.absoluteString,
                       "https://host.example/prod-api/api/app/diagnostics/metrickit")
    }

    func testDiagnosticsKeepOnlyCrashesAndHangs() throws {
        let json = try JSONSerialization.data(withJSONObject: [
            "timeStampBegin": "a", "timeStampEnd": "b",
            "crashDiagnostics": [["callStackTree": [:]]], "hangDiagnostics": [],
            "cpuExceptionDiagnostics": [["x": 1]], "diskWriteExceptionDiagnostics": [["y": 1]],
        ])
        let kept = try XCTUnwrap(MetricKitDiagnosticsUpload.filtered(json, kind: .diagnostic))
        XCTAssertEqual(Set(kept.keys), ["timeStampBegin", "timeStampEnd", "crashDiagnostics", "hangDiagnostics"])

        let noCrash = try JSONSerialization.data(withJSONObject: ["cpuExceptionDiagnostics": [["x": 1]], "hangDiagnostics": []])
        XCTAssertNil(MetricKitDiagnosticsUpload.filtered(noCrash, kind: .diagnostic))
        XCTAssertNil(MetricKitDiagnosticsUpload.filtered(Data("not json".utf8), kind: .diagnostic))
    }

    func testMetricsKeepAggregatesOnly() throws {
        let json = try JSONSerialization.data(withJSONObject: [
            "signpostMetrics": [["signpostName": "play.enter"]], "applicationLaunchMetrics": [:],
            "locationActivityMetrics": [:], "networkTransferMetrics": [:],
        ])
        let kept = try XCTUnwrap(MetricKitDiagnosticsUpload.filtered(json, kind: .metric))
        XCTAssertEqual(Set(kept.keys), ["signpostMetrics", "applicationLaunchMetrics"])
    }

    func testEnvelopeAndRequest() throws {
        let body = try MetricKitDiagnosticsUpload.envelope(kind: .diagnostic, payload: ["hangDiagnostics": [1]], app: ["build": "24"])
        let decoded = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(decoded["schema"] as? Int, 1)
        XCTAssertEqual(decoded["kind"] as? String, "diagnostic")
        XCTAssertEqual((decoded["app"] as? [String: String])?["build"], "24")
        let request = MetricKitDiagnosticsUpload.request(endpoint: URL(string: base + "api/app/diagnostics/metrickit")!, body: body)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
    }

    func testOutcomeByStatus() {
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 204), .sent)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 404), .drop)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 413), .drop)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 429), .keep)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 503), .keep)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: nil), .keep)
    }

    func testPendingStoreIsBoundedAndOldestFirst() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = MetricKitPendingStore(directory: dir, limit: 3)
        for i in 0..<5 { try store.save(Data("\(i)".utf8), now: Date(timeIntervalSince1970: TimeInterval(1000 + i))) }
        let pending = store.pending()
        XCTAssertEqual(try pending.map { String(decoding: try Data(contentsOf: $0), as: UTF8.self) }, ["2", "3", "4"])
        store.remove(pending[0])
        XCTAssertEqual(store.pending().count, 2)
    }
}
