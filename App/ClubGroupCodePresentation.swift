import SwiftUI
import UIKit

/// Display the original bounded inline PNG. CLB-group-code-01: the MP sheet saves the code to the album
/// ("有些玩法要把码打印出来贴在站点上"). cloud-1209: 保存到相册 writes the code straight to Photos (add-only), and the
/// share sheet stays beside it for sending the code on. No renewal or redemption.
@MainActor struct ClubGroupCodePresentation: View {
    let value: ClubGovernanceGroupCode
    let current: Bool
    /// CLB-group-code-03 (fix-r3-club-b): re-issue in place once the code has expired. Nil while busy.
    var onReissue: (() -> Void)? = nil
    /// CLB-group-code-04 (fix-r3-club-b round 3): MP wxml:38-39 names the session under the code
    /// (「活动名 · 开始时间」), between the code and 保存到相册 (club-game-code-sheet wxml:21). Nil when the entry did not carry a label; the card then shows the code alone.
    var sessionName: String? = nil
    @Environment(\.scenePhase) private var scenePhase
    @State private var savedBrightness: CGFloat?
    @State private var autoReissuedFor: Date?
    @State private var saveState: SaveState = .idle
    private enum SaveState: Equatable { case idle, saving, saved, failed }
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
                            guard saveState != .saving else { return }
                            saveState = .saving
                            Task { @MainActor in
                                let saved = await TeamInvitePhotoSaver.save(image)
                                saveState = saved ? .saved : .failed
                                if saved { CYHaptics.success.play() }
                            }
                        } label: {
                            if saveState == .saved {
                                Label("club.groupCode.saved", systemImage: "checkmark.circle").frame(minHeight: 44)
                            } else {
                                Label("club.groupCode.save", systemImage: "square.and.arrow.down").frame(minHeight: 44)
                            }
                        }
                        .buttonStyle(.cy(.primary, fullWidth: false))
                        .disabled(saveState == .saving)
                        .accessibilityHint(Text("club.groupCode.save.hint"))
                        .accessibilityIdentifier("club.groupCode.save")
                        if saveState == .failed {
                            Text("club.groupCode.saveFailed").cyText(.caption).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .accessibilityIdentifier("club.groupCode.saveFailed")
                        }
                        ShareLink(item: Image(uiImage: image),
                                  preview: SharePreview(Text("groupCode.image", tableName: "ClubGroupCodeDisplay"), image: Image(uiImage: image))) {
                            Label("club.groupCode.share", systemImage: "square.and.arrow.up")
                                .frame(minHeight: 44)
                        }
                        .accessibilityIdentifier("club.groupCode.share")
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
        // A new code is a new image: its 保存到相册 starts fresh.
        .onChange(of: value.expiresAt) { _, _ in saveState = .idle }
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
    }
}
