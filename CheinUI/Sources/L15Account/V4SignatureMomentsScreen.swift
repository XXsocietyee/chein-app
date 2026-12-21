import CheinDesign
import SwiftUI

/// Isolated Debug gallery for the four signature moments (initiative B).
struct V4SignatureMomentsScreen: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        List {
            NavigationLink {
                V4StampEarnedMoment()
            } label: {
                Label(V4MomentsCopy.stamp.text(lang), systemImage: "seal.fill")
            }
            .accessibilityIdentifier("v4.moments.stamp")

            NavigationLink {
                V4RunFinishedMoment()
            } label: {
                Label(V4MomentsCopy.finish.text(lang), systemImage: "flag.checkered")
            }
            .accessibilityIdentifier("v4.moments.finish")

            NavigationLink {
                V4FogLiftingMoment()
            } label: {
                Label(V4MomentsCopy.fog.text(lang), systemImage: "cloud.fog.fill")
            }
            .accessibilityIdentifier("v4.moments.fog")

            NavigationLink {
                V4TeamJoinedMoment()
            } label: {
                Label(V4MomentsCopy.team.text(lang), systemImage: "person.3.fill")
            }
            .accessibilityIdentifier("v4.moments.team")
        }
        .navigationTitle(V4MomentsCopy.title.text(lang))
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
        .accessibilityIdentifier("v4.moments")
        .modifier(V4AppearanceFollow())
    }
}

private struct V4AppearanceFollow: ViewModifier {
    func body(content: Content) -> some View {
        if V4Review1219.followsSystemAppearance {
            content.preferredColorScheme(nil)
        } else {
            content
        }
    }
}

#if os(iOS) || os(macOS)
#Preview("moments") {
    NavigationStack { V4SignatureMomentsScreen() }
        .environment(\.cheinLang, .zh)
}
#endif
