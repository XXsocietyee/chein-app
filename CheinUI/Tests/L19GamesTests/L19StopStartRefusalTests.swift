import Testing
@testable import L19Games

@MainActor @Suite struct L19StopStartRefusalTests {
    @Test func aRefusedStartOffersAnotherWay() {
        for text in [L19LiveCopy.accuracyLow, L19LiveCopy.locationOff, L19LiveCopy.refusal(.tooFar(meters: 900), fallback: L19LiveCopy.rejected)] {
            #expect(L19LiveStopSheet.refusesStart(L19LiveNotice(text: text, failed: true)))
        }
    }

    @Test func aWaitingOrLostReplyIsNoRefusal() {
        #expect(!L19LiveStopSheet.refusesStart(L19LiveNotice(text: L19LiveCopy.pending, failed: true)))
        #expect(!L19LiveStopSheet.refusesStart(L19LiveNotice(text: L19Copy.networkBlip, failed: true)))
        #expect(!L19LiveStopSheet.refusesStart(L19LiveNotice(text: L19LiveCopy.confirmedArrived, failed: false)))
    }
}
