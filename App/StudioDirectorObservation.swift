#if DEBUG
import AVFoundation
import SwiftUI
import VisionKit

/// Compare only a tapped sign with the public label. A match cannot establish presence,
/// safety, opening hours or a correct puzzle response. No photo or transcript leaves the scanner.
enum StudioSignComparison {
    static func overlaps(landmark: String, sign: String) -> Bool {
        guard StudioSitePuzzle.allowsVisit(landmark), sign.count <= 160 else { return false }
        func compact(_ text: String) -> String {
            text.precomposedStringWithCompatibilityMapping.lowercased().filter { $0.isLetter || $0.isNumber }
        }
        let name = compact(landmark), seen = compact(sign)
        guard name.count >= 4, seen.count >= 4, seen.contains(where: \.isLetter) else { return false }
        return seen.contains(name) || name.hasSuffix(seen)
    }
}

@MainActor struct StudioDirectorObservation: View {
    let landmark: String
    var verify: ((@escaping () -> Void) -> Void)? = nil
    @Environment(\.scenePhase) private var phase
    @State private var consent = false
    @State private var scanning = false
    @State private var result = ""
    @State private var generation = UUID()

    var body: some View {
        Button("用相机对照标牌文字") { consent = true }
            .accessibilityIdentifier("studio.observation.scan")
            .alert("仅对照公共标牌？", isPresented: $consent) {
                Button("继续") {
                    let token = UUID()
                    generation = token
                    if let verify { verify { start(token) } } else { start(token) }
                }
                Button("手动观察", role: .cancel) {}
            } message: {
                Text("请在安全处停稳，避开人脸、车牌和私人信息。仅用本机实时取景，不存照片，不上传识别结果，不用于判题或到访核验。")
            }
            .sheet(isPresented: $scanning) {
                VStack {
                    Text("点按画面中的标牌文字进行对照。")
                    StudioSignCamera(landmark: landmark) { match in
                        guard scanning, phase == .active else { return }
                        scanning = false
                        switch match {
                        case .some(true): result = "字样与地标相符，仍需自行观察。这不能证明到访。"
                        case .some(false): result = "未匹配到地标字样，请手动对照或查档。"
                        case nil: result = "本机文字扫描不可用，请手动对照或查档。"
                        }
                    }
                    Button("关闭相机") { scanning = false }
                }
                .task {
                    do { try await Task.sleep(for: .seconds(25)) } catch { return }
                    scanning = false
                }
            }
            .onChange(of: phase) { _, state in
                if state != .active { scanning = false }
                if state == .background { generation = UUID(); result = "" }
            }
            .onDisappear { generation = UUID(); scanning = false; result = "" }
        if !result.isEmpty { Text(verbatim: result).font(.caption) }
    }

    private func start(_ token: UUID) {
        guard generation == token, phase == .active, StudioSitePuzzle.allowsVisit(landmark) else { return }
        result = ""
        guard let reason = Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String,
              !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              DataScannerViewController.isSupported else {
            result = "这台设备不支持文字扫描，请手动对照或查档。"
            return
        }
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    guard generation == token else { return }
                    result = granted ? "已获相机许可，请再次点按开始。" : "未获得相机许可，请手动对照或查档。"
                }
            }
            return
        }
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized, DataScannerViewController.isAvailable else {
            result = "相机不可用，请手动对照或查档。"
            return
        }
        scanning = true
    }
}

@MainActor private struct StudioSignCamera: UIViewControllerRepresentable {
    let landmark: String
    let finish: (Bool?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let camera = DataScannerViewController(
            recognizedDataTypes: [.text(languages: ["zh-Hans", "en-US"])],
            qualityLevel: .balanced, recognizesMultipleItems: true, isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true, isGuidanceEnabled: true, isHighlightingEnabled: true
        )
        camera.delegate = context.coordinator
        Task { @MainActor [weak camera] in
            guard let camera, camera.delegate != nil, UIApplication.shared.applicationState == .active else { return }
            do { try camera.startScanning() } catch { finish(nil) }
        }
        return camera
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}
    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.delegate = nil
        controller.stopScanning()
    }

    @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        private let parent: StudioSignCamera
        init(_ parent: StudioSignCamera) { self.parent = parent }

        func dataScanner(_ camera: DataScannerViewController, didTapOn item: RecognizedItem) {
            guard case let .text(value) = item, camera.isScanning, UIApplication.shared.applicationState == .active else { return }
            camera.stopScanning()
            parent.finish(StudioSignComparison.overlaps(landmark: parent.landmark, sign: value.transcript))
        }

        func dataScanner(_ camera: DataScannerViewController,
                         becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            camera.stopScanning()
            parent.finish(nil)
        }
    }
}
#endif
