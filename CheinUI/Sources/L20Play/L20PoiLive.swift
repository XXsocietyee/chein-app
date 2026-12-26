import CheinDesign
import CheinRoute
import SwiftUI
#if os(iOS)
import UIKit
#endif

// poi-challenge with live data (`L20PlayData`): the same photo → quiz → medal screens as the
// prototype, but the place, the photo upload, the answer check and the medal come from the server.

@MainActor
final class L20PoiLiveModel: ObservableObject {
    @Published var node: L20PoiNode?
    /// Retryable load failure (offline state) or the non-retryable reason (error state).
    @Published var loadMessage: String?
    @Published var loadRetryable: Bool = true
    @Published var photoURL: String?
    @Published var photoJPEG: Data?
    @Published var uploading: Bool = false
    @Published var submitting: Bool = false
    /// Inline note under the current step (rejection, missing location, upload failure…).
    @Published var note: String?
    /// Counts the answers the server judged wrong; only those mark the picked option (a lost network does not).
    @Published var wrongAnswers: Int = 0
    @Published var gapMeters: Int?
    @Published var medalName: String = ""
    /// The step shown under the too-far pill.
    @Published var step: String = "photo"
    var loadedID: Int?
}

/// What the live page does with an answer, apart from the views so a test can pin it.
enum L20PoiLiveRule {
    /// The server's one verdict on the option itself (`REJECTIONS` in `Core/ChallengePOI.swift`); every other refusal
    /// is about the place, the distance or the photo.
    static func isWrongAnswer(_ message: String) -> Bool {
        message.trimmingCharacters(in: .whitespacesAndNewlines) == "答案不正确"
    }

    /// A finished place that comes back on screen keeps its medal; another place, or an unfinished one, is read.
    static func keepsFinished(state: String, loaded: Int?, wanted: Int?) -> Bool {
        guard let loaded, loaded == wanted else { return false }
        return state == "done" || state == "repeat"
    }
}

/// Live photo step: shoot on site, upload through the scoped uploader, then 提交.
struct L20PoiLivePhoto: View {
    @Environment(\.cheinLang) private var lang
    @ObservedObject var live: L20PoiLiveModel
    let node: L20PoiNode
    let onShot: (Data, Int, Int) -> Void
    let onSubmit: () -> Void
    @State private var showingCamera: Bool = false
    @State private var cameraFailed: Bool = false
    /// Camera access is refused: the line and 打开设置, never the system camera's black screen.
    @State private var cameraDenied: Bool = false
    @State private var askingCamera: Bool = false
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    @ViewBuilder var body: some View {
        let shape = CheinRadius.continuous(CheinRadius.m)
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            if !node.address.isEmpty {
                Txt(node.address, en: node.address, style: .footnote, weight: .semibold, role: .tertiary)
            }
            KitHead(kicker: "拍照打卡", title: node.name, system: "camera.fill")
            if let lead = node.photoRequirement, !lead.isEmpty {
                Txt(lead, en: lead, style: .subhead, role: .secondary)
                    .padding(.bottom, CheinSpace.cardGap / 4)
            } else {
                Txt("拍下你到达这里的样子", style: .subhead, role: .secondary)
                    .padding(.bottom, CheinSpace.cardGap / 4)
            }
            ZStack {
                if let image = L20PoiLivePhoto.image(live.photoJPEG) {
                    image
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .clipShape(shape)
                        .accessibilityElement()
                        .accessibilityLabel(Text(L20Copy.s("已拍摄的照片").text(lang)))
                        .transition(.opacity)
                } else {
                    shape
                        .fill(CheinColor.surface)
                        .overlay { PoiStripes().clipShape(shape) }
                        .overlay {
                            shape.stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: CheinRadius.xs * 0.1875, dash: [CheinRadius.xs * 0.75, CheinRadius.xs / 2]))
                        }
                    Image(systemName: "camera.fill")
                        .font(.chein(.title1))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityHidden(true)
                }
            }
            .frame(height: PlayMeasure.tile + CheinSpace.side + CheinRadius.xs / 2)
            .clipped()
            .animation(CheinMotion.glass, value: live.photoJPEG)
            // At the accessibility sizes the two buttons stack, so neither title is squeezed.
            (typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: CheinSpace.cardGap / 2))
                : AnyLayout(HStackLayout(spacing: CheinSpace.cardGap / 2))) {
                FidABusyButton(title: live.photoJPEG == nil ? "拍照上传" : "重新拍摄", kind: .secondary, busy: live.uploading,
                               enabled: !live.submitting) { openCamera() }
                FidABusyButton(title: "提交", busy: live.submitting,
                               enabled: live.photoURL != nil && !live.uploading) { onSubmit() }
            }
            .padding(.top, CheinSpace.cardGap / 4)
            if cameraFailed {
                Txt("无法打开相机", style: .footnote, role: .warning)
            }
            if cameraDenied {
                Txt("相机权限已关闭，请在设置中开启后再拍照", style: .footnote, role: .warning)
                #if os(iOS)
                Tap(action: {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }, haptic: .light) {
                    Txt("打开设置", style: .footnote, weight: .semibold)
                        .underline()
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                #endif
            }
            if let note = live.note, !note.isEmpty {
                Txt(note, en: note, style: .footnote, role: .destructive)
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $showingCamera) {
            L20PoiCamera { jpeg, width, height in
                showingCamera = false
                guard let jpeg else { return }
                onShot(jpeg, width, height)
            }
            .ignoresSafeArea()
        }
        #endif
    }

    private func openCamera() {
        guard !live.uploading, !live.submitting, !askingCamera, !showingCamera else { return }
        #if os(iOS)
        cameraDenied = false
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            cameraFailed = true
            return
        }
        cameraFailed = false
        askingCamera = true
        Task { @MainActor in
            // Asked once before the camera opens, as the kits do.
            let allowed = await KitSensors.requestCamera()
            askingCamera = false
            if allowed { showingCamera = true } else { cameraDenied = true }
        }
        #else
        cameraFailed = true
        #endif
    }

    static func image(_ data: Data?) -> Image? {
        guard let data else { return nil }
        #if os(iOS)
        guard let ui = UIImage(data: data) else { return nil }
        return Image(uiImage: ui)
        #else
        return nil
        #endif
    }
}

