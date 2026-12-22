import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// CYPermissionPrimer: the card shown before a system location, camera, or notification prompt,
// and the denied-state card with Open Settings. Presentation only: it never asks the OS for anything.
// Location copy is the draft in docs/roam-fog/location-permission-copy.md. The host decides when to continue.

enum CYPermissionPromptKind: String, Equatable {
    case location, camera, notification, photos
}

// MARK: - Content

struct CYPermissionPrimerContent: Equatable {
    var glyph: String
    var title: String
    var body: String
    var points: [String]
    var primaryTitle: String
    var secondaryTitle: String

    var allStrings: [String] { [title, body, primaryTitle, secondaryTitle] + points }

    /// Before the system prompt. The body is the owner-pending usage sentence, so the card and the OS prompt say one thing.
    static func locationPriming(locale: Locale) -> CYPermissionPrimerContent {
        let c = CYKitCopy(locale: locale)
        return CYPermissionPrimerContent(
            glyph: "location.fill",
            title: c("Light up where you walk", "点亮你走过的地方"),
            body: c("Used to set your home city, show nearby places, teams and events, confirm check-ins and on-site play, and record your roam route. When you tap I'm Here, your location is read once to confirm you're near the start or the place you're visiting. During a roam walk you started, your route keeps recording in the background, even with the screen locked, and iOS shows the location indicator; it stops when you pause or finish the walk, sign out, or turn off roam location in Privacy. During a city orienteering run you started, your walking distance keeps counting in the background with the same indicator until the run ends. While you play a route with the screen on, reaching a point along it can also play a character voice line; this never runs when the screen is locked. Arrival readings are checked for impossible jumps to keep rewards fair; this never bans an account. Your location is shared with other players only if you turn on sharing: during a roam, nearby players see your rough location until you pause or leave; during a team activity, teams in the same session see your location until you stop sharing or the run ends.",
                    "用于确定首页城市、显示附近的地点、队伍和活动、到点打卡与现场玩法判定，以及记录漫游足迹。点「我已到达」时只读取一次位置，用来确认你在起点或要到访的地点附近。你开启的漫游进行中，锁屏后仍会记录轨迹，系统会显示定位指示；暂停或结束漫游、退出登录或在隐私页撤回漫游定位后即停止。你开始的城市定向赛进行中，锁屏后仍会累计步行距离，系统会显示定位指示；比赛结束即停止。亮屏游玩路线时，走到沿途地点还会播放角色语音，锁屏后不触发。到达时的位置会检查是否有不可能的跳变，只用于保证奖励公平，不会因此封号。只有你开启共享，其他玩家才能看到你的位置：漫游中，附近玩家会看到你的大致位置，暂停或离开即停止；组队活动中，同场队伍会看到你的位置，停止共享或本局结束即停止。"),
            points: [
                c("Only when you start something", "仅在你主动开始时使用"),
                c("A roam keeps recording in the background until you pause or finish", "漫游进行中会在后台记录，暂停或结束即停止"),
                c("You can turn it off anytime in Settings", "随时可在设置里关闭"),
            ],
            primaryTitle: c("Continue", "继续"),
            secondaryTitle: c("Not now", "以后再说")
        )
    }

    /// After the OS said no. Roam keeps working from a chosen search area, so the card says what is lost, not a dead end.
    static func locationDenied(locale: Locale) -> CYPermissionPrimerContent {
        let c = CYKitCopy(locale: locale)
        return CYPermissionPrimerContent(
            glyph: "location.slash",
            title: c("Location is off", "定位已关闭"),
            body: c("Turn it on in Settings to light up the places you walk. You can still look around a place you pick.",
                    "在设置里打开定位，才能点亮你走过的地方。你仍然可以浏览自己选的地点。"),
            points: [],
            primaryTitle: c("Open Settings", "打开设置"),
            secondaryTitle: c("Not now", "以后再说")
        )
    }

    static func cameraPriming(locale: Locale) -> CYPermissionPrimerContent {
        let c = CYKitCopy(locale: locale)
        return CYPermissionPrimerContent(
            glyph: "camera.fill",
            title: c("Camera for this moment", "相机只用于这一刻"),
            body: c("Use the camera only when you choose to read a story landmark on device, scan a QR code, take a photo for a play task, a city stamp, a post, your profile or a place you are claiming, or view an augmented-reality scene. Merchants also use it to photograph aftercare evidence. Nothing is captured in the background.",
                    "相机只在你主动选择时使用，可在本机识别剧情地标文字、扫描二维码，为玩法任务、城市印章、动态、个人资料或正在认领的地点拍照，或查看 AR 场景。商家也会用它拍摄售后凭证。相机不会在后台拍摄。"),
            points: [
                c("Only when you choose to capture", "仅在你选择拍摄或扫码时"),
                c("Nothing is recorded in the background", "不会在后台录制"),
                c("You can turn it off anytime in Settings", "随时可在设置里关闭"),
            ],
            primaryTitle: c("Continue", "继续"),
            secondaryTitle: c("Not now", "以后再说")
        )
    }

