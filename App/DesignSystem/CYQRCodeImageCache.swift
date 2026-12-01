import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// G6-perf: QR bitmaps for voucher, verification, station and team codes.
///
/// The views used to build a `CIContext` and run the generator inside a computed property read by `body`,
/// so every countdown tick or parent update re-created a Core Image context. One shared context is reused,
/// and each (message, level) bitmap is kept until memory pressure.
enum CYQRCodeImageCache {
    private static let context = CIContext(options: [.cacheIntermediates: false])
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 16
        return cache
    }()
    private static let lock = NSLock()

    /// `correctionLevel` is "L", "M", "Q" or "H". Returns nil when Core Image cannot render the code.
    static func image(for message: String, correctionLevel: String = "M") -> UIImage? {
        image(key: "\(correctionLevel)|\(message)") { context in
            let filter = CIFilter.qrCodeGenerator()
            filter.message = Data(message.utf8)
            filter.correctionLevel = correctionLevel
            guard let output = filter.outputImage else { return nil }
            return context.createCGImage(output, from: output.extent)
        }
    }

    /// Cached bitmap for `key`, rendered once by `render` with the shared context.
    static func image(key: String, render: (CIContext) -> CGImage?) -> UIImage? {
        let cacheKey = key as NSString
        if let hit = cache.object(forKey: cacheKey) { return hit }
        lock.lock()
        let bitmap = render(context)
        lock.unlock()
        guard let bitmap else { return nil }
        let image = UIImage(cgImage: bitmap)
        cache.setObject(image, forKey: cacheKey)
        return image
    }
}

/// G6-perf: keeps the last decoded bytes so a view that re-renders every second does not run `UIImage(data:)` again.
@MainActor final class CYDecodedBytesMemo {
    private var bytes: Data?
    private var image: UIImage?

    func image(for data: Data) -> UIImage? {
        if let bytes, bytes == data { return image }
        bytes = data
        image = UIImage(data: data)
        return image
    }
}