/// Live quiz: the server judges the answer (`complete` with the option id), so there are no hints
/// or local verdicts; a rejection shows the server's message and the player can pick again.
struct L20PoiLiveQuiz: View {
    @EnvironmentObject private var session: L20Session
    @ObservedObject var live: L20PoiLiveModel
    let node: L20PoiNode
    let onConfirm: (Int) -> Void
    @State private var picked: Int?
    @State private var wrong: Int?

    private static let letters: [String] = ["A", "B", "C", "D", "E", "F"]

    @ViewBuilder var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            KitHead(kicker: "选项问答", title: node.question, system: "bubble.left")
            Txt("官方地点挑战", style: .subhead, role: .secondary)
            ForEach(Array(node.options.enumerated()), id: \.offset) { index, option in
                FidAOption(label: option.text, labelEn: option.text,
                           badge: index < L20PoiLiveQuiz.letters.count ? L20PoiLiveQuiz.letters[index] : nil,
                           mark: mark(index)) { pick(index) }
            }
            if let note = live.note, !note.isEmpty {
                Txt(note, en: note, style: .footnote, role: .destructive)
            }
            FidABusyButton(title: "确认", busy: live.submitting) { confirm() }
                .padding(.top, CheinSpace.cardGap / 4)
        }
        .onChange(of: live.wrongAnswers) { _, _ in
            // The server's 答案不正确 marks the picked option wrong until the player picks again.
            wrong = picked
        }
    }

    private func mark(_ index: Int) -> FidAOptionMark {
        if wrong == index { return .wrong }
        return picked == index ? .selected : .idle
    }

    private func pick(_ index: Int) {
        guard !live.submitting else { return }
        wrong = nil
        live.note = nil
        picked = index
    }

    private func confirm() {
        guard !live.submitting else { return }
        guard let picked else { session.report("先选一个选项"); return }
        onConfirm(picked)
    }
}

#if os(iOS)
/// System camera for the on-site photo. Returns a JPEG no larger than 2048 pt on its long side.
struct L20PoiCamera: UIViewControllerRepresentable {
    let onFinish: (Data?, Int, Int) -> Void

    func makeCoordinator() -> L20PoiCameraCoordinator {
        L20PoiCameraCoordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
}

final class L20PoiCameraCoordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    let onFinish: (Data?, Int, Int) -> Void

    init(onFinish: @escaping (Data?, Int, Int) -> Void) {
        self.onFinish = onFinish
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        guard let image = info[.originalImage] as? UIImage else {
            onFinish(nil, 0, 0)
            return
        }
        let longSide: CGFloat = max(image.size.width, image.size.height)
        let scale: CGFloat = longSide > 2048 ? 2048 / longSide : 1
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let resized: UIImage = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        onFinish(resized.jpegData(compressionQuality: 0.8), Int(size.width), Int(size.height))
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        onFinish(nil, 0, 0)
    }
}
#endif

/// English for the live poi-challenge strings that the prototype does not have.
enum L20ENPoiLive {
    static let extra: [String: String] = [
        "无法打开相机": "Can't open the camera",
        "相机权限已关闭，请在设置中开启后再拍照": "Camera access is off. Turn it on in Settings to take the photo.",
        "打开设置": "Open Settings",
        "登录后才能完成挑战": "Sign in to complete the challenge",
        "还没有配置挑战": "This place has no challenge yet",
    ]
}
