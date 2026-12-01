import SwiftUI

/// MP wave2 (cc2e9485 / 898094d2 / 457b7b1b) `.clue-drawer`: a half-height 线索册 so the player can check what they have
/// collected without leaving the question — 已收集线索 (the theme backpack's clues), 证据卡 (finished stations' feedback),
/// a 背包 link to the full backpack, and one empty line. Opening it refreshes the backpack (MP `refreshThemeBackpack`).
@MainActor struct PlayClueDrawer: View {
    var backpack: PlayThemeBackpackCoordinator?
    let evidence: [PlayEvidenceCard]
    var openBackpack: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    private var clues: [PlayThemeBackpack.Clue] { backpack?.backpack?.clues ?? [] }

    var body: some View {
        NavigationStack {
            List {
                if !clues.isEmpty {
                    Section("playClue.collected") {
                        ForEach(clues) { clue in
                            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                                Text(verbatim: clue.name ?? appLocalized("playClue.unnamed", locale: .current)).cyText(.cardTitle)
                                if let content = clue.content, !content.isEmpty { Text(verbatim: content).textSelection(.enabled) }
                                ForEach(Array(clue.blocks.enumerated()), id: \.offset) { _, block in
                                    if let text = block.text, !text.isEmpty { Text(verbatim: text).textSelection(.enabled) }
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                if !evidence.isEmpty {
                    Section("playTools.evidence") {
                        ForEach(evidence) { card in
                            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                                if let title = card.title { Text(verbatim: title).cyText(.cardTitle) }
                                Text(verbatim: card.text).textSelection(.enabled)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                if clues.isEmpty && evidence.isEmpty {
                    Text("playClue.empty").foregroundStyle(.secondary).accessibilityIdentifier("playClue.empty")
                }
            }
            .navigationTitle(Text("playClue.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let openBackpack {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("playClue.backpack") { dismiss(); openBackpack() }
                            .accessibilityLabel(Text("playClue.backpack.a11y"))
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("action.done") { dismiss() }.accessibilityLabel(Text("playClue.close.a11y"))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .task { await backpack?.refresh() }
        .accessibilityIdentifier("playClue.drawer")
    }
}

/// MP `.play-dock`: three thumb-reach buttons at the bottom of the story — 地图 / 线索册 / 提示.
struct PlayThumbDock: View {
    let onMap: () -> Void
    let onClues: () -> Void
    let onHint: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            item("playDock.map", symbol: "map", a11y: "playDock.map.a11y", action: onMap)
            item("playClue.title", symbol: "doc.text.magnifyingglass", a11y: "playDock.clues.a11y", action: onClues)
            item("playDock.hint", symbol: "lightbulb", a11y: "playDock.hint.a11y", action: onHint)
        }
        .padding(.vertical, CYSpacing.xs)
        .background(.regularMaterial, in: Capsule())
        .padding(.horizontal, CYSpacing.lg)
        .padding(.bottom, CYSpacing.sm)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("playDock.a11y"))
        .accessibilityIdentifier("playDock")
    }

    private func item(_ title: LocalizedStringKey, symbol: String, a11y: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: symbol).font(.body)
                Text(title).cyText(.caption)
            }
            .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(CYColor.textPrimary)
        .accessibilityLabel(Text(a11y))
    }
}
