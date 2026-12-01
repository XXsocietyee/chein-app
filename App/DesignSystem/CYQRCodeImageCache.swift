import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// G6-perf: QR bitmaps for voucher, verification, station and team codes.
///
/// The views used to build a `CIContext` and run the generator inside a computed property read by `body`,
/// so every countdown tick or parent update re-created a Core Image context. One shared context renders now,
/// and each view keeps only its own current code in a `CYQRCodeMemo` (no process-wide cache of live codes).
enum CYQRCodeRenderer {
    private static let context = CIContext(options: [.cacheIntermediates: false])
    private static let lock = NSLock()

    /// Runs `render` with the shared context. Returns nil when Core Image cannot render.
    static func image(_ render: (CIContext) -> CGImage?) -> UIImage? {
        lock.lock()
        let bitmap = render(context)
        lock.unlock()
        return bitmap.map { UIImage(cgImage: $0) }
    }

    /// `correctionLevel` is "L", "M", "Q" or "H".
    static func image(for message: String, correctionLevel: String = "M") -> UIImage? {
        image { context in
            let filter = CIFilter.qrCodeGenerator()
            filter.message = Data(message.utf8)
            filter.correctionLevel = correctionLevel
            guard let output = filter.outputImage else { return nil }
            return context.createCGImage(output, from: output.extent)
        }
    }
}

/// G6-perf: one view's current QR bitmap. A new key renders again; the same key (a countdown tick) does not.
/// Held in the view's `@State`, so it leaves memory with the view.
final class CYQRCodeMemo {
    private var key: String?
    private var image: UIImage?

    func image(key newKey: String, render: () -> UIImage?) -> UIImage? {
        if let key, key == newKey { return image }
        key = newKey
        image = render()
        return image
    }
}

/// G6-perf: keeps the last decoded bytes so a view that re-renders every second does not run `UIImage(data:)` again.
final class CYDecodedBytesMemo {
    private var bytes: Data?
    private var image: UIImage?

    func image(for data: Data) -> UIImage? {
        if let bytes, bytes == data { return image }
        bytes = data
        image = UIImage(data: data)
        return image
    }
}

extension View {
    /// The white quiet zone behind a QR image. Scanners need it in the dark player app; it is data, not a surface.
    func cyQRQuietZone() -> some View {
        background(Color.white)
    }

    /// The same quiet zone with rounded corners.
    func cyQRQuietZone(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(Color.white, in: shape)
    }
}
