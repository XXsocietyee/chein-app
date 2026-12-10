import AVFoundation
import SwiftUI
import UIKit

/// Constructed only after RoamStampCameraView's existing purpose + deployment + OS gate.
/// The engine never requests authorization, imports images, saves Photos, or sends network data.
@MainActor final class RoamStampFramingCameraController: UIViewController {
    private let engine = RoamStampFramingEngine()
    private let preview = UIView()
    private let scale = UISlider()
    private let percent = UILabel()
    private let hint = UILabel()
    private let shutter = UIButton(type: .system)
    private let close = UIButton(type: .system)
    private var layer: AVCaptureVideoPreviewLayer?
    private var framing = RoamStampFramingState()
    private var pinchStart = RoamStampFramingState.defaultRatio
    private var ready = false
    private var shotFailed = false
    private let pinchRelay = PinchRelay()
    private let finished: (Result<RetainedSelectedImage?, Error>) -> Void
    private var locale: Locale

    init(locale: Locale, finished: @escaping (Result<RetainedSelectedImage?, Error>) -> Void) {
        self.locale = locale; self.finished = finished; super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { return nil }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
    override var shouldAutorotate: Bool { false }
    override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation { .portrait }
    override func viewDidLoad() {
        // G8-C: MP stamp-camera wxss:6 dims the whole page (sc-dim) around the viewfinder card.
        super.viewDidLoad(); view.backgroundColor = .black; overrideUserInterfaceStyle = .dark // dark-only screen
        preview.backgroundColor = .black; preview.layer.cornerRadius = 20; preview.clipsToBounds = true
        preview.accessibilityIdentifier = "roam.stampFraming.preview"
        // The recognizer retains its target. A relay keeps that off this controller, which already owns preview.
        pinchRelay.owner = self
        preview.addGestureRecognizer(UIPinchGestureRecognizer(target: pinchRelay, action: #selector(PinchRelay.pinched(_:))))
        scale.minimumValue = Float(RoamStampFramingState.minimumRatio)
        scale.maximumValue = Float(RoamStampFramingState.maximumRatio)
        scale.accessibilityLabel = appLocalized("roam.stampFraming.range", locale: locale)
        scale.accessibilityIdentifier = "roam.stampFraming.range"
        scale.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)
        // G8-C: MP wxml:22-24 — the crop percentage sits over the viewfinder, no helper caption (status lines only).
        percent.textAlignment = .center; percent.font = .preferredFont(forTextStyle: .headline)
        percent.adjustsFontForContentSizeCategory = true; percent.textColor = .white
        percent.shadowColor = UIColor.black.withAlphaComponent(0.6); percent.shadowOffset = CGSize(width: 0, height: 1)
        hint.text = ""; hint.numberOfLines = 0; hint.textColor = .white
        hint.textAlignment = .center; hint.font = .preferredFont(forTextStyle: .caption1)
        hint.adjustsFontForContentSizeCategory = true
        // G8-C: MP wxml:33-34 / wxss:13-15 — a round white shutter (62 pt + 4 pt translucent ring), spoken 拍照.
        shutter.backgroundColor = .white
        shutter.layer.borderColor = UIColor.white.withAlphaComponent(0.45).cgColor; shutter.layer.borderWidth = 4
        shutter.accessibilityLabel = appLocalized("media.stamp.capture", locale: locale)
        shutter.accessibilityIdentifier = "roam.stampFraming.shutter"
        shutter.addTarget(self, action: #selector(capture), for: .touchUpInside)
        // G8-C: MP wxml:17-20 — a round ✕ (close-sm on a dark disc) at the top left, spoken 关闭取景框.
        close.setImage(UIImage(systemName: "xmark"), for: .normal); close.tintColor = .white
        close.backgroundColor = UIColor.black.withAlphaComponent(0.5); close.layer.cornerRadius = 22
        close.accessibilityLabel = G8JC.string("g8c.stampCamera.close", locale: locale)
        close.accessibilityIdentifier = "roam.stampFraming.cancel"
        close.addTarget(self, action: #selector(cancel), for: .touchUpInside)
        [preview, scale, percent, hint, shutter, close].forEach(view.addSubview)
        let layer = AVCaptureVideoPreviewLayer(session: engine.session)
        layer.videoGravity = .resizeAspectFill; preview.layer.insertSublayer(layer, at: 0); self.layer = layer
        refreshControls()
        engine.start { [weak self] succeeded in
            guard let self, self.framing.isActive else { return }
            guard succeeded, let connection = self.layer?.connection,
                  connection.isVideoRotationAngleSupported(90) else { self.fail(); return }
            connection.videoRotationAngle = 90
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false; connection.isVideoMirrored = false
            }
            self.ready = true; self.refreshControls()
        }
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let safe = view.bounds.inset(by: view.safeAreaInsets)
        close.frame = CGRect(x: safe.minX + 16, y: safe.minY, width: 44, height: 44)
        let percentHeight = max(28, ceil(percent.font.lineHeight))
        let hintText = hint.text ?? ""
        let hintHeight = hintText.isEmpty ? 0 : max(44, ceil(hint.sizeThatFits(CGSize(width: max(1, safe.width - 32), height: .greatestFiniteMagnitude)).height))
        let shutterSide: CGFloat = 70
        let reservedHeight = 48 + 8 + 44 + hintHeight + 8
        let width = max(0, min(safe.width - 32, (safe.height - reservedHeight) * 0.8))
        preview.frame = CGRect(x: safe.midX - width / 2, y: safe.minY + 48, width: width, height: width / 0.8)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        layer?.frame = preview.bounds
        CATransaction.commit()
        // The percentage over the card's centre; the shutter centred inside the card's bottom edge (MP layout.js).
        percent.frame = CGRect(x: preview.frame.minX, y: preview.frame.midY - percentHeight / 2, width: preview.frame.width, height: percentHeight)
        shutter.frame = CGRect(x: preview.frame.midX - shutterSide / 2, y: preview.frame.maxY - shutterSide - 16, width: shutterSide, height: shutterSide)
        shutter.layer.cornerRadius = shutterSide / 2
        // The slider stays as the VoiceOver / one-hand alternative to the pinch.
        scale.frame = CGRect(x: safe.minX + 24, y: preview.frame.maxY + 8, width: safe.width - 48, height: 44)
        hint.frame = CGRect(x: safe.minX + 16, y: scale.frame.maxY, width: safe.width - 32, height: hintHeight)
        refreshControls()
    }
    override func viewDidDisappear(_ animated: Bool) { super.viewDidDisappear(animated); invalidate() }
    func invalidate() { framing.cancel(); ready = false; engine.stop() }
    func updateLocale(_ value: Locale) {
        guard locale != value else { return }; locale = value
        guard isViewLoaded else { return }
        scale.accessibilityLabel = appLocalized("roam.stampFraming.range", locale: locale)
        shutter.accessibilityLabel = appLocalized("media.stamp.capture", locale: locale)
        close.accessibilityLabel = G8JC.string("g8c.stampCamera.close", locale: locale)
        refreshControls()
    }
    private func refreshControls() {
        scale.value = Float(framing.ratio)
        let value = framing.ratio.formatted(.percent.precision(.fractionLength(0)))
        percent.text = value; scale.accessibilityValue = value
        let idle = ready && framing.isActive && framing.pending == nil && view.bounds.height >= view.bounds.width && preview.bounds.width >= 16
        scale.isEnabled = idle; shutter.isEnabled = idle; shutter.alpha = idle ? 1 : 0.5
        close.isEnabled = framing.isActive
        // G8-C: no idle helper caption (MP has none); only the portrait / capturing / retry status lines.
        let key: String? = view.bounds.width > view.bounds.height ? "roam.stampFraming.portrait"
            : (framing.pending != nil ? "roam.stampFraming.capturing" : (shotFailed ? "roam.stampFraming.retry" : nil))
        let message = key.map { appLocalized(String.LocalizationValue($0), locale: locale) } ?? ""
        if hint.text != message { hint.text = message; view.setNeedsLayout() }
    }
    @objc private func sliderChanged() { framing.adjust(to: Double(scale.value)); refreshControls() }
    private func pinched(_ gesture: UIPinchGestureRecognizer) {
        guard ready, framing.isActive, framing.pending == nil else { return }
        if gesture.state == .began { pinchStart = framing.ratio }
        if gesture.state == .began || gesture.state == .changed {
            framing.adjust(to: pinchStart * Double(gesture.scale)); refreshControls()
        }
    }
    @objc private func cancel() {
        guard framing.isActive else { return }
        invalidate(); finished(.success(nil))
    }
    @objc private func capture() {
        guard ready, shutter.isEnabled, UIApplication.shared.applicationState == .active else { return }
        do {
            guard let shot = try framing.begin(viewportWidth: Double(preview.bounds.width), viewportHeight: Double(preview.bounds.height)) else { return }
            shotFailed = false; refreshControls()
            engine.capture { [weak self] bytes in
                guard let self, self.framing.isActive, self.framing.pending?.id == shot.id else { return }
                guard UIApplication.shared.applicationState == .active else {
                    _ = self.framing.resolve(shot.id, succeeded: false)
                    self.shotFailed = true; self.refreshControls(); return
                }
                do {
                    guard let bytes, let image = UIImage(data: bytes) else { throw RetainedImageFailure.invalid }
                    let result = try RoamStampFramedPixels.render(image, frame: shot.frame)
                    guard self.framing.resolve(shot.id, succeeded: true) else { return }
                    self.engine.stop(); self.finished(.success(result))
                } catch {
                    guard self.framing.resolve(shot.id, succeeded: false) else { return }
                    self.shotFailed = true; self.refreshControls()
                }
            }
        } catch { shotFailed = true; refreshControls() }
    }
    private func fail() {
        guard framing.isActive else { return }
        invalidate(); finished(.failure(RetainedImageFailure.invalid))
    }

    /// Gesture recognizers retain their target. This target does not retain the controller.
    @MainActor private final class PinchRelay: NSObject {
        weak var owner: RoamStampFramingCameraController?
        @objc func pinched(_ gesture: UIPinchGestureRecognizer) { owner?.pinched(gesture) }
    }
}

/// AVCaptureSession mutations and blocking start/stop run on a private serial queue. The only
/// cross-queue product is JPEG bytes; per-shot delegates and controller state reject late delivery.
private final class RoamStampFramingEngine: @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "chengyin.roam.stamp-framing")
    private let output = AVCapturePhotoOutput()
    private let stopLock = NSLock()
    private var stopped = false
    private var isStopped: Bool { stopLock.lock(); defer { stopLock.unlock() }; return stopped }
    private var delegate: RoamStampFramingPhotoDelegate?
    func start(_ completion: @escaping @MainActor @Sendable (Bool) -> Void) {
        queue.async { [self] in
            guard !isStopped, AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
                Task { @MainActor in completion(false) }; return
            }
            do {
                guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else { throw RetainedImageFailure.invalid }
                let input = try AVCaptureDeviceInput(device: device)
                session.beginConfiguration()
                guard session.canSetSessionPreset(.photo), session.canAddInput(input), session.canAddOutput(output) else {
                    session.commitConfiguration(); throw RetainedImageFailure.invalid
                }
                session.sessionPreset = .photo; session.addInput(input); session.addOutput(output)
                session.commitConfiguration()
                guard let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) else { throw RetainedImageFailure.invalid }
                connection.videoRotationAngle = 90
                if connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false; connection.isVideoMirrored = false
                }
                if connection.isVideoStabilizationSupported { connection.preferredVideoStabilizationMode = .off }
                guard !isStopped else { Task { @MainActor in completion(false) }; return }
                session.startRunning()
                let running = session.isRunning
                Task { @MainActor in completion(running) }
            } catch { Task { @MainActor in completion(false) } }
        }
    }
    func capture(_ completion: @escaping @MainActor @Sendable (Data?) -> Void) {
        queue.async { [self] in
            guard !isStopped, AVCaptureDevice.authorizationStatus(for: .video) == .authorized,
                  session.isRunning, delegate == nil, output.availablePhotoCodecTypes.contains(.jpeg) else {
                Task { @MainActor in completion(nil) }; return
            }
            let shot = RoamStampFramingPhotoDelegate { [weak self] data in
                self?.queue.async { [weak self] in self?.delegate = nil }
                Task { @MainActor in completion(data) }
            }
            delegate = shot
            let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            settings.flashMode = .off; settings.photoQualityPrioritization = .speed
            output.capturePhoto(with: settings, delegate: shot)
        }
    }
    func stop() {
        stopLock.lock(); stopped = true; stopLock.unlock()
        queue.async { [self] in if session.isRunning { session.stopRunning() } }
    }
}
private final class RoamStampFramingPhotoDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let completion: @Sendable (Data?) -> Void
    private let lock = NSLock()
    private var delivered = false
    private var processed: Data?
    init(completion: @escaping @Sendable (Data?) -> Void) { self.completion = completion }
    private func finish(_ bytes: Data?) {
        lock.lock(); let deliver = !delivered; delivered = true; lock.unlock()
        if deliver { completion(bytes) }
    }
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let bytes = error == nil ? photo.fileDataRepresentation() : nil
        lock.lock(); processed = bytes; lock.unlock()
    }
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        lock.lock(); let bytes = processed; processed = nil; lock.unlock()
        finish(error == nil ? bytes : nil)
    }
}

