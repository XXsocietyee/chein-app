import SwiftUI

// G06 acquisition-only extraction of the original presentation helpers. No authority or request state.
struct CityAcquisitionPageStyle: ViewModifier {
    @Environment(\.themeDomain) private var domain
    func body(content: Content) -> some View {
        content
            .cyText(.body)
            .foregroundStyle(Theme.Color.textPrimary(in: domain))
            .tint(Theme.Color.accent(in: domain))
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.Color.bgPage(in: domain))
    }
}

struct CityAcquisitionMetadataRow: View {
    let label: Text
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s1) {
            label.cyText(.label).foregroundStyle(.secondary)
            Text(verbatim: value).cyText(.body, monospacedDigit: true)
                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct CityAcquisitionPrimaryAction: ViewModifier {
    var destructive = false
    func body(content: Content) -> some View {
        // v3 §5: the white primary capsule, or the red destructive one.
        content.buttonStyle(.cy(destructive ? CYButtonVariant.destructive : .primary))
    }
}

struct CityAcquisitionSecondaryAction: ViewModifier {
    func body(content: Content) -> some View {
        content.buttonStyle(.cy(.secondary, fullWidth: false))
    }
}

struct CityAcquisitionCard<Content: View>: View {
    @Environment(\.themeDomain) private var domain
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s3) { content }
            .padding(Theme.Space.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Color.bgSurface(in: domain), in: RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous))
    }
}
