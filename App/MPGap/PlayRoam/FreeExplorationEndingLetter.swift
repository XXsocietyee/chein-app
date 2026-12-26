import SwiftUI

/// mp-journey r3: MP `pages/play/index` 终章结局信 (`.ending`, mode 2): 你的城市故事 · opener · one block per stop
/// (第 N 步 · name, then its line). Shown only when the ending has visible words (MP `hasVisibleContent`).
@MainActor struct FreeExplorationEndingLetter: View {
    let ending: PlayEndingDocument
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.dynamicTypeSize) private var typeSize
    /// MP index.wxml:1668 保存足迹卡: the letter drawn as one image, handed to the share sheet (which offers 存储图像).
    @State private var footprintCard: Image?

    nonisolated static func hasVisibleContent(_ ending: PlayEndingDocument) -> Bool {
        if !ending.opener.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        return ending.fragments.contains { fragment in
            !fragment.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !(fragment.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: CYDS.Space.x6) {
                    letterHeader
                    if !ending.fragments.isEmpty {
                        VStack(spacing: CYDS.Space.x4) {
                            ForEach(ending.fragments) { fragment in
                                fragmentCard(fragment)
                            }
                        }
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x5)
                .padding(.bottom, CYDS.Space.x8)
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .navigationTitle(Text("playFree.ending.title"))
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("action.done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomActions
            }
        }
        .accessibilityIdentifier("playFree.ending.letter")
        .task(id: ending) { renderFootprintCard() }
    }

    private var letterHeader: some View {
        VStack(spacing: CYDS.Space.x4) {
            Text("playFree.ending.title")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Divider()
                .frame(maxWidth: 72)
            if !ending.opener.isEmpty {
                Text(verbatim: ending.opener)
                    .cyText(.pageTitle)
                    .cyLookTitle()
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYDS.Space.x4)
    }

    private func fragmentCard(_ fragment: PlayEndingDocument.Fragment) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("playFree.ending.step \(fragment.step) \(fragment.name)")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
            if let text = fragment.text, !text.isEmpty {
                Text(verbatim: text)
                    .cyText(.body)
                    .cyLookTitle()
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x5)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var bottomActions: some View {
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CYDS.Space.x3)) : AnyLayout(HStackLayout(spacing: CYDS.Space.x3))
        return row {
            if let footprintCard {
                ShareLink(item: footprintCard, preview: SharePreview(Text("playFree.ending.title"), image: footprintCard)) {
                    Label("playFree.ending.saveCard", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cySecondary(fullWidth: true))
                .accessibilityIdentifier("playFree.ending.saveCard")
            }
            Button {
                dismiss()
                if rootTabSwitch.isAvailable { rootTabSwitch(.club) }
            } label: {
                Text(verbatim: W8Text.t("去广场", "Square"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cyPrimary(fullWidth: true))
            .accessibilityIdentifier("playFree.ending.square")
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.vertical, CYDS.Space.x3)
        .background(CYDS.Tone.bg)
    }

    private func renderFootprintCard() {
        let renderer = ImageRenderer(content: FreeExplorationFootprintCard(ending: ending))
        renderer.scale = displayScale
        footprintCard = renderer.uiImage.map { Image(uiImage: $0) }
    }
}

/// The 足迹卡 image: 你的城市故事, the opener and each step, on a plain player-black card (no network images).
private struct FreeExplorationFootprintCard: View {
    let ending: PlayEndingDocument
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            Text("playFree.ending.title").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text2)
            if !ending.opener.isEmpty {
                Text(verbatim: ending.opener).cyText(.pageTitle).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(ending.fragments) { fragment in
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("playFree.ending.step \(fragment.step) \(fragment.name)")
                        .cyText(.meta, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
                    if let text = fragment.text, !text.isEmpty {
                        Text(verbatim: text).cyText(.body).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(CYSpacing.xl)
        .frame(width: 375, alignment: .leading)
        .foregroundStyle(CYDS.Tone.text)
        .background(CYDS.Tone.bg)
        .environment(\.colorScheme, .dark)
    }
}
