import SwiftUI
import Observation
import UIKit
import UniformTypeIdentifiers

struct SquarePostLocalMediaImageUpload {
    let reference: SquarePostLocalMediaReference
    let scope: SquarePostLocalMediaScope
    let bytes: Data
    let mimeType: String
}

enum SquarePostLocalMediaPresentationState: Equatable {
    case empty, choosing, loading, imagePreview, videoUnavailable, cancelled, failed, expired
}

/// A single pending local attachment beside the existing uploaded-media list.
/// The registry owns bounded immutable Data and decoded thumbnail pixels. URLs,
/// provider filenames and asset identifiers are never retained or persisted.
@MainActor @Observable final class SquarePostLocalMediaPresentation {
    private(set) var state: SquarePostLocalMediaPresentationState = .empty
    private(set) var pickerRequest: SquarePostLocalMediaPickerRequest?
    private(set) var previewRequest: UUID?
    private(set) var scope: SquarePostLocalMediaScope?
    private(set) var selectedKind: SquarePostLocalMediaKind?
    private(set) var unresolvedSelection = false
    private(set) var discardedCallbacks = 0
    private var selection: SquarePostLocalMediaSelection?
    private var image: SquarePostLocalMediaImagePreview?
    private(set) var loadTask: Task<Void, Never>?
    private var activeInspection: SquarePostLocalMediaInspectionToken?
    typealias ImageLoader = @MainActor (NSItemProvider, UTType, Int, SquarePostLocalMediaByteInspection) async throws -> SquarePostLocalMediaImagePreview
    private let imageLoader: ImageLoader
    init(imageLoader: @escaping ImageLoader = { provider, type, limit, inspection in
        try await SquarePostLocalMediaInspector.loadImage(provider: provider, type: type, maximumBytes: limit, inspection: inspection)
    }) { self.imageLoader = imageLoader }
    var thumbnail: UIImage? { image?.thumbnail }
    var hasSelection: Bool { selectedKind != nil || unresolvedSelection }
    var snapshot: SquarePostLocalMediaSnapshot? { selection?.snapshot }
    var imageUpload: SquarePostLocalMediaImageUpload? {
        guard state == .imagePreview, let image, let scope,
              let item = selection?.items.first,
              case .bytesBoundMetadata(let evidence) = item.phase,
              evidence == image.evidence else { return nil }
        return .init(reference: evidence.token.reference, scope: scope, bytes: image.bytes,
                     mimeType: evidence.description.mimeType)
    }
    func bind(scope: SquarePostLocalMediaScope) {
        guard self.scope != scope else { return }
        invalidate(); self.scope = scope
        // No invented total/video policy. Core still provides reference/attempt fencing
        // and actual byte evidence; the existing image upload gate remains separate.
        selection = SquarePostLocalMediaSelection(scope: scope)
        state = .empty
    }
    func beginPicker(scope: SquarePostLocalMediaScope) {
        bind(scope: scope); closePreview()
        if state == .loading { cancelInspection() }
        pickerRequest = .init(id: UUID(), scope: scope)
        if !hasSelection { state = .choosing }
    }
    func cancelPicker() {
        guard pickerRequest != nil else { return }
        pickerRequest = nil
        if state == .choosing { state = .cancelled }
        // A dismissed reselection keeps the previously selected image intact.
    }
    @discardableResult func accept(provider: NSItemProvider?, request: SquarePostLocalMediaPickerRequest,
                                    maximumImageBytes: Int, scopeIsCurrent: @escaping () -> Bool) -> Bool {
        guard pickerRequest == request, scope == request.scope else { discardedCallbacks += 1; return false }
        guard scopeIsCurrent() else { invalidate(); return false }
        guard let provider else { cancelPicker(); return true }
        // A movie may also advertise a still-image representation. Never downgrade
        // that selection to its JPEG poster to bypass the missing video contract.
        let isVideo = provider.hasItemConformingToTypeIdentifier(UTType.movie.identifier)
        let imageType = isVideo ? nil : SquarePostLocalMediaInspector.imageType(in: provider)
        guard imageType != nil || isVideo else {
            pickerRequest = nil; remove(); unresolvedSelection = true; state = .failed; return false
        }
        guard let inspection = beginSelection(kind: isVideo ? .video : .image, request: request) else {
            return isVideo && state == .videoUnavailable
        }
        guard let imageType else { return false }
        let imageLoader = imageLoader
        loadTask = Task { [weak self] in
            do {
                let result = try await imageLoader(provider, imageType, maximumImageBytes, inspection)
                guard let self else { return }
                guard self.activeInspection == inspection.token else { self.discardedCallbacks += 1; return }
                guard scopeIsCurrent() else { self.invalidate(); return }
                guard !Task.isCancelled else { return }
                _ = self.complete(result)
            } catch {
                guard let self else { return }
                guard self.activeInspection == inspection.token else { self.discardedCallbacks += 1; return }
                guard scopeIsCurrent() else { self.invalidate(); return }
                self.fail(inspection.token, cancelled: error is CancellationError)
            }
        }
        return true
    }
    /// Internal seam also used by synthetic unit tests. Video never starts a byte read:
    /// neither the existing image rules nor metadata enum supplies a video policy.
    func beginSelection(kind: SquarePostLocalMediaKind, request: SquarePostLocalMediaPickerRequest) -> SquarePostLocalMediaByteInspection? {
        guard pickerRequest == request, scope == request.scope, let selection else {
            discardedCallbacks += 1; return nil
        }
        pickerRequest = nil; remove()
        selectedKind = kind
        do {
            let id = try selection.append(reference: .init(), kind: kind)
            if kind == .video { state = .videoUnavailable; return nil }
            let inspection = try selection.beginInspection(id)
            activeInspection = inspection.token; state = .loading
            return inspection
        } catch { state = .failed; return nil }
    }
    @discardableResult func complete(_ result: SquarePostLocalMediaImagePreview) -> Bool {
        guard result.evidence.token == activeInspection,
              scope == result.evidence.token.scope, selection?.complete(result.evidence) == true else {
            discardedCallbacks += 1; return false
        }
        image = result; activeInspection = nil; loadTask = nil; state = .imagePreview
        return true
    }
    func fail(_ token: SquarePostLocalMediaInspectionToken, cancelled: Bool = false) {
        guard token == activeInspection else { discardedCallbacks += 1; return }
        if cancelled { _ = selection?.cancelInspection(token) }
        else { _ = selection?.fail(token) }
        activeInspection = nil; loadTask = nil; image = nil; previewRequest = nil
        state = cancelled ? .cancelled : .failed
    }
    func cancelInspection() {
        loadTask?.cancel(); loadTask = nil
        if let activeInspection { _ = selection?.cancelInspection(activeInspection) }
        activeInspection = nil; image = nil; previewRequest = nil; state = .cancelled
    }
    func remove() {
        pickerRequest = nil
        loadTask?.cancel(); loadTask = nil; activeInspection = nil
        _ = selection?.clear(); image = nil; previewRequest = nil; selectedKind = nil; unresolvedSelection = false; state = .empty
    }
    func isCurrentUpload(_ upload: SquarePostLocalMediaImageUpload) -> Bool {
        imageUpload?.reference == upload.reference && scope == upload.scope
    }
    /// Called only after the existing coordinator returned an acknowledgment and
    /// the host rechecked its current account/draft/lane. Applying and consuming
    /// are one main-actor step, so a retired selection or duplicate ACK cannot append.
    @discardableResult func applyUploadAcknowledgment(_ upload: SquarePostLocalMediaImageUpload, apply: () -> Void) -> Bool {
        guard isCurrentUpload(upload) else { return false }
        apply(); clearUploaded(upload); return true
    }
    func clearUploaded(_ upload: SquarePostLocalMediaImageUpload) {
        guard imageUpload?.reference == upload.reference, scope == upload.scope else { return }
        remove()
    }
    func openPreview() { if imageUpload != nil { previewRequest = UUID() } }
    func closePreview() { previewRequest = nil }
    func previewIsCurrent(_ id: UUID) -> Bool { previewRequest == id && imageUpload != nil }
    func invalidate() {
        pickerRequest = nil; remove(); _ = selection?.invalidate()
        selection = nil; scope = nil; state = .expired
    }
}

