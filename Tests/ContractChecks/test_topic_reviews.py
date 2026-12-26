"""Topic review projection/source wiring only; not Apple runtime acceptance."""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]


class TopicReviewChecks(unittest.TestCase):
    def read(self, path):
        return (ROOT / path).read_text()

    def test_summary_uses_loaded_detail_and_keeps_existing_composer_and_scope(self):
        model = self.read('Core/TopicContracts.swift')
        self.assertIn('public let reviews: TopicReviews', model)
        self.assertIn('reviews = try TopicReviews(from: decoder)', model)
        view = self.read('App/TopicDetailView.swift')
        # ca5d68c11 (MP card layout): TopicReviewsContent was inlined into reviewsSectionCard. The card is still
        # titled topic.comments, reads only the loaded detail's reviews, and holds the tappable empty card and the list.
        self.assertEqual(view.count('reviewsSectionCard(value)'), 1)
        card = view.split('private func reviewsSectionCard(_ value: TopicDetail) -> some View {', 1)[1].split('\n    private func ', 1)[0]
        self.assertTrue(card.lstrip().startswith('let reviews = value.reviews\n        return CYGroupedSectionCard("topic.comments") {'), card[:200])
        empty = card.split('if reviews.preview.isEmpty {', 1)[1].split('} else {\n                    Text("topic.reviews.previewUnavailable")', 1)[0]
        self.assertIn('if reviews.hasConfirmedNoReviews {\n                    Button { asSignedIn { showsReview = true } } label: {', empty)  # R9-PC-BN-4: tappable empty card
        self.assertIn('.accessibilityIdentifier("topic.reviews.empty")', empty)
        self.assertIn('ForEach(Array(reviews.preview.enumerated()), id: \.offset)', card)  # plain list
        self.assertNotIn('reader.', card)
        self.assertNotIn('await ', card.split('if let total = reviews.commentCount', 1)[0])
        header = view.split('private func topicReviewSummaryHeader(_ reviews: TopicReviews) -> some View {', 1)[1].split('\n    private func ', 1)[0]
        self.assertIn('Button { asSignedIn { showsReview = true } } label: {\n                // MP index.wxml:296 写评价.\n                Text("context.review.title")', header)
        self.assertIn('.accessibilityLabel(Text("context.review.title"))', header)
        self.assertIn('ContextualReviewComposer(target: .topic(id)', view)
        self.assertNotIn('if value.comments.isEmpty', view)
        self.assertNotIn('if let rating = value.averageRating', view)
        for token in ['phase = .idle; loadedKey = nil',
                      'guard operation == generation, captured == key, !Task.isCancelled else { return }',
                      'else if phase.isLoading || loadedKey != key',
                      '.task(id: key)', '.onDisappear { loads.cancel(); generation += 1; settleLoading() }',
                      'if value.showStoryPaywall', 'ForEach(Array(value.chapters.enumerated())']:
            self.assertIn(token, view)

    def test_bounded_preview_is_not_total_rating_or_authority(self):
        model = self.read('Core/TopicReviews.swift')
        for token in ['case averageRating, commentCount, commentList',
                      'guard preview.count <= 5 else { throw APIError.malformedResponse }',
                      'commentCount == 0 && preview.isEmpty',
                      '$0.isFinite && (0...5).contains($0)',
                      '(1...5).contains($0)',
                      'case memberNickname, createTime, rating, contents']:
            self.assertIn(token, model)
        for token in ['commentCount = preview.count', 'reduce(', 'memberId', 'ownerId', '/api/',
                      'URLSession', 'token', 'phone', 'chaptersList', 'isSignUp', 'isOwner']:
            self.assertNotIn(token, model)

    def test_spoiler_veil_is_local_display_only(self):
        # MP wave2 rev-spoiler: one local reveal; no request, route, write or remote image.
        veil = self.read('App/TopicReviewSpoilerVeil.swift')
        self.assertIn('Button { revealed = true }', veil)
        self.assertIn('topic.reviews.spoiler.cta', veil)
        for token in ['NavigationLink', 'URLSession', '.task(', 'AsyncImage', 'https://', 'openURL']:
            self.assertNotIn(token, veil)

    def test_unknown_empty_and_plain_text_are_accessible_and_bilingual(self):
        view = self.read('App/TopicReviewsContent.swift')
        for token in ['if !reviews.hasConfirmedNoReviews', 'if let average = reviews.averageRating',
                      'if let count = reviews.commentCount', 'if reviews.preview.isEmpty',
                      'Text("topic.reviews.previewUnavailable")', 'Text("topic.reviews.empty")',
                      'Text(verbatim: contents)', 'Text(verbatim: name)',
                      # en-layout r3: the server date is re-rendered for English (Chinese and unparsable text unchanged).
                      'Text(verbatim: LocaleDisplay.civil(date, locale: locale))',
                      'ForEach(Array(reviews.preview.enumerated()), id: \\.offset)',
                      '.textSelection(.enabled)', '.fixedSize(horizontal: false, vertical: true)']:
            self.assertIn(token, view)
        for token in ['Button', 'NavigationLink', 'URLSession', '.task(', '@State', '.lineLimit(',
                      'Image(', 'AsyncImage', 'https://']:
            self.assertNotIn(token, view)
        catalog = json.loads(self.read('Resources/Localizable.xcstrings'))['strings']
        for suffix in ['average', 'total', 'rating', 'ratingUnknown', 'countUnknown',
                       'empty', 'previewUnavailable', 'previewHint', 'authorUnknown', 'textUnavailable']:
            self.assertEqual(set(catalog['topic.reviews.' + suffix]['localizations']), {'en', 'zh-Hans'})

    def test_domain_and_ui_coverage_is_authored(self):
        tests = self.read('Tests/CoreTests/TopicReviewsTests.swift')
        for token in ['testReadsServerScoreAndTotalSeparatelyFromPreview',
                      'testMissingAndNullMetadataStayUnknown', 'testKnownZeroIsDistinctFromAnUnavailablePreview',
                      'testRatingsAndCountsAreValidatedWithoutCoercionOrClamping',
                      'testMalformedListsAndRowsCannotBecomeEmptySuccess',
                      'testPreviewIsBoundedToFiveRowsWithoutDeduplicatingUnnamedReviews',
                      'testBlankDisplayFieldsStayUnavailableAndRealTextIsPreserved',
                      'testReviewsCannotProvideStoryUnlockOrPublisherAuthority']:
            self.assertIn(token, tests)
        fixture = self.read('App/TopicFixtureSupport.swift')
        self.assertTrue(fixture.startswith('#if DEBUG'))
        self.assertIn('reviews, reviewsEmpty, reviewsUnknown', fixture)
        self.assertNotIn('https://', fixture)


if __name__ == '__main__':
    unittest.main()
