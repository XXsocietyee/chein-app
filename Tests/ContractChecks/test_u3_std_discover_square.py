"""UI-3 discover standard (12-23): a live post opens L06 post-detail; square stays the sample page. Source guards."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class SquareLiveEntryTests(unittest.TestCase):
    def test_scanned_post_opens_post_detail(self):
        adapter = read('App/CheinDataL02DiscoverSocialLive.swift')
        self.assertIn('case .post: return "post-detail"', adapter)
        self.assertNotIn('case .post: return "square"', adapter)
        self.assertIn('.open(page: page, params: ["id": String(target.id)])', adapter)
        # post-detail reads the numeric `id` as the live post.
        self.assertIn('?? context["id"] ?? fallback', read('CheinUI/Sources/L06Messages/PostViews.swift'))

    def test_my_likes_live_opens_post_detail(self):
        self.assertIn('session.open(CheinLink.to("post-detail"), params: params)',
                      read('CheinUI/Sources/L02Discover/SavedNotify.swift'))


if __name__ == '__main__':
    unittest.main()
