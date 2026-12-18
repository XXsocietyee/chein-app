import SwiftUI
import RealityKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// In-app scanning on LiDAR iPhones: guided `ObjectCaptureView` capture, then on-device `PhotogrammetrySession`
/// (`.reduced`, the only iOS detail) into a USDZ the 3D model row takes like any imported file.
/// Based on: WWDC23 "Meet Object Capture for iOS", Apple sample "Scanning objects using Object Capture",
/// marcshawco/MOMENTO (SwiftUI guided capture), Mobbin IKEA "Scanning a room" (intro → capture → processing → error).
@MainActor enum TemplateScanObjectCapture {
    static var isSupported: Bool { ObjectCaptureSession.isSupported && PhotogrammetrySession.isSupported }
}

/// Pop-up type E: a full-screen cover with an explicit ×; leaving mid-capture throws the photos away.
@MainActor struct TemplateScanObjectCaptureFlow: View {
    let finish: (URL?) -> Void
    enum Step: Equatable { case intro, capturing, processing, failed }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = Step.intro
    @State private var session: ObjectCaptureSession?
    @State private var state: ObjectCaptureSession.CaptureState = .initializing
    @State private var progress = 0.0
    @State private var work: Task<Void, Never>?
    @State private var folder = FileManager.default.temporaryDirectory.appendingPathComponent("object-capture-" + UUID().uuidString, isDirectory: true)

    var body: some View {
        ZStack {
            CYDS.Tone.bg.ignoresSafeArea()
            switch step {
            case .intro: introCard
            case .capturing: capture
            case .processing: processingCard
            case .failed: failedCard
            }
        }
        .overlay(alignment: .topLeading) {
            CYGlassIconButton.close(action: cancel)
                .padding(.leading, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x2)
                .accessibilityIdentifier("scanAR.capture.close")
        }
        .cyMotion(.smooth, value: step)
        .onDisappear { work?.cancel(); session?.cancel() }
    }

    // MARK: Steps

    private var introCard: some View {
        card(symbol: "cube.transparent", title: "scanAR.capture.introTitle", body: "scanAR.capture.introBody") {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                tip("lightbulb", "scanAR.capture.tipLight")
                tip("arrow.triangle.2.circlepath", "scanAR.capture.tipCircle")
                tip("hand.raised", "scanAR.capture.tipStill")
            }
            Button(action: start) { Text("scanAR.capture.start") }
                .buttonStyle(.cy(.primary, .l))
                .accessibilityIdentifier("scanAR.capture.start")
        }
    }

    @ViewBuilder private var capture: some View {
        if let session {
            ZStack(alignment: .bottom) {
                ObjectCaptureView(session: session).ignoresSafeArea()
                VStack(spacing: CYDS.Space.x3) {
                    Text(LocalizedStringKey(stateHint)).cyText(.bodyCompact, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, CYDS.Space.x4).padding(.vertical, CYDS.Space.x3)
                        .cyGlass(in: Capsule())
                        .accessibilityIdentifier("scanAR.capture.hint")
                    if let action = stateAction {
                        Button(action: action.run) { Text(LocalizedStringKey(action.title)) }
                            .buttonStyle(.cy(.primary, .l))
                            .accessibilityIdentifier("scanAR.capture.next")
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.bottom, CYDS.Space.x4)
            }
        }
    }

    private var processingCard: some View {
        card(symbol: "gearshape.2", title: "scanAR.capture.processingTitle", body: "scanAR.capture.processingBody") {
            ProgressView(value: progress)
                .accessibilityLabel(Text("scanAR.capture.processingTitle"))
                .accessibilityValue(Text(verbatim: "\(Int(progress * 100))%"))
            Text(verbatim: "\(Int(progress * 100))%").cyText(.meta, monospacedDigit: true).foregroundStyle(CYDS.Tone.text2)
        }
    }

    private var failedCard: some View {
        card(symbol: "exclamationmark.triangle", title: "scanAR.capture.failedTitle", body: "scanAR.capture.failedBody") {
            Button(action: retry) { Text("scanAR.capture.again") }
                .buttonStyle(.cy(.primary, .l))
                .accessibilityIdentifier("scanAR.capture.again")
            Button(action: cancel) { Text("common.cancel") }
                .buttonStyle(.cy(.secondary, .l))
        }
    }

    private func card<Actions: View>(symbol: String, title: LocalizedStringKey, body: LocalizedStringKey, @ViewBuilder actions: () -> Actions) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            Spacer()
            Image(systemName: symbol).cyText(.pageTitle).foregroundStyle(CYDS.Tone.text).accessibilityHidden(true)
                .symbolEffect(.pulse, isActive: step == .processing && !reduceMotion)
            Text(title).cyText(.pageTitle).foregroundStyle(CYDS.Tone.text).accessibilityAddTraits(.isHeader)
            Text(body).cyText(.body).foregroundStyle(CYDS.Tone.text2).fixedSize(horizontal: false, vertical: true)
            actions()
            Spacer()
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tip(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        Label { Text(text).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text) } icon: { Image(systemName: symbol).foregroundStyle(CYDS.Tone.text2) }
    }

    // MARK: Capture state

    private var stateHint: String {
        switch state {
        case .initializing: return "scanAR.capture.hint.initializing"
        case .ready: return "scanAR.capture.hint.ready"
        case .detecting: return "scanAR.capture.hint.detecting"
        case .capturing: return "scanAR.capture.hint.capturing"
        case .finishing: return "scanAR.capture.hint.finishing"
        default: return "scanAR.capture.hint.finishing"
        }
    }
    private var stateAction: (title: String, run: () -> Void)? {
        guard let session else { return nil }
        switch state {
        case .ready: return ("scanAR.capture.detect", { _ = session.startDetecting() })
        case .detecting: return ("scanAR.capture.capture", { session.startCapturing() })
        case .capturing: return ("scanAR.capture.finish", { session.finish() })
        default: return nil
        }
    }

    private func start() {
        let images = folder.appendingPathComponent("Images", isDirectory: true)
        let checkpoints = folder.appendingPathComponent("Checkpoints", isDirectory: true)
        try? FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: checkpoints, withIntermediateDirectories: true)
        let next = ObjectCaptureSession()
        var configuration = ObjectCaptureSession.Configuration()
        configuration.checkpointDirectory = checkpoints
        next.start(imagesDirectory: images, configuration: configuration)
        session = next; state = next.state; step = .capturing
        work = Task {
            for await update in next.stateUpdates {
                state = update
                switch update {
                case .completed: await reconstruct(images: images, checkpoints: checkpoints)
                case .failed: step = .failed
                default: break
                }
            }
        }
    }

    private func reconstruct(images: URL, checkpoints: URL) async {
        step = .processing; progress = 0
        session = nil
        let output = folder.appendingPathComponent("scan.usdz")
        do {
            var configuration = PhotogrammetrySession.Configuration()
            configuration.checkpointDirectory = checkpoints
            let photogrammetry = try PhotogrammetrySession(input: images, configuration: configuration)
            try photogrammetry.process(requests: [.modelFile(url: output, detail: .reduced)])
            for try await event in photogrammetry.outputs {
                switch event {
                case .requestProgress(_, let fraction): progress = fraction
                case .requestComplete(_, .modelFile(let url)): CYHaptic.success(); finish(url); return
                case .requestError, .processingCancelled: step = .failed; return
                default: break
                }
            }
            if FileManager.default.fileExists(atPath: output.path) { finish(output) } else { step = .failed }
        } catch {
            step = .failed
        }
    }

    private func retry() {
        work?.cancel(); session?.cancel(); session = nil
        try? FileManager.default.removeItem(at: folder)
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("object-capture-" + UUID().uuidString, isDirectory: true)
        state = .initializing
        start()
    }

    private func cancel() {
        work?.cancel(); session?.cancel(); session = nil
        try? FileManager.default.removeItem(at: folder)
        finish(nil)
    }
}

