import SwiftUI
import AuthenticationServices
import CryptoKit
import UIKit

/// `request.nonce` for Sign in with Apple: lowercase hex SHA-256 of the backend rawNonce (UTF-8).
/// The backend compares the identityToken `nonce` claim with exactly this value.
enum AppleLoginNonceHash {
    static func sha256Hex(_ rawNonce: String) -> String {
        SHA256.hash(data: Data(rawNonce.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// True system Apple button and authorization controller. Configuration defaults off
/// in the domain coordinator. No sign-in/account/capability is created by constructing
/// this view. Retained ticket + controller identity reject stale/duplicate callbacks.
@MainActor
struct AuthChannelAppleButton: UIViewRepresentable {
    @ObservedObject var model: AuthChannelModel
    /// Sign-in page: the agreement is not on record yet. The button stays the enabled system button (HIG, P33) and a tap
    /// asks for the agreement first instead of starting the authorization.
    var needsConsent = false
    var onConsentNeeded: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }
    func makeUIView(context: Context) -> ASAuthorizationAppleIDButton {
        let button = ASAuthorizationAppleIDButton(type: .signIn, style: colorScheme == .dark ? .white : .black)
        button.addTarget(context.coordinator, action: #selector(Coordinator.signIn(_:)), for: .touchUpInside)
        return button
    }
    func updateUIView(_ button: ASAuthorizationAppleIDButton, context: Context) {
        context.coordinator.model = model
        context.coordinator.needsConsent = needsConsent
        context.coordinator.onConsentNeeded = onConsentNeeded
        // Never greyed while offered (sweep 3348aa51f): busy taps are ignored in `signIn(_:)` and the progress row shows.
        button.isEnabled = model.coordinator.appleConfigurationVerified
        button.alpha = button.isEnabled ? 1 : 0.5
    }
    static func dismantleUIView(_ button: ASAuthorizationAppleIDButton, coordinator: Coordinator) {
        coordinator.cancel()
    }

    @MainActor
    final class Coordinator: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
        var model: AuthChannelModel
        var needsConsent = false
        var onConsentNeeded: (() -> Void)?
        private var controller: ASAuthorizationController?
        private var attempt: AuthChannelAppleAttempt?
        private var window: UIWindow?
        init(model: AuthChannelModel) { self.model = model }
        @objc func signIn(_ sender: ASAuthorizationAppleIDButton) {
            if needsConsent {
                onConsentNeeded?()
                return
            }
            guard model.canStart, controller == nil, let window = sender.window,
                  let attempt = model.coordinator.beginAppleAuthorization() else { return }
            self.window = window; self.attempt = attempt
            // Fetch the one-time rawNonce first (anti-replay). nil (older backend 404, refused route, network)
            // opens the sheet without a nonce; the backend accepts that while its nonce mode is shadow.
            Task { @MainActor [weak self] in
                guard let self else { return }
                let rawNonce = await self.model.coordinator.prepareAppleNonce(attempt)
                // Dismissed or cancelled while the nonce was in flight: the attempt is gone, open nothing.
                guard self.attempt == attempt, self.controller == nil else { return }
                // The coordinator cancelled or replaced this attempt while the nonce loaded: drop it, open no sheet.
                guard self.model.coordinator.canCompleteAppleAuthorization(attempt) else {
                    self.attempt = nil; self.window = nil
                    return
                }
                self.present(rawNonce: rawNonce)
            }
        }
        private func present(rawNonce: String?) {
            let request = ASAuthorizationAppleIDProvider().createRequest()
            // Match the source authorization scopes. identityToken plus, on the first authorization only,
            // the given/family name (P2-5) go to /api/login/apple; nothing is persisted on the device.
            request.requestedScopes = [.email, .fullName]
            if let rawNonce { request.nonce = AppleLoginNonceHash.sha256Hex(rawNonce) }
            let controller = ASAuthorizationController(authorizationRequests: [request])
            self.controller = controller
            controller.delegate = self
            controller.presentationContextProvider = self
            controller.performRequests()
        }
        func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
            // Set before performRequests and retained until completion/cancel.
            window ?? ASPresentationAnchor()
        }
        func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
            guard self.controller === controller, let attempt else { return }
            self.controller = nil; self.attempt = nil; window = nil
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let data = credential.identityToken,
                  let token = String(data: data, encoding: .utf8), !token.isEmpty else {
                model.coordinator.failAppleAuthorization(attempt, issue: .appleMissingCredential)
                return
            }
            // authorizationCode lets the backend obtain a revocable refresh token (account deletion, 5.1.1(v)).
            let code = credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
            model.exchangeApple(attempt, identityToken: token,
                                givenName: credential.fullName?.givenName, familyName: credential.fullName?.familyName,
                                authorizationCode: code)
        }
        func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
            guard self.controller === controller, let attempt else { return }
            self.controller = nil; self.attempt = nil; window = nil
            let cancelled = (error as? ASAuthorizationError)?.code == .canceled
            model.coordinator.failAppleAuthorization(attempt, issue: cancelled ? .appleIncomplete : .appleFailed)
        }
        func cancel() {
            let pending = controller
            let ticket = attempt
            controller = nil; attempt = nil
            // Invalidate the app operation before the controller's cancellation callback.
            if let ticket { model.coordinator.failAppleAuthorization(ticket, issue: .appleIncomplete) }
            pending?.cancel()
            window = nil
        }
    }
}
