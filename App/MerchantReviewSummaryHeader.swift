import SwiftUI

/// Mini-program reviews header: score, five stars and "{total} 条已核销评价 · 商家不能改用户原评",
/// followed by the four manage-mode metrics (value and label, as in the source cards). Server summary fields remain below.
/// vf 12-11 (reviews/index.wxml:36-77, index.wxss .review-summary / .review-stats-grid): 口碑 at the 58 rpx page-title
/// size on the page canvas; the score at the 44 rpx sheet-title size, 28 rpx stars, 24 rpx secondary copy; then a 2×2
/// grid (20 rpx gaps, 28 rpx above) of white 32 rpx cards (28 rpx padding, 230 rpx min height) holding a 60 rpx tinted
/// icon tile, the 56 rpx value and the 24 rpx 600 secondary label. One view so the host list keeps it a single row.
struct MerchantReviewSummaryHeader: View {
    let presentation: MerchantReviewSummaryPresentation
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("merchant.reviewSummary.title").cyText(.pageTitle).foregroundStyle(MerchantMP.Palette.text)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, MerchantMP.rpx(12))
            HStack(alignment: .center, spacing: MerchantMP.rpx(16)) {
                Text(presentation.averageText ?? "—").cyText(.sheetTitle, monospacedDigit: true).foregroundStyle(MerchantMP.Palette.text)
                    .accessibilityIdentifier("merchant.reviewSummary.average")
                HStack(spacing: MerchantMP.rpx(4)) {
                    ForEach(1...5, id: \.self) { star in
                        // MP asset (reviews/index.wxml:42): icon-star-filled / icon-star-muted.
                        MerchantMPIcon(image: star <= presentation.filledStars ? MPAsset.FeatureIcon.iconStarFilled : MPAsset.FeatureIcon.iconStarMuted, size: MerchantMP.rpx(28))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("merchant.reviewSummary.stars \(presentation.filledStars)"))
                // reviews/index.wxml:45 "{total} 条已核销评价 · 商家不能改用户原评" (manage mode), from the catalog.
                Text("merchant.reviewSummary.total \(presentation.total)")
                    .cyText(.meta).foregroundStyle(MerchantMP.Palette.text2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("merchant.reviewSummary.total")
            }
            .padding(.top, MerchantMP.rpx(14))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: MerchantMP.rpx(20)), GridItem(.flexible())],
                      alignment: .leading, spacing: MerchantMP.rpx(20)) {
                metric(Text(presentation.pendingReplyCount.map { String($0) } ?? "—"), "merchant.reviewSummary.pending",
                       icon: MPAsset.FeatureIcon.iconBubble, tint: MerchantMP.Palette.warning)
                metric(Text(presentation.monthNewCount.map { String($0) } ?? "—"), "merchant.reviewSummary.month",
                       icon: MPAsset.FeatureIcon.iconPlus, tint: MerchantMP.Palette.success)
                metric(Text(presentation.replyRatePct.map { "\($0)%" } ?? "—"), "merchant.reviewSummary.rate",
                       icon: MPAsset.FeatureIcon.iconCheckBlue, tint: MerchantMP.Palette.info)
                metric(Text(presentation.averageText ?? "—"), "merchant.reviewSummary.average30",
                       icon: MPAsset.FeatureIcon.iconStarOutline, tint: MerchantMP.Palette.warning)
            }
            .padding(.top, MerchantMP.rpx(28))
            .accessibilityIdentifier("merchant.reviewSummary.metrics")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func metric(_ value: Text, _ title: LocalizedStringKey, icon: Image, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // MP asset (reviews/index.wxml:50-75): each manage metric card leads with its review-stat icon on a soft
            // status tile (.review-stat-icon--reply/month/rate/score).
            MerchantMPIcon(image: icon, size: MerchantMP.rpx(36))
                .frame(width: MerchantMP.rpx(60), height: MerchantMP.rpx(60))
                .background(tint.opacity(MerchantReviewSummaryHeader.softTint),
                            in: RoundedRectangle(cornerRadius: MerchantMP.Metric.innerRadius, style: .continuous))
                .accessibilityHidden(true)
            value.cyText(.pageTitle, monospacedDigit: true).foregroundStyle(MerchantMP.Palette.text)
                .padding(.top, MerchantMP.rpx(20))
            Text(title).cyText(.meta, weight: .semibold).foregroundStyle(MerchantMP.Palette.text2)
                .padding(.top, MerchantMP.rpx(22))
        }
        .frame(maxWidth: .infinity, minHeight: MerchantMP.rpx(230) - MerchantMP.rpx(56), alignment: .topLeading)
        .padding(MerchantMP.rpx(28))
        .background(MerchantMP.Palette.surface, in: RoundedRectangle(cornerRadius: MerchantMP.Metric.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
    /// `--cy-color-status-*-soft` on the merchant side: 10–12 % of the status colour.
    private static let softTint: Double = 0.12
}
