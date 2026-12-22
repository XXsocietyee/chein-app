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
    /// 保存: the list then opens the place's opening hours.
    case kept
}

/// studio2-site · 在门口 (spec §st phone S3): one photo of the whole door, then one question at a time with two
/// large answers.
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
                            .frame(height: visit.isDone ? 236 : 390)
                            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                            .accessibilityLabel(Text(t("门口照片", "Door photo")))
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
                if visit.hasPhoto {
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
        }
    }

    private var navigationTitle: String {
        if !visit.hasPhoto { return t("门口照片", "Door photo") }
        if visit.isDone { return "" }
        return "\(visit.step)/\(visit.questions.count)"
    }

    /// VoiceOver keeps the full wording.
    private var stepText: String {
        if visit.isDone { return t("已到访", "Visited") }
        return t("第 \(visit.step) 项，共 \(visit.questions.count) 项", "Question \(visit.step) of \(visit.questions.count)")
    }

    @ViewBuilder
    private var panel: some View {
        if !visit.hasPhoto {
            photoStep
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
                Button(t("重新拍摄", "Retake")) { retake() }
                    .buttonStyle(.cheinText)
                    .frame(minHeight: 44)
            }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text(t("已到访", "Visited"))
                    .font(.title2.bold())
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 14)
                ForEach(visit.questions, id: \.self) { question in
                    let copy = question.text(english: en)
                    LabeledContent(copy.short, value: visit.answers[question] == true ? copy.yes : copy.no)
                        .frame(minHeight: 44)
                    Divider()
                }
                LabeledContent(t("有效期至", "Valid until"),
                               value: Studio2SiteLogic.dateText(Studio2SiteLogic.expiry(of: Date()), english: en))
                    .frame(minHeight: 44)
                saveError
                Button(t("保存", "Save")) { Task { await keep() } }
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
            Text(t("保存失败，请重试", "Couldn't save. Try again"))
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
            ProgressView(t("处理中", "Processing"))
                .frame(maxWidth: .infinity, minHeight: 240)
        } else {
            VStack(spacing: 14) {
                if access == .denied {
                    ContentUnavailableView(t("无法使用相机", "Camera unavailable"), systemImage: "camera")
                    #if os(iOS)
                    Button(t("设置", "Settings")) { Studio2SiteCamera.openSettings() }
                        .buttonStyle(.cheinText)
                        .frame(minHeight: 44)
                    #endif
                } else if access == .unknown {
                    ProgressView()
                        .frame(minHeight: 120)
                } else {
                    ContentUnavailableView(t("门口照片", "Door photo"), systemImage: "door.left.hand.open")
                }
                if unreadable {
                    Text(t("无法读取照片", "Couldn't read photo"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if access == .allowed {
                    Button(t("拍摄", "Take photo")) {
                        unreadable = false
                        showCamera = true
                    }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                }
                if access != .unknown {
                    PhotosPicker(selection: $library, matching: .images) {
                        Label(t("从相册选择", "Choose from Library"), systemImage: "photo")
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
            AccessibilityNotification.Announcement(t("已保存", "Saved")).post()
            finish(.kept)
        }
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
