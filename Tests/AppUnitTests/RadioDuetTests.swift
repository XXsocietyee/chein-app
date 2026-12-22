import XCTest
@testable import Questify

final class RadioDuetTests: XCTestCase {
    private typealias Round = RadioDuetRound

    func testPairingRequiresWholeCodeAndExactRoom() {
        let room = UUID()
        let request = RadioDuetPairing.invitation(room: room, code: "43215678")
        XCTAssertTrue(RadioDuetPairing.accepts(request, room: room, code: "43215678"))
        XCTAssertFalse(RadioDuetPairing.accepts(request, room: room, code: "43210000"))
        XCTAssertFalse(RadioDuetPairing.accepts(request, room: UUID(), code: "43215678"))
        XCTAssertFalse(RadioDuetPairing.accepts(nil, room: room, code: "43215678"))
        for invalid in ["", "4321", "432156789", "４３２１５６７８", "4321abcd"] {
            XCTAssertFalse(RadioDuetPairing.valid(invalid))
        }
    }

    func testFifthWrongInvitationAsksForANewCode() {
        var attempts = RadioDuetPairing.Attempts()
        for _ in 1..<RadioDuetPairing.Attempts.maxWrongTries { XCTAssertFalse(attempts.recordWrong()) }
        XCTAssertTrue(attempts.recordWrong())
        XCTAssertEqual(attempts.wrong, 0)
        XCTAssertEqual(RadioDuetPairing.Attempts.maxWrongTries, 5)
        attempts.reset()
        XCTAssertFalse(attempts.recordWrong())
        XCTAssertTrue(RadioDuetPairing.valid(RadioDuetPairing.newCode()))
    }

    func testBothPartnersMustSendEvidenceAndTuneTheMissingHalf() throws {
        let room = UUID()
        var a = Round(room: room, role: .tape)
        var b = Round(room: room, role: .schedule)
        XCTAssertFalse(a.tune("17"))
        a.share()
        XCTAssertFalse(try b.receive(a.packet(message: "我找到母带了")))
        XCTAssertEqual(b.messages, ["队友  我找到母带了"])
        XCTAssertFalse(b.tune("23"))
        b.share()
        XCTAssertFalse(try a.receive(b.packet(message: "我有播出单")))
        XCTAssertEqual(a.messages, ["队友  我有播出单"])
        XCTAssertFalse(a.tune("23"))
        XCTAssertFalse(b.tune("17"))
        XCTAssertTrue(a.tune("17"))
        XCTAssertFalse(try b.receive(a.packet()))
        XCTAssertTrue(b.partnerTuned)
        XCTAssertFalse(a.solved || b.solved)
        XCTAssertTrue(b.tune("23"))
        XCTAssertFalse(b.solved)
        XCTAssertTrue(try a.receive(b.packet()))
        XCTAssertTrue(a.solved)
        XCTAssertFalse(try b.receive(a.packet()))
        XCTAssertTrue(b.solved)
        XCTAssertFalse(a.canTune || b.canTune)
    }

    func testCrossedDialPacketsAndLostConfirmationsRecoverFromNewSnapshots() async throws {
        let room = UUID()
        var a = Round(room: room, role: .tape)
        var b = Round(room: room, role: .schedule)
        a.share()
        b.share()
        _ = try b.receive(a.packet())
        _ = try a.receive(b.packet())
        XCTAssertTrue(a.tune("17"))
        XCTAssertTrue(b.tune("23"))
        let first = try a.packet()
        let second = try b.packet()
        await Task.yield()
        XCTAssertTrue(try a.receive(second))
        XCTAssertTrue(try b.receive(first))
        XCTAssertFalse(a.solved || b.solved)
        let lost = try b.packet()
        _ = try a.packet()
        // Reconnection sends fresh snapshots. No queued local completion can substitute for them.
        await Task.yield()
        XCTAssertFalse(try a.receive(b.packet()))
        XCTAssertFalse(try b.receive(a.packet()))
        XCTAssertTrue(a.solved && b.solved)
        XCTAssertThrowsError(try a.receive(lost))
        XCTAssertTrue(a.solved)
    }

