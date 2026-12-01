import SwiftUI

/// mp-journey r3: MP `pages/play/index` 终章结局信 (`.ending`, mode 2): 你的城市故事 · opener · one block per stop
/// (第 N 步 · name, then its line). Shown only when the ending has visible words (MP `hasVisibleContent`).
@MainActor struct FreeExplorationEndingLetter: View {
    let ending: PlayEndingDocument
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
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
            List {
                if !ending.opener.isEmpty {
                    Section {
                        Text(verbatim: ending.opener)
                            .font(.title3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                ForEach(ending.fragments) { fragment in
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("playFree.ending.step \(fragment.step) \(fragment.name)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                            if let text = fragment.text, !text.isEmpty {
                                Text(verbatim: text).font(.body)
                            }
                        }
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .navigationTitle(Text("playFree.ending.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("action.done") { dismiss() }
                }
                ToolbarItem(placement: .bottomBar) {
                    if let footprintCard {
                        ShareLink(item: footprintCard, preview: SharePreview(Text("playFree.ending.title"), image: footprintCard)) {
                            Label("playFree.ending.saveCard", systemImage: "square.and.arrow.down")
                        }
                        .accessibilityIdentifier("playFree.ending.saveCard")
                    }
                }
            }
        }
        .accessibilityIdentifier("playFree.ending.letter")
        .task(id: ending) { renderFootprintCard() }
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
            Text("playFree.ending.title").font(.headline).foregroundStyle(.secondary)
            if !ending.opener.isEmpty {
                Text(verbatim: ending.opener).font(.title3).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(ending.fragments) { fragment in
                VStack(alignment: .leading, spacing: 4) {
                    Text("playFree.ending.step \(fragment.step) \(fragment.name)")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    if let text = fragment.text, !text.isEmpty {
                        Text(verbatim: text).font(.body).fixedSize(horizontal: false, vertical: true)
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
