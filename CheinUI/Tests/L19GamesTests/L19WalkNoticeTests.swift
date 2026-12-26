import Foundation
import Testing
import CheinDesign
@testable import L19Games

@Suite @MainActor
struct L19WalkNoticeTests {
    private let start = Date(timeIntervalSince1970: 1_000)

    private func stop(_ id: Int, _ meters: Double) -> L19WalkStop { L19WalkStop(id: id, name: "S\(id)", meters: meters) }

    @Test func theNearestStopIsAnnouncedOnceInARun() {
        var memory = L19WalkMemory()
        #expect(memory.next(run: "a", stops: [stop(1, 51), stop(2, .nan)], radius: 50, now: start) == nil)
        #expect(memory.next(run: "a", stops: [stop(1, 40), stop(2, 20)], radius: 50, now: start)?.id == 2)
        #expect(memory.next(run: "a", stops: [stop(1, 40), stop(2, 20)], radius: 50, now: start.addingTimeInterval(59)) == nil)
        #expect(memory.next(run: "a", stops: [stop(1, 40), stop(2, 20)], radius: 50, now: start.addingTimeInterval(60))?.id == 1)
        #expect(memory.next(run: "a", stops: [stop(1, 40), stop(2, 20)], radius: 50, now: start.addingTimeInterval(600)) == nil)
    }

    @Test func anotherRunStartsWithNothingAnnounced() {
        var memory = L19WalkMemory()
        #expect(memory.next(run: "a", stops: [stop(1, 10)], radius: 50, now: start)?.id == 1)
        #expect(memory.next(run: "b", stops: [stop(1, 10)], radius: 50, now: start)?.id == 1)
    }

    @Test func theLinesAreShortAndNeverEmpty() {
        let named = L19WalkLine.near(stop(3, 10)).text
        #expect(named.zh == "快到「S3」了")
        #expect(named.en == "S3 is close by")
        let unnamed = L19WalkLine.near(L19WalkStop(id: 4, name: " ", meters: 10)).text
        #expect(unnamed.zh == "快到下一站了")
        #expect(L19WalkLine.egg("  \n") == nil)
        #expect(L19WalkLine.egg(String(repeating: "a", count: 200))?.text.en.count == L19WalkLine.longest + 1)
    }

    @Test func oneLineWaitsAtATime() {
        let board = L19WalkBoard()
        board.post(.near(stop(1, 10)))
        board.post(.near(stop(2, 10)))
        #expect(board.line?.stopID == 1)
        board.clear()
        #expect(board.line == nil)
    }
}
