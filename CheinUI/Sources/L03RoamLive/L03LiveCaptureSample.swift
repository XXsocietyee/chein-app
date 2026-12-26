#if DEBUG
import SwiftUI
import CheinDesign
import CheinRoute

/// Pictures for 28 (std-poi-parts-1224): the three place-page parts on scripted engines, CheinHost and previews only.
/// No real camera, no upload, no report: the scripted camera "takes" a grey picture, every upload answers failed and
/// nothing is sent. The review is made up (no player data).
/// - `poi-detail@live-review`: the live page whose review list answers one review with its ⋯ (屏蔽 / 举报);
/// - `poi-detail@live-report`: the report sheet (举报评价) over the page ground;
/// - `poi-detail@live-photo` / `@live-photo-failed` / `@live-photo-denied`: the photo cover aiming, after a failed
///   upload (picture kept, 重拍 / 重试) and with the camera refused;
/// - `poi-detail@live-shop`: opened by a shop id (`merchantId`) whose shop has no place: the shop's own blocks only;
/// - `poi-detail@live-scan` / `@live-scan-denied`: the scanner over a scripted camera with the unknown-code line, and
///   with the camera refused.
enum L03LiveCaptureSample {
    static let states: Set<String> = [
        "live-review", "live-report", "live-photo", "live-photo-failed", "live-photo-denied", "live-scan", "live-scan-denied",
        "live-shop"
    ]

    static func handles(_ pageID: String, _ state: String) -> Bool {
        pageID == "poi-detail" && states.contains(state)
    }
}

@MainActor struct L03LiveCaptureRoot: View {
    let state: String
    @StateObject private var photo: L03LivePhotoEngine
    @StateObject private var scan: L03LiveScanEngine

    init(state: String) {
        self.state = state
        _photo = StateObject(wrappedValue: L03LivePhotoEngine(kept: state == "live-photo-failed"))
        _scan = StateObject(wrappedValue: L03LiveScanEngine(phase: state == "live-scan-denied" ? .denied : .ready))
    }

    var body: some View {
        switch state {
        case "live-review":
            L03LiveSampleRoot(pageID: "poi-detail", params: [:], review: true)
        case "live-shop":
            L03LiveSampleRoot(pageID: "poi-detail", params: [:], shop: true)
        case "live-report":
            CheinColor.ground
                .ignoresSafeArea()
                .sheet(isPresented: .constant(true)) {
                    L03SheetHost(tall: true) {
                        L03ReviewReportSheet(target: .review(id: 1)) { _ in }
                    }
                }
        default:
            // The app presents the cameras over the whole screen, so the pictures do too (no bar of the page behind).
            Color.black
                .ignoresSafeArea()
                .fullScreenCover(isPresented: .constant(true)) { camera }
        }
    }

    @ViewBuilder private var camera: some View {
        switch state {
        case "live-photo-failed":
            L03PhotoCapturePage(engine: photo, lead: nil, start: L03PhotoFlow(phase: .failed), done: { _ in }, cancel: {})
        case "live-photo-denied":
            L03PhotoCapturePage(engine: photo, lead: nil, start: L03PhotoFlow(phase: .denied), done: { _ in }, cancel: {})
        case "live-scan", "live-scan-denied":
            L03ScannerPage(engine: scan, unknown: state == "live-scan", done: { _ in }, cancel: {})
        default:
            L03PhotoCapturePage(engine: photo, lead: nil, done: { _ in }, cancel: {})
        }
    }
}

/// A camera that takes a grey picture after a moment; every upload answers failed (nothing is sent).
@MainActor final class L03LivePhotoEngine: L03PhotoEngine {
    private var kept: Bool

    init(kept: Bool) {
        self.kept = kept
        super.init()
    }

    override func cameraAccess() async -> L03CameraAccess { .granted }

    override func camera(finished: @escaping (L03ShotResult) -> Void) -> AnyView? {
        AnyView(Color.black.task { await self.shoot(finished) })
    }

    private func shoot(_ finished: @escaping (L03ShotResult) -> Void) async {
        try? await Task.sleep(nanoseconds: 800_000_000)
        kept = true
        objectWillChange.send()
        finished(.taken)
    }

    override var preview: AnyView? {
        guard kept else { return nil }
        return AnyView(LinearGradient(colors: [Color(white: 0.42), Color(white: 0.14)], startPoint: .top, endPoint: .bottom))
    }

    override func upload() async -> L03PhotoUpload {
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        return .failed
    }

    override func discard() {
        kept = false
        objectWillChange.send()
    }
}

/// A scanner whose camera is a dark stage; it never reads a code.
@MainActor final class L03LiveScanEngine: L03ScanEngine {
    @Published private var torchOn = false

    init(phase: L03ScanPhase) {
        super.init()
        self.phase = phase
    }

    override func camera(onCode: @escaping (String) -> Void) -> AnyView? {
        AnyView(LinearGradient(colors: [Color(white: 0.24), Color(white: 0.06)], startPoint: .top, endPoint: .bottom))
    }

    override var torchAvailable: Bool { true }

    override func setTorch(_ on: Bool) -> Bool {
        torchOn = on
        return true
    }
}

#Preview("poi-detail@live-photo-failed") { L03LiveCaptureRoot(state: "live-photo-failed") }
#Preview("poi-detail@live-scan") { L03LiveCaptureRoot(state: "live-scan") }
#Preview("poi-detail@live-report") { L03LiveCaptureRoot(state: "live-report") }
#endif
