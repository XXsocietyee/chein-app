"""Source regressions for observed Club Story UI failures; no Apple execution claim."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


class ClubStoryRuntimeBoundaryChecks(unittest.TestCase):
    def text(self, path):
        return (ROOT / path).read_text()

    def test_fixture_context_wraps_navigation_stack_like_normal_entry(self):
        fixture = self.text('App/ClubStoryFixtureHost.swift')
        stack = fixture.split('NavigationStack {', 1)[1].split('.safeAreaInset', 1)[0]
        self.assertRegex(stack, r'coordinator: store.coordinator\)\s*}\s*//[^\n]*\n\s*\.environment\(\\.clubStoryTemplates, store.templates\)')
        # The production entry already places the same context outside its stack.
        production = self.text('App/ClubGovernanceViews.swift').split('struct ClubGovernanceHomeEntries', 1)[0]
        self.assertIn('NavigationStack { ClubGovernanceWorkspaceView', production)
        self.assertRegex(production, r'coordinator: coordinator\) }\s*\.environment\(')
        self.assertIn('.environment(\\.clubStoryTemplates, storyTemplates)', production)

    def test_gameplay_card_identifier_is_a_leaf_and_does_not_replace_title_identifier(self):
        source = self.text('App/ClubStoryViews.swift').split('struct ClubStoryGameplayCard', 1)[1]
        # CLB-topic-story-09 (fix-r8-club): the image card titles the play in sheetTitle on the scrim.
        # native-r2 club round 2: system .headline on a Group of one Text; Group forwards the identifier to that leaf.
        self.assertRegex(source, r'Group \{\s*if let title = play\.title \{ Text\(verbatim: title\) \}\s*else \{ Text\("discovery\.untitledPlay"\) \}\s*\}\s*\.font\(\.headline\)\s*\.fixedSize\([^\n]+\)\s*\.accessibilityIdentifier\("club.gov.fact.title"\)')
        self.assertRegex(source, r'Text\(verbatim: metaLine\)[^}]*\.accessibilityIdentifier\("club.story.play.\\\(play.id\)"\)')
        self.assertNotRegex(source, r'}\.fixedSize\([^\n]+\)\s*\.accessibilityIdentifier')

    def test_source_reader_owner_and_return_reentry_fences_remain_present(self):
        source = self.text('App/ClubGovernanceViews.swift')
        for guard in ['snapshotContext == context', 'context.authorizationGeneration == access.authorizationGeneration',
                      'context.accessIdentity == ObjectIdentifier(access)', 'context.readerIdentity == templates.readerIdentity',
                      '.onChange(of: sourceRevision)', '.onChange(of: tab)', '.refreshable { await reload() }']:
            self.assertIn(guard, source)
        selection = self.text('App/ClubStoryViews.swift').split('struct ClubStoryTemplateSelection', 1)[1].split('struct ClubStoryEmptyState', 1)[0]
        self.assertIn('templates.readerScope == readerScope', selection)
        self.assertIn('context.readerIdentity == templates.readerIdentity', selection)
        self.assertIn('snapshotGeneration: snapshotGeneration', selection)

    def test_story_fixture_host_stays_transport_and_session_free(self):
        # The ClubStory XCUITest journeys were retired with the legacy App screens (b5040145e).
        fixture = self.text('App/ClubStoryFixtureHost.swift')
        for forbidden in ['AppSession(', 'URLSession', 'ReadApproval(', 'APIConfiguration(']:
            self.assertNotIn(forbidden, fixture)
