import SwiftUI
import CheinDesign
import CheinAssets
#if os(iOS)
import UIKit
import AVFoundation
#endif

/// city-stamp, live only: the system camera for the stamp photo. The app crops it to 4:5, strips the
/// metadata and uploads it (`L04PassportData.l04CityStampCreate`). Previews and the review host never open it.
enum L04CameraAccess {
    case allowed, denied, unavailable

    @MainActor static var current: L04CameraAccess {
        #if os(iOS)
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { return .unavailable }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted: return .denied
        default: return .allowed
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

/// A captured city-stamp photo: JPEG bytes for the upload and the picture shown in the note.
struct L04Shot {
    let jpeg: Data
    let image: Image
}

#if os(iOS)
struct L04CameraPicker: UIViewControllerRepresentable {
    var finished: (L04Shot?) -> Void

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
        let finished: (L04Shot?) -> Void

        init(finished: @escaping (L04Shot?) -> Void) {
            self.finished = finished
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            guard let image = info[.originalImage] as? UIImage, let jpeg = image.jpegData(compressionQuality: 0.9) else {
                finished(nil)
                return
            }
            finished(L04Shot(jpeg: jpeg, image: Image(uiImage: image)))
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            finished(nil)
        }
    }
}
#endif

/// The received ticket picture (approved https URL from the app), with the prototype picture as placeholder.
struct L04RemotePicture: View {
    let url: String
    let placeholder: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let link = URL(string: url), url.isEmpty == false {
            CheinRemotePicture(url: link, label: CheinCopy(zh: "换到的照片", en: "The photo you received").text(lang),
                               fill: CheinColor.surface, ink: CheinColor.textSecondary)
        } else {
            CheinPicture(placeholder)
        }
    }
}

/// Presents the system camera on iOS; nothing elsewhere (the page keeps its prototype shutter).
struct L04CameraSheet: ViewModifier {
    @Binding var isPresented: Bool
    var finished: (L04Shot?) -> Void

    func body(content: Content) -> some View {
        #if os(iOS)
        content.fullScreenCover(isPresented: $isPresented) {
            L04CameraPicker(finished: finished)
                .ignoresSafeArea()
        }
        #else
        content
        #endif
    }
}
