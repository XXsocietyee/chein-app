"""community-1226 (all-in 2): the open points 1, 2, 4, 5, 6 and 9 of #1312 after #1319."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


class SharedFailureTextTests(unittest.TestCase):
    """#1312 point 1: the server's sentence only on the Chinese page and only when a player may read it."""

    def test_failure_text_filters_the_server_sentence(self):
        src = read("CheinUI/Sources/CheinRoute/CheinSafety.swift")
        text = body(src, "public static func failureText(")
        self.assertNotIn("(message, message)", text)
        self.assertIn("serverSentence(message)", text)
        self.assertIn("return (sentence, own.en)", text)
        rule = body(src, "public static func serverSentence(")
        for part in ("text.count <= 80", '"exception"', '"error"', "0x4E00...0x9FFF"):
            self.assertIn(part, rule)


class CommunityWriteResultTests(unittest.TestCase):
    """#1312 point 2: no answer is not confirmed; a refusal keeps the coordinator's sentence (#1319)."""

    def test_unknown_is_unconfirmed_and_refusal_keeps_its_sentence(self):
        src = read("App/CheinDataCommunityLive.swift")
        result = body(src, "static func result(")
        self.assertIn("case .unknown: return .unconfirmed", result)
        self.assertIn("case .rejected: return .failed(message: refusal)", result)
        self.assertNotIn(".rejected, .unknown", result)
        self.assertIn("session.socialActionCoordinator.refusal(target: target, generation: command.requiredGeneration)", src)

    def test_a_comment_goes_out_once_per_tap(self):
        src = read("CheinUI/Sources/L06Messages/PostViews.swift")
        comment = body(src, "private func commentLive(")
        self.assertLess(comment.index("guard !sending else { return }"), comment.index("sending = true"))
        self.assertIn("if result == .unconfirmed { await loadLive(id, keepShown: true) }", comment)
        self.assertEqual(comment.count("community.comment("), 1)


class PollWithoutAnswerTests(unittest.TestCase):
    """#1312 points 4 and 5: vote and end without an answer; the poll form's refusal line."""

    def test_vote_and_end_without_an_answer_say_not_confirmed(self):
        chat = read("CheinUI/Sources/L06Messages/ChatLive.swift")
        vote = body(chat, "func voteLive(")
        self.assertLess(vote.index("live.pollNotConfirmed"), vote.index("投票没有成功"))
        end = body(chat, "func endLivePoll(")
        self.assertLess(end.index("live.pollNotConfirmed"), end.index("投票没有结束"))
        store = read("CheinUI/Sources/L06Messages/U3ChatLive.swift")
        self.assertEqual(store.count("pollNotConfirmed = data.pollNotConfirmed(messageID: messageID, conversationID: conversationID)"), 2)
        live = read("App/CheinDataL06MessagesLive.swift")
        self.assertIn("return owner.visiblePhase == .unknown", body(live, "func pollNotConfirmed("))

    def test_poll_refusal_only_on_the_chinese_page(self):
        src = read("CheinUI/Sources/L06Messages/ChatPoll.swift")
        self.assertIn("lang == .en ? nil : CheinSafety.serverSentence(refusal)", src)
        self.assertIn("CheinFieldFooter(error: shownRefusal ??", src)
        self.assertNotIn("CheinFieldFooter(error: refusal ??", src)


class SignedOutChatLinkTests(unittest.TestCase):
    """#1312 point 6: a chat link opened signed out offers 登录."""

    def test_signed_out_chat_offers_sign_in(self):
        src = read("CheinUI/Sources/L06Messages/Catalog.swift")
        self.assertEqual(src.count("} else if U3ChatLive.data?.isSignedIn == false {"), 2)
        gate = body(src, "private struct L06ChatSignedOut", "\n}\n")
        self.assertIn('session.go(CheinLink.to("login"))', gate)
        self.assertIn("登录后查看消息", gate)


class LivePostPhotosTests(unittest.TestCase):
    """#1312 point 9: a live post's photos on post-detail."""

    def test_live_post_photos_reach_the_page(self):
        live = read("App/CheinDataL06MessagesLive.swift")
        self.assertIn("photos: post.images)", live)
        views = read("CheinUI/Sources/L06Messages/PostViews.swift")
        self.assertNotIn("text: CheinCopy(zh: post.body, en: post.body), images: 0,", views)
        self.assertIn("images: post.photos.count", views)
        self.assertIn("if let livePost, livePost.id == item.id { return Array(livePhotos.prefix(item.images)) }", views)
        kit = read("CheinUI/Sources/L06Messages/PostKit.swift")
        self.assertIn("CheinRemotePicture(url: url, mode: mode", kit)
        self.assertIn('text.lowercased().hasPrefix("https://")', kit)


if __name__ == "__main__":
    unittest.main()
