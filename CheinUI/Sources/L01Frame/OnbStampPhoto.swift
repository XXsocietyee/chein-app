import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
import AVFoundation
import Photos
#endif

/// onb-stamp photo, local only: cut the stamp frame out of the photo (`crop.js` mapping), redraw it into a
/// fresh bitmap (no EXIF / GPS survives), keep it on this phone and, only when the player asks, add it to Photos.
/// Nothing here talks to a server.
enum OnbStampRender {
    /// Longest stamp edge kept on the phone (the app's other stamp crops stop at 1600 px wide).
    static let maxOutputWidth: CGFloat = 1600

    /// The 4:5 pixels under the viewfinder frame of `layout`, from an upright image.
    static func crop(_ image: CGImage, layout: OnbStampLayout, maxOutputWidth: CGFloat = OnbStampRender.maxOutputWidth) -> CGImage? {
        let frame = layout.cardFrame
        guard let crop = OnbStampCropper.rect(
            imageWidth: CGFloat(image.width),
            imageHeight: CGFloat(image.height),
            viewportWidth: layout.screenW,
            viewportHeight: layout.screenH,
            frameLeft: frame.minX,
            frameTop: frame.minY,
            frameWidth: frame.width,
            frameHeight: frame.height
        ) else { return nil }
        return draw(image, crop: crop, maxOutputWidth: maxOutputWidth)
    }

    /// Redraw `crop` of `image` into a new sRGB bitmap, `outputWidth` capped to `maxOutputWidth` (kept a multiple of 4).
    static func draw(_ image: CGImage, crop: OnbStampCrop, maxOutputWidth: CGFloat = OnbStampRender.maxOutputWidth) -> CGImage? {
        let cap: CGFloat = max(4, floor(maxOutputWidth / 4) * 4)
        let outWidth: CGFloat = min(crop.outputWidth, cap)
        let outHeight: CGFloat = outWidth * 5 / 4
        guard crop.sourceWidth > 0, crop.sourceHeight > 0,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil,
                  width: Int(outWidth),
                  height: Int(outHeight),
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: space,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else { return nil }
        context.interpolationQuality = .high
        let scaleX: CGFloat = outWidth / crop.sourceWidth
        let scaleY: CGFloat = outHeight / crop.sourceHeight
        let imageHeight = CGFloat(image.height)
        // Core Graphics counts y from the bottom: the source row `sourceY` must land on the output's top edge.
        let rect = CGRect(
            x: -crop.sourceX * scaleX,
            y: -(imageHeight - crop.sourceY - crop.sourceHeight) * scaleY,
            width: CGFloat(image.width) * scaleX,
            height: imageHeight * scaleY
        )
        context.draw(image, in: rect)
        return context.makeImage()
    }

    /// A new JPEG with no metadata dictionary (the mini-program re-encodes for the same reason).
    static func jpeg(_ image: CGImage, quality: CGFloat = 0.92) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    #if os(iOS)
    /// The photo drawn upright at its pixel size (camera photos carry an EXIF orientation).
    static func upright(_ image: UIImage) -> CGImage? {
        if image.imageOrientation == .up, let cgImage = image.cgImage { return cgImage }
        let pixels = CGSize(width: floor(image.size.width * image.scale), height: floor(image.size.height * image.scale))
        guard pixels.width > 0, pixels.height > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: pixels, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: pixels))
        }
        return rendered.cgImage
    }

    /// Photo → upright → frame crop → clean JPEG. Nil when the crop or the encode fails (the page asks for a retake).
    static func stamp(from image: UIImage, layout: OnbStampLayout) -> OnbStampShot? {
        guard let upright = upright(image),
              let cropped = crop(upright, layout: layout),
              let jpeg = jpeg(cropped) else { return nil }
        return OnbStampShot(jpeg: jpeg, image: UIImage(cgImage: cropped))
    }
    #endif
}

#if os(iOS)
/// A cropped first-stamp photo: the clean JPEG kept on the phone and the picture shown in the viewfinder.
struct OnbStampShot {
    let jpeg: Data
    let image: UIImage
}
#endif

/// The first stamp's photo on this phone (Application Support, not backed up to a server by the app).
struct OnbStampStore {
    let directory: URL

    static var standard: OnbStampStore? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return OnbStampStore(directory: base.appendingPathComponent("OnbStamp", isDirectory: true))
    }

    var fileURL: URL { directory.appendingPathComponent("first-stamp.jpg", isDirectory: false) }

    /// Writes atomically; a second save replaces the first stamp's photo.
    @discardableResult
    func save(_ jpeg: Data) throws -> URL {
        guard !jpeg.isEmpty else { throw CocoaError(.fileWriteUnknown) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
        try jpeg.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try jpeg.write(to: fileURL, options: [.atomic])
        #endif
        return fileURL
    }

    func load() -> Data? {
        try? Data(contentsOf: fileURL)
    }

    func remove() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}

/// Adding the stamp to Photos: add-only access, asked only when the player turns it on.
enum OnbStampPhotosResult: Equatable {
    case saved, denied, failed
}

enum OnbStampPhotos {
    @MainActor static func add(_ jpeg: Data) async -> OnbStampPhotosResult {
        #if os(iOS)
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: jpeg, options: nil)
            }
            return .saved
        } catch {
            return .failed
        }
        #else
        return .failed
        #endif
    }
}

/// The system camera when it can open; the photo library otherwise (the simulator has no camera).
enum OnbStampCameraAccess {
    case allowed, denied, unavailable

    @MainActor static var current: OnbStampCameraAccess {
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

#if os(iOS)
/// `UIImagePickerController` camera returning the original photo (cropped by the page with the frame it showed).
struct OnbStampCameraPicker: UIViewControllerRepresentable {
    var finished: (UIImage?) -> Void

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
        let finished: (UIImage?) -> Void

        init(finished: @escaping (UIImage?) -> Void) {
            self.finished = finished
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            finished(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            finished(nil)
        }
    }
}
#endif
