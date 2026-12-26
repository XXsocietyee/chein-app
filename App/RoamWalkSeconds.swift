import Foundation

/// 时长 of a roam walk across a restart of the app. The recorder's own clock lives in memory and is unknown for a restored
/// walk, so the seconds it measured are kept on this phone with every step, under that walk's random client key.
/// Nothing is worked out from dates: the time the app was closed, and what was walked after the last step, do not count.
/// A walk with nothing saved stays unknown (--:--).
@MainActor final class RoamWalkSeconds {
    struct Saved: Codable, Equatable {
        let walk: String
        let seconds: Double
    }

    /// One walk is open at a time, so one record is enough; the next walk replaces it.
    nonisolated static let storageKey = "roam.walk.seconds.v1"
    /// Above any walk the app can hold (30 days): a larger number was not written by this clock.
    nonisolated static let longest: Double = 2_592_000

    private let read: () -> Data?
    private let write: (Data?) -> Void
    private let uptime: () -> TimeInterval
    private var walk: String?
    /// Walked before `since`; nil while nothing is known of this walk.
    private var counted: Double?
    /// The uptime from which the open walk counts on; nil while it rests.
    private var since: TimeInterval?

    init(read: @escaping () -> Data? = { UserDefaults.standard.data(forKey: RoamWalkSeconds.storageKey) },
         write: @escaping (Data?) -> Void = { UserDefaults.standard.set($0, forKey: RoamWalkSeconds.storageKey) },
         uptime: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.read = read
        self.write = write
        self.uptime = uptime
    }

    /// The walk's seconds now. `measured` is the recorder's own clock, which leads whenever it answers; `walking` is true
    /// only while the walk is active, so a pause never counts.
    func seconds(walk key: String, measured: Int?, walking: Bool) -> Int? {
        if walk != key { open(key) }
        let now = uptime()
        if let measured {
            counted = Double(measured)
            since = walking ? now : nil
            return measured
        }
        guard var total = counted else { return nil }
        if let since {
            // A clock that ran backwards measures nothing.
            guard now.isFinite, now >= since else { counted = nil; self.since = nil; return nil }
            total += now - since
        }
        guard total.isFinite, total >= 0, total <= Self.longest else { counted = nil; since = nil; return nil }
        counted = total
        since = walking ? now : nil
        return Int(total)
    }

    /// Called with each step of the walk and each pause.
    func save(walk key: String, measured: Int?, walking: Bool) {
        guard seconds(walk: key, measured: measured, walking: walking) != nil, let counted else { return }
        guard let data = try? JSONEncoder().encode(Saved(walk: key, seconds: counted)) else { return }
        write(data)
    }

    /// The walk is settled: nothing of it is needed any more.
    func forget() {
        guard walk != nil else { return }
        walk = nil
        counted = nil
        since = nil
        write(nil)
    }

    private func open(_ key: String) {
        walk = key
        counted = nil
        since = nil
        guard let data = read(), let saved = try? JSONDecoder().decode(Saved.self, from: data), saved.walk == key,
              saved.seconds.isFinite, saved.seconds >= 0, saved.seconds <= Self.longest else { return }
        counted = saved.seconds
    }
}
