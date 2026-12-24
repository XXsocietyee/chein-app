"""U10 owner decision 12-22: the whole app is black, white and grey.

Guards that the removed colours do not come back:
- `CheinColor.sealInk` (the red seal) is deleted and not named anywhere;
- `collectionInk` and `collectionPaper` stay grey in CheinTokens.swift;
- no warm raw colour (red channel highest, blue lowest, red - blue above 40) appears in the Swift sources outside
  WARM_ALLOWED: the Christmas theme's drawings, error and destructive red, the owner's games, and the three letter
  circle pools in POOL_ALLOWED.

Run this file directly to print every warm value it finds.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# The CheinUI kit and pages; the older App/ target is outside this decision and was not swept.
SOURCES = [ROOT / "CheinUI/Sources"]
TOKENS = ROOT / "CheinUI/Sources/CheinDesign/CheinTokens.swift"
SPREAD = 40

# The token is deleted; no file may name it again.
SEAL_ALLOWED = set()

# Files allowed to hold a warm raw colour, with the reason.
WARM_ALLOWED = {
    # Christmas theme drawings.
    "CheinUI/Sources/L05Journey/XmasKit.swift": "Christmas drawings",
    "CheinUI/Sources/L19Games/L19Xmas.swift": "Christmas drawings",
    # Error and destructive red (palette `destructive`, `fieldError`, swipe delete).
    "CheinUI/Sources/CheinDesign/CheinTokens.swift": "destructive and error red",
    # The games lead owns the other raw colours of the games.
    "CheinUI/Sources/L19Games": "games (games lead)",
    "CheinUI/Sources/CheinDesign/CheinMist.swift": "Mist game",
}

# The letter circles of people and clubs keep their fixed colours, like icons (owner 12-22). Exactly these six
# pools: (file, first line, last line) -> reason. test_letter_circle_contrast.py checks their contrast.
POOL_ALLOWED = {
    ("CheinUI/Sources/L06Messages/People.swift", "static let groupColors: [Color] = [", "]"): "letter circles",
    ("CheinUI/Sources/L01Frame/L01Channel.swift", "static let letters: [Color] = [", "]"): "letter circles",
    ("CheinUI/Sources/L07Discord/DiscordPalette.swift", "static let green = Color(", "static let grey = Color("):
        "letter circles",
    ("CheinUI/Sources/L11Checkout/Chrome.swift", "        let tones = [", "]"): "letter circles (L11Avatar hosts)",
    ("CheinUI/Sources/L18Publish/TopicEditorScreen.swift", "static let face: [Color] = [", "]"): "letter circles (roles)",
    ("CheinUI/Sources/L16Growth/L16G6Kit.swift", "static let letters: [Color] = [", "]"): "letter circles (leaderboard)",
}

# Single lines allowed in otherwise neutral files: (file, text on the line) -> reason.
LINE_ALLOWED = {
    ("CheinUI/Sources/L07Discord/DiscordPalette.swift", "Color(red: 255 / 255, green: 179 / 255, blue: 64 / 255)"):
        "chat role colour (approved channel page)",
    ("CheinUI/Sources/L07Discord/DiscordPalette.swift", "Color(red: 255 / 255, green: 105 / 255, blue: 97 / 255)"):
        "chat role colour (approved channel page)",
    ("CheinUI/Sources/L17Topics/TemplatesFidShelf.swift", "0x7C9CF5, 0xF4D35E"): "colours a user picks for a theme",
    ("CheinUI/Sources/L01Frame/U3WidgetsGallery.swift", "static let event = Color.orange"):
        "widget icon, drawn as the widget extension ships it (icons only, ui-3 12-23)",
}

HEX = re.compile(r"0x([0-9A-Fa-f]{6})\b")
COMPONENT = r"(0x[0-9A-Fa-f]{2}|[0-9.]+)\s*(?:/\s*255(?:\.0)?)?"
RGB = re.compile(rf"red:\s*{COMPONENT},\s*green:\s*{COMPONENT},\s*blue:\s*{COMPONENT}")
NAMED = re.compile(r"(?:Color\.|(?:foregroundStyle|foregroundColor|fill|tint|background|stroke|strokeBorder)\(\s*\.)"
                   r"(red|orange|yellow|brown|pink)\b")


def value(text, has_scale):
    number = int(text, 16) if text.startswith("0x") else float(text)
    return number if has_scale or number > 1 else number * 255


def components(match):
    whole = match.group(0)
    scaled = "255" in whole
    return [value(match.group(i), scaled) for i in (1, 2, 3)]


def warm(rgb):
    r, g, b = rgb
    return r >= g and g >= b and r - b > SPREAD


def allowed(rel, table):
    return any(rel == key or rel.startswith(key + "/") for key in table)


def swift_files():
    for base in SOURCES:
        if base.exists():
            yield from sorted(base.rglob("*.swift"))


def pool_lines(rel, lines):
    """Line numbers inside an allowed letter-circle pool of this file."""
    inside = set()
    for (f, first, last), _ in POOL_ALLOWED.items():
        if f != rel:
            continue
        start = next((n for n, line in enumerate(lines, 1) if first in line), None)
        if start is None:
            continue
        end = next(n for n, line in enumerate(lines, 1) if n > start and line.strip().startswith(last))
        inside.update(range(start, end + 1))
    return inside


def scan():
    seal, hot = [], []
    for path in swift_files():
        rel = path.relative_to(ROOT).as_posix()
        lines = path.read_text(encoding="utf-8").splitlines()
        pools = pool_lines(rel, lines)
        for number, line in enumerate(lines, 1):
            code = line.split("//", 1)[0]
            if re.search(r"\bCheinColor\.sealInk\b", code) and rel not in SEAL_ALLOWED:
                seal.append(f"{rel}:{number}")
            if allowed(rel, WARM_ALLOWED) or number in pools or any(f == rel and text in line for f, text in LINE_ALLOWED):
                continue
            found = [components(m) for m in RGB.finditer(code)]
            found += [[(int(h, 16) >> s) & 0xFF for s in (16, 8, 0)] for h in HEX.findall(code)]
            if any(warm(c) for c in found) or NAMED.search(code):
                hot.append(f"{rel}:{number}: {line.strip()[:120]}")
    return seal, hot


class NeutralColourGuard(unittest.TestCase):
    def test_seal_ink_is_not_used(self):
        seal, _ = scan()
        self.assertEqual(seal, [], "CheinColor.sealInk is gone (owner 12-22): use CheinPaper.seal, textPrimary, "
                                   "primaryFill or destructive by role")

    def test_seal_ink_token_is_gone(self):
        self.assertNotIn("static let sealInk", TOKENS.read_text(encoding="utf-8"))

    def test_mark_tone_is_grey(self):
        # The lit / unlit pair of every on/off grid (CheinMarkTone, coordinator K2): greys only.
        source = (ROOT / "CheinUI/Sources/CheinDesign/CheinSealKit.swift").read_text(encoding="utf-8")
        body = source[source.index("public enum CheinMarkTone"):]
        body = body[:body.index("\n}\n")]
        values = re.findall(r"static let (\w+) = rgb\(0x([0-9A-Fa-f]{6})\)", body)
        self.assertGreaterEqual(len(values), 5)
        for name, value in values:
            rgb = [(int(value, 16) >> s) & 0xFF for s in (16, 8, 0)]
            self.assertLessEqual(max(rgb) - min(rgb), 8, f"CheinMarkTone.{name} must be a grey")

    def test_collection_tokens_are_grey(self):
        source = TOKENS.read_text(encoding="utf-8")
        for name in ("collectionInk", "collectionPaper"):
            match = re.search(rf"static let {name} = Color\(([^\n]*)\)\n", source)
            self.assertIsNotNone(match, name)
            rgb = components(RGB.search(match.group(1)))
            self.assertLessEqual(max(rgb) - min(rgb), 8, f"{name} must be a grey")

    def test_no_warm_raw_colour(self):
        _, hot = scan()
        self.assertEqual(hot, [], "warm raw colours are back (owner 12-22: black, white and grey):\n" + "\n".join(hot))


if __name__ == "__main__":
    for row in scan()[1]:
        print(row)
