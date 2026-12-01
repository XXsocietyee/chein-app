import XCTest
import UIKit
@testable import Questify

/// G6-perf: list artwork is downsampled once, off the main actor, and read back without decoding again.
/// Local bytes only. No URL session.
final class CYDecodedImageCacheTests: XCTestCase {
    private func jpeg(width: Int, height: Int) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            UIColor.systemOrange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height / 2))
        }
        return try XCTUnwrap(image.jpegData(compressionQuality: 0.8))
    }

    func testDownsampleCapsTheLongestSideAndKeepsAspectRatio() throws {
        let data = try jpeg(width: 4000, height: 3000)
        let image = try XCTUnwrap(CYImageDownsampler.downsample(data, maxPixel: 1200))
        let cg = try XCTUnwrap(image.cgImage)
        XCTAssertEqual(max(cg.width, cg.height), 1200)
        XCTAssertEqual(Double(cg.width) / Double(cg.height), 4.0 / 3.0, accuracy: 0.01)
        // Decoded footprint: 4000x3000 RGBA is about 46 MiB; the 1200 px thumbnail stays under 6 MiB.
        XCTAssertLessThan(CYDecodedImageCache.cost(of: image), 6 * 1024 * 1024)
    }

    func testDownsampleNeverUpscalesASmallImage() throws {
        let data = try jpeg(width: 300, height: 200)
        let image = try XCTUnwrap(CYImageDownsampler.downsample(data, maxPixel: 1200))
        XCTAssertEqual(image.cgImage?.width, 300)
        XCTAssertEqual(image.cgImage?.height, 200)
    }

    func testUnreadableBytesReturnNil() {
        XCTAssertNil(CYImageDownsampler.downsample(Data(), maxPixel: 100))
        XCTAssertNil(CYImageDownsampler.downsample(Data("not an image".utf8), maxPixel: 100))
    }

    func testPixelSizeReadsTheHeaderOnly() throws {
        let data = try jpeg(width: 640, height: 480)
        XCTAssertEqual(CYImageDownsampler.pixelSize(of: data), CGSize(width: 640, height: 480))
    }

    func testDecodeCachesTheBitmapAndASecondReadIsSynchronous() async throws {
        let cache = CYDecodedImageCache(costLimit: 64 * 1024 * 1024)
        let data = try jpeg(width: 2000, height: 1000)
        let key = CYDecodedImageCache.key("https://cdn.example.invalid/a.jpg", maxPixel: 600)
        XCTAssertNil(cache.image(for: key))
        let first = await cache.decode(data, key: key, maxPixel: 600)
        let decoded = try XCTUnwrap(first)
        XCTAssertEqual(decoded.cgImage?.width, 600)
        XCTAssertTrue(cache.image(for: key) === decoded)
    }

    func testSizesAreSeparateEntries() {
        XCTAssertNotEqual(CYDecodedImageCache.key("https://x.invalid/a.jpg", maxPixel: 168),
                          CYDecodedImageCache.key("https://x.invalid/a.jpg", maxPixel: 1200))
    }

    func testCachedRoleSizesCoverAPhoneWidthAtThreeX() {
        XCTAssertGreaterThanOrEqual(CYCachedAsyncImageRole.shelf.maximumPixel, 280 * 3)
        XCTAssertGreaterThanOrEqual(CYCachedAsyncImageRole.cover.maximumPixel, 430 * 3)
    }

    /// Recorded in docs/parity-g6/perf.md. Baseline: one 4000x3000 JPEG downsampled to 1200 px.
    func testDownsamplePerformance() throws {
        let data = try jpeg(width: 4000, height: 3000)
        measure(metrics: [XCTClockMetric(), XCTMemoryMetric()]) {
            _ = CYImageDownsampler.downsample(data, maxPixel: 1200)
        }
    }
}

/// G6-perf: `CYAsyncImage` replaces `AsyncImage` in lists. Uses a local file URL, never the network.
@MainActor
final class CYRemoteImagePipelineTests: XCTestCase {
    private func temporaryJPEG(width: Int, height: Int) throws -> URL {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            UIColor.systemIndigo.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("g6-perf-\(UUID().uuidString).jpg")
        try XCTUnwrap(image.jpegData(compressionQuality: 0.8)).write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testLoadDownsamplesAndCachesSoTheNextCellReadsItSynchronously() async throws {
        let url = try temporaryJPEG(width: 3000, height: 2000)
        XCTAssertNil(CYRemoteImagePipeline.cached(url, maxPixel: 300))
        let image = try await CYRemoteImagePipeline.image(for: url, maxPixel: 300)
        XCTAssertEqual(image.cgImage?.width, 300)
        XCTAssertTrue(CYRemoteImagePipeline.cached(url, maxPixel: 300) === image)
    }

    func testConcurrentRequestsForOneImageShareTheResult() async throws {
        let url = try temporaryJPEG(width: 1600, height: 900)
        async let first = CYRemoteImagePipeline.image(for: url, maxPixel: 400)
        async let second = CYRemoteImagePipeline.image(for: url, maxPixel: 400)
        let (a, b) = try await (first, second)
        XCTAssertTrue(a === b)
    }

    func testUndecodableBodyFails() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("g6-perf-\(UUID().uuidString).jpg")
        try Data("not an image".utf8).write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        do {
            _ = try await CYRemoteImagePipeline.image(for: url, maxPixel: 300)
            XCTFail("expected a failure")
        } catch {}
    }
}
