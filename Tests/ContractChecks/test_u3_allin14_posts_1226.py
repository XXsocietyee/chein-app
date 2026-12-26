"""ui-3 all-in 14, area posts (12-26): the theme card of a live post, on the 帖文 feed and on post-detail.

Each test reads the source it pins; the Swift type check runs on ui-3's Mac.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FEED = "CheinUI/Sources/L01Frame/L01PostFeed.swift"
VIEWS = "CheinUI/Sources/L06Messages/PostViews.swift"
LIVE = "App/CheinDataCommunityLive.swift"


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


def body(source: str, signature: str) -> str:
    """The text from `signature` up to the next declaration at the same indent."""
    start = source.index(signature)
    indent = signature[: len(signature) - len(signature.lstrip(" "))] or source[:start].rsplit("\n", 1)[-1]
    rest = source[start + len(signature):]
    nxt = re.search(r"\n" + re.escape(indent) + r"(?:private |static |fileprivate |public |@MainActor|func |var |struct |enum |// MARK)", rest)
    return signature + (rest[: nxt.start()] if nxt else rest)


class TryItOpensTheTheme(unittest.TestCase):
    """(1) 试玩 on a live theme card opens topic-detail, where the play starts under that theme's sign-in and
    ticket rules (a direct start from the post is not possible: topic-detail reads the start offer)."""

    def test_feed_card_has_a_live_try_it(self):
        src = read(FEED)
        acts = body(src, "    static func livePlayActs(topicID: Int, remix: Bool) -> [L01PlayAct] {")
        self.assertIn('CheinCopy(zh: "试玩", en: "Try it"), page: "topic-detail", params: params', acts)
        self.assertIn('["id": String(topicID)]', acts)
        self.assertNotIn("看看模板", acts)
        card = body(src, "    private func playCard(")
        self.assertIn("acts = Self.livePlayActs(topicID: topic, remix: offersRemix)", card)
        self.assertIn("if !acts.isEmpty {", card)
        self.assertIn("session.open(acts[i].page, params: acts[i].params)", card)
        # The sample row stays the approved three, only without a live post.
        self.assertIn('page: "publish-topic", params: [:], primary: true', card)

    def test_post_detail_card_has_try_it(self):
        src = read(VIEWS)
        card = body(src, "    private func livePlayCard(topicID: Int) -> some View {")
        self.assertIn('livePlayAction(CheinCopy(zh: "试玩", en: "Try it"), primary: false)', card)
        self.assertIn('session.go("topic-detail", context: ["topic": String(topicID)], zoom: true)', card)
        self.assertNotIn("看看模板", card)
        action = body(src, "    private func livePlayAction(")
        self.assertIn("minHeight: CheinHit.minimum", action)
        self.assertIn(".fixedSize(horizontal: false, vertical: true)", action)
        header = body(src, "    private func livePlayHeader(")
        self.assertIn(".accessibilityAddTraits(.isLink)", header)


if __name__ == "__main__":
    unittest.main()


class RemixThroughTheOneClient(unittest.TestCase):
    """(2) 改编 on a template post goes through `l17UseTheme` (POST api/template/topic-template/use) and its results."""

    def test_app_uses_the_existing_client_only(self):
        src = read(LIVE)
        ext = src[src.index("extension CheinCommunityLive: L06PostTemplateRemix, L01PostTemplateRemix {"):]
        ext = ext[: ext.index("@MainActor\nenum CheinCommunityLiveRegistration")]
        self.assertEqual(ext.count("await themeUse.l17UseTheme(id: topicID)"), 2)
        self.assertIn("CheinData.resolve(L17TopicsData.self)", ext)
        self.assertIn("themeUse?.l17ThemeUseOpen == true", ext)
        for banned in ("URLRequest", "topic-template/use\"", "TopicTemplateUseModel(", "squareReader"):
            self.assertNotIn(banned, ext)
        for case in (".copied(topicID: topicID)", ".signIn", ".refused(message: message)", ".unconfirmed", ".busy"):
            self.assertEqual(ext.count("return " + case), 2, case)

    def test_post_detail_remix(self):
        src = read(VIEWS)
        card = body(src, "    private func livePlayCard(topicID: Int) -> some View {")
        self.assertIn("if offersRemix {", card)
        self.assertIn('livePlayAction(CheinCopy(zh: "改编", en: "Remix"), primary: true) { remixLive(topicID) }', card)
        self.assertIn(".disabled(remixing)", card)
        offers = body(src, "    private var offersRemix: Bool {")
        self.assertIn("liveExtras?.isTopicTemplate == true", offers)
        self.assertIn("writer.remixesTemplates", offers)
        fn = body(src, "    private func remixLive(_ topicID: Int) {")
        self.assertIn("if asksSignIn() { return }", fn)
        self.assertIn("guard !remixing,", fn)
        self.assertLess(fn.index("remixing = true"), fn.index("await writer.remixTemplate(topicID: topicID)"))
        self.assertIn('case .open(let params): session.go("publish-topic", context: params)', fn)
        step = body(src, "    static func of(_ result: L06TemplateRemixResult) -> L06TemplateRemixStep {")
        self.assertIn("CheinSafety.serverSentence(message) ?? refused.zh", step)
        self.assertIn("CheinCopy(zh: sentence, en: refused.en)", step)

    def test_feed_remix(self):
        src = read(FEED)
        acts = body(src, "    static func livePlayActs(topicID: Int, remix: Bool) -> [L01PlayAct] {")
        self.assertIn("if remix {", acts)
        self.assertIn("remixTopic: topicID", acts)
        card = body(src, "    private func playCard(")
        self.assertIn("acts = Self.livePlayActs(topicID: topic, remix: offersRemix)", card)
        self.assertIn("if let template = acts[i].remixTopic {", card)
        offers = body(src, "    private var offersRemix: Bool {")
        self.assertIn("row?.isTopicTemplate == true", offers)
        fn = body(src, "    private func remixLive(_ topicID: Int) {")
        self.assertIn("guard !remixing, !asksSignIn(), let writer = remixer else { return }", fn)
        self.assertIn('case .open(let params): session.open("publish-topic", params: params)', fn)
        self.assertIn("self.isTopicTemplate = isTopicTemplate && self.topicID != nil", src)
