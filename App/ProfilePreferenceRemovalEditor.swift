import SwiftUI

@MainActor struct ProfilePreferenceRemovalEditor: View {
    let edit: ProfileTextFieldEdit
    let cancel: () -> Void
    let confirm: ([Int]) -> Void
    private let original: [Int]?
    @State private var selection: [Int]
    init(edit: ProfileTextFieldEdit, cancel: @escaping () -> Void, confirm: @escaping ([Int]) -> Void) {
        self.edit = edit; self.cancel = cancel; self.confirm = confirm
        let values = ProfilePreferenceRemoval.selection(draft: edit.draft, snapshot: edit.snapshot)
        original = values; _selection = State(initialValue: values ?? [])
    }
    var body: some View {
        // Liquid Dark (std-refs): rows in one grouped dark card on the canvas, no default Form.
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Liquid.groupGap) {
                if let original {
                    if original.isEmpty {
                        CYLiquidEmptyState(systemImage: "tag.slash", title: "profile.preferenceRemoval.empty",
                                           titleIdentifier: "profile.preferenceRemoval.empty")
                    } else {
                        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                            CYGroupedCard {
                                ForEach(original, id: \.self) { id in
                                    row(id, original: original)
                                }
                            }
                            Text("profile.preferenceRemoval.hint")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text3)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, CYDS.Liquid.cardPadding)
                        }
                        VStack(spacing: CYDS.Space.x3) {
                            CYSecondaryButton("profile.preferenceRemoval.clear", destructive: true) { selection = [] }
                                .disabled(selection.isEmpty).accessibilityIdentifier("profile.preferenceRemoval.clear")
                            if selection != original {
                                Button("profile.preferenceRemoval.undoAll") { selection = original }
                                    .buttonStyle(.cy(.text, fullWidth: false))
                                    .accessibilityIdentifier("profile.preferenceRemoval.undoAll")
                            }
                        }
                    }
                } else {
                    Text("profile.preferenceRemoval.unavailable")
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityIdentifier("profile.preferenceRemoval.unavailable")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .cyLiquidCanvas()
        .appNavigationTitle("profile.preferenceRemoval.title").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("action.cancel", role: .cancel, action: cancel).accessibilityIdentifier("profile.preferenceRemoval.cancel")
            }
            ToolbarItem(placement: .confirmationAction) {
                CYTextPill("profile.fieldEdit.apply") { confirm(selection) }
                    .disabled(original == nil).accessibilityIdentifier("profile.preferenceRemoval.apply")
            }
        }
    }

    private func row(_ id: Int, original: [Int]) -> some View {
        HStack(spacing: CYDS.Space.x3) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if let name = edit.snapshot.preferenceNames[id] { Text(verbatim: name).foregroundStyle(CYDS.Tone.text) }
                else {
                    // Number only distinguishes rows whose name is missing.
                    Text("profile.preferenceRemoval.unknownName").foregroundStyle(CYDS.Tone.text)
                    Text(verbatim: "#\(id)").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            if selection.contains(id) {
                Button("profile.preferenceRemoval.remove", role: .destructive) { selection.removeAll { $0 == id } }
                    .foregroundStyle(CYDS.Tone.danger)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("profile.preferenceRemoval.remove.\(id)")
            } else {
                Button("profile.preferenceRemoval.restore") {
                    selection = original.filter { $0 == id || selection.contains($0) }
                }
                .foregroundStyle(CYDS.Tone.link)
                .frame(minHeight: 44)
                .accessibilityIdentifier("profile.preferenceRemoval.restore.\(id)")
            }
        }
        .buttonStyle(.plain)
        .frame(minHeight: CYDS.Liquid.rowHeight)
        .padding(.horizontal, CYDS.Liquid.cardPadding)
    }
}

struct ProfilePreferenceRemovalReview: View {
    let ids: [Int]
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("profile.preferenceRemoval.review")
            if ids.isEmpty { Text("profile.preferenceRemoval.empty") }
            else { Text(verbatim: ids.map { "#\($0)" }.joined(separator: ", ")) }
        }.accessibilityElement(children: .combine).accessibilityIdentifier("profile.preferenceRemoval.review")
    }
}
