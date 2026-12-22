import CheinAssets
import CheinDesign
import SwiftUI

/// A picture that is either a server URL (live data: uploaded covers, merchant photos) or a prototype asset path.
/// Remote pictures fill and clip like `CheinPicture`, with the same neutral fill, and a photo symbol, while loading or on failure.
struct L18LivePicture: View {
    var path: String
    var mode: ContentMode = .fill
    /// Merchant pages (`.cheinMerchantSide()`) get the light placeholder fill.
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        if path.hasPrefix("https://") || path.hasPrefix("http://"), let url = URL(string: path) {
            CheinRemotePicture(url: url, mode: mode, fill: palette.systemFillStrong, ink: palette.textSecondary)
        } else {
            CheinPicture(path, mode: mode)
        }
    }
}
