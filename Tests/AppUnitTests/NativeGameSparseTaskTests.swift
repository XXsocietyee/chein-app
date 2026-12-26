import SwiftUI
import XCTest
@testable import Questify

/// QA-520: a task whose optional fields are missing still shows its button and can be played to the end.
/// Kits whose draft lives on the screen are read from `PlayKitScreen.nativeBottomAction`; kits that publish are mounted in a list.
@MainActor final class NativeGameSparseTaskTests: XCTestCase {
    /// What the player put in before tapping the button.
    private struct Draft {
        var text = ""
        var selected: Set<String> = []
        var answers: [String: String] = [:]
        var step = 0
        var placement: [String: String] = [:]
    }
    private struct Row {
        let kind: PlayKitScreenKind
        /// Only what the kind cannot be played without.
        let json: String
        let id: String
        let title: Text
        /// The draft that makes the button usable; nil = usable straight away.
        var draft: Draft?
    }

    private let rows: [Row] = [
        Row(kind: .qa, json: "{}", id: "playkit.submit.qa", title: Text("playkit.review"), draft: Draft(text: "a")),
        Row(kind: .qa, json: #"{"mode":"PICK","options":[{"id":"a"},{"id":"b"}]}"#, id: "playkit.submit.qa",
             title: Text("playkit.branch.confirmPick"), draft: Draft(selected: ["a"])),
        Row(kind: .qa, json: #"{"mode":"PICK","multi":true,"options":[{"id":"a"},{"id":"b"}]}"#, id: "playkit.submit.qa",
             title: Text("playkit.review"), draft: Draft(selected: ["a", "b"])),
        Row(kind: .predict, json: #"{"options":[{"key":"a"},{"key":"b"}]}"#, id: "playkit.submit.predict",
             title: Text(verbatim: Locale.current.pick("就选这个", "Pick this one")), draft: Draft(selected: ["a"])),
        Row(kind: .estimate, json: #"{"min":0,"max":10}"#, id: "playkit.submit.estimate", title: Text("playkit.estimate.submit")),
        Row(kind: .pricePair, json: #"{"items":[{"id":"a"},{"id":"b"}]}"#, id: "playkit.submit.pricePair",
             title: Text("playkit.branch.confirmPick"), draft: Draft(selected: ["a"])),
        Row(kind: .diyName, json: "{}", id: "playkit.submit.diyName", title: Text("playkitLegacy.name.submit"), draft: Draft(text: "a")),
        Row(kind: .note, json: "{}", id: "playkit.submit.note", title: Text("playkit.note.submit"), draft: Draft(text: "a")),
        Row(kind: .profile, json: #"{"questions":[{"key":"a"},{"key":"b"}]}"#, id: "playkit.profile.next",
             title: Text("playkit.profile.next"), draft: Draft(answers: ["a": "x"])),
        Row(kind: .profile, json: #"{"questions":[{"key":"a"}]}"#, id: "playkit.submit.profile",
             title: Text("playkit.profile.finish"), draft: Draft(answers: ["a": "x"])),
        Row(kind: .sort, json: #"{"items":[{"id":"a"},{"id":"b"}]}"#, id: "playkit.submit.sort", title: Text("playkit.sort.submit")),
        Row(kind: .match, json: #"{"left":[{"id":"a"}],"right":[{"id":"x"}]}"#, id: "playkit.submit.match",
             title: Text("playkit.match.submit"), draft: Draft(placement: ["a": "x"])),
        Row(kind: .classify, json: #"{"items":[{"id":"a"}],"bins":[{"id":"x"},{"id":"y"}]}"#, id: "playkit.submit.classify",
             title: Text("playkit.classify.submit"), draft: Draft(placement: ["a": "x"])),
        Row(kind: .slowTask, json: "{}", id: "playkit.slowTask.start", title: Text("playkit.slow.startLabel")),
        Row(kind: .trueFalse, json: "{}", id: "playkit.submit.trueFalse", title: Text("playkit.review"), draft: Draft(selected: ["false"])),
        Row(kind: .imageGuess, json: "{}", id: "playkit.submit.imageGuess", title: Text("playkit.review"), draft: Draft(text: "a")),
        Row(kind: .diceRoll, json: #"{"mode":"d20"}"#, id: "playkit.dice.roll", title: Text("playkit.d20.roll")),
        Row(kind: .dailySign, json: "{}", id: "playkit.submit.dailySign", title: Text("nativeR2.gamesB.daily.accept")),
        Row(kind: .musicCorner, json: "{}", id: "playkit.musicCorner.continue", title: Text("playkit.music.continue"))
    ]

    // MARK: Kits whose button the screen builds

    func testSparseTasksShowTheirButton() async throws {
        for row in rows {
            let model = try await makeModel(row.kind, row.json)
            let label = "\(row.kind.rawValue) \(row.json)"
            let fresh = try XCTUnwrap(page(model, row.kind).nativeBottomAction, label)
            XCTAssertEqual(fresh.identifier, row.id, label)
            XCTAssertEqual(fresh.title, row.title, label)
            XCTAssertEqual(fresh.enabled, row.draft == nil, label)
            guard let draft = row.draft else { continue }
            XCTAssertEqual(page(model, row.kind, draft).nativeBottomAction?.enabled, true, label)
        }
    }

    func testARefusedAnswerLeavesTheButtonUsable() async throws {
        let judged: Set<PlayKitScreenKind> = [.qa, .estimate, .pricePair, .sort, .match, .classify, .trueFalse, .imageGuess]
        for row in rows where judged.contains(row.kind) {
            let model = try await makeModel(row.kind, row.json, adding: #"{"attempts":1,"passed":false,"finished":false,"submitted":false}"#)
            let button = page(model, row.kind, row.draft ?? Draft()).nativeBottomAction
            XCTAssertEqual(button?.enabled, true, "\(row.kind.rawValue) \(row.json)")
            XCTAssertNotEqual(button?.identifier, "playkit.story.continue", row.kind.rawValue)
        }
    }

    /// The pushed page offers only the way back to the story; inside the story page nothing can be started again.
    func testAFinishedTaskOffersNoStart() async throws {
        let finished: [(PlayKitScreenKind, String)] = [
            (.qa, #"{"finished":true}"#), (.estimate, #"{"min":0,"max":10,"submitted":true}"#),
            (.pricePair, #"{"items":[{"id":"a"}],"finished":true}"#), (.diyName, #"{"name":"a"}"#), (.note, #"{"done":true}"#),
            (.profile, #"{"questions":[{"key":"a"}],"done":true}"#), (.sort, #"{"items":[{"id":"a"}],"finished":true}"#),
            (.match, #"{"left":[{"id":"a"}],"right":[{"id":"x"}],"passed":true}"#),
            (.classify, #"{"items":[{"id":"a"}],"bins":[{"id":"x"}],"passed":true}"#), (.slowTask, #"{"started":true,"claimed":true}"#),
            (.trueFalse, #"{"finished":true}"#), (.imageGuess, #"{"finished":true}"#), (.blindTaste, #"{"solved":true}"#),
            (.diceRoll, #"{"rolled":true}"#), (.diceRoll, #"{"mode":"d20","rolled":true}"#), (.coinFlip, #"{"flipped":true}"#),
            (.predict, #"{"skipped":true}"#), (.random, #"{"drawCount":1,"drawn":[{}]}"#), (.branch, #"{"ended":true}"#), (.dailySign, #"{"claimedDate":"2026-12-26"}"#),
            (.hiddenObject, #"{"total":1,"foundIds":["a"]}"#), (.scan, #"{"scanned":true}"#), (.photoCheck, #"{"passed":true}"#)
        ]
        for (kind, json) in finished {
            let model = try await makeModel(kind, json)
            XCTAssertEqual(page(model, kind).nativeBottomAction?.identifier, "playkit.story.continue", "\(kind.rawValue) \(json)")
            XCTAssertNotEqual(page(model, kind, inline: true).nativeBottomAction?.enabled, true, "\(kind.rawValue) \(json)")
        }
    }

    /// A picked prediction keeps its own button, switched off.
    func testAPickedPredictionKeepsItsButtonOff() async throws {
        let button = page(try await makeModel(.predict, #"{"options":[{"key":"a"}],"myOptionKey":"a"}"#), .predict).nativeBottomAction
        XCTAssertEqual(button?.identifier, "playkit.predict.committed")
        XCTAssertEqual(button?.enabled, false)
    }

    /// Their action is in the kit (an option row, the coin, the floor, the deck, the scene, the camera), or they are read only.
    func testKitsWithoutABottomButton() async throws {
        let kits: [(PlayKitScreenKind, String)] = [
            (.branch, #"{"currentStep":{"options":[{"id":"a"},{"id":"b"}]}}"#), (.coinFlip, "{}"), (.diceRoll, "{}"), (.random, "{}"),
            (.hiddenObject, "{}"), (.scan, "{}"), (.photoCheck, "{}"), (.bingo, "{}"), (.silentOrder, "{}"), (.walk, "{}"),
            (.qa, #"{"mode":"SHOT"}"#), (.qa, #"{"letterPool":{"chars":["a","b"],"answerLength":1}}"#)
        ]
        for (kind, json) in kits {
            let model = try await makeModel(kind, json)
            let screen = page(model, kind)
            XCTAssertNil(screen.nativeBottomAction, "\(kind.rawValue) \(json)")
            XCTAssertTrue(screen.enabled, "\(kind.rawValue): the kit's own controls stay on")
        }
    }

    /// The die has no floor to tap inside the story page, so the button is there.
    func testInlineDieHasItsButton() async throws {
        let button = page(try await makeModel(.diceRoll, "{}"), .diceRoll, inline: true).nativeBottomAction
        XCTAssertEqual(button?.identifier, "playkit.dice.roll")
        XCTAssertEqual(button?.title, Text("playkit.dice.roll"))
        XCTAssertEqual(button?.enabled, true)
    }

    func testBlindTasteConfirmsOnlyOnItsAnswerStep() async throws {
        let model = try await makeModel(.blindTaste, #"{"options":[{"key":"a"},{"key":"b"}]}"#)
        XCTAssertNil(page(model, .blindTaste).nativeBottomAction, "the kit draws the first two steps' buttons")
        let open = try XCTUnwrap(page(model, .blindTaste, Draft(step: 2)).nativeBottomAction)
        XCTAssertEqual(open.identifier, "playkit.submit.blindTaste")
        XCTAssertEqual(open.title, Text("playkit.branch.confirmPick"))
        XCTAssertFalse(open.enabled)
        XCTAssertEqual(page(model, .blindTaste, Draft(selected: ["a"], step: 2)).nativeBottomAction?.enabled, true)
    }

    func testDailySignWithALineWaitsForTheScratch() async throws {
        let model = try await makeModel(.dailySign, #"{"lines":["a"]}"#)
        XCTAssertNil(page(model, .dailySign).nativeBottomAction)
        XCTAssertEqual(page(model, .dailySign, Draft(step: 1)).nativeBottomAction?.enabled, true)
    }

    /// A usable claim button must send something the input contract accepts: exactly 0 days. Anything else is not ready.
    func testSlowTaskClaimIsAcceptedWhenTheButtonIsUsable() async throws {
        for (json, ready) in [(#"{"started":true,"daysLeft":0}"#, true), (#"{"started":true,"daysLeft":2}"#, false),
                              (#"{"started":true}"#, false), (#"{"started":true,"daysLeft":-1}"#, false)] {
            let screen = page(try await makeModel(.slowTask, json), .slowTask)
            let button = try XCTUnwrap(screen.nativeBottomAction, json)
            XCTAssertEqual(button.identifier, ready ? "playkit.slowTask.claim" : "playkit.slowTask.wait", json)
            XCTAssertEqual(button.title, Text(ready ? "playkit.slow.unlockLabel" : "playkit.slow.waitCta"), json)
            XCTAssertEqual(button.enabled, ready, json)
            XCTAssertEqual(button.enabled, screen.nativeValid("CLAIM_SLOW_TASK", [:]), json)
        }
    }

    // MARK: A task that cannot be drawn offers the page's reload

    func testEstimateWithoutARangeOffersTheReload() async throws {
        for json in ["{}", #"{"min":0}"#, #"{"max":10}"#] { try await assertReload(.estimate, json, id: "playkit.estimate.loadFailed.reload") }
    }

    /// No picture, and a picture from a host that is not approved.
    func testHiddenObjectWithoutAUsablePictureOffersTheReload() async throws {
        for json in [#"{"total":1}"#, #"{"total":1,"imageUrl":"https://example.test/a.jpg"}"#] {
            try await assertReload(.hiddenObject, json, id: "playkit.hidden.noPicture.reload")
        }
    }

    func testMixerWithoutTracksOffersTheReload() async throws {
        try await assertReload(.mixer, "{}", id: "playkit.mixer.loadFailed.reload")
    }

    // MARK: Kits that publish their button

    func testJigsawPublishesItsButton() async throws {
        func kit(_ json: String) async throws -> [NativeGameSubmit?] {
            let segment = try wire(json)
            return try await published { NativeGameJigsawKit(segment: segment, approvedHosts: [], enabled: true, busy: false, onDirty: {},
                                                            requestReview: { _, _, _ in }, publish: $0) }
        }
        for json in ["{}", #"{"moves":1,"solved":false}"#] {
            assertButton(try await kit(json), id: "playkit.submit.jigsaw", title: Text("playkit.jigsaw.submit"), enabled: true)
        }
        assertNoButton(try await kit(#"{"solved":true}"#))
    }

    func testScratchCardPublishesItsButton() async throws {
        assertButton(try await scratch(revealed: false), id: "playkit.scratchCard.revealDirect",
                     title: Text("playkit.scratch.revealDirect"), enabled: true)
        assertNoButton(try await scratch(revealed: true))
    }

    /// The reveal opens a review the player can cancel; until the server has it (`revealed`) the button sends it again.
    func testScratchCardKeepsItsButtonUntilTheRevealIsAccepted() async throws {
        var reviews = 0
        let all = try await scratch(revealed: false, review: { reviews += 1 }, then: { $0?.action() })
        XCTAssertEqual(reviews, 1)
        assertButton(all, id: "playkit.scratchCard.revealDirect", title: Text("playkit.review"), enabled: true)
        let again = try XCTUnwrap(all.last ?? nil)
        again.action()
        XCTAssertEqual(reviews, 2)
    }

    func testComparePublishesItsButton() async throws {
        func kit(_ receipt: String) async throws -> [NativeGameSubmit?] {
            let segment = merged(try wire(#"{"prompt":"p","left":{"items":[{"id":"a","text":"A"},{"id":"b","text":"B"}]},"right":{"items":[{"id":"c","text":"C"},{"id":"d","text":"D"}]},"maxAttempts":0,"attempts":0,"finished":false,"passed":false,"lastCorrect":false,"lastMarked":[]}"#), try wire(receipt))
            return try await published { NativeGameCompareKit(segment: segment, revision: "1", enabled: true, busy: false, currentRevision: { "1" },
                                                             onDirty: {}, requestReview: { _, _, _ in }, publish: $0) }
        }
        let title = Text("playkit.compare.submit")
        assertButton(try await kit("{}"), id: "playkit.submit.compare", title: title, enabled: false)
        assertButton(try await kit(#"{"attempts":1,"lastMarked":["a"]}"#), id: "playkit.submit.compare", title: title, enabled: true)
        assertNoButton(try await kit(#"{"attempts":1,"finished":true}"#))
        // A question that cannot be read has no button here: the kit shows its own reload instead.
        assertNoButton(try await kit(#"{"prompt":null}"#))
    }

    func testBarterWithoutGoalsPublishesItsButton() async throws {
        func kit(_ receipt: String) async throws -> [NativeGameSubmit?] {
            let segment = merged(try wire(#"{"items":[{"id":"a"},{"id":"b"}],"start":["a"],"offers":[{"id":"o","give":"a","get":"b"}]}"#), try wire(receipt))
            return try await published { NativeGameBarterKit(segment: segment, enabled: true, busy: false, onDirty: {},
                                                            requestReview: { _, _, _ in }, publish: $0) }
        }
        let title = Text("playkit.barter.submit")
        assertButton(try await kit("{}"), id: "playkit.submit.barter", title: title, enabled: false)
        let refused = try await kit(#"{"attempts":1,"passed":false,"lastOrder":["o"]}"#)
        assertButton(refused, id: "playkit.submit.barter", title: title, enabled: true)
        XCTAssertEqual(refused.first??.enabled, true, "the last judged plan is there from the first drawing")
        assertNoButton(try await kit(#"{"passed":true,"finished":true}"#))
    }

    func testMixerPublishesItsButton() async throws {
        func kit(_ receipt: String) async throws -> [NativeGameSubmit?] {
            let segment = merged(try wire(#"{"tracks":[{"id":"a"},{"id":"b","muted":true}]}"#), try wire(receipt))
            return try await published { NativeGameMixerKit(segment: segment, enabled: true, busy: false, mediaScope: UUID(), onDirty: {},
                                                           requestReview: { _, _, _ in }, publish: $0) }
        }
        let open = try await kit("{}"), refused = try await kit(#"{"attempts":1,"passed":false,"lastTrackId":"a"}"#)
        assertButton(open, id: "playkit.submit.mixer", title: Text("playkit.mixer.submit"), enabled: false)
        assertButton(refused, id: "playkit.submit.mixer", title: Text("playkit.mixer.submit"), enabled: true)
        XCTAssertEqual(refused.first??.enabled, true, "the last picked track is there from the first drawing")
        assertNoButton(try await kit(#"{"passed":true,"finished":true}"#))
    }

    func testAccusationWithOnlyASuspectIDCanBeSent() async throws {
        var accused: [String] = []
        func kit(_ accusation: String, then: ((NativeGameSubmit?) -> Void)? = nil) async throws -> [NativeGameSubmit?] {
            let projection = PlayKitAccusationProjection(accusation: try wire(accusation), qa: try wire(#"{"mode":"PICK"}"#), clues: [])
            return try await published({ NativeGameAccusationKit(projection: projection, approvedHosts: [], enabled: true, busy: false,
                                                                 accuse: { id, _ in accused.append(id) }, close: {}, publish: $0) }, then: then)
        }
        let all = try await kit(#"{"suspects":[{"id":"s"}]}"#, then: { $0?.action() })
        let first = try XCTUnwrap(all.first ?? nil), second = try XCTUnwrap(all.last ?? nil)
        XCTAssertEqual(first.identifier, "playkit.accusation.accuse"); XCTAssertTrue(first.enabled)
        XCTAssertEqual(second.identifier, "playkit.accusation.confirm"); XCTAssertTrue(second.enabled)
        XCTAssertEqual(accused, [], "the first tap only asks")
        second.action()
        XCTAssertEqual(accused, ["s"])
        let ending = try await kit(#"{"suspects":[{"id":"s"}],"result":{"verdict":"CORRECT"}}"#)
        XCTAssertEqual(ending.last??.identifier, "playkit.accusation.continue")
    }

    // MARK: Helpers

    private func assertButton(_ all: [NativeGameSubmit?], id: String, title: Text, enabled: Bool, line: UInt = #line) {
        XCTAssertEqual(all.last??.identifier, id, line: line)
        XCTAssertEqual(all.last??.title, title, line: line)
        XCTAssertEqual(all.last??.enabled, enabled, line: line)
    }
    /// Published, and what it published is "no button".
    private func assertNoButton(_ all: [NativeGameSubmit?], line: UInt = #line) {
        XCTAssertFalse(all.isEmpty, line: line)
        XCTAssertNil(all.last ?? nil, line: line)
    }
    private func scratch(revealed: Bool, review: @escaping () -> Void = {}, then: ((NativeGameSubmit?) -> Void)? = nil) async throws -> [NativeGameSubmit?] {
        try await published({ NativeGameScratchKit(segment: .object([:]), revealed: revealed, enabled: true, busy: false, approvedHosts: [],
                                                   requestReview: { _, _, _ in review() }, publish: $0) }, then: then)
    }
    /// Mounts the kit's rows in a list, as the shell does, and returns everything it published. `then` gets the last button.
    private func published<Kit: View>(_ kit: (@escaping (NativeGameSubmit?) -> Void) -> Kit,
                                      then: ((NativeGameSubmit?) -> Void)? = nil) async throws -> [NativeGameSubmit?] {
        var all: [NativeGameSubmit?] = []
        let view = kit { all.append($0) }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = UIHostingController(rootView: List { view })
        window.isHidden = false
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        if let then {
            then(all.last ?? nil)
            try await Task.sleep(for: .milliseconds(300))
        }
        window.isHidden = true
        window.rootViewController = nil
        return all
    }
    /// Mounts the whole page, taps the reload the kit shows and expects one read of the game, nothing else.
    private func assertReload(_ kind: PlayKitScreenKind, _ json: String, id: String, line: UInt = #line) async throws {
        let transport = PlayRecoveryRecordingTransport()
        let model = try await makeModel(kind, json, transport: transport)
        let screen = page(model, kind), sent = transport.requests.count
        XCTAssertNil(screen.nativeBottomAction, json, line: line)
        HostedAccessibilityRuntime.enable()
        let window = hostedSceneWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        defer { window.isHidden = true; window.rootViewController = nil }
        hostedMount(window, root: NavigationStack { screen })
        await hostedWait { find(id, in: window) != nil }
        let button = try XCTUnwrap(find(id, in: window), "\(kind.rawValue) \(json) \(hostedDiagnostics())", line: line)
        if let control = button as? UIControl { control.sendActions(for: .touchUpInside) }
        else { XCTAssertTrue(button.accessibilityActivate(), line: line) }
        await hostedWait { transport.requests.count > sent }
        XCTAssertEqual(transport.requests.dropFirst(sent).map { $0.url?.path }, ["/api/play/advanced/state"], json, line: line)
    }
    private func find(_ id: String, in window: UIWindow) -> NSObject? {
        var seen = Set<ObjectIdentifier>()
        return find(id, from: window, seen: &seen)
    }
    private func find(_ id: String, from node: NSObject, seen: inout Set<ObjectIdentifier>) -> NSObject? {
        guard seen.insert(ObjectIdentifier(node)).inserted, !hostedHiddenView(node) else { return nil }
        if (node as? UIAccessibilityIdentification)?.accessibilityIdentifier == id { return node }
        var children: [NSObject] = (node as? UIView)?.subviews ?? []
        children += (node.accessibilityElements ?? []).compactMap { $0 as? NSObject }
        let count = node.accessibilityElementCount()
        if count > 0, count < 1000 { children += (0..<count).compactMap { node.accessibilityElement(at: $0) as? NSObject } }
        for child in children { if let match = find(id, from: child, seen: &seen) { return match } }
        return nil
    }
    private func page(_ model: PlayAdvancedCoordinator, _ kind: PlayKitScreenKind, _ draft: Draft = Draft(), inline: Bool = false) -> PlayKitScreen {
        PlayKitScreen(model: model, kind: kind, presentation: inline ? .inline : .navigation, text: draft.text, selected: draft.selected,
                      answers: draft.answers, profileStep: draft.step, nativePlacement: draft.placement)
    }
    /// A running game whose only kit is `json`, answered by the recording transport (no network).
    private func makeModel(_ kind: PlayKitScreenKind, _ json: String, adding receipt: String = "{}",
                           transport given: PlayRecoveryRecordingTransport? = nil) async throws -> PlayAdvancedCoordinator {
        let segment = merged(try wire(json), try wire(receipt))
        let state: PlayWireValue = .object(["sessionId": .int(601), "activityId": .int(41), "topicId": .int(71), "nodeId": .int(701), "version": .int(2),
                                            "status": .string("RUNNING"), "playKit": .object([kind.rawValue: segment])])
        let transport = given ?? PlayRecoveryRecordingTransport()
        let reply = PlayRecoveryRecordingTransport.Response.reply(try JSONEncoder().encode(PlayWireValue.object(["code": .int(200), "data": state])), 200)
        transport.responses["/api/play/advanced/start"] = reply
        transport.responses["/api/play/advanced/state"] = reply
        let session = try PlayExperienceSession(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic")
        let model = PlayAdvancedCoordinator(activityID: 41, topicID: 71, nodeID: 701,
            service: PlayExperienceService(configuration: try APIConfiguration(baseURL: URL(string: "https://example.test")!), transport: transport,
                                           enabled: [.reads, .advanced]),
            currentSession: { session })
        await model.start()
        XCTAssertTrue(model.canInteract, kind.rawValue)
        return model
    }
    private func wire(_ json: String) throws -> PlayWireValue { try PlayExperienceSyntheticFixtures.wire(json) }
    private func merged(_ base: PlayWireValue, _ extra: PlayWireValue) -> PlayWireValue {
        .object((base.object ?? [:]).merging(extra.object ?? [:]) { _, new in new })
    }
}
