import AVFoundation
import CryptoKit
import Foundation

/// Closed catalog of original assets made for the app. The scope of the source
/// label is bundled use only. A release may bind these exact records, never a URL,
/// executable payload, replacement file, license grant or user-provided caption.
enum StudioFieldAsset: String, CaseIterable, Sendable {
    case dial, tape

    struct Metadata: Codable, Equatable, Sendable {
        let id: String
        let sha256: String
        let size: Int
        let durationMs: Int
        let language: String
        let source: String
        let mediaType: String
        let accessibility: String
    }

    var metadata: Metadata {
        switch self {
        case .dial:
            // Original three-dial game. No third-party script, font or network load.
            Metadata(id: rawValue,
                     sha256: "8d206ac4da196fc1f33df1b0421a2b19270cf10d158441c47f2864d83cb82c03",
                     size: 1983, durationMs: 0, language: "zh-Hans",
                     source: "chein-original-bundled-v1", mediaType: "text/html",
                     accessibility: "三盘最初分别向上、右下、左下。每次转动当前盘和它的右邻盘，让三盘都朝上。")
        case .tape:
            // Locally generated geometry, no soundtrack, speech or external footage.
            Metadata(id: rawValue,
                     sha256: "a73cc13c355b8d8b52ed8da52d8264a8a306723df94bd9d9514a25cd4794ecd8",
                     size: 15543, durationMs: 5000, language: "zxx",
                     source: "chein-original-bundled-v1", mediaType: "video/mp4",
                     accessibility: "逐帧记录里，三道纹的牌暗下后，只有一道纹的牌亮了。它熄灭后，两道纹的牌才亮。")
        }
    }

    var path: String {
        switch self {
        case .dial: "StudioField/Dial/index.html"
        case .tape: "StudioField/timeline.mp4"
        }
    }

    static func catalog(for fields: Set<String>) -> [Metadata] {
        allCases.filter { fields.contains($0.rawValue) }.map(\.metadata)
    }

    /// Pass the expected interaction keys, never the IDs supplied in the catalog.
    static func validate(_ metadata: [Metadata], fields: Set<String>) -> Bool {
        metadata == catalog(for: fields)
    }

    /// For a verified theme.json. Compare losslessly so duplicate keys, unexpected
    /// URL fields, boolean sizes or unknown assets cannot be discarded by Codable.
    static func validate(theme: Data, fields: Set<String>) -> Bool {
        guard let text = String(data: theme, encoding: .utf8),
              case .object(let root) = try? ContentDraftJSON.parse(text),
              let supplied = root[Data("fieldAssets".utf8)],
              let expected = try? JSONEncoder().encode(catalog(for: fields)),
              let canonical = try? ContentDraftJSON.parse(String(decoding: expected, as: UTF8.self))
        else { return false }
        return canonical == supplied
    }

    /// Preflight the one selected file before reading or instantiating a player.
    func verifiedURL(in root: URL? = Bundle.main.resourceURL) -> URL? {
        guard let root, root.isFileURL else { return nil }
        let file = root.resolvingSymlinksInPath().appendingPathComponent(path, isDirectory: false)
        let record = metadata
        guard file.resolvingSymlinksInPath().path == file.path,
              let values = try? file.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
              values.isRegularFile == true, values.fileSize == record.size,
              let bytes = try? Data(contentsOf: file), bytes.count == record.size,
              SHA256.hash(data: bytes).map({ String(format: "%02x", $0) }).joined() == record.sha256
        else { return nil }
        if self == .dial, String(data: bytes, encoding: .utf8) == nil { return nil }
        return file
    }

    func load(in root: URL? = Bundle.main.resourceURL) async -> URL? {
        let file = await Task.detached(priority: .utility) { verifiedURL(in: root) }.value
        guard !Task.isCancelled, let file else { return nil }
        guard self == .tape else { return file }
        do {
            let asset = AVURLAsset(url: file, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
            let (duration, playable, tracks) = try await asset.load(.duration, .isPlayable, .tracks)
            guard playable, tracks.count == 1, let track = tracks.first, track.mediaType == .video,
                  duration.seconds.isFinite, (duration.seconds * 1000).rounded() == Double(metadata.durationMs),
                  !Task.isCancelled else { return nil }
            let frame = try await AVAssetImageGenerator(asset: asset).image(at: .zero).image
            guard frame.width == 640, frame.height == 360, !Task.isCancelled else { return nil }
            return file
        } catch {
            return nil
        }
    }
}
