import SwiftUI
import CheinDesign
import CheinRoute

// poi-detail · 我的进度: the photo of a check-in and the code scanner as native full-screen covers in the look of the
// app's camera pages (std-poi-parts-1224): the stamp camera `p3-stamp-camera` (black stage, rounded finder, round ×,
// 76 pt shutter, 重拍 / 重试 under the picture) and the scan page `play-scan` (corner frame over the camera, the HTML
// hint above it, 手电筒). The engines stay in the app: it subclasses `L03PhotoEngine` around the same uploader
// (`makeChallengePOIPhotoUploader`), the same stamp camera and the same permission prompts, and `L03ScanEngine`
// around the same `NativeQRScanner` session and camera. The module draws the frame, the states and the words.

// MARK: - Photo

/// The camera permission, as the old capture asked for it (the app's own prompt first, then the system's).
public enum L03CameraAccess: Equatable, Sendable {
    case granted
    /// Refused or restricted: 相机没有打开 · 打开设置.
    case denied
    /// No camera on this device or it would not open: 相机暂时打不开 · 重试.
    case unavailable
    /// The player closed the app's own prompt: nothing changes.
    case declined
}

public enum L03ShotResult: Equatable, Sendable {
    /// A picture was taken; the engine keeps it for the upload.
    case taken
    case cancelled
    case failed
}

public enum L03PhotoUpload: Equatable, Sendable {
    /// The uploaded photo's address, only from the scoped uploader.
    case uploaded(String)
    case failed
}

/// The photo engine of one check-in. The base has no camera, so a page without the app's subclass takes no photo.
@MainActor open class L03PhotoEngine: ObservableObject {
    public init() {}

    open func cameraAccess() async -> L03CameraAccess { .unavailable }
    /// The system camera for one picture; `finished` is called once. The engine keeps the picture it returns.
    open func camera(finished: @escaping (L03ShotResult) -> Void) -> AnyView? { nil }
    /// The kept picture, filling its frame.
    open var preview: AnyView? { nil }
    /// Uploads the kept picture (again after a failure); the picture stays until 重拍.
    open func upload() async -> L03PhotoUpload { .failed }
    /// 重拍 or close: the kept picture is dropped.
    open func discard() {}
    open func openSettings() {}
}

/// The steps of the photo cover. A success exists only after the upload answered with an address.
struct L03PhotoFlow: Equatable {
    enum Phase: Equatable {
        case aim, denied, cameraFailed, uploading, failed
        case uploaded(String)
    }

    var phase: Phase = .aim

    /// True: open the camera now.
    mutating func access(_ access: L03CameraAccess) -> Bool {
        switch access {
        case .granted:
            phase = .aim
            return true
        case .denied: phase = .denied
        case .unavailable: phase = .cameraFailed
        case .declined: break
        }
        return false
    }

    /// True: start the upload of the kept picture.
    mutating func shot(_ result: L03ShotResult) -> Bool {
        switch result {
        case .taken:
            phase = .uploading
            return true
        case .cancelled:
            return false
        case .failed:
            phase = .cameraFailed
            return false
        }
    }

    /// Only an upload that is still awaited counts; an empty address is a failure.
    mutating func uploaded(_ result: L03PhotoUpload) {
        guard phase == .uploading else { return }
        switch result {
        case .uploaded(let url) where !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
            phase = .uploaded(url)
        default:
            phase = .failed
        }
    }

    /// 重试 after a failed upload: the same picture goes again.
    mutating func retry() -> Bool {
        guard phase == .failed else { return false }
        phase = .uploading
        return true
    }

    mutating func retake() { phase = .aim }

    var url: String? {
        if case .uploaded(let url) = phase { return url }
        return nil
    }

    /// The picture is on screen (uploading, failed or done).
    var showsPicture: Bool {
        switch phase {
        case .uploading, .failed, .uploaded: return true
        case .aim, .denied, .cameraFailed: return false
        }
    }
}

