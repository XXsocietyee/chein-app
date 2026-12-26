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
    private var downloading: [String: ByteFlight] = [:]

    /// One shared read or download and how many callers still wait for it.
    private final class ByteFlight {
        let task: Task<Data?, Never>
        var waiters = 0
        init(_ task: Task<Data?, Never>) { self.task = task }
    }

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
    /// `.fit`). An unknown box decodes at most `unknownBoxPixels` on the longest side, never at full size. Concurrent calls for the same picture and size share one decode.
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
        let flight: ByteFlight = lock.withLock {
            let flight: ByteFlight
            if let running = downloading[source.id] {
                flight = running
            } else {
                flight = ByteFlight(Task.detached(priority: .userInitiated) { await Self.read(source) })
                downloading[source.id] = flight
            }
            flight.waiters += 1
            return flight
        }
        // PERF-1224 review: a view that leaves stops waiting at once; the last one to leave cancels the download.
        let data = await Self.wait(for: flight.task)
        let cancelled = Task.isCancelled
        lock.withLock {
            flight.waiters -= 1
            if downloading[source.id] === flight, data != nil || flight.waiters == 0 {
                downloading[source.id] = nil
            }
            if cancelled, data == nil, flight.waiters == 0 { flight.task.cancel() }
        }
        if let data { bytes.setObject(data as NSData, forKey: key, cost: data.count) }
        return data
    }

    /// Awaits a shared read, returning nil as soon as the caller is cancelled.
    private static func wait(for task: Task<Data?, Never>) async -> Data? {
        let gate = ResumeOnce()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Data?, Never>) in
                gate.install(continuation)
                Task { gate.resume(await task.value) }
            }
        } onCancel: {
            gate.resume(nil)
        }
    }

    /// Resumes a continuation exactly once, whichever of completion or cancellation comes first.
    private final class ResumeOnce: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<Data?, Never>?
        private var pending: Data??
        private var done = false

        func install(_ continuation: CheckedContinuation<Data?, Never>) {
            lock.lock()
            if let pending {
                done = true
                self.pending = nil
                lock.unlock()
                continuation.resume(returning: pending)
                return
            }
            self.continuation = continuation
            lock.unlock()
        }

        func resume(_ value: Data?) {
            lock.lock()
            guard !done else { lock.unlock(); return }
            guard let continuation else {
                if pending == nil { pending = .some(value) }
                lock.unlock()
                return
            }
            done = true
            self.continuation = nil
            lock.unlock()
            continuation.resume(returning: value)
        }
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

    /// The longest side decoded while a view's box is still unknown (0 x 0): about a phone screen's width at 3x,
    /// so a first layout pass never decodes a large remote picture at full size.
    static let unknownBoxPixels = 1600

    /// The longest side, in pixels, that covers `points` at `scale` (rounded up to 64 px so small layout changes
    /// reuse one decode), or nil for the full picture (the box needs the full resolution anyway). A box with one
    /// known side covers that side; an unknown box is capped at `unknownBoxPixels`.
    static func maxPixel(_ source: CGImageSource, points: CGSize, scale: CGFloat) -> Int? {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              var width = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              var height = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              width > 0, height > 0 else { return nil }
        if let orientation = (props[kCGImagePropertyOrientation] as? NSNumber)?.intValue, orientation >= 5 {
            swap(&width, &height)
        }
        let longest = max(width, height)
        guard scale > 0, points.width > 0 || points.height > 0 else {
            return Int(longest) > unknownBoxPixels ? unknownBoxPixels : nil
        }
        let cover = max(Double(max(points.width, 0)) / width, Double(max(points.height, 0)) / height)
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

/// One more try for a picture that did not load. The view's `.task` runs it, so it ends when the view leaves the screen
/// or its address changes.
enum CheinImageRetry {
    static let pause = Duration.seconds(2)

    /// Only a secure address with a host is asked again; any other is refused before it reaches a server.
    static func allows(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && !(url.host() ?? "").isEmpty
    }

    /// `load`, and once more after `wait` when the first gives nothing and `mayRetry`: two loads at most.
    /// `onFailure` runs after the first failed load, before the wait. A cancelled load is no failure.
    @MainActor static func load<Picture>(
        _ url: URL,
        mayRetry: Bool,
        wait: @MainActor () async throws -> Void = { try await Task.sleep(for: CheinImageRetry.pause) },
        onFailure: @MainActor () -> Void,
        load: @MainActor () async -> Picture?
    ) async -> Picture? {
        if let picture = await load() { return picture }
        if Task.isCancelled { return nil }
        onFailure()
        guard mayRetry, allows(url) else { return nil }
        do { try await wait() } catch { return nil }
        if Task.isCancelled { return nil }
        return await load()
    }
}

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
    /// The address whose one retry is used up, also when a new size restarts the load during the wait.
    @State private var retried: URL?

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
                    // Not laid out yet: give layout a frame to report the box. If it stays unknown, the pipeline
                    // decodes with the known side, or at most `unknownBoxPixels`, never at full size.
                    try? await Task.sleep(nanoseconds: 50_000_000)
                    if Task.isCancelled { return }
                }
                let isNew = loaded?.url != url
                let image = await CheinImageRetry.load(url, mayRetry: isNew && retried != url, onFailure: {
                    guard isNew else { return }
                    failed = url
                    retried = url
                }, load: {
                    await CheinImagePipeline.shared.image(.remote(url), points: key.points, scale: key.scale)
                })
                if let image, !Task.isCancelled { loaded = (url, image); failed = nil }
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
