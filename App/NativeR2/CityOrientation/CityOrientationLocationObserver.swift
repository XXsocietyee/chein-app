import Foundation
import CoreLocation
import UIKit

/// Run-scoped position session for city orientation (P-050): distance to the next control point and the
/// walked distance metric. It is owned by the play screen (`PlayExperienceView`, a `@StateObject` above the
/// run view), so pushing a page over the run no longer stops it; only the end of the run, the play screen
/// leaving for good, a lost authorization, a revoke on the privacy page or an account change stops it.
///
/// OWN-D-07.a: it no longer runs a location manager of its own. It takes an `orient:` hold in the app's single
/// session-location owner table (`SessionBackgroundLocationTracker`, port of `mp:utils/location/bg-tracker.js`)
/// and reads that tracker's fixes, so the privacy page lists it and can stop it (OWN-D-07.e), and an account
/// change releases it (OWN-D-07.d).
///
/// - Foreground: it reads while the run screen exists, as before (never asks for permission).
/// - Background: only while a run is active (`setRunActive(true)`, set by the owner from the run clock); the
///   hold is then background-capable and the tracker shows the system location indicator.
///
/// It only reads; arrival is still `PlayArrivalService` and the server, and the 50 m highlight never punches by
/// itself (`PlayArrivalPolicy.stationHighlightMeters`). Nothing is uploaded or shared.
@MainActor final class CityOrientationLocationObserver: NSObject, ObservableObject {
    struct Fix: Equatable {
        /// GCJ-02, the datum the run's control points use.
        let latitude: Double
        let longitude: Double
        let accuracyMeters: Double
        /// r17 L23 / c7-P2-3: device time of the reading, for the 60 s staleness rule.
        var measuredAt: Date = Date()
    }
    enum Access: Equatable { case notDetermined, denied, granted }

    @Published private(set) var fix: Fix?
    @Published private(set) var walkedMeters: Double = 0
    /// MP `fmTrail` (`trail-polyline`, pages/play/index.wxml:194, 237): the player's own walked path on the run map,
    /// built from the same accepted steps as `walkedMeters`. In memory only; never stored or uploaded.
    @Published private(set) var walkedPath: [Fix] = []
    static let walkedPathLimit = 2000
    /// Latest device speed in m/s (nil while CoreLocation reports it as unknown). Feeds the r17-L16 heads-up layer only.
    @Published private(set) var speed: Double?
    @Published private(set) var access: Access = .notDetermined
    /// Reading, but no position for `PlayLocationFreshness.staleAfter`. Publishing it also redraws the screens, so an old
    /// distance goes away when the signal does.
    @Published private(set) var signalLost = false
    private var signalTimer: Task<Void, Never>?
    /// True while a city orientation run is active: the only time tracking may continue in the background.
    private(set) var runActive = false
    private let tracker: SessionBackgroundLocationTracker
    /// This observer's owner key in the hold table; one per run screen.
    let holdKey = "orient:" + UUID().uuidString
    private var listenerID: UUID?
    private var stopObservingRevocation: (() -> Void)?
    /// The player stopped this purpose on the privacy page: this run screen does not take location again by itself.
    private(set) var revoked = false
    private var lastWalked: Fix?
    /// The screen asked to read before the person agreed; reading starts when they do.
    private var waitsForAgreement = false
    private var lifecycleObservers: [NSObjectProtocol] = []

