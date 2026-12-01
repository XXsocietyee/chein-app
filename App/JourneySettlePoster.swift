import SwiftUI
import UIKit

/// wave2 settle `saveSharePoster` / `_savePosterPath` (MP subpackageJourney/pages/settle/index.js): saves the
/// rendered memorial poster to Photos (add-only). No image yet → 海报生成中，请稍候. Denied → the 需要相册权限 prompt;
/// 去设置 opens Settings and, back in the app with access on, saves the same poster (回来会自动保存).
@MainActor final class JourneySettlePosterSaver: ObservableObject {
    enum Notice: Equatable { case rendering, saved, failed }
    @Published private(set) var busy = false
    @Published var notice: Notice?
    @Published var permissionPrompt = false
    private let writer: any RoamSharePhotoWriting
    /// The poster waiting for the return from Settings.
    private var pendingAfterSettings: UIImage?

    init(writer: (any RoamSharePhotoWriting)? = nil) {
        self.writer = writer ?? RoamSharePhotoLibraryWriter()
    }

    func save(_ image: UIImage?) {
        guard !busy else { return }
        guard let image else { notice = .rendering; return }
        busy = true
        Task { await write(image) }
    }

    private func write(_ image: UIImage) async {
        var status = writer.authorizationStatus()
        if case .notDetermined = status { status = await writer.requestAuthorization() }
        switch status {
        case .authorized:
            do { try await writer.add(image); notice = .saved } catch { notice = .failed }
        case .denied, .restricted:
            pendingAfterSettings = image
            permissionPrompt = true
        case .notDetermined:
            // The explanation was put off: like the MP `cancel`, nothing is said.
            break
        case .unavailable:
            notice = .failed
        }
        busy = false
    }

    /// 去设置.
    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    /// 暂不.
    func dropPending() { pendingAfterSettings = nil }

    /// scenePhase `.active`: back from Settings with access on → save the waiting poster once.
    func resumeAfterSettings() {
        guard let image = pendingAfterSettings, !permissionPrompt, !busy else { return }
        guard case .authorized = writer.authorizationStatus() else { return }
        pendingAfterSettings = nil
        busy = true
        Task { await write(image) }
    }
}
