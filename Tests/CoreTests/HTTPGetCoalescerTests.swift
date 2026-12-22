import Foundation
import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// PERF-1224: identical GETs share one request; writes and other tokens never see a shared copy.
final class HTTPGetCoalescerTests: XCTestCase {
    private actor Counter {
        var value = 0
        func bump() -> Int { value += 1; return value }
    }

    private func request(_ path: String, token: String = "a", method: String = "GET") -> URLRequest {
        var request = URLRequest(url: URL(string: "https://example.invalid/\(path)")!)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }

    func testOnlyBodylessGetsHaveAKey() {
        XCTAssertNotNil(HTTPGetCoalescer.Key(request("x")))
        XCTAssertNil(HTTPGetCoalescer.Key(request("x", method: "POST")))
        var withBody = request("x")
        withBody.httpBody = Data("{}".utf8)
        XCTAssertNil(HTTPGetCoalescer.Key(withBody))
        XCTAssertNotEqual(HTTPGetCoalescer.Key(request("x", token: "a")), HTTPGetCoalescer.Key(request("x", token: "b")))
    }

    func testConcurrentIdenticalGetsShareOneFetchAndRecentCopyIsReused() async throws {
        let coalescer = HTTPGetCoalescer()
        let counter = Counter()
        let key = try XCTUnwrap(HTTPGetCoalescer.Key(request("feed")))
        let fetch: @Sendable () async throws -> HTTPGetCoalescer.Response = {
            let n = await counter.bump()
            try await Task.sleep(nanoseconds: 50_000_000)
            return HTTPGetCoalescer.Response(data: Data("\(n)".utf8), status: 200, headers: [:])
        }
        async let first = coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        async let second = coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        let (a, b) = try await (first, second)
        XCTAssertEqual(a.data, b.data)
        let third = try await coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        XCTAssertEqual(third.data, a.data)
        let fetches = await counter.value
        XCTAssertEqual(fetches, 1)
    }

    func testInvalidateAndNonDefaultPolicyAndErrorsAreNotReused() async throws {
        let coalescer = HTTPGetCoalescer()
        let counter = Counter()
        let key = try XCTUnwrap(HTTPGetCoalescer.Key(request("feed")))
        let ok: @Sendable () async throws -> HTTPGetCoalescer.Response = {
            let n = await counter.bump()
            return HTTPGetCoalescer.Response(data: Data("\(n)".utf8), status: 200, headers: [:])
        }
        _ = try await coalescer.response(for: key, reuseRecent: true, fetch: ok)
        await coalescer.invalidate()
        _ = try await coalescer.response(for: key, reuseRecent: true, fetch: ok)
        _ = try await coalescer.response(for: key, reuseRecent: false, fetch: ok)
        var fetches = await counter.value
        XCTAssertEqual(fetches, 3)

        let failing = try XCTUnwrap(HTTPGetCoalescer.Key(request("broken")))
        let error: @Sendable () async throws -> HTTPGetCoalescer.Response = {
            _ = await counter.bump()
            return HTTPGetCoalescer.Response(data: Data(), status: 500, headers: [:])
        }
        _ = try await coalescer.response(for: failing, reuseRecent: true, fetch: error)
        _ = try await coalescer.response(for: failing, reuseRecent: true, fetch: error)
        fetches = await counter.value
        XCTAssertEqual(fetches, 5)
    }
}
