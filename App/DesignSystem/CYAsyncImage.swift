import SwiftUI
import UIKit

/// G6-perf: remote images for player and merchant lists.
///
/// `AsyncImage` decodes at the source size on first draw, keeps no memory cache, and starts over every
/// time a lazy cell is rebuilt, so a long feed or map sheet re-downloads and re-decodes 12 MP photos on scroll.
/// This loader uses the same `URLSession.shared` (and its `URLCache`) as `AsyncImage`, so the network
/// behaviour does not change, but it downsamples off the main actor, shares one load per URL and size,
/// and keeps the display-ready bitmap in `CYDecodedImageCache`.
enum CYRemoteImagePipeline {
    /// Sharp at a full phone width at 3x (430 pt x 3 = 1290 px would be the largest; 1200 matches the feed covers).
    static let defaultMaxPixel = 1200
    /// Download ceiling before any decode. Larger bodies fail like a broken image.
    static let maximumBytes = 20 * 1024 * 1024

    enum Failure: Error { case tooLarge, undecodable, badStatus }

    @MainActor private static var flights: [String: Task<UIImage, Error>] = [:]

    static func key(_ url: URL, maxPixel: Int) -> String { CYDecodedImageCache.key(url.absoluteString, maxPixel: maxPixel) }

    static func cached(_ url: URL, maxPixel: Int) -> UIImage? {
        CYDecodedImageCache.shared.image(for: key(url, maxPixel: maxPixel))
    }

    /// One download and decode per (URL, size) even when several cells ask at once.
    @MainActor static func image(for url: URL, maxPixel: Int) async throws -> UIImage {
        let cacheKey = key(url, maxPixel: maxPixel)
        if let hit = CYDecodedImageCache.shared.image(for: cacheKey) { return hit }
        if let running = flights[cacheKey] { return try await running.value }
        let task = Task<UIImage, Error> {
            let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url))
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { throw Failure.badStatus }
            guard data.count <= maximumBytes else { throw Failure.tooLarge }
            guard let image = await CYDecodedImageCache.shared.decode(data, key: cacheKey, maxPixel: maxPixel) else {
                throw Failure.undecodable
            }
            return image
        }
        flights[cacheKey] = task
        defer { flights[cacheKey] = nil }
        return try await task.value
    }
}

/// Drop-in for `AsyncImage(url:transaction:content:)` and `AsyncImage(url:content:placeholder:)`.
/// A cached image is shown on the first frame, so cells that scroll back do not flash their placeholder.
struct CYAsyncImage<Content: View>: View {
    private let url: URL?
    private let maxPixel: Int
    private let transaction: Transaction
    private let content: (AsyncImagePhase) -> Content
    @State private var loaded: LoadedPhase?

    private struct LoadedPhase {
        let url: URL
        let phase: AsyncImagePhase
    }

    init(url: URL?, maxPixel: Int = CYRemoteImagePipeline.defaultMaxPixel, transaction: Transaction = Transaction(),
         @ViewBuilder content: @escaping (AsyncImagePhase) -> Content) {
        self.url = url
        self.maxPixel = max(1, maxPixel)
        self.transaction = transaction
        self.content = content
    }

    init<I: View, P: View>(url: URL?, maxPixel: Int = CYRemoteImagePipeline.defaultMaxPixel,
                           @ViewBuilder content: @escaping (Image) -> I,
                           @ViewBuilder placeholder: @escaping () -> P) where Content == _ConditionalContent<I, P> {
        self.init(url: url, maxPixel: maxPixel) { phase in
            if let image = phase.image { content(image) } else { placeholder() }
        }
    }

    private var currentPhase: AsyncImagePhase {
        guard let url else { return .empty }
        if let image = CYRemoteImagePipeline.cached(url, maxPixel: maxPixel) { return .success(Image(uiImage: image)) }
        if let loaded, loaded.url == url { return loaded.phase }
        return .empty
    }

    var body: some View {
        content(currentPhase)
            .task(id: url) { await load() }
    }

    @MainActor private func load() async {
        guard let url else {
            loaded = nil
            return
        }
        if CYRemoteImagePipeline.cached(url, maxPixel: maxPixel) != nil { return }
        do {
            let image = try await CYRemoteImagePipeline.image(for: url, maxPixel: maxPixel)
            guard !Task.isCancelled else { return }
            withTransaction(transaction) { loaded = LoadedPhase(url: url, phase: .success(Image(uiImage: image))) }
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            withTransaction(transaction) { loaded = LoadedPhase(url: url, phase: .failure(error)) }
        }
    }
}
