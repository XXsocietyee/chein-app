import Foundation
import Testing
@testable import L21Collect

// sc-find / sc-item: each server answer to its state, no number without the answer, the tick off at every start,
// the code rule, one request id per attempt, delete asks first.

private actor L21ShopRecorder {
    var collects: [(proof: L21ShopProof, recordPlace: Bool, requestID: String)] = []
    var deletes: [String] = []
    func add(_ proof: L21ShopProof, _ record: Bool, _ id: String) { collects.append((proof, record, id)) }
    func delete(_ id: String) { deletes.append(id) }
}

private struct L21ShopFake: L21ShopSource {
    var item: L21ShopItem = L21ShopFake.sample()
    var answer: Result<L21ShopCollectAnswer, L21ShopFailure> = .success(L21ShopFake.yes)
    var deleteResult: Result<Void, L21ShopFailure> = .success(())
    var itemFailure: L21ShopFailure?
    var delay: UInt64 = 0
    let recorder = L21ShopRecorder()

    static let found = L21ShopFound(findID: "900", collectorNo: 23, foundAt: Date(timeIntervalSince1970: 1_766_043_720), locationRecorded: false)
    static let yes = L21ShopCollectAnswer(already: false, found: found)

    static func sample(availability: L21ShopAvailability = .available, found: L21ShopFound? = nil, locked: Bool = false) -> L21ShopItem {
        L21ShopItem(id: "42", availability: availability, locked: locked, name: locked ? nil : "河畔铜壶", story: locked ? nil : "每天第一壶都用它。",
                    hint: locked ? "晚上 8 点以后" : nil, shopName: "河畔咖啡", address: "静安区南苏州路 1247 号",
                    modelFile: URL(fileURLWithPath: "/tmp/kettle.usdz"), found: found)
    }

    func item(id: String) async throws -> L21ShopItem {
        if let itemFailure { throw itemFailure }
        return item
    }

    func collect(id: String, proof: L21ShopProof, recordPlace: Bool, requestID: String) async throws -> L21ShopCollectAnswer {
        await recorder.add(proof, recordPlace, requestID)
        if delay > 0 { try? await Task.sleep(nanoseconds: delay) }
        return try answer.get()
    }

    func deleteFind(findID: String) async throws {
        await recorder.delete(findID)
        try deleteResult.get()
    }
}

private let goodFix = L21ShopFix.fix(latitude: 31.2421, longitude: 121.4605, accuracy: 15)

@MainActor private func placedFlow(_ source: L21ShopFake) async -> L21ShopFlow {
    let flow = L21ShopFlow(itemID: "42", source: source)
    await flow.load(arSupported: true)
    flow.placedOnTable()
    return flow
}

// MARK: answers to states

