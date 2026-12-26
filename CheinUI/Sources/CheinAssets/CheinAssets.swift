import CheinDesign
import SwiftUI
#if canImport(UIKit)
import ImageIO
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

    private static let sizes = NSCache<NSString, NSValue>()

    /// The picture's size from the file header, without decoding it (for layouts that need the aspect ratio first).
    public static func pixelSize(_ path: String) -> CGSize? {
        let key = path as NSString
        if let hit = sizes.object(forKey: key) { return hit.cgSizeValue }
        guard let url = fileURL(path),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = (info[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let height = (info[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              width > 0, height > 0 else { return nil }
        let turned = ((info[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1) >= 5
        let size = turned ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
        sizes.setObject(NSValue(cgSize: size), forKey: key)
        return size
    }
    #endif

    private static func fileURL(_ path: String) -> URL? {
        // An empty name makes Bundle return the first file it finds.
        guard !path.isEmpty else { return nil }
        return Bundle.module.url(forResource: path, withExtension: nil, subdirectory: "assets")
            ?? Bundle.module.url(forResource: "assets/" + path, withExtension: nil)
    }

    /// Pictures with words painted in them have an English twin; every other picture is the same in both languages.
    public static func localized(_ path: String, _ lang: CheinLang) -> String {
        guard lang == .en, path == "clubs-a/club_cover_default.jpg" else { return path }
        return "clubs-a/club_cover_default_en.jpg"
    }

    /// Whether the file is in the bundle. Unlike `exists` it does not read the picture, so a view can ask while drawing.
    public static func isBundled(_ path: String) -> Bool { fileURL(path) != nil }

    public static func exists(_ path: String) -> Bool {
        #if canImport(UIKit)
        return uiImage(path) != nil
        #else
        return false
        #endif
    }
}

/// A prototype picture that fills its frame (aspect-fill, clipped), or a neutral fill when missing.
///
/// PERF-1224: drawn from `CheinImagePipeline` — decoded off the main thread and downsampled to the frame it is shown
/// in. The first time a picture is seen this session it is still drawn synchronously from the bundle (no placeholder
/// flash), then swapped for the downsampled copy; a recycled row draws the cached copy straight away.
public struct CheinPicture: View {
    private let source: String
    private let mode: ContentMode
    @Environment(\.cheinLang) private var lang
    private var path: String { CheinAssets.localized(source, lang) }

    #if canImport(UIKit)
    @Environment(\.displayScale) private var displayScale
    @State private var box: CGSize = .zero
    @State private var loaded: (path: String, image: CGImage)?
    #endif

    public init(_ path: String, mode: ContentMode = .fill) {
        self.source = path
        self.mode = mode
    }

    public var body: some View {
        #if canImport(UIKit)
        picture
            .onGeometryChange(for: CGSize.self) { $0.size } action: { box = $0 }
            .task(id: TaskKey(path: path, box: CheinImageBox(box, scale: displayScale))) {
                let path = path
                let key = CheinImageBox(box, scale: displayScale)
                guard !key.isEmpty else { return }
                if let image = await CheinImagePipeline.shared.image(.bundle(path), points: key.points, scale: key.scale),
                   !Task.isCancelled {
                    loaded = (path, image)
                }
            }
        #else
        Color.gray.opacity(0.2)
        #endif
    }

    #if canImport(UIKit)
    private var shown: Image? {
        if let loaded, loaded.path == path { return Image(decorative: loaded.image, scale: 1) }
        if let hit = CheinImagePipeline.shared.latest(.bundle(path)) { return Image(decorative: hit, scale: 1) }
        if let image = CheinAssets.uiImage(path) { return Image(uiImage: image) }
        return nil
    }

    @ViewBuilder private var picture: some View {
        if let image = shown {
            Color.clear.overlay {
                image.resizable().aspectRatio(contentMode: mode)
            }
            .clipped()
            .accessibilityHidden(true)
        } else {
            Color.gray.opacity(0.2)
        }
    }

    private struct TaskKey: Hashable {
        let path: String
        let box: CheinImageBox
    }
    #endif
}
