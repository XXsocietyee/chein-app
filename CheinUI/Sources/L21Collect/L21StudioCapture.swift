import CheinDesign
import CheinRoute
import Foundation
import ImageIO
import SceneKit
import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif
#if canImport(QuickLookThumbnailing)
import QuickLookThumbnailing
#endif
#if os(iOS) && canImport(RealityKit) && !targetEnvironment(simulator)
import AVFoundation
import RealityKit
import UIKit
#endif

// MARK: - sc-make (L21Studio): walking around it
//
// Apple's Object Capture (RealityKit, iOS 17): `ObjectCaptureSession` shown by `ObjectCaptureView`, then
// `PhotogrammetrySession` on the phone (`.reduced`, the only iOS detail). The ring, the hints and the shutter are the
// system's; the page puts only its title and the leave button around them, plus the count and the next step.
// The types do not exist for the simulator or macOS: they stay behind the compile check below, and
// `ObjectCaptureSession.isSupported` decides at run time. Every other build goes straight to choosing a model file.
// Pictures and the model live in the app's caches folder (`L21StudioFiles`); they are removed after sending or giving up.

enum L21StudioCaptureSupport {
    /// This phone can scan (LiDAR, iOS 17, a device build).
    @MainActor static var canScan: Bool {
        #if os(iOS) && canImport(RealityKit) && !targetEnvironment(simulator)
        return ObjectCaptureSession.isSupported && PhotogrammetrySession.isSupported
        #else
        return false
        #endif
    }
}

/// Builds the model from the pictures. Lives outside the page, so the merchant can leave while it works and come back.
@MainActor final class L21StudioBuilder: ObservableObject {
    static let shared = L21StudioBuilder()

    enum Phase: Equatable {
        case idle
        case building
        case done(URL)
        case failed
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var progress: Double = 0
    /// The capture folder being built (pictures, checkpoint, model).
    private(set) var folder: URL?
    /// Whose build this is (account + shop): another account or shop sees no build at all.
    private(set) var key: String?
    private var work: Task<Void, Never>?

    var isBuilding: Bool { phase == .building }

    /// `folder` holds `Images/` and `Checkpoint/`; the model is written next to them as `model.usdz`.
    func build(folder: URL, key: String?) {
        work?.cancel()
        phase = .building
        progress = 0
        self.folder = folder
        self.key = key
        let images = folder.appendingPathComponent("Images", isDirectory: true)
        let checkpoint = folder.appendingPathComponent("Checkpoint", isDirectory: true)
        let output = folder.appendingPathComponent("model.usdz")
        #if os(iOS) && canImport(RealityKit) && !targetEnvironment(simulator)
        work = Task { [weak self] in
            do {
                var configuration = PhotogrammetrySession.Configuration()
                configuration.checkpointDirectory = checkpoint
                let session = try PhotogrammetrySession(input: images, configuration: configuration)
                try session.process(requests: [.modelFile(url: output, detail: .reduced)])
                for try await event in session.outputs {
                    guard let self else { return }
                    switch event {
                    case .requestProgress(_, let fraction):
                        self.progress = fraction
                    case .requestComplete(_, .modelFile(let url)):
                        self.progress = 1
                        self.phase = .done(url)
                        return
                    case .requestError, .processingCancelled:
                        self.phase = .failed
                        return
                    default:
                        break
                    }
                }
                guard let self else { return }
                self.phase = FileManager.default.fileExists(atPath: output.path) ? .done(output) : .failed
            } catch {
                self?.phase = .failed
            }
        }
        #else
        phase = .failed
        #endif
    }

    func reset() {
        work?.cancel()
        work = nil
        phase = .idle
        progress = 0
        folder = nil
        key = nil
    }

    /// A build nobody wants (failed, or scanned again): its pictures and model go, nothing else.
    func discard() {
        if let folder { try? FileManager.default.removeItem(at: folder) }
        reset()
    }

    #if DEBUG
    /// Tests: a finished or failed build without a camera.
    func setForTests(_ phase: Phase, folder: URL? = nil, key: String? = nil) {
        self.phase = phase
        self.folder = folder
        self.key = key
    }
    #endif
}

/// One small picture of the model (never a capture picture), as a PNG with a clear ground: the collection and the
/// outline on the stand draw 还没找到 from exactly this picture as a template. Quick Look first; if its picture is
/// opaque, SceneKit draws the model once on a clear background.
enum L21StudioThumbnail {
    static let side: CGFloat = 512

    static func make(model: URL, into folder: URL) async -> URL? {
        var picture: CGImage?
        #if canImport(QuickLookThumbnailing)
        let request = QLThumbnailGenerator.Request(fileAt: model, size: CGSize(width: side, height: side), scale: 1, representationTypes: .thumbnail)
        if let representation = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request), isClear(representation.cgImage) {
            picture = representation.cgImage
        }
        #endif
        if picture == nil { picture = await rendered(model) }
        guard let picture, isClear(picture) else { return nil }
        return writePNG(picture, to: folder.appendingPathComponent("thumbnail.png"))
    }

