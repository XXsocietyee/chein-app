import SwiftUI

/// MP `pages/topic/components/cy/theme-badge` (topic/index.wxml:155): the first cell of the stat bar,
/// label 主题徽章 above the topic's own finish medal; tapping it opens the medal large with its name and how
/// it is earned. Data is only the topic's `finishMedalName`; with no name the sheet says 主题徽章, never an invented one.
/// Level B: the shared collection object (`CYBadgeMedal`), same medal as the badge wall; no tilt shader on a clean page.
struct TopicXcxThemeBadgeCell: View {
    let topic: TopicDetail
    @State private var showingDetail = false

    static func medalName(_ topic: TopicDetail) -> String? {
        let raw = topic.finishMedalName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? nil : raw
    }
    static func symbol(productType: Int) -> String {
        productType == 2 ? "storefront.fill" : "flag.checkered"
    }
    static func earnKey(productType: Int) -> LocalizedStringKey {
        productType == 2 ? "topicXcx.badge.earn.explore" : "topicXcx.badge.earn.orienteering"
    }
    private var seed: String { Self.medalName(topic) ?? "topic-\(topic.id)" }

    var body: some View {
        Button {
            showingDetail = true
        } label: {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text("topicXcx.badge.label").font(.footnote).foregroundStyle(.secondary)
                CYBadgeMedal(seed: seed, symbol: Self.symbol(productType: topic.productType), size: 44)
            }
        }
        .buttonStyle(.borderless)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("topicXcx.badge.label"))
        .accessibilityValue(Text(verbatim: Self.medalName(topic) ?? ""))
        .accessibilityHint(Text("topicXcx.badge.hint"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("topic.themeBadge")
        .cySheet(isPresented: $showingDetail) {
            TopicXcxThemeBadgeDetail(topic: topic, seed: seed)
        }
    }
}

/// MP `tb-layer`: the medal large, its name (or 主题徽章), and 走完全部章节获得 / 有效期内去完全部商家获得.
struct TopicXcxThemeBadgeDetail: View {
    let topic: TopicDetail
    let seed: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: CYSpacing.lg) {
                    CYBadgeMedal(seed: seed, symbol: TopicXcxThemeBadgeCell.symbol(productType: topic.productType),
                                 size: typeSize.isAccessibilitySize ? 120 : 160)
                        .padding(.top, CYSpacing.lg)
                    VStack(spacing: CYSpacing.sm) {
                        title
                            .font(.title2.bold())
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                        Text(TopicXcxThemeBadgeCell.earnKey(productType: topic.productType))
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CYSpacing.lg)
                .padding(.bottom, CYSpacing.xl)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("topicXcx.badge.close") { dismiss() }
                        .accessibilityIdentifier("topic.themeBadge.close")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("topic.themeBadge.detail")
    }

    @ViewBuilder private var title: some View {
        if let name = TopicXcxThemeBadgeCell.medalName(topic) {
            Text(verbatim: name)
        } else {
            Text("topicXcx.badge.label")
        }
    }
}

/// MP `statbar` row (topic/index.wxml:152-170): the theme badge first, a separator, then the fact cells.
/// At accessibility sizes the badge sits above the facts.
struct TopicXcxStatRow: View {
    let topic: TopicDetail
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let cells = TopicXcxFacts.statBar(topic)
        // MP wraps the badge and the cells in one `wx:if="{{statBar.length}}"`: no facts, no row.
        if cells.isEmpty && (topic.locationCount ?? 0) <= 0 {
            EmptyView()
        } else if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                TopicXcxThemeBadgeCell(topic: topic)
                TopicXcxStatBar(cells: cells, stops: topic.locationCount)
            }
        } else {
            HStack(alignment: .top, spacing: CYSpacing.md) {
                TopicXcxThemeBadgeCell(topic: topic)
                Divider()
                TopicXcxStatBar(cells: cells, stops: topic.locationCount, maxTiles: 3)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
