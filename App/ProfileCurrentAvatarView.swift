import SwiftUI
import UIKit
import Observation

/// Mount ownership is distinct from scene activity. Foreground cannot resurrect a dismissed owner.
@MainActor @Observable final class ProfileSavedMediaVisibility {
    private(set) var mounted = false
    private(set) var active = false
    private(set) var lifetime = UUID()
    func appear(active: Bool) { mounted = true; scene(active: active) }
    func scene(active: Bool) {
        lifetime = UUID(); self.active = mounted && active
    }
    func disappear() { mounted = false; active = false; lifetime = UUID() }
    func matches(_ value: UUID) -> Bool { mounted && active && lifetime == value }
}

/// Header the player sees on 个人资料 (`pages/gerenziliao` `.rv-head`).
/// The saved photo and the default portrait stay here. This view does not start a second upload.
@MainActor struct ProfileCurrentAvatarView: View {
    @ObservedObject var model: ProfileEditModel
    let reader: ProfileCurrentAvatarReader?
    /// Rejected-avatar receipt already loaded by a caller. Nil leaves the review line off.
    /// Pending and approved receipts are not a line: the live page paints `avatarReviewText` only when rejected.
    let rejectedAvatar: ProfileCurrentReviewRejectedFact? = nil
    @State private var visibility = ProfileSavedMediaVisibility()
    @State private var image: UIImage?
    @State private var loadedKey: ProfileCurrentAvatarReadKey?
    @State private var failedKey: ProfileCurrentAvatarReadKey?
    @State private var retry = 0
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale

    /// MP `.rv-bg` is 640rpx and `cy-avatar` size is 208rpx (750 rpx across a 375 pt phone).
    private enum Metrics {
        static let hero: CGFloat = 320
        static let avatar: CGFloat = 104
        /// `.rv-ava-edit` margin-top −44rpx pulls the pencil onto the bottom of the circle.
        static let pencilOverlap: CGFloat = 22
        /// `.rv-ava-edit__dot` is 56rpx.
        static let pencilDot: CGFloat = 28
        /// `.rv-ava-edit__dot` border is 4rpx.
        static let pencilRing: CGFloat = 2
    }

    private var key: ProfileCurrentAvatarReadKey? {
        guard visibility.active, scenePhase == .active, let snapshot = model.savedAvatarReadSnapshot else { return nil }
        return reader?.key(snapshot: snapshot, identity: model.coordinator.identity,
                           viewerRevision: model.coordinator.viewerRevision)
    }

    private struct Load: Hashable {
        let key: ProfileCurrentAvatarReadKey?
        let retry: Int
        let lifetime: UUID
    }

    /// A photo the existing avatar pipeline already staged. Not a new picker.
    private var stagedFace: UIImage? {
        model.avatarPreview.flatMap { UIImage(data: $0.jpeg) }
    }

    private var changeAvatarTitle: String { locale.pick("修改头像", "Change avatar") }
    private var changeBackgroundTitle: String { locale.pick("更换背景", "Change background") }

    /// `profile-review.js` `memberAvatarText` for `REJECTED` only. `gerenziliao.js` `loadProfileReview` sets
    /// `avatarReviewText` from that sentence and clears it for every other state, including a failed read.
    private func rejectedAvatarLine(_ fact: ProfileCurrentReviewRejectedFact?) -> String? {
        guard let fact else { return nil }
        if fact.liveWhenRead {
            return locale.pick(
                "头像未通过图片安全复核，正在撤下，请换一张",
                "This avatar didn't pass the image safety review and is being removed. Please choose another.")
        }
        return locale.pick(
            "上次提交的头像未通过图片安全复核，已撤下，请换一张",
            "The last submitted avatar didn't pass the image safety review and was removed. Please choose another.")
    }