    static func cameraDenied(locale: Locale) -> CYPermissionPrimerContent {
        let c = CYKitCopy(locale: locale)
        return CYPermissionPrimerContent(
            glyph: "camera.fill",
            title: c("Camera is off", "相机已关闭"),
            body: c("Turn it on in Settings to take stamp photos and scan codes.",
                    "在设置里打开相机，才能拍摄印章和扫码。"),
            points: [],
            primaryTitle: c("Open Settings", "打开设置"),
            secondaryTitle: c("Not now", "以后再说")
        )
    }

    static func notificationPriming(locale: Locale) -> CYPermissionPrimerContent {
        let c = CYKitCopy(locale: locale)
        return CYPermissionPrimerContent(
            glyph: "bell.badge",
            title: c("Reminders you turn on", "只提醒你打开的事项"),
            body: c("Chein asks to send alerts and sounds for reminders you turn on, such as a play window. It does not send marketing alerts.",
                    "城瘾会申请发送提醒和声音，用于你打开的事项，例如玩法时间窗。不会发送营销通知。"),
            points: [
                c("Only for reminders you turn on", "仅用于你打开的提醒"),
                c("No marketing alerts", "不会发送营销通知"),
                c("You can turn it off anytime in Settings", "随时可在设置里关闭"),
            ],
            primaryTitle: c("Continue", "继续"),
            secondaryTitle: c("Not now", "以后再说")
        )
    }

    static func notificationDenied(locale: Locale) -> CYPermissionPrimerContent {
        let c = CYKitCopy(locale: locale)
        return CYPermissionPrimerContent(
            glyph: "bell.slash",
            title: c("Notifications are off", "通知已关闭"),
            body: c("Turn them on in Settings to receive the reminders you asked for.",
                    "在设置里打开通知，才能收到你要求的提醒。"),
            points: [],
            primaryTitle: c("Open Settings", "打开设置"),
            secondaryTitle: c("Not now", "以后再说")
        )
    }

    /// No mini-program screen explains Photos before `saveImageToPhotosAlbum`. The body is the installed add-only purpose.
    static func photosPriming(locale: Locale) -> CYPermissionPrimerContent {
        let c = CYKitCopy(locale: locale)
        return CYPermissionPrimerContent(
            glyph: "photo",
            title: c("Save to Photos", "保存到相册"),
            body: c("Save your first stamp photo, a walk card, a medal card, a city stamp slip, a club game code, or a game picture to Photos when you choose to save it to Photos.",
                    "仅在你选择存到相册时，将第一枚印章照片、足迹卡、勋章卡、城市签小票、俱乐部游戏码或游戏图片添加到相册。"),
            points: [],
            primaryTitle: c("Continue", "继续"),
            secondaryTitle: c("Not now", "以后再说")
        )
    }

    /// Denied save. The mini-program modal confirms, then calls `wx.openSetting`. This card uses the installed denial sentence and Open Settings.
    static func photosDenied(locale: Locale) -> CYPermissionPrimerContent {
        let c = CYKitCopy(locale: locale)
        return CYPermissionPrimerContent(
            glyph: "photo",
            title: c("Save to Photos", "保存到相册"),
            body: c("Allow this app to add photos in Settings, then return and retry saving.",
                    "请在设置中允许本应用添加照片，返回后重试保存。"),
            points: [],
            primaryTitle: c("Open Settings", "打开设置"),
            secondaryTitle: c("Not now", "以后再说")
        )
    }

    static func content(for step: RoamLocationPrimerStep, locale: Locale) -> CYPermissionPrimerContent {
        content(for: .location, denied: step == .denied, locale: locale)
    }

    static func content(for kind: CYPermissionPromptKind, denied: Bool, locale: Locale) -> CYPermissionPrimerContent {
        switch kind {
        case .location: denied ? .locationDenied(locale: locale) : .locationPriming(locale: locale)
        case .camera: denied ? .cameraDenied(locale: locale) : .cameraPriming(locale: locale)
        case .notification: denied ? .notificationDenied(locale: locale) : .notificationPriming(locale: locale)
        case .photos: denied ? .photosDenied(locale: locale) : .photosPriming(locale: locale)
        }
    }
}

