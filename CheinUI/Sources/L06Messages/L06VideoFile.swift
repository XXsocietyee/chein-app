import AVFoundation
import Foundation

/// QA-589: a video file carries where and when it was recorded and with which phone. Every video that leaves the phone
/// goes through here: the same picture and sound in a new file, without that data. The original is never sent instead.
public enum L06VideoFile {
    /// A copy in the temporary folder (the caller removes it); nil when the file could not be rewritten.
    public static func withoutMetadata(_ url: URL) async -> URL? {
        guard let bare = await pictureAndSound(AVURLAsset(url: url)),
              let export = AVAssetExportSession(asset: bare, presetName: AVAssetExportPresetPassthrough) else { return nil }
        let isMP4: Bool = ["mp4", "m4v"].contains(url.pathExtension.lowercased())
        let type: AVFileType = isMP4 ? .mp4 : .mov
        guard export.supportedFileTypes.contains(type) else { return nil }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        // The same name: the checks that follow read the extension.
        let target = folder.appendingPathComponent(url.lastPathComponent)
        do { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) } catch { return nil }
        export.outputURL = target
        export.outputFileType = type
        export.metadata = []
        export.metadataItemFilter = .forSharing()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            export.exportAsynchronously { continuation.resume() }
        }
        guard export.status == .completed, await isClean(target) else {
            remove(target)
            return nil
        }
        return target
    }

    /// Only the picture and sound tracks: a phone also records timed data tracks, and nothing of the file's own metadata
    /// comes along.
    private static func pictureAndSound(_ asset: AVURLAsset) async -> AVComposition? {
        let bare = AVMutableComposition()
        do {
            for track in try await asset.load(.tracks) where track.mediaType == .video || track.mediaType == .audio {
                // A phone with spatial sound records a second sound track that is switched off: copied, both would play.
                if track.mediaType == .audio, try await !track.load(.isEnabled) { continue }
                guard let copy = bare.addMutableTrack(withMediaType: track.mediaType, preferredTrackID: kCMPersistentTrackID_Invalid) else { return nil }
                let range: CMTimeRange = try await track.load(.timeRange)
                try copy.insertTimeRange(range, of: track, at: range.start)
                if track.mediaType == .video { copy.preferredTransform = try await track.load(.preferredTransform) }
            }
        } catch {
            return nil
        }
        return bare.tracks(withMediaType: .video).isEmpty ? nil : bare
    }

    /// Removes a copy made here, with its folder.
    public static func remove(_ copy: URL) {
        try? FileManager.default.removeItem(at: copy.deletingLastPathComponent())
    }

    /// No place, time or device in the file or one of its tracks. Unreadable counts as not clean.
    public static func isClean(_ url: URL) async -> Bool {
        let asset = AVURLAsset(url: url)
        do {
            var items: [AVMetadataItem] = []
            for format in try await asset.load(.availableMetadataFormats) {
                items += try await asset.loadMetadata(for: format)
            }
            for track in try await asset.load(.tracks) {
                // A timed metadata track can hold a place for every moment.
                if track.mediaType == .metadata { return false }
                for format in try await track.load(.availableMetadataFormats) {
                    items += try await track.loadMetadata(for: format)
                }
            }
            for item in items {
                let text: String? = try? await item.load(.stringValue)
                if personal(item, text: text) { return false }
            }
            return true
        } catch {
            return false
        }
    }

    private static func personal(_ item: AVMetadataItem, text: String?) -> Bool {
        let common: [AVMetadataKey] = [.commonKeyLocation, .commonKeyMake, .commonKeyModel, .commonKeyCreationDate,
                                       .commonKeyAuthor, .commonKeyCreator]
        if let key = item.commonKey, common.contains(key) { return true }
        // A place written under an unknown key: ISO 6709, `+31.2304+121.4737/`.
        if let text, text.range(of: "^[+-][0-9]{1,3}[.][0-9]+[+-][0-9]{1,3}[.][0-9]+", options: .regularExpression) != nil { return true }
        let name: String = item.identifier?.rawValue.lowercased() ?? ""
        return ["location", "gps", "make", "model", "creationdate", "%a9xyz", "©xyz", "loci"].contains { name.contains($0) }
    }
}
