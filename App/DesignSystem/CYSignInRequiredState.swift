import SwiftUI

/// k60-states F21 (MP cy-empty no-permission · 登录): the one signed-out / session-expired state for a player page.
/// System `ContentUnavailableView` with the page's own words and a single 登录 / Sign in action. The action opens the
/// root sign-in sheet over the page (P-004, the player stays where they were); a host without the root sheet falls
/// back to the 我的 tab; with neither, no button is drawn (no dead control, OWNER RULE 2).
/// Replaces "请重新登录" text-only notes that left a signed-out player at a dead end.
@MainActor struct CYSignInRequiredState: View {
    let identifier: String
    var title: Text = Text("profile.signInRequired")
    var detail: Text? = nil
    var systemImage: String = "person.crop.circle.badge.exclamationmark"
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch

    var body: some View {
        ContentUnavailableView {
            Label {
                title
            } icon: {
                Image(systemName: systemImage)
            }
        } description: {
            if let detail { detail }
        } actions: {
            if let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) {
                Button(action: signIn) {
                    Text("mp.common.signIn")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier(identifier + ".action")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}
