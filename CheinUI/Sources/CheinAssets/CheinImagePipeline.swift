import Foundation
import ImageIO
import SwiftUI
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// PERF-1224: the one shared image loader for bundled pictures (`CheinPicture`) and remote pictures
/// (`CheinAsyncImage`). Pictures are decoded off the main thread with ImageIO, downsampled to the size they are
/// shown at (display points x screen scale, never upscaled), and kept decoded in an `NSCache`. Remote bytes are
/// fetched once per URL (in-flight requests are shared) through `URLSession.shared`, so `URLCache.shared` still
/// applies exactly as it did for `AsyncImage`.
public final class CheinImagePipeline: @unchecked Sendable {
    public static let shared = CheinImagePipeline()

    /// Where a picture comes from.
    public enum Source: Hashable, Sendable {
        /// A prototype picture under `CheinAssets/assets/` (the `CheinPicture` path).
        case bundle(String)
        case remote(URL)

        var id: String {
            switch self {
            case .bundle(let path): "b:" + path
            case .remote(let url): "r:" + url.absoluteString
            }
        }
    }

    private final class Decoded {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    private let decoded = NSCache<NSString, Decoded>()
    private let bytes = NSCache<NSString, NSData>()
    private let lock = NSLock()
    /// The last decoded key per source, so a re-created view (a recycled list row) can draw synchronously.
    private var latestKey: [String: String] = [:]
    private var decoding: [String: Task<CGImage?, Never>] = [:]
    private var downloading: [String: Task<Data?, Never>] = [:]

    init() {
        decoded.totalCostLimit = 96 * 1024 * 1024
        bytes.totalCostLimit = 24 * 1024 * 1024
    }

    // MARK: - Synchronous lookups (main thread safe, no decoding)

    /// The most recently decoded image for `source`, at whatever size it was last shown, if it is still cached.
    public func latest(_ source: Source) -> CGImage? {
        guard let key = lock.withLock({ latestKey[source.id] }) else { return nil }
        return decoded.object(forKey: key as NSString)?.image
    }

    // MARK: - Loading

    /// The picture decoded for a box of `points` at `scale` (aspect-fill coverage, so it is sharp for `.fill` and
    /// `.fit`). A zero box decodes the full picture. Concurrent calls for the same picture and size share one decode.
    public func image(_ source: Source, points: CGSize, scale: CGFloat) async -> CGImage? {
        guard let data = await data(for: source) else { return nil }
        if Task.isCancelled { return nil }
        guard let imageSource = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let maxPixel = Self.maxPixel(imageSource, points: points, scale: scale)
        let key = source.id + "#" + String(maxPixel ?? 0)
        if let hit = decoded.object(forKey: key as NSString) {
            remember(source, key)
            return hit.image
        }
        let task: Task<CGImage?, Never> = lock.withLock {
            if let running = decoding[key] { return running }
            let started = Task.detached(priority: .userInitiated) { Self.decode(imageSource, maxPixel: maxPixel) }
            decoding[key] = started
            return started
        }
        let image = await task.value
        lock.withLock { decoding[key] = nil }
        if let image {
            decoded.setObject(Decoded(image), forKey: key as NSString, cost: image.bytesPerRow * image.height)
            remember(source, key)
        }
        return image
    }

    /// Warms the byte cache for pictures a list is about to show (the next rows), so they appear without a
    /// network round trip. Remote URLs are fetched once; bundled pictures are read from disk off the main thread.
    public func prefetch(_ sources: [Source]) {
        for source in sources where latest(source) == nil {
            Task.detached(priority: .utility) { [self] in _ = await self.data(for: source) }
        }
    }

    /// Convenience for lists that carry remote URL strings (`https://` only; anything else is ignored).
    public func prefetch(urls: [String]) {
        prefetch(urls.compactMap { text in
            guard text.hasPrefix("https://"), let url = URL(string: text) else { return nil }
            return .remote(url)
        })
    }

    // MARK: - Bytes

    private func data(for source: Source) async -> Data? {
        let key = source.id as NSString
        if let hit = bytes.object(forKey: key) { return hit as Data }
        let task: Task<Data?, Never> = lock.withLock {
            if let running = downloading[source.id] { return running }
            let started = Task.detached(priority: .userInitiated) { await Self.read(source) }
            downloading[source.id] = started
            return started
        }
        let data = await task.value
        lock.withLock { downloading[source.id] = nil }
        if let data { bytes.setObject(data as NSData, forKey: key, cost: data.count) }
        return data
    }

    private static func read(_ source: Source) async -> Data? {
        switch source {
        case .bundle(let path):
            guard let url = Bundle.module.url(forResource: path, withExtension: nil, subdirectory: "assets")
                ?? Bundle.module.url(forResource: "assets/" + path, withExtension: nil) else { return nil }
            return try? Data(contentsOf: url, options: .mappedIfSafe)
        case .remote(let url):
            guard let result = try? await URLSession.shared.data(from: url) else { return nil }
            let (data, response) = result
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { return nil }
            return data
        }
    }

