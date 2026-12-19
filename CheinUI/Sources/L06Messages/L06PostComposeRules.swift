import Foundation
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Square 广场帖文 composer rules, matching the mini-program `cy-post-compose` and the
/// native workspace create path (`SquareWorkspaceDraft.validate(publishing:)`).
enum L06PostComposeRules {
    /// Mini-program default when the signed-in player has no nickname (`app.getNickname()`).
    static let fallbackName = "城瘾玩家"
    /// Prototype sample identity. Live compose must never show this.
    static let sampleName = "探索者"
    /// Workspace publishing body limit (community / legacy create).
    static let maxBody = 5000
    /// Square posts: at most 6 pictures (`MAX_PICS` in cy-post-compose).
    static let maxPhotos = 6
    /// `SquareWorkspaceService.maximumUploadImageBytes`.
    static let maxPhotoBytes = 10 * 1024 * 1024

    /// Signed-in composer name: nickname, else the mini-program default. Never the sample 探索者.
    static func identityName(liveRegistered: Bool, signedIn: Bool, viewerName: String?, accountName: String?, preview: Bool) -> String? {
        if liveRegistered {
            guard signedIn else { return nil }
            let live = trimmed(viewerName)
            if !live.isEmpty { return live }
            let account = trimmed(accountName)
            if !account.isEmpty { return account }
            return fallbackName
        }
        let account = trimmed(accountName)
        if !account.isEmpty { return account }
        return preview ? sampleName : fallbackName
    }

    static func isDirty(text: String, photoCount: Int) -> Bool {
        !trimmed(text).isEmpty || photoCount > 0
    }

    /// Square posts need a body. Pictures alone are not enough (workspace validate publishing).
    static func canSubmit(text: String, photoCount: Int, editing: Bool) -> Bool {
        let body = trimmed(text)
        guard (1...maxBody).contains(body.count) else { return false }
        if editing { return photoCount == 0 }
        return photoCount <= maxPhotos
    }

    enum CancelDecision: Equatable {
        case close
        case confirmDiscard
    }

    static func cancelDecision(dirty: Bool) -> CancelDecision {
        dirty ? .confirmDiscard : .close
    }

    static func remainingPhotoSlots(current: Int) -> Int {
        max(0, maxPhotos - current)
    }

    static func trimmed(_ value: String?) -> String {
        (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// JPEG / PNG stay as-is; other library formats (HEIC) become JPEG for `uploadOSS`.
    static func uploadImage(from data: Data) -> L06PostComposeImage? {
        guard !data.isEmpty else { return nil }
        if data.starts(with: [0xFF, 0xD8, 0xFF]) {
            return sized(data, mime: "image/jpeg")
        }
        if data.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) {
            return sized(data, mime: "image/png")
        }
        guard let jpeg = jpegData(from: data) else { return nil }
        return sized(jpeg, mime: "image/jpeg")
    }

    private static func sized(_ data: Data, mime: String) -> L06PostComposeImage? {
        guard data.count <= maxPhotoBytes else { return nil }
        return L06PostComposeImage(data: data, mimeType: mime)
    }

    private static func jpegData(from data: Data) -> Data? {
        #if canImport(UIKit)
        guard let image = UIImage(data: data) else { return nil }
        return image.jpegData(compressionQuality: 0.86)
        #elseif canImport(AppKit)
        guard let image = NSImage(data: data),
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.86])
        #else
        return nil
        #endif
    }
}
