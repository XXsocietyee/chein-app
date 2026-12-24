import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Version 1.0 has no AI features: no AI address leaves the device, for any host, and what is not AI still does.
final class AIFeatureRoutesTests: XCTestCase {
    private final class Recorder: HTTPTransport, @unchecked Sendable {
        var paths: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            paths.append(request.url?.path ?? "")
            return (Data(#"{"code":200}"#.utf8), 200)
        }
    }

    /// China, a US host and a test host.
    private let hosts = [ReviewedMarketLaunch.chinaProductionBaseURL, "https://us.example.com", "https://8120.example.test/native"]

    private let closed = [
        "api/ai/npc/shop-chat", "api/ai/npc/voice-chat", "api/ai/npc/chat", "api/ai/npc/chat/request", "api/ai/npc/merchant-chat",
        "api/ai/club/design", "api/ai/template/fill", "api/ai/safety/precheck", "api/ai/merchant/insight", "api/ai/merchant/task-suggest",
        "api/ai/theme/draft", "api/ai/theme/draft/quota", "api/ai/theme/draft/prepare", "api/ai/theme/draft/execute",
        "api/ai/theme/draft/request", "api/ai/theme/draft/recovery", "api/ai/theme/merchant-plan",
        "api/ai/node/generate", "api/ai/chapter/overview",
        "api/merchant/npc/profile", "api/merchant/npc/save", "api/merchant/npc/review",
        "api/merchant/npc/voice/enroll", "api/merchant/npc/voice/status", "api/merchant/npc/voice/reset", "api/merchant/npc/avatar/generate",
        "api/merchant/chapter-node/npc/voice/enroll", "api/merchant/chapter-node/npc/voice/status", "api/merchant/chapter-node/npc/voice/reset"
    ]

    private let sent = [
        ("GET", "api/ai/npc/chat/data/export"), ("POST", "api/ai/npc/chat/data/delete"),
        ("GET", "api/ai/npc/profile"), ("GET", "api/ai/npc/event"),
        ("POST", "api/play/puzzle/hint"), ("POST", "api/play/hint/unlock"),
        ("POST", "api/merchant/chapter-node/npc/detail"), ("POST", "api/merchant/chapter-node/npc/save")
    ]

    private func request(_ host: String, _ path: String, _ method: String = "POST") throws -> URLRequest {
        var request = URLRequest(url: try XCTUnwrap(URL(string: host)).appendingPathComponent(path))
        request.httpMethod = method
        request.setValue("synthetic-token", forHTTPHeaderField: "Authorization")
        return request
    }

    func testAIIsOffAndCreationCannotBeOnAlone() {
        XCTAssertFalse(PlayerLaunch.aiFeaturesEnabled)
        XCTAssertTrue(PlayerLaunch.aiFeaturesEnabled || !PlayerLaunch.aiCreationEnabled)
    }

    func testNoAIAddressReachesTheTransportOnAnyHost() async throws {
        let recorder = Recorder()
        let transport = ChinaReviewedProductionTransport(underlying: recorder)
        for host in hosts {
            for path in closed {
                for method in ["GET", "POST"] {
                    do {
                        _ = try await transport.send(try request(host, path, method))
                        XCTFail("\(method) \(host) \(path)")
                    } catch { XCTAssertEqual(error as? APIError, .notConfigured, path) }
                }
            }
        }
        XCTAssertEqual(recorder.paths, [])
    }

    func testRecordsHintsAndWrittenLinesAreSentOnEveryHost() async throws {
        let recorder = Recorder()
        let transport = ChinaReviewedProductionTransport(underlying: recorder)
        for host in hosts {
            for (method, path) in sent {
                do { _ = try await transport.send(try request(host, path, method)) } catch { XCTFail("\(host) \(path): \(error)") }
            }
        }
        XCTAssertEqual(recorder.paths.count, hosts.count * sent.count)
    }

    func testAddressesAreReadBySegment() {
        for path in ["/prod-api/api/ai/npc/shop-chat", "/API/AI/npc/chat", "//api//ai/club/design/", "/api/ai"] {
            XCTAssertTrue(AIFeatureRoutes.contains(path: path), path)
        }
        for path in ["/api/aid/list", "/api/merchant/npcs", "/api/merchant/info", "/api/play/puzzle/hint", "/api/topic/cast/voice", "/ai/api", ""] {
            XCTAssertFalse(AIFeatureRoutes.contains(path: path), path)
        }
        // A child of an open address is not open.
        XCTAssertTrue(AIFeatureRoutes.contains(path: "/api/ai/npc/profile/raw"))
    }

    func testTheFlagOpensTheAddressesAgain() throws {
        for path in closed { XCTAssertNoThrow(try AIFeatureRoutes.refuse(try request(hosts[1], path), enabled: true), path) }
        let dotted = URLRequest(url: try XCTUnwrap(URL(string: "https://us.example.com/api/play/../ai/npc/chat")))
        XCTAssertThrowsError(try AIFeatureRoutes.refuse(dotted, enabled: false))
    }

    func testAIPagesAreClosedByLink() {
        for page in PlayerLaunch.aiPages {
            XCTAssertNotNil(MiniProgramPage(rawValue: page), page)
            XCTAssertTrue(PlayerLaunch.isClosedAIPage(page), page)
            XCTAssertFalse(PlayerLaunch.isClosedAIPage(page, enabled: true), page)
        }
        XCTAssertFalse(PlayerLaunch.isClosedAIPage("pages/merchant/marketing/index"))
    }

    @MainActor func testTheG6SourceRefusesAIAndStillReadsWrittenLines() async throws {
        let recorder = Recorder()
        let source = G6CapabilitySource(configuration: try APIConfiguration(baseURL: try XCTUnwrap(URL(string: hosts[1]))), transport: recorder)
        do {
            _ = try await source.npcChat(requestID: "0f8fad5b-d9cb-469f-a165-70867728950e", bizID: 7, message: "hello", token: "session-token")
            XCTFail("chat")
        } catch { XCTAssertEqual(error as? G6Refusal, .notAdmitted) }
        do { _ = try await source.aiDraftRecovery(beforeID: nil, token: "session-token"); XCTFail("draft") }
        catch { XCTAssertEqual(error as? G6Refusal, .notAdmitted) }
        _ = try await source.npcGlobalProfile(token: "session-token")
        XCTAssertEqual(recorder.paths, ["/api/ai/npc/profile"])
    }
}
