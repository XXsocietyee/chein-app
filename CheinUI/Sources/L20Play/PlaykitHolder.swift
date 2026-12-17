import SwiftUI

/// Mis-entry for `/pages/playkit/index/index`. No hosted route; 返回 leaves the page.
struct PlaykitHolderPage: View {
    @EnvironmentObject private var session: L20Session

    @ViewBuilder var body: some View {
        PlayScreen(navTitle: "") {
            StateBox(system: "exclamationmark.triangle", title: "页面不存在", action: "返回") {
                session.back()
            }
        }
    }
}
