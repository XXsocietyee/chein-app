import SwiftUI
import CheinDesign
import CheinAssets
#if canImport(UIKit)
import UIKit
#endif

/// A prototype `<img style="width:100%">`: full width, the picture's own aspect ratio
/// (falls back to 4:3 when the file is missing), clipped to `radius`.
struct L03Photo: View {
    let path: String
    var radius: CGFloat = CheinRadius.s

    private var ratio: CGFloat {
        #if canImport(UIKit)
        if let image = CheinAssets.uiImage(path), image.size.height > 0 {
            return image.size.width / image.size.height
        }
        #endif
        return 4.0 / 3.0
    }

    var body: some View {
        CheinPicture(path)
            .aspectRatio(ratio, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipShape(CheinRadius.continuous(radius))
    }
}

/// A round prototype avatar (`border-radius:50%; object-fit:cover`) with an optional ring.
struct L03Face: View {
    let path: String
    let size: CGFloat
    var ring: Color = .clear
    var ringWidth: CGFloat = 0
    var fill: Color = .clear

    var body: some View {
        CheinPicture(path)
            .frame(width: size, height: size)
            .background(fill)
            .clipShape(Circle())
            .overlay(Circle().stroke(ring, lineWidth: ringWidth))
            .accessibilityHidden(true)
    }
}
