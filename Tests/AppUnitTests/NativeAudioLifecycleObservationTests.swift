import XCTest
import AVFoundation
import UIKit
@testable import Questify

/// Synthetic notification center and delivery queue only. No device audio session is touched.
@MainActor final class NativeAudioLifecycleObservationTests: XCTestCase {
    private final class Queue: @unchecked Sendable {
        private let lock = NSLock()
        private var operations: [@MainActor @Sendable () -> Void] = []
        func enqueue(_ operation: @escaping @MainActor @Sendable () -> Void) { lock.lock(); operations.append(operation); lock.unlock() }
        @MainActor func drain() {
            lock.lock(); let pending = operations; operations.removeAll(); lock.unlock()
            pending.forEach { $0() }
        }
    }
    @MainActor private final class Recorder { var signals: [PlatformAudioLifecycleSignal] = [] }
    @MainActor private final class VoiceDriver: NativeVoiceSessionDriver {
        var category: AVAudioSession.Category = .playback
        var mode: AVAudioSession.Mode = .moviePlayback
        var categoryOptions: AVAudioSession.CategoryOptions = .mixWithOthers
        var activations: [Bool] = []
        var configurationWrites = 0
        var failsActivation = false
        var onDeactivate: (() -> Void)?

        func setCategory(_ category: AVAudioSession.Category, mode: AVAudioSession.Mode,
                         options: AVAudioSession.CategoryOptions) throws {
            configurationWrites += 1
            self.category = category
            self.mode = mode
            categoryOptions = options
        }

        func setActive(_ active: Bool, options: AVAudioSession.SetActiveOptions) throws {
            activations.append(active)
            if active && failsActivation { throw CocoaError(.userCancelled) }
            if !active {
                XCTAssertEqual(options, .notifyOthersOnDeactivation)
                onDeactivate?()
            }
        }
    }

    func testVoiceTakeRestoresPlaybackOnceAndLateCleanupDoesNotStopNextTake() throws {
        let driver = VoiceDriver()
        let take = try NativeVoiceSession(driver, recording: true)
        XCTAssertEqual(driver.category, .playAndRecord)
        XCTAssertEqual(driver.mode, .spokenAudio)
        XCTAssertEqual(driver.categoryOptions, .defaultToSpeaker)
        XCTAssertThrowsError(try NativeVoiceSession(driver, recording: false))
        take.release()
        XCTAssertEqual(driver.category, .playback)
        XCTAssertEqual(driver.mode, .moviePlayback)
        XCTAssertEqual(driver.categoryOptions, .mixWithOthers)
        let next = try NativeVoiceSession(driver, recording: true)
        take.release()
        XCTAssertTrue(next.ownsConfiguration)
        XCTAssertEqual(driver.activations, [true, false, true])
        next.release()
        XCTAssertEqual(driver.activations, [true, false, true, false])
    }

    func testVoiceSessionDoesNotStealOrResetAnotherUsersAudioConfiguration() throws {
        let driver = VoiceDriver()
        driver.category = .record
        XCTAssertThrowsError(try NativeVoiceSession(driver, recording: true))
        XCTAssertEqual(driver.configurationWrites, 0)
        driver.category = .ambient
        let take = try NativeVoiceSession(driver, recording: true)
        driver.mode = .measurement
        take.release()
        XCTAssertEqual(driver.activations, [true])
        XCTAssertEqual(driver.configurationWrites, 1)
        driver.category = .playback
        let playback = try NativeVoiceSession(driver, recording: false)
        driver.categoryOptions = .duckOthers
        playback.release()
        XCTAssertEqual(driver.activations, [true, true])
        XCTAssertEqual(driver.categoryOptions, .duckOthers)
        let last = try NativeVoiceSession(driver, recording: true)
        driver.onDeactivate = { [weak driver] in driver?.category = .ambient }
        last.release()
        XCTAssertEqual(driver.category, .ambient)
        XCTAssertEqual(driver.configurationWrites, 3)
    }

    func testFailedActivationRollsBackCategoryWithoutDeactivatingOtherAudio() throws {
        let driver = VoiceDriver()
        driver.failsActivation = true
        XCTAssertThrowsError(try NativeVoiceSession(driver, recording: true))
        XCTAssertEqual(driver.activations, [true])
        XCTAssertEqual(driver.category, .playback)
        XCTAssertEqual(driver.mode, .moviePlayback)
        XCTAssertEqual(driver.categoryOptions, .mixWithOthers)
        driver.failsActivation = false
        let retry = try NativeVoiceSession(driver, recording: true)
        retry.release()
        XCTAssertEqual(driver.activations, [true, true, false])
    }

