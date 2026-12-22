import ImageIO
import SwiftUI
import UIKit

/// List artwork for the home, discover, and club feeds.
/// Uses the existing bounded loader and the existing byte cache. Full-size bitmaps are not stored.
enum PlayerFeedImages {
    static let store = CYCachedAsyncImageStore(capacity: 64)

    @MainActor
    static func image(for url: URL, maxPixel: Int) async -> UIImage? {
        let key = "\(maxPixel)|\(url.absoluteString)"
        if let decoded = decodedImage(for: url, maxPixel: maxPixel) {
            store.touch(key)
            return decoded
        }
        if let cached = store.peek(key) {
            store.touch(key)
            return await CYDecodedImageCache.shared.decode(cached, key: key, maxPixel: maxPixel)
        }
        guard let origin = ObjectCardMediaPolicy.origin(url.absoluteString) else { return nil }
        let thumb: Data
        do {
            thumb = try await store.coalesce(key) {
                let loader = ObjectCardBoundedImageLoader(policy: .init(approvedOrigins: [origin]))
                let bytes = try await loader.image(url: url.absoluteString)
                guard let thumb = try await PlayerFeedJSON.perform({ thumbnailJPEG(bytes, maxPixel: maxPixel) }) else {
                    throw CYCachedAsyncImageFailure.unavailable
                }
                return thumb
            }
        } catch {
            return nil
        }
        guard store.insert(thumb, for: key) || store.peek(key) != nil else { return nil }
        // Decode once, off the main actor, so the first draw and later scroll-backs do not decode on main.
        return await CYDecodedImageCache.shared.decode(thumb, key: key, maxPixel: maxPixel)
    }

    /// The display-ready thumbnail already decoded for this URL and size, read synchronously by cells
    /// so a cell that scrolls back into a lazy stack shows its image on the first frame instead of the placeholder.
    static func decodedImage(for url: URL, maxPixel: Int) -> UIImage? {
        CYDecodedImageCache.shared.image(for: "\(maxPixel)|\(url.absoluteString)")
    }
}

private func thumbnailJPEG(_ data: Data, maxPixel: Int) -> Data? {
    let side = max(1, maxPixel)
    guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: side,
        kCGImageSourceShouldCacheImmediately: true
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
    let out = NSMutableData()
    guard let dest = CGImageDestinationCreateWithData(out, "public.jpeg" as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
    guard CGImageDestinationFinalize(dest) else { return nil }
    return out as Data
}

/// Placeholder while the existing loader runs, then the cached thumbnail, or the failure view.
struct PlayerFeedRemoteImage<Placeholder: View, Failure: View>: View {
    let url: URL
    var maxPixel: Int
    var contentMode: ContentMode = .fill
    /// Spoken description; nil keeps the generic one.
    var alt: String? = nil
    @ViewBuilder var placeholder: () -> Placeholder
    @ViewBuilder var failure: () -> Failure
    @State private var phase: Phase = .waiting

    private enum Phase {
        case waiting
        case ready(UIImage)
        case failed
    }

    private var spoken: Text { alt.map { Text(verbatim: $0) } ?? Text("media.destination.image") }

    var body: some View {
        Group {
            switch phase {
            case .waiting:
                if let cached = PlayerFeedImages.decodedImage(for: url, maxPixel: maxPixel) {
                    Image(uiImage: cached).resizable().aspectRatio(contentMode: contentMode).accessibilityLabel(spoken)
                } else {
                    placeholder()
                }
            case .failed:
                failure()
            case .ready(let image):
                Image(uiImage: image).resizable().aspectRatio(contentMode: contentMode).accessibilityLabel(spoken)
            }
        }
        .task(id: url) {
            if let cached = PlayerFeedImages.decodedImage(for: url, maxPixel: maxPixel) {
                phase = .ready(cached)
                return
            }
            phase = .waiting
            guard let image = await PlayerFeedImages.image(for: url, maxPixel: maxPixel) else {
                if !Task.isCancelled { phase = .failed }
                return
            }
            if !Task.isCancelled { phase = .ready(image) }
        }
    }
}
