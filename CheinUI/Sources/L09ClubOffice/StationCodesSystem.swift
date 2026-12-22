import CheinDesign
import CoreTransferable
import Foundation
import SwiftUI
import UniformTypeIdentifiers
#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(UIKit)
import UIKit
#endif
#if canImport(VisionKit) && os(iOS)
import VisionKit
#endif

// MARK: - station-codes: system surfaces (camera, scanner, print panel, share)
//
// The app's existing scanner is VisionKit's `DataScannerViewController` (`L08ScannerView` in L08Clubs,
// `App/NativeQRScanner.swift` in the app target). L09ClubOffice cannot import either (Package.swift may not change),
// so this is the same scanner, set up the same way, in this module. The camera is asked for only when a station is tapped.

enum StationCodesCameraAccess: Equatable {
    case granted
    case refused
    /// No camera or no scanner on this device (simulator, Mac): type the letters instead.
    case unavailable
}

enum StationCodesCamera {
    @MainActor static var scannerReady: Bool {
        #if canImport(VisionKit) && os(iOS)
        return DataScannerViewController.isSupported
        #else
        return false
        #endif
    }

    /// Asks the system the first time (never at launch); afterwards reports the person's answer.
    @MainActor static func access() async -> StationCodesCameraAccess {
        #if canImport(AVFoundation) && os(iOS)
        guard scannerReady else { return .unavailable }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .granted
        case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video) ? .granted : .refused
        default: return .refused
        }
        #else
        return .unavailable
        #endif
    }
}

#if canImport(VisionKit) && os(iOS)
struct StationCodesScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        guard !context.coordinator.started else { return }
        context.coordinator.started = true
        try? controller.startScanning()
    }

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        var started = false
        private var delivered = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !delivered else { return }
            for item in addedItems {
                if case .barcode(let code) = item, let value = code.payloadStringValue, !value.isEmpty {
                    delivered = true
                    onCode(value)
                    return
                }
            }
        }
    }
}
#endif

enum StationCodesPrinter {
    /// Opens the system print panel with the PDF. Returns false where printing is not available.
    @MainActor @discardableResult
    static func present(_ pdf: Data, jobName: String) -> Bool {
        #if canImport(UIKit) && os(iOS)
        guard UIPrintInteractionController.isPrintingAvailable else { return false }
        let info = UIPrintInfo.printInfo()
        info.outputType = .grayscale
        info.jobName = jobName
        let controller = UIPrintInteractionController.shared
        controller.printInfo = info
        controller.printingItem = pdf
        controller.present(animated: true, completionHandler: nil)
        return true
        #else
        return false
        #endif
    }

    @MainActor static var available: Bool {
        #if canImport(UIKit) && os(iOS)
        return UIPrintInteractionController.isPrintingAvailable
        #else
        return false
        #endif
    }
}

/// The same pages as a PDF file for the system share sheet (存成 PDF), drawn when the person shares.
struct StationCodesPDFFile: Transferable, Sendable {
    let stations: [StationCodesStation]
    let leftOut: Set<String>
    let size: StationCodesSize
    let lang: CheinLang

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { file in
            guard let data = StationCodesPDF.data(stations: file.stations, leftOut: file.leftOut, size: file.size, lang: file.lang) else {
                throw CocoaError(.fileWriteUnknown)
            }
            return data
        }
        .suggestedFileName { StationCodesPDF.fileName($0.lang) }
    }
}
