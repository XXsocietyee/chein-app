import XCTest
@testable import StoryLogic

final class SampleTests: XCTestCase {
    private func texts(_ block: StoryBlock) -> [String] {
        func answer(_ a: StoryAnswer) -> [String] {
            switch a {
            case .none, .image: []
            case .text(let t): [t]
            case .said(let all): all.flatMap { [$0.text, $0.after] }
            }
        }
        switch block.kind {
        case .text(let t), .rollEntry(let t): return [t]
        case .image(_, let alt, _): return [alt]
        case .roll: return []
        case .side(let s): return [s.name, s.gift] + s.lines + answer(s.answer)
        case .stop(let s):
            switch s.state {
            case .locked(let why): return [s.name, why]
            case .done(let a): return [s.name] + answer(a)
            default: return [s.name]
            }
        }
    }
    private func everyText(_ pet: StoryPet) -> [String] {
        let chapters = StorySample.moments.filter { $0.snapshot.pet == pet }.map(\.chapter)
        return chapters.flatMap { [$0.name] + $0.blocks.flatMap(texts) } + StorySample.endings(pet).flatMap { [$0.name] + $0.blocks.flatMap(texts) }
    }

    func testEveryBlockKindAndStopStateIsCovered() {
        var kinds = Set<String>(), states = Set<String>()
        for block in StorySample.everything().blocks {
            switch block.kind {
            case .text: kinds.insert("text")
            case .image(let url, _, _): kinds.insert(url == nil ? "image-none" : "image")
            case .stop(let stop):
                kinds.insert("stop")
                switch stop.state {
                case .locked: states.insert("locked")
                case .open: states.insert("open")
                case .arrived: states.insert("arrived")
                case .checking: states.insert("checking")
                case .done(.none): states.insert("done")
                case .done(.text): states.insert("text")
                case .done(.image): states.insert("image")
                case .done(.said): states.insert("said")
                }
            case .side(let side): kinds.insert(side.done ? "side-done" : "side")
            case .roll: kinds.insert("roll")
            case .rollEntry: kinds.insert("entry")
            }
        }
        XCTAssertEqual(kinds, ["text", "image", "image-none", "stop", "side", "side-done", "roll", "entry"])
        XCTAssertEqual(states, ["locked", "open", "arrived", "checking", "done", "text", "image", "said"])
    }

    func testBlockIDsAreUniqueAndStable() {
        for moment in StorySample.moments {
            let ids = moment.chapter.blocks.map(\.id)
            XCTAssertEqual(Set(ids).count, ids.count, moment.id)
        }
        XCTAssertEqual(Set(StorySample.moments.map(\.id)).count, StorySample.moments.count)
    }

    func testPetNameFollowsThePet() {
        XCTAssertEqual(StorySample.pets.map(\.pet), StoryPet.allCases)
        for pet in StoryPet.allCases {
            let all = everyText(pet)
            XCTAssertTrue(all.contains { $0.contains(pet.name) })
            for other in StoryPet.allCases where other != pet { XCTAssertFalse(all.contains { $0.contains(other.name) }, "\(pet) 里混进了 \(other)") }
        }
    }

    func testPetNeverChangesInsideARun() {
        for pet in StoryPet.allCases { for path in StorySample.Path.allCases { XCTAssertEqual(Set(StorySample.walk(path, pet: pet).map(\.snapshot.pet)), [pet]) } }
    }

    func testNoPlaceholderWords() {
        for text in everyText(.peng) + [StorySample.title, StorySample.subtitle] { XCTAssertFalse(text.contains("示例"), text) }
    }

    func testVitalsStayInRange() {
        for v in StorySample.moments.compactMap(\.snapshot.vitals) + [StorySample.fresh, StorySample.low, StorySample.golden] {
            XCTAssertTrue((1...StoryVitals.maxHP).contains(v.hp)); XCTAssertTrue((1...StoryVitals.maxStamina).contains(v.stamina))
            XCTAssertTrue((0...StoryVitals.maxLuck).contains(v.luck))
        }
        XCTAssertEqual(StorySample.golden.luck, StoryVitals.maxLuck)
        XCTAssertEqual(StorySample.fresh.hp + StorySample.fresh.stamina + StorySample.fresh.luck, StorySample.startWon.shown, "三项之和等于开局点数")
    }

    func testNoDiceRunHasNoDiceAnywhere() {
        for moment in StorySample.walk(.noDice) {
            XCTAssertNil(moment.snapshot.vitals); XCTAssertNil(moment.snapshot.start); XCTAssertNil(moment.snapshot.mid); XCTAssertNil(moment.snapshot.end)
            XCTAssertFalse(moment.chapter.blocks.contains { if case .roll = $0.kind { true } else if case .rollEntry = $0.kind { true } else { false } })
        }
        XCTAssertNil(StorySample.plainEnding().perfect)
    }

    func testEndingsAndLongest() {
        XCTAssertEqual(StorySample.endings().map(\.perfect), [true, false, true, false, nil])
        for said in [StorySample.said, StorySample.saidWait, StorySample.saidLongest, StorySample.saidShort, StorySample.sideSaid()] {
            XCTAssertEqual(said.lines?.joined(), said.text); XCTAssertTrue(said.dwell.allSatisfy { (0...9).contains($0) })
        }
        let longest = StorySample.longest().blocks.flatMap(texts).map(\.count).max() ?? 0
        XCTAssertGreaterThan(longest, 400)
    }
}