/// Inline thumbnail then attachment tools, following the Mini composer hierarchy.
/// The enlarged sheet always reads current model pixels; it never retains an old UIImage.
@MainActor struct SquarePostLocalMediaPreview: View {
    let model: SquarePostLocalMediaPresentation
    @Environment(\.locale) private var locale
    private func t(_ key: String.LocalizationValue) -> String { appLocalized(key, locale: locale) }
    /// The result line appears without focus moving, so VoiceOver hears it once.
    private func announcement(for state: SquarePostLocalMediaPresentationState) -> String? {
        switch state {
        case .imagePreview: return t("square.localMedia.ready")
        case .videoUnavailable: return t("square.localMedia.videoUnavailable")
        case .failed: return t("square.localMedia.failedShort")
        case .expired: return t("square.localMedia.expired")
        default: return nil
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s2) {
            if let thumbnail = model.thumbnail {
                Button { model.openPreview() } label: {
                    Image(uiImage: thumbnail).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: 160)
                }
                .accessibilityLabel(t("square.localMedia.preview"))
                .accessibilityIdentifier("squarePostLocalMedia.preview")
            }
            switch model.state {
            case .loading:
                ProgressView(t("square.localMedia.reading"))
                Button(t("square.localMedia.cancelReading")) { model.cancelInspection() }
                    .buttonStyle(.cy(.secondary, .m, fullWidth: false))
                    .accessibilityIdentifier("squarePostLocalMedia.cancel")
            case .videoUnavailable:
                Label(t("square.localMedia.videoUnavailable"), systemImage: "video.slash").font(.headline)
                Text(t("square.localMedia.videoUnavailable.detail"))
                    .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("squarePostLocalMedia.videoUnavailable")
            case .imagePreview:
                Text(t("square.localMedia.notUploaded"))
                    .font(.caption).foregroundStyle(.secondary)
            case .cancelled: Text(t("square.localMedia.cancelled")).font(.subheadline).foregroundStyle(.secondary)
            case .failed: Text(t("square.localMedia.failed")).font(.subheadline).foregroundStyle(CYColor.dangerText)
            case .expired: Text(t("square.localMedia.expired")).font(.subheadline).foregroundStyle(CYColor.warningText)
            case .empty, .choosing: EmptyView()
            }
            if model.hasSelection {
                Text(t("square.localMedia.pendingBoundary"))
                    .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("squarePostLocalMedia.pendingBoundary")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("squarePostLocalMedia.state")
        .onChange(of: model.state) { _, next in
            if let message = announcement(for: next) { AccessibilityNotification.Announcement(message).post() }
        }
        .cySheet(isPresented: Binding(get: { model.previewRequest != nil }, set: { if !$0 { model.closePreview() } })) { Group {
            if let request = model.previewRequest {
                NavigationStack {
                    Group {
                        if model.previewIsCurrent(request), let thumbnail = model.thumbnail {
                            Image(uiImage: thumbnail).resizable().scaledToFit()
                                .accessibilityLabel(t("square.localMedia.thumbnail"))
                        } else { Text(t("square.localMedia.previewExpired")) }
                    }.padding().toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(t("square.localMedia.close")) { model.closePreview() }
                        }
                    }
                }
            }
        }.cySheet() }
    }
}

@MainActor struct SquarePostLocalMediaPickerLabel: View {
    @Environment(\.locale) private var locale
    var body: some View {
        Label(appLocalized("square.localMedia.choose", locale: locale), systemImage: "photo.on.rectangle")
    }
}
