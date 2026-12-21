import AVFoundation
import UIKit

@MainActor protocol NativeVoiceSessionDriver: AnyObject {
    var category: AVAudioSession.Category { get }
    var mode: AVAudioSession.Mode { get }
    var categoryOptions: AVAudioSession.CategoryOptions { get }
    func setCategory(_ category: AVAudioSession.Category, mode: AVAudioSession.Mode,
                     options: AVAudioSession.CategoryOptions) throws
    func setActive(_ active: Bool, options: AVAudioSession.SetActiveOptions) throws
}

extension AVAudioSession: NativeVoiceSessionDriver {}

/// One voice take or IM playback at a time. The ownership check handles identical
/// configurations across these clients. Also check the OS configuration for other clients.
@MainActor final class NativeVoiceSession {
    private enum Failure: Error { case busy }
    private struct Configuration: Equatable {
        let category: AVAudioSession.Category
        let mode: AVAudioSession.Mode
        let options: AVAudioSession.CategoryOptions

        @MainActor init(_ session: any NativeVoiceSessionDriver) {
            category = session.category
            mode = session.mode
            options = session.categoryOptions
        }
    }

    private static weak var owner: NativeVoiceSession?
    private let session: any NativeVoiceSessionDriver
    private let previous: Configuration
    private let applied: Configuration
    private var active = false

    init(_ session: any NativeVoiceSessionDriver, recording: Bool) throws {
        guard Self.owner == nil, session.category != .record, session.category != .playAndRecord
        else { throw Failure.busy }
        self.session = session
        previous = Configuration(session)
        try session.setCategory(recording ? .playAndRecord : .playback, mode: .spokenAudio,
                                options: recording ? [.defaultToSpeaker] : [])
        // AVAudioSession can normalize the mode and options.
        applied = Configuration(session)
        Self.owner = self
        do {
            try session.setActive(true, options: [])
            active = true
        } catch {
            release()
            throw error
        }
    }

    var ownsConfiguration: Bool { Self.owner === self && applied == Configuration(session) }

    func release() {
        guard Self.owner === self else { return }
        defer { Self.owner = nil }
        guard ownsConfiguration else { return }
        if active {
            do { try session.setActive(false, options: .notifyOthersOnDeactivation) }
            catch { return }
        }
        guard ownsConfiguration, previous != applied else { return }
        try? session.setCategory(previous.category, mode: previous.mode, options: previous.options)
    }
}

extension PlatformAudioLifecycleSignal {
    /// Missing or unrecognised keys read as `.unknown`, which the policy treats as stop.
    init(_ notification: Notification) {
        let info = notification.userInfo
        func number(_ key: String) -> UInt? { (info?[key] as? NSNumber)?.uintValue }
        switch notification.name {
        case AVAudioSession.interruptionNotification:
            switch number(AVAudioSessionInterruptionTypeKey).flatMap(AVAudioSession.InterruptionType.init(rawValue:)) {
            case .began?: self = .interruptionBegan
            case .ended?:
                let options = AVAudioSession.InterruptionOptions(rawValue: number(AVAudioSessionInterruptionOptionKey) ?? 0)
                self = .interruptionEnded(shouldResume: options.contains(.shouldResume))
            default: self = .unknown
            }
        case AVAudioSession.routeChangeNotification:
            switch number(AVAudioSessionRouteChangeReasonKey).flatMap(AVAudioSession.RouteChangeReason.init(rawValue:)) {
            case .oldDeviceUnavailable?: self = .routeOldDeviceUnavailable
            case .newDeviceAvailable?: self = .routeNewDeviceAvailable
            case .categoryChange?: self = .routeCategoryChange
            case nil: self = .unknown
            default: self = .routeOther
            }
        case AVAudioSession.mediaServicesWereResetNotification: self = .mediaServicesReset
        case UIApplication.didEnterBackgroundNotification: self = .enteredBackground
        default: self = .unknown
        }
    }
}

/// One observer set per audio run. Re-observing first removes the previous set, and a
/// notification already queued for an invalidated run is dropped, so an old run's callback
/// can never act on a newer session.
@MainActor final class NativeAudioLifecycleObservation {
    static let names: [Notification.Name] = [
        AVAudioSession.interruptionNotification, AVAudioSession.routeChangeNotification,
        AVAudioSession.mediaServicesWereResetNotification, UIApplication.didEnterBackgroundNotification
    ]
    private let notifications: NotificationCenter
    private let enqueue: @Sendable (@escaping @MainActor @Sendable () -> Void) -> Void
    private var observers: [NSObjectProtocol] = []
    private var generation = 0
    var registrations: Int { observers.count }
    init(notifications: NotificationCenter,
         enqueue: @escaping @Sendable (@escaping @MainActor @Sendable () -> Void) -> Void = { operation in Task { @MainActor in operation() } }) {
        self.notifications = notifications; self.enqueue = enqueue
    }
    func observe(_ handler: @escaping @MainActor @Sendable (PlatformAudioLifecycleSignal) -> Void) {
        invalidate()
        let token = generation, enqueue = enqueue
        for name in Self.names {
            observers.append(notifications.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
                let signal = PlatformAudioLifecycleSignal(notification)
                enqueue { [weak self] in
                    guard let self, self.generation == token else { return }
                    handler(signal)
                }
            })
        }
    }
    func invalidate() {
        generation += 1
        observers.forEach(notifications.removeObserver); observers.removeAll()
    }
    deinit { observers.forEach(notifications.removeObserver) }
}
