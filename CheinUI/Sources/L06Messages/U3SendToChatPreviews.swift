#if DEBUG
import SwiftUI
import CheinDesign

// u3 · 12-22 send-to-chat: one #Preview per state of handoff/u3b/send-to-chat.md (+ loading and load error).

enum U3SendToChatPreviewState: String, CaseIterable {
    case normal, pickedOne, pickedSeveral, searching, noResult, sending, partFailed, signedOut, noChats, offline, loading, loadFailed

    @MainActor
    func model() -> U3SendToChatModel {
        let recent = U3SendToChatSamples.recent
        let several = ["u3-ayou", "u3-waitan", "u3-linye"]
        switch self {
        case .signedOut:
            return U3SendToChatModel(item: U3SendToChatSamples.theme, data: U3SendToChatSampleData(signedIn: false))
        case .loading:
            return U3SendToChatModel(item: U3SendToChatSamples.theme, data: U3SendToChatSampleData(stall: true))
        default:
            break
        }
        let model = U3SendToChatModel(item: self == .offline ? U3SendToChatSamples.event : U3SendToChatSamples.theme,
                                      data: U3SendToChatSampleData(offline: self == .offline))
        switch self {
        case .normal:
            model.previewSeed(phase: .ready, recent: recent)
        case .pickedOne:
            model.previewSeed(phase: .ready, recent: recent, picked: ["u3-ayou"])
        case .pickedSeveral:
            model.previewSeed(phase: .ready, recent: recent, picked: several)
        case .searching:
            let found = (U3SendToChatSamples.recent + U3SendToChatSamples.more).filter { $0.name.contains("林") && !$0.requestsOnly }
            model.previewSeed(phase: .ready, recent: recent, query: "林", results: found)
        case .noResult:
            model.previewSeed(phase: .ready, recent: recent, query: "老码头")
        case .sending:
            model.previewSeed(phase: .ready, recent: recent, picked: several,
                              deliveries: Dictionary(uniqueKeysWithValues: several.map { ($0, U3SendToChatDelivery.sending) }), sending: true)
        case .partFailed:
            model.previewSeed(phase: .ready, recent: recent, picked: ["u3-linye"], deliveries: ["u3-linye": .failed], note: "周六走这条？")
        case .noChats:
            model.previewSeed(phase: .noChats, recent: [])
        case .offline:
            model.previewSeed(phase: .ready, recent: recent, picked: ["u3-ayou"], offline: true)
        case .loadFailed:
            model.previewSeed(phase: .failed, recent: [])
        case .signedOut, .loading:
            break
        }
        return model
    }

    var searchShown: Bool { self == .searching || self == .noResult }
}

private struct U3SendToChatPreview: View {
    let state: U3SendToChatPreviewState
    @State private var shown = true

    var body: some View {
        CheinColor.ground
            .ignoresSafeArea()
            .sheet(isPresented: $shown) {
                U3SendToChatSheet(model: state.model(), searchShown: state.searchShown, onSent: {}, onCopied: {})
                    .cheinPresentation(.tall)
            }
            .preferredColorScheme(.dark)
    }
}

#Preview("normal") { U3SendToChatPreview(state: .normal) }
#Preview("picked one") { U3SendToChatPreview(state: .pickedOne) }
#Preview("picked several") { U3SendToChatPreview(state: .pickedSeveral) }
#Preview("searching") { U3SendToChatPreview(state: .searching) }
#Preview("no result") { U3SendToChatPreview(state: .noResult) }
#Preview("sending") { U3SendToChatPreview(state: .sending) }
#Preview("part failed") { U3SendToChatPreview(state: .partFailed) }
#Preview("signed out") { U3SendToChatPreview(state: .signedOut) }
#Preview("no chats") { U3SendToChatPreview(state: .noChats) }
#Preview("offline") { U3SendToChatPreview(state: .offline) }
#Preview("loading") { U3SendToChatPreview(state: .loading) }
#Preview("load failed") { U3SendToChatPreview(state: .loadFailed) }
#Preview("AX5 picked several") {
    U3SendToChatPreview(state: .pickedSeveral)
        .environment(\.dynamicTypeSize, .accessibility5)
}
#endif
