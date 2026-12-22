import XCTest
@testable import QuestifyCore

/// Contract: chengyin `docs/api/diagnostics.md` (PR #423) and `docs/api/platform-metrics.md` §1 (PR #416).
final class MetricKitDiagnosticsUploadTests: XCTestCase {
    private let base = URL(string: "https://api.example.com/")!

    private func facts(region: String? = "CN", testBuild: Bool = true) -> MetricKitDiagnosticsUpload.AppFacts {
        .init(shortVersion: "1.4.0", build: "212", osVersion: "iOS 18.2.0", deviceModel: "iPhone16,1", region: region, testBuild: testBuild)
    }

    private func object(_ data: Data) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testPathAndFlag() {
        XCTAssertEqual(MetricKitDiagnosticsUpload.path, "api/app/diagnostics")
        XCTAssertEqual(MetricKitDiagnosticsUpload.featureKey, "appDiagnostics")
        XCTAssertTrue(LaunchFeatureFlags.knownKeys.contains("appDiagnostics"))
        XCTAssertTrue(LaunchFeatureFlags.knownKeys.contains("platformMetrics"))
        let flags = try? LaunchFeatureFlags.decode(Data(#"{"code":200,"data":{"appDiagnostics":true,"platformMetrics":"true"}}"#.utf8))
        XCTAssertEqual(flags?.isOn("appDiagnostics"), true)
        XCTAssertEqual(flags?.isOn("platformMetrics"), false, "only a literal JSON true enables a flag")
    }

    func testPayloadKeepsTheServerKeysOnly() throws {
        let json = try JSONSerialization.data(withJSONObject: [
            "timeStampBegin": "2026-12-17 00:00:00", "timeStampEnd": "2026-12-17 23:59:59",
            "crashDiagnostics": [["version": "1.0.0", "callStackTree": [:], "diagnosticMetaData": [:]]],
            "hangDiagnostics": [], "cpuExceptionDiagnostics": [["x": 1]], "diskWriteExceptionDiagnostics": [],
            "appLaunchDiagnostics": [], "metaData": ["deviceType": "x"], "somethingElse": 1
        ] as [String: Any])
        let kept = try object(XCTUnwrap(MetricKitDiagnosticsUpload.payload(json)))
        XCTAssertEqual(Set(kept.keys), ["timeStampBegin", "timeStampEnd", "crashDiagnostics", "hangDiagnostics",
                                        "cpuExceptionDiagnostics", "diskWriteExceptionDiagnostics", "appLaunchDiagnostics"])
    }

    func testPayloadDropsAppComposedExceptionText() throws {
        let reason: [String: Any] = ["composedMessage": "user typed SECRET-NAME 555-0100", "formatString": "%@ is invalid",
                                     "arguments": ["SECRET-NAME"], "name": "NSInvalidArgumentException", "type": "NSException",
                                     "className": "NSException", "exceptionType": 1]
        let json = try JSONSerialization.data(withJSONObject: [
            "crashDiagnostics": [["diagnosticMetaData": ["objectiveCexceptionReason": reason, "exceptionType": 1],
                                  "callStackTree": ["callStacks": []]]]
        ] as [String: Any])
        let kept = try XCTUnwrap(MetricKitDiagnosticsUpload.payload(json))
        let text = String(decoding: kept, as: UTF8.self)
        XCTAssertFalse(text.contains("composedMessage"))
        XCTAssertFalse(text.contains("arguments"))
        XCTAssertFalse(text.contains("SECRET-NAME"))
        let crash = try XCTUnwrap((try object(kept))["crashDiagnostics"] as? [[String: Any]]).first
        let meta = try XCTUnwrap(crash?["diagnosticMetaData"] as? [String: Any])
        let exception = try XCTUnwrap(meta["objectiveCexceptionReason"] as? [String: Any])
        XCTAssertEqual(Set(exception.keys), ["formatString", "name", "type", "className", "exceptionType"])
        XCTAssertNotNil(crash?["callStackTree"] as? [String: Any], "call stacks stay")
    }

    func testPayloadRefusesWhatTheServerRefuses() throws {
        let empty = try JSONSerialization.data(withJSONObject: ["crashDiagnostics": [], "hangDiagnostics": [], "timeStampBegin": "a"] as [String: Any])
        XCTAssertNil(MetricKitDiagnosticsUpload.payload(empty), "诊断 payload 不含任何诊断")
        let notObjects = try JSONSerialization.data(withJSONObject: ["crashDiagnostics": [1]] as [String: Any])
        XCTAssertNil(MetricKitDiagnosticsUpload.payload(notObjects), "<key> 的元素必须是对象")
        let notArray = try JSONSerialization.data(withJSONObject: ["crashDiagnostics": ["a": 1], "hangDiagnostics": [["b": 1]]] as [String: Any])
        XCTAssertNil(MetricKitDiagnosticsUpload.payload(notArray), "<key> 必须是数组")
        XCTAssertNil(MetricKitDiagnosticsUpload.payload(Data("not json".utf8)))
        let huge = try JSONSerialization.data(withJSONObject: ["hangDiagnostics": [["blob": String(repeating: "x", count: 270_000)]]] as [String: Any])
        XCTAssertNil(MetricKitDiagnosticsUpload.payload(huge), "单个诊断 payload 过大")
    }

    func testFactsFollowTheServerPatterns() {
        let good = facts()
        XCTAssertEqual(good.appVersion, "1.4.0+212")
        XCTAssertEqual(good.deviceModel, "iPhone16,1")
        XCTAssertEqual(good.region, "CN")
        let bad = MetricKitDiagnosticsUpload.AppFacts(shortVersion: "1.4 beta", build: nil, osVersion: "iOS 18 ✓",
                                                       deviceModel: "Lin's iPhone", region: "CHN", testBuild: false)
        XCTAssertNil(bad.appVersion)
        XCTAssertNil(bad.osVersion)
        XCTAssertNil(bad.deviceModel, "never the user-set device name")
        XCTAssertNil(bad.region)
        XCTAssertEqual(MetricKitDiagnosticsUpload.AppFacts(shortVersion: nil, build: nil, osVersion: nil, deviceModel: nil,
                                                           region: "us", testBuild: false).region, "US")
    }

    func testBodyAndRequest() throws {
        let payload = try XCTUnwrap(MetricKitDiagnosticsUpload.payload(try JSONSerialization.data(withJSONObject: [
            "timeStampBegin": "2026-12-17 00:00:00", "hangDiagnostics": [["diagnosticMetaData": ["hangDuration": "3 sec"]]]] as [String: Any])))
        let body = try MetricKitDiagnosticsUpload.body(payloads: [payload, payload], facts: facts(testBuild: false))
        let root = try object(body)
        XCTAssertEqual(root["platform"] as? String, "ios")
        XCTAssertEqual(root["appVersion"] as? String, "1.4.0+212")
        XCTAssertEqual(root["osVersion"] as? String, "iOS 18.2.0")
        XCTAssertEqual(root["deviceModel"] as? String, "iPhone16,1")
        XCTAssertEqual(root["region"] as? String, "CN")
        XCTAssertEqual(root["testBuild"] as? Bool, false)
        let payloads = try XCTUnwrap(root["payloads"] as? [[String: Any]], "objects, never base64 strings")
        XCTAssertEqual(payloads.count, 2)
        XCTAssertNotNil(payloads[0]["hangDiagnostics"] as? [Any])

        let request = MetricKitDiagnosticsUpload.request(baseURL: base, token: "Bearer test-token", body: body)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/app/diagnostics")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
        XCTAssertFalse(request.httpShouldHandleCookies)
    }

    func testBatchesStayInsideServerLimits() {
        XCTAssertEqual(MetricKitDiagnosticsUpload.nextBatch(sizes: []), 0)
        XCTAssertEqual(MetricKitDiagnosticsUpload.nextBatch(sizes: Array(repeating: 1_000, count: 9)), 5, "at most 5 per request")
        XCTAssertEqual(MetricKitDiagnosticsUpload.nextBatch(sizes: [200_000, 200_000, 200_000]), 2, "body at most 512 KB")
        XCTAssertEqual(MetricKitDiagnosticsUpload.nextBatch(sizes: [262_144, 262_144]), 1)
    }

    func testOutcomeFollowsTheContractTable() {
        func reply(_ code: Int, _ msg: String = "") -> Data { Data(#"{"code":\#(code),"msg":"\#(msg)"}"#.utf8) }
        let ok = Data(#"{"code":200,"msg":"操作成功","data":{"accepted":1,"duplicates":1}}"#.utf8)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 200, body: ok), .sent)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 200, body: reply(500, "诊断上报需要登录")), .keep)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 200, body: reply(503, "诊断上报未开启")), .keep)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 200, body: reply(500, "访问过于频繁，请稍候再试")), .keep)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 200, body: reply(413, "诊断数据过大")), .split)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 200, body: reply(400, "payloads 不能为空")), .drop)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 413, body: nil), .split)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 401, body: nil), .keep)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 404, body: nil), .keep, "route not deployed yet: keep")
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: 503, body: nil), .keep)
        XCTAssertEqual(MetricKitDiagnosticsUpload.outcome(status: nil, body: nil), .keep)
    }

    func testBufferIsBoundedByCountAndBytes() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = MetricKitPendingStore(directory: dir, limit: 3)
        for i in 0..<5 { try store.save(Data("\(i)".utf8), now: Date(timeIntervalSince1970: TimeInterval(1000 + i))) }
        XCTAssertEqual(try store.pending().map { String(decoding: try Data(contentsOf: $0), as: UTF8.self) }, ["2", "3", "4"])

        let bytes = MetricKitPendingStore(directory: dir.appendingPathComponent("b"), limit: 20, maxBytes: 250)
        for i in 0..<4 { try bytes.save(Data(repeating: UInt8(48 + i), count: 100), now: Date(timeIntervalSince1970: TimeInterval(2000 + i))) }
        XCTAssertEqual(bytes.pending().count, 2, "oldest dropped past the byte bound")
        XCTAssertEqual(MetricKitPendingStore.defaultLimit, 20)
        XCTAssertEqual(MetricKitPendingStore.defaultMaxBytes, 2 * 1024 * 1024)
    }

    @MainActor func testAnalyticsAttributionFields() {
        let fields = AnalyticsEventClient.attribution(facts(region: "US", testBuild: true))
        XCTAssertEqual(fields, ["platform": .string("ios"), "appVersion": .string("1.4.0+212"), "region": .string("US"),
                                "testBuild": .bool(true)])
        let body = AnalyticsEventClient.batchBody([], attribution: fields.merging(["events": .string("x"), "other": .bool(true)]) { $1 })
        XCTAssertEqual(body["events"], .array([]), "attribution can never replace the event list")
        XCTAssertNil(body["other"])
        XCTAssertEqual(AnalyticsEventClient.batchBody([], attribution: [:]), ["events": .array([])], "flag off: body unchanged")
    }
}
