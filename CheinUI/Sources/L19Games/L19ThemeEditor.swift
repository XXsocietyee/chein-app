import CheinDesign
import SwiftUI

struct L19ThemeEditor: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    private var theme: L19Theme { model.theme }
    private var ink: Color { model.look.previewInk }
    private var paper: Color { model.look.previewFill }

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
                    familyControl
                    L19SectionTitle(text: L19LookTable.head(model.look.family).text(lang))
                    swatches
                    L19Text(text: L19Copy.xmasOnly.text(lang), style: .footnote, color: CheinColor.textSecondary)
                    L19SectionTitle(text: L19Copy.font.text(lang))
                    chipScroll(L19LookTable.fonts.map { ($0.0, $0.1.text(lang)) }, selected: model.look.font) { model.setFont($0) }
                    L19SectionTitle(text: L19Copy.background.text(lang))
                    chipScroll(L19LookTable.backgrounds.map { ($0.0, $0.1.text(lang)) }, selected: model.look.background) { model.setBackground($0) }
                    L19SectionTitle(text: L19Copy.bodySize.text(lang))
                    VStack(spacing: 0) {
                        sizeRow
                        Rectangle().fill(CheinColor.textTertiary).frame(height: 1)
                        motionRow
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    cta
                }
                .padding(CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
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
            Text(sampleText)
                .font(.chein(L19LookTable.textStyle(for: model.look.size)))
                .foregroundStyle(ink)
                .lineSpacing(CheinSpace.side / 4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: CheinSpace.side / 2) {
                L19Text(text: L19Copy.nextStopOne.text(lang), style: .caption, weight: .semibold, color: ink)
                L19Text(text: theme.orderedStops.first?.name.text(lang) ?? "", style: .body, weight: .semibold, color: ink)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ink.opacity(0.08), in: CheinRadius.continuous(CheinRadius.m))
            Text(L19Copy.imHere.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(paper)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(ink, in: Capsule())
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(paper, in: CheinRadius.continuous(CheinRadius.l))
    }

    /// First text block of the open theme, cut at 70 characters the way the prototype preview does, then an ellipsis.
    private var sampleText: String {
        let blocks = theme.chapters.first?.blocks ?? []
        let raw = blocks.compactMap { block -> String? in
            if case .text(let copy) = block { return copy.text(lang) }
            return nil
        }.first ?? ""
        return String(raw.prefix(70)) + "…"
    }

    private var familyControl: some View {
        HStack(spacing: 0) {
            ForEach(L19LookTable.families, id: \.0) { id, name in
                let on = model.look.family == id
                Button {
                    model.setFamily(id)
                } label: {
                    Text(name.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side / 4)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(on ? CheinColor.primaryFill : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(CheinSpace.side / 4)
        .background(CheinColor.surface, in: Capsule())
    }

    private var swatches: some View {
        let pals = L19LookTable.palettes(for: model.look.family)
        return LazyVGrid(
            columns: [GridItem(.adaptive(minimum: CheinHit.minimum + CheinSpace.side), spacing: CheinSpace.side)],
            alignment: .leading,
            spacing: CheinSpace.side
        ) {
            ForEach(pals, id: \.0) { id, name in
                Button {
                    model.setPalette(id)
                } label: {
                    VStack(spacing: CheinSpace.side / 4) {
                        swatchCircle(id, selected: model.look.palette == id)
                        L19Text(text: name.text(lang), style: .caption, align: .center)
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(name.text(lang)))
            }
        }
    }

    private func swatchCircle(_ id: String, selected: Bool) -> some View {
        let pair = swatchPair(id)
        return ZStack {
            Circle().fill(pair.1)
            Circle()
                .fill(pair.0)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .white, location: 0.5),
                            .init(color: .clear, location: 0.5),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .overlay(Circle().stroke(CheinColor.textPrimary.opacity(0.2), lineWidth: 1))
        .overlay {
            if selected {
                Circle().stroke(CheinColor.primaryFill, lineWidth: CheinSpace.side / 8)
            }
        }
        .scaleEffect(selected ? 1.08 : 1)
    }

    /// Diagonal pair of design-system colors. The prototype's per-family hex stops are not tokens.
    private func swatchPair(_ id: String) -> (Color, Color) {
        switch id {
        case "blue": return (CheinColor.accent, CheinColor.success)
        case "red": return (CheinColor.sealInk, CheinColor.destructive)
        case "yellow": return (CheinColor.warning, CheinColor.primaryFill)
        case "white": return (CheinColor.primaryFill, CheinColor.textSecondary)
        case "xmas": return (CheinColor.destructive, CheinColor.success)
        default: return (CheinColor.surface, CheinColor.ground)
        }
    }

    private func chipScroll(_ items: [(String, String)], selected: String, action: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.side) {
                ForEach(items, id: \.0) { id, title in
                    CheinChip(title, isOn: selected == id) { action(id) }
                }
            }
        }
    }

    private var sizeRow: some View {
        HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                L19Text(text: L19Copy.sizeWord.text(lang), style: .body, weight: .semibold)
                L19Text(text: "\(model.look.size) pt", style: .footnote, color: CheinColor.textSecondary)
            }
            stepButton("−", label: L19Copy.smaller.text(lang)) { model.stepSize(-1) }
            stepButton("+", label: L19Copy.larger.text(lang)) { model.stepSize(1) }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func stepButton(_ glyph: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(glyph)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    private var motionRow: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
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
    }

    private var cta: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            CheinButton(L19Copy.tryIt.text(lang), kind: .secondary) {
                model.go("play-session", outcome: CheinCopy(zh: "已开始试玩", en: "The trial has started"))
            }
            if model.state == "submitting" {
                ProgressView()
                    .tint(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .accessibilityLabel(Text(L19Copy.saveLook.text(lang)))
            } else {
                CheinButton(L19Copy.saveLook.text(lang), haptic: .medium) {
                    model.beginSave()
                }
            }
        }
        .padding(.top, CheinSpace.titleToContent)
    }
}