    func testBadRoomRoleVersionDialAndPrematureAckCannotAdvanceSerial() throws {
        let room = UUID()
        var a = Round(room: room, role: .tape)
        var b = Round(room: room, role: .schedule)
        var outsider = Round(room: UUID(), role: .schedule)
        XCTAssertThrowsError(try a.receive(outsider.packet()))
        let echo = try a.packet()
        XCTAssertThrowsError(try a.receive(echo))
        XCTAssertThrowsError(try a.receive(Data(repeating: 42, count: 1025)))
        XCTAssertThrowsError(try a.receive(Data("not a packet".utf8)))
        a.share()
        for (version, dial, ack) in [(2, 23, false), (1, 17, false), (1, 23, true)] {
            let invalid = Round.Packet(version: version, room: room, role: .schedule,
                serial: 100, shared: true, dial: dial, confirmed: ack, message: "不能显示")
            XCTAssertThrowsError(try a.receive(JSONEncoder().encode(invalid)))
        }
        XCTAssertFalse(a.partnerShared || a.partnerTuned || a.solved)
        XCTAssertTrue(a.messages.isEmpty)
        b.share()
        let stale = try b.packet(message: "旧消息")
        let fresh = try b.packet(message: "新消息")
        XCTAssertFalse(try a.receive(fresh))
        XCTAssertThrowsError(try a.receive(fresh))
        XCTAssertThrowsError(try a.receive(stale))
        XCTAssertEqual(a.messages, ["队友  新消息"])
        XCTAssertTrue(a.canTune)
    }

    func testChatBoundsAndReplayNeverTriggerEitherDial() throws {
        let room = UUID()
        var a = Round(room: room, role: .tape)
        var b = Round(room: room, role: .schedule)
        for invalid in [" ", "A\nB", String(repeating: "字", count: 101)] {
            XCTAssertThrowsError(try b.packet(message: invalid))
            let packet = Round.Packet(version: 1, room: room, role: .schedule, serial: 1,
                                      shared: false, dial: nil, confirmed: false, message: invalid)
            XCTAssertThrowsError(try a.receive(JSONEncoder().encode(packet)))
        }
        for i in 0..<30 { _ = try a.receive(b.packet(message: "23:17 \(i)")) }
        XCTAssertEqual(a.messages.count, 20)
        XCTAssertFalse(a.partnerShared || a.canTune || a.partnerTuned || a.solved)
    }

    /// Open the real station on phone A and create a room. Launch this test on phone B with
    /// QUESTIFY_RADIO_DUET_JOIN_CODE set to A's displayed code. On A, send a clue and message,
    /// then tune the missing minutes. Normal test runs never initiate local-network discovery.
    @MainActor func testJoinNearbyHostWhenExplicitlyEnabled() async throws {
        guard let code = ProcessInfo.processInfo.environment["QUESTIFY_RADIO_DUET_JOIN_CODE"],
              RadioDuetPairing.valid(code) else { throw XCTSkip("Requires a nearby host and explicit join code") }
        let guest = RadioDuetLink()
        defer { guest.leave() }
        guest.start(host: false, input: code)
        for _ in 0..<480 {
            try await Task.sleep(nanoseconds: 250_000_000)
            if guest.phase == .paused { XCTFail(guest.hint); return }
            guard guest.phase == .connected, let current = guest.round else { continue }
            XCTAssertEqual(current.role, .schedule)
            if !current.shared {
                guest.share()
                XCTAssertTrue(guest.send("播出单已收到"))
            }
            if current.canTune { guest.tune("23") }
            if current.solved, current.messages.contains(where: { $0.hasPrefix("队友  ") }) { return }
        }
        XCTFail("Missing partner evidence, message or mutual dial confirmation")
    }
}
