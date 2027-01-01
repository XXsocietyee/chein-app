import SRCore
@testable import SRPetPick
import XCTest

/// 和小程序 `tests/unit/pet-choice.test.js` 一条对一条。
@MainActor final class PetChoiceTests: XCTestCase {
    @MainActor final class Phone: PetChoiceBox {
        var kept: [String: PetPick] = [:], id: String?, online = true
        var server: [String: Pet] = [:], posts: [Pet] = []
        var gate: CheckedContinuation<Void, Never>?, hold = false
        lazy var pets = PetChoice(box: self, member: { [unowned self] in id }) { [unowned self] pet in
            let me = id
            posts.append(pet)
            if hold { await withCheckedContinuation { self.gate = $0 } }
            if !online { throw URLError(.notConnectedToInternet) }
            if let me { server[me] = pet }
        }
        func read(_ who: String) -> PetPick? { kept[who] }
        func write(_ pick: PetPick?, _ who: String) { kept[who] = pick }
    }
    func wait(_ phone: Phone, _ done: () -> Bool) async { for _ in 0..<200 where !done() { await Task.yield() } }

    func testNeverChosenIsPeng() { XCTAssertEqual(Phone().pets.current, .peng) }

    func testChosenWorksAtOnceAndReachesTheAccount() async {
        let p = Phone(); p.id = "7"
        let saved = await p.pets.choose(.mashu)
        XCTAssertTrue(saved); XCTAssertEqual(p.server["7"], .mashu)
        XCTAssertEqual(p.kept["7"], PetPick(.mashu, pending: false))
    }
    func test1UnsentLocalBeatsTheAccountAndIsSentAgain() async {
        let p = Phone(); p.id = "7"; p.online = false
        let saved = await p.pets.choose(.gudu)
        XCTAssertFalse(saved); XCTAssertEqual(p.pets.current, .gudu)
        p.online = true
        XCTAssertEqual(p.pets.sync(server: "mian"), .gudu)
        await wait(p) { p.server["7"] == .gudu }
        XCTAssertEqual(p.server["7"], .gudu)
    }
    func test2AccountBeatsOldLocal() async {
        let p = Phone(); p.id = "7"
        await p.pets.choose(.gudu)
        XCTAssertEqual(p.pets.sync(server: "mian"), .mian)
        await wait(p) { false }
        XCTAssertEqual(p.posts, [.gudu])
    }
    func test3GuestChoiceMovesOnceAndOnlyIfAccountHasNone() async {
        let p = Phone()
        let saved = await p.pets.choose(.douya)
        XCTAssertFalse(saved); XCTAssertEqual(p.posts, [])
        p.id = "7"
        XCTAssertEqual(p.pets.current, .douya)
        XCTAssertEqual(p.pets.sync(server: nil), .douya)
        await wait(p) { p.server["7"] == .douya }
        XCTAssertEqual(p.server["7"], .douya)
        p.id = "8"
        XCTAssertEqual(p.pets.sync(server: nil), .peng)
    }
    func testGuestChoiceDoesNotOverwriteTheAccount() async {
        let p = Phone()
        await p.pets.choose(.douya)
        p.id = "7"
        XCTAssertEqual(p.pets.sync(server: "mian"), .mian)
        await wait(p) { false }
        XCTAssertEqual(p.posts, [])
    }
    func test4NothingAnywhereOrUnknownIsPeng() {
        let p = Phone(); p.id = "7"
        XCTAssertEqual(p.pets.sync(server: nil), .peng)
        XCTAssertEqual(p.pets.sync(server: "citou"), .peng)
    }
    func testAccountsDoNotMix() async {
        let p = Phone(); p.id = "7"
        await p.pets.choose(.gudu)
        p.id = "8"; XCTAssertEqual(p.pets.current, .peng)
        p.id = "7"; XCTAssertEqual(p.pets.current, .gudu)
    }
    func testLastTapWinsAndArrivesLast() async {
        let p = Phone(); p.id = "7"; p.hold = true
        let first = Task { await p.pets.choose(.douya) }
        await wait(p) { p.gate != nil }
        let second = Task { await p.pets.choose(.gudu) }, third = Task { await p.pets.choose(.mian) }
        await wait(p) { p.pets.current == .mian }
        p.hold = false; p.gate?.resume()
        _ = await (first.value, second.value, third.value)
        XCTAssertEqual(p.posts, [.douya, .mian]); XCTAssertEqual(p.server["7"], .mian); XCTAssertEqual(p.pets.current, .mian)
    }
    func testOldProfileIsIgnoredIfChosenMeanwhile() async {
        let p = Phone(); p.id = "7"
        let since = p.pets.mark()
        await p.pets.choose(.mian)
        XCTAssertEqual(p.pets.sync(server: "gudu", since: since), .mian)
    }
    func testNeverSendsOneAccountsChoiceAsAnother() async {
        let p = Phone(); p.id = "7"; p.online = false
        await p.pets.choose(.gudu)
        p.online = true; p.id = "8"
        p.pets.sync(server: nil)
        await wait(p) { false }
        XCTAssertNil(p.server["8"]); XCTAssertEqual(p.kept["7"]?.pending, true)
    }

    func testDefaultsKeepAndDrop() {
        let name = "pet-choice-test", store = UserDefaults(suiteName: name)!
        defer { store.removePersistentDomain(forName: name) }
        let box = PetChoiceDefaults(store)
        box.write(PetPick(.mian, pending: true), "7")
        XCTAssertEqual(box.read("7"), PetPick(.mian, pending: true)); XCTAssertNil(box.read("8"))
        box.write(nil, "7"); XCTAssertNil(box.read("7"))
    }

    func testRowIsSymmetricWithTheBiggestInTheMiddle() {
        for at in 0..<PetRow.count {
            let row = (0..<PetRow.count).map { PetRow.place($0, pos: Double(at)) }.sorted { $0.x < $1.x }
            XCTAssertEqual(row[2], .init(x: 0, scale: 1, opacity: 1, front: 0))
            XCTAssertEqual(row[0].x, -272, accuracy: 0.001); XCTAssertEqual(row[4].x, 272, accuracy: 0.001)
            XCTAssertTrue(row.allSatisfy { $0.opacity == 1 })
        }
    }
    func testRowGoesRoundTheShortWay() {
        XCTAssertEqual(PetRow.target(4, from: 0), -1); XCTAssertEqual(PetRow.target(0, from: 4), 5)
        XCTAssertEqual(PetRow.index(-1), 4); XCTAssertEqual(PetRow.index(7), 2)
    }
}
