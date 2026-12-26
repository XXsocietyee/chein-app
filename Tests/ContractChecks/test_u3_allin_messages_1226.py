import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L06 = "CheinUI/Sources/L06Messages/"


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class ImNewSignedOut(unittest.TestCase):
    """im-new signed out read the list, got a failure and offered 重试, which failed the same way forever."""

    def test_signed_out_asks_to_sign_in_before_reading(self):
        source = read(L06 + "People.swift")
        load = between(source, "private func loadLive(pulled: Bool = false) async {", "\n    }\n")
        self.assertLess(load.index("guard data.isSignedIn else {"), load.index("await data.conversations()"))
        self.assertIn("liveSignedOut = true", load)
        body = between(source, "var body: some View {", "private func loadLive(")
        self.assertLess(body.index("if live && liveSignedOut {"), body.index("} else if live && liveFailed {"))
        self.assertIn('session.go(CheinLink.to("login"))', body)


class ImListSwipeWithoutActions(unittest.TestCase):
    """A live 消息 row has no swipe actions: a swipe marked it open and the next tap only closed it."""

    def test_a_row_without_actions_ignores_the_swipe(self):
        source = read(L06 + "IMListRow.swift")
        move = between(source, "private func moveRow(_ translation: CGSize) {", "\n    }\n")
        self.assertTrue(move.strip().splitlines()[1].strip().startswith("guard !actions.isEmpty else { return }"))



class BlockedUsersLive(unittest.TestCase):
    """blocked-users: 移出 sent a new unblock for every tap while one waited; signed out had no way to sign in."""

    def setUp(self):
        source = read(L06 + "PeopleViews.swift")
        self.page = between(source, "struct BlockedUsersView: View {", "// MARK: - social-privacy")

    def test_one_unblock_per_row_until_the_server_answers(self):
        remove = between(self.page, "private func remove(_ person: L06PeopleBlocked, at index: Int) {", "\n    }\n}")
        self.assertLess(remove.index("guard removing.insert(person.id).inserted else { return }"),
                        remove.index("await safety.unblock(memberID: memberID)"))
        self.assertIn("defer { removing.remove(person.id) }", remove)
        self.assertIn(".disabled(removing.contains(person.id))", self.page)

    def test_no_answer_rereads_the_list_and_is_never_done(self):
        remove = between(self.page, "private func remove(_ person: L06PeopleBlocked, at index: Int) {", "\n    }\n}")
        unconfirmed = remove.index("if result == .unconfirmed { await loadLive(pulled: true) }")
        self.assertLess(unconfirmed, remove.index('session.toast("已移出黑名单"'))

    def test_signed_out_offers_sign_in(self):
        signed = between(self.page, 'title: CheinCopy(zh: "登录后查看黑名单"', "} else if liveFailed != nil {")
        self.assertIn('session.go(CheinLink.to("login"))', signed)

    def test_a_row_is_one_element(self):
        self.assertIn(".accessibilityElement(children: .combine)", self.page)
        self.assertNotIn(".accessibilityElement(children: .contain)\n            .accessibilityLabel(Text(person.name.text(lang)))", self.page)


class PostPublishWithoutAnswer(unittest.TestCase):
    """post-compose: a publish with no answer said 发布失败 with 重试, and 重试 built a new post (a second one)."""

    def test_no_answer_is_its_own_result(self):
        self.assertIn("case unconfirmed", between(read(L06 + "L06MessagesData.swift"), "public enum L06PostComposeResult", "}"))
        confirm = between(read("App/CheinDataL06MessagesLive.swift"), "func confirmPost(acceptGuideline: Bool)", "/// V17")
        self.assertLess(confirm.index("case .unknown:"), confirm.index('default: return .failed(message: "")'))
        self.assertIn("return .unconfirmed", confirm)

    def test_the_editor_sends_no_second_post(self):
        source = read(L06 + "PostComposeSheet.swift")
        case = between(source, "case .unconfirmed:", "case .failed(let message):")
        self.assertIn("failed = false", case)
        self.assertIn("publishUnconfirmed = true", case)
        publish = between(source, "private func livePublish() {", "\n    }\n")
        self.assertLess(publish.index("guard !publishUnconfirmed else {"), publish.index('phase = "submitting"'))


class PostDeleteAndCommentLike(unittest.TestCase):
    """post-detail: a delete with no answer said 没有提交成功 and held every later delete."""

    def test_a_delete_without_answer_is_read_back(self):
        live = read("App/CheinDataCommunityLive.swift")
        delete = between(live, "func delete(postID: Int) async -> CheinSafetyResult {", "private func send(")
        self.assertIn("case .unknown(target): return await settleUnknownDelete(postID: postID)", delete)
        self.assertIn("deletion.resolveUnknown(stillPresent: true)", delete)
        self.assertIn("deletion.resolveUnknown(stillPresent: false)", delete)
        self.assertEqual(delete.count("return .unconfirmed"), 6)  # the post read back 3, the comment read back 3

    def test_one_post_delete_at_a_time(self):
        source = read(L06 + "PostViews.swift")
        delete = between(source, "private func deleteLive(_ id: Int) {", "\n    }\n")
        self.assertLess(delete.index("guard !deletingPost else { return }"), delete.index("await community.delete(postID: id)"))


class ClosedGroupChatIsReadOnly(unittest.TestCase):
    """channel-chat read as closed kept a composer and 打个招呼 whose sends were silently dropped."""

    def test_a_closed_chat_has_the_read_only_line(self):
        line = between(read(L06 + "U3ChatLive.swift"), "var readOnlyLine: CheinCopy? {", "\n    }\n")
        self.assertIn("let closed: Bool = phase == .failed(.closed)", line)
        self.assertIn("guard phase == .ready || closed else { return nil }", line)
        self.assertIn("if ended || closed {", line)


if __name__ == "__main__":
    unittest.main()
