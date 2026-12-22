import CheinDesign
import CheinRoute
import SwiftUI

// u3 · crew-diary previews: one per state (sample data is Debug-only).

#if DEBUG
private struct U3CrewDiaryPreview: View {
    @State var state: String

    var body: some View {
        CheinNavigationRoot {
            U3CrewDiaryPage(state: $state)
        }
        .preferredColorScheme(.dark)
    }
}

#Preview("crew-diary · normal") { U3CrewDiaryPreview(state: "normal") }
#Preview("crew-diary · friends") { U3CrewDiaryPreview(state: "friends") }
#Preview("crew-diary · empty") { U3CrewDiaryPreview(state: "empty") }
#Preview("crew-diary · empty-day") { U3CrewDiaryPreview(state: "empty-day") }
#Preview("crew-diary · not-sharing") { U3CrewDiaryPreview(state: "not-sharing") }
#Preview("crew-diary · consent") { U3CrewDiaryPreview(state: "consent") }
#Preview("crew-diary · photo-open") { U3CrewDiaryPreview(state: "photo-open") }
#Preview("crew-diary · loading") { U3CrewDiaryPreview(state: "loading") }
#Preview("crew-diary · signed-out") { U3CrewDiaryPreview(state: "signed-out") }
#Preview("crew-diary · AX5") {
    U3CrewDiaryPreview(state: "normal").environment(\.dynamicTypeSize, .accessibility5)
}
#endif
