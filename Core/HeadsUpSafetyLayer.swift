import Foundation

/// r17-L16 §8 heads-up safety layer, same thresholds as the mini-program.
/// - Walking (location speed ≥ 0.8 m/s): the first screen tap shows 「抬头看路，停下再点」 once, remembered on this device.
/// - Faster than 25 km/h (6.94 m/s) for two consecutive samples: arrival triggers pause and 「你是乘客吗？」 is asked.
///   「我是乘客」 resumes triggers for the rest of this run; 「不是」 keeps them paused until the speed is back under 25 km/h.
/// Pure state; the play screen feeds location samples and taps and reads `triggersPaused` before it opens an arrival.
public struct HeadsUpSafetyLayer: Equatable, Sendable {
    public static let walkingSpeed = 0.8
    public static let passengerSpeed = 6.94
    public static let consecutiveFastSamples = 2

    public enum Event: Equatable, Sendable {
        case askPassenger
        case resumed
    }

    public private(set) var walkingReminderShown: Bool
    public private(set) var fastSamples = 0
    public private(set) var triggersPaused = false
    public private(set) var askingPassenger = false
    /// 「我是乘客」 for this run: fast samples no longer pause triggers.
    public private(set) var passengerConfirmed = false
    public private(set) var lastSpeed: Double?

    public init(walkingReminderShown: Bool) {
        self.walkingReminderShown = walkingReminderShown
    }

    /// A location sample. Negative or non-finite speeds (CoreLocation's "unknown") change nothing.
    @discardableResult
    public mutating func observe(speed: Double?) -> Event? {
        guard let speed, speed.isFinite, speed >= 0 else { return nil }
        lastSpeed = speed
        if speed > Self.passengerSpeed {
            fastSamples += 1
            guard !passengerConfirmed, !triggersPaused, fastSamples >= Self.consecutiveFastSamples else { return nil }
            triggersPaused = true
            askingPassenger = true
            return .askPassenger
        }
        fastSamples = 0
        guard triggersPaused else { return nil }
        triggersPaused = false
        askingPassenger = false
        return .resumed
    }

    /// Answer to 「你是乘客吗？」.
    public mutating func answerPassenger(_ isPassenger: Bool) {
        askingPassenger = false
        if isPassenger {
            passengerConfirmed = true
            triggersPaused = false
        }
    }

    /// A tap on the play screen. True exactly once per device, when the latest speed says the player is walking.
    public mutating func tap() -> Bool {
        guard !walkingReminderShown, let lastSpeed, lastSpeed >= Self.walkingSpeed else { return false }
        walkingReminderShown = true
        return true
    }

    /// A new run starts over, except for the device-wide reminder.
    public mutating func resetRun() {
        fastSamples = 0
        triggersPaused = false
        askingPassenger = false
        passengerConfirmed = false
        lastSpeed = nil
    }
}

/// The one-time walking reminder is remembered on this device (not per account).
public enum HeadsUpReminderMemory {
    public static let key = "play.headsUp.walkingReminderShown.v1"

    public static func shown(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: key)
    }

    public static func markShown(_ defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: key)
    }
}
