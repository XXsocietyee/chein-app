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

    /// Reads the file on the calling thread. Views draw through `CheinPicture`, which loads off the main thread.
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

    /// The picture when it is already in memory; never touches the disk.
    static func cached(_ path: String) -> UIImage? {
        cache.object(forKey: path as NSString)
    }

    /// Reads and decodes away from the main thread. Views asking for the same path share one read.
    public static func load(_ path: String) async -> UIImage? {
        if let hit = cached(path) { return hit }
        guard isBundled(path) else { return nil }
        return await loader.image(path)
    }

    private static let loader = Loader()

    private actor Loader {
        private var running: [String: Task<UIImage?, Never>] = [:]

        func image(_ path: String) async -> UIImage? {
            if let task = running[path] { return await task.value }
            let task = Task.detached(priority: .userInitiated) { CheinAssets.decoded(path) }
            running[path] = task
            let image = await task.value
            running[path] = nil
            return image
        }
    }

    private static func decoded(_ path: String) -> UIImage? {
        guard let image = uiImage(path) else { return nil }
        let ready = image.preparingForDisplay() ?? image
        cache.setObject(ready, forKey: path as NSString)
        return ready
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

    /// Whether the file is in the bundle. Unlike `exists` it does not read the picture, so a view can ask while drawing.
    public static func isBundled(_ path: String) -> Bool {
        #if canImport(UIKit)
        if cached(path) != nil { return true }
        #endif
        return fileURL(path) != nil
    }

    public static func exists(_ path: String) -> Bool {
        #if canImport(UIKit)
        return uiImage(path) != nil
        #else
        return false
        #endif
    }
}

extension EnvironmentValues {
    /// Set to true on content given to `ImageRenderer`: it draws once, so its pictures must be read in that same pass.
    @Entry public var cheinPicturesImmediate: Bool = false
}

/// A prototype picture that fills its frame (aspect-fill, clipped), or a neutral fill when missing.
/// A picture not in memory yet is read and decoded off the main thread; its frame stays the same size meanwhile.
public struct CheinPicture: View {
    private let path: String
    private let mode: ContentMode

    public init(_ path: String, mode: ContentMode = .fill) {
        self.path = path
        self.mode = mode
    }

    #if canImport(UIKit)
    private struct Held {
        let path: String
        let image: UIImage
    }

    @Environment(\.cheinPicturesImmediate) private var immediate
    @State private var held: Held?

    /// Falls back to the previous picture while the next one is read, so a changing path never flashes empty.
    private var shown: UIImage? {
        if let held, held.path == path { return held.image }
        if let hit = CheinAssets.cached(path) { return hit }
        guard CheinAssets.isBundled(path) else { return nil }
        return immediate ? CheinAssets.uiImage(path) : held?.image
    }
    #endif

    public var body: some View {
        #if canImport(UIKit)
        Group {
            if let image = shown {
                Color.clear.overlay {
                    Image(uiImage: image).resizable().aspectRatio(contentMode: mode)
                }
                .clipped()
            } else if CheinAssets.isBundled(path) {
                Color.clear
            } else {
                Color.gray.opacity(0.2)
            }
        }
        .accessibilityHidden(true)
        .task(id: path) {
            guard let image = await CheinAssets.load(path), !Task.isCancelled else { return }
            held = Held(path: path, image: image)
        }
        #else
        Color.gray.opacity(0.2)
        #endif
    }
}
