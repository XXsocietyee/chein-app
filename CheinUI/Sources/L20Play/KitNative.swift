import CheinDesign
import CheinRoute
import L19Games
import SwiftUI
#if os(iOS)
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
        return DataScannerViewController.isSupported && DataScannerViewController.isAvailable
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
    #if os(iOS)
    private let pedometer = CMPedometer()
    #endif

    func start() {
        #if os(iOS)
        guard !running, CMPedometer.isStepCountingAvailable() else { return }
        running = true
        pedometer.startUpdates(from: Date()) { [weak self] data, _ in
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
