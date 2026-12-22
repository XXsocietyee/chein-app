import SwiftUI

/// `FIN-17-4` (Order detail team, seats, club & merchant consent),
/// `FIN-17-8` (亲子票 & 票夹已过期),
/// `PLY-23-3` / `23-4` / `23-6` (Participation detail bundle entry, merchant-apply edit, cover),
/// `PLY-21-13` (Stacked horizontal pass pager).

public struct ParticipationDetailGapSections: View {
    public let coverURL: String?
    public let templateBannerURL: String?
    public let isFreeExplore: Bool
    public let canEditMerchantApply: Bool
    public var onOpenFreeExploreBundle: () -> Void = {}
    public var onEditMerchantApply: () -> Void = {}

    public init(
        coverURL: String? = nil,
        templateBannerURL: String? = nil,
        isFreeExplore: Bool = false,
        canEditMerchantApply: Bool = false,
        onOpenFreeExploreBundle: @escaping () -> Void = {},
        onEditMerchantApply: @escaping () -> Void = {}
    ) {
        self.coverURL = coverURL
        self.templateBannerURL = templateBannerURL
        self.isFreeExplore = isFreeExplore
        self.canEditMerchantApply = canEditMerchantApply
        self.onOpenFreeExploreBundle = onOpenFreeExploreBundle
        self.onEditMerchantApply = onEditMerchantApply
    }

    public var body: some View {
        Group {
            if let coverURL, !coverURL.isEmpty {
                Section {
                    CYCachedAsyncImage(coverURL, role: .cover)
                        .frame(maxWidth: .infinity, minHeight: 160)
                        .clipped()
                        .listRowInsets(EdgeInsets())
                }
            }

            if isFreeExplore {
                Section {
                    Button(action: onOpenFreeExploreBundle) {
                        Text("participation.freeExploreBundle")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityIdentifier("playerJourney.freeExploreBundle")
                }
            }

            if canEditMerchantApply {
                Section {
                    Button("participation.editMerchantApply", action: onEditMerchantApply)
                }
            }

            if let templateBannerURL, !templateBannerURL.isEmpty {
                Section("participation.templateBanner") {
                    CYCachedAsyncImage(templateBannerURL, role: .cover)
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .clipped()
                        .listRowInsets(EdgeInsets())
                }
            }
        }
    }
}

public struct StackedPassHorizontalPager<Item: Identifiable, CardContent: View>: View {
    public let passes: [Item]
    @Binding public var selectedID: Item.ID?
    @ViewBuilder public let content: (Item) -> CardContent

    public init(
        passes: [Item],
        selectedID: Binding<Item.ID?>,
        @ViewBuilder content: @escaping (Item) -> CardContent
    ) {
        self.passes = passes
        self._selectedID = selectedID
        self.content = content
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: CYSpacing.md) {
                ForEach(passes) { pass in
                    content(pass)
                        .containerRelativeFrame(.horizontal, count: 1, spacing: CYSpacing.md)
                        .id(pass.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $selectedID)
        .sensoryFeedback(.selection, trigger: selectedID)
    }
}
