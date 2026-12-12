import CheinDesign
import SwiftUI

struct L19ThemeEditor: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    private var theme: L19Theme { model.theme }
    private var ink: Color { model.look.previewInk }

    var body: some View {
        VStack(spacing: 0) {
            L19TopBar(
                title: L19Copy.lookTitle.text(lang),
                trailing: L19Copy.reset.text(lang),
                trailingAction: {
                    model.ask(
                        .resetLook,
                        title: L19Copy.resetTitle,
                        message: L19Copy.resetMessage,
                        confirm: L19Copy.resetConfirm,
                        cancel: L19Copy.cancel
                    )
                },
                back: { model.back() }
            )
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    if model.state == "success" {
                        L19Banner(text: L19Copy.lookSaved.text(lang), tone: CheinColor.success)
                    } else if model.state == "error" {
                        L19Banner(text: L19Copy.lookFailed.text(lang), tone: CheinColor.destructive, actionTitle: L19Copy.retry.text(lang)) {
                            model.beginSave()
                        }
                    }
                    preview
                    L19SectionTitle(text: L19Copy.appearance.text(lang))
                    chipRow(L19LookTable.families.map { ($0.0, $0.1.text(lang)) }, selected: model.look.family) { model.setFamily($0) }
                    L19SectionTitle(text: L19LookTable.head(model.look.family).text(lang))
                    swatches
                    L19Text(text: L19Copy.xmasOnly.text(lang), style: .footnote, color: CheinColor.textSecondary)
                    L19SectionTitle(text: L19Copy.font.text(lang))
                    chipRow(L19LookTable.fonts.map { ($0.0, $0.1.text(lang)) }, selected: model.look.font) { model.setFont($0) }
                    L19SectionTitle(text: L19Copy.background.text(lang))
                    chipRow(L19LookTable.backgrounds.map { ($0.0, $0.1.text(lang)) }, selected: model.look.background) { model.setBackground($0) }
                    L19SectionTitle(text: L19Copy.bodySize.text(lang))
                    sizeRow
                    motionRow
                    CheinButton(L19Copy.tryIt.text(lang), kind: .secondary) {
                        model.go("play-session", outcome: CheinCopy(zh: "已开始试玩", en: "The trial has started"))
                    }
                    CheinButton(L19Copy.saveLook.text(lang), enabled: model.state != "submitting", haptic: .medium) {
                        model.beginSave()
                    }
                }
                .padding(CheinSpace.side)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cheinGround(.settings)
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(
                text: "\(L19Copy.chapterOne.text(lang)) · \(theme.chapters.first?.name.text(lang) ?? "")",
                style: .caption,
                weight: .semibold,
                color: ink
            )
            L19Text(text: theme.name.text(lang), style: .title2, weight: .bold, color: ink)
            L19Text(
                text: L19Sample.editorExcerpt.text(lang),
                style: L19LookTable.textStyle(for: model.look.size),
                color: ink
            )
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Text(text: L19Copy.nextStopOne.text(lang), style: .caption, weight: .semibold, color: ink)
                L19Text(text: theme.orderedStops.first?.name.text(lang) ?? "", style: .body, weight: .semibold, color: ink)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            Text(L19Copy.imHere.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.primaryFill, in: Capsule())
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .padding(CheinSpace.side)
        .background(model.look.previewFill, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var swatches: some View {
        let pals = L19LookTable.palettes(for: model.look.family)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: CheinSpace.rowHeight), spacing: CheinSpace.side)], alignment: .leading, spacing: CheinSpace.side) {
            ForEach(pals, id: \.0) { id, name in
                Button {
                    model.setPalette(id)
                } label: {
                    VStack(spacing: CheinSpace.side) {
                        Circle()
                            .fill(L19LookTable.swatch(id))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .overlay {
                                if model.look.palette == id {
                                    Circle().stroke(CheinColor.textPrimary)
                                }
                            }
                        L19Text(text: name.text(lang), style: .caption, align: .center)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(name.text(lang)))
            }
        }
    }

    private func chipRow(_ items: [(String, String)], selected: String, action: @escaping (String) -> Void) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: CheinSpace.rowHeight * 2), spacing: CheinSpace.side)], alignment: .leading, spacing: CheinSpace.side) {
            ForEach(items, id: \.0) { id, title in
                CheinChip(title, isOn: selected == id) { action(id) }
            }
        }
    }

    private var sizeRow: some View {
        HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Text(text: L19Copy.sizeWord.text(lang), style: .body, weight: .semibold)
                L19Text(text: "\(model.look.size) pt", style: .footnote, color: CheinColor.textSecondary)
            }
            stepButton(L19Copy.smaller.text(lang)) { model.stepSize(-1) }
            stepButton(L19Copy.larger.text(lang)) { model.stepSize(1) }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func stepButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(.plain)
    }

    private var motionRow: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Text(text: L19Copy.reduceMotion.text(lang), style: .body, weight: .semibold)
                L19Text(text: L19Copy.reduceMotionDetail.text(lang), style: .footnote, color: CheinColor.textSecondary)
            }
            Toggle("", isOn: Binding(
                get: { model.look.reduceMotion },
                set: { _ in model.toggleReduceMotion() }
            ))
            .labelsHidden()
            .tint(CheinColor.primaryFill)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}
