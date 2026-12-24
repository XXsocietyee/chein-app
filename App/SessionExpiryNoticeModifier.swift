import SwiftUI

extension SessionExpiryNoticeContext {
    @MainActor init(session: AppSession) {
        self.init(session: session.authChannelSnapshot, errorKey: session.errorKey,
                  savedSignInRefused: session.savedSignInRefusedAtLaunch)
    }
}

/// Native counterpart of the mini-program's 登录已过期，请重新进入 after a failed silent relogin:
/// one alert on the expiry transition, offering sign-in again or guest browsing.
@MainActor private struct SessionExpiryNoticeModifier: ViewModifier {
    @ObservedObject var session: AppSession
    let onContinueAsGuest: () -> Void
    @State private var presentation = SessionExpiryPresentationState()
    private var current: SessionExpiryNoticeContext { .init(session: session) }

    func body(content: Content) -> some View {
        content
            .onAppear { observe(current) }
            .onChange(of: current) { _, value in observe(value) }
            .overlay {
                if let value = presentation.active {
                    SessionExpiryPresentationOwner(session: session, presentation: $presentation, value: value)
                        .id(value.id)
                }
            }
    }
    private func observe(_ current: SessionExpiryNoticeContext) {
        if presentation.observe(current) { onContinueAsGuest() }
    }
}

/// Keep this presenter stable when the same prompt advances to sign-in. Every binding
/// callback retains its original UUID, so late dismissal cannot clear a later recovery.
@MainActor private struct SessionExpiryPresentationOwner: View {
    @Environment(\.locale) private var locale
    @ObservedObject var session: AppSession
    @Binding var presentation: SessionExpiryPresentationState
    let value: SessionExpiryPrompt
    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .cyRevolutConfirmModal(
                isPresented: Binding(get: { presentation.prompt == value }, set: { visible in
                    if !visible { presentation.dismissPrompt(value) }
                }),
                title: String(localized: LocalizedStringResource("authEntry.expiry.title", table: "AuthEntry", locale: locale)),
                message: String(localized: LocalizedStringResource("authEntry.expiry.message", table: "AuthEntry", locale: locale)),
                primaryTitle: String(localized: LocalizedStringResource("authEntry.expiry.signIn", table: "AuthEntry", locale: locale)),
                secondaryTitle: String(localized: LocalizedStringResource("authEntry.expiry.browse", table: "AuthEntry", locale: locale)),
                onPrimary: {
                    _ = presentation.beginSignIn(value, current: .init(session: session))
                },
                onSecondary: {
                    presentation.dismissPrompt(value)
                }
            )
            .cySheet(isPresented: Binding(get: { presentation.signIn == value }, set: { visible in
                if !visible { presentation.dismissSignIn(value) }
            })) { LoginView(intent: .player).environmentObject(session) }
    }
}

extension View {
    @MainActor func sessionExpiryNotice(session: AppSession, onContinueAsGuest: @escaping () -> Void) -> some View {
        modifier(SessionExpiryNoticeModifier(session: session, onContinueAsGuest: onContinueAsGuest))
    }
}