@MainActor enum RoamStampFramedPixels {
    static func render(_ image: UIImage, frame: RoamStampFrame) throws -> RetainedSelectedImage {
        guard let raw = image.cgImage else { throw RetainedImageFailure.invalid }
        let sideways: Bool
        switch image.imageOrientation {
        case .left, .leftMirrored, .right, .rightMirrored: sideways = true
        default: sideways = false
        }
        let width = Double(sideways ? raw.height : raw.width), height = Double(sideways ? raw.width : raw.height)
        let crop = try frame.crop(imageWidth: width, imageHeight: height)
        let factor = Double(crop.outputWidth) / crop.width
        let output = CGSize(width: CGFloat(crop.outputWidth), height: CGFloat(crop.outputHeight))
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: output, format: format).image { context in
            UIColor.white.setFill(); context.fill(CGRect(origin: .zero, size: output))
            // UIImage.draw applies EXIF orientation while drawing into a fresh pixel-only container.
            image.draw(in: CGRect(x: -crop.x * factor, y: -crop.y * factor, width: width * factor, height: height * factor))
        }
        guard let jpeg = rendered.jpegData(compressionQuality: 0.9) else { throw RetainedImageFailure.invalid }
        return try RetainedImageSanitizer.sanitize(jpeg)
    }
}
