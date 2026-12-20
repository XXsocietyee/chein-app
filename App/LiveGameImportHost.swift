import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Live 导入游戏 page opened from 发布 → 导入游戏. The library lists installed games; the plus menu
/// opens the native import sheet for a link, a package, or an AR model.
@MainActor struct LiveGameImportHost: View {
    @ObservedObject var session: AppSession
    @State private var store = ExternalGameStore()

    var body: some View {
        ScrollView {
            ExternalGameLibrarySection(store: store, session: ExternalGameSessionRead.bridge(session))
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
        }
        .navigationTitle(Text(verbatim: W8Text.t("导入游戏", "Import Game")))
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("gameImport.live")
        .environment(\.externalGameSession, ExternalGameSessionRead.bridge(session))
    }
}
