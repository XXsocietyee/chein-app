"""Letter circles and marks on the messages and channel pages (owner 12-22 colour decision).

The interface is black, white and grey; the letter circles of people and clubs keep their own colours, like icons.
`success` and `accent` are white since the U10 neutral pass, so a white letter or symbol must never sit on them.
Every fixed letter colour carries a white letter at 3:1 or more (WCAG 2.x, large text / graphics).
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI/Sources"
PEOPLE = SOURCES / "L06Messages/People.swift"
CHANNEL = SOURCES / "L01Frame/L01Channel.swift"
DISCORD = SOURCES / "L07Discord/DiscordPalette.swift"
KIT = SOURCES / "CheinDesign/CheinTokens.swift"
IMLIST = SOURCES / "L06Messages/IMListData.swift"
CHAT_PARTS = SOURCES / "L06Messages/ChatParts.swift"
MINIMUM = 3.0
WHITE = (255, 255, 255)
STATUS_FILLS = ("CheinColor.success", "CheinColor.accent", "CheinColor.warning", "CheinColor.sealInk")
COLOR = re.compile(r"Color\(red: (\d+) / 255, green: (\d+) / 255, blue: (\d+) / 255\)")


def luminance(rgb):
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (v / 255 for v in rgb)]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast(a, b):
    low, high = sorted((luminance(a), luminance(b)))
    return (high + 0.05) / (low + 0.05)


def colors(path, start, end="]"):
    source = path.read_text(encoding="utf-8")
    body = source[source.index(start):]
    if end == "]":
        body = body[body.index("= [") + 3:]
    body = body[:body.index(end)]
    return [tuple(int(v) for v in match) for match in COLOR.findall(body)]


def kit_colors():
    """`CheinLetterColor` of the kit: name -> (r, g, b)."""
    source = KIT.read_text(encoding="utf-8")
    body = source[source.index("public enum CheinLetterColor {"):]
    body = body[:body.index("\n}\n")]
    named = re.findall(r"static let (\w+) = " + COLOR.pattern, body)
    return {name: (int(r), int(g), int(b)) for name, r, g, b in named}


def named_colors(path, start):
    """A page's list of kit letter colours, as numbers in the page's order."""
    source = path.read_text(encoding="utf-8")
    body = source[source.index(start):]
    body = body[body.index("= [") + 3:]
    kit = kit_colors()
    return [kit[name] for name in re.findall(r"CheinLetterColor\.(\w+)", body[:body.index("]")])]


def function_body(path, signature):
    source = path.read_text(encoding="utf-8")
    body = source[source.index(signature):]
    return body[:body.index("\n    }\n")]


class LetterCircleContrastTests(unittest.TestCase):
    def test_white_letter_reads_on_every_fixed_letter_colour(self):
        lists = {
            "L06Lists.groupColors": colors(PEOPLE, "static let groupColors"),
            "L01ChanLook.letters": colors(CHANNEL, "static let letters"),
            "DiscordPalette.all": colors(DISCORD, "static let green", "static let all"),
            "CheinLetterColor": list(kit_colors().values()),
        }
        for name, values in lists.items():
            self.assertEqual(len(values), 7, name)
            for rgb in values:
                with self.subTest(list=name, color=rgb):
                    self.assertGreaterEqual(contrast(WHITE, rgb), MINIMUM)

    def test_kit_letter_colours_are_muted_and_read_at_body_contrast(self):
        # Pictures 27: violet and pink stood out as bright; all seven sit on one muted level, white letter at 4.5:1.
        import colorsys
        for name, rgb in kit_colors().items():
            with self.subTest(color=name):
                self.assertGreaterEqual(contrast(WHITE, rgb), 4.5)
                _, lightness, saturation = colorsys.rgb_to_hls(*(v / 255 for v in rgb))
                self.assertLessEqual(lightness, 0.40)
                self.assertLessEqual(saturation, 0.55)

    def test_the_kit_holds_the_same_seven_colours(self):
        self.assertEqual(set(kit_colors().values()), set(colors(PEOPLE, "static let groupColors")))

    def test_other_letter_pools_take_the_fixed_colours(self):
        # L11Avatar (hosts on the live event page) and the topic editor's role faces: six of the same colours.
        fixed = set(colors(PEOPLE, "static let groupColors"))
        lists = {
            "L11Avatar.tone": named_colors(SOURCES / "L11Checkout/Chrome.swift", "        let tones = ["),
            "L18 face": named_colors(SOURCES / "L18Publish/TopicEditorScreen.swift", "static let face: [Color]"),
        }
        for name, values in lists.items():
            self.assertEqual(len(values), 6, name)
            self.assertLessEqual(set(values), fixed, name)

    def test_leaderboard_circles_take_all_fixed_colours(self):
        # The leaderboard's podium and list circles are people: the seven fixed colours, in #903's order.
        board = named_colors(SOURCES / "L16Growth/L16G6Kit.swift", "static let letters: [Color]")
        self.assertEqual(board, colors(PEOPLE, "static let groupColors"))

    def test_l01_letters_match_the_live_chat_letter_colours(self):
        self.assertEqual(colors(CHANNEL, "static let letters"), colors(PEOPLE, "static let groupColors"))

    def test_channel_tints_are_not_status_colours(self):
        for signature in ("static func tint(_ server: String)", "static func personTint(_ who: CheinCopy)"):
            body = function_body(CHANNEL, signature)
            for token in STATUS_FILLS:
                with self.subTest(function=signature, token=token):
                    self.assertNotIn(token, body)

    def test_channel_ambient_stays_calm(self):
        source = CHANNEL.read_text(encoding="utf-8")
        self.assertIn("static let ambient = CheinColor.accent", source)
        self.assertNotIn("L01TplAmbient(tint: L01ChanLook.tint(", source)
        live = (SOURCES / "L01Frame/U3ChannelLivePage.swift").read_text(encoding="utf-8")
        self.assertNotIn("L01TplAmbient(tint: tint(", live)

    def test_sample_faces_have_no_white_or_red_fill(self):
        source = IMLIST.read_text(encoding="utf-8")
        for token in STATUS_FILLS:
            with self.subTest(token=token):
                self.assertNotRegex(source, r"face: \.(symbol|letter)\(\"[^\"]+\", " + re.escape(token))

    def test_no_pink_yellow_or_role_blue_left(self):
        self.assertNotIn("boostPink", CHANNEL.read_text(encoding="utf-8"))
        parts = CHAT_PARTS.read_text(encoding="utf-8")
        self.assertNotIn("static let admin", parts)
        self.assertNotIn("static let highlight", parts)


if __name__ == "__main__":
    unittest.main()
