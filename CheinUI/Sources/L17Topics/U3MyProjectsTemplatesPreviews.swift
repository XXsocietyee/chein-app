import SwiftUI
import CheinDesign

// MARK: - my-projects › 模板 (u3): previews, one per state

#if DEBUG
private struct U3MyProjectsTemplatesPreviewHost: View {
    @State private var session: L17Session

    init(_ state: String) {
        _session = State(initialValue: L17Session(pageState: state))
    }

    var body: some View {
        ScrollView {
            U3MyProjectsTemplatesPane(session: $session)
                .padding(.bottom, CheinSpace.sectionTop)
        }
        .background { CheinColor.ground.ignoresSafeArea() }
        .preferredColorScheme(.dark)
    }
}

private struct U3MyProjectsTemplatesRedirectPreviewHost: View {
    @State private var session = L17Session(pageState: "normal")

    var body: some View {
        U3MyProjectsTemplatesRedirect(session: $session)
            .preferredColorScheme(.dark)
    }
}

#Preview("模板 · list (templates)") { U3MyProjectsTemplatesPreviewHost("templates") }
#Preview("模板 · tpl-loading") { U3MyProjectsTemplatesPreviewHost("tpl-loading") }
#Preview("模板 · tpl-error") { U3MyProjectsTemplatesPreviewHost("tpl-error") }
#Preview("模板 · tpl-denied") { U3MyProjectsTemplatesPreviewHost("tpl-denied") }
#Preview("模板 · empty") { U3MyProjectsTemplatesPreviewHost("empty") }
#Preview("模板 · refreshing") { U3MyProjectsTemplatesPreviewHost("refreshing") }
#Preview("模板 · AX5") {
    U3MyProjectsTemplatesPreviewHost("templates")
        .dynamicTypeSize(.accessibility5)
}
#Preview("模板 · English") {
    U3MyProjectsTemplatesPreviewHost("templates")
        .environment(\.cheinLang, .en)
}
#Preview("my-templates → 我的项目 › 模板") { U3MyProjectsTemplatesRedirectPreviewHost() }
#Preview("my-projects page · templates") {
    L17TopicsScreen(pageID: "my-projects", state: "templates")
        .preferredColorScheme(.dark)
}
#Preview("审核记录 · rejected") {
    U3MyProjectsTemplatesAuditSheet(row: U3MyProjectsTemplatesFixtures.games[6]) { _ in }
        .preferredColorScheme(.dark)
}
#Preview("审核记录 · 广场已下架") {
    U3MyProjectsTemplatesAuditSheet(row: U3MyProjectsTemplatesFixtures.games[8]) { _ in }
        .preferredColorScheme(.dark)
}
#endif