    /// Has an alpha channel and its four corners are clear (a template, not a square).
    static func isClear(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return false
        default: break
        }
        let w = image.width, h = image.height
        guard w > 0, h > 0 else { return false }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.clear(CGRect(x: 0, y: 0, width: w, height: h))
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return false }
        let corners = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]
        return corners.allSatisfy { x, y in pixels[(y * w + x) * 4 + 3] == 0 }
    }

    /// PNG with its alpha channel.
    static func writePNG(_ image: CGImage, to url: URL) -> URL? {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? url : nil
    }

    /// The model drawn once by SceneKit on a clear background, the camera framing its bounds. USDZ only.
    @MainActor static func rendered(_ model: URL) async -> CGImage? {
        guard model.pathExtension.lowercased() == "usdz", let scene = try? SCNScene(url: model, options: nil) else { return nil }
        scene.background.contents = CGColor(gray: 0, alpha: 0)
        let (low, high) = scene.rootNode.boundingBox
        let center = SCNVector3((low.x + high.x) / 2, (low.y + high.y) / 2, (low.z + high.z) / 2)
        let size = max(high.x - low.x, high.y - low.y, high.z - low.z)
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.position = SCNVector3(center.x, center.y + size * 0.25, center.z + size * 1.8)
        camera.look(at: center)
        scene.rootNode.addChildNode(camera)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        renderer.autoenablesDefaultLighting = true
        let snapshot = renderer.snapshot(atTime: 0, with: CGSize(width: side, height: side), antialiasingMode: .multisampling4X)
        #if canImport(UIKit)
        return snapshot.cgImage
        #else
        return snapshot.cgImage(forProposedRect: nil, context: nil, hints: nil)
        #endif
    }

    static func image(at url: URL?) -> CGImage? {
        guard let url, let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

/// The file types the import accepts.
enum L21StudioModelTypes {
    static var all: [UTType] {
        var out: [UTType] = [.usdz]
        if let glb = UTType(filenameExtension: "glb") { out.append(glb) }
        return out
    }
}

/// Copies a picked model into the caches folder (security-scoped read) and checks it against the server's rules.
enum L21StudioImport {
    enum Outcome: Equatable {
        case ready(L21StudioModelFile)
        case refused(name: String, check: L21StudioFiles.Check)
        case unreadable
    }

    /// `sessions`: the account and shop's folder; the relative path is kept against `root`.
    static func take(_ picked: URL, sessions: URL, root: URL = L21StudioFiles.root) -> Outcome {
        let scoped = picked.startAccessingSecurityScopedResource()
        defer { if scoped { picked.stopAccessingSecurityScopedResource() } }
        let name = picked.lastPathComponent
        let bytes = Int64((try? picked.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        let check = L21StudioFiles.checkModel(name: name, bytes: bytes)
        guard check == .fine else { return .refused(name: name, check: check) }
        let folder = L21StudioFiles.newSession(in: sessions)
        let copy = folder.appendingPathComponent("model." + (name as NSString).pathExtension.lowercased())
        do {
            try FileManager.default.copyItem(at: picked, to: copy)
        } catch {
            return .unreadable
        }
        return .ready(L21StudioModelFile(relativePath: L21StudioFiles.relativePath(of: copy, in: root), displayName: name, bytes: bytes, origin: .file))
    }
}

#if os(iOS) && canImport(RealityKit) && !targetEnvironment(simulator)
/// The camera part (dark): the system's capture view with our title and leave button, the count and the next step.
struct L21StudioCaptureView: View {
    enum Step: Equatable { case starting, ready, capturing, flip, finishing, failed, noRoom, noCamera }

    let title: String
    /// The account and shop's folder: this scan's pictures and model go in there.
    let sessions: URL
    let leave: () -> Void
    /// The pictures are taken: build the model from this folder.
    let finished: (URL) -> Void
    /// The page's state id follows the step (ready, capturing, low-light, flip) for the review panel and tests.
    let report: (String) -> Void
    /// 导入模型文件: the file picker instead of scanning (until the first round starts).
    let importFile: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @State private var session: ObjectCaptureSession?
    @State private var step: Step = .starting
    @State private var pass = 1
    @State private var shots = 0
    @State private var passDone = false
    @State private var dark = false
    @State private var folder: URL?
    @State private var tasks: [Task<Void, Never>] = []

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        CheinNavigationRoot {
            ZStack(alignment: .bottom) {
                Color.black.ignoresSafeArea()
                if let session {
                    ObjectCaptureView(session: session)
                        .ignoresSafeArea()
                }
                controls
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, 24)
            }
            .navigationTitle(title)
            .l21InlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { giveUp() } label: { Label(t("离开", "Leave"), systemImage: "xmark") }
                        .labelStyle(.iconOnly)
                }
            }
        }
        .environment(\.cheinPalette, .player)
        .environment(\.colorScheme, .dark)
        .cheinPageColorScheme(.dark)
        .cheinRoleBoundary(fixed: .dark)
        .preferredColorScheme(.dark)
        .task { await start() }
        .onDisappear { tasks.forEach { $0.cancel() } }
        .cheinHaptic(.success, trigger: passDone)
    }

    @ViewBuilder private var controls: some View {
        VStack(spacing: 12) {
            Text(headline)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if step == .capturing || step == .flip {
                Text(t("\(shots) 张照片", "\(shots) pictures"))
                    .font(.chein(.subhead).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.72))
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : .default, value: shots)
            }
            switch step {
            case .ready:
                Button(t("开始绕圈", "Start walking around")) { session?.startCapturing() }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                importButton
            case .capturing:
                Button(pass == 1 ? t("翻过来，扫底下", "Turn it over") : t("做模型", "Build the model")) { next() }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    .disabled(!passDone)
            case .flip:
                Button(t("翻好了", "It's turned over")) { secondPass() }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                Button(t("底下不用扫", "Skip the underside")) { finish() }
                    .buttonStyle(.cheinText)
            case .failed:
                Button(t("再扫一次", "Scan again")) { restart() }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            case .noCamera:
                Button(t("去设置", "Open Settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                importButton
            case .noRoom, .starting:
                importButton
            case .finishing:
                EmptyView()
            }
        }
    }

    /// Until the first round starts, a file can be chosen instead.
    private var importButton: some View {
        Button(t("导入模型文件", "Import a model file")) { importFile() }
            .buttonStyle(.cheinText)
    }

    private var headline: String {
        switch step {
        case .starting: return t("对准要扫的东西", "Point at the object")
        case .ready: return t("框住它", "Fit the box to it")
        case .capturing:
            if dark { return t("太暗了", "Too dark") }
            if passDone { return t("这一圈好了", "This round is done") }
            return pass == 1 ? t("绕着它走一圈", "Walk around it") : t("再绕一圈", "Once more around")
        case .flip: return t("翻过来", "Turn it over")
        case .finishing: return t("正在收好照片", "Saving the pictures")
        case .failed: return t("没扫成", "The scan stopped")
        case .noRoom: return t("手机空间不够", "Not enough space")
        case .noCamera: return t("没有相机权限", "No camera access")
        }
    }

    private func start() async {
        guard session == nil else { return }
        // Ask first; on a no, say so (never "the pictures weren't clear").
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else { step = .noCamera; return }
        default:
            step = .noCamera
            return
        }
        guard L21StudioFiles.hasRoomForCapture(free: L21StudioFiles.freeBytes()) else {
            step = .noRoom
            return
        }
        let folder = L21StudioFiles.newSession(in: sessions)
        self.folder = folder
        let next = ObjectCaptureSession()
        var configuration = ObjectCaptureSession.Configuration()
        configuration.checkpointDirectory = folder.appendingPathComponent("Checkpoint", isDirectory: true)
        next.start(imagesDirectory: folder.appendingPathComponent("Images", isDirectory: true), configuration: configuration)
        session = next
        tasks.append(Task { @MainActor in
            for await state in next.stateUpdates {
                switch state {
                case .ready:
                    // The system box appears once detecting starts.
                    _ = next.startDetecting()
                    step = .ready
                    report("ready")
                case .detecting:
                    step = .ready
                case .capturing:
                    if step != .flip { step = .capturing; report("capturing") }
                case .finishing:
                    step = .finishing
                case .completed:
                    if let folder = self.folder { finished(folder) }
                case .failed:
                    step = .failed
                    report("process-error")
                default:
                    break
                }
            }
        })
        tasks.append(Task { @MainActor in
            for await feedback in next.feedbackUpdates {
                let low = feedback.contains(.environmentLowLight) || feedback.contains(.environmentTooDark)
                if low != dark { dark = low; report(low ? "low-light" : "capturing") }
            }
        })
        // The count and the end of a round, read while the session runs.
        tasks.append(Task { @MainActor in
            while !Task.isCancelled {
                shots = next.numberOfShotsTaken
                if next.userCompletedScanPass != passDone { passDone = next.userCompletedScanPass }
                try? await Task.sleep(nanoseconds: 400_000_000)
            }
        })
    }

    private func next() {
        if pass == 1 {
            step = .flip
            report("flip")
        } else {
            finish()
        }
    }

    private func secondPass() {
        pass = 2
        passDone = false
        session?.beginNewScanPassAfterFlip()
        step = .capturing
        report("capturing")
    }

    private func finish() {
        step = .finishing
        session?.finish()
    }

    private func restart() {
        tasks.forEach { $0.cancel() }
        tasks = []
        session?.cancel()
        session = nil
        if let folder { try? FileManager.default.removeItem(at: folder) }
        folder = nil
        pass = 1
        passDone = false
        step = .starting
        Task { await start() }
    }

    /// Leaving mid-scan throws the pictures away.
    private func giveUp() {
        tasks.forEach { $0.cancel() }
        session?.cancel()
        if let folder { try? FileManager.default.removeItem(at: folder) }
        leave()
    }
}
#endif

extension View {
    func l21InlineTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}
