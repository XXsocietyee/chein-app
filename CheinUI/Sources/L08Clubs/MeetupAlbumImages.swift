import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import CheinDesign
import CheinAssets
#if canImport(UIKit)
import UIKit
#endif

// MARK: - meetup-album pictures: downsampled loading, a small cache, and the clean export used before upload
//
// No shared image cache is reachable from CheinUI (`App/DesignSystem/CYDecodedImageCache.swift` lives in the app
// target), so the page keeps its own: every picture is decoded straight to the size it is drawn at with ImageIO
// (never the full photo for a grid tile), kept in an NSCache, and loaded per tile with `.task(id:)`, which cancels
// when the tile scrolls away. A grid of 200 photos decodes about 9 tiles a screen at ~400 px each.

enum MeetupAlbumExport {
    /// The longest side of an uploaded photo.
    static let uploadPixels = 2560

    /// Re-encodes a photo the author picked as a fresh JPEG: orientation applied, at most `maxPixel` on the long side,
    /// and no metadata copied from the original, so no GPS, no EXIF, no maker notes leave the phone.
    static func cleanJPEG(_ data: Data, maxPixel: Int = uploadPixels, quality: Double = 0.88) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = MeetupAlbumImages.downsample(source, maxPixel: maxPixel) else { return nil }
        let out = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(out as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        // Only the compression option: the image is a bare bitmap, nothing from the source's property dictionaries.
        let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return out as Data
    }

    /// Width and height in pixels.
    static func pixelSize(_ data: Data) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = properties[kCGImagePropertyPixelWidth] as? Int,
              let h = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return (w, h)
    }

    /// Deletes one staged copy (after its upload, whatever the result).
    static func discard(_ file: URL) {
        // Only files directly inside the staging folder (a sibling like `meetup-album-x.jpg` shares the prefix).
        guard file.standardizedFileURL.deletingLastPathComponent().path == stagingFolder.standardizedFileURL.path else { return }
        try? FileManager.default.removeItem(at: file)
    }

    /// Deletes every staged copy (sheet closed, or the last upload is done).
    static func clearStaged() {
        try? FileManager.default.removeItem(at: stagingFolder)
    }

    /// True when the image data carries a GPS dictionary.
    static func hasLocation(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return false }
        return properties[kCGImagePropertyGPSDictionary] != nil
    }

    /// When the photo was taken (EXIF DateTimeOriginal), read on the phone before the metadata is dropped.
    static func takenAt(_ data: Data) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let raw = exif[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return f.date(from: raw)
    }

    /// Where staged copies live: the app's temporary folder, emptied after each upload and when the sheet closes.
    static var stagingFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("meetup-album", isDirectory: true)
    }

    /// Writes the cleaned JPEG to a private temporary file for the upload task. Nothing goes to Photos.
    static func stage(_ jpeg: Data, id: String) throws -> URL {
        let dir = stagingFolder
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safe = id.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: "#", with: "-")
        let url = dir.appendingPathComponent("\(safe).jpg")
        try jpeg.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }
}

enum MeetupAlbumImages {
    private final class Box: @unchecked Sendable {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    nonisolated(unsafe) private static let cache: NSCache<NSString, Box> = {
        let cache = NSCache<NSString, Box>()
        cache.totalCostLimit = 96 * 1024 * 1024
        return cache
    }()

    static func downsample(_ source: CGImageSource, maxPixel: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, maxPixel)
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static func key(_ picture: MeetupAlbumPicture, _ pixels: Int) -> NSString {
        // Bucket sizes so nearby tile sizes share one decode.
        let bucket = max(64, Int((Double(pixels) / 128).rounded(.up)) * 128)
        switch picture {
        case .remote(let url): return "r|\(url.absoluteString)|\(bucket)" as NSString
        case .asset(let path): return "a|\(path)|\(bucket)" as NSString
        case .file(let url): return "f|\(url.path)|\(bucket)" as NSString
        }
    }

    static func cached(_ picture: MeetupAlbumPicture, pixels: Int) -> CGImage? {
        cache.object(forKey: key(picture, pixels))?.image
    }

    /// The picture decoded to at most `pixels` on its long side.
    static func load(_ picture: MeetupAlbumPicture, pixels: Int) async -> CGImage? {
        let k = key(picture, pixels)
        if let hit = cache.object(forKey: k) { return hit.image }
        let image: CGImage?
        switch picture {
        case .remote(let url):
            guard let (data, _) = try? await URLSession.shared.data(from: url), !Task.isCancelled else { return nil }
            image = await decode(data, pixels: pixels)
        case .file(let url):
            image = await Task.detached(priority: .userInitiated) { () -> CGImage? in
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
                return MeetupAlbumImages.downsample(source, maxPixel: pixels)
            }.value
        case .asset(let path):
            image = await assetImage(path, pixels: pixels)
        }
        if let image { cache.setObject(Box(image), forKey: k, cost: image.bytesPerRow * image.height) }
        return image
    }

    /// The full-quality bytes, for 存到手机.
    static func data(_ picture: MeetupAlbumPicture) async -> Data? {
        switch picture {
        case .remote(let url): return try? await URLSession.shared.data(from: url).0
        case .file(let url): return try? Data(contentsOf: url)
        case .asset(let path):
            #if canImport(UIKit)
            return await MainActor.run { CheinAssets.uiImage(path)?.jpegData(compressionQuality: 0.92) }
            #else
            return nil
            #endif
        }
    }

    private static func decode(_ data: Data, pixels: Int) async -> CGImage? {
        await Task.detached(priority: .userInitiated) { () -> CGImage? in
            guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
            return MeetupAlbumImages.downsample(source, maxPixel: pixels)
        }.value
    }

    /// Bundled prototype pictures (DEBUG sample only).
    @MainActor private static func assetImage(_ path: String, pixels: Int) async -> CGImage? {
        #if canImport(UIKit)
        return CheinAssets.uiImage(path)?.cgImage
        #else
        return nil
        #endif
    }
}

/// A picture that fills its frame, decoded at the size it is drawn at. Decorative: the caller labels the tile.
struct MeetupAlbumImage: View {
    let picture: MeetupAlbumPicture?
    /// The longest side the picture is drawn at, in points.
    var points: CGFloat
    var mode: ContentMode = .fill
    /// Hidden from VoiceOver unless the caller makes the picture itself the element.
    var decorative = true

    @Environment(\.displayScale) private var scale
    @State private var image: CGImage?

    private var pixels: Int { Int((points * max(scale, 1)).rounded(.up)) }

    var body: some View {
        Color.clear
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .aspectRatio(contentMode: mode)
                        .transition(.opacity)
                } else if mode == .fill {
                    CheinPaper.card
                } else {
                    ProgressView()
                }
            }
            .clipped()
            .accessibilityHidden(decorative)
            .task(id: picture) {
                guard let picture else { image = nil; return }
                if let hit = MeetupAlbumImages.cached(picture, pixels: pixels) { image = hit; return }
                let loaded = await MeetupAlbumImages.load(picture, pixels: pixels)
                if !Task.isCancelled { image = loaded }
            }
    }
}
