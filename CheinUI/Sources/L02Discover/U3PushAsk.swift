import SwiftUI
import CheinDesign
import CheinAssets
#if canImport(UserNotifications)
import UserNotifications
#endif

// u3b · push-ask (handoff/u3b/push.md, drawing push.html column 1, prototype pages/zzzzzz-u3/push.js).
// Asked once per account, 0.8 s after a sign-up or purchase succeeded: a sample of the first real notification drops in
// at the top and stays; a small system sheet asks 开始前叫你一声 / 还有退款、报名和新消息。 打开通知 shows the system's own
// question (no fake permission dialog); 以后再说 or a swipe down closes. Never asked again by us, never when the system
// already answered, never in the middle of a game. No haptic on the ask.
// Rules live in U3PushModel.swift (Core-free, unit-tested). The app root hosts this with `.u3PushAskHost(account:)`;
// the success page only posts `U3PushAskPolicy.successNotification` (see the PR's shared entries).

// MARK: - System permission (UserNotifications), behind a protocol for previews

@MainActor protocol U3PushAuthorizing {
    func status() async -> U3PushSystemStatus
    /// Shows the system's own question. Returns whether notifications are now allowed.
    func request() async -> Bool
}

#if canImport(UserNotifications)
struct U3PushSystemAuthorizer: U3PushAuthorizing {
    func status() async -> U3PushSystemStatus {
        let value = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        if value == .notDetermined { return .notDetermined }
        if value == .denied { return .denied }
        if value == .authorized { return .authorized }
        if value == .provisional { return .provisional }
        // `.ephemeral` (App Clips) and any future status: the system has answered, so we never ask.
        return .ephemeral
    }

    func request() async -> Bool {
        let options: UNAuthorizationOptions = [.alert, .sound, .badge, .providesAppNotificationSettings]
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: options)) ?? false
    }
}
#endif

/// Previews and the review host: a fixed answer, no system call.
struct U3PushFixedAuthorizer: U3PushAuthorizing {
    var current: U3PushSystemStatus = .notDetermined
    var answer = true
    func status() async -> U3PushSystemStatus { current }
    func request() async -> Bool { answer }
}

// MARK: - Copy

enum U3PushCopy {
    static let askTitle = CheinCopy(zh: "开始前叫你一声", en: "We’ll ping you before it starts")
    static let askDetail = CheinCopy(zh: "还有退款、报名和新消息。", en: "Plus refunds, sign-ups and new messages.")
    static let allow = CheinCopy(zh: "打开通知", en: "Turn on notifications")
    static let later = CheinCopy(zh: "以后再说", en: "Not now")
    static let sampleLabel = CheinCopy(zh: "通知示例", en: "Sample notification")
    static let now = CheinCopy(zh: "现在", en: "now")
}

// MARK: - The sheet

/// The card in the drawing: title, one line, white 打开通知, plain 以后再说. Sized to its content.
struct U3PushAskSheet: View {
    @Environment(\.cheinLang) private var lang
    let busy: Bool
    let allow: () -> Void
    let later: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Text(U3PushCopy.askTitle.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(U3PushCopy.askDetail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                Button(action: allow) {
                    Text(U3PushCopy.allow.text(lang))
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(busy)
                .padding(.top, 22)
                Button(action: later) {
                    Text(U3PushCopy.later.text(lang))
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                }
                .buttonStyle(CheinButtonStyle(.text, fullWidth: true))
                .disabled(busy)
                .padding(.top, 4)
            }
            .padding(.horizontal, 18)
            .padding(.top, 26)
            .padding(.bottom, 18)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

// MARK: - The host

extension View {
    /// Hosted once at the app root. Listens for the success page, waits 0.8 s, checks every rule, then asks.
    /// Off while the push contract is off (release until the server PR is live): nothing to promise yet.
    @MainActor public func u3PushAskHost(account: Int?, inGame: Bool = false) -> some View {
        modifier(U3PushAskHost(account: account, inGame: inGame, store: U3PushAskDefaultsStore(), authorizer: U3PushAskHost.systemAuthorizer))
    }
}

struct U3PushAskHost: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    let account: Int?
    let inGame: Bool
    let store: U3PushAskStore
    let authorizer: U3PushAuthorizing
    var enabled: Bool = U3PushCapability.serverContract
    /// Previews start already asking.
    var startsPresented = false

    @State private var presented = false
    @State private var showsSample = false
    /// The success page's own event (`event` in the note); no sample when it sent none.
    @State private var sample: U3PushSample?
    @State private var busy = false
    @State private var pending: Task<Void, Never>?
    @State private var sheetHeight: CGFloat = 300

    @MainActor static var systemAuthorizer: U3PushAuthorizing {
        #if canImport(UserNotifications)
        U3PushSystemAuthorizer()
        #else
        U3PushFixedAuthorizer(current: .denied)
        #endif
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if showsSample, let sample {
                    U3PushNotificationCard(sample: sample)
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(U3PushCopy.sampleLabel.text(lang))
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
            .sheet(isPresented: $presented, onDismiss: closeSample) {
                U3PushAskSheet(busy: busy, allow: allow, later: { presented = false })
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheetHeight = max($0, 200) }
                    .presentationDetents([.height(sheetHeight)])
                    .presentationCornerRadius(CheinRadius.sheet)
                    .presentationBackground(CheinColor.sheet)
                    // The drawing has no dimming: the success page and the sample stay in view.
                    .presentationBackgroundInteraction(.enabled)
                    .preferredColorScheme(.dark)
            }
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name(U3PushAskPolicy.successNotification))) { note in
                consider(note)
            }
            .onAppear { if startsPresented { sample = U3PushSamples.start(state: "ask"); show() } }
            .onDisappear { pending?.cancel() }
    }

