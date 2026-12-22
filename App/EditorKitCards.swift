import SwiftUI

// Design hand-off r1 · Editor/Card, Editor/Card Footer, Editor/Section Bar, Editor/Save Chip,
// Editor/Step Bar and Editor/Bottom Bar (CF-17, CF-22, CF-44, CF-47, CF-48, CF-58).

/// `Editor/Save Chip`: a 12 pt icon plus two characters; detail (本机 / 云端 times) in a popover on tap (CF-22).
struct EditorSaveChip: View {
    let state: EditorSaveState
    var detail: Text? = nil
    @State private var showsDetail = false
    @Environment(\.cyPalette) private var palette
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        Button { if detail != nil { showsDetail = true } } label: {
            HStack(spacing: 4) {
                Image(systemName: state.symbol)
                    .font(.caption.weight(.bold))
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
                EditorKitText.text(state.key).cyText(.bodyMedium)
            }
            .foregroundStyle(state.usesErrorColour ? palette.danger : palette.textSecondary)
            .padding(.horizontal, CYSpacing.s2_5)
            .padding(.vertical, 5)
            .background(Capsule(style: .continuous).fill(state.usesErrorColour ? palette.dangerSoft : palette.brandSoft))
            .editorHitTarget()
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : CYMotion.press, value: state)
        .accessibilityLabel(EditorKitText.text(state.key))
        .accessibilityIdentifier("editorKit.saveChip")
        .popover(isPresented: $showsDetail) {
            (detail ?? Text(verbatim: EditorUnknown.dash))
                .cyText(.bodyCompact)
                .padding(CYSpacing.md)
                .presentationCompactAdaptation(.popover)
        }
    }
}

