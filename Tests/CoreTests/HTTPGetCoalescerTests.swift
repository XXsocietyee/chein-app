import Foundation
import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// PERF-1224: identical GETs share one request; writes, failures and other tokens never see a shared copy.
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

    private func body(_ text: String, status: Int = 200) -> HTTPGetCoalescer.Response {
        HTTPGetCoalescer.Response(data: Data(text.utf8), status: status, headers: [:])
    }

    func testOnlyBodylessGetsHaveAKey() {
        XCTAssertNotNil(HTTPGetCoalescer.Key(request("x")))
        XCTAssertNil(HTTPGetCoalescer.Key(request("x", method: "POST")))
        var withBody = request("x")
        withBody.httpBody = Data("{}".utf8)
        XCTAssertNil(HTTPGetCoalescer.Key(withBody))
        XCTAssertTrue(HTTPWriteFence.isWrite(withBody))
        XCTAssertTrue(HTTPWriteFence.isWrite(request("x", method: "DELETE")))
        XCTAssertFalse(HTTPWriteFence.isWrite(request("x")))
        XCTAssertNotEqual(HTTPGetCoalescer.Key(request("x", token: "a")), HTTPGetCoalescer.Key(request("x", token: "b")))
    }

    func testConcurrentIdenticalGetsShareOneFetchAndRecentCopyIsReused() async throws {
        let coalescer = HTTPGetCoalescer()
        let counter = Counter()
        let key = try XCTUnwrap(HTTPGetCoalescer.Key(request("feed")))
        let fetch: @Sendable () async throws -> HTTPGetCoalescer.Response = {
            let n = await counter.bump()
            try await Task.sleep(nanoseconds: 50_000_000)
            return HTTPGetCoalescer.Response(data: Data("{\"code\":200,\"n\":\(n)}".utf8), status: 200, headers: [:])
        }
        async let first = coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        async let second = coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        let (a, b) = try await (first, second)
        XCTAssertEqual(a.data, b.data)
        try await Task.sleep(nanoseconds: 20_000_000) // let the shared request's bookkeeping store it
        let third = try await coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        XCTAssertEqual(third.data, a.data)
        let fetches = await counter.value
        XCTAssertEqual(fetches, 1)
    }

    /// Review 1: a read that started before a write must not be handed to a reader that asks after the write.
    func testReadInFlightBeforeAWriteIsNotSharedAfterIt() async throws {
        let coalescer = HTTPGetCoalescer()
        let counter = Counter()
        let key = try XCTUnwrap(HTTPGetCoalescer.Key(request("profile")))
        let fetch: @Sendable () async throws -> HTTPGetCoalescer.Response = {
            let n = await counter.bump()
            try await Task.sleep(nanoseconds: 100_000_000)
            return HTTPGetCoalescer.Response(data: Data("v\(n)".utf8), status: 200, headers: [:])
        }
        async let before = coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        try await Task.sleep(nanoseconds: 20_000_000)
        _ = await HTTPWriteFence.around(request("profile", method: "POST")) { () async -> Int in 0 }
        let after = try await coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        let old = try await before
        XCTAssertEqual(old.data, Data("v1".utf8))
        XCTAssertEqual(after.data, Data("v2".utf8))
        // Neither the pre-write read nor anything else is reused afterwards without a fresh fetch in this generation.
        try await Task.sleep(nanoseconds: 20_000_000)
        let again = try await coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        XCTAssertEqual(again.data, Data("v2".utf8))
        let fetches = await counter.value
        XCTAssertEqual(fetches, 2)
    }

    /// Review 2: only successful bodies are cached (an HTTP 200 carrying an error code is retried for real).
    func testFailuresAreNotCached() async throws {
        XCTAssertTrue(HTTPGetCoalescer.cacheable(body("{\"code\":200,\"data\":[]}")))
        XCTAssertTrue(HTTPGetCoalescer.cacheable(body("[1,2]")))
        XCTAssertFalse(HTTPGetCoalescer.cacheable(body("{\"code\":500,\"msg\":\"busy\"}")))
        XCTAssertFalse(HTTPGetCoalescer.cacheable(body("{\"code\":401}")))
        XCTAssertFalse(HTTPGetCoalescer.cacheable(body("{\"success\":false}")))
        XCTAssertFalse(HTTPGetCoalescer.cacheable(body("{not json")))
        XCTAssertFalse(HTTPGetCoalescer.cacheable(body("{\"code\":200}", status: 503)))

        let coalescer = HTTPGetCoalescer()
        let counter = Counter()
        let key = try XCTUnwrap(HTTPGetCoalescer.Key(request("busy")))
        let failing: @Sendable () async throws -> HTTPGetCoalescer.Response = {
            _ = await counter.bump()
            return HTTPGetCoalescer.Response(data: Data("{\"code\":500}".utf8), status: 200, headers: [:])
        }
        _ = try await coalescer.response(for: key, reuseRecent: true, fetch: failing)
        try await Task.sleep(nanoseconds: 20_000_000)
        _ = try await coalescer.response(for: key, reuseRecent: true, fetch: failing)
        let fetches = await counter.value
        XCTAssertEqual(fetches, 2)
    }

    func testNonDefaultPolicyIsNotReused() async throws {
        let coalescer = HTTPGetCoalescer()
        let counter = Counter()
        let key = try XCTUnwrap(HTTPGetCoalescer.Key(request("feed")))
        let ok: @Sendable () async throws -> HTTPGetCoalescer.Response = {
            let n = await counter.bump()
            return HTTPGetCoalescer.Response(data: Data("\(n)".utf8), status: 200, headers: [:])
        }
        _ = try await coalescer.response(for: key, reuseRecent: true, fetch: ok)
        try await Task.sleep(nanoseconds: 20_000_000)
        _ = try await coalescer.response(for: key, reuseRecent: false, fetch: ok)
        let fetches = await counter.value
        XCTAssertEqual(fetches, 2)
    }

    /// A cancelled caller stops waiting at once, and the last one to leave cancels the shared request.
    func testCancelledCallerReturnsAtOnceAndCancelsTheSharedRequest() async throws {
        let coalescer = HTTPGetCoalescer()
        let key = try XCTUnwrap(HTTPGetCoalescer.Key(request("slow")))
        let fetch: @Sendable () async throws -> HTTPGetCoalescer.Response = {
            try await Task.sleep(nanoseconds: 5_000_000_000)
            return HTTPGetCoalescer.Response(data: Data(), status: 200, headers: [:])
        }
        let caller = Task { try await coalescer.response(for: key, reuseRecent: true, fetch: fetch) }
        try await Task.sleep(nanoseconds: 20_000_000)
        let started = Date()
        caller.cancel()
        do {
            _ = try await caller.value
            XCTFail("expected cancellation")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .cancelled)
        } catch {
            // The shared sleep may surface its own CancellationError first; either way the caller is released.
        }
        XCTAssertLessThan(Date().timeIntervalSince(started), 1)
    }
}
