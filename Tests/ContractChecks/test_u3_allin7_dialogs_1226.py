"""ui-3 all-in 7, area dialogs (12-26): largest text and VoiceOver of action lists, the message list bar and
short chats. Source contracts only; the Swift rule of where a chat opens is tested in
CheinUI/Tests/L06MessagesTests/ChatFootTests.swift (ChatOpensAtEndTests)."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI/Sources"
PLAYER_FOLDERS = ["L01Frame", "L02Discover", "L06Messages", "L11Checkout", "L12Passes", "L13Orders", "L14Wallet", "L17Topics"]


def read(path):
    return (ROOT / path).read_text()


def code(text):
    """The source without // comments, so a note that names the old call does not count."""
    return "\n".join(line.split("//")[0] for line in text.splitlines())


class ActionListsUseTheKit(unittest.TestCase):
    def test_no_direct_confirmation_dialog_in_the_player_folders(self):
        # QA-564: a direct confirmationDialog is a narrow popover at the accessibility sizes; cheinActions is not.
        offenders = []
        for folder in PLAYER_FOLDERS:
            for path in sorted((SOURCES / folder).rglob("*.swift")):
                for number, line in enumerate(code(path.read_text()).splitlines(), 1):
                    if ".confirmationDialog(" in line:
                        offenders.append(f"{path.relative_to(SOURCES)}:{number}")
        self.assertEqual(offenders, [])

    def test_the_seven_lists_keep_their_words(self):
        expected = {
            "CheinUI/Sources/L06Messages/PostComposeSheet.swift": ["要保存为草稿吗？", "保存草稿", "不保存", "继续编辑", "放弃这篇帖文？"],
            "CheinUI/Sources/L06Messages/U3ChatPhotosViewer.swift": ["撤回这张照片？", "所有成员将无法查看。", "撤回"],
            "CheinUI/Sources/L06Messages/U3ChannelInfoManage.swift": ["查看资料", "取消管理员"],
            "CheinUI/Sources/L17Topics/Topics.swift": ["CheinPhoneLinkText.feedback", "CheinData.samplesAllowed"],
            "CheinUI/Sources/L17Topics/U3MyProjectsTemplates.swift": ["删除玩法", "改为从玩法库下架", "用它做玩法模板", "编辑信息", "已经用了它的玩法模板会停用这一关"],
        }
        for path, words in expected.items():
            src = read(path)
            self.assertIn(".cheinActions(", src, path)
            for word in words:
                self.assertIn(word, src, f"{path}: {word}")

    def test_the_acted_on_row_is_kept_when_a_list_closes(self):
        # The flag goes back to false on close; the row stays, so the title and the action still name it.
        templates = code(read("CheinUI/Sources/L17Topics/U3MyProjectsTemplates.swift"))
        for row, flag in [("deleting", "deleteAsk"), ("gameMenu", "gameMenuAsk"), ("deletingGame", "deleteGameAsk")]:
            self.assertNotIn(f"Binding(get: {{ {row} != nil }}", templates)
            self.assertIn(f"isPresented: ${flag}", templates)
            self.assertRegex(templates, rf"{row} = row\s+{flag} = true")
        manage = code(read("CheinUI/Sources/L06Messages/U3ChannelInfoManage.swift"))
        self.assertNotIn("adminActionShown", manage)
        self.assertRegex(manage, r"adminAction = person\s+adminActionAsk = true")
        photos = code(read("CheinUI/Sources/L06Messages/U3ChatPhotosViewer.swift"))
        self.assertIn("guard let target = item else { return [] }", photos)
        self.assertIn("recall(target)", photos)


class MessageListBar(unittest.TestCase):
    def test_capped_bar_icons_name_themselves(self):
        # QA-565: the bar is held at .xLarge, so the large content viewer carries the name at the largest sizes.
        src = code(read("CheinUI/Sources/L06Messages/IMListView.swift"))
        self.assertIn(".dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)", src)
        more = src.split('.accessibilityIdentifier("im-list.more")')[0].rsplit("Menu {", 1)[1]
        self.assertIn('accessibilityShowsLargeContentViewer { Label(CheinCopy(zh: "更多", en: "More").text(lang), systemImage: "ellipsis") }', more)
        self.assertIn('accessibilityShowsLargeContentViewer { Label(CheinCopy(zh: "新消息", en: "New message").text(lang), systemImage: "pencil") }', src)


class ShortChatsOpenAtTheTop(unittest.TestCase):
    def test_a_chat_without_messages_opens_at_the_top(self):
        # QA-566: a live empty room reads as "normal" (U3ChatLive.modelPhase), so the empty test must be its own.
        src = code(read("CheinUI/Sources/L06Messages/ChatView.swift"))
        rule = src.split("static func opensAtEnd(")[1].split("\n    }")[0]
        self.assertIn("if empty { return false }", rule)
        self.assertIn("empty: model.messages.isEmpty", src)
        self.assertIn(".defaultScrollAnchor(opensAtEnd ? .bottom : .top)", src)

    def test_the_request_waiting_page_opens_at_the_top(self):
        src = code(read("CheinUI/Sources/L06Messages/U3ImRequestsWaiting.swift"))
        self.assertNotIn(".defaultScrollAnchor(.bottom)", src)
        self.assertIn(".defaultScrollAnchor(.top)", src)


if __name__ == "__main__":
    unittest.main()