@MainActor @Test func aYesShowsTheNumberFromTheAnswer() async {
    let flow = await placedFlow(L21ShopFake())
    #expect(flow.phase == .placed)
    await flow.take(with: goodFix)
    #expect(flow.phase == .found(L21ShopFake.found))
    if case let .found(found) = flow.phase { #expect(found.collectorNo == 23) }
}

@MainActor @Test func noNumberWithoutTheAnswer() async {
    for failure in [L21ShopFailure.notAtShop, .locationUnknown, .offline, .unknownResult, .server, .notOpen, .signedOut, .notAvailable(.ended)] {
        var source = L21ShopFake()
        source.answer = .failure(failure)
        let flow = await placedFlow(source)
        await flow.take(with: goodFix)
        if case .found = flow.phase { Issue.record("found without a yes: \(failure)") }
    }
}

@MainActor @Test func placingInARIsNeverAProof() async {
    let source = L21ShopFake()
    let flow = await placedFlow(source)
    await flow.take(with: .unavailable)
    #expect(flow.phase == .code(.noLocation))
    #expect(await source.recorder.collects.isEmpty)
    await flow.take(with: .fix(latitude: 31.2, longitude: 121.4, accuracy: 260))
    #expect(await source.recorder.collects.isEmpty)
}

@MainActor @Test func eachFailureHasItsState() {
    let code = L21ShopProof.code("AB3C9D")
    let place = L21ShopProof.position(latitude: 31.2, longitude: 121.4, accuracy: 10)
    #expect(L21ShopFlow.phase(for: .notAtShop, proof: code) == .code(.wrong))
    #expect(L21ShopFlow.phase(for: .notAtShop, proof: place) == .notHere)
    #expect(L21ShopFlow.phase(for: .locationUnknown, proof: place) == .code(.noLocation))
    #expect(L21ShopFlow.phase(for: .notAvailable(.ended), proof: place) == .ended)
    #expect(L21ShopFlow.phase(for: .notAvailable(.hiddenNotNow), proof: place) == .notNow)
    #expect(L21ShopFlow.phase(for: .notAvailable(.notStarted), proof: place) == .notNow)
    #expect(L21ShopFlow.phase(for: .notAvailable(.notFindable), proof: place) == .notHere)
    #expect(L21ShopFlow.phase(for: .notOpen, proof: nil) == .notOpen)
    #expect(L21ShopFlow.phase(for: .signedOut, proof: nil) == .signedOut)
    #expect(L21ShopFlow.phase(for: .offline, proof: place) == .offline)
    #expect(L21ShopFlow.phase(for: .unknownResult, proof: place) == .noAnswer)
    #expect(L21ShopFlow.phase(for: .rateLimited, proof: place) == .noAnswer)
    #expect(L21ShopFlow.phase(for: .server, proof: place) == .noAnswer)
    #expect(L21ShopFlow.phase(for: .notFound, proof: place) == .gone)
}

@Test func errorCodesOfTheEnvelope() {
    #expect(L21ShopFailure(code: 404, errorCode: "COLLECTIBLE_DISABLED") == .notOpen)
    #expect(L21ShopFailure(code: 401, errorCode: "COLLECTIBLE_LOGIN_REQUIRED") == .signedOut)
    #expect(L21ShopFailure(code: 403, errorCode: "COLLECTIBLE_NOT_AT_SHOP") == .notAtShop)
    #expect(L21ShopFailure(code: 422, errorCode: "COLLECTIBLE_LOCATION_UNKNOWN") == .locationUnknown)
    #expect(L21ShopFailure(code: 409, errorCode: "COLLECTIBLE_NOT_AVAILABLE", availability: "ENDED") == .notAvailable(.ended))
    #expect(L21ShopFailure(code: 404, errorCode: "COLLECTIBLE_NOT_FOUND") == .notFound)
    #expect(L21ShopFailure(code: 500, errorCode: nil) == .server)
}

@MainActor @Test func firstPhaseFollowsTheItem() {
    #expect(L21ShopFlow.firstPhase(for: L21ShopFake.sample(), arSupported: true) == .seeking(lowLight: false))
    #expect(L21ShopFlow.firstPhase(for: L21ShopFake.sample(), arSupported: false) == .stand(noAR: true))
    #expect(L21ShopFlow.firstPhase(for: L21ShopFake.sample(availability: .ended), arSupported: true) == .ended)
    #expect(L21ShopFlow.firstPhase(for: L21ShopFake.sample(availability: .hiddenNotNow, locked: true), arSupported: true) == .notNow)
    let found = L21ShopFake.sample(found: L21ShopFake.found)
    #expect(L21ShopFlow.firstPhase(for: found, arSupported: true) == .found(L21ShopFake.found))
    #expect(L21ShopFlow.itemPhase(for: found) == .found(L21ShopFake.found))
    #expect(L21ShopFlow.itemPhase(for: L21ShopFake.sample()) == .notHere)
}

@MainActor @Test func switchOffShowsNotOpenOnce() async {
    let flow = L21ShopFlow(itemID: "42", source: L21ShopClosedSource())
    await flow.load(arSupported: true)
    #expect(flow.phase == .notOpen)
    #expect(flow.item == nil)
}

// 没有网络 only when the request did not leave the phone (review point 2).
@MainActor @Test func noNetworkOnlyForOffline() async {
    for (failure, expected) in [(L21ShopFailure.offline, L21ShopPhase.offline), (.server, .noAnswer), (.rateLimited, .noAnswer),
                                (.unknownResult, .noAnswer), (.notFound, .gone)] {
        var source = L21ShopFake()
        source.answer = .failure(failure)
        let flow = await placedFlow(source)
        await flow.take(with: goodFix)
        #expect(flow.phase == expected)
    }
    var missing = L21ShopFake()
    missing.itemFailure = .notFound
    let flow = L21ShopFlow(itemID: "42", source: missing)
    await flow.load(arSupported: true)
    #expect(flow.phase == .gone)
}

// A late no to the camera changes only the camera pages (review point 6).
@MainActor @Test func aLateCameraNoOnlyStopsTheCamera() async {
    let seeking = L21ShopFlow(itemID: "42", source: L21ShopFake())
    await seeking.load(arSupported: true)
    #expect(seeking.phase == .seeking(lowLight: false))
    seeking.cameraRefused()
    #expect(seeking.phase == .noCamera)

    let placed = await placedFlow(L21ShopFake())
    placed.cameraRefused()
    #expect(placed.phase == .noCamera)

    let coding = await placedFlow(L21ShopFake())
    coding.openCode()
    coding.code = "AB3"
    coding.cameraRefused()
    #expect(coding.phase == .code(.asked))
    #expect(coding.code == "AB3")

    let taken = await placedFlow(L21ShopFake())
    await taken.take(with: goodFix)
    taken.cameraRefused()
    #expect(taken.phase == .found(L21ShopFake.found))
}

// A live page without an id never asks for a sample item (review point 8).
@Test func noSampleIDOnALivePage() {
    #expect(L21ShopScreens.itemID(nil, state: "normal", page: .item, sample: false) == nil)
    #expect(L21ShopScreens.itemID("", state: "placed", page: .find, sample: false) == nil)
    #expect(L21ShopScreens.itemID("42", state: "placed", page: .find, sample: false) == "42")
    #expect(L21ShopScreens.itemID(nil, state: "ended", page: .find, sample: true) == "c2")
}

// After an account change nothing of the old account stays (review: account change).
@MainActor @Test func anAccountChangeForgetsTheOldFind() async {
    let source = L21ShopFake(item: L21ShopFake.sample(found: L21ShopFake.found))
    let flow = L21ShopFlow(itemID: "42", source: source)
    flow.remember(account: "a")
    await flow.loadItem()
    flow.recordPlace = true
    #expect(flow.phase == .found(L21ShopFake.found))
    flow.restart(for: "b")
    #expect(flow.account == "b")
    #expect(flow.item == nil)
    #expect(flow.phase == .loading)
    #expect(flow.recordPlace == false)
    #expect(flow.code.isEmpty)
}

@MainActor @Test func anAnswerForTheOldAccountIsDropped() async {
    var source = L21ShopFake()
    source.delay = 50_000_000
    let flow = await placedFlow(source)
    async let taking: Void = flow.take(with: goodFix)
    try? await Task.sleep(nanoseconds: 10_000_000)
    flow.restart(for: "b")
    await taking
    #expect(flow.phase == .loading)
}

// While hidden the server sends no shop: the title is the hint, 藏在<district> or 未发现, and there is no 去这家店.
@Test func aHiddenObjectNeverHasAnEmptyTitle() {
    var item = L21ShopItem(id: "9", availability: .hiddenNotNow, locked: true, name: nil, story: nil, hint: nil,
                           shopName: nil, address: nil, districtName: "静安")
    #expect(item.hiddenTitle(english: false) == "藏在静安")
    #expect(item.hiddenTitle(english: true) == "Hidden in 静安")
    #expect(!item.canGo)
    item.districtName = nil
    #expect(item.hiddenTitle(english: false) == "未发现")
    #expect(item.hiddenTitle(english: true) == "Undiscovered")
    let hinted = L21ShopItem(id: "9", availability: .hiddenNotNow, locked: true, name: nil, story: nil, hint: "晚上 8 点以后",
                             shopName: nil, address: nil)
    #expect(hinted.hiddenTitle(english: false) == "晚上 8 点以后")
    #expect(L21ShopFake.sample().canGo)
}

// A request of the old account never unlocks the page of the new one.
@MainActor @Test func anOldRequestDoesNotUnlockTheNewAccount() async {
    var source = L21ShopFake()
    source.delay = 100_000_000
    let flow = await placedFlow(source)
    async let old: Void = flow.take(with: goodFix)
    try? await Task.sleep(nanoseconds: 20_000_000)
    flow.restart(for: "b")
    await flow.load(arSupported: true)
    flow.placedOnTable()
    async let new: Void = flow.take(with: goodFix)
    try? await Task.sleep(nanoseconds: 20_000_000)
    await old
    #expect(flow.busy)
    await new
    #expect(!flow.busy)
}

// MARK: the tick

@MainActor @Test func theTickIsOffAtEveryStart() async {
    let first = await placedFlow(L21ShopFake())
    #expect(first.recordPlace == false)
    first.recordPlace = true
    let second = await placedFlow(L21ShopFake())
    #expect(second.recordPlace == false)
}

@MainActor @Test func theTickGoesOnlyWithAPosition() async {
    let source = L21ShopFake()
    let flow = await placedFlow(source)
    flow.recordPlace = true
    await flow.take(with: goodFix)
    var calls = await source.recorder.collects
    #expect(calls.last?.recordPlace == true)

    let other = L21ShopFake()
    let coded = await placedFlow(other)
    coded.recordPlace = true
    coded.openCode()
    coded.code = "AB3C9D"
    await coded.takeWithCode()
    calls = await other.recorder.collects
    #expect(calls.last?.recordPlace == false)
}

@MainActor @Test func withoutTheTickItCanStillBeTaken() async {
    let source = L21ShopFake()
    let flow = await placedFlow(source)
    await flow.take(with: goodFix)
    #expect(await source.recorder.collects.last?.recordPlace == false)
    #expect(flow.phase == .found(L21ShopFake.found))
}

// MARK: the code

@Test func codeRule() {
    #expect(L21ShopCode.normalize("ab3-c9 d") == "AB3C9D")
    #expect(L21ShopCode.normalize(" AB 3C 9D 77") == "AB3C9D")
    #expect(L21ShopCode.normalize("O0I1ab") == "AB")
    #expect(L21ShopCode.isComplete("AB3C9D"))
    #expect(!L21ShopCode.isComplete("AB3C9"))
    #expect(!L21ShopCode.isComplete("AB3C9O"))
}

@MainActor @Test func theCodeFieldKeepsOnlyTheRule() async {
    let flow = await placedFlow(L21ShopFake())
    flow.openCode()
    flow.code = "ab-3c 9d"
    #expect(flow.code == "AB3C9D")
    #expect(flow.codeReady)
    #expect(flow.codeLight == 1)
    flow.code = "AB3"
    #expect(!flow.codeReady)
    #expect(flow.codeLight == 0.5)
}

@MainActor @Test func aWrongCodeWaitsForAChange() async {
    var source = L21ShopFake()
    source.answer = .failure(.notAtShop)
    let flow = await placedFlow(source)
    flow.openCode()
    flow.code = "AB3C9E"
    await flow.takeWithCode()
    #expect(flow.phase == .code(.wrong))
    #expect(!flow.codeReady)
    flow.code = "AB3C9D"
    #expect(flow.phase == .code(.asked))
    #expect(flow.codeReady)
}

@MainActor @Test func theCodePageSaysWhyOnlyAfterAPosition() async {
    let menu = await placedFlow(L21ShopFake())
    menu.openCode()
    #expect(menu.phase == .code(.asked))

    let refused = await placedFlow(L21ShopFake())
    await refused.take(with: .denied)
    #expect(refused.phase == .code(.noLocation))

    var unknown = L21ShopFake()
    unknown.answer = .failure(.locationUnknown)
    let blurred = await placedFlow(unknown)
    await blurred.take(with: goodFix)
    #expect(blurred.phase == .code(.noLocation))
    #expect(blurred.phase.stateID == "no-location")
}

@MainActor @Test func notAtShopWithAPositionIsNotHere() async {
    var source = L21ShopFake()
    source.answer = .failure(.notAtShop)
    let flow = await placedFlow(source)
    await flow.take(with: goodFix)
    #expect(flow.phase == .notHere)
}

// MARK: request ids

@Test func oneRequestIDPerAttempt() {
    var attempt = L21ShopAttempt()
    var n = 0
    let make = { () -> String in n += 1; return "r\(n)" }
    let proof = L21ShopProof.code("AB3C9D")
    let first = attempt.begin(proof, makeID: make)
    attempt.finish(unknown: true)
    #expect(attempt.begin(proof, makeID: make) == first) // unknown result: retry keeps the id
    attempt.finish(unknown: false)
    #expect(attempt.begin(proof, makeID: make) != first) // a definite answer ends the attempt
    attempt.finish(unknown: true)
    #expect(attempt.begin(.code("AB3C9E"), makeID: make) != first) // another proof is another attempt
}

@MainActor @Test func retryAfterAnUnknownResultKeepsTheID() async {
    var source = L21ShopFake()
    source.answer = .failure(.unknownResult)
    let flow = await placedFlow(source)
    await flow.take(with: goodFix)
    #expect(flow.phase == .noAnswer)
    await flow.retryNow(arSupported: true)
    let calls = await source.recorder.collects
    #expect(calls.count == 2)
    #expect(calls[0].requestID == calls[1].requestID)
}

// After every failure but an unknown result, 重试 reads a new position and starts a new attempt (review point 3).
@MainActor @Test func retryAfterOfflineReadsANewPosition() async {
    let later = L21ShopFix.fix(latitude: 31.25, longitude: 121.47, accuracy: 8)
    for failure in [L21ShopFailure.offline, .server, .rateLimited] {
        var source = L21ShopFake()
        source.answer = .failure(failure)
        let flow = await placedFlow(source)
        await flow.take(with: goodFix)
        await flow.retryNow(arSupported: true, position: { later })
        let calls = await source.recorder.collects
        #expect(calls.count == 2)
        #expect(calls[1].proof == later.proof)
        #expect(calls[0].requestID != calls[1].requestID)
    }
}

@MainActor @Test func retryWithoutAUsablePositionOffersTheCode() async {
    var source = L21ShopFake()
    source.answer = .failure(.offline)
    let flow = await placedFlow(source)
    await flow.take(with: goodFix)
    await flow.retryNow(arSupported: true, position: { .denied })
    #expect(await source.recorder.collects.count == 1)
    #expect(flow.phase == .code(.noLocation))
}

@MainActor @Test func retryAfterAnUnknownResultNeverReadsAPosition() async {
    var source = L21ShopFake()
    source.answer = .failure(.unknownResult)
    let flow = await placedFlow(source)
    await flow.take(with: goodFix)
    var asked = false
    await flow.retryNow(arSupported: true, position: { asked = true; return .unavailable })
    #expect(!asked)
    let calls = await source.recorder.collects
    #expect(calls[1].proof == goodFix.proof)
}

// Two taps on 重试 send one request (review point 4).
@MainActor @Test func twoTapsOnRetrySendOneRequest() async {
    var source = L21ShopFake()
    source.answer = .failure(.unknownResult)
    source.delay = 50_000_000
    let flow = await placedFlow(source)
    await flow.take(with: goodFix)
    let before = await source.recorder.collects.count
    async let first: Void = flow.retryNow(arSupported: true)
    async let second: Void = flow.retryNow(arSupported: true)
    _ = await (first, second)
    let after = await source.recorder.collects.count
    #expect(after - before == 1)
}

@MainActor @Test func twoTapsOnTakeSendOneRequest() async {
    var source = L21ShopFake()
    source.delay = 50_000_000
    let flow = await placedFlow(source)
    async let first: Void = flow.take(with: goodFix)
    async let second: Void = flow.take(with: goodFix)
    _ = await (first, second)
    #expect(await source.recorder.collects.count == 1)
}

// MARK: delete

@MainActor @Test func deleteAsksFirst() async {
    let source = L21ShopFake(item: L21ShopFake.sample(found: L21ShopFake.found))
    let flow = L21ShopFlow(itemID: "42", source: source)
    await flow.loadItem()
    #expect(flow.phase == .found(L21ShopFake.found))
    flow.askDelete()
    #expect(flow.confirmingDelete)
    #expect(await source.recorder.deletes.isEmpty)
    await flow.deleteNow()
    #expect(await source.recorder.deletes == ["900"])
    #expect(flow.phase == .notHere)
    #expect(flow.item?.found == nil)
}

@MainActor @Test func aFailedDeleteKeepsTheRecord() async {
    var source = L21ShopFake(item: L21ShopFake.sample(found: L21ShopFake.found))
    source.deleteResult = .failure(.server)
    let flow = L21ShopFlow(itemID: "42", source: source)
    await flow.loadItem()
    flow.askDelete()
    await flow.deleteNow()
    #expect(flow.phase == .found(L21ShopFake.found))
    #expect(flow.deleteFailed)
}

// MARK: review ids

@MainActor @Test func everyStateIDOfThePagesHasAPhase() {
    let item = L21ShopFake.sample(found: L21ShopFake.found)
    let ids = L21Collect.pages.first { $0.id == "sc-find" }?.states ?? []
    for id in ["code", "wrong-code", "no-location", "too-dark", "no-camera", "no-ar", "offline", "not-open", "loading"] { #expect(ids.contains(id)) }
    #expect(L21ShopFlow.reviewPhase("too-dark", item: item).stateID == "too-dark")
    #expect(L21ShopFlow.reviewPhase("no-ar", item: item).stateID == "no-ar")
    #expect(L21ShopFlow.reviewPhase("wrong-code", item: item).stateID == "wrong-code")
    #expect(L21ShopFlow.reviewPhase("collected", item: item).stateID == "collected")
}
