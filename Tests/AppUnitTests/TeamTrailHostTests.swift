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
        /// A teammate shares too, and the server ends this share at `expiry`.
        private var teammate = false
        private var expiry: Date?
        func teammateShares(until date: Date? = nil) { lock.lock(); teammate = true; expiry = date; lock.unlock() }
        private func facts() -> (Bool, Date?) { lock.lock(); defer { lock.unlock() }; return (teammate, expiry) }

        func send(_ request: URLRequest) async throws -> (Data, Int) {
            let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
            let last = request.url?.lastPathComponent ?? ""
            note("\(last) \(body)")
            let (mate, until) = facts()
            let share = (last == "consent" && body.contains("\"share\":true")) || (mate && last == "sync" && !body.contains("\"finished\":true"))
            let teams = mate ? #"[{"key":"m1","name":"A","done":2,"pts":[[1,1]]}]"# : "[]"
            let expires = until.map { String(Int($0.timeIntervalSince1970 * 1000)) } ?? "null"
            let reply = #"{"code":200,"data":{"available":true,"share":\#(share),"decided":\#(last != "state"),"mutual":\#(mate),"expiresAt":\#(expires),"teams":\#(teams)}}"#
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

    /// The run map's dots: none before the yes, there after a sync, gone in the same call that ends sharing.
    func testTheMapShowsTeammatesOnlyWhileThePlayerShares() async throws {
        for end in ["stop", "left", "page"] {
            let (host, _, wire) = try await sharing()
            XCTAssertEqual(host.shownTeams, [])
            wire.teammateShares()
            _ = await host.model?.tick(points: [], done: 0) // the server's yes from the teammate, and the areas with it
            XCTAssertEqual(host.shownTeams.map(\.id), ["m1"], end)
            switch end {
            case "stop": _ = await host.model?.consent(false)
            case "left": host.teamLeft()
            default: host.end()
            }
            await wait("no dot after \(end)") { host.shownTeams.isEmpty }
            host.end()
        }
    }

    func testASecondStartIsNoSecondPoller() async throws {
        let (host, _, wire) = try await sharing()
        host.start(service: nil, activityID: 9, done: { 0 })
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(wire.log.filter { $0.hasPrefix("state") }.count, 1)
        XCTAssertTrue(host.recording)
        host.end()
    }

    /// The time ran out while the app was away: back in front, the dots go and only the stop is sent.
    func testTimeThatRanOutInTheBackgroundEndsOnReturn() async throws {
        let (host, recorder, wire) = try await sharing()
        wire.teammateShares(until: Date().addingTimeInterval(1))
        _ = await host.model?.tick(points: [], done: 0)
        XCTAssertEqual(host.shownTeams.count, 1)
        host.scene(active: false)
        try await Task.sleep(nanoseconds: 1_200_000_000)
        let before = wire.log.count
        host.scene(active: true)
        XCTAssertFalse(recorder.running)
        await wait("the dots go") { host.shownTeams.isEmpty }
        await wait("the server hears the stop") { wire.log.dropFirst(before).contains { $0.hasPrefix("sync") } }
        XCTAssertTrue(wire.log.dropFirst(before).allSatisfy { $0.contains("\"share\":false") || $0.contains("\"finished\":true") })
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
