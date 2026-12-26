import SwiftUI
import CheinDesign
#if os(iOS)
import UIKit
import AVFoundation
#endif

/// p3-stamp-camera, live only: the system camera for one stamp photo. The app crops it to 4:5, strips the
/// metadata and uploads it (`L05JourneyData.l05SaveStamp`). Previews and the review host never open it.
enum L05JourneyCameraAccess {
    /// `undecided`: the system has not asked this player yet (`ask`).
    case allowed, undecided, denied, unavailable

    @MainActor static var current: L05JourneyCameraAccess {
        #if os(iOS)
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { return .unavailable }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted: return .denied
        case .notDetermined: return .undecided
        default: return .allowed
        }
        #else
        return .unavailable
        #endif
    }

    /// The system's own question, before the camera opens: a refusal inside the picker leaves a black camera.
    @MainActor static func ask() async -> Bool {
        #if os(iOS)
        return await AVCaptureDevice.requestAccess(for: .video)
        #else
        return false
        #endif
    }

    /// The page state for a camera that cannot open; nil while it can. No camera at all is not a refused permission.
    static func fault(_ access: L05JourneyCameraAccess) -> String? {
        switch access {
        case .allowed, .undecided: return nil
        case .denied: return "cam-denied"
        case .unavailable: return "cam-noset"
        }
    }

    @MainActor static func openSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
        #endif
    }
}

/// A captured stamp photo: JPEG bytes for the upload and the picture shown in the viewfinder.
struct L05JourneyShot {
    let jpeg: Data
    let image: Image
}

#if os(iOS)
struct L05JourneyCameraPicker: UIViewControllerRepresentable {
    var finished: (L05JourneyShot?) -> Void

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
        let finished: (L05JourneyShot?) -> Void

        init(finished: @escaping (L05JourneyShot?) -> Void) {
            self.finished = finished
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            guard let image = info[.originalImage] as? UIImage, let jpeg = image.jpegData(compressionQuality: 0.9) else {
                finished(nil)
                return
            }
            finished(L05JourneyShot(jpeg: jpeg, image: Image(uiImage: image)))
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            finished(nil)
        }
    }
}
#endif
