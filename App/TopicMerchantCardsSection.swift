import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// cloud-1209 content-gaps: 详情 → 参与商家 (MP `pages/topic/index/index.wxml:423` `cy-merchant-cards`,
/// `topic-motion.js` `buildMerchantCards`). One card per partner shop, de-duplicated across stops, scrolled sideways:
/// cover, name, the perk line, and the stop. A tap opens the shop's public home when the host provides one.
/// The host shows this only while the merchant center is on (`PlayerLaunch.merchantCenterEnabled`).
@MainActor struct TopicMerchantCardsSection: View {
    let cards: [TopicFreeExploreMerchantCard]
    @Environment(\.topicLineupMerchantDestination) private var merchantDestination
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var openedMemberID: Int?

    var body: some View {
        if !cards.isEmpty {
            CYGroupedSectionCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Text("contentGaps.merchants.title \(cards.count)")
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityAddTraits(.isHeader)
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: CYDS.Space.x3) {
                            ForEach(cards) { card in
                                cardButton(card)
                                    .containerRelativeFrame(.horizontal) { width, _ in
                                        width * (dynamicTypeSize.isAccessibilitySize ? 0.85 : 0.62)
                                    }
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                }
            }
            .accessibilityIdentifier("topic.detail.merchantCards")
            .navigationDestination(item: $openedMemberID) { memberID in
                if let merchantDestination { merchantDestination(memberID) }
            }
        }
    }

    @ViewBuilder private func cardButton(_ card: TopicFreeExploreMerchantCard) -> some View {
        if merchantDestination != nil && card.memberID > 0 {
            Button { openedMemberID = card.memberID } label: { cardBody(card) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("topic.detail.merchantCard.\(card.id)")
        } else {
            cardBody(card)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("topic.detail.merchantCard.\(card.id)")
        }
    }

    private func cardBody(_ card: TopicFreeExploreMerchantCard) -> some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Color.clear
                .aspectRatio(16 / 10, contentMode: .fit)
                .overlay {
                    ZStack {
                        CYDS.Tone.raised
                        Image(systemName: "storefront")
                            .cyText(.sectionTitle)
                            .foregroundStyle(CYDS.Tone.text3)
                        if let url = QuestifyCardArtwork.safeURL(card.coverURL) {
                            CYAsyncImage(url: url) { phase in
                                if let image = phase.image { image.resizable().scaledToFill() }
                            }
                        }
                    }
                    .accessibilityHidden(true)
                }
                .clipShape(shape)
            Text(verbatim: card.merchantName)
                .cyText(.bodyCompact, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            if let perk = card.perkTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !perk.isEmpty {
                Text(verbatim: perk)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let address = card.address?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty {
                Label { Text(verbatim: address) } icon: { Image(systemName: "mappin.and.ellipse") }
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .contentShape(Rectangle())
    }
}
