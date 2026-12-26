"""allin10-09 (12-26): words, closed community writing and start states of 首页, 帖文, 登录, the 漫游 root and 主页."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
FRAME = ROOT / "CheinUI/Sources/L01Frame"


def frame(name):
    return (FRAME / name).read_text(encoding="utf-8")


def live():
    return (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")


def part(text, start, end):
    return text[text.index(start):text.index(end, text.index(start))]


class Words(unittest.TestCase):
    def test_merchant_has_one_english_name(self):
        for path in FRAME.glob("*.swift"):
            text = path.read_text(encoding="utf-8")
            self.assertNotIn("Partner with Chein", text, path.name)
            for english in re.findall(r'zh: "成为商家", en: "([^"]+)"', text):
                self.assertEqual(english, "Become a merchant", path.name)

    def test_goals_are_plural_as_on_their_page(self):
        self.assertIn('static let goals = c("探索目标", "Exploration goals")',
                      (ROOT / "CheinUI/Sources/L04Passport/L04Copy.swift").read_text(encoding="utf-8"))
        for path in FRAME.glob("*.swift"):
            self.assertNotIn('"Exploration goal"', path.read_text(encoding="utf-8"), path.name)

    def test_an_english_level_has_a_space(self):
        self.assertIn('stays "Lv 3"', (ROOT / "TRANSLATION.md").read_text(encoding="utf-8"))
        for path in FRAME.glob("*.swift"):
            text = path.read_text(encoding="utf-8")
            self.assertNotRegex(text, r'en: "[^"]*Lv\.', path.name)
            self.assertNotRegex(text, r'verbatim: [^\n]*"Lv\.', path.name)
        self.assertIn('CheinCopy(zh: "Lv.\\(value)", en: "Lv \\(value)")', frame("L01FrameData.swift"))
        self.assertIn('"Lv \\(number(profile?.level)) City Explorer"', frame("L01MeLive.swift"))


class Posts(unittest.TestCase):
    def test_no_way_to_post_while_the_server_closed_writing(self):
        read = part(live(), "func l01PostWritingClosed() async -> Bool? {", "\n    }\n")
        self.assertIn("session.squareReader.communityFeatures()", read)
        self.assertIn("return !features.write", read)
        page = part(frame("L01PostFeed.swift"), "struct PostFeedPage: View {", "enum L01FeedPages {")
        self.assertRegex(page, r"if !session\.postWritingClosed \{\n\s+L01FeedComposeRow\(\)")
        self.assertIn('actionTitle: session.postWritingClosed ? nil : CheinCopy(zh: "发帖", en: "Post"),', page)
        self.assertEqual(page.count('session.open("post-compose")'), 1)

    def test_an_unknown_answer_changes_nothing(self):
        read = part(frame("L01PostFeed.swift"), "private func readWriting() async {", "\n    }\n")
        self.assertIn("guard !Task.isCancelled, let closed else { return }", read)
        self.assertIn("if person != session.postWritingFor {", read)

    def test_the_bar_stays_when_no_plus_replaces_it(self):
        scroll = part(frame("Session.swift"), "func updateScroll(_ y: CGFloat) {", "func noteFeed(")
        self.assertIn('if rootID == "post-feed" && !postWritingClosed {', scroll)


class SavedSignIn(unittest.TestCase):
    """A slow server at the first start: a saved sign-in that is still being confirmed is not a signed-out player."""

    def test_me_loads_instead_of_asking_to_sign_in(self):
        me = part(frame("L01Me.swift"), "struct MeRoot: View {", "// MARK: header (L01MeA1Header)")
        self.assertLess(me.index("if source == .signedOut && confirming {"), me.index('source.profileState(state) == "signed-out"'))
        wait = part(me, "private func waitForSignIn() async {", "private func pullRefresh()")
        self.assertIn("waits < 140", wait)
        self.assertIn("        confirming = false\n", wait)

    def test_the_passport_is_no_guest_page_meanwhile(self):
        load = part(frame("L01Roam.swift"), "private func load(", "private static func failed<Value>")
        early = "liveSignedIn = provider.l01IsSignedIn || !provider.l01HomeReady"
        late = "if !Task.isCancelled { liveSignedIn = provider.l01IsSignedIn }"
        self.assertLess(load.index(early), load.index("await provider.l01Roam()"))
        self.assertLess(load.index("await provider.l01Roam()"), load.index(late))
        self.assertLess(load.index(late), load.index("await provider.l01Passport()"))

    def test_home_and_roam_wait_as_long_as_the_sign_in_read(self):
        self.assertIn("configuration.timeoutIntervalForResource = 30", (ROOT / "Core/AuthService.swift").read_text(encoding="utf-8"))
        self.assertIn("while !data.l01HomeReady, waits < 140 {", frame("L01HomeA1.swift"))
        settled = part(live(), "private func settled<Value", "for _ in 0..<2 {")
        self.assertIn("while !session.restorationFinished, waits < 350 {", settled)
        self.assertIn("nanoseconds: 100_000_000)", settled)


class Roam(unittest.TestCase):
    def test_events_that_were_not_read_are_not_none(self):
        read = part(live(), "private func readRoam() async", "private func roamTopics(")
        self.assertIn("nearbyRead: nearby != nil)", read)
        self.assertIn('return nearby == nil ? .failed(message: "") : .empty', read)
        band = part(frame("L01Roam.swift"), "private var startPane: some View {", "private var bandFoot")
        self.assertLess(band.index("} else if liveRoam?.nearbyRead == false {\n                    peekError"),
                        band.index('} else if shown == "empty" || activityCards.isEmpty {'))

    def test_a_failed_read_keeps_what_the_same_person_saw(self):
        load = part(frame("L01Roam.swift"), "private func load() async -> Bool {", "static func keepsShown(")
        self.assertIn("let keeps = Self.keepsShown(live, after: result)", load)
        self.assertLess(load.index("if person != shownFor {"), load.index("await provider.l01Roam()"))
        self.assertIn("            live = .loading\n            livePassport = nil\n            passportFailed = false\n", load[:load.index("await provider")])


if __name__ == "__main__":
    unittest.main()
