import SwiftUI
import Observation

/// Opt-in, payload-free UI-test evidence. No UUIDs, account data, or server values are emitted.
@MainActor @Observable final class ProfileFavoriteRemovalLifecycleDiagnostics {
    let enabled: Bool
    private(set) var events: [String] = []
    init() {
        #if DEBUG
        enabled = ProcessInfo.processInfo.arguments.contains("--uitesting-profile-favorite-removal-lifecycle")
        #else
        enabled = false
        #endif
    }
    func record(_ event: String, scene: ScenePhase, presentation: ProfileFavoriteRemovalPresentation?,
                controller: ProfileFavoriteRemovalController) {
        guard enabled else { return }
        let identity = presentation.map { controller.presentationID == $0.id ? "same" : "different" } ?? "none"
        let finished = presentation?.isFinished == true
        events.append("\(event):scene=\(scene);identity=\(identity);finished=\(finished);phase=\(controller.phase)")
        // Keep evidence even if SwiftUI retires the row and its state during presentation.
        #if DEBUG
        if let latest = events.last { print("PROFILE_FAVORITE_LIFECYCLE \(latest)") }
        #endif
        if events.count > 16 { events.removeFirst(events.count - 16) }
    }
    var value: String { events.joined(separator: " | ") }
}

private struct ProfileFavoriteRemovalLifecycleEvidence: ViewModifier {
    let diagnostics: ProfileFavoriteRemovalLifecycleDiagnostics?
    func body(content: Content) -> some View {
        if let diagnostics, diagnostics.enabled {
            content.accessibilityValue(Text(verbatim: diagnostics.value))
        } else { content }
    }
}

/// One completion token is shared by the entry and sheet. Done, Close, swipe,
/// background and parent disappearance cannot deliver twice or retire a successor.
@MainActor final class ProfileFavoriteRemovalPresentation: Identifiable {
    let id: UUID
    let postID: Int
    let scope: UUID
    private(set) var isFinished = false
    init(id: UUID, postID: Int, scope: UUID) { self.id = id; self.postID = postID; self.scope = scope }
    func finish(controller: ProfileFavoriteRemovalController, isCurrent: @escaping () -> Bool,
                onRemoved: @escaping () async -> Void) {
        guard !isFinished else { return }
        isFinished = true
        let removed = controller.presentationID == id && controller.phase == .removed &&
            controller.isAvailable(postID: postID, collectionScope: scope) && isCurrent()
        controller.retire(id)
        if removed { Task { if isCurrent() { await onRemoved() } } }
    }
}

