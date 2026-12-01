import ImageIO
import SwiftUI
import UIKit

/// Decoded, display-ready bitmaps for list artwork (G6-perf).
///
/// The byte caches (`CYCachedAsyncImageStore`) keep compressed bytes. Before this cache a cell rebuilt
/// `UIImage(data:)` in `body`, and the JPEG was decoded lazily on the main thread at first draw, so a
/// scroll back over cached cells decoded again. Here a bitmap is downsampled once, off the main actor,
/// with `kCGImageSourceShouldCacheImmediately`, and cells read it synchronously on the next appearance.
/// `NSCache` drops entries under memory pressure, and the cost limit bounds it, so long map/roam sessions do
/// not keep every tile they ever showed.
final class CYDecodedImageCache: @unchecked Sendable {
    static let shared = CYDecodedImageCache()
    /// About 48 MiB of decoded RGBA, roughly forty 1200 px covers.
    static let defaultCostLimit = 48 * 1024 * 1024
    /// Never decode more than this many source pixels (the sanitizer and blur renderer use the same 32 MP line).
    static let maximumSourcePixels = 32_000_000

    private let cache = NSCache<NSString, UIImage>()

    init(costLimit: Int = defaultCostLimit, countLimit: Int = 160) {
        cache.totalCostLimit = max(1, costLimit)
        cache.countLimit = max(1, countLimit)
    }

    static func key(_ source: String, maxPixel: Int) -> String { "\(max(1, maxPixel))|\(source)" }

    func image(for key: String) -> UIImage? { cache.object(forKey: key as NSString) }

    func store(_ image: UIImage, for key: String) {
        cache.setObject(image, forKey: key as NSString, cost: Self.cost(of: image))
    }

    func removeAll() { cache.removeAllObjects() }

    static func cost(of image: UIImage) -> Int {
        if let cg = image.cgImage { return max(1, cg.bytesPerRow * cg.height) }
        let pixels = image.size.width * image.scale * image.size.height * image.scale
        return max(1, Int(pixels) * 4)
    }

    /// Returns the cached bitmap, or downsamples `data` on a background executor and caches the result.
    func decode(_ data: Data, key: String, maxPixel: Int) async -> UIImage? {
        if let hit = image(for: key) { return hit }
        let side = max(1, maxPixel)
        let decoded = await Task.detached(priority: .userInitiated) {
            CYImageDownsampler.downsample(data, maxPixel: side)
        }.value
        guard let decoded else { return nil }
        store(decoded, for: key)
        return decoded
    }
}

/// Pure ImageIO downsampling. Callable from any thread; never touches UIKit drawing.
enum CYImageDownsampler {
    /// Pixel size of the image in `data` without decoding it, or nil when ImageIO cannot read the header.
    static func pixelSize(of data: Data) -> CGSize? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
              let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue,
              width > 0, height > 0 else { return nil }
        return CGSize(width: width, height: height)
    }

    /// A decoded bitmap whose longest side is at most `maxPixel` (never upscaled), with EXIF orientation applied.
    /// Images above `CYDecodedImageCache.maximumSourcePixels` and unreadable data return nil.
    static func downsample(_ data: Data, maxPixel: Int) -> UIImage? {
        guard !data.isEmpty,
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) > 0 else { return nil }
        var side = max(1, maxPixel)
        if let size = pixelSize(of: data) {
            guard Int(size.width) * Int(size.height) <= CYDecodedImageCache.maximumSourcePixels else { return nil }
            side = min(side, Int(max(size.width, size.height)))
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