/// Old words of the photo capture and the scanner (Localizable `playx.poi.*`, `roam.poi.photo.title`, `scanner.*`),
/// word for word; the HTML `play-scan` hint; and the few new lines (marked).
enum L03CaptureCopy {
    static let photoTitle = CheinCopy(zh: "拍照打卡", en: "Photo check-in")
    static let photoLead = CheinCopy(zh: "拍下你到达这里的样子", en: "Take a photo of yourself arriving here")
    static let photoPrivacy = CheinCopy(zh: "照片只作挑战凭证，不会公开", en: "The photo is only proof for this challenge and is never made public.")
    static let shoot = CheinCopy(zh: "拍照", en: "Take photo")
    static let retake = CheinCopy(zh: "重拍", en: "Retake")
    static let uploading = CheinCopy(zh: "正在上传…", en: "Uploading…")
    /// p3-stamp-camera 相机没有打开 with the old consent line.
    static let cameraOffTitle = CheinCopy(zh: "相机没有打开", en: "Camera didn’t open")
    static let cameraDenied = CheinCopy(zh: "相机权限已关闭，请在设置中开启后再拍照", en: "Camera access is off. Turn it on in Settings to take the photo.")
    static let cameraFailed = CheinCopy(zh: "相机暂时打不开，请重试", en: "The camera couldn’t open. Please try again.")
    /// New: the picture stays, so the line no longer says 请重拍.
    static let uploadFailed = CheinCopy(zh: "照片没有上传成功", en: "The photo didn’t upload")
    static let openSettings = CheinCopy(zh: "打开设置", en: "Open Settings")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let picture = CheinCopy(zh: "已拍摄的照片", en: "Photo taken")

    // Scanner. The hint is the HTML play-scan's.
    static let scanAim = CheinCopy(zh: "对准站点的城瘾码", en: "Aim at the stop's Chein code")
    static let scanWhere = CheinCopy(zh: "码牌一般贴在门口或柜台上", en: "The code is usually by the door or on the counter")
    static let scanFrame = CheinCopy(zh: "扫码框", en: "Scan frame")
    static let torch = CheinCopy(zh: "手电筒", en: "Flashlight")
    /// New: an unknown code; scanning goes on.
    static let unknownCode = CheinCopy(zh: "无法识别这个码，换一个试试", en: "This code can't be read. Try another.")
    static let askTitle = CheinCopy(zh: "允许访问相机", en: "Allow camera access")
    static let askHint = CheinCopy(zh: "使用相机扫描二维码。你可以随时取消。", en: "Use your camera to scan a QR code. You can cancel at any time.")
    static let allowCamera = CheinCopy(zh: "允许使用相机", en: "Allow camera")
    static let deniedTitle = CheinCopy(zh: "相机访问已关闭", en: "Camera access is off")
    static let deniedHint = CheinCopy(zh: "请在“设置”中允许此应用访问相机，然后返回扫描。", en: "Allow camera access for this app in Settings, then return to scan.")
    static let restrictedTitle = CheinCopy(zh: "相机访问受限", en: "Camera access is restricted")
    static let restrictedHint = CheinCopy(zh: "设备限制导致此应用无法使用相机。", en: "A device restriction prevents this app from using the camera.")
    static let unsupportedTitle = CheinCopy(zh: "不支持扫描", en: "Scanning isn’t supported")
    static let unsupportedHint = CheinCopy(zh: "扫描二维码需要受支持的 iPhone 或 iPad，无法在模拟器中使用。", en: "QR scanning requires a supported iPhone or iPad and isn't available in Simulator.")
    static let unavailableTitle = CheinCopy(zh: "相机暂不可用", en: "Camera is unavailable")
    static let unavailableHint = CheinCopy(zh: "扫描无法启动或已中断。请在相机可用时重试。", en: "Scanning couldn't start or was interrupted. Try again when the camera is available.")
    static let misconfiguredHint = CheinCopy(zh: "相机扫码暂不可用。", en: "Camera scanning isn't available right now.")
    static let pausedTitle = CheinCopy(zh: "扫描已暂停", en: "Scanning paused")
    static let pausedHint = CheinCopy(zh: "返回应用以继续扫描。", en: "Return to the app to continue scanning.")
    /// HTML play-scan 再扫一次: after the server refused a scanned code.
    static let scanAgain = CheinCopy(zh: "再扫一次", en: "Scan again")
}

