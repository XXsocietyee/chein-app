"""UI-3 discover standard (12-23): my-likes in live is honest. Source guards (no Swift compiler on Linux)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
PAGE = 'CheinUI/Sources/L02Discover/SavedNotify.swift'
DATA = 'CheinUI/Sources/L02Discover/L02DiscoverSocialData.swift'
KIT = 'CheinUI/Sources/L02Discover/L02SNKit.swift'
ADAPTER = 'App/CheinDataL02DiscoverSocialLive.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def my_likes():
    source = read(PAGE)
    return source.split('struct L02MyLikes: View {', 1)[1].split('// MARK: - 通知 (notifications)', 1)[0]


class MyLikesLiveTests(unittest.TestCase):
    def test_live_post_opens_post_detail_with_its_generation(self):
        body = my_likes()
        self.assertIn('session.open(CheinLink.to("post-detail"), params: params)', body)
        self.assertIn('if liveLegacy.contains(post.id) { params["generation"] = "legacy" }', body)
        # Samples keep the prototype square page; every opener goes through openPost.
        self.assertIn('session.open(CheinLink.to("square"), item: post.id)', body)
        self.assertEqual(body.count('CheinLink.to("square")'), 1)
        self.assertIn('.onTapGesture { openPost(post) }', body)
        # post-detail reads generation from its params (legacy creativesquare vs community).
        self.assertIn('context["generation"] != "legacy"', read('CheinUI/Sources/L06Messages/PostViews.swift'))
        self.assertIn('legacy: row.generation == .legacySquare', read(ADAPTER))

    def test_live_heart_is_not_a_button(self):
        body = my_likes()
        live = body.split('if isLive {\n                    // Live: liking from here has no write', 1)[1].split('} else {', 1)[0]
        self.assertNotIn('Button', live)
        # Look social 1224: the count is written 1,284 / 1.2万 (threads.js fmt), see test_look_social_1224.CountsWritten.
        self.assertIn('lineLabel("heart", L02Format.social(post.likes, lang: lang), CheinPaper.ink2)', live)

    def test_live_faces_are_real(self):
        body = my_likes()
        self.assertIn('L02SNFace(name: post.who.text(lang), url: liveFaces[post.id], size: 34)', body)
        self.assertIn('authorAvatar: Self.picture(row.avatar)', read(ADAPTER))
        kit = read(KIT)
        self.assertIn('struct L02SNFace: View', kit)
        face = kit.split('struct L02SNFace: View', 1)[1]
        self.assertNotIn('L02Pic.avatar', face)
        self.assertIn('CheinRemotePicture(url: link) { _ in letter }', face)

    def test_stronghold_tab_only_with_samples(self):
        body = my_likes()
        self.assertIn('if isLive && !nodesOffered { return [L02Copy.posts.text(lang), L02Copy.themes.text(lang)] }', body)
        self.assertIn('let nodes: [L02Fav] = isLive ? (liveNodes ?? []) : L02Favs.nodes', body)
        self.assertIn('tab = min(max(index, 0), tabs.count - 1)', body)

    def test_all_loaded_only_when_true(self):
        body = my_likes()
        self.assertIn('if showsLoadedLine {', body)
        # Batch 28: the line follows the paging of each list (L02SavedPaging), which ends only when the server's list does.
        self.assertIn("return currentPaging?.ended ?? true", body)
        self.assertIn('more: value.postsHaveMore', body)
        self.assertIn('more: value.topicsHaveMore', body)
        self.assertIn('postsHaveMore: posts.hasMore, topicsHaveMore: topics.hasMore', read(ADAPTER))
        self.assertIn('public let postsHaveMore: Bool', read(DATA))

    def test_hidden_keys_carry_the_kind(self):
        body = my_likes()
        self.assertIn('static func favKey(_ kind: String, _ id: String) -> String { "\\(kind):\\(id)" }', body)
        self.assertIn('unsave(Self.favKey("post", post.id))', body)
        self.assertIn('unsave(Self.favKey(item.kind, item.id))', body)
        self.assertNotIn('hiddenFavs.insert(id)', body)
        self.assertNotIn('hiddenFavs.contains($0.id)', body)
        self.assertNotIn('contains(where: { $0.id == id }) ? "post" : "topic"', body)

    def test_no_empty_picture_box_and_voiceover_opens(self):
        body = my_likes()
        self.assertIn('if !isLive || post.imageURL != nil {', body)
        self.assertIn('.accessibilityAction { openPost(post) }', body)

    def test_undo_bar_stays(self):
        self.assertIn('session.beginUndo(L02SNCopy.unsaved)', my_likes())


if __name__ == '__main__':
    unittest.main()
