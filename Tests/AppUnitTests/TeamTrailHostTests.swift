import SwiftUI
import UIKit
import XCTest
@testable import Questify

/// games-1226: the live play page holds the team trail. A row or a sheet that goes away leaves it as it is; leaving the
/// run ends it, on the phone and on the server.
@MainActor final class TeamTrailHostTests: XCTestCase {
    private final class Wire: HTTPTransport, @unchecked Sendable {
        private let lock = NSLock()
        private var sent: [String] = []
        var log: [String] { lock.lock(); defer { lock.unlock() }; return sent }

        func send(_ request: URLRequest) async throws -> (Data, Int) {
            let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
            let last = request.url?.lastPathComponent ?? ""
            note("\(last) \(body)")
            let share = last == "consent" && body.contains("\"share\":true")
            let reply = #"{"code":200,"data":{"available":true,"share":\#(share),"decided":\#(last != "state"),"mutual":false,"teams":[]}}"#
            return (Data(reply.utf8), 200)
        }

        private func note(_ line: String) { lock.lock(); sent.append(line); lock.unlock() }
    }

    private final class Recorder: TeamTrailRecording {
        var points: [TeamTrailPoint] = []
        private(set) var running = false
        private(set) var starts = 0
        func start() { if !running { running = true; starts += 1 } }
        func stop() { running = false }
    }

    private func wait(_ what: String, until done: () -> Bool) async {
        for _ in 0..<200 where !done() { try? await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertTrue(done(), what)
    }

    private func sharing() async throws -> (TeamTrailHost, Recorder, Wire) {
        let wire = Wire(), recorder = Recorder()
        let service = PlayerGapService(baseURL: try XCTUnwrap(URL(string: "https://example.test")), accountID: 7,
                                       token: { "synthetic-token" }, transport: wire)
        let host = TeamTrailHost(recorder: recorder, access: { .precise })
        host.scene(active: true)
        host.start(service: service, activityID: 9, done: { 0 })
        await wait("the trail is read") { host.model?.state.available == true }
        XCTAssertFalse(host.recording, "nothing is recorded before the player says yes")
        let agreed = await host.model?.consent(true)
        XCTAssertEqual(agreed, true)
        host.follow()
        XCTAssertTrue(host.recording)
        XCTAssertTrue(recorder.running)
        return (host, recorder, wire)
    }

    func testRowsThatGoAwayNeitherEndNorRestartSharing() async throws {
        let (host, recorder, wire) = try await sharing()
        let model = host.model, before = wire.log
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        for _ in 0..<2 {
            window.rootViewController = UIHostingController(rootView: List { TeamTrailRows(host: host) })
            window.isHidden = false
            window.layoutIfNeeded()
            try await Task.sleep(nanoseconds: 200_000_000)
            window.rootViewController = UIViewController()
            window.layoutIfNeeded()
            try await Task.sleep(nanoseconds: 200_000_000)
        }
        window.isHidden = true
        XCTAssertTrue(host.model === model, "the same trail")
        XCTAssertTrue(host.recording)
        XCTAssertTrue(recorder.running)
        XCTAssertEqual(recorder.starts, 1)
        XCTAssertEqual(wire.log, before, "nothing was sent")
        host.end()
    }

    func testLeavingTheRunEndsSharing() async throws {
        let (host, recorder, wire) = try await sharing()
        host.end()
        XCTAssertFalse(recorder.running, "sampling ends in the same call")
        await wait("the server hears the stop") {
            wire.log.contains { $0.hasPrefix("consent") && $0.contains("\"share\":false") }
                && wire.log.contains { $0.hasPrefix("sync") && $0.contains("\"finished\":true") }
        }
        XCTAssertEqual(host.model?.canRun, false)
        XCTAssertFalse(host.recording)
    }
}
