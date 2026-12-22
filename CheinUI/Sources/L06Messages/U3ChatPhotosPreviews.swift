import SwiftUI
import CheinDesign
import CheinRoute

/// Previews for every state of chat-photos (sample data only; never shipped as live content).
#if DEBUG
@MainActor
struct U3ChatPhotosPreview: View {
    let state: String
    let params: [String: String]
    @StateObject private var session: L06Session
    @Environment(\.cheinLang) private var lang

    init(state: String, params: [String: String] = ["conversation": "c1"]) {
        self.state = state
        self.params = params
        _session = StateObject(wrappedValue: L06Session(pageID: "chat-photos", state: state, params: params))
    }

    var body: some View {
        CheinNavigationRoot {
            U3ChatPhotosView(route: L06Route(pageID: "chat-photos", state: state, params: params))
        }
        .environmentObject(session)
        .preferredColorScheme(.dark)
        .onAppear { session.lang = lang }
    }
}

#Preview("照片 · normal") { U3ChatPhotosPreview(state: "normal") }
#Preview("照片 · one") { U3ChatPhotosPreview(state: "one") }
#Preview("照片 · viewer") { U3ChatPhotosPreview(state: "viewer") }
#Preview("照片 · viewer from msg") { U3ChatPhotosPreview(state: "normal", params: ["conversation": "c1", "msg": "m-1-0"]) }
#Preview("照片 · saving") { U3ChatPhotosPreview(state: "saving") }
#Preview("照片 · saved") { U3ChatPhotosPreview(state: "saved") }
#Preview("照片 · save-denied") { U3ChatPhotosPreview(state: "save-denied") }
#Preview("照片 · empty") { U3ChatPhotosPreview(state: "empty") }
#Preview("照片 · loading") { U3ChatPhotosPreview(state: "loading") }
#Preview("照片 · error") { U3ChatPhotosPreview(state: "error") }
#Preview("照片 · offline") { U3ChatPhotosPreview(state: "offline") }
#Preview("照片 · local (no total)") { U3ChatPhotosPreview(state: "local") }
#Preview("照片 · AX5") { U3ChatPhotosPreview(state: "normal").environment(\.dynamicTypeSize, .accessibility5) }
#Preview("照片 · English") { U3ChatPhotosPreview(state: "normal").environment(\.cheinLang, .en) }
#endif
