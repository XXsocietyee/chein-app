import CheinDesign
import SwiftUI

extension View {
    /// A form whose submit found the session expired shows its signed-out state; its fields stay in the page's own state.
    /// Set `pending` to the state to come back to, and `resume` runs once when the person has signed in.
    public func cheinResumesAfterSignIn(_ pending: Binding<String?>, resume: @escaping (String) -> Void) -> some View {
        modifier(CheinSignInResume(pending: pending, resume: resume))
    }
}

private struct CheinSignInResume: ViewModifier {
    @Environment(\.cheinMe) private var me
    @Binding var pending: String?
    let resume: (String) -> Void

    func body(content: Content) -> some View {
        content.onChange(of: me != nil) { _, signedIn in
            guard signedIn, let state = pending else { return }
            pending = nil
            resume(state)
        }
    }
}
