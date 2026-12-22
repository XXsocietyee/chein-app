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
///
/// PERF-1224: drawn from `CheinImagePipeline` — decoded off the main thread and downsampled to the frame it is shown
/// in. The first time a picture is seen this session it is still drawn synchronously from the bundle (no placeholder
/// flash), then swapped for the downsampled copy; a recycled row draws the cached copy straight away.
public struct CheinPicture: View {
    private let path: String
    private let mode: ContentMode

    #if canImport(UIKit)
    @Environment(\.displayScale) private var displayScale
    @State private var box: CGSize = .zero
    @State private var loaded: (path: String, image: CGImage)?
    #endif

    public init(_ path: String, mode: ContentMode = .fill) {
        self.path = path
        self.mode = mode
    }

    public var body: some View {
        #if canImport(UIKit)
        picture
            .onGeometryChange(for: CGSize.self) { $0.size } action: { box = $0 }
            .task(id: TaskKey(path: path, box: CheinImageBox(box, scale: displayScale))) {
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