    private var savedName: String {
        model.displayedName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        let load = Load(key: key, retry: retry, lifetime: visibility.lifetime)
        VStack(spacing: 0) {
            face
            editPencil
                .padding(.top, showsCircle ? -Metrics.pencilOverlap : CYDS.Space.x2)
            name
                .padding(.top, CYDS.Space.x3)
            if let line = rejectedAvatarLine(rejectedAvatar) {
                Text(verbatim: line)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, CYDS.Space.x2)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityAddTraits(.updatesFrequently)
                    .accessibilityIdentifier("profile.avatar.current.review")
            }
            changeBackground
                .padding(.top, CYDS.Space.x1)
        }
        .padding(.top, CYDS.Space.x4)
        .padding(.bottom, CYDS.Space.x4)
        .frame(maxWidth: .infinity, minHeight: Metrics.hero, alignment: .top)
        .background(alignment: .top) { hero }
        .accessibilityIdentifier("profile.avatar.current")
        .privacySensitive()
        .task(id: load) {
            guard !Task.isCancelled, visibility.matches(load.lifetime), self.key == load.key else { return }
            image = nil; loadedKey = nil; failedKey = nil
            let lifetime = load.lifetime
            guard visibility.matches(lifetime), let key, let reader, let snapshot = model.savedAvatarReadSnapshot else { return }
            do {
                let bytes = try await reader.image(snapshot: snapshot, key: key,
                    currentSnapshot: { visibility.matches(lifetime) && self.key == key ? model.savedAvatarReadSnapshot : nil })
                try Task.checkCancellation()
                let clean = try RetainedImageSanitizer.sanitize(bytes)
                guard !Task.isCancelled, visibility.matches(lifetime), self.key == key else { return }
                guard let decoded = UIImage(data: clean.jpeg) else { throw RetainedImageFailure.invalid }
                image = decoded; loadedKey = key
            } catch {
                guard !Task.isCancelled, visibility.matches(lifetime), self.key == key else { return }
                failedKey = key
            }
        }
        .onAppear { visibility.appear(active: scenePhase == .active) }
        .onChange(of: scenePhase) { _, phase in
            visibility.scene(active: phase == .active); image = nil; loadedKey = nil; failedKey = nil
        }
        .onChange(of: key) { _, _ in image = nil; loadedKey = nil; failedKey = nil }
        .onDisappear { visibility.disappear(); image = nil; loadedKey = nil; failedKey = nil }
    }

    /// `.rv-bg`: page-top `heroImg`, blurred, fading into the page. An empty hero is the live default
    /// `/pages/gerenziliao/images/mer1.jpg`. This model has no saved hero image to substitute.
    private var hero: some View {
        let photo = MPAsset.BannerCover.pagesGerenziliaoImagesMer1.resizable().scaledToFill().scaleEffect(1.06)
        return Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Metrics.hero)
            .overlay { photo }
            .overlay { CYProgressiveBlur(start: 0.2) { photo } }
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: CYDS.Tone.bg.opacity(0), location: 0.45),
                        .init(color: CYDS.Tone.bg.opacity(0.72), location: 0.84),
                        .init(color: CYDS.Tone.bg, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var showsCircle: Bool {
        if stagedFace != nil { return true }
        if let key, failedKey == key, loadedKey != key { return false }
        return true
    }

    @ViewBuilder private var face: some View {
        if let stagedFace {
            portraitButton(Image(uiImage: stagedFace))
        } else if let key, loadedKey == key, let image {
            portraitButton(Image(uiImage: image))
        } else if let key, failedKey == key {
            CYSectionFailure {
                Text("profile.currentAvatar.failed", tableName: "ProfileCurrentMediaUI")
            } actions: {
                Button("action.retry") { retry += 1 }
                    .accessibilityIdentifier("profile.avatar.current.retry")
            }
            .padding(.horizontal, CYDS.Space.pageX)
        } else if key != nil {
            ProgressView()
                .frame(width: Metrics.avatar, height: Metrics.avatar)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("profile.currentAvatar.loading", tableName: "ProfileCurrentMediaUI"))
                .accessibilityIdentifier("profile.avatar.current.loading")
        } else {
            portraitButton(MPAsset.AvatarDefault.dProfile)
        }
    }

    private func portraitButton(_ image: Image) -> some View {
        Button(action: startAvatarChange) {
            image
                .resizable()
                .scaledToFill()
                .frame(width: Metrics.avatar, height: Metrics.avatar)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: changeAvatarTitle))
    }

    /// `.rv-ava-edit`: a separate pencil centered under the circle, same name as the portrait button.
    private var editPencil: some View {
        Button(action: startAvatarChange) {
            ZStack {
                Circle()
                    .fill(CYDS.Tone.accent)
                    .frame(width: Metrics.pencilDot, height: Metrics.pencilDot)
                    .overlay(Circle().strokeBorder(CYDS.Tone.bg, lineWidth: Metrics.pencilRing))
                Image(systemName: "pencil")
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.onAccent)
            }
            .frame(width: CYDS.Size.touch, height: CYDS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: changeAvatarTitle))
        .accessibilityIdentifier("profile.avatar.current.pencil")
    }

    /// `.rv-name`: `userInfo.name`, or 城瘾玩家 when that is empty. 未填写 belongs on the nickname row.
    private var name: some View {
        Group {
            if savedName.isEmpty {
                Text("member.card.defaultName", tableName: "MemberProfile")
            } else {
                Text(verbatim: savedName)
            }
        }
        .cyText(.sectionTitle, weight: .bold)
        .foregroundStyle(CYDS.Tone.text)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, CYDS.Space.pageX)
        .accessibilityIdentifier("profile.avatar.current.name")
    }

    /// `.rv-bg-hit`: 更换背景, centered under the name. Not the catalog string 更换背景图.
    private var changeBackground: some View {
        CYButton(variant: .secondary, isFullWidth: false, action: startBackgroundChange) {
            Label {
                Text(verbatim: changeBackgroundTitle)
            } icon: {
                Image(systemName: "photo")
            }
        }
        .accessibilityLabel(Text(verbatim: changeBackgroundTitle))
            .accessibilityIdentifier("profile.avatar.current.background")
    }

    /// `ProfileEditModel` has no public method that starts the existing avatar picker.
    private func startAvatarChange() {}

    /// `ProfileEditModel` has no public method that starts the existing background change.
    private func startBackgroundChange() {}
}
