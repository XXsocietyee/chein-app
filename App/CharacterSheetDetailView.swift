import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Rich character sheet and RPG status detail view (ported from `subpackageMember/character/index.wxml`).
@available(macOS 14.0, *)
@MainActor struct CharacterSheetDetailView: View {
    let card: CharacterCard
    var rpgSheet: CharacterRpgSheet? = nil
    var definitionSource: String? = nil
    var attributeLevels: [String: [CharacterAttributeLevel]] = [:]
    /// PLY-24-6: MP character/index.wxml:61 ends the ready card with a secondary 刷新角色卡. It uses the host's
    /// `.refreshable` action, so a host without pull-to-refresh shows no button.
    @Environment(\.refresh) private var refreshAction



    /// vf-member (12-11): MP character/index.wxml as a plain scroll of `cy-card`s (character-content padding 32rpx,
    /// character-section margin-top 32rpx), not an inset-grouped `List`. One card per MP block (header, each attribute, RPG).
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) { // MP .character-section margin-top var(--cy-space-4)
                CharacterSheetCard { header }

                // PLY-24-4: the MP lists attributes under the header card with no group title
                // (本局特质 is only the aspect tag there).
                // pq-member: MP character/index.wxml:19-38 wraps EACH attribute in its own cy-card.
                ForEach(card.attributes) { attribute in
                    CharacterSheetCard {
                        CharacterAttributeRow(
                            attribute: attribute,
                            levels: attributeLevels[attribute.stateKey] ?? [])
                    }
                }

                // R7-MEM-24-2: MP character/index.wxml has no 此刻环境 or 掷骰, so neither is shown here.
                // The RPG card has no section title. Momentum is a value line; only clocks have a meter.
                if let rpg = rpgSheet {
                    CharacterSheetCard { rpgRows(rpg) }
                }

                if let refreshAction {
                    // MP character/index.wxml:61 `cy-btn variant="secondary"` under the last card.
                    Button { Task { await refreshAction() } } label: {
                        Text("characterCard.refresh").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("characterCard.refresh.ready")
                }
            }
            // MP .character-content padding var(--cy-space-4); bottom var(--cy-space-6) + safe area.
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.top, CYDS.Space.x4)
            .padding(.bottom, CYDS.Space.x8)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) { // MP .character-note margin-top var(--cy-space-2)
            // MP .character-heading: flex, align-items center, space-between, gap var(--cy-space-3).
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                // PLY-24-5: MP .character-title font-size var(--cy-type-card-title), regular weight.
                Text(card.heading)
                    .cyText(.cardTitle, weight: .regular)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                // pq-member: MP character/index.wxml:15 `cy-tag variant="mono"` (本局进行中 / 已建立 / 尚未建卡): the neutral chip.
                CYStatusChip(verbatim: card.statusText, tone: .neutral)
                    .accessibilityLabel(Text(verbatim: card.heading))
                    .accessibilityValue(Text(verbatim: card.statusText.isEmpty ? "—" : card.statusText))
                    .accessibilityHint(Text(verbatim: card.definitionNote(for: definitionSource)))
            }
            // MP .character-note: text-secondary, var(--cy-type-body).
            Text(card.definitionNote(for: definitionSource))
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: RPG status

    @ViewBuilder
    private func rpgRows(_ rpg: CharacterRpgSheet) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) { // MP inner .character-section margin-top var(--cy-space-4)
            if let momentum = rpg.momentum {
                valueRow(label: Text("characterCard.momentum"), valueText: "\(momentum.value) / \(momentum.max)", titled: true)
            }
            ForEach(rpg.clocks) { clock in
                meterRow(label: Text(clock.label), valueText: "\(clock.value) / \(clock.segments)",
                         percent: clock.percent)
            }
            ForEach(rpg.facets) { traitRow($0) }
            ForEach(rpg.aspects) { traitRow($0) }
        }
    }

    /// MP `.character-heading`: a card-title label with the section-title number (momentum), or two plain
    /// page-size texts (clock rows: `<text>` without a class inherits the 24rpx page font).
    private func valueRow(label: Text, valueText: String, titled: Bool = false) -> some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            label
                .cyText(titled ? .cardTitle : .meta, weight: .regular)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text(verbatim: valueText)
                .cyText(titled ? .sectionTitle : .meta, weight: .regular, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(verbatim: valueText.isEmpty ? "—" : valueText))
    }

    private func meterRow(label: Text, valueText: String, percent: Int) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) { // MP .character-meter margin-top var(--cy-space-3)
            valueRow(label: label, valueText: valueText)
            CharacterSheetMeter(percent: Double(percent))
        }
    }

    private func traitRow(_ trait: CharacterRpgTrait) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) { // MP .character-note margin-top var(--cy-space-2)
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                Text(trait.label)
                    .cyText(.cardTitle, weight: .regular)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                // MP `cy-tag variant="mono"` 侧面 / 本局特质.
                CYStatusChip(verbatim: trait.tag, tone: .neutral)
            }
            if !trait.desc.isEmpty {
                Text(trait.desc)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: trait.label.isEmpty ? "—" : trait.label))
        .accessibilityValue(Text(verbatim: trait.tag.isEmpty ? "—" : trait.tag))
        .accessibilityHint(Text(verbatim: trait.desc.isEmpty ? "—" : trait.desc))
    }
}

