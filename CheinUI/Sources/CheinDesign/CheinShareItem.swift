import Foundation
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
#endif
#if canImport(UIKit)
import LinkPresentation
import UIKit
#endif

/// QR codes for share links, drawn by CoreImage (`CIQRCodeGenerator`, correction level M).
public enum CheinShareQR {
    #if canImport(UIKit)
    /// A crisp black-on-white QR of `text`, at least `side` points; nil for empty text or a failed render.
    public static func image(_ text: String, side: CGFloat = 96, scale: CGFloat = 3) -> UIImage? {
        guard let cgImage = cgImage(text, pixels: side * scale) else { return nil }
        return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
    }
    #endif

    #if canImport(CoreImage)
    public static func cgImage(_ text: String, pixels: CGFloat) -> CGImage? {
        guard !text.isEmpty, let data = text.data(using: .utf8) else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        filter.correctionLevel = "M"
        guard let output = filter.outputImage, output.extent.width > 0 else { return nil }
        let factor = max(1, (pixels / output.extent.width).rounded(.up))
        let scaled = output.transformed(by: CGAffineTransform(scaleX: factor, y: factor))
        return CIContext(options: [.useSoftwareRenderer: false]).createCGImage(scaled, from: scaled.extent)
    }
    #endif
}

#if canImport(UIKit)
/// A share-sheet item that carries its own `LPLinkMetadata` (title and card image), so Messages, Mail and the
/// sheet header show the card instead of fetching the page. The shared value is the link itself.
public final class CheinShareLinkItem: NSObject, UIActivityItemSource {
    public let url: URL
    public let title: String
    public let image: UIImage?

    public init(url: URL, title: String, image: UIImage?) {
        self.url = url
        self.title = title
        self.image = image
    }

    public func activityViewControllerPlaceholderItem(_ controller: UIActivityViewController) -> Any { url }

    public func activityViewController(_ controller: UIActivityViewController,
                                       itemForActivityType activityType: UIActivity.ActivityType?) -> Any? { url }

    public func activityViewController(_ controller: UIActivityViewController,
                                       subjectForActivityType activityType: UIActivity.ActivityType?) -> String { title }

    public func activityViewControllerLinkMetadata(_ controller: UIActivityViewController) -> LPLinkMetadata? {
        Self.metadata(url: url, title: title, image: image)
    }

    public static func metadata(url: URL, title: String, image: UIImage?) -> LPLinkMetadata {
        let metadata = LPLinkMetadata()
        metadata.originalURL = url
        metadata.url = url
        metadata.title = title
        if let image {
            let provider = NSItemProvider(object: image)
            metadata.imageProvider = provider
            metadata.iconProvider = provider
        }
        return metadata
    }
}

/// Presents the system share sheet with a link card and the exported image. Used only when a share link exists;
/// without one the callers keep SwiftUI `ShareLink`.
@MainActor public enum CheinShareSheet {
    public static func present(link: CheinShareLinkItem, image: UIImage?, completion: @escaping (UIActivity.ActivityType?, Bool) -> Void) {
        var items: [Any] = [link]
        if let image { items.append(image) }
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { type, completed, _, _ in completion(type, completed) }
        guard let top = topController() else { return }
        controller.popoverPresentationController?.sourceView = top.view
        controller.popoverPresentationController?.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.maxY, width: 0, height: 0)
        top.present(controller, animated: true)
    }

    private static func topController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}
#endif