    private func notice(_ name: Notification.Name, _ info: [AnyHashable: Any]? = nil) -> Notification {
        Notification(name: name, object: nil, userInfo: info)
    }
    func testChapterVideoResumesAudiblyOnlyWhenAllowedAndOutputUnchanged() {
        var audio = ChapterVideoAudioState()
        XCTAssertTrue(audio.muted)
        audio.muted = false
        audio.receive(.interruptionBegan)
        XCTAssertTrue(audio.interrupted)
        audio.receive(.interruptionEnded(shouldResume: true))
        XCTAssertFalse(audio.interrupted)
        XCTAssertFalse(audio.muted)
        audio.receive(.interruptionBegan)
        audio.receive(.routeOldDeviceUnavailable)
        audio.receive(.interruptionEnded(shouldResume: true))
        XCTAssertTrue(audio.muted)
        audio.muted = false
        audio.receive(.interruptionBegan)
        audio.receive(.interruptionEnded(shouldResume: false))
        XCTAssertTrue(audio.muted)
        audio.muted = false
        audio.receive(.interruptionBegan)
        audio.receive(.enteredBackground)
        audio.receive(.interruptionEnded(shouldResume: true))
        XCTAssertTrue(audio.muted)
        XCTAssertFalse(audio.interrupted)
    }

    func testNotificationMappingCoversCallsRoutesResetAndBackground() {
        let interruption = AVAudioSession.interruptionNotification, route = AVAudioSession.routeChangeNotification
        let cases: [(Notification, PlatformAudioLifecycleSignal)] = [
            (notice(interruption, [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue]), .interruptionBegan),
            (notice(interruption, [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.ended.rawValue]),
             .interruptionEnded(shouldResume: false)),
            (notice(interruption, [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.ended.rawValue,
                                   AVAudioSessionInterruptionOptionKey: AVAudioSession.InterruptionOptions.shouldResume.rawValue]),
             .interruptionEnded(shouldResume: true)),
            (notice(interruption, [AVAudioSessionInterruptionTypeKey: UInt(99)]), .unknown),
            (notice(interruption), .unknown),
            (notice(route, [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue]), .routeOldDeviceUnavailable),
            (notice(route, [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.newDeviceAvailable.rawValue]), .routeNewDeviceAvailable),
            (notice(route, [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.categoryChange.rawValue]), .routeCategoryChange),
            (notice(route, [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.override.rawValue]), .routeOther),
            (notice(route), .unknown),
            (notice(AVAudioSession.mediaServicesWereResetNotification), .mediaServicesReset),
            (notice(UIApplication.didEnterBackgroundNotification), .enteredBackground),
            (notice(Notification.Name("synthetic.unrelated")), .unknown)
        ]
        for (notification, expected) in cases {
            XCTAssertEqual(PlatformAudioLifecycleSignal(notification), expected, "\(notification.name.rawValue)")
        }
    }
    func testReobserveReplacesSetAndQueuedSignalOfOldRunIsDropped() {
        let center = NotificationCenter(), queue = Queue(), first = Recorder(), second = Recorder()
        let observation = NativeAudioLifecycleObservation(notifications: center, enqueue: { [queue] in queue.enqueue($0) })
        observation.observe { first.signals.append($0) }
        XCTAssertEqual(observation.registrations, NativeAudioLifecycleObservation.names.count)
        center.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        observation.observe { second.signals.append($0) }
        XCTAssertEqual(observation.registrations, NativeAudioLifecycleObservation.names.count)
        center.post(name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
        queue.drain()
        XCTAssertEqual(first.signals, []) // Queued before re-observe, delivered after: dropped.
        XCTAssertEqual(second.signals, [.mediaServicesReset])
        center.post(name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
        observation.invalidate(); queue.drain()
        XCTAssertEqual(second.signals, [.mediaServicesReset]); XCTAssertEqual(observation.registrations, 0)
        center.post(name: AVAudioSession.mediaServicesWereResetNotification, object: nil); queue.drain()
        XCTAssertEqual(second.signals, [.mediaServicesReset])
    }
}