// MARK: - View

struct CYPermissionPrimer: View {
    let step: RoamLocationPrimerStep
    let kind: CYPermissionPromptKind
    private let legacyIdentifier: Bool
    let content: CYPermissionPrimerContent
    var onPrimary: () -> Void
    var onSecondary: () -> Void
    @Environment(\.cyPalette) private var palette
    @ScaledMetric(relativeTo: .title2) private var glyphSize: CGFloat = 36

    init(step: RoamLocationPrimerStep, locale: Locale, onPrimary: @escaping () -> Void, onSecondary: @escaping () -> Void) {
        self.step = step
        self.kind = .location
        self.legacyIdentifier = true
        self.content = .content(for: step, locale: locale)
        self.onPrimary = onPrimary; self.onSecondary = onSecondary
    }

    init(kind: CYPermissionPromptKind, denied: Bool = false, locale: Locale, onPrimary: @escaping () -> Void, onSecondary: @escaping () -> Void) {
        self.step = denied ? .denied : .priming
        self.kind = kind
        self.legacyIdentifier = false
        self.content = .content(for: kind, denied: denied, locale: locale)
        self.onPrimary = onPrimary; self.onSecondary = onSecondary
    }

    private var identifierKind: String {
        let phase = step == .priming ? "priming" : "denied"
        return legacyIdentifier ? phase : kind.rawValue + "." + phase
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            Image(systemName: content.glyph)
                .font(.system(size: glyphSize, weight: .regular))
                .foregroundStyle(palette.textTertiary)
                .accessibilityHidden(true)
            Text(verbatim: content.title)
                .cyText(.sectionTitle)
                .foregroundStyle(palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: content.body)
                .cyText(.body)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if !content.points.isEmpty {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    ForEach(content.points, id: \.self) { point in
                        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                            Image(systemName: "checkmark").font(CYTypography.meta).foregroundStyle(palette.textTertiary).accessibilityHidden(true)
                            Text(verbatim: point).cyText(.body).foregroundStyle(palette.textPrimary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            VStack(spacing: CYSpacing.xs) {
                CYPillButton(verbatim: content.primaryTitle, style: .primary, fullWidth: true, action: onPrimary)
                    .accessibilityIdentifier("cy.permission.\(identifierKind).primary")
                    .accessibilityLabel(Text(verbatim: content.primaryTitle))
                    .accessibilityValue(Text(verbatim: content.title))
                    .accessibilityHint(Text(verbatim: content.body))
                // 5.1.1(iv): before the system prompt the only action is Continue (no "Not now" that skips the OS
                // request); the person declines in the system alert. The denied card keeps Not now beside Open Settings.
                if step == .denied {
                    CYPillButton(verbatim: content.secondaryTitle, style: .tertiary, fullWidth: true, action: onSecondary)
                        .accessibilityIdentifier("cy.permission.\(identifierKind).secondary")
                        .accessibilityLabel(Text(verbatim: content.secondaryTitle))
                        .accessibilityValue(Text(verbatim: content.title))
                        .accessibilityHint(Text(verbatim: content.body))
                }
            }
            .padding(.top, CYSpacing.sm)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYSpacing.xl)
        .background(palette.cardFill, in: RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cy.permission.\(identifierKind)")
    }
}

/// Full-screen primer. Dark player ground, one card, Continue (then the system prompt).
struct CYPermissionPrimerScreen: View {
    let kind: CYPermissionPromptKind
    var onPrimary: () -> Void
    var onSecondary: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        CYPermissionPrimer(kind: kind, locale: locale, onPrimary: onPrimary, onSecondary: onSecondary)
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CYNight.ink0.ignoresSafeArea())
            .themeDomain(.player)
            .preferredColorScheme(.dark)
            .accessibilityIdentifier("cy.permission.screen." + kind.rawValue)
    }
}

extension CYPermissionPrimer {
    /// The denied card's primary action: the app's own Settings page. Hosts pass `@Environment(\.openURL)`.
    static func openSettings(using openURL: OpenURLAction) {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}

/// Shows `CYPermissionPrimerScreen` before a system prompt. A declined primer must not reach the OS.
/// The XCTest host cannot tap the screen, so it skips straight to the existing request.
@MainActor
enum CYPermissionSystemPrompt {
    private static var primed = Set<CYPermissionPromptKind>()

    static func notePrimed(_ kind: CYPermissionPromptKind) { primed.insert(kind) }

