import Testing
@testable import CheinRoute

private final class StampGate: CheinCityStampGateData {
    var cityStampOpen: Bool
    init(_ open: Bool) { cityStampOpen = open }
}

private protocol OtherLaneData {}
private struct OtherLive: OtherLaneData {}

/// city-stamp (std-roam-1223): every way in asks the gate, so a player never writes and shoots before 暂未开放.
@MainActor
@Suite("city-stamp gate", .serialized)
struct CheinCityStampGateTests {
    init() { CheinData.reset() }

    @Test("Previews and unit tests (samples) keep the page open")
    func samples() {
        defer { CheinData.reset() }
        #expect(CheinCityStampGate.isOpen == CheinData.samplesAllowed)
    }

    @Test("A live session without the gate provider keeps every way in closed")
    func liveWithoutGate() {
        defer { CheinData.reset() }
        CheinData.register(OtherLaneData.self, OtherLive())
        #expect(CheinCityStampGate.isOpen == false)
    }

    @Test("The live provider's answer decides, and is read again each time")
    func liveAnswer() {
        defer { CheinData.reset() }
        let gate = StampGate(false)
        CheinData.register((any CheinCityStampGateData).self, gate)
        #expect(CheinCityStampGate.isOpen == false)
        gate.cityStampOpen = true
        #expect(CheinCityStampGate.isOpen)
    }
}