    init(tracker: SessionBackgroundLocationTracker = .shared) {
        self.tracker = tracker
        super.init()
        let center = NotificationCenter.default
        lifecycleObservers = [
            center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.applicationBecameActive() }
            },
            center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.applicationEnteredBackground() }
            },
            center.addObserver(forName: UsageConsentLocationGate.agreed, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if self?.waitsForAgreement == true { self?.start() } }
            }
        ]
    }

    deinit {
        lifecycleObservers.forEach { NotificationCenter.default.removeObserver($0) }
        // The screen went away without `stop()`: the hold must not outlive it.
        let tracker = self.tracker, key = holdKey, listener = listenerID, cancel = stopObservingRevocation
        Task { @MainActor in
            cancel?()
            if let listener { tracker.removeFixListener(listener) }
            tracker.ledger.release(key)
        }
    }

    static var currentAccess: Access {
        guard CLLocationManager.locationServicesEnabled() else { return .denied }
        guard UsageConsentLocationGate.allows else { return .notDetermined }
        switch CLLocationManager().authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways: return .granted
        case .notDetermined: return .notDetermined
        default: return .denied
        }
    }

    /// Same check as `SessionBackgroundLocationTracker`: setting the background flags without the mode crashes.
    static var declaresBackgroundLocationMode: Bool {
        (Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String])?.contains("location") == true
    }

    private var mayRunInBackground: Bool { runActive && Self.declaresBackgroundLocationMode }
    /// True while this run screen holds location in the shared table.
    var isHeld: Bool { tracker.ledger.hasOwner(holdKey) }

    /// Starts reading. No-op unless already authorized and in the foreground. Never requests authorization.
    func start() {
        access = Self.currentAccess
        waitsForAgreement = !UsageConsentLocationGate.allows
        guard !revoked, !isHeld, access == .granted, UIApplication.shared.applicationState == .active else { return }
        detach()
        listenerID = tracker.addFixListener { [weak self] locations in self?.receive(locations) }
        stopObservingRevocation = tracker.ledger.observeRevocation(holdKey) { [weak self] in
            self?.revoked = true
            self?.fix = nil   // r17 L23 / c7-P2-3: revoked mid-route clears the old reading
            self?.detach()
        }
        let acquired = tracker.ledger.acquire(holdKey, foregroundOnly: !mayRunInBackground, onFailure: { [weak self] _ in
            self?.access = .denied
            self?.fix = nil   // r17 L23 / c7-P2-3: a lost authorization clears the old reading
            self?.detach()
        })
        if acquired { watchSignal() } else { detach() }
    }

    /// Ends the session: the run ended or the play screen left.
    func stop() {
        waitsForAgreement = false
        detach()
        tracker.ledger.release(holdKey)
    }

    /// Set by the owner from the run clock. Turning it off in the background ends background reading at once.
    func setRunActive(_ active: Bool) {
        guard runActive != active else { return }
        runActive = active
        tracker.ledger.setForegroundOnly(holdKey, !mayRunInBackground)
        if !active, UIApplication.shared.applicationState == .background { stop() }
    }

    private func detach() {
        if let listenerID { tracker.removeFixListener(listenerID) }
        listenerID = nil
        stopObservingRevocation?(); stopObservingRevocation = nil
        signalTimer?.cancel(); signalTimer = nil
        if signalLost { signalLost = false }
    }

    private func watchSignal() {
        if signalLost { signalLost = false }
        signalTimer?.cancel()
        signalTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(PlayLocationFreshness.staleAfter + 1))
            guard !Task.isCancelled else { return }
            self?.signalLost = true
        }
    }

    private func applicationBecameActive() {
        // Resume foreground reading only for a screen that had started a session before.
        if !isHeld, runActive { start() }
    }

    private func applicationEnteredBackground() {
        if !mayRunInBackground { stop() }
    }

    /// Fixes from the shared tracker. A fix that arrives after this screen's hold ended (revoke, account change)
    /// is not used.
    func receive(_ locations: [CLLocation]) {
        guard isHeld else { detach(); return }
        guard UIApplication.shared.applicationState != .background || mayRunInBackground else { stop(); return }
        for location in locations where location.horizontalAccuracy >= 0 {
            guard let raw = RoamCoordinate(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude),
                  let center = try? RuntimeLocationProjection.gcj02MapCenter(.init(coordinate: raw, datum: .wgs84)) else { continue }
            let next = Fix(latitude: center.coordinate.latitude, longitude: center.coordinate.longitude,
                           accuracyMeters: location.horizontalAccuracy, measuredAt: location.timestamp)
            fix = next
            watchSignal()
            speed = location.speed >= 0 ? location.speed : nil
            // Walked distance follows the team-trail rule: coarse fixes and standing jitter are not steps.
            guard location.horizontalAccuracy <= TeamWalkedTrail.maxAccuracyMeters else { continue }
            if let last = lastWalked {
                let step = PlayArrivalPolicy.distanceMeters(latitude: last.latitude, longitude: last.longitude,
                                                            toLatitude: next.latitude, toLongitude: next.longitude)
                guard step >= TeamWalkedTrail.minStepMeters else { continue }
                walkedMeters += step
            }
            lastWalked = next
            walkedPath.append(next)
            if walkedPath.count > Self.walkedPathLimit { walkedPath.removeFirst(walkedPath.count - Self.walkedPathLimit) }
        }
    }

    /// r17 L23 / c7-P2-3: nil once the last reading is older than `PlayLocationFreshness.staleAfter`,
    /// so a lost location shows no distance instead of a frozen one.
    var freshFix: Fix? {
        guard let fix, !PlayLocationFreshness.isStale(measuredAt: fix.measuredAt, now: Date()) else { return nil }
        return fix
    }

    /// Distance in metres from the last fix to a GCJ-02 point; nil without a fix or coordinate.
    func distance(toLatitude latitude: Double?, longitude: Double?) -> Double? {
        guard let fix = freshFix, let latitude, let longitude else { return nil }
        return PlayArrivalPolicy.distanceMeters(latitude: fix.latitude, longitude: fix.longitude,
                                                toLatitude: latitude, toLongitude: longitude)
    }
}
