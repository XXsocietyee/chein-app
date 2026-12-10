import Photos
import SwiftUI
import UIKit

/// MP `pages/club/components/club-game-code-sheet/index.js` `saveToAlbum` fail split.
enum ClubGroupCodeAlbumOutcome: Equatable {
    case saved, missingImage, denied, writeFailed, cancelled
}

enum ClubGroupCodeAlbumSave {
    static func classify(message: String) -> ClubGroupCodeAlbumOutcome {
        let text = message.lowercased()
        if text.contains("auth deny") || text.contains("authorize") || text.contains("denied") { return .denied }
        if text.contains("cancel") { return .cancelled }
        return .writeFailed
    }
}

/// Add-only Photos write of the inline PNG. Does not download a remote code image.
@MainActor
enum ClubGroupCodePhotoSaver {
    static func save(_ image: UIImage) async -> ClubGroupCodeAlbumOutcome {
        guard let usage = Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryAddUsageDescription") as? String,
              !usage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .writeFailed }
        guard let data = image.pngData() else { return .missingImage }
        guard await CYPermissionSystemPrompt.precede(.photos) else { return .cancelled }
        let status = await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { continuation.resume(returning: $0) }
        }
        switch status {
        case .authorized, .limited: break
        case .denied, .restricted: return .denied
        case .notDetermined: return .cancelled
        @unknown default: return .denied
        }
        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges({
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }, completionHandler: { success, error in
                if success { continuation.resume(returning: .saved) }
                else { continuation.resume(returning: ClubGroupCodeAlbumSave.classify(message: error?.localizedDescription ?? "")) }
            })
        }
    }
}