    private func remember(_ source: Source, _ key: String) {
        lock.withLock {
            // Bounded: a long session of remote URLs must not grow the index without limit.
            if latestKey.count > 2_000 { latestKey.removeAll(keepingCapacity: true) }
            latestKey[source.id] = key
        }
    }

    // MARK: - Decoding

    /// The longest side, in pixels, that covers `points` at `scale` (rounded up to 64 px so small layout changes
    /// reuse one decode), or nil for the full picture (no box, or the box needs the full resolution anyway).
    static func maxPixel(_ source: CGImageSource, points: CGSize, scale: CGFloat) -> Int? {
        guard points.width > 0, points.height > 0, scale > 0,
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              var width = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              var height = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              width > 0, height > 0 else { return nil }
        if let orientation = (props[kCGImagePropertyOrientation] as? NSNumber)?.intValue, orientation >= 5 {
            swap(&width, &height)
        }
        let cover = max(Double(points.width) / width, Double(points.height) / height)
        let longest = max(width, height)
        let needed = (longest * cover * Double(scale)).rounded(.up)
        let bucketed = Int((needed / 64).rounded(.up)) * 64
        return bucketed >= Int(longest) ? nil : bucketed
    }

    static func decode(_ source: CGImageSource, maxPixel: Int?) -> CGImage? {
        var options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        if let maxPixel { options[kCGImageSourceThumbnailMaxPixelSize] = maxPixel }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

/// The box a picture is drawn in, bucketed so a 1 pt layout wobble does not restart its load.
struct CheinImageBox: Hashable {
    let width: Int
    let height: Int
    let scale: CGFloat

    init(_ size: CGSize, scale: CGFloat) {
        width = Int((size.width / 8).rounded(.up)) * 8
        height = Int((size.height / 8).rounded(.up)) * 8
        self.scale = scale
    }

    var points: CGSize { CGSize(width: width, height: height) }
    var isEmpty: Bool { width == 0 || height == 0 }
}

struct CheinImageLoadError: Error {}

/// PERF-1224: a drop-in for `AsyncImage` that goes through `CheinImagePipeline` (shared in-flight download,
/// decoded-image cache, downsampled to the drawn size, decoded off the main thread). Same phases, same content
/// closure, no default animation, so call sites only change the type name.
public struct CheinAsyncImage<Content: View>: View {
    private let url: URL?
    private let content: (AsyncImagePhase) -> Content

    @Environment(\.displayScale) private var displayScale
    @State private var box: CGSize = .zero
    @State private var loaded: (url: URL, image: CGImage)?
    @State private var failed: URL?

    public init(url: URL?, @ViewBuilder content: @escaping (AsyncImagePhase) -> Content) {
        self.url = url
        self.content = content
    }

    public init<I: View, P: View>(url: URL?, @ViewBuilder content: @escaping (Image) -> I,
                                  @ViewBuilder placeholder: @escaping () -> P) where Content == CheinAsyncImagePlaced<I, P> {
        self.url = url
        self.content = { phase in CheinAsyncImagePlaced(phase: phase, content: content, placeholder: placeholder) }
    }

    private var phase: AsyncImagePhase {
        guard let url else { return .empty }
        if let loaded, loaded.url == url { return .success(Image(decorative: loaded.image, scale: 1)) }
        if failed == url { return .failure(CheinImageLoadError()) }
        if let hit = CheinImagePipeline.shared.latest(.remote(url)) { return .success(Image(decorative: hit, scale: 1)) }
        return .empty
    }

    public var body: some View {
        content(phase)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { box = $0 }
            .task(id: TaskKey(url: url, box: CheinImageBox(box, scale: displayScale))) {
                guard let url else { return }
                let key = CheinImageBox(box, scale: displayScale)
                if key.isEmpty {
                    // Not laid out yet: give layout a frame to report the box before decoding at full size.
                    try? await Task.sleep(nanoseconds: 50_000_000)
                    if Task.isCancelled { return }
                }
                if let image = await CheinImagePipeline.shared.image(.remote(url), points: key.points, scale: key.scale) {
                    if !Task.isCancelled { loaded = (url, image); failed = nil }
                } else if !Task.isCancelled, loaded?.url != url {
                    failed = url
                }
            }
    }

    private struct TaskKey: Hashable {
        let url: URL?
        let box: CheinImageBox
    }
}

/// `CheinAsyncImage(url:content:placeholder:)`'s content: the image once loaded, the placeholder until then.
public struct CheinAsyncImagePlaced<I: View, P: View>: View {
    let phase: AsyncImagePhase
    let content: (Image) -> I
    let placeholder: () -> P

    public var body: some View {
        if let image = phase.image { content(image) } else { placeholder() }
    }
}
