import CheinDesign
import CheinRoute
import L19Games
import SwiftUI
#if os(iOS)
import AVFoundation
import CoreLocation
import CoreMotion
import UIKit
import VisionKit
#endif

// play-kit native mechanics (GP-B): the one look accessor the kits read, plus the device sensors behind
// photo / scan / compass / walk. Every sensor is guarded; when it is missing (simulator, CheinHost,
// unit tests) the kit falls back to the prototype's scripted behaviour, which is the test fixture.

// MARK: - Sensor gate

enum KitSensors {
    /// Prototype fixtures stand in for the device (CheinHost, previews, Debug without a live session).
    static var fixture: Bool { CheinData.samplesAllowed }
    /// The scripted photo / scan stand-in when the device has no camera or scanner: the CheinHost fixture, and
    /// (QA-290, Debug only) the app under `--fixture-world`. Real sensors still win wherever they exist.
    static var scriptedFallback: Bool { fixture || L19FixtureWorld.opensPages }

    static var cameraAvailable: Bool {
        #if os(iOS)
        return UIImagePickerController.isSourceTypeAvailable(.camera)
        #else
        return false
        #endif
    }

    @MainActor static var scannerAvailable: Bool {
        #if os(iOS)
        // `isAvailable` is false until the camera was allowed; the kit asks for it before it scans.
        return DataScannerViewController.isSupported
            && (DataScannerViewController.isAvailable || AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined)
        #else
        return false
        #endif
    }

    static var headingAvailable: Bool {
        #if os(iOS)
        return CLLocationManager.headingAvailable()
        #else
        return false
        #endif
    }

    static var stepsAvailable: Bool {
        #if os(iOS)
        return CMPedometer.isStepCountingAvailable()
        #else
        return false
        #endif
    }

    // Refused permissions (O4): each sensor kit has an equal-difficulty path when its permission is off.

    /// Camera access was refused (or is restricted by Screen Time / MDM).
    static var cameraDenied: Bool {
        #if os(iOS)
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        return status == .denied || status == .restricted
        #else
        return false
        #endif
    }

    /// Camera access is still undecided: ask once before the scanner opens, so a refusal lands on the code entry.
    static func requestCamera() async -> Bool {
        #if os(iOS)
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return true
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)
        default: return false
        }
        #else
        return false
        #endif
    }

    /// Motion & Fitness access was refused.
    static var motionDenied: Bool {
        #if os(iOS)
        let status = CMPedometer.authorizationStatus()
        return status == .denied || status == .restricted
        #else
        return false
        #endif
    }

    /// Location access was refused for this app.
    @MainActor static var locationDenied: Bool {
        #if os(iOS)
        let status = CLLocationManager().authorizationStatus
        return status == .denied || status == .restricted
        #else
        return false
        #endif
    }
}

// MARK: - CheinHost accessibility states (O4)

/// CheinHost `play-kit` states `<kit>-denied` (the kit's sensor permission refused) and `<kit>-ax5`
/// (Dynamic Type at AX5). Debug fixtures only: a live build never reads a suffix from the state.
struct KitHostState {
    let kit: String
    let denied: Bool
    let ax5: Bool

    /// Kits that depend on a device sensor or permission and so have a `-denied` state.
    static let sensorKits: Set<String> = ["photo", "scan", "walk", "compass"]

    init(_ state: String) {
        var kit = state
        var denied = false
        var ax5 = false
        if KitSensors.fixture, state.hasSuffix("-denied") {
            kit = String(state.dropLast("-denied".count))
            denied = Self.sensorKits.contains(kit)
        } else if KitSensors.fixture, state.hasSuffix("-ax5") {
            kit = String(state.dropLast("-ax5".count))
            ax5 = true
        }
        self.kit = kit
        self.denied = denied
        self.ax5 = ax5
    }
}

