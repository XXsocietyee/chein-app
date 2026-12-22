import SwiftUI
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
#endif

/// The invite QR, drawn with Core Image: dark modules on white with a four-module quiet zone, never smoothed.
/// L18Publish cannot reach the lanes' private QR helpers (L10, L13), so this is its own copy of the same steps.
enum Studio2InviteQR {
    /// One point per module before scaling; the view scales it up with `.interpolation(.none)`.
    static func image(for text: String) -> CGImage? {
        #if canImport(CoreImage)
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let code = filter.outputImage else { return nil }
        let padded = code.composited(over: CIImage(color: CIColor.white))
            .cropped(to: code.extent.insetBy(dx: -4, dy: -4))
        return CIContext().createCGImage(padded, from: padded.extent)
        #else
        return nil
        #endif
    }
}

struct Studio2InviteQRView: View {
    var text: String
    var label: String
    /// At least 200 pt, larger with Dynamic Type.
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 216

    var body: some View {
        if let image = Studio2InviteQR.image(for: text) {
            Image(decorative: image, scale: 1)
                .interpolation(.none)
                .resizable()
                .frame(width: max(200, min(side, 300)), height: max(200, min(side, 300)))
                .accessibilityElement()
                .accessibilityLabel(Text(label))
                .accessibilityAddTraits(.isImage)
        } else {
            Image(systemName: "qrcode")
                .font(.chein(.largeTitle))
                .frame(width: 200, height: 200)
                .accessibilityLabel(Text(label))
        }
    }
}
