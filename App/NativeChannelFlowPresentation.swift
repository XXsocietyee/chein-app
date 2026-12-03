import SwiftUI

/// S03 presentation only. These views do not hold access, requests or recovery state.
private struct NativeChannelFlowPageStyle: ViewModifier {
    @Environment(\.themeDomain) private var domain
    func body(content: Content) -> some View {
        content
            .cyText(.body)
            .tint(Theme.Color.accent(in: domain))
            .scrollDismissesKeyboard(.interactively)
            .navigationBarTitleDisplayMode(.inline)
            .themeDomain(.player)
            .preferredColorScheme(.dark)
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .cyTransparentEdgeNav()
    }
}

extension View {
    func nativeChannelFlowPage() -> some View { modifier(NativeChannelFlowPageStyle()) }
    func nativeChannelFlowAction() -> some View {
        buttonStyle(.cy(.primary))
    }
}

/// Existing state text with a semantic icon and room for accessibility-size text.
struct NativeChannelFlowNotice: View {
    let title: Text
    var message: Text? = nil
    var symbol: String = "info.circle"
    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.s3) {
            Image(systemName: symbol).foregroundStyle(CYDS.Tone.text2).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.s2) {
                title.cyText(.sectionTitle).foregroundStyle(CYDS.Tone.text)
                if let message { message.font(.subheadline).foregroundStyle(CYDS.Tone.text2) }
            }.fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Theme.Space.s2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