private struct KitForcedDeniedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// CheinHost `<kit>-denied`: the kit renders as if its sensor permission were refused.
    var kitForcedDenied: Bool {
        get { self[KitForcedDeniedKey.self] }
        set { self[KitForcedDeniedKey.self] = newValue }
    }
}

/// Opens this app's page in Settings (permission recovery).
@MainActor
enum KitSettings {
    static func open() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        #endif
    }
}

/// VoiceOver hears what a sighted player sees change (go signals, verdicts, landed dice).
@MainActor
enum KitSpeak {
    static func say(_ text: String) {
        #if os(iOS)
        guard UIAccessibility.isVoiceOverRunning else { return }
        UIAccessibility.post(notification: .announcement, argument: text)
        #endif
    }
}

// MARK: - QR scanner (VisionKit)

#if os(iOS)
/// VisionKit `DataScannerViewController` limited to QR codes; reports the first payload once.
struct KitQRScanner: UIViewControllerRepresentable {
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        private var sent = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !sent else { return }
            for item in items {
                if case .barcode(let code) = item, let payload = code.payloadStringValue, !payload.isEmpty {
                    sent = true
                    onCode(payload)
                    return
                }
            }
        }
    }
}
#endif

// MARK: - Heading (CoreLocation)

/// True heading in degrees (magnetic when true north is not available); `nil` until the first reading.
@MainActor
final class KitHeading: NSObject, ObservableObject {
    @Published private(set) var degrees: Double?
    #if os(iOS)
    private var manager: CLLocationManager?
    #endif

    func start() {
        #if os(iOS)
        guard manager == nil, CLLocationManager.headingAvailable() else { return }
        let manager = CLLocationManager()
        manager.delegate = self
        manager.headingFilter = 2
        manager.startUpdatingHeading()
        self.manager = manager
        #endif
    }

    func stop() {
        #if os(iOS)
        manager?.stopUpdatingHeading()
        manager = nil
        #endif
    }
}

#if os(iOS)
extension KitHeading: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        Task { @MainActor in self.degrees = value }
    }

    nonisolated func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool { true }
}
#endif

// MARK: - Steps (CoreMotion)

/// Steps walked since `start()`, live from the pedometer.
@MainActor
final class KitPedometer: ObservableObject {
    @Published private(set) var steps = 0
    @Published private(set) var meters = 0
    @Published private(set) var running = false
    /// The first update came back "not authorized" (Motion & Fitness refused at the prompt or in Settings).
    @Published private(set) var denied = false
    #if os(iOS)
    private let pedometer = CMPedometer()
    #endif

    func start() {
        #if os(iOS)
        guard !running, CMPedometer.isStepCountingAvailable() else { return }
        running = true
        pedometer.startUpdates(from: Date()) { [weak self] data, error in
            if let error = error as NSError?, error.domain == CMErrorDomain,
               error.code == Int(CMErrorMotionActivityNotAuthorized.rawValue) {
                Task { @MainActor in
                    self?.pedometer.stopUpdates()
                    self?.running = false
                    self?.denied = true
                }
                return
            }
            guard let data else { return }
            let steps = data.numberOfSteps.intValue
            let meters = data.distance?.intValue ?? 0
            Task { @MainActor in
                self?.steps = steps
                self?.meters = meters
            }
        }
        #endif
    }

    func stop() {
        #if os(iOS)
        pedometer.stopUpdates()
        #endif
        running = false
    }
}

// MARK: - Walked distance (CoreLocation)

/// #613: the app reads location only while the usage agreement stands. The app sets `ensure` to
/// `UsageConsentLocationGate.ensure()` (App/CheinDataL20PlayLive.swift), which shows the agreement first when it is
/// missing. CheinHost, previews and package tests have no agreement and keep the default.
@MainActor public enum L20LocationAgreement {
    public static var ensure: @MainActor () async -> Bool = { true }
}

