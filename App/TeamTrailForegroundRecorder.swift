import Foundation
import CoreLocation
import UIKit

/// Feeds `TeamWalkedTrail` for the team area sync while it is sharing. Like the mini-program's play trail,
/// it never asks for permission and never runs in the background: it starts only when When-In-Use (or
/// Always) is already granted and the app is active, and stops when either changes. Points are GCJ-02,
/// the datum `wx.startLocationUpdate` reports and the backend stores.
///
/// O9: only a coarse 500 m area (`CoarseArea`) of the newest point ever leaves the phone, so the sampler asks for
/// hundred-metre accuracy (works with Precise off) and keeps no history past `stop()` — `stop()` purges.
/// `allowsBackgroundLocationUpdates` stays false (default) and is never set here.
@MainActor final class TeamTrailForegroundRecorder: NSObject, @preconcurrency CLLocationManagerDelegate {
    private(set) var trail = TeamWalkedTrail()
    private var manager: CLLocationManager?

    var points: [TeamTrailPoint] { trail.points }

    static var isAuthorized: Bool { access.isGranted }

    /// Permission and accuracy as the privacy state machine reads them.
    static var access: LocationAccess {
        // #613: without the usage agreement location counts as not asked, so nothing starts and a running share ends.
        guard UsageConsentLocationGate.allows else { return .notDetermined }
        let manager = CLLocationManager()
        return LocationAccess.make(servicesEnabled: CLLocationManager.locationServicesEnabled(),
                                   authorizationRawValue: manager.authorizationStatus.rawValue,
                                   accuracyRawValue: manager.accuracyAuthorization.rawValue)
    }

    /// No-op unless already authorized and foreground. Never requests authorization.
    func start() {
        guard manager == nil, UIApplication.shared.applicationState == .active, Self.isAuthorized else { return }
        let manager = CLLocationManager()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = CoarseArea.defaultCellMeters / 5
        manager.allowsBackgroundLocationUpdates = false
        manager.activityType = .fitness
        manager.pausesLocationUpdatesAutomatically = true
        self.manager = manager
        manager.startUpdatingLocation()
    }

    /// Stop means stop: updates off and every buffered point dropped in the same call.
    func stop() {
        manager?.stopUpdatingLocation(); manager?.delegate = nil; manager = nil
        trail.clear()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard self.manager === manager else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways: break
        default: stop()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard self.manager === manager else { return }
        guard UIApplication.shared.applicationState == .active, UsageConsentLocationGate.allows else { stop(); return }
        for location in locations where location.horizontalAccuracy >= 0 {
            guard let raw = RoamCoordinate(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude),
                  let center = try? RuntimeLocationProjection.gcj02MapCenter(.init(coordinate: raw, datum: .wgs84)) else { continue }
            // Area-level only: accuracy up to a cell is fine, so the trail's 60 m metre-level gate is not applied.
            trail.note(latitude: center.coordinate.latitude, longitude: center.coordinate.longitude, accuracy: nil)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard self.manager === manager else { return }
        if (error as? CLError)?.code == .denied { stop() }
    }
}
