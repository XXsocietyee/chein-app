"""UI-3 native behaviour, posts batch (12-24): post, editor, channel, monthly impact.
Source guards from audit A (`native-behaviour-ui3a-1224.md`); each fails when its fault comes back."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L06 = 'CheinUI/Sources/L06Messages/'
L01 = 'CheinUI/Sources/L01Frame/'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


class PostEditorSheetTests(unittest.TestCase):
    """3: 编辑 / 引用 / 展开编辑 present the editor as a sheet, never a push that drops the typed post."""

    def test_post_detail_presents_the_editor_as_a_sheet(self):
        post = read(L06 + 'PostViews.swift')
        opener = body(post, 'private func open(_ id: String', 'session.go(')
        self.assertIn('if CheinLink.to(id) == "post-compose" {', opener)
        self.assertIn('editor = L06EditorRequest(params: context ?? [:])', opener)
        self.assertIn('return', opener[opener.index('"post-compose"'):])
        self.assertIn('.sheet(item: $editor, onDismiss: rereadAfterEdit)', post)
        self.assertIn('L06MessagesScreen(pageID: "post-compose", params: request.params)', post)
        self.assertNotRegex(post, r'session\.go\("post-compose"')

    def test_after_saving_the_post_is_read_again(self):
        post = read(L06 + 'PostViews.swift')
        reread = body(post, 'private func rereadAfterEdit()', '// MARK: - Live data')
        self.assertIn('await loadLive(liveID)', reread)


if __name__ == '__main__':
    unittest.main()
