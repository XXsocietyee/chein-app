"""games-1226 G: source assertions for the free exploration pages. Not Swift execution."""
from pathlib import Path
import json
import unittest
ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class FreeExplorePages1226(unittest.TestCase):
    def setUp(self):
        self.source = read('App/FreeExplorationViews.swift')
        self.run = between(self.source, 'struct FreeExplorationExperienceView: View {', 'struct FreeExplorationStoreView: View {')
        self.store = between(self.source, 'struct FreeExplorationStoreView: View {', 'struct FreeExplorationLockCard: View {')

    def test_failed_read_has_a_retry_on_the_run_and_on_an_open_store(self):
        failure = between(self.run, 'private var loadFailure', 'private var storeReload')
        self.assertIn('actionIdentifier: "playFree.load.retry"', failure)
        self.assertIn('await model.load()', failure)
        self.assertIn('if showsLoadFailure { loadFailure }', self.run)
        self.assertIn('if model.snapshot == nil { storeReload } else { storeDestination(id) }', self.run)
        self.assertIn('actionIdentifier: "playFree.store.retry"', self.store)

    def test_offline_shows_the_last_good_read_without_new_evidence(self):
        self.assertIn('private var canBrowse: Bool { model.hasCurrentMediaSnapshot || model.showsLastGoodRead }', self.run)
        self.assertIn('if canBrowse, let snapshot = model.snapshot {', self.run)
        self.assertIn('model.ending == nil, model.hasCurrentMediaSnapshot {', self.run)
        self.assertIn('if !model.showsLastGoodRead, arrival?.offer(for: node.id) == nil', self.store)

    def test_missing_pass_leads_back_to_registration(self):
        block = between(self.run, 'if snapshot.availability == .registrationRequired {', 'if let reward = model.reward')
        self.assertIn('Button("playx.empty.signup.action") { dismiss() }', block)

    def test_refused_evidence_shows_its_reason(self):
        confirm = between(self.store, 'onConfirm: {', '.onChange(of: model.reward)')
        self.assertLess(confirm.index('await model.submit(review)'), confirm.index('issue = model.unresolved ? nil : model.issue'))
        self.assertEqual(confirm.count('model.submit('), 1)

    def test_weak_location_is_not_reported_as_refused(self):
        control = between(self.source, 'struct PlayArrivalControl: View {', 'struct FreeExplorationVisitSteps')
        weak = control.index('case .locationUnavailable where FreeExplorationExperienceView.freeLocationAuthorized:')
        refused = control.index('case .locationUnavailable:')
        self.assertLess(weak, refused)
        self.assertNotIn('playArrival.location.settings', control[weak:refused])
        self.assertIn('playArrival.location.settings', control[refused:])

    def test_server_reason_goes_through_one_filter(self):
        rule = between(self.source, 'enum FreeExploreServerReason {', '/// 「我已到达」')
        self.assertIn('if LocaleDisplay.isChinese(locale) { return PlayerSafeMessage.display(message) }', rule)
        self.assertNotIn('Text(verbatim: message).font(.body) }\n                    else', self.source.replace('FreeExploreServerReason.text(rejection.message, locale: locale) { Text(verbatim: message).font(.body) }', ''))
        for path in ['App/FreeExploreReceiptResolveScreen.swift', 'App/NativeR2/FreeExplore/NativeFreeExploreBundleDetailView.swift']:
            self.assertIn('FreeExploreServerReason.text(message, locale: locale)', read(path))
        self.assertNotIn('LocalizedStringKey(message)', read('App/FreeExploreReceiptResolveScreen.swift'))

    def test_large_text_is_not_cut(self):
        tile = between(self.source, 'private func storeCard(', 'private func storePhoto(')
        self.assertIn('let wordsBelow = typeSize.isAccessibilitySize', tile)
        self.assertIn('storeWords(node, isDone: isDone, onPhoto: false)', tile)
        self.assertNotIn('lineLimit', tile + between(self.source, 'private func storeWords(', 'private static func fallbackArtwork('))
        self.assertIn('skipsPack || typeSize.isAccessibilitySize ||', self.source)
        self.assertIn('ScrollView { FreeExplorationFragmentCard(fragment: item) { fragment = nil } }', self.run)
        self.assertIn('uncutIntro(node: node, snapshot: snapshot)', self.store)
        self.assertIn('typeSize.isAccessibilitySize ? AnyLayout(VStackLayout', read('App/MPGap/PlayRoam/FreeExplorationEndingLetter.swift'))

    def test_haptics_use_the_shared_service(self):
        for raw in ['UIImpactFeedbackGenerator', '.sensoryFeedback(']:
            self.assertNotIn(raw, self.source)

    def test_catalogue_without_chapters_says_so(self):
        page = read('App/NativeR2/FreeExplore/NativeFreeExploreBundleDetailView.swift')
        self.assertIn('if catalog.items.isEmpty {', page)
        self.assertIn('appLocalized("account.role.merchant", locale: locale)', page)

    def test_reused_words_exist_in_both_languages(self):
        strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        for key in ['playx.empty.signup.action', 'playx.error.mp', 'action.reload', 'objects.flip', 'club.story.noChapters',
                    'account.role.merchant', 'playArrival.rejected.ARRIVE_LOCATION_MISSING']:
            for language in ['en', 'zh-Hans']:
                self.assertTrue(strings[key]['localizations'][language]['stringUnit']['value'], key)


if __name__ == '__main__':
    unittest.main()