// MARK: - MP cy-card / meter

/// MP `cy-card` (components/cy/card): `--cy-comp-card-bg` (elevated) fill, 32rpx radius, 32rpx padding and a 1rpx
/// top inset highlight `--cy-comp-card-highlight` rgba(255,255,255,.08). No border, no shadow.
@available(macOS 14.0, *)
private struct CharacterSheetCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: shape)
            .overlay {
                // MP tokens.wxss:487 --cy-comp-card-highlight rgba(255,255,255,.08), inset 0 1rpx 0.
                shape
                    .strokeBorder(LinearGradient(stops: [.init(color: MemberVF.rgba(255, 255, 255, 0.08), location: 0),
                                                         .init(color: .clear, location: 0.04)],
                                                 startPoint: .top, endPoint: .bottom),
                                  lineWidth: MemberVF.rpx(1))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

/// MP `.character-meter`: 16rpx tall pill on `--cy-color-bg-surface-strong`, filled with text-primary.
@available(macOS 14.0, *)
struct CharacterSheetMeter: View {
    /// 0...100.
    let percent: Double

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(CYDS.Tone.fieldFocused)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(CYDS.Tone.text)
                        .frame(width: proxy.size.width * Swift.max(0, Swift.min(100, percent)) / 100)
                }
                .clipShape(Capsule())
        }
        .frame(height: CYDS.Space.x2) // MP .character-meter height var(--cy-space-2)
        .accessibilityHidden(true)
    }
}

// MARK: - Attribute row

@available(macOS 14.0, *)
@MainActor struct CharacterAttributeRow: View {
    let attribute: CharacterCardAttribute
    let levels: [CharacterAttributeLevel]

    private var levelText: String {
        levels.filter { !$0.label.isEmpty }
            .sorted { $0.at < $1.at }
            .last { attribute.value >= $0.at }?.label ?? ""
    }

    private var percent: Double {
        // user-character.js: a point range fills the meter (`max === min ? 100`).
        if attribute.max == attribute.min { return 100 }
        guard attribute.max > attribute.min else { return 0 }
        let raw = Double(attribute.value - attribute.min) / Double(attribute.max - attribute.min) * 100.0
        return Swift.max(0, Swift.min(100, raw))
    }

    private var showsStars: Bool {
        attribute.displayType == "stars" && attribute.min == 0 && attribute.max > 0 && attribute.max <= 10
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // MP .character-heading: title (card-title) and value (section-title, numeric) with gap var(--cy-space-3).
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                Text(attribute.label)
                    .cyText(.cardTitle, weight: .regular)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text(String(attribute.value))
                    .cyText(.sectionTitle, weight: .regular, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text)
            }

            if attribute.displayType == "bar" {
                CharacterSheetMeter(percent: percent)
                    .padding(.top, CYDS.Space.x3) // MP .character-meter margin-top var(--cy-space-3)
            } else if showsStars {
                // MP .character-stars: gap var(--cy-space-1), margin-top var(--cy-space-3); 32rpx star icons,
                // filled text-primary, empty --cy-color-text-disabled rgba(255,255,255,.40).
                HStack(spacing: CYDS.Space.x1) {
                    ForEach(0..<attribute.max, id: \.self) { index in
                        Image(systemName: index < attribute.value ? "star.fill" : "star")
                            .cyText(.cardTitle) // MP cy-icon size="32" (32rpx = the card-title size)
                            // MP tokens.wxss:105 --cy-color-text-disabled rgba(255,255,255,.40)
                            .foregroundStyle(index < attribute.value ? CYDS.Tone.text : MemberVF.rgba(255, 255, 255, 0.40))
                    }
                }
                .padding(.top, CYDS.Space.x3)
                .accessibilityHidden(true)
            }

            // MP .character-meta: space-between, margin-top var(--cy-space-3), text-secondary, var(--cy-type-caption).
            HStack(spacing: CYDS.Space.x2) {
                Text(attribute.scopeText)
                Spacer(minLength: 0)
                Text(attribute.rangeText)
            }
            .cyText(.caption)
            .foregroundStyle(CYDS.Tone.text2)
            .padding(.top, CYDS.Space.x3)
            // character/index.wxml paints levelLabel under the range, only when the rules produce one.
            if !levelText.isEmpty {
                // MP .character-note: text-secondary, var(--cy-type-body), margin-top var(--cy-space-2).
                Text(levelText)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, CYDS.Space.x2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(attribute.label)
        .accessibilityValue(Text("a11y.value.ofTotal \(attribute.value) \(attribute.max)") + Text(verbatim: levelText.isEmpty ? "" : ", \(levelText)"))
        .accessibilityHint(Text(verbatim: levelText.isEmpty ? "—" : levelText))
    }
}

#if DEBUG
#Preview("Attribute row") {
    let attribute = CharacterCardAttribute(
        stateKey: "str", label: "Strength", value: 3, min: 0, max: 5,
        displayType: "stars", persistScope: "topic", levels: [])
    return CharacterAttributeRow(
        attribute: attribute,
        levels: [CharacterAttributeLevel(at: 3, label: "Skilled")])
        .padding()
}
#endif
