import Foundation
import ImageIO
import UniformTypeIdentifiers

/// QA-589: a picked photo carries where and when it was taken and with which phone. Every picture that leaves the
/// phone as a file goes through here: it is drawn new from its pixels, and nothing of the original's metadata is copied.
/// A picture that cannot be read is nil, so the original is never sent instead.
public enum L06PictureFile {
    /// The longest side of a sent picture.
    public static let maxPixel = 2560

    /// The picture drawn new, upright: PNG when a PNG has transparency, else JPEG.
    public static func redrawn(_ data: Data, quality: Double = 0.88) -> (data: Data, mimeType: String)? {
        guard !data.isEmpty,
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) > 0 else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let isPNG: Bool = (CGImageSourceGetType(source) as String?) == UTType.png.identifier
        let keepsPNG: Bool = isPNG && hasAlpha(image)
        let type: UTType = keepsPNG ? .png : .jpeg
        let out = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(out as CFMutableData, type.identifier as CFString, 1, nil) else { return nil }
        // Only the compression option: the image is a bare bitmap, nothing from the source's property dictionaries.
        let writing: [CFString: Any] = keepsPNG ? [:] : [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, image, writing as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return (out as Data, keepsPNG ? "image/png" : "image/jpeg")
    }

    /// The last check before a request: a file without personal metadata as it is, any other one drawn new, and nil
    /// for one that cannot be read. Also covers drafts that an earlier version saved with the original file.
    public static func safeToSend(_ data: Data, mimeType: String) -> (data: Data, mimeType: String)? {
        guard let personal = carriesPersonalData(data) else { return nil }
        guard personal else { return (data, mimeType) }
        return redrawn(data)
    }

    /// Place, time, device or author data in any of the file's pictures; nil when it is no readable picture.
    public static func carriesPersonalData(_ data: Data) -> Bool? {
        guard !data.isEmpty,
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) > 0,
              CGImageSourceCopyPropertiesAtIndex(source, 0, nil) != nil else { return nil }
        // An XMP packet can hold a place or an author that the property groups below do not list.
        if data.range(of: Data("<x:xmpmeta".utf8)) != nil || data.range(of: Data("http://ns.adobe.com/".utf8)) != nil { return true }
        for index in 0..<CGImageSourceGetCount(source) {
            guard let read = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] else { return true }
            for (key, value) in read {
                guard let group = value as? [CFString: Any] else { continue }
                // Only groups and keys that describe the pixels are known to be harmless; everything else counts.
                guard let harmless = harmlessKeys[key] else { return true }
                if group.keys.contains(where: { !harmless.contains($0) }) { return true }
            }
        }
        return false
    }

    private static let harmlessKeys: [CFString: Set<CFString>] = [
        kCGImagePropertyJFIFDictionary: [
            kCGImagePropertyJFIFVersion, kCGImagePropertyJFIFXDensity, kCGImagePropertyJFIFYDensity,
            kCGImagePropertyJFIFDensityUnit, kCGImagePropertyJFIFIsProgressive,
        ],
        kCGImagePropertyExifDictionary: [
            kCGImagePropertyExifPixelXDimension, kCGImagePropertyExifPixelYDimension, kCGImagePropertyExifColorSpace,
            kCGImagePropertyExifVersion, kCGImagePropertyExifFlashPixVersion, kCGImagePropertyExifComponentsConfiguration,
            kCGImagePropertyExifSceneCaptureType,
        ],
        kCGImagePropertyTIFFDictionary: [
            kCGImagePropertyTIFFOrientation, kCGImagePropertyTIFFXResolution, kCGImagePropertyTIFFYResolution,
            kCGImagePropertyTIFFResolutionUnit, kCGImagePropertyTIFFPhotometricInterpretation, kCGImagePropertyTIFFCompression,
        ],
        kCGImagePropertyPNGDictionary: [
            kCGImagePropertyPNGGamma, kCGImagePropertyPNGInterlaceType, kCGImagePropertyPNGsRGBIntent,
            kCGImagePropertyPNGChromaticities, kCGImagePropertyPNGXPixelsPerMeter, kCGImagePropertyPNGYPixelsPerMeter,
            kCGImagePropertyPNGPixelsAspectRatio,
        ],
    ]

    private static func hasAlpha(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return false
        default: return true
        }
    }
}
