import CheinAssets
import CheinDesign
import CheinRoute
import PhotosUI
import SwiftUI
#if os(iOS)
import AVFoundation
import UIKit
#endif

/// How a visit ended, for the list behind it.
enum Studio2SiteVisitEnd {
    /// Closed without keeping anything.
    case closed
    /// 存好: the list then opens the place's opening hours.
    case kept
    /// 去改第 N 章: the list then opens the editor at that chapter.
    case editChapter
}

/// studio2-site · 在门口 (spec §st phone S3): one photo of the whole door, then one question at a time with two
/// large answers. A chapter with a 现场问题 is first asked 答案还看得到吗？; 看不到了 ends the visit as not checked.
/// Full-screen cover (NATIVE-RULES §3.3 E): its own navigation stack, Close at the leading edge, progress in the bar.
struct Studio2SiteVisitCover: View {
    @ObservedObject var model: Studio2SiteModel
    @State var visit: Studio2SiteVisit
    let finish: (Studio2SiteVisitEnd) -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var access: Studio2SiteCamera.Access = .unknown
    @State private var showCamera = false
    @State private var library: PhotosPickerItem?
    @State private var reading = false
    @State private var unreadable = false
    @State private var saving = false
    @State private var saveFailed = false
    @State private var kept = 0

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }

    var body: some View {
        Group {
            #if os(iOS)
            if showCamera && !visit.hasPhoto {
                // The system camera fills the cover; its own Cancel closes the visit.
                Studio2SiteCameraPicker { data in
                    showCamera = false
                    if let data {
                        reading = true
                        Task { await use(data) }
                    } else {
                        finish(.closed)
                    }
                }
                .ignoresSafeArea()
            } else {
                stack
            }
            #else
            stack
            #endif
        }
        .environment(\.colorScheme, .dark)
        .cheinPageColorScheme(.dark)
        .cheinRoleBoundary(fixed: .dark)
        .preferredColorScheme(.dark)
        .task {
            guard !visit.hasPhoto else { return }
            if visit.cameraRefused {
                access = .denied
                return
            }
            access = await Studio2SiteCamera.request()
            showCamera = access == .allowed
        }
    }

    private var stack: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if visit.hasPhoto {
                        Studio2SitePicture(data: visit.photo, sample: visit.samplePicture)
                            .frame(maxWidth: .infinity)
                            .frame(height: visit.isDone || visit.answerGone ? 236 : 390)
                            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                            .saturation(visit.answerGone ? 0 : 1)
                            .accessibilityLabel(Text(t("拍好的门口", "The door you took")))
                            .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.9), value: visit.step)
                    }
                    panel
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle(navigationTitle)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if #available(iOS 26.0, macOS 26.0, *) {
                        Button(role: .close) { finish(.closed) }
                    } else {
                        Button { finish(.closed) } label: {
                            Image(systemName: "xmark")
                        }
                        .accessibilityLabel(Text(t("关闭", "Close")))
                    }
                }
                if visit.hasPhoto && !visit.answerGone {
                    ToolbarItem(placement: .principal) {
                        ProgressView(value: Double(min(visit.step, visit.questions.count + 1)), total: Double(visit.questions.count + 1))
                            .frame(maxWidth: 160)
                            .tint(.white)
                            .accessibilityLabel(Text(t("进度", "Progress")))
                            .accessibilityValue(Text(stepText))
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: visit.step)
            .sensoryFeedback(.success, trigger: kept)
            .sensoryFeedback(.warning, trigger: visit.answerGone)
        }
    }

    private var navigationTitle: String {
        if !visit.hasPhoto { return t("拍下整个门口", "Take the whole door") }
        if visit.answerGone || visit.isDone { return "" }
        return stepText
    }

    private var stepText: String {
        if visit.isDone { return t("看过了", "Checked") }
        return t("第 \(visit.step) 问，共 \(visit.questions.count) 问", "Question \(visit.step) of \(visit.questions.count)")
    }

    @ViewBuilder
    private var panel: some View {
        if !visit.hasPhoto {
            photoStep
        } else if visit.answerGone {
            VStack(spacing: 10) {
                Text(t("换一个现场问题", "Change the on-site question"))
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                Text(t("答案看不到了，这一处不算看过", "The answer is gone, so this place is not checked"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                saveError
                Button(t("去改第 \(visit.number) 章", "Edit chapter \(visit.number)")) { finish(.editChapter) }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    .disabled(saving)
                    .padding(.top, 8)
                Button(t("先回去", "Not now")) { finish(.closed) }
                    .buttonStyle(.cheinText)
                    .frame(minHeight: 44)
            }
        } else if let question = visit.question {
            let copy = question.text(english: en)
            VStack(spacing: 14) {
                Text(copy.ask)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .id(question)
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { answers(copy) }
                    VStack(spacing: 8) { answers(copy) }
                }
                Button(t("重拍", "Retake")) { retake() }
                    .buttonStyle(.cheinText)
                    .frame(minHeight: 44)
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text(t("看过了", "Checked"))
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 14)
                ForEach(visit.questions, id: \.self) { question in
                    let copy = question.text(english: en)
                    LabeledContent(copy.short, value: visit.answers[question] == true ? copy.yes : copy.no)
                        .frame(minHeight: 44)
                    Divider()
                }
                LabeledContent(t("下次来看", "Check again by"),
                               value: Studio2SiteLogic.untilText(Studio2SiteLogic.expiry(of: Date()), english: en))
                    .frame(minHeight: 44)
                saveError
                Button(t("存好", "Save")) { Task { await keep() } }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    .disabled(saving)
                    .padding(.top, 16)
            }
            .font(.body)
        }
    }

    @ViewBuilder
    private func answers(_ copy: (ask: String, yes: String, no: String, short: String)) -> some View {
        Button(copy.no) { answer(false) }
            .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
        Button(copy.yes) { answer(true) }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
    }

    @ViewBuilder
    private var saveError: some View {
        if saveFailed {
            Text(t("没能存好，再试一次", "Not saved. Try again."))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// The photo step when the camera is not on screen: refused (say how to allow it), none on this device, or back
    /// from a photo that could not be read. 拍照 is the main button whenever the camera may be used; the library is
    /// always offered. While a photo is being cleaned, only a progress view shows.
    @ViewBuilder
    private var photoStep: some View {
        if reading {
            ProgressView(t("正在处理照片", "Preparing the photo"))
                .frame(maxWidth: .infinity, minHeight: 240)
        } else {
            VStack(spacing: 14) {
                if access == .denied {
                    ContentUnavailableView {
                        Label(t("相机没打开", "Camera is off"), systemImage: "camera")
                    } description: {
                        Text(t("在 设置 里允许使用相机", "Allow the camera in Settings"))
                    }
                    #if os(iOS)
                    Button(t("打开设置", "Open Settings")) { Studio2SiteCamera.openSettings() }
                        .buttonStyle(.cheinText)
                        .frame(minHeight: 44)
                    #endif
                } else if access == .unknown {
                    ProgressView()
                        .frame(minHeight: 120)
                } else {
                    ContentUnavailableView(t("拍下整个门口", "Take the whole door"), systemImage: "door.left.hand.open")
                }
                if unreadable {
                    Text(t("这张照片打不开", "This photo cannot be opened"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if access == .allowed {
                    Button(t("拍照", "Take photo")) {
                        unreadable = false
                        showCamera = true
                    }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                }
                if access != .unknown {
                    PhotosPicker(selection: $library, matching: .images) {
                        Label(t("从相册选一张", "Choose from library"), systemImage: "photo")
                    }
                    .buttonStyle(CheinButtonStyle(access == .allowed ? .secondary : .primary, fullWidth: true))
                    #if DEBUG
                    if model.isSample {
                        Button(t("用示例照片", "Use sample photo")) {
                            visit.samplePicture = model.samplePictures[visit.chapterID] ?? "city-camera.jpg"
                            visit.step = 1
                        }
                        .buttonStyle(.cheinText)
                        .frame(minHeight: 44)
                    }
                    #endif
                }
            }
            .onChange(of: library) {
                guard let item = library else { return }
                reading = true
                Task {
                    let data = try? await item.loadTransferable(type: Data.self)
                    library = nil
                    if let data {
                        await use(data)
                    } else {
                        unreadable = true
                        reading = false
                    }
                }
            }
        }
    }

    private func answer(_ yes: Bool) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.9)) {
            visit.answer(yes)
        }
        if visit.answerGone {
            // Not visible any more: kept at once as "does not count", so the door says so.
            Task { await keepGone() }
        }
    }

    private func retake() {
        visit.retake()
        unreadable = false
        #if os(iOS)
        showCamera = access == .allowed
        #endif
    }

    /// Every photo is drawn again before it is kept: no EXIF, GPS or device data reaches the disk.
    private func use(_ data: Data) async {
        reading = true
        let clean = await Task.detached { Studio2SitePhoto.clean(data: data) }.value
        reading = false
        guard let clean else {
            unreadable = true
            return
        }
        unreadable = false
        visit.photo = clean
        visit.step = 1
    }

    private func keep() async {
        saving = true
        let ok = await model.keep(visit)
        saving = false
        saveFailed = !ok
        if ok {
            kept += 1
            AccessibilityNotification.Announcement(t("存好了", "Saved")).post()
            finish(.kept)
        }
    }

    private func keepGone() async {
        saving = true
        let ok = await model.keep(visit)
        saving = false
        saveFailed = !ok
    }
}

/// Camera permission, asked only when the author starts a visit (never at launch).
enum Studio2SiteCamera {
    enum Access: Equatable { case unknown, allowed, denied, unavailable }

    @MainActor static func request() async -> Access {
        #if os(iOS)
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { return .unavailable }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .allowed
        case .denied, .restricted: return .denied
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .video) ? .allowed : .denied
        @unknown default: return .denied
        }
        #else
        return .unavailable
        #endif
    }

    @MainActor static func openSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
        #endif
    }
}

#if os(iOS)
/// The system camera. It hands back JPEG bytes; the cover cleans them before anything is kept.
struct Studio2SiteCameraPicker: UIViewControllerRepresentable {
    var finished: (Data?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(finished: finished) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let finished: (Data?) -> Void

        init(finished: @escaping (Data?) -> Void) {
            self.finished = finished
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            let image = info[.originalImage] as? UIImage
            finished(image?.jpegData(compressionQuality: 0.95))
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            finished(nil)
        }
    }
}
#endif
