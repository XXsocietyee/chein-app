import SwiftUI

/// Reads only the loaded detail snapshot; no extra fetch, author route or write action.
struct TopicReviewsContent: View {
    let reviews: TopicReviews
    /// Same scaled star size as the review rows, so the average row grows with Dynamic Type too.
    @ScaledMetric(relativeTo: .body) private var averageStarSize: CGFloat = 12

    var body: some View {
        Group {
            VStack(alignment: .leading, spacing: 12) {
                // C13 (MP `det6`): a known zero is said once, by the empty line below; no 「0」 total.
                let showsTotal = reviews.commentCount != 0
                if !reviews.hasConfirmedNoReviews {
                    LabeledContent("topic.reviews.average") {
                        if let average = reviews.averageRating {
                            // REV-B B-07 (MP index.wxml:289-293): the average, then round(average) filled MP stars.
                            HStack(spacing: 4) {
                                (Text(average, format: .number.precision(.fractionLength(0...1))) + Text(verbatim: " / 5"))
                                    .monospacedDigit()
                                    .accessibilityIdentifier("topic.reviews.average")
                                HStack(spacing: 2) {
                                    ForEach(0..<max(0, min(5, Int(average.rounded()))), id: \.self) { _ in
                                        MPAsset.FeatureIcon.iconStarFilled.resizable().scaledToFit().frame(width: averageStarSize, height: averageStarSize)
                                    }
                                }
                                .accessibilityHidden(true)
                            }
                        } else {
                            Text("topic.reviews.ratingUnknown")
                                .accessibilityIdentifier("topic.reviews.averageUnknown")
                        }
                    }
                }
                if !reviews.hasConfirmedNoReviews && showsTotal { Divider() }
                if showsTotal {
                    LabeledContent("topic.reviews.total") {
                        if let count = reviews.commentCount {
                            // REV-B B-07: MP 「基于N条评论」.
                            Text("topic.reviews.basedOn \(count)")
                                .monospacedDigit()
                                .accessibilityIdentifier("topic.reviews.count")
                        } else {
                            Text("topic.reviews.countUnknown")
                                .accessibilityIdentifier("topic.reviews.countUnknown")
                        }
                    }
                }
                // MP wave2 (index.wxml rev-dist): 5★…1★ bars from ratingDistribution; hidden when the server sent none.
                if !reviews.ratingBars.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(reviews.ratingBars, id: \.star) { bar in
                            HStack(spacing: 8) {
                                Text(verbatim: "\(bar.star)★").monospacedDigit().font(.footnote)
                                ProgressView(value: Double(bar.percent), total: 100)
                                Text(verbatim: String(bar.count)).monospacedDigit().font(.footnote).foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text("topic.reviews.ratingBar \(bar.star) \(bar.count)"))
                        }
                    }
                    .accessibilityIdentifier("topic.reviews.ratingBars")
                }
                // C13: no 「评价预览 · 最多显示 5 条」 small print under the list.
                if reviews.preview.isEmpty {
                    if reviews.hasConfirmedNoReviews {
                        ContentUnavailableView { Text("topic.reviews.empty") }
                            .accessibilityIdentifier("topic.reviews.empty")
                    } else {
                        Text("topic.reviews.previewUnavailable")
                            .accessibilityIdentifier("topic.reviews.previewUnavailable")
                    }
                }
            }
            .font(.body)
            .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(reviews.preview.enumerated()), id: \.offset) { index, review in
                UGCBlockedFilterContainer(authorName: review.authorName) {
                    TopicReviewCard(review: review, index: index)
                }
            }
        }
    }
}

struct TopicReviewCard: View {
    @Environment(\.locale) private var locale
    @Environment(\.ugcSafetySubjectID) private var safetySubjectID
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .footnote) private var starSize: CGFloat = 12
    let review: TopicReview
    let index: Int
    init(review: TopicReview, index: Int) { self.review = review; self.index = index }

    /// MP wave2 (content-report.js): 举报评价 reports the comment itself (`api/comment/report {id}`); rows without an id
    /// keep the topic report.
    private var reviewReportTarget: UGCSafetyReportTarget {
        if let id = review.id { return .comment(id: id) }
        return .topic(id: max(1, safetySubjectID ?? 1))
    }

    private var headLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
    }

    var body: some View {
        // mp-home r3 (MP topic/index.wxml `item`): item-top = name over time, stars trailing; then item-desc.
        VStack(alignment: .leading, spacing: 10) {
            headLayout {
                VStack(alignment: .leading, spacing: 2) {
                    Group {
                        if let name = review.authorName { Text(verbatim: name) }
                        else { Text("topic.reviews.authorUnknown") }
                    }
                    .font(.headline)
                    .accessibilityIdentifier("topic.reviews.author.\(index)")
                    // MP wave2 index.wxml `rev-verified`: 已实走通关 beside the author.
                    if review.verified {
                        CYStatusChip("topic.reviews.verified", tone: .success, systemImage: "checkmark.seal")
                            .accessibilityIdentifier("topic.reviews.verified.\(index)")
                    }
                    if let date = review.createTime {
                        Text(verbatim: LocaleDisplay.civil(date, locale: locale))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }
                // MP `cy-icon wx:for="{{ item.rating }}"`: one filled star per point; no rating draws no stars.
                if let rating = review.rating, rating > 0 {
                    stars(rating)
                }
            }
            // MP item-desc is empty when there is no text; no placeholder sentence as data.
            // MP wave2 `rev-dims` / `rev-tags`: server dimensions and tags, else the inline markers.
            if !review.dimensions.isEmpty || !review.tags.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { chips }
                    VStack(alignment: .leading, spacing: 4) { chips }
                }
                .accessibilityIdentifier("topic.reviews.chips.\(index)")
            }
            // MP item-desc is the decorated text (markers removed); a spoiler is veiled behind 含剧透 · 点击展开.
            if let contents = review.displayText {
                if review.isSpoiler {
                    TopicReviewSpoilerVeil(text: contents, index: index, photos: review.photos)
                } else {
                    Text(verbatim: contents)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("topic.reviews.text.\(index)")
                    // MP wave2 rev-photos: the review's photos, opening the full-screen gallery.
                    if !review.photos.isEmpty {
                        NativeMediaGalleryEntry(sources: review.photos, compact: true)
                            .accessibilityIdentifier("topic.reviews.photos.\(index)")
                    }
                }
            }
            UGCReviewSafetyFooter(
                target: reviewReportTarget,
                subjectTitle: review.displayText,
                authorName: review.authorName
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var chips: some View {
        ForEach(Array((review.dimensions + review.tags).enumerated()), id: \.offset) { _, chip in
            CYStatusChip(verbatim: chip)
        }
    }

    private func stars(_ rating: Int) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<min(5, rating), id: \.self) { _ in
                MPAsset.FeatureIcon.iconStarFilled.resizable().scaledToFit().frame(width: starSize, height: starSize)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("topic.reviews.rating"))
        .accessibilityValue(Text("a11y.value.ofTotal \(rating) \(5)"))
        .accessibilityIdentifier("topic.reviews.rating.\(index)")
    }
}