    static func precede(_ kind: CYPermissionPromptKind) async -> Bool {
        if primed.contains(kind) { return true }
        if suppressesInterface { return true }
        #if canImport(UIKit)
        let allowed = await CYPermissionPrimerWindow.shared.present(kind)
        if allowed { primed.insert(kind) }
        return allowed
        #else
        return true
        #endif
    }

    private static var suppressesInterface: Bool {
        let info = ProcessInfo.processInfo
        if info.environment["XCTestConfigurationFilePath"] != nil { return true }
        if info.environment["XCTestBundlePath"] != nil { return true }
        if info.environment["XCTestSessionIdentifier"] != nil { return true }
        return info.arguments.contains("-XCTest")
    }
}

#if canImport(UIKit)
@MainActor
final class CYPermissionPrimerWindow {
    static let shared = CYPermissionPrimerWindow()
    private var window: UIWindow?
    private var host: UIHostingController<AnyView>?
    private var current: CheckedContinuation<Bool, Never>?
    private var queue: [(CYPermissionPromptKind, CheckedContinuation<Bool, Never>)] = []

    func present(_ kind: CYPermissionPromptKind) async -> Bool {
        await withCheckedContinuation { continuation in
            queue.append((kind, continuation))
            drain()
        }
    }

    private func drain() {
        guard current == nil, !queue.isEmpty else { return }
        let next = queue.removeFirst()
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            // No window means the explanation was not shown, so the system prompt must not run.
            next.1.resume(returning: false)
            drain()
            return
        }
        current = next.1
        let screen = CYPermissionPrimerScreen(kind: next.0, onPrimary: { [weak self] in self?.finish(true) }, onSecondary: { [weak self] in self?.finish(false) })
        // Motion r2 R7: the same primer inside one sheet that resizes from a welcome card to the full explanation.
        let sheet = MotionR2PermissionSheetHost(kind: next.0, onPrimary: { [weak self] in self?.finish(true) }, onSecondary: { [weak self] in self?.finish(false) })
        let controller = UIHostingController(rootView: NativeR2Flags.motion2 ? AnyView(sheet) : AnyView(screen))
        // Motion r2: the sheet floats over the app (dimmed by the host view); the plain primer keeps its black page.
        controller.view.backgroundColor = NativeR2Flags.motion2 ? .clear : .black
        controller.overrideUserInterfaceStyle = .dark
        controller.view.accessibilityViewIsModal = true
        let window = UIWindow(windowScene: scene)
        window.rootViewController = controller
        window.windowLevel = .alert + 1
        window.backgroundColor = NativeR2Flags.motion2 ? .clear : .black
        // No transition. Reduce Motion and the ordinary path both appear at once.
        window.isHidden = false
        self.window = window
        self.host = controller
    }

    private func finish(_ allowed: Bool) {
        guard let continuation = current else { return }
        current = nil
        window?.isHidden = true
        window?.rootViewController = nil
        window = nil
        host = nil
        continuation.resume(returning: allowed)
        drain()
    }
}
#endif

#Preview("Permission · priming") {
    CYPermissionPrimer(step: .priming, locale: Locale(identifier: "en"), onPrimary: {}, onSecondary: {})
        .padding(CYSpacing.pageHorizontal)
        .frame(maxHeight: .infinity)
        .cyDomainPageBackground()
        .themeDomain(.player)
}
#Preview("Permission · denied zh") {
    CYPermissionPrimer(step: .denied, locale: Locale(identifier: "zh-Hans"), onPrimary: {}, onSecondary: {})
        .padding(CYSpacing.pageHorizontal)
        .frame(maxHeight: .infinity)
        .cyDomainPageBackground()
        .themeDomain(.player)
}
#Preview("Permission · camera") {
    CYPermissionPrimerScreen(kind: .camera, onPrimary: {}, onSecondary: {})
}
#Preview("Permission · notification zh") {
    CYPermissionPrimerScreen(kind: .notification, onPrimary: {}, onSecondary: {})
        .environment(\.locale, Locale(identifier: "zh-Hans"))
}
#Preview("Permission · photos") {
    CYPermissionPrimerScreen(kind: .photos, onPrimary: {}, onSecondary: {})
}
#Preview("Permission · photos denied zh") {
    CYPermissionPrimer(kind: .photos, denied: true, locale: Locale(identifier: "zh-Hans"), onPrimary: {}, onSecondary: {})
        .padding(CYSpacing.pageHorizontal)
        .frame(maxHeight: .infinity)
        .cyDomainPageBackground()
        .themeDomain(.player)
}
