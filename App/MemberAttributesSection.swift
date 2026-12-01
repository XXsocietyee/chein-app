import SwiftUI

/// Attributes v2 on the viewer's own profile (CITY-MONOPOLY-SPEC §3.5–§3.6): archetype, equipped
/// title, the six attributes with level / AXP progress / today's AXP, and title equip.
/// Functional wiring only with existing components; the radar page is a later design task.
@MainActor struct MemberAttributesSection: View {
    @StateObject private var model: MemberAttributesModel
    @Environment(\.locale) private var locale
    @QuestifyReduceMotion private var reduceMotion

    init(service: any CityMonopolyReading) {
        _model = StateObject(wrappedValue: MemberAttributesModel(service: service))
    }

    private var chinese: Bool { ChannelCopy.isChinese(locale) }
    private func copy(_ zh: String, _ en: String) -> String { ChannelCopy.text(zh, en, locale: locale) }

    /// mp-mine r3: an archetype the server has not assigned yet hides the row (P-states), never "—" as data.
    static func archetypeName(_ label: CityMonopolyLabel?, chinese: Bool) -> String? {
        guard let label else { return nil }
        let name = label.display(chinese: chinese).trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty || name == "—" ? nil : name
    }

    var body: some View {
        Section {
            if let attributes = model.attributes {
                if let archetype = Self.archetypeName(attributes.archetype, chinese: chinese) {
                    LabeledContent {
                        Text(verbatim: archetype)
                    } label: {
                        Text(verbatim: copy("原型", "Archetype"))
                    }
                }
                LabeledContent {
                    Text(verbatim: attributes.equippedTitle?.display(chinese: chinese) ?? copy("未佩戴", "None"))
                } label: {
                    Text(verbatim: copy("称号", "Title"))
                }
                ForEach(attributes.orderedAttrs) { row in
                    attributeRow(row, seasonDelta: attributes.seasonDelta?[row.key])
                }
                titlesRows
            } else if model.loading {
                CYSkeleton(variant: .row, label: "cy.state.loading")
                    .listRowBackground(Color.clear)
            } else if model.issueCode == nil {
                Text(verbatim: copy("六维暂未生成", "No attributes yet"))
                    .foregroundStyle(.secondary)
            }
            if let issue = model.issueCode {
                Label { Text(verbatim: copy("六维暂不可用：", "Attributes unavailable: ") + issue) } icon: { Image(systemName: "exclamationmark.triangle").foregroundStyle(CYColor.warningText) }
            }
            Button {
                Task { await model.load() }
            } label: {
                Label { Text(verbatim: copy("刷新六维", "Refresh attributes")) } icon: { Image(systemName: "arrow.clockwise") }
            }
            .disabled(model.loading)
        } header: {
            Text(verbatim: copy("城瘾六维", "Six attributes"))
        }
        .task { await model.load() }
        .cityMonopolyHaptics(model.haptic, reduceMotion: reduceMotion)
    }

    @ViewBuilder private func attributeRow(_ row: MemberAttributeRow, seasonDelta: Double?) -> some View {
        let name = row.attribute?.name(chinese: chinese) ?? row.key
        let progress = row.levelProgress
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent {
                Text(verbatim: CYLevelText.text(row.level) + (seasonDelta.map { $0 > 0 ? copy("（本赛季 +\(Int($0))）", " (+\(Int($0)) this season)") : "" } ?? ""))
            } label: {
                Text(verbatim: name)
            }
            if let progress {
                let need = max(Int(progress.need), 1)
                ProgressView(value: Double(min(max(Int(progress.current), 0), need)), total: Double(need)) {
                    Text(verbatim: copy("AXP 进度", "AXP progress")).font(.subheadline).foregroundStyle(.secondary)
                } currentValueLabel: {
                    Text(verbatim: "\(Int(progress.current)) / \(Int(progress.need))").monospacedDigit().accessibilityLabel(Text("a11y.value.ofTotal \(Int(progress.current)) \(Int(progress.need))"))
                }
            }
            if let today = row.todayAxp {
                let cap = row.softCap ?? Int64(row.attribute?.dailySoftCap ?? 0)
                LabeledContent {
                    Text(verbatim: "\(today) / \(cap)").accessibilityLabel(Text("a11y.value.ofTotal \(Int(today)) \(Int(cap))"))
                } label: {
                    Text(verbatim: copy("今日 AXP / 软上限", "Today AXP / soft cap"))
                }
            }
            if let unlock = row.nextUnlock {
                LabeledContent {
                    Text(verbatim: (unlock.level.map { CYLevelText.text($0) + " " } ?? "") + unlock.display(chinese: chinese))
                } label: {
                    Text(verbatim: copy("下一个解锁", "Next unlock"))
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: accessibilityText(name: name, row: row)))
    }

    /// e.g. "探索 23 级，距 24 级还差 410".
    private func accessibilityText(name: String, row: MemberAttributeRow) -> String {
        guard let remaining = row.remainingToNextLevel else {
            return copy("\(name) \(row.level) 级", "\(name) level \(row.level)")
        }
        return copy("\(name) \(row.level) 级，距 \(row.level + 1) 级还差 \(remaining)",
                    "\(name) level \(row.level), \(remaining) AXP to level \(row.level + 1)")
    }

    @ViewBuilder private var titlesRows: some View {
        let equippedCode = model.attributes?.equippedTitle?.code
        ForEach(model.titles) { title in
            let equipped = title.equipped ?? (title.code == equippedCode)
            LabeledContent {
                if equipped {
                    Button {
                        Task { await model.equip(titleCode: nil) }
                    } label: {
                        // a11y-dt r3: borderless text was ~22 pt tall; 44 pt hit area, and VoiceOver names the title.
                        Text(verbatim: copy("卸下", "Unequip"))
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: copy("卸下称号：", "Unequip title: ") + title.display(chinese: chinese)))
                    .disabled(model.loading)
                } else {
                    Button {
                        Task { await model.equip(titleCode: title.code) }
                    } label: { Text(verbatim: copy("佩戴", "Equip")) }
                    .buttonStyle(.cy(.secondary, .m, fullWidth: false))
                    .accessibilityLabel(Text(verbatim: copy("佩戴称号：", "Equip title: ") + title.display(chinese: chinese)))
                    .disabled(model.loading)
                }
            } label: {
                Text(verbatim: title.display(chinese: chinese))
            }
        }
    }
}
