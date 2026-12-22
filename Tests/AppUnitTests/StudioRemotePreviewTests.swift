#if DEBUG
import CryptoKit
import SwiftUI
import XCTest
@testable import Questify

final class StudioRemotePreviewTests: XCTestCase {
    private let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
    private let story = StudioStory(title: "电台", style: .paper, scenes: [
        .init(game: .shake, prompt: "请摇动", payoff: "接通")
    ])

    func testExactPreviewRequiresTestDispatchAndCanonicalFileOnly() throws {
        let request = try StudioRemoteRoute.preview(story).request(baseURL: base, token: "unit")
        XCTAssertEqual(request.url, base.appendingPathComponent("api/studio/preview"))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/vnd.chein.studio+json")
        XCTAssertEqual(request.httpBody, try story.encodedFile())
        XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
        // A correctly shaped request alone must never pass the ordinary production gate.
        XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
        var extra = request
        extra.httpBody = Data(#"{"format":"chein.studio/1","story":{},"run":1}"#.utf8)
        XCTAssertFalse(StudioRemoteRoute.accepts(extra, baseURL: base))
        extra = request
        extra.setValue("application/json", forHTTPHeaderField: "Content-Type")
        XCTAssertFalse(StudioRemoteRoute.accepts(extra, baseURL: base))
        extra = request
        extra.setValue(nil, forHTTPHeaderField: "Authorization")
        XCTAssertFalse(StudioRemoteRoute.accepts(extra, baseURL: base))
        extra = request
        extra.httpShouldHandleCookies = true
        XCTAssertFalse(StudioRemoteRoute.accepts(extra, baseURL: base))
    }

    func testStartAndStateRequireExactTeamAndIdempotencyQuery() throws {
        let id = UUID()
        let start = try StudioRemoteRoute.start(7, id, story).request(baseURL: base, token: "unit")
        XCTAssertEqual(start.httpBody, try story.encodedFile())
        XCTAssertTrue(StudioRemoteRoute.accepts(start, baseURL: base))
        let prefix = base.absoluteString + "api/studio/channel/"
        XCTAssertEqual(start.url?.absoluteString, prefix + "start?teamId=7&requestId=\(id.uuidString)")
        var state = try StudioRemoteRoute.state(7).request(baseURL: base, token: "unit")
        XCTAssertEqual(state.httpMethod, "GET")
        XCTAssertNil(state.httpBody)
        XCTAssertTrue(StudioRemoteRoute.accepts(state, baseURL: base))
        for path in ["state?teamId=07", "state?teamId=-7", "state?teamId=7&teamId=7", "state?teamId=7#",
                     "state?other=7", "wrong?teamId=7"] {
            state.url = URL(string: prefix + path)
            XCTAssertFalse(StudioRemoteRoute.accepts(state, baseURL: base), path)
        }
        var invalid = start
        invalid.url = URL(string: prefix + "start?requestId=\(id.uuidString)&teamId=7")
        XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
        invalid = start
        invalid.httpMethod = "GET"
        XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
    }

    private func retest(_ revision: Int, topic: Int = 7, node: Int = 8) -> StudioRetestPlan {
        .init(topicId: topic, nodeId: node, revision: revision, observation: "提示多，作答少",
              change: "补一条档案提示", targetVersion: "1.2", criterion: "新人能独立找到线索", resolved: false)
    }

    func testRetestRoutesRequireCanonicalScopeAndStableWriteIdentity() throws {
        let prefix = base.absoluteString + "api/studio/retest/"
        var get = try StudioRemoteRoute.retestPlan(7, 8).request(baseURL: base, token: "unit")
        XCTAssertEqual(get.httpMethod, "GET")
        XCTAssertNil(get.httpBody)
        XCTAssertEqual(get.url?.absoluteString, prefix + "plan?topicId=7&nodeId=8")
        XCTAssertTrue(StudioRemoteRoute.accepts(get, baseURL: base))
        XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(get))
        for query in ["nodeId=8&topicId=7", "topicId=7&nodeId=0", "topicId=7&nodeId=8&owner=1",
                      "topicId=07&nodeId=8", "topicId=7&topicId=8", "topicId=-1&nodeId=8"] {
            get.url = URL(string: prefix + "plan?" + query)
            XCTAssertFalse(StudioRemoteRoute.accepts(get, baseURL: base), query)
        }
        let id = UUID()
        let route = StudioRemoteRoute.retestSave(.init(retest(3), requestId: id))
        let post = try route.request(baseURL: base, token: "unit")
        XCTAssertEqual(post.url?.absoluteString, prefix + "save")
        XCTAssertEqual(post.httpMethod, "POST")
        XCTAssertEqual(post.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertTrue(StudioRemoteRoute.accepts(post, baseURL: base))
        XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(post))
        let body = try XCTUnwrap(post.httpBody)
        XCTAssertEqual(body, try route.request(baseURL: base, token: "unit").httpBody)
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), ["topicId", "nodeId", "expectedRevision", "requestId", "observation",
                                         "change", "targetVersion", "criterion", "resolved"])
        XCTAssertEqual(fields["expectedRevision"] as? Int, 3)
        XCTAssertEqual(fields["requestId"] as? String, id.uuidString)
        var invalid = post
        invalid.httpBody = Data(body.dropLast()) + Data(#","owner":1}"#.utf8)
        XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
        invalid = post
        invalid.url = base.appendingPathComponent("api/studio/vault/save")
        XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
        invalid = post
        invalid.httpMethod = "GET"
        XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
    }

    func testReleaseRetestSeparatesScopesAndValidatesReadback() throws {
        let id = UUID(), digest = String(repeating: "a", count: 64)
        let target = StudioRetestScope.release(id, digest, 14)
        var request = try target.route.request(baseURL: base, token: "unit")
        let prefix = base.absoluteString + "api/studio/retest/plan?"
        let query = "submissionId=\(id)&digest=\(digest)&scene=14"
        XCTAssertEqual(request.url?.absoluteString, prefix + query)
        XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
        XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
        for bad in [query + "&nodeId=7", query + "&topicId=8", query.replacingOccurrences(of: "scene=", with: "nodeId="),
                    query.replacingOccurrences(of: "scene=14", with: "scene=014")] {
            request.url = URL(string: prefix + bad)
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
        }
        for scene in [0, 129] {
            XCTAssertThrowsError(try StudioRemoteRoute.releaseRetestPlan(id, digest, scene).request(baseURL: base, token: "unit"))
        }
        XCTAssertThrowsError(try StudioRemoteRoute.releaseRetestPlan(id, "invalid", 1).request(baseURL: base, token: "unit"))
        let payload = #"{"submissionId":"\#(id)","digest":"\#(digest)","scene":14,"revision":1,"observation":"提示多","change":"提早提示","targetVersion":"2","criterion":"独立完成","resolved":false}"#
        let first = try JSONDecoder().decode(StudioRetestPlan.self, from: Data(payload.utf8))
        XCTAssertTrue(first.valid(scope: target))
        XCTAssertFalse(first.valid(topic: 7, node: 14))
        let write = StudioRetestPlan.Save(first)
        let post = try StudioRemoteRoute.retestSave(write).request(baseURL: base, token: "unit")
        XCTAssertTrue(StudioRemoteRoute.accepts(post, baseURL: base))
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(post.httpBody)) as? [String: Any])
        XCTAssertNil(fields["topicId"])
        XCTAssertNil(fields["nodeId"])
        XCTAssertEqual(fields["submissionId"] as? String, id.uuidString)
        XCTAssertEqual(fields["digest"] as? String, digest)
        XCTAssertEqual(fields["scene"] as? Int, 14)
        let reply = payload.replacingOccurrences(of: #""revision":1"#, with: #""revision":2"#)
        var ack = try JSONDecoder().decode(StudioRetestPlan.self, from: Data(reply.utf8))
        XCTAssertTrue(write.matches(ack))
        ack.scene = 15
        XCTAssertFalse(write.matches(ack))
        ack.scene = 14
        ack.digest = String(repeating: "b", count: 64)
        XCTAssertFalse(ack.follows(first))
        ack.digest = digest
        ack.submissionId = UUID()
        XCTAssertFalse(write.matches(ack))
        var mixed = retest(1)
        mixed.scene = 14
        XCTAssertFalse(mixed.canSave)
        XCTAssertThrowsError(try StudioRemoteRoute.retestSave(.init(mixed)).request(baseURL: base, token: "unit"))
    }

    func testRetestFreshPlanCASAndIndependentReadbackRejectStaleOrForeignData() throws {
        let bytes = Data(#"{"topicId":7,"nodeId":8,"revision":0,"observation":"","change":"","targetVersion":"","criterion":"","resolved":false}"#.utf8)
        let empty = try JSONDecoder().decode(StudioRetestPlan.self, from: bytes)
        XCTAssertTrue(empty.valid(topic: 7, node: 8))
        XCTAssertFalse(empty.canSave)
        XCTAssertFalse(retest(0).valid(topic: 7, node: 8))
        let first = StudioRetestPlan.Save(retest(0))
        XCTAssertTrue(first.matches(retest(1)))
        XCTAssertFalse(first.matches(retest(2)))
        XCTAssertTrue(first.superseded(by: retest(2)))
        XCTAssertFalse(first.superseded(by: retest(2, node: 10)))
        XCTAssertFalse(first.superseded(by: retest(1)))
        XCTAssertFalse(first.matches(retest(1, topic: 9)))
        XCTAssertFalse(first.matches(retest(1, node: 9)))
        let write = StudioRetestPlan.Save(retest(3))
        let ack = retest(4)
        XCTAssertTrue(write.matches(ack))
        XCTAssertFalse(write.matches(retest(3)))
        XCTAssertTrue(ack.follows(ack))
        XCTAssertTrue(retest(5).follows(ack))
        XCTAssertFalse(retest(5, node: 10).follows(ack))
        XCTAssertFalse(retest(5, topic: 11).follows(ack))
        XCTAssertFalse(retest(3).follows(ack))
        var altered = ack
        altered.resolved = true
        XCTAssertFalse(write.matches(altered))
        XCTAssertFalse(altered.follows(ack))
        altered = ack
        altered.criterion = "不同条件"
        XCTAssertFalse(write.matches(altered))
        XCTAssertFalse(altered.follows(ack))
    }

    func testRetestLimitsCountUnicodeScalarsAndRejectInvalidCAS() throws {
        for revision in [-1, Int(Int32.max), Int.max] {
            let command = StudioRetestPlan.Save(retest(revision))
            XCTAssertFalse(command.matches(retest(1)))
            XCTAssertThrowsError(try StudioRemoteRoute.retestSave(command).request(baseURL: base, token: "unit"))
        }
        var draft = retest(1)
        draft.observation = String(repeating: "🌉", count: 300)
        draft.change = String(repeating: "灯", count: 300)
        draft.targetVersion = String(repeating: "版", count: 64)
        draft.criterion = String(repeating: "e\u{301}", count: 150)
        XCTAssertTrue(draft.canSave)
        let request = try StudioRemoteRoute.retestSave(.init(draft)).request(baseURL: base, token: "unit")
        XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
        let keys: [WritableKeyPath<StudioRetestPlan, String>] = [\.observation, \.change, \.targetVersion, \.criterion]
        for key in keys {
            var modified = draft
            modified[keyPath: key] += "一"
            XCTAssertFalse(modified.canSave)
            XCTAssertFalse(StudioRetestPlan.Save(modified).valid)
            modified[keyPath: key] = " "
            XCTAssertFalse(StudioRetestPlan.Save(modified).valid)
            modified[keyPath: key] = "a\0b"
            XCTAssertFalse(StudioRetestPlan.Save(modified).valid)
        }
    }

    func testSignalsUseFixedCommandsAndRejectForeignReceipts() throws {
        let room = UUID()
        let event = StudioRemoteRoute.Signal(teamId: 7, roomId: room, revision: 3,
                                             requestId: UUID(), toSlot: 2, kind: "thanks")
        let route = StudioRemoteRoute.signal(event)
        var request = try route.request(baseURL: base, token: "unit")
        XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
        XCTAssertEqual(request.httpBody, try route.request(baseURL: base, token: "unit").httpBody)
        let data = try XCTUnwrap(request.httpBody)
        request.httpBody = Data(data.dropLast()) + Data(#","fromSlot":9}"#.utf8)
        XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
        XCTAssertThrowsError(try StudioRemoteRoute.signal(.init(teamId: 7, roomId: room, revision: 3,
                              requestId: UUID(), toSlot: 2, kind: "cash")).request(baseURL: base, token: "unit"))
        var state = StudioChannelState(roomId: room, revision: 3, scene: 1, game: "shake",
            prompt: "试一试", options: [], clue: nil, waiting: false, finished: false,
            feedback: nil, field: nil)
        XCTAssertTrue(state.valid)
        state.mySlot = 1
        state.peers = [.init(slot: 2, role: "B"), .init(slot: 3, role: "B")]
        state.signals = [.init(id: UUID(), fromSlot: 1, toSlot: 2, kind: "thanks", scene: 1)]
        XCTAssertTrue(state.follows(nil, for: route))
        state.signals = [.init(id: UUID(), fromSlot: 3, toSlot: 2, kind: "help", scene: 1)]
        XCTAssertFalse(state.valid)
    }

    func testDiscussionSendsOnlyOneBasedNumbersAndKeepsOriginalSignalWire() throws {
        let id = UUID(), room = UUID()
        func route(_ kind: String, _ option: Int? = nil) -> StudioRemoteRoute {
            .signal(.init(teamId: 7, roomId: room, revision: 0, requestId: id, toSlot: 3, kind: kind, option: option))
        }
        for kind in ["thanks", "help", "hint", "ready"] {
            let legacy = try route(kind).request(baseURL: base, token: "unit")
            let data = try XCTUnwrap(legacy.httpBody)
            let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            XCTAssertEqual(Set(fields.keys), ["teamId", "roomId", "revision", "requestId", "toSlot", "kind"])
            XCTAssertTrue(StudioRemoteRoute.accepts(legacy, baseURL: base))
        }
        for kind in ["help", "hint", "ready"] {
            for option in [1, 8] {
                let command = route(kind, option)
                var request = try command.request(baseURL: base, token: "unit")
                XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
                let bytes = try XCTUnwrap(request.httpBody)
                XCTAssertEqual(bytes, try command.request(baseURL: base, token: "unit").httpBody)
                let body = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
                XCTAssertEqual(Set(body.keys), ["teamId", "roomId", "revision", "requestId", "toSlot", "kind", "option"])
                XCTAssertEqual(body["option"] as? Int, option)
                XCTAssertEqual(body["requestId"] as? String, id.uuidString)
                for wrong in ["null", "true", "\"1\"", "1.5", "0", "9", "1,\"option\":2", "1,\"text\":\"x\""] {
                    let modified = String(decoding: bytes, as: UTF8.self)
                        .replacingOccurrences(of: "\"option\":\(option)", with: "\"option\":\(wrong)")
                    request.httpBody = Data(modified.utf8)
                    XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base), wrong)
                }
            }
        }
        for bad in [route("thanks", 1), route("help", 0), route("hint", -1), route("ready", 9), route("ready", Int.max)] {
            XCTAssertThrowsError(try bad.request(baseURL: base, token: "unit"))
        }
    }

    func testDiscussionBindsPublicBoardRolesAndNeverConfirmsAnAnswer() throws {
        let room = UUID(), id = UUID()
        func board(_ options: [String] = ["桥", "灯"], revision: Int = 4, scene: Int = 5,
                   game: String = "partners", waiting: Bool = false) -> StudioChannelState {
            var value = StudioChannelState(roomId: room, revision: revision, scene: scene, game: game,
                prompt: "对照", options: options, clue: "我的私有线索", waiting: waiting, finished: false,
                feedback: nil, field: nil)
            value.mySlot = 3
            value.peers = [.init(slot: 1, role: "B"), .init(slot: 2, role: "B")]
            value.signals = []
            value.discussionEnabled = true
            return value
        }
        var sender = board()
        var request = StudioRemoteRoute.Signal(teamId: 6, roomId: room, revision: 4, requestId: id,
                                               toSlot: 2, kind: "ready", option: 2)
        XCTAssertTrue(sender.canDiscuss(request, team: 6, leader: true))
        XCTAssertFalse(sender.canDiscuss(request, team: 7, leader: true))
        XCTAssertFalse(sender.canDiscuss(request, team: 6, leader: false))
        var legacy = board()
        legacy.discussionEnabled = nil
        XCTAssertTrue(legacy.valid)
        XCTAssertFalse(legacy.canDiscuss(request, team: 6, leader: true))
        legacy.discussionEnabled = false
        XCTAssertFalse(legacy.canDiscuss(request, team: 6, leader: true))
        XCTAssertFalse(board(revision: 5).canDiscuss(request, team: 6, leader: true))
        XCTAssertFalse(board(game: "quiz").canDiscuss(request, team: 6, leader: true))
        XCTAssertFalse(board(["桥", "桥"]).canDiscuss(request, team: 6, leader: true))
        request.option = 3
        XCTAssertFalse(sender.canDiscuss(request, team: 6, leader: true))
        request.option = 2
        let event = try JSONDecoder().decode(StudioChannelState.Interaction.self, from:
            Data(#"{"id":"\#(id)","fromSlot":3,"toSlot":2,"kind":"ready","option":2,"scene":5}"#.utf8))
        let route = StudioRemoteRoute.signal(request)
        XCTAssertFalse(sender.follows(sender, for: route))
        sender.signals = [event]
        XCTAssertEqual(sender.discussionText(event, leader: true), "灯")
        XCTAssertTrue(sender.follows(board(), for: route))
        XCTAssertFalse(sender.follows(board(["灯", "桥"]), for: route))
        XCTAssertFalse(sender.follows(board(), for: .answer(.init(teamId: 6, roomId: room, revision: 4,
                                                                  requestId: id, answer: "灯"))))
        var waiting = board(revision: 5, waiting: true)
        waiting.signals = [event]
        XCTAssertTrue(waiting.follows(sender, for: .state(6)))
        XCTAssertFalse(waiting.follows(sender, for: route))
        XCTAssertEqual(waiting.discussionText(event, leader: true), "灯")
        var next = board(revision: 6, scene: 6)
        next.signals = [event]
        XCTAssertFalse(next.valid)
        XCTAssertNil(next.discussionText(event, leader: true))

        var recipient = board()
        recipient.mySlot = 2
        recipient.peers = [.init(slot: 1, role: "B"), .init(slot: 3, role: "A")]
        recipient.signals = [event]
        XCTAssertTrue(recipient.valid)
        XCTAssertTrue(recipient.received(id))
        XCTAssertNil(recipient.discussionOptions(with: 1, leader: false))
        XCTAssertEqual(recipient.discussionOptions(with: 3, leader: false), ["桥", "灯"])
        XCTAssertEqual(recipient.discussionText(event, leader: false), "灯")
        XCTAssertNil(recipient.discussionText(event, leader: true))
        recipient.muteRevision = 1
        recipient.mutedSlots = [3]
        XCTAssertFalse(recipient.valid)
        XCTAssertFalse(recipient.received(id))
        XCTAssertNil(recipient.discussionText(event, leader: false))
        for (kind, option) in [("thanks", 1), ("help", 3), ("ready", 0)] {
            sender.signals = [.init(id: id, fromSlot: 3, toSlot: 2, kind: kind, scene: 5, option: option)]
            XCTAssertFalse(sender.valid)
        }
    }

    func testMuteAndReportRequireExactAuthenticatedTeamRoomAndSignal() throws {
        let room = UUID(), signal = UUID(), id = UUID()
        let mute = StudioRemoteRoute.Mute(teamId: 3, roomId: room, slot: 2, muted: true,
                                         expectedRevision: 0, requestId: id)
        let report = StudioRemoteRoute.Report(teamId: 3, roomId: room, signalId: signal,
                                             reason: .harassment, requestId: id)
        let cases: [(StudioRemoteRoute, String, String)] = [
            (.mute(mute), "mute", "POST"),
            (.report(report), "report", "POST"),
            (.signalReport(3, room, signal), "report?teamId=3&roomId=\(room)&signalId=\(signal)", "GET")
        ]
        for (route, path, method) in cases {
            let request = try route.request(baseURL: base, token: "unit")
            XCTAssertEqual(request.httpMethod, method)
            XCTAssertTrue(request.url?.absoluteString.hasSuffix("/api/studio/channel/" + path) == true)
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            var wrong = request
            wrong.httpMethod = method == "GET" ? "POST" : "GET"
            XCTAssertFalse(StudioRemoteRoute.accepts(wrong, baseURL: base))
            wrong = request
            if method == "GET" {
                XCTAssertNil(request.httpBody)
                wrong.url = URL(string: try XCTUnwrap(request.url).absoluteString + "&fromSlot=2")
            } else {
                let data = try XCTUnwrap(request.httpBody)
                XCTAssertEqual(data, try route.request(baseURL: base, token: "unit").httpBody)
                let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
                XCTAssertEqual(json["requestId"] as? String, id.uuidString)
                if path == "mute" {
                    XCTAssertEqual(Set(json.keys), ["teamId", "roomId", "slot", "muted", "expectedRevision", "requestId"])
                } else {
                    XCTAssertEqual(Set(json.keys), ["teamId", "roomId", "signalId", "reason", "requestId"])
                    XCTAssertEqual(json["reason"] as? String, "HARASSMENT")
                    let unknown = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "HARASSMENT", with: "OTHER")
                    wrong.httpBody = Data(unknown.utf8)
                    XCTAssertFalse(StudioRemoteRoute.accepts(wrong, baseURL: base))
                }
                wrong.httpBody = Data(data.dropLast()) + Data(#","fromSlot":2}"#.utf8)
            }
            XCTAssertFalse(StudioRemoteRoute.accepts(wrong, baseURL: base))
        }
        XCTAssertThrowsError(try StudioRemoteRoute.signalReport(0, room, signal).request(baseURL: base, token: "unit"))
        XCTAssertThrowsError(try StudioRemoteRoute.mute(.init(teamId: 3, roomId: room, slot: 0, muted: true,
            expectedRevision: 1, requestId: id)).request(baseURL: base, token: "unit"))
    }

    func testMuteDoesNotAdvancePuzzleAndCannotExposeSuppressedIncomingSignals() {
        let room = UUID(), sent = UUID(), received = UUID()
        var original = StudioChannelState(roomId: room, revision: 9, scene: 1, game: "shake",
            prompt: "试一试", options: [], clue: nil, waiting: false, finished: false, feedback: nil, field: nil)
        original.mySlot = 1
        original.peers = [.init(slot: 2, role: "B")]
        original.signals = [.init(id: sent, fromSlot: 1, toSlot: 2, kind: "thanks", scene: 1),
                            .init(id: received, fromSlot: 2, toSlot: 1, kind: "help", scene: 1)]
        original.mutedSlots = []
        original.muteRevision = 0
        XCTAssertTrue(original.valid)
        XCTAssertFalse(original.received(sent))
        XCTAssertTrue(original.received(received))
        let mute = StudioRemoteRoute.mute(.init(teamId: 3, roomId: room, slot: 2,
                                                muted: true, expectedRevision: 0, requestId: UUID()))
        var updated = original
        updated.muteRevision = 1
        updated.mutedSlots = [2]
        XCTAssertFalse(updated.received(received))
        XCTAssertFalse(updated.valid)
        updated.signals = original.signals?.filter { $0.id == sent }
        XCTAssertTrue(updated.follows(original, for: mute))
        XCTAssertTrue(updated.follows(updated, for: mute))
        XCTAssertFalse(original.follows(updated, for: .state(3)))
        XCTAssertFalse(original.follows(original, for: mute))
        XCTAssertFalse(updated.follows(original, for: .mute(.init(teamId: 3, roomId: UUID(), slot: 2,
                                                                  muted: true, expectedRevision: 0, requestId: UUID()))))
        var stale = updated
        stale.muteRevision = 0
        XCTAssertFalse(stale.follows(original, for: mute))
        stale.muteRevision = nil
        XCTAssertFalse(stale.valid)
        for invalidSlots in [[2, 2], [1], [3]] {
            var invalid = updated
            invalid.mutedSlots = invalidSlots
            XCTAssertFalse(invalid.valid)
        }
        var restored = original
        restored.muteRevision = 2
        XCTAssertTrue(restored.follows(updated, for: .mute(.init(teamId: 3, roomId: room, slot: 2,
                                                                  muted: false, expectedRevision: 1, requestId: UUID()))))
    }

    func testReportReceiptBindsRoomSignalReasonAndTerminalDecision() {
        let room = UUID(), signal = UUID(), id = UUID()
        let command = StudioRemoteRoute.report(.init(teamId: 3, roomId: room, signalId: signal,
                                                     reason: .spam, requestId: UUID()))
        let read = StudioRemoteRoute.signalReport(3, room, signal)
        let pending = StudioSignalReceipt(reportId: id, roomId: room, signalId: signal, reason: .spam, status: .pending)
        let upheld = StudioSignalReceipt(reportId: id, roomId: room, signalId: signal, reason: .spam, status: .upheld)
        XCTAssertTrue(pending.matches(command))
        XCTAssertTrue(upheld.matches(read, after: pending))
        XCTAssertFalse(pending.matches(read, after: upheld))
        XCTAssertFalse(upheld.matches(.signalReport(3, UUID(), signal)))
        XCTAssertFalse(upheld.matches(.signalReport(3, room, UUID())))
        XCTAssertFalse(upheld.matches(.report(.init(teamId: 3, roomId: room, signalId: signal,
                                                    reason: .inappropriate, requestId: UUID()))))
        XCTAssertFalse(upheld.matches(read, after: .init(reportId: UUID(), roomId: room, signalId: signal,
                                                         reason: .spam, status: .pending)))
        XCTAssertFalse(upheld.matches(.state(3)))
    }

    func testOrderAnswerPreservesExactLinesAndRejectsInjectedFields() throws {
        let answer = StudioRemoteRoute.Answer(teamId: 7, roomId: UUID(), revision: 3, requestId: UUID(), answer: "甲\n乙")
        let route = StudioRemoteRoute.answer(answer)
        var request = try route.request(baseURL: base, token: "unit")
        XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
        XCTAssertEqual(request.httpBody, try route.request(baseURL: base, token: "unit").httpBody)
        let data = try XCTUnwrap(request.httpBody)
        let wire = try JSONDecoder().decode(StudioRemoteRoute.Answer.self, from: data)
        XCTAssertEqual(wire.answer, "甲\n乙")
        XCTAssertEqual(wire.requestId, answer.requestId)
        request.httpBody = Data(data.dropLast()) + Data(#","completed":true}"#.utf8)
        XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
    }

    func testPathsMatchFrozenSceneNumbersIncludingBranches() {
        let path = StudioRemoteReport.Path(route: .both, scenes: [1])
        XCTAssertTrue(StudioRemoteReport(playable: true, issues: [], paths: [path]).matches(story))
        var fork = story
        fork.scenes = [
            .init(game: .fork, prompt: "选路线", items: "东\n西", payoff: "走"),
            .init(game: .shake, prompt: "东", payoff: "到了", route: .first),
            .init(game: .shake, prompt: "西", payoff: "到了", route: .second)
        ]
        let first = StudioRemoteReport.Path(route: .first, scenes: [1, 2])
        let second = StudioRemoteReport.Path(route: .second, scenes: [1, 3])
        XCTAssertTrue(StudioRemoteReport(playable: true, issues: [], paths: [first, second]).matches(fork))
        XCTAssertFalse(StudioRemoteReport(playable: true, issues: [], paths: [first, first]).matches(fork))
        XCTAssertFalse(StudioRemoteReport(playable: true, issues: [], paths: [path]).matches(fork))
        XCTAssertTrue(StudioRemoteReport(playable: false, issues: [
            .init(scene: 0, code: "FILE", message: "请检查文件")
        ], paths: []).matches(story))
        XCTAssertFalse(StudioRemoteReport(playable: false, issues: [
            .init(scene: 2, code: "INVALID", message: "场次错误")
        ], paths: []).matches(story))
    }

    func testWaitingAndStaleOrCrossRoomReceipts() {
        let room = UUID()
        func snapshot(_ id: UUID, _ revision: Int, game: String = "partners") -> StudioChannelState {
            .init(roomId: id, revision: revision, scene: 1, game: game, prompt: "问", options: ["甲", "乙"],
                  clue: "只有本方的线索", waiting: true, finished: false, feedback: "", field: "")
        }
        let answer = StudioRemoteRoute.answer(.init(teamId: 7, roomId: room, revision: 2, requestId: UUID(), answer: "甲"))
        XCTAssertTrue(snapshot(room, 3).follows(nil, for: answer))
        XCTAssertFalse(snapshot(room, 2).follows(nil, for: answer))
        XCTAssertFalse(snapshot(UUID(), 3).follows(nil, for: answer))
        XCTAssertFalse(snapshot(room, 3, game: "quiz").valid)
        XCTAssertFalse(snapshot(room, 2).follows(snapshot(room, 3), for: .state(7)))
        XCTAssertTrue(snapshot(UUID(), 0).follows(snapshot(room, 3), for: .state(7)))
        let done = StudioChannelState(roomId: room, revision: 4, scene: 0, game: "", prompt: "", options: [],
                                      clue: "", waiting: false, finished: true, feedback: "结束", field: "")
        XCTAssertTrue(done.valid)
    }

    func testAdviceFollowsVerifiedRoutesAndOriginalSceneNumbers() {
        var fork = story
        fork.scenes = [
            .init(game: .fork, prompt: "选路线", items: "东\n西", payoff: "走"),
            .init(game: .shake, prompt: "东", payoff: "到了", route: .first),
            .init(game: .shake, prompt: "西", payoff: "到了", route: .second)
        ]
        let paths: [StudioRemoteReport.Path] = [
            .init(route: .first, scenes: [1, 2]), .init(route: .second, scenes: [1, 3])
        ]
        let tips = [0, 1, 3, 2, 4].map { StudioRemoteReport.Issue(scene: $0, code: "FLOW", message: "建议") }
        let report = StudioRemoteReport(playable: true, issues: [], paths: paths, suggestions: tips)
        let rows = report.adviceRows(for: fork)
        XCTAssertEqual(rows.map { $0.tip.scene }, [0, 1, 3, 2])
        XCTAssertEqual(rows.map { $0.routes }, [[.first, .second], [.first, .second], [.second], [.first]])
        let mismatched = StudioRemoteReport(playable: true, issues: [], paths: [paths[1], paths[0]], suggestions: tips)
        XCTAssertTrue(mismatched.adviceRows(for: fork).isEmpty)
    }

    @MainActor private final class AdviceStorage: ProjectEditDataStorage {
        var values: [String: Data] = [:]
        var active = true
        var discard = false
        func read(_ key: String) throws -> Data? { values[key] }
        func write(_ data: Data, key: String) throws { if !discard { values[key] = data } }
        func remove(_ key: String) throws { if !discard { values[key] = nil } }

        func open(_ story: StudioStory, account: Int = 7, service: String = "test-service",
                  host: String = "test-host") throws -> StudioAdviceMarks {
            try StudioAdviceMarks(namespace: service, host: host, account: account, story: story,
                                  storage: self) { self.active }
        }
    }

    @MainActor func testAdviceMarksBindExactRuleAndFrozenCopyToPrivateScope() throws {
        let store = AdviceStorage()
        let tip = StudioRemoteReport.Issue(scene: 1, code: "CLUE", message: "需要提示")
        let original = try story.encodedFile()
        var marks = try store.open(story)
        try marks.set(.adjust, for: tip)
        var reread = try store.open(story)
        XCTAssertEqual(reread.mark(for: tip), .adjust)
        XCTAssertNil(try store.open(story, account: 8).mark(for: tip))
        XCTAssertNil(try store.open(story, service: "another-service").mark(for: tip))
        XCTAssertNil(try store.open(story, host: "another-host").mark(for: tip))
        var edited = story
        edited.scenes[0].prompt += "一次"
        XCTAssertNil(try store.open(edited).mark(for: tip))
        XCTAssertNil(reread.mark(for: .init(scene: 0, code: tip.code, message: tip.message)))
        XCTAssertNil(reread.mark(for: .init(scene: 1, code: "FLOW", message: tip.message)))
        XCTAssertNil(reread.mark(for: .init(scene: 1, code: tip.code, message: "更新提示")))

        let slot = try XCTUnwrap(store.values.keys.first)
        XCTAssertFalse(slot.contains("test-service"))
        XCTAssertFalse(slot.contains("test-host"))
        let data = try XCTUnwrap(store.values[slot])
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        XCTAssertEqual(rows.count, 1)
        let entry = try XCTUnwrap(rows.first)
        XCTAssertEqual(Set(entry.keys), ["id", "mark"])
        let digest = try XCTUnwrap(entry["id"] as? String)
        XCTAssertEqual(Data(base64Encoded: digest)?.count, 32)
        XCTAssertEqual(entry["mark"] as? Int, 1)
        try reread.set(.falsePositive, for: tip)
        XCTAssertEqual(try store.open(story).mark(for: tip), .falsePositive)
        XCTAssertThrowsError(try marks.set(nil, for: tip))
        try reread.set(nil, for: tip)
        XCTAssertTrue(store.values.isEmpty)
        XCTAssertNil(try store.open(story).mark(for: tip))
        XCTAssertEqual(try story.encodedFile(), original)
    }

    @MainActor func testAdviceMarksEvictOldestAndRejectStaleOrUnconfirmedWrites() throws {
        let store = AdviceStorage()
        var marks = try store.open(story)
        let tips = (0...64).map { StudioRemoteReport.Issue(scene: 1, code: "FLOW", message: "版本 \($0)") }
        for tip in tips { try marks.set(.adjust, for: tip) }
        var reread = try store.open(story)
        XCTAssertNil(reread.mark(for: tips[0]))
        XCTAssertEqual(tips.compactMap { reread.mark(for: $0) }.count, 64)
        store.discard = true
        XCTAssertThrowsError(try reread.set(.falsePositive, for: tips[1]))
        XCTAssertEqual(reread.mark(for: tips[1]), .adjust)
        store.discard = false
        store.active = false
        XCTAssertNil(reread.mark(for: tips[1]))
        XCTAssertThrowsError(try reread.set(nil, for: tips[1]))
        XCTAssertThrowsError(try store.open(story))
        store.active = true
        XCTAssertEqual(try store.open(story).mark(for: tips[1]), .adjust)
        let slot = try XCTUnwrap(store.values.keys.first)
        store.values[slot] = Data(#"[{"id":"AA==","mark":1}]"#.utf8)
        XCTAssertThrowsError(try store.open(story))
        XCTAssertThrowsError(try reread.set(.adjust, for: tips[0]))
    }

    func testAdviceIsOptionalBoundedAndNeverChangesVerdict() throws {
        let decoder = JSONDecoder()
        let old = Data(#"{"playable":true,"issues":[],"paths":[{"route":"both","scenes":[1]}]}"#.utf8)
        let older = try decoder.decode(StudioRemoteReport.self, from: old)
        XCTAssertTrue(older.matches(story))
        XCTAssertTrue(older.advice(for: story).isEmpty)
        let bytes = Data(#"""
        {"playable":true,"issues":[],"paths":[{"route":"both","scenes":[1]}],"suggestions":[
            {"scene":0,"code":"FLOW","message":"全篇建议"},
            {"scene":1,"code":"CLUE","message":"提示建议"},
            {"scene":2,"code":"X","message":"无此场次"}
        ]}
        """#.utf8)
        let current = try decoder.decode(StudioRemoteReport.self, from: bytes)
        XCTAssertTrue(current.matches(story))
        XCTAssertEqual(current.advice(for: story).map(\.scene), [0, 1])
        let blocked = StudioRemoteReport(playable: false, issues: [.init(scene: 0, code: "FILE", message: "检查剧本")],
                                         paths: [], suggestions: current.suggestions)
        XCTAssertTrue(blocked.matches(story))
        XCTAssertTrue(blocked.advice(for: story).isEmpty)
        let malformed = Data(old.dropLast()) + Data(#","suggestions":"wrong"}"#.utf8)
        XCTAssertTrue(try decoder.decode(StudioRemoteReport.self, from: malformed).matches(story))
    }

    @MainActor func testHTTPAndBusiness401CannotSurfaceStalePrivateData() {
        for response in [(Data(), 401), (Data(#"{"code":401,"data":{"unexpected":true}}"#.utf8), 200),
                         (Data(#"{"code":"401"}"#.utf8), 200)] {
            XCTAssertThrowsError(try StudioRemoteAPI.decode(response) as StudioVaultIndex) {
                XCTAssertEqual($0 as? APIError, .unauthorized)
            }
        }
        let denied = Data(#"{"code":403}"#.utf8)
        XCTAssertThrowsError(try StudioRemoteAPI.decode((denied, 200)) as StudioVaultIndex) {
            XCTAssertEqual($0 as? APIError, .businessCode(403))
        }
    }
}

/// Model the two detached, byte-exact assets emitted by the TEST StudioStationCompiler.
/// The signing pair lives only in memory during a test and is never used by the app.
private struct StudioSignedStationFixture {
    let key = Curve25519.Signing.PrivateKey()
    let room = UUID(), work = UUID(), edition = UUID()
    var pin: String { key.publicKey.rawRepresentation.base64EncodedString() }

    enum Variant {
        case normal, extraFile, optionalBinding, alternateTrigger, hiddenMetadata, privateKeyInsteadOfNode, extraDecisionKey, extraRecapKey
    }

    private func asset(_ path: String, bytes: Data, required: Bool = true) -> [String: Any] {
        ["path": path, "size": bytes.count, "tier": "base", "required": required,
         "sha256": SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()]
    }

    func state(field: String = "dial", board: StudioKitBoard? = nil, finished: Bool = false,
               variant: Variant = .normal, style: StudioStory.Style = .paper, invited: Bool = false,
               hint: String? = nil, lastRoute: StudioStory.Route? = nil,
               recap: StudioRecap? = nil, visit: StudioChannelState.Visit? = nil,
               evidence: String = "查档线索", signedEvidence: String? = nil) throws -> StudioChannelState {
        let game = finished ? "" : (board == nil ? "field" : "kit")
        let adapter = game == "field" ? field : ""
        let type = finished ? "end" : game + (board?.kind.lowercased() ?? adapter)
        let task = "game.studio" + type + "@1"
        let prompt = finished ? "" : (board?.prompt ?? "接通电台")
        let reference = StudioChannelState.Publication(workId: work, revision: 9, topicId: 28, activityId: 6,
                                                        nodeId: finished ? nil : 504)
        var publication: [String: Any] = ["workId": work.uuidString.lowercased(), "revision": 9,
                                           "topicId": 28, "activityId": 6, "nodeId": NSNull()]
        if let node = reference.nodeId { publication["nodeId"] = node }
        if variant == .privateKeyInsteadOfNode {
            publication.removeValue(forKey: "nodeId")
            publication["submissionId"] = UUID().uuidString
        }
        let metadata = try JSONEncoder().encode(StudioFieldAsset.catalog(for: [adapter]))
        var resources = try XCTUnwrap(JSONSerialization.jsonObject(with: metadata) as? [[String: Any]])
        if variant == .hiddenMetadata {
            var record = try XCTUnwrap(resources.first)
            record["url"] = "https://example.invalid/game"
            resources = [record]
        }
        let station: [String: Any] = [
            "nodeId": finished ? (recap == nil ? 3 : 5) : 2, "task": task, "before": prompt, "after": "信号恢复",
            "trigger": ["triggerMode": "manual", "nonSequential": variant == .alternateTrigger] as [String: Any]
        ]
        var theme: [String: Any] = [
            "topicId": 28, "contentVersion": "s5", "style": style.rawValue.uppercased(),
            "chapters": [["id": 1, "stations": [station]] as [String: Any]],
            "publication": publication, "fieldAssets": resources
        ]
        if invited { theme.removeValue(forKey: "publication") }
        let landmark = visit?.landmark ?? "仅查档"
        if adapter == "site" {
            theme["siteClue"] = landmark + "\n" + (signedEvidence ?? evidence)
            if let visit { theme["visit"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(visit)) }
        }
        if let hint { theme["hint"] = hint }
        if let lastRoute { theme["lastRoute"] = lastRoute.rawValue }
        if let recap {
            var value = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(recap)) as? [String: Any])
            if variant == .extraRecapKey { value["extra"] = true }
            if variant == .extraDecisionKey {
                var decisions = try XCTUnwrap(value["decisions"] as? [[String: Any]])
                decisions[0]["extra"] = true
                value["decisions"] = decisions
            }
            theme["recap"] = value
        }
        if let board { theme["kit"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(board)) }
        let bytes = try JSONSerialization.data(withJSONObject: theme, options: .sortedKeys)
        let binding = Data(edition.uuidString.lowercased().utf8)
        var assets = [asset("theme.json", bytes: bytes), asset("release.txt", bytes: binding, required: variant != .optionalBinding)]
        if variant == .extraFile { assets.append(asset("extra.txt", bytes: binding, required: false)) }
        let manifest: [String: Any] = [
            "id": "studio." + room.uuidString.lowercased(), "semver": "1.0.4", "schemaVersion": 1,
            "minAppVersion": "0.1.0", "ageRating": "17+", "previewPack": true, "offlineTier": "base",
            "signer": "studio.test.v1", "locales": ["zh-Hans"], "capabilities": ["theme.runtime@1", task],
            "assets": assets
        ]
        let raw = try JSONSerialization.data(withJSONObject: manifest, options: .sortedKeys)
        let signature = try key.signature(for: raw)
        let envelope = try JSONSerialization.data(withJSONObject: [
            "manifest": raw.base64EncodedString(), "signature": signature.base64EncodedString()
        ])
        var result = StudioChannelState(roomId: room, revision: 4, scene: finished ? 0 : 2, game: game,
                                        prompt: prompt, options: [], clue: adapter == "site" ? landmark + "\n" + evidence : "",
                                        waiting: false, finished: finished,
                                        feedback: "信号恢复", field: adapter)
        result.releaseId = edition
        result.visit = visit
        result.style = style
        result.publication = invited ? nil : reference
        result.kit = board
        result.hint = hint
        result.lastRoute = lastRoute
        result.recap = recap
        result.stationPack = .init(envelope: envelope, theme: bytes)
        return result
    }
}

extension StudioRemotePreviewTests {
    func testSeasonUsesBeijingWeeksAndOnlyTheSameRoomSceneAndOriginalOrder() throws {
        let start: Int64 = 316_800_000 + 2_900 * StudioSeason.week
        let end = start + StudioSeason.week
        func instant(_ timestamp: Int64) -> Date { Date(timeIntervalSince1970: Double(timestamp) / 1000) }
        XCTAssertTrue(StudioSeason.current(start: start, end: end, now: instant(start)))
        XCTAssertTrue(StudioSeason.current(start: start, end: end, now: instant(end - 1)))
        XCTAssertFalse(StudioSeason.current(start: start, end: end, now: instant(start - 1)))
        XCTAssertFalse(StudioSeason.current(start: start, end: end, now: instant(end)))
        XCTAssertFalse(StudioSeason.current(start: start + 1, end: end + 1, now: instant(end - 1)))
        XCTAssertFalse(StudioSeason.current(start: .max, end: .max))
        let room = UUID(), scene = UUID(), request = UUID(), claim = UUID()
        func receipt(_ status: StudioSeason.Receipt.Appeal? = nil, _ reason: StudioSeason.Reason? = nil,
                     won: Bool = false) -> StudioSeason.Receipt {
            .init(claimId: claim, requestId: request, roomId: room, sceneId: scene, seasonStart: start,
                  expiresAt: end, won: won, appealStatus: status, reason: reason)
        }
        func site(_ value: StudioSeason.Receipt?, id: UUID? = nil, binding: Int = 1,
                  label: String = "桥") -> StudioSeason.Site {
            .init(scene: 1, sceneId: id ?? scene, bindingRevision: binding, label: label, receipt: value)
        }
        func season(_ sites: [StudioSeason.Site]) -> StudioSeason {
            StudioSeason(seasonStart: start, expiresAt: end, sites: sites)
        }
        let now = instant(start + 1)
        let pending = receipt(.pending, .order)
        XCTAssertTrue(season([]).valid(room: room, now: now))
        XCTAssertTrue(season([site(pending)]).valid(room: room, now: now))
        XCTAssertFalse(season([site(pending)]).valid(room: UUID(), now: now))
        for invalid in [[site(pending, id: UUID())], [site(receipt(.pending))], [site(receipt(nil, .order))],
                        [site(nil, binding: 0)], [site(nil, label: "换\n行")], [site(nil), site(nil)]] {
            XCTAssertFalse(season(invalid).valid(room: room, now: now))
        }
        XCTAssertTrue(pending.follows(receipt()))
        XCTAssertTrue(receipt(.upheld, .order).follows(pending))
        XCTAssertFalse(receipt(.upheld, .order, won: true).follows(pending))
        XCTAssertFalse(receipt(.dismissed, .eligibility).follows(pending))
        XCTAssertFalse(pending.follows(receipt(.upheld, .order)))
        XCTAssertFalse(pending.matches(room: room, site: scene, start: start, request: UUID(), now: now))
    }

    @MainActor func testSeasonWritesBindTheSignedPublicEndingAndUseDifferentRequestIDs() async throws {
        let fixture = StudioSignedStationFixture()
        let room = try fixture.state(finished: true)
        try await room.checkStation(pin: fixture.pin, version: "1.0")
        let start: Int64 = 316_800_000 + 2_900 * StudioSeason.week
        let now = Date(timeIntervalSince1970: Double(start) / 1000)
        let requestId = UUID(), appealId = UUID()
        let site = StudioSeason.Site(scene: 2, sceneId: UUID(), bindingRevision: 4, label: "桥", receipt: nil)
        let original = StudioSeason.Receipt(claimId: UUID(), requestId: requestId, roomId: room.roomId, sceneId: site.id,
            seasonStart: start, expiresAt: start + StudioSeason.week, won: true, appealStatus: nil, reason: nil)
        let scope: [String: Any] = ["teamId": 7, "roomId": room.roomId.uuidString, "revision": room.revision]
        let claim: [String: Any] = ["sceneId": site.id.uuidString, "bindingRevision": 4,
                                    "seasonStart": start, "requestId": requestId.uuidString]
        let routes: [(StudioSeasonRoute.Action, String, [String: Any])] = [
            (.status, "status", scope),
            (.claim(site, start: start, request: requestId), "claim", scope.merging(claim) { _, new in new }),
            (.receipt(requestId), "receipt", ["requestId": requestId.uuidString]),
            (.appeal(original, .eligibility, request: appealId), "appeal",
             ["claimId": original.claimId.uuidString, "reason": "ELIGIBILITY", "requestId": appealId.uuidString])
        ]
        for (action, name, body) in routes {
            let route = StudioSeasonRoute(team: 7, room: room, action: action)
            let request = try route.request(baseURL: base, token: "unit", now: now)
            XCTAssertEqual(request.url, base.appendingPathComponent("api/studio/season/" + name))
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.httpBody, try JSONSerialization.data(withJSONObject: body, options: .sortedKeys))
            XCTAssertFalse(request.httpShouldHandleCookies)
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertEqual(request.httpBody, try route.request(baseURL: base, token: "unit", now: now).httpBody)
        }
        for invalid in [try fixture.state(), try fixture.state(finished: true, invited: true)] {
            XCTAssertThrowsError(try StudioSeasonRoute(team: 7, room: invalid, action: .status)
                .request(baseURL: base, token: "unit", now: now))
        }
        XCTAssertThrowsError(try StudioSeasonRoute(team: 7, room: room, action: .appeal(original, .order, request: requestId))
            .request(baseURL: base, token: "unit", now: now))
        XCTAssertThrowsError(try StudioSeasonRoute(team: 7, room: room, action: .claim(site, start: .max, request: requestId))
            .request(baseURL: base, token: "unit", now: now))
        var altered = room
        altered.stationPack = nil
        XCTAssertThrowsError(try StudioSeasonRoute(team: 7, room: altered, action: .receipt(requestId))
            .request(baseURL: base, token: "unit"))
    }

    @MainActor func testHistoryPaginatesPersonalReceiptsWithoutReopeningAnExpiredRoom() async throws {
        let start: Int64 = 316_800_000 + 2_000 * StudioSeason.week
        let end = start + StudioSeason.week
        let now = Date(timeIntervalSince1970: Double(end) / 1_000)
        let old = StudioSeason.Receipt(claimId: UUID(), requestId: UUID(), roomId: UUID(), sceneId: UUID(),
            seasonStart: start, expiresAt: end, won: true, appealStatus: nil, reason: nil, claimedAt: end - 1)
        let page = StudioSeason.History(items: [old], hasMore: false)
        XCTAssertTrue(page.valid(after: [], now: now))
        XCTAssertFalse(page.valid(after: [old], now: now))
        XCTAssertFalse(StudioSeason.History(items: [old], hasMore: true).valid(after: [], now: now))
        XCTAssertFalse(old.matches(room: old.roomId, site: old.sceneId, start: start, request: old.requestId, now: now))
        for invalid in [nil, start - 1, end] {
            var changed = old
            changed.claimedAt = invalid
            XCTAssertFalse(changed.historical(at: now))
            XCTAssertFalse(changed.follows(old))
        }
        let freshId = UUID()
        let routes: [(StudioSeasonRoute, String, [String: String])] = [
            (.history(before: nil), "history", [:]),
            (.history(before: old.claimId), "history", ["before": old.claimId.uuidString]),
            (.historyReceipt(old), "receipt", ["requestId": old.requestId.uuidString]),
            (.historyAppeal(old, .order, request: freshId), "appeal",
             ["claimId": old.claimId.uuidString, "reason": "ORDER", "requestId": freshId.uuidString])
        ]
        for (route, path, fields) in routes {
            let request = try route.request(baseURL: base, token: "unit", now: now)
            XCTAssertEqual(request.url, base.appendingPathComponent("api/studio/season/" + path))
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.httpBody, try JSONSerialization.data(withJSONObject: fields, options: .sortedKeys))
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
        }
        let _: StudioSeason.History = try await StudioSeasonRoute.history(before: nil)
            .perform(baseURL: base, token: "unit") { request in
                XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: self.base))
                var altered = request
                altered.url = self.base.appendingPathComponent("api/studio/season/claim")
                XCTAssertFalse(StudioRemoteRoute.accepts(altered, baseURL: self.base))
                altered = request
                altered.httpBody = Data(#"{"memberId":1}"#.utf8)
                XCTAssertFalse(StudioRemoteRoute.accepts(altered, baseURL: self.base))
                return page
            }
        let pending = StudioSeason.Receipt(claimId: old.claimId, requestId: old.requestId,
            roomId: old.roomId, sceneId: old.sceneId, seasonStart: start, expiresAt: end, won: true,
            appealStatus: .pending, reason: .order, claimedAt: old.claimedAt)
        XCTAssertTrue(pending.follows(old))
        XCTAssertThrowsError(try StudioSeasonRoute.historyAppeal(pending, .eligibility, request: UUID())
            .request(baseURL: base, token: "unit", now: now))
        XCTAssertThrowsError(try StudioSeasonRoute.historyAppeal(old, .order, request: old.requestId)
            .request(baseURL: base, token: "unit", now: now))
    }

    private func expectRejection(_ state: StudioChannelState, pin: String?,
                                 file: StaticString = #filePath, line: UInt = #line) async {
        do {
            try await state.checkStation(pin: pin, version: "1.0")
            XCTFail("Unverified studio station accepted", file: file, line: line)
        } catch {}
    }

    func testSignedVisitsBindEveryPublicFieldAndExpireWithoutBreakingArchivePlay() async throws {
        let fixture = StudioSignedStationFixture()
        let expiry = Date(timeIntervalSince1970: 1_900_000_000)
        let visit = StudioChannelState.Visit(landmark: "钟楼", address: "广场", observation: "看牌",
            alternative: "读档", revision: 2, safetyNotice: "远离车道", indoorAlternative: "在室内读档",
            verifiedUntil: 1_900_000_000_000)
        XCTAssertFalse(visit.expired(at: expiry.addingTimeInterval(-0.001)))
        XCTAssertTrue(visit.expired(at: expiry))
        var basic = StudioChannelState.Visit(landmark: "钟楼", address: "广场", observation: "看牌",
            alternative: "读档", revision: 1, openUntil: 1_900_000_000_000)
        let basicRoom = try fixture.state(field: "site", visit: basic)
        try await basicRoom.checkStation(pin: fixture.pin, version: "1.0")
        XCTAssertTrue(basic.expired(at: expiry))
        basic.openUntil = 0
        XCTAssertFalse(basic.coherent)
        var mixed = visit
        mixed.openUntil = 1_900_000_000_000
        XCTAssertFalse(mixed.coherent)
        let room = try fixture.state(field: "site", visit: visit)
        try await room.checkStation(pin: fixture.pin, version: "1.0")
        let archive = try fixture.state(field: "site")
        try await archive.checkStation(pin: fixture.pin, version: "1.0")
        XCTAssertEqual(archive.site?.landmark, "仅查档")
        await expectRejection(try fixture.state(field: "site", visit: visit, signedEvidence: "替换的线索"), pin: fixture.pin)
        var changed = room
        changed.visit?.verifiedUntil = 1_900_000_000_001
        await expectRejection(changed, pin: fixture.pin)
        changed = room
        changed.visit?.safetyNotice = "靠近车道"
        await expectRejection(changed, pin: fixture.pin)
        changed = room
        changed.visit?.indoorAlternative = nil
        XCTAssertNil(changed.site)
        await expectRejection(changed, pin: fixture.pin)
        changed = room
        changed.visit = .init(landmark: visit.landmark, address: "后门", observation: visit.observation,
                              alternative: visit.alternative, revision: 2)
        await expectRejection(changed, pin: fixture.pin)
        var unsigned = try fixture.state(field: "site", invited: true, visit: visit)
        unsigned.stationPack = nil
        await expectRejection(unsigned, pin: nil)
    }

    // A signed visit the channel could never show (zero revision or expiry) must fail the signed check,
    // not reach the field as a silently hidden site.
    func testSignedVisitWithZeroRevisionOrExpiryIsRejectedBeforeProjection() async throws {
        let fixture = StudioSignedStationFixture()
        let zeroHours = StudioChannelState.Visit(landmark: "钟楼", address: "广场", observation: "看牌",
            alternative: "读档", revision: 1, openUntil: 0)
        XCTAssertFalse(zeroHours.coherent)
        await expectRejection(try fixture.state(field: "site", visit: zeroHours), pin: fixture.pin)
        let zeroRevision = StudioChannelState.Visit(landmark: "钟楼", address: "广场", observation: "看牌",
            alternative: "读档", revision: 0)
        await expectRejection(try fixture.state(field: "site", visit: zeroRevision), pin: fixture.pin)
        let zeroSurvey = StudioChannelState.Visit(landmark: "钟楼", address: "广场", observation: "看牌",
            alternative: "读档", revision: 2, safetyNotice: "远离车道", indoorAlternative: "在室内读档",
            verifiedUntil: 0)
        XCTAssertFalse(zeroSurvey.coherent)
        await expectRejection(try fixture.state(field: "site", visit: zeroSurvey), pin: fixture.pin)
        // The same fields with positive numbers still verify and project the signed landmark.
        let valid = StudioChannelState.Visit(landmark: "钟楼", address: "广场", observation: "看牌",
            alternative: "读档", revision: 1, openUntil: 1_900_000_000_000)
        let room = try fixture.state(field: "site", visit: valid)
        try await room.checkStation(pin: fixture.pin, version: "1.0")
        XCTAssertEqual(room.site?.landmark, "钟楼")
    }

    @MainActor
    func testClipRequiresPublicSignedRoomAndIsBoundToTheSession() async throws {
        let fixture = StudioSignedStationFixture()
        let user = MessagingReadIdentity(accountID: 1, epoch: 1)
        var room = try fixture.state(field: "clip")
        try await room.checkStation(pin: fixture.pin, version: "1.0")
        let stage = try XCTUnwrap(StudioClipStage(verified: room, team: 12, identity: user, viewer: 1))
        XCTAssertNotEqual(stage, StudioClipStage(verified: room, team: 12, identity: user, viewer: 2))
        XCTAssertNotEqual(stage, StudioClipStage(verified: room, team: 13, identity: user, viewer: 1))
        XCTAssertNil(StudioClipStage(verified: room, team: 0, identity: user, viewer: 1))
        let invited = try fixture.state(field: "clip", invited: true)
        try await invited.checkStation(pin: fixture.pin, version: "1.0")
        XCTAssertNil(StudioClipStage(verified: invited, team: 12, identity: user, viewer: 1))
        room.stationPack = try fixture.state(field: "dial").stationPack
        await expectRejection(room, pin: fixture.pin)
    }

    @MainActor
    func testOnlyTheSignedTeamDecisionCanBeQuotedAfterRejoining() async throws {
        let sample = StudioSignedStationFixture()
        for choice in [StudioStory.Route.first, .second] {
            var room = try sample.state(lastRoute: choice)
            try await room.checkStation(pin: sample.pin, version: "1.0")
            room.lastRoute = choice == .second ? .first : .second
            await expectRejection(room, pin: sample.pin)
            room.lastRoute = nil
            await expectRejection(room, pin: sample.pin)
        }
        var before = try sample.state()
        before.lastRoute = .first
        await expectRejection(before, pin: sample.pin)
        XCTAssertFalse(try sample.state(lastRoute: .both).valid)
    }

    // Only synthetic public outputs of StudioVaultRedisIT in backend run 50731226618.
    // The station bytes must come from Java. Re-encoding the inner payload would invalidate the signatures.
    @MainActor
    func testJavaSignedPublicRoomBindsEveryNodeFromPlayKitThroughMediaAndCompletion() async throws {
        struct Vector: Decodable {
            let publicPin, proof: String
            let views, branchViews: [StudioChannelState]
            let clipView: StudioChannelState
        }
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/studio-public-interop.json")
        let bytes = try Data(contentsOf: file)
        let vector: Vector = try StudioRemoteAPI.decode((Data(#"{"code":200,"data":"#.utf8) + bytes + Data("}".utf8), 200))
        let ready = StudioSigningReadiness(proof: vector.proof)
        XCTAssertTrue(ready.accepts(pin: vector.publicPin, publicLaunch: true))
        XCTAssertFalse(ready.accepts(pin: nil, publicLaunch: true))
        XCTAssertEqual(vector.views.map(\.revision), [0, 1, 2, 3])
        XCTAssertEqual(vector.views.map(\.scene), [1, 2, 3, 0])
        XCTAssertEqual(vector.views.map(\.finished), [false, false, false, true])
        XCTAssertEqual(vector.views.map(\.field), ["", "dial", "tape", ""])
        XCTAssertEqual(vector.views.map(\.feedback), ["", "航线已复原", "指针回正", "船已抵达"])
        XCTAssertEqual(vector.views.map { $0.publication?.nodeId }, [307, 280, 605, nil])
        let first = try XCTUnwrap(vector.views.first)
        XCTAssertEqual(first.kit?.kind, "typeIn")
        let edition = try XCTUnwrap(first.releaseId)
        let work = try XCTUnwrap(first.publication?.workId)
        var previous: StudioChannelState?
        for view in vector.views {
            XCTAssertTrue(view.follows(previous, for: .state(9)))
            XCTAssertEqual(view.roomId, first.roomId)
            XCTAssertEqual(view.releaseId, edition)
            XCTAssertEqual(view.publication?.workId, work)
            XCTAssertEqual(view.publication?.topicId, 991)
            XCTAssertEqual(view.publication?.activityId, 437)
            try await view.checkStation(pin: vector.publicPin, version: "1.0")
            if let previous {
                var swapped = view
                swapped.stationPack = previous.stationPack
                await expectRejection(swapped, pin: vector.publicPin)
            }
            previous = view
        }

        var clip = vector.clipView
        XCTAssertTrue(clip.follows(nil, for: .state(9)))
        XCTAssertEqual(clip.publication?.workId, work)
        XCTAssertEqual(clip.publication?.revision, 2)
        XCTAssertNotEqual(clip.releaseId, edition)
        XCTAssertEqual(clip.publication?.nodeId, 420)
        XCTAssertEqual(clip.field, "clip")
        XCTAssertEqual(clip.prompt, "听辨汽笛\n一声长鸣，随后两声短鸣")
        try await clip.checkStation(pin: vector.publicPin, version: "1.0")
        let stage = try XCTUnwrap(StudioClipStage(verified: clip, team: 9,
            identity: MessagingReadIdentity(accountID: 1, epoch: 1), viewer: 1))
        guard case let .clip(team, room, revision, scene, offset) = stage.route(offset: 0) else {
            return XCTFail("Unexpected media route")
        }
        XCTAssertEqual(team, 9)
        XCTAssertEqual(room, clip.roomId)
        XCTAssertEqual([revision, scene, offset], [0, 1, 0])
        clip.stationPack = first.stationPack
        await expectRejection(clip, pin: vector.publicPin)

        let fork = try XCTUnwrap(vector.branchViews.first)
        XCTAssertNotEqual(fork.roomId, first.roomId)
        XCTAssertNotEqual(fork.releaseId, first.releaseId)
        XCTAssertEqual(vector.branchViews.map(\.scene), [1, 3, 0])
        XCTAssertEqual(vector.branchViews.map(\.revision), [0, 1, 2])
        XCTAssertEqual(vector.branchViews.map(\.kind), [.fork, .shake, nil])
        XCTAssertEqual(vector.branchViews.map(\.lastRoute), [nil, .second, .second])
        XCTAssertEqual(vector.branchViews.map { $0.publication?.nodeId }, [141, 147, nil])
        XCTAssertEqual(vector.branchViews.map(\.feedback), ["", "灯位已确认", "远灯照亮航道"])
        previous = nil
        for view in vector.branchViews {
            XCTAssertTrue(view.follows(previous, for: .state(9)))
            XCTAssertEqual(view.roomId, fork.roomId)
            XCTAssertEqual(view.releaseId, fork.releaseId)
            XCTAssertEqual(view.publication?.workId, work)
            XCTAssertEqual(view.publication?.topicId, 861)
            XCTAssertEqual(view.publication?.activityId, 736)
            try await view.checkStation(pin: vector.publicPin, version: "1.0")
            if view.lastRoute != nil {
                var changed = view
                changed.lastRoute = .first
                await expectRejection(changed, pin: vector.publicPin)
            }
            previous = view
        }
        var end = try XCTUnwrap(previous)
        XCTAssertTrue(end.finished)
        XCTAssertEqual(end.recap, StudioRecap(stages: 2, partners: [], decisions: [
            .init(scene: 1, route: .second, text: "点亮远灯")
        ]))
        end.recap = StudioRecap(stages: 2, partners: [], decisions: [.init(scene: 1, route: .second, text: "守住近灯")])
        await expectRejection(end, pin: vector.publicPin)
    }

    @MainActor
    func testOnlyTheCompletedTeamCanReopenItsUnchangedSignedRecap() async throws {
        let sample = StudioSignedStationFixture()
        func recap(_ text: String = "送到咖啡馆 Café") -> StudioRecap {
            .init(stages: 3, partners: [1], decisions: [.init(scene: 2, route: .first, text: text)])
        }
        let end = try sample.state(finished: true, lastRoute: .first, recap: recap())
        XCTAssertTrue(end.valid)
        XCTAssertTrue(end.follows(end, for: .state(15)))
        try await end.checkStation(pin: sample.pin, version: "1.0")
        for variant in [StudioSignedStationFixture.Variant.extraDecisionKey, .extraRecapKey] {
            let extra = try sample.state(finished: true, variant: variant, lastRoute: .first, recap: recap())
            await expectRejection(extra, pin: sample.pin)
        }
        let premature = try sample.state(lastRoute: .first, recap: recap())
        await expectRejection(premature, pin: sample.pin)
        var altered = end
        altered.recap = recap("送到咖啡馆 Cafe\u{301}")
        await expectRejection(altered, pin: sample.pin)
        altered.recap = recap("由我保管")
        XCTAssertFalse(altered.follows(end, for: .state(15)))
        await expectRejection(altered, pin: sample.pin)
        altered.recap = nil
        XCTAssertFalse(altered.follows(end, for: .state(15)))
        await expectRejection(altered, pin: sample.pin)
        XCTAssertFalse(try sample.state(lastRoute: .first, recap: recap()).valid)
        XCTAssertFalse(try sample.state(finished: true, lastRoute: .second, recap: recap()).valid)
        XCTAssertFalse(try sample.state(finished: true, recap: .init(stages: 4, partners: [2], decisions: [])).valid)
        let old = try sample.state(finished: true)
        try await old.checkStation(pin: sample.pin, version: "1.0")
        XCTAssertFalse(try sample.state().follows(old, for: .state(15)))
    }

    func testSignedHintsAreBoundByteForByteAndNeverCarriedIntoTheEnding() async throws {
        let sample = StudioSignedStationFixture()
        for text: String? in [nil, "", "轻提示：找三角形\n重提示：检查边缘", String(repeating: "🌙", count: 4096)] {
            let room = try sample.state(hint: text)
            try await room.checkStation(pin: sample.pin, version: "1.0")
        }
        var altered = try sample.state(hint: "é")
        altered.hint = "e\u{301}"
        await expectRejection(altered, pin: sample.pin)
        altered.hint = nil
        await expectRejection(altered, pin: sample.pin)
        var unsignedHint = try sample.state(invited: true)
        unsignedHint.hint = "伪造提示"
        await expectRejection(unsignedHint, pin: sample.pin)
        let ending = try sample.state(finished: true, hint: "下一场")
        XCTAssertFalse(ending.valid)
        await expectRejection(ending, pin: sample.pin)
        let long = try sample.state(hint: String(repeating: "🌙", count: 4097))
        XCTAssertFalse(long.valid)
        await expectRejection(long, pin: sample.pin)
    }

    func testTeamPollingIncludesOrdinaryBoardsAndDefersOnlyActiveSameRoomEditing() {
        let id = UUID()
        func board(_ scene: Int, room: UUID? = nil, slot: Int = 1, partners: Bool = false,
                   waiting: Bool = false, done: Bool = false) -> StudioChannelState {
            StudioChannelState(roomId: room ?? id, revision: scene - 1, scene: done ? 0 : scene,
                               game: done ? nil : (partners ? "partners" : "quiz"),
                               prompt: done ? "" : "哪一格", options: done ? [] : ["甲", "乙"],
                               clue: partners ? "只读本席线索" : "", waiting: waiting, finished: done,
                               feedback: "", field: "", mySlot: slot, peers: [.init(slot: 2, role: "B")], signals: [])
        }
        var current = board(1)
        let later = board(2)
        XCTAssertTrue(current.canPollTeam)
        XCTAssertEqual(current.teamPollInterval, .seconds(5))
        for waiting in [false, true] {
            let pair = board(1, partners: true, waiting: waiting)
            XCTAssertTrue(pair.valid)
            XCTAssertEqual(pair.teamPollInterval, .milliseconds(1500))
        }
        let completed = board(2, done: true)
        XCTAssertTrue(completed.valid)
        XCTAssertNil(completed.teamPollInterval)
        XCTAssertFalse(current.defersAdvance(from: current, editing: true))
        XCTAssertTrue(later.defersAdvance(from: current, editing: true))
        XCTAssertFalse(later.defersAdvance(from: current, editing: false))
        XCTAssertFalse(board(2, room: UUID()).defersAdvance(from: current, editing: true))
        XCTAssertFalse(board(2, slot: 3).defersAdvance(from: current, editing: true))
        current.peers = []
        XCTAssertFalse(current.canPollTeam)
        XCTAssertNil(current.teamPollInterval)
        current.peers = nil
        XCTAssertNil(current.teamPollInterval)
    }

    @MainActor
    func testAll42BoardsUnderFourSignedStudioLooks() async throws {
        let sample = StudioSignedStationFixture()
        let looks = StudioStory.Style.allCases
        XCTAssertEqual(looks.count, 4)
        XCTAssertEqual(Set(looks.map(\.studioLook)).count, 4)
        XCTAssertEqual(StudioKitEditorKind.allCases.count, 42)
        var checked = 0
        for kind in StudioKitEditorKind.allCases {
            let source = kind.definition.example
            let board = try XCTUnwrap(StudioKitRules.open(source.kind, source.a, source.b, prompt: "请观察",
                challengeId: UUID(), now: Date(timeIntervalSince1970: 1_800_000_000)), kind.rawValue)
            for style in looks {
                let label = "\(kind.rawValue) / \(style.rawValue)"
                let room = try sample.state(board: board, style: style)
                XCTAssertTrue(room.valid, label)
                try await room.checkStation(pin: sample.pin, version: "1.0")
                let look = try XCTUnwrap(room.style?.studioLook)
                XCTAssertEqual(look, style.studioLook, label)
                XCTAssertEqual(look.style.rawValue, style.rawValue.uppercased(), label)
                XCTAssertEqual(look.colorScheme, style == .paper ? .light : .dark, label)
                let colors = look.colors
                for token in [colors.ink, colors.mute, colors.readableAccent] {
                    XCTAssertTrue(token.meetsWCAGAA(against: colors.bg), label)
                }
                // Measure without presenting a window, invoking sensors, pressing buttons or advancing a scene.
                autoreleasepool {
                    let view = StudioKitPlayer(board: board) { _ in XCTFail("Layout submitted \(label)") }
                        .cyThemeLook(look)
                        .environment(\.dynamicTypeSize, .accessibility2)
                    let size = UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 340, height: 5000))
                    XCTAssertTrue(size.width.isFinite && size.height.isFinite && size.width > 0 && size.height > 0, label)
                }
                checked += 1
            }
        }
        XCTAssertEqual(checked, 168)
    }

    func testStyleCannotBeSwappedOrOmittedOnPublicEditionsAndOldInvitesStillLoad() async throws {
        let sample = StudioSignedStationFixture()
        let original = try sample.state(style: .survival)
        var changed = original
        changed.style = .cyber
        XCTAssertFalse(changed.follows(original, for: .state(15)))
        await expectRejection(changed, pin: sample.pin)
        changed.style = nil
        XCTAssertFalse(changed.valid)
        await expectRejection(changed, pin: sample.pin)
        var invite = try sample.state(style: .paper, invited: true)
        invite.style = nil
        XCTAssertTrue(invite.valid)
        try await invite.checkStation(pin: sample.pin, version: "1.0")
        invite.style = .stardust
        await expectRejection(invite, pin: sample.pin)
    }

    func testOnlyTheFourLowercaseChannelStyleKeysDecode() throws {
        func decode(_ style: String?) throws -> StudioChannelState {
            var fields: [String: Any] = ["roomId": UUID().uuidString, "revision": 1, "scene": 1,
                                         "game": "shake", "prompt": "敲门", "waiting": false, "finished": false]
            fields["style"] = style
            return try JSONDecoder().decode(StudioChannelState.self, from: JSONSerialization.data(withJSONObject: fields))
        }
        for style in StudioStory.Style.allCases {
            XCTAssertEqual(try decode(style.rawValue).style, style)
        }
        XCTAssertNil(try decode(nil).style)
        XCTAssertThrowsError(try decode("PAPER"))
        XCTAssertThrowsError(try decode("unknown"))
    }

    func testPublicPackRequiresPinnedTrustAndExactDetachedBytes() async throws {
        let sample = StudioSignedStationFixture()
        let state = try sample.state()
        XCTAssertTrue(state.valid)
        try await state.checkStation(pin: sample.pin, version: "1.0")
        let alternate = StudioSignedStationFixture()
        for bad in [nil, "", "broken", Data(repeating: 0, count: 32).base64EncodedString(), alternate.pin] {
            await expectRejection(state, pin: bad)
        }
        var changed = state
        let pack = try XCTUnwrap(state.stationPack)
        changed.stationPack = .init(envelope: pack.envelope, theme: pack.theme + Data(" ".utf8))
        await expectRejection(changed, pin: sample.pin)
        changed.stationPack = nil
        await expectRejection(changed, pin: nil)
        changed.releaseId = nil
        await expectRejection(changed, pin: nil)
        XCTAssertFalse(changed.valid)
    }

    func testPublicEditionCannotBeConsumedAsAPrivateLaunchOrChangedInPlace() async throws {
        let sample = StudioSignedStationFixture()
        let state = try sample.state()
        let launch = StudioDirectoryRoute.Launch(workId: sample.work, revision: 9, teamId: 15,
                                                 requestId: UUID(), capabilities: StudioDirectoryRoute.supported)
        XCTAssertTrue(state.follows(nil, for: .launchPublic(launch)))
        XCTAssertFalse(state.follows(nil, for: .launch(sample.edition, 15, UUID())))
        XCTAssertFalse(state.follows(nil, for: .launchDefault(UUID(), 15, UUID())))
        var changed = state
        changed.releaseId = sample.work
        XCTAssertFalse(changed.valid)
        changed.releaseId = UUID()
        await expectRejection(changed, pin: sample.pin)
        changed = state
        changed.publication = .init(workId: sample.work, revision: 9, topicId: 28, activityId: 6, nodeId: 505)
        XCTAssertFalse(changed.follows(state, for: .state(15)))
        await expectRejection(changed, pin: sample.pin)
        changed.publication = nil
        XCTAssertFalse(changed.follows(nil, for: .launchPublic(launch)))
        await expectRejection(changed, pin: sample.pin)
        // A legacy private invitation may be unsigned only when both pin and pack are absent.
        changed.stationPack = nil
        try await changed.checkStation(pin: nil, version: "1.0")
        await expectRejection(changed, pin: sample.pin)
    }

    func testEvenSignedStationsMustRespectTheBundledResourceAndManualTriggerContract() async throws {
        let sample = StudioSignedStationFixture()
        let tape = try sample.state(field: "tape")
        try await tape.checkStation(pin: sample.pin, version: "1.0")
        for variant in [StudioSignedStationFixture.Variant.extraFile, .optionalBinding, .alternateTrigger, .hiddenMetadata] {
            let changed = try sample.state(variant: variant)
            await expectRejection(changed, pin: sample.pin)
        }
        let ending = try sample.state(finished: true)
        try await ending.checkStation(pin: sample.pin, version: "1.0")
        let unexpected = try sample.state(finished: true, variant: .privateKeyInsteadOfNode)
        await expectRejection(unexpected, pin: sample.pin)
    }

    func testSignedKitBindsDisplayedCardBytesAndChallengeIdentity() async throws {
        let sample = StudioSignedStationFixture()
        let id = UUID()
        let board = StudioKitBoard(kind: "qa", cards: ["Caf\u{e9}", "钥匙"], prompt: "哪一个？", number: 0, challengeId: id)
        var state = try sample.state(board: board)
        try await state.checkStation(pin: sample.pin, version: "1.0")
        state.kit = .init(kind: board.kind, cards: ["Cafe\u{301}", "钥匙"], prompt: board.prompt, number: 0, challengeId: id)
        await expectRejection(state, pin: sample.pin)
        state.kit = .init(kind: board.kind, cards: board.cards, prompt: board.prompt, number: 0, challengeId: UUID())
        await expectRejection(state, pin: sample.pin)
    }
}
#endif