/// Display the original bounded inline PNG. MP club-game-code-sheet `onSave` writes it to Photos.
/// No renewal, redemption, or new image host. Club share stays a text link.
@MainActor struct ClubGroupCodePresentation: View {
    let value: ClubGovernanceGroupCode
    let current: Bool
    /// CLB-group-code-03 (fix-r3-club-b): re-issue in place once the code has expired. Nil while busy.
    var onReissue: (() -> Void)? = nil
    /// CLB-group-code-04 (fix-r3-club-b round 3): MP wxml:38-39 names the session under the code
    /// (「活动名 · 开始时间」), between the code and 保存到相册 (club-game-code-sheet wxml:21). Nil when the entry did not carry a label; the card then shows the code alone.
    var sessionName: String? = nil
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @State private var savedBrightness: CGFloat?
    @State private var saving = false
    @State private var saveNotice: LocalizedStringKey?
    @State private var saveDenied = false
    @State private var autoReissuedFor: Date?
    @ScaledMetric(relativeTo: .body) private var codeSide: CGFloat = 240
    private var autoReissueKey: String {
        "\(value.expiresAt.timeIntervalSince1970)|\(current)|\(scenePhase == .active)|\(onReissue != nil)"
    }
    var body: some View {
        TimelineView(.periodic(from: value.receivedAt, by: 1)) { timeline in
            if current, scenePhase == .active, value.isActive(at: timeline.date) {
                if let bytes = value.inlinePNG, let image = UIImage(data: bytes) {
                    // CLB-r10-nat-group-code-01 (MP club-game-code-sheet): the QR image in a plain row. It keeps a white
                    // quiet zone so scanners read it in Dark Mode; no custom ink card. The session name is the Section header.
                    VStack(spacing: 8) {
                        Text("club.gov.codeAvailable").font(.headline)
                        Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
                            .frame(maxWidth: codeSide, maxHeight: codeSide)
                            .padding(12)
                            .cyQRQuietZone()
                            .accessibilityLabel(Text("groupCode.image", tableName: "ClubGroupCodeDisplay"))
                            .privacySensitive().accessibilityIdentifier("club.gov.groupCode")
                        // mp-club r3 pass 8 (MP club-game-code-sheet wxml:9-24): code card, then the session name, then save.
                        if let sessionName, !sessionName.isEmpty {
                            Text(verbatim: sessionName).font(.subheadline).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        Text("club.gov.codeExpires \(Text(value.expiresAt, style: .timer))")
                            .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                        Button {
                            guard !saving else { return }
                            saving = true
                            Task {
                                defer { saving = false }
                                switch await ClubGroupCodePhotoSaver.save(image) {
                                case .saved: saveNotice = "club.groupCode.save.saved"
                                case .missingImage: saveNotice = "club.groupCode.save.downloadFailed"
                                case .writeFailed: saveNotice = "club.groupCode.save.writeFailed"
                                case .denied: saveDenied = true
                                case .cancelled: break
                                }
                            }
                        } label: {
                            Label("club.groupCode.save", systemImage: "square.and.arrow.down")
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.cy(.secondary))
                        .disabled(saving)
                        .accessibilityHint(Text("club.groupCode.save.hint"))
                        .accessibilityIdentifier("club.groupCode.save")
                    }.frame(maxWidth: .infinity)
                } else {
                    // mp-club r3 pass 87 (MP club-game-code-sheet wxml:15-19 error state): the sentence plus 重试
                    // (aria 重新出码), so a code whose image cannot be read is not a dead end.
                    VStack(alignment: .leading, spacing: 8) {
                        Text("groupCode.imageUnavailable", tableName: "ClubGroupCodeDisplay")
                        if let onReissue {
                            Button(action: onReissue) {
                                Label("clubR8b.retry", systemImage: "arrow.clockwise").frame(minHeight: 44)
                            }
                            .buttonStyle(.cy(.secondary))
                            .accessibilityLabel(Text("clubR3b.groupCode.reissue"))
                            .accessibilityIdentifier("club.groupCode.imageRetry")
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Label("club.gov.expiredCode", systemImage: "clock.badge.exclamationmark")
                        .accessibilityIdentifier("club.gov.expiredCode")
                    if let onReissue {
                        Button(action: onReissue) {
                            Label("clubR3b.groupCode.reissue", systemImage: "arrow.clockwise").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cy(.primary))
                        .accessibilityIdentifier("club.groupCode.reissue")
                    } else {
                        Text("club.gov.expiredCode.hint").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
        }
        // CLB-group-code-03 (fix-r3-club-b round 2), MP L08-070/071: one timer re-issues the code 30 s before it
        // expires; coming back to the foreground with 30 s or less left re-issues at once. The task restarts on
        // every new code and every scene change, and never runs in the background (MP onHide clears the timer).
        // A re-issue does not void the old code (L08-071); the button above stays as the manual path.
        .task(id: autoReissueKey) {
            // One automatic re-issue per code: a failed issue leaves the manual 重新出码 button, never a retry loop.
            guard current, scenePhase == .active, onReissue != nil, autoReissuedFor != value.expiresAt else { return }
            let lead = value.expiresAt.timeIntervalSinceNow - 30
            try? await Task.sleep(nanoseconds: UInt64(max(1, lead) * 1_000_000_000))
            guard !Task.isCancelled, current, scenePhase == .active, let onReissue else { return }
            autoReissuedFor = value.expiresAt
            onReissue()
        }
        // CLB-group-code-08 (fix-r3-club-b): full brightness while staff scan the code; restored on leave.
        .onAppear {
            guard savedBrightness == nil else { return }
            savedBrightness = UIScreen.main.brightness
            UIScreen.main.brightness = 1
        }
        .onDisappear {
            if let savedBrightness { UIScreen.main.brightness = savedBrightness }
            savedBrightness = nil
        }
        .cyToast(message: $saveNotice, duration: CYMotion.Duration.toastUndo)
        // std-refs Liquid Dark: permission prompt = tier-1 floating dialog (white primary + dark secondary).
        .cyRevolutConfirmModal(
            isPresented: $saveDenied,
            title: appLocalized("club.groupCode.save.deniedTitle", locale: locale),
            message: appLocalized("club.groupCode.save.denied", locale: locale),
            primaryTitle: appLocalized("club.groupCode.save.openSettings", locale: locale),
            secondaryTitle: appLocalized("action.cancel", locale: locale),
            onPrimary: {
                saveDenied = false
                CYPermissionPrimer.openSettings(using: openURL)
            }
        )
    }
}
