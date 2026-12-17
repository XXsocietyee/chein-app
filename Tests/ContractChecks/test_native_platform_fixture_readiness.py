"""Advisory source regressions; actual navigation still requires Apple execution."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class NativePlatformFixtureReadinessChecks(unittest.TestCase):
    def test_runtime_keeps_the_same_state_lifetime_as_its_fixture_graph(self):
        source = (ROOT / 'App/NativePlatformFixtureHost.swift').read_text()
        host = source.split('@MainActor struct NativePlatformFixtureHost: View {', 1)[1]

        def check(text):
            for name, kind in [('data', 'NativePlatformFixtureData'),
                               ('advanced', 'PlayAdvancedCoordinator'),
                               ('runtime', 'NativePlatformRuntime')]:
                self.assertIn(f'@State private var {name}: {kind}', text)
                self.assertIn(f'_{name} = State(initialValue:', text)
            self.assertNotIn('private let runtime:', text)

        check(host)
        with self.assertRaises(AssertionError):
            check(host.replace('@State private var runtime:', 'private let runtime:'))
        self.assertTrue(source.startswith('#if DEBUG'))
        self.assertNotIn('URLSession', source)

    def test_both_real_navigation_links_wait_for_current_loaded_state(self):
        source = (ROOT / 'App/NativePlatformFixtureHost.swift').read_text()
        links = source.split('var body: some View {', 1)[1].split('Text(verbatim: String(data.requests))', 1)[0]
        self.assertEqual(links.count('NavigationLink('), 2)
        self.assertEqual(links.count('.disabled(!advanced.canInteract)'), 2)
        self.assertEqual(links.count('.accessibilityValue(Text(verbatim: advanced.phase))'), 2)
        for kind in ['steps', 'timeWindow']:
            self.assertIn(f'PlayKitScreen(model: advanced, kind: .{kind})', links)
        self.assertIn('.task { await advanced.start() }', source)


