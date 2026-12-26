import CoreGraphics
import Testing
@testable import L06Messages

/// Batch 31: a chat opens with its newest message whole (`L06ChatFoot`).
struct ChatFootTests {
    private let list = L06ChatFoot.Rows(first: "a", count: 6)

    private func foot() -> L06ChatFoot {
        let foot = L06ChatFoot()
        foot.viewport = 600
        return foot
    }

    @Test func rowsTallerThanEstimatedScrollToTheEnd() {
        let foot = foot()
        #expect(!foot.laidOut(height: 600, bottom: 600, list: list))
        #expect(foot.laidOut(height: 640, bottom: 640, list: list))
    }

    @Test func messagesAfterTheFirstLayoutScrollToTheEnd() {
        let foot = foot()
        #expect(!foot.laidOut(height: 600, bottom: 600, list: .init()))
        #expect(foot.laidOut(height: 900, bottom: 900, list: list))
        // On the way down, a row grows.
        #expect(!foot.laidOut(height: 900, bottom: 750, list: list))
        #expect(foot.laidOut(height: 940, bottom: 790, list: list))
    }

    @Test func aReaderOfOlderMessagesStays() {
        let foot = foot()
        _ = foot.laidOut(height: 900, bottom: 600, list: list)
        _ = foot.laidOut(height: 900, bottom: 700, list: list)
        #expect(!foot.laidOut(height: 1000, bottom: 800, list: list))
        // Back at the end, growth is followed again.
        _ = foot.laidOut(height: 1000, bottom: 600, list: list)
        #expect(foot.laidOut(height: 1050, bottom: 650, list: list))
    }

    @Test func scrollingUpWhileARowGrowsStays() {
        let foot = foot()
        _ = foot.laidOut(height: 900, bottom: 600, list: list)
        #expect(!foot.laidOut(height: 940, bottom: 800, list: list))
        #expect(!foot.laidOut(height: 980, bottom: 840, list: list))
    }

    @Test func anOffsetFirstLayoutStillOpensAtTheEnd() {
        let foot = foot()
        _ = foot.laidOut(height: 600, bottom: 650, list: list)
        #expect(foot.laidOut(height: 640, bottom: 690, list: list))
    }

    @Test func anOlderPageKeepsTheRowBeingRead() {
        let foot = foot()
        _ = foot.laidOut(height: 700, bottom: 600, list: list)
        let longer = L06ChatFoot.Rows(first: "z", count: 26)
        #expect(!foot.laidOut(height: 2600, bottom: 2500, list: longer))
        #expect(!foot.laidOut(height: 2650, bottom: 2550, list: longer))
    }

    @Test func aNewMessageIsLeftToItsOwnScroll() {
        let foot = foot()
        _ = foot.laidOut(height: 700, bottom: 600, list: list)
        #expect(!foot.laidOut(height: 750, bottom: 650, list: .init(first: "a", count: 7)))
    }
}

/// QA-566: a chat without messages opens at the top; a real chat with messages at its newest one.
struct ChatOpensAtEndTests {
    @Test func anEmptyLiveRoomOpensAtTheTop() {
        #expect(!L06ChatView.opensAtEnd(system: false, live: true, phase: "normal", empty: true))
        #expect(!L06ChatView.opensAtEnd(system: true, live: true, phase: "normal", empty: true))
    }

    @Test func aChatWithMessagesOpensAtTheNewest() {
        #expect(L06ChatView.opensAtEnd(system: false, live: true, phase: "normal", empty: false))
        #expect(L06ChatView.opensAtEnd(system: true, live: true, phase: "normal", empty: false))
    }

    @Test func theSampleRulesStay() {
        #expect(!L06ChatView.opensAtEnd(system: true, live: false, phase: "normal", empty: false))
        #expect(!L06ChatView.opensAtEnd(system: false, live: false, phase: "empty", empty: false))
    }

    // u3-allin13 chat: an older page holds the first row only when it put rows in front of it.
    @Test func olderRowsInFrontUseTheHeldRow() {
        #expect(L06ChatView.olderRowsArrived(first: "m-10", held: "m-20"))
    }

    @Test func aNewerRowDuringTheOlderReadKeepsTheHold() {
        // A newer message arrived while the older page loaded: the first row is still the held one.
        #expect(!L06ChatView.olderRowsArrived(first: "m-20", held: "m-20"))
    }

    @Test func noOlderRowsFreeLoadEarlier() {
        // Nothing came in front (no older page, a failure): the hold is cleared, 加载更早消息 works again.
        #expect(!L06ChatView.olderRowsArrived(first: nil, held: nil))
        #expect(L06ChatView.olderRowsArrived(first: "m-1", held: nil))
    }
}
