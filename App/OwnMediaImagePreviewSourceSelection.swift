import Foundation
import ImageIO
import Observation
import UIKit

/// Optional host access; constructing it or querying a row never signs or downloads a URL.
@MainActor struct OwnMediaImagePreviewAccess {
    let sourceRevision: (OwnMediaAsset) -> UUID?
    let makeReader: (OwnMediaAsset) -> OwnMediaImagePreviewReader?
}
@MainActor @Observable final class OwnMediaImagePreviewSourceSelection {
    private final class WeakClient {
        weak var value: OwnMediaImagePreviewReader?
        init(_ value: OwnMediaImagePreviewReader) { self.value = value }
    }
    private var selected: [Int64: OwnMediaImagePreviewApproval] = [:]
    private var used: Set<UUID> = []
    private var clients: [WeakClient] = []
    @ObservationIgnored private var timers: [Int64: Task<Void, Never>] = [:]
    init() {}
    deinit { timers.values.forEach { $0.cancel() } }
    func replace(assetID: Int64, with value: OwnMediaImagePreviewApproval?) throws {
        guard assetID > 0 else { throw APIError.invalidConfiguration }
        if let value {
            guard value.assetID == assetID, !used.contains(value.revision), value.matches(value.context) else { throw APIError.invalidConfiguration }
        }
        revoke(assetID: assetID); selected[assetID] = value
        guard let value else { return }; used.insert(value.revision)
        let issuance = value.revision, deadline = value.clientDeadline, clock = ContinuousClock()
        timers[assetID] = Task { [weak self] in
            do { try await clock.sleep(until: deadline) } catch { return }
            guard !Task.isCancelled, self?.selected[assetID]?.revision == issuance else { return }
            self?.revoke(assetID: assetID)
        }
    }
    func revoke(assetID: Int64) {
        selected.removeValue(forKey: assetID)?.revoke(); timers.removeValue(forKey: assetID)?.cancel()
        clients.forEach { if $0.value?.assetID == assetID { $0.value?.retire() } }
        clients.removeAll { $0.value == nil || $0.value?.assetID == assetID }
    }
    /// Ends one issued approval, and only that one: a newer approval for the same photo stays.
    func revoke(_ value: OwnMediaImagePreviewApproval) {
        guard selected[value.assetID] === value else { value.revoke(); return }
        revoke(assetID: value.assetID)
    }
    /// Sign-out and account change.
    func revokeAll() {
        Array(selected.keys).forEach { revoke(assetID: $0) }
        clients.forEach { $0.value?.retire() }; clients.removeAll()
    }
    func approval(assetID: Int64, context: RuntimeDependencyContext) -> OwnMediaImagePreviewApproval? {
        guard let value = selected[assetID], value.matches(context) else { return nil }; return value
    }
    func register(_ reader: OwnMediaImagePreviewReader) {
        clients.removeAll { $0.value == nil }; clients.append(.init(reader))
    }
}
@MainActor extension AppCompositionRoot {
    func selectedOwnMediaImagePreviewApproval(assetID: Int64, context: RuntimeDependencyContext) -> OwnMediaImagePreviewApproval? {
        guard let reviewed, let api = reviewed.regional.apiConfiguration, reviewed.regional.market == context.market,
              api.baseURL.absoluteString.utf8.elementsEqual(context.baseURL.absoluteString.utf8),
              reviewed.storageScope.service.utf8.elementsEqual(context.session.namespace.utf8) else { return nil }
        return ownMediaImagePreviewSelection.approval(assetID: assetID, context: context)
    }

    /// Owner decision 12-26: one short approval for one photo the signed-in account's own list just returned. Only where the
    /// production gates are on and the list itself may be read; everything else stays closed.
    func issueOwnMediaImagePreview(_ asset: OwnMediaAsset, context: RuntimeDependencyContext, viewerRevision: UInt64) -> OwnMediaImagePreviewApproval? {
        guard reviewed?.productionGatesEnabled == true, reviewed?.regional.market == .china,
              ownMediaReadApproval(context)?.matches(context) == true,
              let issued = productionGateLeases.playerReads.ownMediaImagePreview(asset, context: context, viewerRevision: viewerRevision),
              (try? ownMediaImagePreviewSelection.replace(assetID: asset.id, with: issued)) != nil else { return nil }
        return issued
    }

    func noteOwnMediaListed(_ rows: [OwnMediaAsset], before cursor: Int64?, context: RuntimeDependencyContext) {
        productionGateLeases.playerReads.noteOwnMediaListed(rows, before: cursor, context: context)
    }

    func dropOwnMediaImagePreviews() {
        productionGateLeases.playerReads.forgetOwnMediaListed()
        ownMediaImagePreviewSelection.revokeAll()
    }
}

/// A small upright copy of a photo, made in memory. Nothing is written anywhere.
enum OwnMediaThumbnail {
    /// 54 pt at three pixels a point.
    static let side = 162

    static func make(_ bytes: Data) -> Data? {
        guard !bytes.isEmpty, bytes.count <= RetainedSelectedImage.maximumInputBytes,
              let source = CGImageSourceCreateWithData(bytes as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) > 0,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, width <= 30_000, height <= 30_000, width <= 100_000_000 / height else { return nil }
        // The short side fills the square: the long side may be larger, up to four times.
        let long = side * min(4, max(1, (max(width, height) + min(width, height) - 1) / min(width, height)))
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: long]
        guard let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: small).jpegData(compressionQuality: 0.8)
    }
}