/// 怎么做 3D 模型 (pop-up type D, tall sheet with a pinned dock): scan with this iPhone, or use a scanning app and
/// share the USDZ / GLB here; the file limits; what is not accepted; review. proto `ar3-howto`.
@MainActor struct TemplateScanModelHowTo: View {
    let importFile: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                CYPopCloseButton(action: close).accessibilityIdentifier("scanAR.howTo.close")
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x3)
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                    Text("scanAR.howTo.title").cyText(.pageTitle).foregroundStyle(CYDS.Tone.text).accessibilityAddTraits(.isHeader)
                    block("cube.transparent", "scanAR.howTo.scanTitle", TemplateScanObjectCapture.isSupported ? "scanAR.howTo.scanBody" : "scanAR.howTo.scanUnsupported")
                    block("square.and.arrow.up", "scanAR.howTo.appsTitle", "scanAR.howTo.appsBody")
                    block("doc", "scanAR.howTo.fileTitle", "scanAR.howTo.fileBody")
                    block("nosign", "scanAR.howTo.noTitle", "scanAR.howTo.noBody")
                    block("checkmark.seal", "scanAR.howTo.reviewTitle", "scanAR.howTo.reviewBody")
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(spacing: CYDS.Space.x2) {
                Text("scanAR.howTo.terms").cyText(.caption).foregroundStyle(CYDS.Tone.text2).multilineTextAlignment(.center)
                Button(action: importFile) { Text("scanAR.model.import") }
                    .buttonStyle(.cy(.primary, .l))
                    .accessibilityIdentifier("scanAR.howTo.import")
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x4)
        }
        .cySheet(detents: [.large])
    }

    private func block(_ symbol: String, _ title: LocalizedStringKey, _ body: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: CYDS.Space.x3) {
            Image(systemName: symbol).cyText(.bodyMedium, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                .frame(width: CYDS.Size.chip, height: CYDS.Size.chip)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(title).cyText(.bodyMedium, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                Text(body).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
