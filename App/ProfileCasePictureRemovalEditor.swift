import SwiftUI

/// All-image removal stays available; optional position selection only removes from the original snapshot.
@MainActor struct ProfileCasePictureRemovalEditor: View {
    let edit: ProfileTextFieldEdit
    let savedPreview: (() -> AnyView)?
    let cancel: () -> Void
    let confirm: (Bool) -> Void
    let reader: (any RetainedPublicImageReading)?
    let confirmSubset: (([Int]) -> Void)?
    @State private var retainedIndices: [Int]
    private var originalIndices: [Int] { imageCount <= 100 ? Array(0..<imageCount) : [] }
    private var permitsSubset: Bool {
        confirmSubset != nil && imageCount <= 100 && (try? ProfileCasePictureSubset(source: edit.snapshot.casePics,
            retainedIndices: originalIndices)) != nil
    }
    @State private var removes: Bool
    private var imageCount: Int { ProfileCasePortfolio(casePics: edit.snapshot.casePics).imageCount }
    init(edit: ProfileTextFieldEdit, reader: (any RetainedPublicImageReading)? = nil, savedPreview: (() -> AnyView)? = nil, cancel: @escaping () -> Void, confirm: @escaping (Bool) -> Void, confirmSubset: (([Int]) -> Void)? = nil) {
        self.savedPreview = savedPreview
        self.edit = edit; self.cancel = cancel; self.confirm = confirm
        self.reader = reader; self.confirmSubset = confirmSubset
        let count = ProfileCasePortfolio(casePics: edit.snapshot.casePics).imageCount
        _retainedIndices = State(initialValue: edit.draft.casePictureSubset?.retainedIndices
            ?? (count <= 100 ? Array(0..<count) : []))
        _removes = State(initialValue: edit.draft.removesCasePictures)
    }
    var body: some View {
        // Liquid Dark (std-refs §6): grouped dark cards on the glow canvas instead of a default Form; spacing, not
        // dividers, separates the rows.
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x6) {
                if let savedPreview { CYGroupedCard { savedPreview().padding(.horizontal, CYDS.Space.x4) } }
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    CYGroupedCard {
                        CYCardRow(systemImage: "photo.on.rectangle", title: "profile.caseRemoval.count") {
                            Text(verbatim: String(imageCount))
                                .cyText(.bodyCompact, monospacedDigit: true)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("profile.caseRemoval.count")
                        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                            if imageCount == 0 {
                                Text("profile.caseRemoval.empty")
                                    .cyText(.bodyCompact)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .accessibilityIdentifier("profile.caseRemoval.empty")
                            } else if removes {
                                Label("profile.caseRemoval.staged", systemImage: "photo.stack")
                                    .cyText(.bodyCompact)
                                    .accessibilityIdentifier("profile.caseRemoval.staged")
                                Button("profile.caseRemoval.restore") { removes = false; retainedIndices = originalIndices }
                                    .buttonStyle(.cy(.secondary))
                                    .accessibilityIdentifier("profile.caseRemoval.restore")
                            } else {
                                Text("profile.caseRemoval.explanation")
                                    .cyText(.bodyCompact)
                                    .foregroundStyle(CYDS.Tone.text2)
                                    .fixedSize(horizontal: false, vertical: true)
                                Button("profile.caseRemoval.remove", role: .destructive) { removes = true }
                                    .buttonStyle(.cy(.destructive))
                                    .accessibilityIdentifier("profile.caseRemoval.remove")
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CYDS.Space.x4)
                        .padding(.vertical, CYDS.Space.x2)
                    }
                    Text("profile.caseRemoval.hint")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CYDS.Space.x4)
                }
                if !removes, imageCount > 0, permitsSubset {
                    VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                        Text("profile.caseSubset.choose")
                            .cyText(.label)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.x4)
                            .accessibilityAddTraits(.isHeader)
                        CYGroupedCard {
                            CYCardRow(systemImage: nil, title: "profile.caseSubset.remaining") {
                                Text(verbatim: String(retainedIndices.count))
                                    .cyText(.bodyCompact, monospacedDigit: true)
                                    .foregroundStyle(CYDS.Tone.text2)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("profile.caseSubset.remaining")
                            ForEach(originalIndices, id: \.self) { index in
                                Toggle(isOn: Binding(get: { retainedIndices.contains(index) }, set: { keep in
                                    if keep { retainedIndices = Array(Set(retainedIndices + [index])).sorted() }
                                    else { retainedIndices.removeAll { $0 == index } }
                                })) {
                                    LabeledContent("profile.caseSubset.originalImage", value: String(index + 1))
                                        .cyText(.bodyCompact)
                                }
                                .padding(.horizontal, CYDS.Space.x4)
                                .frame(minHeight: CYLiquid.rowHeight)
                                .accessibilityIdentifier("profile.caseSubset.keep.\(index)")
                            }
                            if let reader {
                                NativeMediaGalleryEntry(sources: ProfileCasePortfolio(casePics: edit.snapshot.casePics).images,
                                    scope: edit.id, titleKey: "profile.case.images", reader: reader)
                                    .padding(.horizontal, CYDS.Space.x4)
                                    .padding(.vertical, CYDS.Space.x2)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .cyLiquidCanvas()
        .appNavigationTitle("profile.caseRemoval.title").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("action.cancel", role: .cancel, action: cancel).accessibilityIdentifier("profile.caseRemoval.cancel")
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("profile.fieldEdit.apply") {
                    if !removes, permitsSubset, let confirmSubset { confirmSubset(retainedIndices) }
                    else { confirm(removes) }
                }.accessibilityIdentifier("profile.caseRemoval.apply")
            }
        }
    }
}