/// The photo cover of a check-in: the finder shows the lead and the shutter; the picture uploads at once and stays on
/// screen while it uploads and after a failure (重试 sends it again, 重拍 drops it). `done` gets the address only after
/// the upload answered.
@MainActor
struct L03PhotoCapturePage: View {
    @ObservedObject var engine: L03PhotoEngine
    let lead: String?
    let done: (String) -> Void
    let cancel: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var flow: L03PhotoFlow
    @State private var showingCamera = false
    @State private var asking = false
    /// Each upload has its ticket: an answer for an older picture changes nothing.
    @State private var ticket = 0
    @State private var successTicks = 0
    @State private var failTicks = 0
    @State private var delivered = false

    init(engine: L03PhotoEngine, lead: String?, start: L03PhotoFlow = L03PhotoFlow(), done: @escaping (String) -> Void, cancel: @escaping () -> Void) {
        self.engine = engine
        self.lead = lead
        self.done = done
        self.cancel = cancel
        _flow = State(initialValue: start)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    stage
                        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                    texts
                        .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
                        .padding(.horizontal, CheinSpace.titleToContent)
                    controls
                        .padding(.top, CheinSpace.titleToContent)
                        .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 2)
                        .padding(.bottom, CheinSpace.sectionTop)
                }
                .padding(.top, CheinHit.minimum + CheinRadius.s)
            }
            .scrollBounceBehavior(.basedOnSize)
            topBar
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: flow)
        .cheinCover(isPresented: $showingCamera, showsClose: false) {
            if let camera = engine.camera(finished: { result in took(result) }) {
                camera.ignoresSafeArea()
            }
        }
        .onChange(of: flow.url) { _, url in
            guard let url, !delivered else { return }
            delivered = true
            successTicks += 1
            done(url)
        }
        .cheinHaptic(.success, trigger: successTicks)
        .cheinHaptic(.warning, trigger: failTicks)
    }

    private var topBar: some View {
        ZStack {
            Text(L03CaptureCopy.photoTitle.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinHit.minimum + CheinSpace.side)
                .accessibilityAddTraits(.isHeader)
            HStack {
                CheinGlassClose { close() }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .frame(minHeight: CheinHit.minimum)
    }

    /// The 4 : 5 finder; at the accessibility sizes a refused camera is as tall as its words, or 打开设置 / 重试 would be
    /// cut off by the frame.
    @ViewBuilder private var stage: some View {
        if typeSize.isAccessibilitySize, flow.phase == .denied || flow.phase == .cameraFailed {
            finder.fixedSize(horizontal: false, vertical: true)
        } else {
            finder.aspectRatio(4 / 5, contentMode: .fit)
        }
    }

    @ViewBuilder private var finder: some View {
        ZStack {
            CheinColor.surface
            if flow.showsPicture, let preview = engine.preview {
                Color.clear
                    .overlay { preview }
                    .clipped()
                    .accessibilityElement()
                    .accessibilityLabel(Text(L03CaptureCopy.picture.text(lang)))
            } else {
                Image(systemName: "camera.fill")
                    .font(.chein(.title1))
                    .foregroundStyle(CheinColor.textSecondary)
                    .accessibilityHidden(true)
            }
            switch flow.phase {
            case .uploading:
                VStack(spacing: CheinRadius.xs) {
                    ProgressView().tint(CheinColor.textPrimary)
                    Text(L03CaptureCopy.uploading.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(CheinRadius.s)
                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.s))
                .accessibilityElement(children: .combine)
            case .failed:
                Text(L03CaptureCopy.uploadFailed.text(lang))
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.destructive)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(CheinRadius.s)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.72), in: CheinRadius.continuous(CheinRadius.s))
                    .padding(CheinRadius.s)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            case .denied, .cameraFailed:
                fault
            case .aim, .uploaded:
                EmptyView()
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
    }

    /// One short title, one line, one action.
    @ViewBuilder private var fault: some View {
        let denied = flow.phase == .denied
        VStack(spacing: CheinRadius.s) {
            Text((denied ? L03CaptureCopy.cameraOffTitle : L03CaptureCopy.cameraFailed).text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if denied {
                Text(L03CaptureCopy.cameraDenied.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            CheinButton((denied ? L03CaptureCopy.openSettings : L03CaptureCopy.retry).text(lang), kind: .secondary, fitted: true, haptic: .light) {
                if denied { engine.openSettings() } else { shoot() }
            }
        }
        .padding(CheinSpace.titleToContent)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.surface)
    }

    private var texts: some View {
        VStack(spacing: CheinRadius.xs) {
            Text(lead ?? L03CaptureCopy.photoLead.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(L03CaptureCopy.photoPrivacy.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var controls: some View {
        switch flow.phase {
        case .aim:
            shutter
        case .failed:
            HStack(spacing: CheinRadius.s) {
                CheinButton(L03CaptureCopy.retake.text(lang), kind: .secondary, haptic: .selection) { retake() }
                CheinButton(L03CaptureCopy.retry.text(lang)) { retry() }
            }
        case .uploading:
            CheinButton(L03CaptureCopy.retake.text(lang), kind: .secondary, enabled: false) {}
        case .denied, .cameraFailed, .uploaded:
            EmptyView()
        }
    }

    /// p3-stamp-camera §shutter: a 76 pt ring with a white core.
    private var shutter: some View {
        Button { shoot() } label: {
            ZStack {
                Circle().fill(Color.white.opacity(0.25))
                Circle().strokeBorder(Color.white, lineWidth: 5)
                Circle().fill(Color.white).padding(CheinRadius.xs + 2)
            }
            .frame(width: 76, height: 76)
            .contentShape(Circle())
        }
        .buttonStyle(L03CapturePress())
        .disabled(asking || showingCamera)
        .accessibilityLabel(Text(L03CaptureCopy.shoot.text(lang)))
    }

    private func shoot() {
        guard !asking, !showingCamera else { return }
        asking = true
        Task { @MainActor in
            let access = await engine.cameraAccess()
            asking = false
            // The prompt may have sent the app to the background: open the camera only on an active scene.
            guard scenePhase == .active || scenePhase == .inactive else { return }
            if flow.access(access) { showingCamera = true }
        }
    }

    private func took(_ result: L03ShotResult) {
        showingCamera = false
        if flow.shot(result) { upload() } else if result == .failed { failTicks += 1 }
    }

    private func upload() {
        ticket += 1
        let mine = ticket
        Task { @MainActor in
            let result = await engine.upload()
            guard mine == ticket else { return }
            flow.uploaded(result)
            if flow.phase == .failed { failTicks += 1 }
        }
    }

    private func retry() {
        if flow.retry() { upload() }
    }

    private func retake() {
        ticket += 1
        engine.discard()
        flow.retake()
        shoot()
    }

    /// Close: a pending upload's answer no longer counts, and the kept picture is dropped.
    private func close() {
        ticket += 1
        engine.discard()
        cancel()
    }
}

private struct L03CapturePress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.88 : 1)
            .animation(reduceMotion ? nil : CheinMotion.glass, value: configuration.isPressed)
    }
}

// MARK: - Scanner

/// The scanner's state as the app's `NativeQRScanner` session holds it.
public enum L03ScanPhase: Equatable, Sendable {
    case checking, askPermission, requesting, denied, restricted, unsupported, misconfigured, unavailable, ready, paused, finished
}

/// The scanner engine of one check-in. The base has no camera.
@MainActor open class L03ScanEngine: ObservableObject {
    @Published public var phase: L03ScanPhase = .checking

    public init() {}

    open func begin(active: Bool) {}
    open func setActive(_ active: Bool) {}
    open func end() {}
    /// The app's own prompt, then the system's.
    open func requestPermission() {}
    open func retry() {}
    /// The camera of the current attempt; `onCode` gets one payload, after which the engine waits for `resume()`.
    open func camera(onCode: @escaping (String) -> Void) -> AnyView? { nil }
    /// A new attempt after a code the page did not take: scanning goes on.
    open func resume() {}
    open var torchAvailable: Bool { false }
    /// True when the torch changed.
    open func setTorch(_ on: Bool) -> Bool { false }
    open func openSettings() {}
}

enum L03ScanCode {
    /// A payload the check-in can send, unchanged: printable text, not blank, at most 8192 bytes (the limits of the
    /// app's `ScanRouter`). Anything else is an unknown code and scanning goes on.
    static func accept(_ raw: String) -> String? {
        guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, raw.utf8.count <= 8192,
              !raw.unicodeScalars.contains(where: { $0.value < 32 || $0.value == 127 }) else { return nil }
        return raw
    }
}

/// The scanner cover of a check-in in the `play-scan` look: the camera under a dimmed stage with the corner frame,
/// the HTML hint above it, 手电筒 under it, the round × top left. A state without a camera shows one short title, at
/// most one line and at most one action.
@MainActor
struct L03ScannerPage: View {
    @ObservedObject var engine: L03ScanEngine
    let done: (String) -> Void
    let cancel: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var torch = false
    @State private var unknown = false
    @State private var unknownTicks = 0
    @State private var torchTicks = 0
    @State private var unknownTask: Task<Void, Never>?
    /// Measured for the stage layout (`L03ScanLayout`): the cover, its safe area, the hint and the block under the frame.
    @State private var box = CGSize.zero
    @State private var insets = EdgeInsets()
    @State private var hintHeight: CGFloat = 0
    @State private var belowHeight: CGFloat = 0

    init(engine: L03ScanEngine, unknown: Bool = false, done: @escaping (String) -> Void, cancel: @escaping () -> Void) {
        self.engine = engine
        self.done = done
        self.cancel = cancel
        _unknown = State(initialValue: unknown)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if engine.phase == .ready, let camera = engine.camera(onCode: { raw in scanned(raw) }) {
                camera.ignoresSafeArea()
                stage
            } else {
                state
            }
            VStack {
                HStack {
                    CheinGlassClose { close() }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CheinSpace.side)
                Spacer(minLength: 0)
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: engine.phase)
        .animation(reduceMotion ? nil : CheinMotion.glass, value: unknown)
        .onAppear { engine.begin(active: scenePhase == .active) }
        .onChange(of: scenePhase) { _, phase in
            engine.setActive(phase == .active)
            if phase != .active { torch = false }
        }
        .onChange(of: engine.phase) { _, phase in
            if phase != .ready, torch {
                torch = false
                _ = engine.setTorch(false)
            }
        }
        .onDisappear {
            unknownTask?.cancel()
            if torch { _ = engine.setTorch(false) }
            engine.end()
        }
        .cheinHaptic(.warning, trigger: unknownTicks)
        .cheinHaptic(.selection, trigger: torchTicks)
    }

    // MARK: Camera

    /// The camera stage as one column: the hint, the frame, the unknown-code line and 手电筒. The frame stays in the middle
    /// of the cover while there is room and shrinks when there is not (`L03ScanLayout`); at the largest text sizes the
    /// column scrolls rather than cut a line. The dim layer cuts the frame's square out and scrolls with it.
    private var stage: some View {
        let place = L03ScanLayout.place(
            width: box.width, height: box.height, top: insets.top + CheinHit.minimum + CheinRadius.s,
            bottom: insets.bottom, hint: hintHeight, below: belowHeight
        )
        return ScrollView {
            VStack(spacing: 0) {
                hint
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { hintHeight = $0 }
                L03ScanCorners()
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .butt))
                    .frame(width: place.side, height: place.side)
                    .padding(.vertical, L03ScanLayout.gap)
                    .accessibilityElement()
                    .accessibilityLabel(Text(L03CaptureCopy.scanFrame.text(lang)))
                below
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { belowHeight = $0 }
            }
            .padding(.top, place.hintTop)
            .padding(.bottom, insets.bottom)
            .frame(maxWidth: .infinity, minHeight: box.height, alignment: .top)
            .background {
                Color.black.opacity(0.55)
                    .mask {
                        ZStack(alignment: .topLeading) {
                            Rectangle()
                            CheinRadius.continuous(24)
                                .frame(width: place.side, height: place.side)
                                .offset(x: (box.width - place.side) / 2, y: place.frameTop)
                                .blendMode(.destinationOut)
                        }
                        .compositingGroup()
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        // The full cover's size from inside `ignoresSafeArea`; the insets from outside it, where they are still known.
        .onGeometryChange(for: CGSize.self) { $0.size } action: { box = $0 }
        .ignoresSafeArea()
        .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { insets = $0 }
    }

    private var hint: some View {
        VStack(spacing: CheinRadius.xs) {
            Text(L03CaptureCopy.scanAim.text(lang))
                .font(.chein(.title3, weight: .bold))
            Text(L03CaptureCopy.scanWhere.text(lang))
                .font(.chein(.footnote))
                .opacity(0.8)
        }
        .foregroundStyle(Color.white)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, CheinSpace.titleToContent)
        .frame(maxWidth: .infinity)
    }

    private var below: some View {
        VStack(spacing: CheinSpace.side) {
            if unknown {
                Text(L03CaptureCopy.unknownCode.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinRadius.xs + 2)
                    .background(.ultraThinMaterial, in: Capsule())
                    .transition(.opacity)
            }
            if engine.torchAvailable { torchButton }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
        .frame(maxWidth: .infinity)
    }

    private var torchButton: some View {
        Button {
            if engine.setTorch(!torch) {
                torch.toggle()
                torchTicks += 1
            }
        } label: {
            Image(systemName: torch ? "flashlight.on.fill" : "flashlight.off.fill")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(torch ? Color.black : Color.white)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(torch ? Color.white : Color.white.opacity(0.2), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(L03CapturePress())
        .accessibilityLabel(Text(L03CaptureCopy.torch.text(lang)))
        .accessibilityAddTraits(torch ? .isSelected : [])
    }

    // MARK: States

    @ViewBuilder private var state: some View {
        switch engine.phase {
        case .checking, .requesting, .finished, .ready:
            ProgressView().tint(CheinColor.textPrimary)
        case .askPermission:
            card(symbol: "camera", L03CaptureCopy.askTitle, L03CaptureCopy.askHint, action: L03CaptureCopy.allowCamera) { engine.requestPermission() }
        case .denied:
            card(symbol: "camera.fill", L03CaptureCopy.deniedTitle, L03CaptureCopy.deniedHint, action: L03CaptureCopy.openSettings) { engine.openSettings() }
        case .restricted:
            card(symbol: "lock.shield", L03CaptureCopy.restrictedTitle, L03CaptureCopy.restrictedHint)
        case .unsupported:
            card(symbol: "qrcode.viewfinder", L03CaptureCopy.unsupportedTitle, L03CaptureCopy.unsupportedHint)
        case .misconfigured:
            card(symbol: "camera", L03CaptureCopy.unavailableTitle, L03CaptureCopy.misconfiguredHint)
        case .unavailable:
            card(symbol: "camera", L03CaptureCopy.unavailableTitle, L03CaptureCopy.unavailableHint, action: L03CaptureCopy.retry) { engine.retry() }
        case .paused:
            card(symbol: "pause.circle", L03CaptureCopy.pausedTitle, L03CaptureCopy.pausedHint)
        }
    }

    /// play-scan `denied`: the round icon, the title, one line, one white pill.
    private func card(symbol: String, _ title: CheinCopy, _ line: CheinCopy, action: CheinCopy? = nil, run: (() -> Void)? = nil) -> some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                L03Glyph(symbol, .title3)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: 56, height: 56)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .accessibilityHidden(true)
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(line.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let action, let run {
                    CheinButton(action.text(lang), fitted: true, action: run)
                        .padding(.top, CheinRadius.xs)
                }
            }
            .padding(CheinSpace.sectionTop)
            .frame(maxWidth: .infinity)
            .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 1))
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, CheinHit.minimum * 3)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    // MARK: Flow

    private func scanned(_ raw: String) {
        if let code = L03ScanCode.accept(raw) {
            if torch { _ = engine.setTorch(false) }
            done(code)
            return
        }
        // Unknown: one short line, and scanning goes on.
        unknown = true
        unknownTicks += 1
        AccessibilityNotification.Announcement(L03CaptureCopy.unknownCode.text(lang)).post()
        engine.resume()
        unknownTask?.cancel()
        unknownTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            unknown = false
        }
    }

    private func close() {
        unknownTask?.cancel()
        cancel()
    }
}

/// Where the scan frame goes: in the middle of the cover while the hint above it and the block below it fit, smaller
/// down to `minimum` when they do not, and never with the hint under the × (`top`). Pure numbers, so a test pins them.
enum L03ScanLayout {
    static let preferred: CGFloat = 248
    static let minimum: CGFloat = 120
    static let gap: CGFloat = 24
    static let margin: CGFloat = 24

    struct Place: Equatable {
        /// The frame's side.
        let side: CGFloat
        /// The frame's top edge in the cover.
        let frameTop: CGFloat
        /// The hint's top edge in the cover (always at or below `top`).
        let hintTop: CGFloat
    }

    static func place(width: CGFloat, height: CGFloat, top: CGFloat, bottom: CGFloat, hint: CGFloat, below: CGFloat) -> Place {
        let room = height - top - bottom - hint - below - gap * 2
        let side = max(minimum, min(preferred, width - margin * 2, room))
        let centred = (height - side) / 2
        let highest = top + hint + gap
        let lowest = height - bottom - below - gap - side
        let frameTop = max(highest, min(centred, lowest))
        return Place(side: side, frameTop: frameTop, hintTop: frameTop - gap - hint)
    }
}

/// play-scan `.op-frame` corners: four 40 pt arms, 24 pt round outer corners (stroked 4 pt white by the page).
private struct L03ScanCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let arm: CGFloat = 40
        let radius: CGFloat = 24
        let w = rect.width
        let h = rect.height
        var path = Path()
        path.move(to: CGPoint(x: 0, y: arm))
        path.addArc(tangent1End: CGPoint(x: 0, y: 0), tangent2End: CGPoint(x: arm, y: 0), radius: radius)
        path.addLine(to: CGPoint(x: arm, y: 0))
        path.move(to: CGPoint(x: w - arm, y: 0))
        path.addArc(tangent1End: CGPoint(x: w, y: 0), tangent2End: CGPoint(x: w, y: arm), radius: radius)
        path.addLine(to: CGPoint(x: w, y: arm))
        path.move(to: CGPoint(x: 0, y: h - arm))
        path.addArc(tangent1End: CGPoint(x: 0, y: h), tangent2End: CGPoint(x: arm, y: h), radius: radius)
        path.addLine(to: CGPoint(x: arm, y: h))
        path.move(to: CGPoint(x: w - arm, y: h))
        path.addArc(tangent1End: CGPoint(x: w, y: h), tangent2End: CGPoint(x: w, y: h - arm), radius: radius)
        path.addLine(to: CGPoint(x: w, y: h - arm))
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}
