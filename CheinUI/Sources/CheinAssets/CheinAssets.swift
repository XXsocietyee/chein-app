import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The prototype's pictures (`proto/assets`), bundled as-is. Name them exactly as the prototype does,
/// relative to `assets/`: `CheinPicture("fe-night.jpg")`, `CheinPicture("member/memoji-1.webp")`.
public enum CheinAssets {
    #if canImport(UIKit)
    private static let cache = NSCache<NSString, UIImage>()

    public static func uiImage(_ path: String) -> UIImage? {
        let key = path as NSString
        if let hit = cache.object(forKey: key) { return hit }
        guard let url = Bundle.module.url(forResource: path, withExtension: nil, subdirectory: "assets")
            ?? Bundle.module.url(forResource: "assets/" + path, withExtension: nil),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        // O6: keep the decoded bitmap, so the picture is decoded once here instead of at every render commit
        // that shows it in a new layer (same pixels).
        let decoded = image.preparingForDisplay() ?? image
        cache.setObject(decoded, forKey: key)
        return decoded
    }
    #endif

    public static func exists(_ path: String) -> Bool {
        #if canImport(UIKit)
        return uiImage(path) != nil
        #else
        return false
        #endif
    }
}

/// A prototype picture that fills its frame (aspect-fill, clipped), or a neutral fill when missing.
public struct CheinPicture: View {
    private let path: String
    private let mode: ContentMode

    public init(_ path: String, mode: ContentMode = .fill) {
        self.path = path
        self.mode = mode
    }

    public var body: some View {
        #if canImport(UIKit)
        if let image = CheinAssets.uiImage(path) {
            Color.clear.overlay {
                Image(uiImage: image).resizable().aspectRatio(contentMode: mode)
            }
            .clipped()
            .accessibilityHidden(true)
        } else {
            Color.gray.opacity(0.2)
        }
        #else
        Color.gray.opacity(0.2)
        #endif
    }
}
