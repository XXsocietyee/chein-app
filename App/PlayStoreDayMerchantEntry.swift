import SwiftUI

@MainActor struct PlayStoreDayMerchantDestination: View {
    let nodeID: Int
    let make: (Int) -> PlayStoreDayCoordinator?
    let makeExternalMaps: (@MainActor () -> PlatformExternalMaps)?
    let mediaScope: UUID
    @State private var model: PlayStoreDayCoordinator?
    @State private var resolved = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Group {
            if let model { PlayStoreDayMerchantView(model: model, makeExternalMaps: makeExternalMaps, mediaScope: mediaScope) }
            else if resolved {
                // N-4: a store link that cannot open still offers 返回 (back to the play page that pushed it).
                CYEmptyState(systemImage: "link", "mp.common.linkExpired", messageIdentifier: "playStoreDay.linkExpired",
                             actionTitle: "action.back", actionIdentifier: "playStoreDay.linkExpired.back", action: { dismiss() })
                    .frame(maxHeight: .infinity)
            }
            else { ProgressView() }
        }
        .onAppear { guard !resolved else { return }; model = make(nodeID); resolved = true }
        .onDisappear { model?.invalidate() }
    }
}
