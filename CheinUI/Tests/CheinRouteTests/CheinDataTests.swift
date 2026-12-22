import Testing
@testable import CheinRoute

/// T2 (wave-1224): CheinData provider registry and the live / sample / unavailable resolution.
/// The registry is process-global, so the suite is serialized and resets around every test.
private protocol T2LaneData { func value() -> Int }
private struct T2Live: T2LaneData { let n: Int; func value() -> Int { n } }
private protocol T2OtherLaneData {}

@MainActor
@Suite("CheinData registry", .serialized)
struct CheinDataTests {
    init() { CheinData.reset() }

    @Test("Nothing registered: not live, debug builds fall back to samples")
    func empty() {
        defer { CheinData.reset() }
        #expect(!CheinData.isLive)
        #expect(!CheinData.liveFlag)
        #expect(CheinData.resolve(T2LaneData.self) == nil)
        #if DEBUG
        #expect(CheinData.samplesAllowed)
        guard case .sample = CheinData.source(T2LaneData.self, page: "L13.orders") else { Issue.record("expected .sample"); return }
        #else
        guard case .unavailable = CheinData.source(T2LaneData.self, page: "L13.orders") else { Issue.record("expected .unavailable"); return }
        #endif
    }

    @Test("A registered provider resolves by its protocol type and is live")
    func registered() {
        defer { CheinData.reset() }
        CheinData.register(T2LaneData.self, T2Live(n: 7))
        #expect(CheinData.isLive && CheinData.liveFlag)
        #expect(CheinData.resolve(T2LaneData.self)?.value() == 7)
        guard case .live(let provider) = CheinData.source(T2LaneData.self, page: "L13.orders") else { Issue.record("expected .live"); return }
        #expect(provider.value() == 7)
    }

    @Test("A live session never shows samples for a lane without a provider")
    func liveSessionHidesSamples() {
        defer { CheinData.reset() }
        CheinData.register(T2LaneData.self, T2Live(n: 1))
        #expect(!CheinData.samplesAllowed)
        #expect(!CheinData.showsSample("L08.clubs"))
        guard case .unavailable = CheinData.source(T2OtherLaneData.self, page: "L08.clubs") else { Issue.record("expected .unavailable"); return }
    }

    @Test("Registering again replaces the provider; reset clears everything")
    func replaceAndReset() {
        CheinData.register(T2LaneData.self, T2Live(n: 1))
        CheinData.register(T2LaneData.self, T2Live(n: 2))
        #expect(CheinData.resolve(T2LaneData.self)?.value() == 2)
        CheinData.reset()
        #expect(CheinData.resolve(T2LaneData.self) == nil)
        #expect(!CheinData.isLive && !CheinData.liveFlag)
    }

    @Test("Release must not allow-list sample pages")
    func releaseSamplePagesEmpty() {
        #expect(CheinData.releaseSamplePages.isEmpty)
    }

    @Test("CheinLoad carries loading / loaded / empty / failed")
    func loadStates() {
        let states: [CheinLoad<[Int]>] = [.loading, .loaded([1]), .empty, .failed(message: "x")]
        var seen: [String] = []
        for state in states {
            switch state {
            case .loading: seen.append("loading")
            case .loaded(let value): seen.append("loaded\(value.count)")
            case .empty: seen.append("empty")
            case .failed(let message): seen.append("failed:\(message)")
            }
        }
        #expect(seen == ["loading", "loaded1", "empty", "failed:x"])
    }
}