/// Saved-post removal from 我的收藏. Live mylike (de13d8e3): ··· opens an immediate
/// option sheet titled 帖文操作 whose only row is 取消收藏. That row unbookmarks at once.
/// 取消 closes the sheet and does not write. A known removal drops the card. A refusal
/// says 操作失败; a write whose result did not come back says 网络错误，请重试.
@MainActor struct ProfileFavoriteRemovalEntry: View {
    let post: SquarePost
    let scope: UUID
    let controller: ProfileFavoriteRemovalController
    let isCurrent: () -> Bool
    let onRemoved: () async -> Void
    /// A4-05 (mylike.wxml:25-27): the saved-post card keeps 取消收藏 behind ···.
    var presentsAsMenu = false
    @State private var active: ProfileFavoriteRemovalPresentation?
    @State private var showChoice = false
    @State private var removing = false
    @State private var failure: LocalizedStringKey?
    @State private var lifecycle = ProfileFavoriteRemovalLifecycleDiagnostics()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    var body: some View {
        Group {
            if isCurrent(), controller.isAvailable(post: post, collectionScope: scope) {
                opener
            }
        }
        .confirmationDialog(Text(verbatim: appLocalized("square.cloud.postActions", locale: locale)),
                            isPresented: $showChoice, titleVisibility: .visible) { choiceActions }
        .onChange(of: showChoice) { _, shown in if !shown { choiceDismissed() } }
        .cyToast(message: $failure, tone: .warning)
        .onAppear { lifecycle.record("entryHost.appeared", scene: scenePhase, presentation: active, controller: controller) }
        .onChange(of: scope) { _, _ in
            lifecycle.record("entryHost.scopeChanged", scene: scenePhase, presentation: active, controller: controller)
            abandon()
        }
        .onChange(of: scenePhase) { _, value in
            lifecycle.record("entryHost.sceneChanged", scene: value, presentation: active, controller: controller)
            if value != .active { abandon() }
        }
        .onDisappear {
            lifecycle.record("entryHost.disappeared", scene: scenePhase, presentation: active, controller: controller)
            abandon()
        }
    }
    @ViewBuilder private var opener: some View {
        if presentsAsMenu {
            Button(action: open) {
                Image(systemName: "ellipsis.circle")
                    .imageScale(.large)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("ui.cloud05.admission.more"))
            .accessibilityIdentifier("profile.favoriteRemoval.more.\(post.id)")
            .disabled(controller.isBusy || removing)
            .modifier(ProfileFavoriteRemovalLifecycleEvidence(diagnostics: lifecycle))
        } else {
            Button("square.cloud.removeBookmark", action: open)
                .disabled(controller.isBusy || removing)
                .accessibilityIdentifier("profile.favoriteRemoval.open.\(post.id)")
                .modifier(ProfileFavoriteRemovalLifecycleEvidence(diagnostics: lifecycle))
        }
    }
    /// Native action list (§7): the one 取消收藏 row, then 取消.
    @ViewBuilder private var choiceActions: some View {
        Button("square.cloud.removeBookmark") { commit() }
            .accessibilityIdentifier("profile.favoriteRemoval.confirm")
        Button("common.cancel", role: .cancel) { showChoice = false }
            .accessibilityIdentifier("profile.favoriteRemoval.close")
    }
    private func open() {
        lifecycle.record("entry.tap", scene: scenePhase, presentation: active, controller: controller)
        guard scenePhase == .active else {
            lifecycle.record("entry.rejectedScene", scene: scenePhase, presentation: active, controller: controller)
            return
        }
        guard isCurrent(), !controller.isBusy, !removing else {
            lifecycle.record("entry.rejectedCurrent", scene: scenePhase, presentation: active, controller: controller)
            return
        }
        showChoice = true
        lifecycle.record("entry.opened", scene: scenePhase, presentation: active, controller: controller)
    }
    /// The row is the action. Live `immediate` option sheet: no second question, and the
    /// default confirm word 确定 is not shown. Cancel stays 取消.
    private func commit() {
        lifecycle.record("entry.commit", scene: scenePhase, presentation: active, controller: controller)
        guard !removing, scenePhase == .active, isCurrent(), !controller.isBusy,
              let id = controller.begin(post: post, collectionScope: scope) else {
            lifecycle.record("entry.rejectedBegin", scene: scenePhase, presentation: active, controller: controller)
            return
        }
        let presentation = ProfileFavoriteRemovalPresentation(id: id, postID: post.id, scope: scope)
        active = presentation
        removing = true
        showChoice = false
        Task { await remove(presentation) }
    }
    private func remove(_ presentation: ProfileFavoriteRemovalPresentation) async {
        defer { removing = false }
        guard !presentation.isFinished else { return }
        guard scenePhase == .active, isCurrent(), controller.presentationID == presentation.id else {
            presentation.finish(controller: controller, isCurrent: isCurrent, onRemoved: onRemoved)
            return
        }
        // The row sends bookmark 0. prepare does not read /api/creativesquare/info.
        await controller.prepare(presentation.id)
        guard !presentation.isFinished, controller.presentationID == presentation.id else { return }
        if controller.phase == .reviewed, let review = controller.review {
            guard scenePhase == .active, isCurrent() else {
                presentation.finish(controller: controller, isCurrent: isCurrent, onRemoved: onRemoved)
                return
            }
            await controller.confirm(review)
        }
        guard !presentation.isFinished, controller.presentationID == presentation.id else { return }
        switch controller.phase {
        case .failed: failure = "i18nR3.actionFailed" // A body came back and its code was not 200.
        case .unknown: failure = "club.follow.networkFailed" // The request did not come back.
        case .removed: break // Code 200 drops the card. No success toast.
        default: break
        }
        lifecycle.record("entry.finished", scene: scenePhase, presentation: presentation, controller: controller)
        presentation.finish(controller: controller, isCurrent: isCurrent, onRemoved: onRemoved)
        if active?.id == presentation.id { active = nil }
    }
    private func choiceDismissed() {
        lifecycle.record("entry.choiceDismissed", scene: scenePhase, presentation: active, controller: controller)
        guard !removing else { return }
    }
    private func abandon() {
        showChoice = false
        let current = active
        active = nil
        removing = false
        current?.finish(controller: controller, isCurrent: isCurrent, onRemoved: onRemoved)
    }
}

/// Live mylike does not open a second screen after a removal. The card stays only when
/// the write was refused or did not come back, and the next 取消收藏 sends bookmark 0 again.
@MainActor struct ProfileFavoriteRecoverySection: View {
    let scope: UUID
    let controller: ProfileFavoriteRemovalController
    let isCurrent: () -> Bool
    let onRemoved: () async -> Void
    var body: some View {
        EmptyView()
            .accessibilityHidden(true)
    }
}
