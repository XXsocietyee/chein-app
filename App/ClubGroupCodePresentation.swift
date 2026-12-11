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
    private var autoReissueKey: String {
        "\(value.expiresAt.timeIntervalSince1970)|\(current)|\(scenePhase == .active)|\(onReissue != nil)"
    }
    var body: some View {
        TimelineView(.periodic(from: value.receivedAt, by: 1)) { timeline in
            if current, scenePhase == .active, value.isActive(at: timeline.date) {
                if let bytes = value.inlinePNG, let image = UIImage(data: bytes) {
                    // vf 12-11 (MP club-game-code-sheet wxml:5-30, wxss:5-60): sheet title 活动核验团码 (section-title 700,
                    // leading), then one centred column, gap 28 rpx: the 518×516 rpx code on a light plate (radius-md),
                    // the session name (body 500), and the 24 pt download icon in an 88 rpx hit (no label, no countdown:
                    // the MP sheet does not show the remaining time).
                    VStack(spacing: ClubMP.rpx(28)) {
                        Text("club.gov.codeAvailable")
                            .cyText(.sectionTitle)
                            .foregroundStyle(CYDS.Tone.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.isHeader)
                        Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
                            .padding(ClubMP.rpx(24))
                            .frame(maxWidth: ClubMP.rpx(518), maxHeight: ClubMP.rpx(516))
                            .cyQRQuietZone(cornerRadius: CYDS.Radius.inner)
                            .accessibilityLabel(Text("groupCode.image", tableName: "ClubGroupCodeDisplay"))
                            .accessibilityValue(Text("club.gov.codeExpires \(Text(value.expiresAt, style: .timer))"))
                            .privacySensitive().accessibilityIdentifier("club.gov.groupCode")
                        // mp-club r3 pass 8 (MP club-game-code-sheet wxml:9-24): code card, then the session name, then save.
                        if let sessionName, !sessionName.isEmpty {
                            Text(verbatim: sessionName)
                                .cyText(.body, weight: .medium)
                                .foregroundStyle(CYDS.Tone.text)
                                .multilineTextAlignment(.center)
                        }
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
                            Image(systemName: "arrow.down.to.line")
                                .font(.title2)
                                .foregroundStyle(CYDS.Tone.text)
                                .frame(width: max(ClubMP.rpx(88), 44), height: max(ClubMP.rpx(88), 44))
                                .contentShape(Circle())
                        }
                        .buttonStyle(.cyPressable)
                        .disabled(saving)
                        .accessibilityLabel(Text("club.groupCode.save"))
                        .accessibilityHint(Text("club.groupCode.save.hint"))
                        .accessibilityIdentifier("club.groupCode.save")
                    }
                    .padding(.horizontal, ClubMP.rpx(40))
                    .padding(.bottom, ClubMP.rpx(48))
                    .frame(maxWidth: .infinity)
                } else {
                    // mp-club r3 pass 87 (MP club-game-code-sheet wxml:15-19 error state): the sentence plus 重试
                    // (aria 重新出码), so a code whose image cannot be read is not a dead end.
                    // vf 12-11 (MP club-game-code-sheet wxss:37-50, 83-91 `.cgcs__error` / `.cgcs__retry`): centred body text2
                    // sentence, gap space-4, then a 64 rpx raised capsule 重试 in the info colour (label size).
                    VStack(spacing: CYDS.Space.x4) {
                        Text("groupCode.imageUnavailable", tableName: "ClubGroupCodeDisplay")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text2)
                            .multilineTextAlignment(.center)
                        if let onReissue {
                            Button(action: onReissue) {
                                Text("clubR8b.retry")
                                    .cyText(.label)
                                    .foregroundStyle(CYDS.Tone.info)
                                    .padding(.horizontal, CYDS.Space.x4)
                                    .frame(minHeight: max(ClubMP.rpx(64), 44))
                                    .background(CYDS.Tone.raised, in: Capsule())
                            }
                            .buttonStyle(.cyPressable)
                            .accessibilityLabel(Text("clubR3b.groupCode.reissue"))
                            .accessibilityIdentifier("club.groupCode.imageRetry")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CYDS.Space.x8)
                    .padding(.horizontal, CYDS.Space.x4)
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
