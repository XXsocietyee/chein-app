"""UI-3 all-in 5, orders2 (12-26): the functions the order pages missed, each guarded by the shape of its repair.

Source guards for CheinUI/Sources/L13Orders, L14Wallet and the L13 / L14 live adapters.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


DETAIL = 'CheinUI/Sources/L13Orders/OrderDetailView.swift'
PARTS = 'CheinUI/Sources/L13Orders/OrderDetailParts.swift'
DATA = 'CheinUI/Sources/L13Orders/L13OrdersData.swift'
LIVE13 = 'App/CheinDataL13OrdersLive.swift'


class ExploreCompletionOnOrderDetailTests(unittest.TestCase):
    """(2) FN rows 47 and 114: stamps, rewards and the next edition of a finished explore order come from
    `api/registration/explore-completion`, never from the samples."""

    def test_the_data_protocol_has_a_completion_read_with_a_nil_default(self):
        data = read(DATA)
        self.assertIn('func completion(id: String) async -> L13Completion?\n}', data)
        self.assertIn('func completion(id: String) async -> L13Completion? { nil }', data)

    def test_the_live_adapter_reads_through_the_reviewed_provider_and_the_order_facts(self):
        live = read(LIVE13)
        read_fn = body(live, 'func completion(id: String) async -> L13Completion? {', '\n    }\n')
        self.assertIn('session.exploreCompletionProvider', read_fn)
        self.assertIn('ExploreCompletionTarget(order: row', read_fn)
        self.assertIn('readOrders[id]', read_fn)
        self.assertIn('return nil', read_fn)
        self.assertIn('readOrders[id] = row', live)

    def test_the_mapping_drops_a_shell_and_uncredited_awards(self):
        mapping = body(read(LIVE13), 'static func completion(_ value: ExploreCompletionSnapshot) -> L13Completion? {', '\n    }\n')
        self.assertIn('guard value.hasTopic else { return nil }', mapping)
        self.assertIn('if value.awards.credited {', mapping)

    def test_live_blocks_replace_the_samples_and_the_next_edition_opens_its_theme(self):
        detail = read(DETAIL)
        self.assertIn('} else if let completion {\n                    L13LiveCompletionBlocks(completion: completion)', detail)
        self.assertIn('session.go("topic-detail", params: ["id": topic])', detail)
        self.assertIn('kv(L13LiveCompletionCopy.noNextEdition, "")', detail)
        load = body(detail, 'private func loadCompletion() async {', '\n    }\n')
        self.assertIn('guard let data = session.data, paid else { return }', load)
        self.assertIn('guard !Task.isCancelled', load)

    def test_live_blocks_have_no_sample_text_or_buttons(self):
        parts = read(PARTS)
        blocks = parts[parts.index('struct L13LiveCompletionBlocks: View'):]
        for sample in ('L13Fixtures', 'pointsPlus', 'collectedCount', 'Button'):
            self.assertNotIn(sample, blocks)
        self.assertIn('typeSize.isAccessibilitySize ? 1 : 3', blocks)


if __name__ == '__main__':
    unittest.main()