    private func consider(_ note: Notification) {
        guard enabled else { return }
        let moment: U3PushAskMoment = (note.userInfo?["moment"] as? String) == "signedUp" ? .signedUp : .bought
        let event = (note.userInfo?["event"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let body = U3PushDisplay.startBody(when: note.userInfo?["when"] as? String ?? "", place: note.userInfo?["detail"] as? String)
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(U3PushAskPolicy.delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            let system = await authorizer.status()
            guard !Task.isCancelled,
                  U3PushAskPolicy.shouldAsk(account: account, moment: moment, system: system, inGame: inGame, store: store),
                  let account else { return }
            U3PushAskPolicy.recordShown(account: account, store: store)
            // Its own event and time, or no sample at all.
            sample = nil
            if let event, let body {
                sample = U3PushSamples.start(event: CheinCopy(zh: event, en: event), body: CheinCopy(zh: body.zh, en: body.en))
            }
            show()
        }
    }

    private func show() {
        presented = true
        // The sample drops in once with a spring and stays. Reduce Motion: a fade.
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.pop) { showsSample = true }
    }

    private func allow() {
        busy = true
        Task { @MainActor in
            _ = await authorizer.request() // the system's own question; its answer is final either way
            busy = false
            presented = false
        }
    }

    private func closeSample() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.sheet) { showsSample = false }
    }
}

// MARK: - Previews (one per state)

#if DEBUG
private struct U3PushAskPreview: View {
    let asked: Bool
    var lang: CheinLang = .zh
    var body: some View {
        U3PushSuccessBackdrop()
            .modifier(U3PushAskHost(account: 1, inGame: false,
                                    store: U3PushAskMemoryStore(asked: asked ? [1] : []),
                                    authorizer: U3PushFixedAuthorizer(),
                                    enabled: true, startsPresented: !asked))
            .environment(\.cheinLang, lang)
            .preferredColorScheme(.dark)
    }
}

/// Stand-in for the quiet success page behind the ask (drawing: p21 under a black fade).
private struct U3PushSuccessBackdrop: View {
    var body: some View {
        Color.black
            .overlay(alignment: .top) {
                CheinPicture("club_apply_hero.jpg")
                    .containerRelativeFrame(.vertical) { height, _ in height * 0.62 }
                    .clipped()
                    .overlay { LinearGradient(colors: [.black.opacity(0.2), .black], startPoint: .top, endPoint: .bottom) }
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

#Preview("push-ask · ask") { U3PushAskPreview(asked: false) }
#Preview("push-ask · ask-denied-before (nothing shown)") { U3PushAskPreview(asked: true) }
#Preview("push-ask · English") { U3PushAskPreview(asked: false, lang: .en) }
#Preview("push-ask · AX5") { U3PushAskPreview(asked: false).dynamicTypeSize(.accessibility5) }
#endif