/// Metres walked since `start()` from location fixes — the walk kit's equal alternative when Motion & Fitness is
/// refused or the device has no pedometer. Fixes worse than 25 m or jumps faster than a run are ignored.
@MainActor
final class KitDistance: NSObject, ObservableObject {
    @Published private(set) var meters = 0.0
    @Published private(set) var running = false
    @Published private(set) var denied = false
    #if os(iOS)
    private var manager: CLLocationManager?
    private var last: CLLocation?
    /// Bumped by `start()` and `stop()`, so an agreement answered after the kit stopped starts nothing.
    private var attempt = 0
    #endif

    func start() {
        #if os(iOS)
        guard manager == nil else { return }
        attempt += 1
        let current = attempt
        Task { [weak self] in
            // A refusal leaves the kit as it was; the next tap asks again.
            guard await L20LocationAgreement.ensure(), let self, self.attempt == current, self.manager == nil else { return }
            self.begin()
        }
        #endif
    }

    #if os(iOS)
    private func begin() {
        let manager = CLLocationManager()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5
        manager.activityType = .fitness
        self.manager = manager
        switch manager.authorizationStatus {
        case .denied, .restricted:
            denied = true
            self.manager = nil
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        default:
            running = true
            manager.startUpdatingLocation()
        }
    }
    #endif

    func stop() {
        #if os(iOS)
        attempt += 1
        manager?.stopUpdatingLocation()
        manager = nil
        last = nil
        #endif
        running = false
    }

    #if os(iOS)
    fileprivate func authorization(_ status: CLAuthorizationStatus) {
        guard let manager else { return }
        switch status {
        case .denied, .restricted:
            denied = true
            stop()
        case .authorizedWhenInUse, .authorizedAlways:
            denied = false
            running = true
            manager.startUpdatingLocation()
        default: break
        }
    }

    fileprivate func fix(_ location: CLLocation) {
        guard location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 25 else { return }
        defer { last = location }
        guard let last else { return }
        let step = location.distance(from: last)
        let seconds = max(1, location.timestamp.timeIntervalSince(last.timestamp))
        // Walking or jogging only: anything faster than 4 m/s is a vehicle or a GPS jump.
        guard step / seconds <= 4 else { return }
        meters += step
    }
    #endif
}

#if os(iOS)
extension KitDistance: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.authorization(status) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in locations.forEach(self.fix) }
    }
}
#endif

// MARK: - Geometry

enum KitBearing {
    /// 外滩 (the Bund, Chen Yi Square) — the compass kit's target.
    static let bund = (lat: 31.2400, lon: 121.4900)

    /// Initial great-circle bearing from (lat1, lon1) to (lat2, lon2), degrees clockwise from north.
    static func bearing(fromLat lat1: Double, lon lon1: Double, toLat lat2: Double, lon lon2: Double) -> Double {
        let p1 = lat1 * .pi / 180, p2 = lat2 * .pi / 180
        let dl = (lon2 - lon1) * .pi / 180
        let y = sin(dl) * cos(p2)
        let x = cos(p1) * sin(p2) - sin(p1) * cos(p2) * cos(dl)
        let deg = atan2(y, x) * 180 / .pi
        return (deg + 360).truncatingRemainder(dividingBy: 360)
    }

    /// Signed smallest difference a − b in (−180, 180].
    static func delta(_ a: Double, _ b: Double) -> Double {
        var d = (a - b).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d <= -180 { d += 360 }
        return d
    }
}

private struct L20UnderBarKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The page's first block is full-bleed (a map or a picture): `PlayScreen` puts it right under its bar, without
    /// the card gap that text content keeps below the bar (HTML: the map touches the bar).
    var l20UnderBar: Bool {
        get { self[L20UnderBarKey.self] }
        set { self[L20UnderBarKey.self] = newValue }
    }
}

extension View {
    /// See `EnvironmentValues.l20UnderBar`.
    func l20UnderBar(_ on: Bool = true) -> some View {
        environment(\.l20UnderBar, on)
    }
}
