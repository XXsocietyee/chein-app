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

/// Review fixes: no shared copy across a write, no cached failures, cancelled callers leave at once, and writes outside
/// `URLSessionTransport` invalidate too. Every fetch here is held on a continuation the test releases; no sleeps.
final class HTTPGetCoalescerOrderingTests: XCTestCase {
    /// Holds each fetch until the test releases it, in start order.
    private actor Gate {
        private var held: [CheckedContinuation<Void, Never>] = []
        private var startWaiters: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []
        private(set) var starts = 0

        func enter() async {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                held.append(continuation)
                starts += 1
                let ready = startWaiters.filter { $0.count <= starts }
                startWaiters.removeAll { $0.count <= starts }
                ready.forEach { $0.continuation.resume() }
            }
        }

        func waitForStarts(_ count: Int) async {
            if starts >= count { return }
            await withCheckedContinuation { startWaiters.append((count, $0)) }
        }

        /// Releases the fetch that started `index`-th (0-based).
        func release(_ index: Int) { held[index].resume() }
    }

    private actor Count {
        var value = 0
        func bump() { value += 1 }
    }

    private func makeKey(_ path: String) throws -> HTTPGetCoalescer.Key {
        var request = URLRequest(url: try XCTUnwrap(URL(string: "https://example.invalid/\(path)")))
        request.setValue("Bearer a", forHTTPHeaderField: "Authorization")
        return try XCTUnwrap(HTTPGetCoalescer.Key(request))
    }

    /// A fetch that waits at the gate, then answers `label` and whether its own task was cancelled.
    private func gated(_ gate: Gate, _ label: String) -> @Sendable () async throws -> HTTPGetCoalescer.Response {
        {
            await gate.enter()
            let body = "\(label)|cancelled=\(Task.isCancelled)"
            return HTTPGetCoalescer.Response(data: Data(body.utf8), status: 200, headers: [:])
        }
    }

    /// A fetch that answers at once, so a caller that wrongly starts its own request fails an assertion instead of hanging.
    private func immediate(_ label: String) -> @Sendable () async throws -> HTTPGetCoalescer.Response {
        { HTTPGetCoalescer.Response(data: Data("\(label)|own".utf8), status: 200, headers: [:]) }
    }

    private func text(_ response: HTTPGetCoalescer.Response) -> String { String(decoding: response.data, as: UTF8.self) }

    /// Yields (never sleeps) until `count` callers wait on the shared request; a bound turns a regression into a failure.
    private func waitForCallers(_ count: Int, on coalescer: HTTPGetCoalescer, key: HTTPGetCoalescer.Key,
                                file: StaticString = #filePath, line: UInt = #line) async {
        for _ in 0..<100_000 {
            if await coalescer.callers(waitingOn: key) >= count { return }
            await Task.yield()
        }
        XCTFail("Expected \(count) waiting callers", file: file, line: line)
    }

    func testCallerAfterInvalidationStartsItsOwnRequestAndOldOneNeverRemovesOrStoresOverIt() async throws {
        let coalescer = HTTPGetCoalescer()
        let gate = Gate()
        let key = try makeKey("feed")
        let oldFetch = gated(gate, "old")
        let before = Task { try await coalescer.response(for: key, reuseRecent: true, fetch: oldFetch) }
        await gate.waitForStarts(1)
        await waitForCallers(1, on: coalescer, key: key)

        await coalescer.invalidate() // A write happened while "old" is still running.
        let newFetch = gated(gate, "new")
        let after = Task { try await coalescer.response(for: key, reuseRecent: true, fetch: newFetch) }
        await gate.waitForStarts(2) // The later caller did not join "old".
        await waitForCallers(1, on: coalescer, key: key)

        await gate.release(0)
        let old = try await before.value
        XCTAssertEqual(text(old), "old|cancelled=false") // A caller already waiting keeps the old request.

        // The old request's cleanup left the newer one in flight: a third caller joins it.
        let extraFetch = immediate("extra")
        let joiner = Task { try await coalescer.response(for: key, reuseRecent: true, fetch: extraFetch) }
        await waitForCallers(2, on: coalescer, key: key)
        let starts = await gate.starts
        XCTAssertEqual(starts, 2)

        await gate.release(1)
        let newer = try await after.value
        let joined = try await joiner.value
        XCTAssertEqual(text(newer), "new|cancelled=false")
        XCTAssertEqual(text(joined), "new|cancelled=false")

        // Only the post-write response was stored; "old" never was.
        let cached = try await coalescer.response(for: key, reuseRecent: true, fetch: immediate("unused"))
        XCTAssertEqual(text(cached), "new|cancelled=false")
        let finalStarts = await gate.starts
        XCTAssertEqual(finalStarts, 2)
    }

    func testBusinessErrorEnvelopeIsNotStoredButSuccessAndNonEnvelopeBodiesAre() async throws {
        let coalescer = HTTPGetCoalescer()
        let count = Count()
        func fetch(_ body: String, status: Int = 200) -> @Sendable () async throws -> HTTPGetCoalescer.Response {
            { await count.bump(); return HTTPGetCoalescer.Response(data: Data(body.utf8), status: status, headers: [:]) }
        }

        let failing = try makeKey("failing")
        let error = #"{"code":500,"msg":"busy","data":null}"#
        _ = try await coalescer.response(for: failing, reuseRecent: true, fetch: fetch(error))
        _ = try await coalescer.response(for: failing, reuseRecent: true, fetch: fetch(error))
        var fetches = await count.value
        XCTAssertEqual(fetches, 2, "An HTTP 200 with an error code must be fetched again")

        let ok = try makeKey("ok")
        _ = try await coalescer.response(for: ok, reuseRecent: true, fetch: fetch(#"{"code":200,"msg":"ok","data":[1]}"#))
        _ = try await coalescer.response(for: ok, reuseRecent: true, fetch: fetch("unused"))
        fetches = await count.value
        XCTAssertEqual(fetches, 3)

        let plain = try makeKey("plain")
        _ = try await coalescer.response(for: plain, reuseRecent: true, fetch: fetch("[1,2,3]"))
        _ = try await coalescer.response(for: plain, reuseRecent: true, fetch: fetch("unused"))
        fetches = await count.value
        XCTAssertEqual(fetches, 4)

        func reusable(_ body: String, status: Int = 200) -> Bool {
            HTTPGetCoalescer.isReusable(.init(data: Data(body.utf8), status: status, headers: [:]))
        }
        XCTAssertTrue(reusable(#"{"code":200,"data":{}}"#))
        XCTAssertFalse(reusable(#"  {"code":401,"msg":"login"}"#))
        XCTAssertFalse(reusable(#"{"code":409,"errorCode":"LOGIN_REQUIRED"}"#))
        XCTAssertFalse(reusable(#"{"code":200}"#, status: 500))
        // Not an envelope with a numeric code: unchanged behaviour (2xx is enough).
        XCTAssertTrue(reusable(#"{"rows":[]}"#))
        XCTAssertTrue(reusable(#"{"code":"E1"}"#))
        XCTAssertTrue(reusable("not json"))
        XCTAssertTrue(reusable(""))
    }

    func testCancelledCallerLeavesAtOnceWhileTheSharedRequestGoesOn() async throws {
        let coalescer = HTTPGetCoalescer()
        let gate = Gate()
        let key = try makeKey("shared")
        let oneFetch = gated(gate, "one")
        let starter = Task { try await coalescer.response(for: key, reuseRecent: true, fetch: oneFetch) }
        await gate.waitForStarts(1)
        let twoFetch = gated(gate, "two")
        let joiner = Task { try await coalescer.response(for: key, reuseRecent: true, fetch: twoFetch) }
        await waitForCallers(2, on: coalescer, key: key)

        // The caller that started the request leaves; the fetch is still held at the gate.
        starter.cancel()
        let left = await starter.result
        XCTAssertThrowsError(try left.get()) { XCTAssertTrue($0 is CancellationError) }

        // The joiner leaves too, before the fetch has returned.
        joiner.cancel()
        let alsoLeft = await joiner.result
        XCTAssertThrowsError(try alsoLeft.get()) { XCTAssertTrue($0 is CancellationError) }

        // The shared request was not cancelled: it still completes and stores, and a new caller gets it.
        let threeFetch = immediate("three")
        let late = Task { try await coalescer.response(for: key, reuseRecent: true, fetch: threeFetch) }
        await waitForCallers(1, on: coalescer, key: key)
        await gate.release(0)
        let response = try await late.value
        XCTAssertEqual(text(response), "one|cancelled=false")
        let starts = await gate.starts
        XCTAssertEqual(starts, 1)
    }

    func testAroundWriteInvalidatesOnlyForWrites() async throws {
        let coalescer = HTTPGetCoalescer()
        let count = Count()
        let key = try makeKey("profile")
        let fetch: @Sendable () async throws -> HTTPGetCoalescer.Response = {
            await count.bump(); return .init(data: Data("{}".utf8), status: 200, headers: [:])
        }
        _ = try await coalescer.response(for: key, reuseRecent: true, fetch: fetch)

        var read = URLRequest(url: try XCTUnwrap(URL(string: "https://example.invalid/other")))
        read.httpMethod = "GET"
        _ = try await HTTPGetCoalescer.aroundWrite(read, on: coalescer) { 0 }
        _ = try await coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        var fetches = await count.value
        XCTAssertEqual(fetches, 1, "A GET passing through must not drop the copies")

        var write = read
        write.httpMethod = "POST"
        struct Failed: Error {}
        do { _ = try await HTTPGetCoalescer.aroundWrite(write, on: coalescer) { () throws -> Int in throw Failed() } }
        catch { XCTAssertTrue(error is Failed) }
        _ = try await coalescer.response(for: key, reuseRecent: true, fetch: fetch)
        fetches = await count.value
        XCTAssertEqual(fetches, 2, "A failed write may still have reached the server, so it invalidates too")
    }

    /// An upload through `ResponseLimitedHTTPTransport` (not `URLSessionTransport`) drops the shared copies.
    func testUploadThroughResponseLimitedTransportInvalidatesSharedCopies() async throws {
        let count = Count()
        let key = try makeKey("upload-invalidation-\(UUID().uuidString)")
        let fetch: @Sendable () async throws -> HTTPGetCoalescer.Response = {
            await count.bump(); return .init(data: Data(#"{"code":200}"#.utf8), status: 200, headers: [:])
        }
        _ = try await HTTPGetCoalescer.shared.response(for: key, reuseRecent: true, fetch: fetch)
        _ = try await HTTPGetCoalescer.shared.response(for: key, reuseRecent: true, fetch: fetch)
        var fetches = await count.value
        XCTAssertEqual(fetches, 1)

        let url = try XCTUnwrap(URL(string: "https://api.example.com/api/common/uploadOSS"))
        var upload = URLRequest(url: url)
        upload.httpMethod = "POST"
        upload.httpBody = Data("fixture multipart bytes".utf8)
        let transport = ResponseLimitedHTTPTransport(enabled: true, makeTask: { _, exchange in
            CompletingUploadTask(exchange: exchange, url: url)
        })
        let (_, status) = try await transport.send(upload)
        XCTAssertEqual(status, 200)

        _ = try await HTTPGetCoalescer.shared.response(for: key, reuseRecent: true, fetch: fetch)
        fetches = await count.value
        XCTAssertEqual(fetches, 2)
    }
}

/// Inert fake: answers 200 synchronously on resume; never opens a connection.
private final class CompletingUploadTask: ResponseLimitedHTTPTask {
    private let exchange: ResponseLimitedHTTPExchange
    private let url: URL
    init(exchange: ResponseLimitedHTTPExchange, url: URL) { self.exchange = exchange; self.url = url }
    func resume() {
        guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: nil) else { return }
        _ = exchange.receive(response)
        exchange.receive(Data(#"{"code":200}"#.utf8))
        exchange.complete(error: nil)
    }
    func invalidateAndCancel() {}
}
