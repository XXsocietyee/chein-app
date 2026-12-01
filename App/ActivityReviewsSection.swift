import SwiftUI

/// Reads only the loaded detail snapshot; no extra fetch, author route or write action.
/// mp-home r3: MP `activity-review-head` puts 写评价 beside the score, above the list; the host passes that row in as
/// `writeEntry` (and the note under the reviews as `footer`), so the write entry sits before the reviews, not after them.
struct ActivityReviewsSection<WriteEntry: View, Footer: View>: View {
    let reviews: ActivityReviews
    let writeEntry: WriteEntry
    let footer: Footer

    init(reviews: ActivityReviews, @ViewBuilder writeEntry: () -> WriteEntry, @ViewBuilder footer: () -> Footer) {
        self.reviews = reviews
        self.writeEntry = writeEntry()
        self.footer = footer()
    }

    var body: some View {
        Section {
            // System rows: average and total as label/value rows, then one row per review.
            Group {
                if !reviews.hasConfirmedNoReviews {
                    LabeledContent("activity.reviews.average") {
                        if let average = reviews.averageRating {
                            (Text(average, format: .number.precision(.fractionLength(0...1))) + Text(verbatim: " / 5"))
                                .accessibilityIdentifier("activity.reviews.average")
                        } else {
                            Text("activity.reviews.ratingUnknown")
                                .accessibilityIdentifier("activity.reviews.averageUnknown")
                        }
                    }
                }
                LabeledContent("activity.reviews.total") {
                    if let count = reviews.commentCount {
                        Text(count, format: .number)
                            .accessibilityIdentifier("activity.reviews.count")
                    } else {
                        Text("activity.reviews.countUnknown")
                            .accessibilityIdentifier("activity.reviews.countUnknown")
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            writeEntry
            if reviews.preview.isEmpty {
                Group {
                    if reviews.hasConfirmedNoReviews {
                        Text("activity.reviews.empty")
                            .accessibilityIdentifier("activity.reviews.empty")
                    } else {
                        Text("activity.reviews.previewUnavailable")
                            .accessibilityIdentifier("activity.reviews.previewUnavailable")
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(reviews.preview.enumerated()), id: \.offset) { index, review in
                UGCBlockedFilterContainer(authorName: review.authorName) {
                    ActivityReviewCard(review: review, index: index)
                }
            }
        } header: {
            Text("activity.reviews.title")
        } footer: {
            footer
        }
    }
}

extension ActivityReviewsSection where WriteEntry == EmptyView, Footer == EmptyView {
    init(reviews: ActivityReviews) {
        self.init(reviews: reviews, writeEntry: { EmptyView() }, footer: { EmptyView() })
    }
}

private struct ActivityReviewCard: View {
    @Environment(\.locale) private var locale
    @Environment(\.ugcSafetySubjectID) private var safetySubjectID
    let review: ActivityReview
    let index: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var headLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    }

    private var reportTarget: UGCSafetyReportTarget {
        .activity(activityID: max(1, safetySubjectID ?? 1))
    }

    var body: some View {
        // Mini-program `activity-comment`: name and time, stars, then the text.
        VStack(alignment: .leading, spacing: 8) {
            // At accessibility sizes the name and the date stack instead of squeezing the name word by word.
            headLayout {
                Group {
                    if let name = review.authorName { Text(verbatim: name) }
                    else { Text("activity.reviews.authorUnknown") }
                }
                .font(.headline)
                .accessibilityIdentifier("activity.reviews.author.\(index)")
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }
                if let date = review.createTime {
                    Text(verbatim: LocaleDisplay.civil(date, locale: locale))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            // mp-home r3 (OWNER GOAL P0): MP `activity-comment__stars` repeats `item.rating`, so a review without a
            // rating draws no stars; native hid nothing and printed a bare "—" as data.
            if let rating = review.rating {
                HStack(spacing: 2) {
                    ForEach(0..<5, id: \.self) { star in
                        Image(systemName: star < rating ? "star.fill" : "star")
                    }
                }
                .font(.footnote)
                .foregroundStyle(CYColor.ratingStar)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("a11y.value.ofTotal \(rating) \(5)"))
                .accessibilityIdentifier("activity.reviews.rating.\(index)")
            }
            if let contents = review.contents {
                Text(verbatim: contents)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("activity.reviews.text.\(index)")
            }
            UGCReviewSafetyFooter(
                target: reportTarget,
                subjectTitle: review.contents,
                authorName: review.authorName
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
