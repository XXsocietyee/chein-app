import Foundation
import os
#if canImport(MetricKit)
import MetricKit
#endif

/// L09 journey budgets: cold start, enter play, submit action. Each interval is emitted twice:
/// to Instruments (Points of Interest, `Questify.Journey`) and to MetricKit (`mxSignpost`), so the
/// daily `MXMetricPayload.signpostMetrics` carries field duration histograms for p50/p95.
/// Names are static. No account, node, route, answer or URL value is attached.
public enum JourneySignpost: String, CaseIterable, Sendable {
    case coldStart = "launch.coldStart"
    case enterPlay = "play.enter"
    case submitAction = "play.submitAction"

    /// Both signpost APIs require a literal name. Each literal equals `rawValue`.
    var signpostName: StaticString {
        switch self {
        case .coldStart: return "launch.coldStart"
        case .enterPlay: return "play.enter"
        case .submitAction: return "play.submitAction"
        }
    }
}

/// One open journey interval. Ending it twice is a no-op, so every exit path may end it.
public final class JourneyInterval: @unchecked Sendable {
    public let point: JourneySignpost
    private let lock = NSLock()
    private var state: OSSignpostIntervalState?
    #if canImport(MetricKit)
    private var metricID: OSSignpostID?
    #endif

    fileprivate init(point: JourneySignpost, enabled: Bool) {
        self.point = point
        guard enabled else { return }
        state = JourneySignposts.signposter.beginInterval(point.signpostName, id: JourneySignposts.signposter.makeSignpostID())
        #if canImport(MetricKit)
        let id = OSSignpostID(log: JourneySignposts.metricLog)
        mxSignpost(.begin, log: JourneySignposts.metricLog, name: point.signpostName, signpostID: id)
        metricID = id
        #endif
    }

    public var isOpen: Bool { lock.lock(); defer { lock.unlock() }; return state != nil }

    public func end() {
        lock.lock()
        let open = state
        state = nil
        #if canImport(MetricKit)
        let id = metricID
        metricID = nil
        #endif
        lock.unlock()
        guard let open else { return }
        JourneySignposts.signposter.endInterval(point.signpostName, open)
        #if canImport(MetricKit)
        if let id { mxSignpost(.end, log: JourneySignposts.metricLog, name: point.signpostName, signpostID: id) }
        #endif
    }
}

public enum JourneySignposts {
    public static let subsystem = "Questify.Journey"
    /// MetricKit category; `signpostMetrics` entries carry it as `signpostCategory`.
    public static let metricCategory = "journey"
    fileprivate static let signposter = OSSignposter(subsystem: subsystem, category: .pointsOfInterest)
    #if canImport(MetricKit)
    fileprivate static let metricLog = MXMetricManager.makeLogHandle(category: metricCategory)
    #endif

    public static func begin(_ point: JourneySignpost, enabled: Bool = true) -> JourneyInterval {
        JourneyInterval(point: point, enabled: enabled)
    }

    public static func measure<T>(_ point: JourneySignpost, _ body: () async throws -> T) async rethrows -> T {
        let interval = begin(point)
        defer { interval.end() }
        return try await body()
    }
}
