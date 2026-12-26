"""Fourteenth group, area templates (ui-3, 12-26): mini-program gaps on the template pages and my-likes.

Each test reads the Swift source (no toolchain here) and pins the built point.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / 'CheinUI/Sources'


def code(rel):
    """The file without its comment lines."""
    lines = (SRC / rel).read_text(encoding='utf-8').splitlines()
    return '\n'.join(line for line in lines if not line.lstrip().startswith('//'))


def block(source, start):
    """From `start` to the end of its block, by indentation."""
    at = source.index(start)
    indent = re.match(r' *', source[source.rfind('\n', 0, at) + 1:]).group(0)
    return source[at:source.index(f'\n{indent}}}', at)]


class TopicTemplateShare(unittest.TestCase):
    """(1) topic-template-detail 分享主题模板 with its own link, only while that link exists."""

    def test_link_has_the_core_form(self):
        kit = code('L17Topics/TemplatesFidKit.swift')
        link = block(kit, 'enum L17TplShareLink {')
        self.assertIn('guard id > 0 else { return nil }', link)
        self.assertIn('link("pages/templatedetail/topic-detail/index?id=\\(id)")', link)
        self.assertIn('CheinShareLink.link($0)', link)
        core = (ROOT / 'Core/PublicContentShareLink.swift').read_text(encoding='utf-8')
        self.assertIn('reviewedPage("pages/templatedetail/topic-detail/index", items: [URLQueryItem(name: "id", value: String(id))])', core)
        intake = (ROOT / 'App/NativeSessionLinkIntake.swift').read_text(encoding='utf-8')
        self.assertIn('"pages/templatedetail/topic-detail/index"', intake)

    def test_share_is_drawn_only_with_the_link(self):
        theme = block(code('L17Topics/Templates.swift'), 'struct L17TopicTemplateDetail: View {')
        link = block(theme, 'private var shareLink: String? {')
        self.assertIn('guard liveMode, let id = L17Live.themeServerID(themeKey) else { return nil }', link)
        self.assertIn('L17TplShareLink.topicTemplate(id: id)', link)
        self.assertIn('hasTrailing: showsShare', theme)
        self.assertIn('if showsShare {\n                L17IconButton(name: "ellipsis"', theme)
        self.assertIn('if showsShare {\n                    L17TplDockShare(', theme)
        self.assertIn('if CheinData.samplesAllowed || shareLink != nil { session.present(.share(shareLine, link: shareLink)) }', theme)
        # Release menu: share alone, no copy-link or report rows.
        self.assertIn('items: L17Live.isLive ? [\n                        L17MenuItem(id: "td-share"', theme)


class SavedNodeShare(unittest.TestCase):
    """(4) my-likes: a saved 据点 shares like a saved theme, only with its own link."""

    def test_node_share_uses_the_poi_page(self):
        saved = code('L02Discover/SavedNotify.swift')
        node = block(saved, 'static func node(id: String, name: String')
        self.assertIn('guard let poiID = Int(key), poiID > 0, let address = link("subpackageRoam/poi-detail/index?poiId=\\(poiID)") else { return nil }', node)
        self.assertIn('CheinShareLink.link($0)', node)
        core = (ROOT / 'Core/PublicContentShareLink.swift').read_text(encoding='utf-8')
        self.assertIn('URL(string: "\\(origin)\\(path)?poiId=\\(id)")', core)
        # The saved node's id is the server's poiId.
        gap = (ROOT / 'Core/PlayerGapRoutes.swift').read_text(encoding='utf-8')
        self.assertIn('guard let id = raw["poiId"].tolerantInteger, id > 0 else { return nil }', gap)

    def test_card_offers_it_only_live_with_a_link(self):
        saved = code('L02Discover/SavedNotify.swift')
        item = block(saved, 'private func shareItem(_ item: L02Fav) -> L02SavedShare? {')
        self.assertIn('guard isLive else { return nil }', item)
        self.assertIn('if item.kind == "node" { return L02SavedShare.node(id: item.id, name: item.name.text(lang)) }', item)
        self.assertIn('private func canShare(_ item: L02SavedShare?) -> Bool { !isLive || item != nil }', saved)


if __name__ == '__main__':
    unittest.main()
