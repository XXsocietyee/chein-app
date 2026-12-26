"""textsize-1226 (all-in 4): largest text in the L06 sheets, discs and the post-detail reply bar."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L06 = "CheinUI/Sources/L06Messages/"


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


class FixedDiscTests(unittest.TestCase):
    """A fixed disc caps its glyph at .xxxLarge so it never runs past the edge."""

    def test_channel_cell_icon_caps_its_glyph(self):
        icon = body(read(L06 + "ChannelAdmin.swift"), "fileprivate struct L06ChannelCellIcon: View {", "\n}\n")
        cap = icon.index(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)")
        self.assertLess(icon.index(".font(.chein(.footnote"), cap)
        self.assertLess(cap, icon.index(".frame(width: L06ChannelMetric.cellIcon"))

    def test_channel_welcome_disc_caps_its_glyph(self):
        welcome = body(read(L06 + "ChatDiscord.swift"), "var welcomeBlock: some View {")
        cap = welcome.index(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)")
        self.assertLess(cap, welcome.index(".frame(width: 64, height: 64)"))


class InviteSheetTests(unittest.TestCase):
    """Collaboration and team invite sheets: rows stack and the theme name sets the card's height."""

    def test_collaboration_sheet_heading_stacks_and_card_grows(self):
        src = read(L06 + "U3ImListRows.swift")
        sheet = src[src.index("struct U3ImListInviteSheet: View {"):]
        self.assertIn("let stacked = typeSize.isAccessibilitySize", sheet)
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading, spacing: 4))", sheet)
        self.assertIn("if !stacked { Spacer(minLength: 0) }", sheet)
        # The name is the card's content, the picture its background: no overlay on a fixed 150 pt frame.
        self.assertNotIn("minHeight: 150, maxHeight: 150", sheet)
        self.assertIn(".frame(maxWidth: .infinity, minHeight: 150, alignment: .bottomLeading)", sheet)
        self.assertNotIn(".overlay(alignment: .bottomLeading)", sheet)

    def test_collaboration_answers_stack(self):
        sheet = read(L06 + "U3ImListRows.swift")
        self.assertIn("let answers = stacked ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))", sheet)
        rows = sheet[sheet.index("answers {"):]
        self.assertLess(rows.index('"拒绝"'), rows.index('"接受合作"'))

    def test_team_invite_answers_stack(self):
        src = read(L06 + "L06TeamInvite.swift")
        sheet = src[src.index("struct L06TeamInviteSheet: View {"):]
        self.assertIn("@Environment(\\.dynamicTypeSize) private var typeSize", sheet)
        actions = body(sheet, "@ViewBuilder private var actions: some View {")
        self.assertEqual(actions.count("answerRow {"), 2)
        self.assertNotIn("HStack(spacing: 12)", actions)
        self.assertIn("typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12))", sheet)


class ReplyBarClearanceTests(unittest.TestCase):
    """post-detail: the room under the last reply grows with the floating reply bar."""

    def test_spacer_follows_the_bar(self):
        src = read(L06 + "PostViews.swift")
        threads = body(src, "private var threads: some View {")
        self.assertIn("Color.clear.frame(height: replyBarClearance)", threads)
        room = body(src, "private var replyBarClearance: CGFloat {")
        self.assertIn("CheinSpace.rowHeight + CheinSpace.sectionTop", room)
        self.assertIn("if targetReply != nil, !liveGuest { room += CheinHit.minimum + CheinRadius.xs }", room)
        self.assertIn("if writing { room += 12 }", room)
        # The bar's own numbers this room mirrors.
        bar = body(src, "private var replyBar: some View {")
        self.assertIn("VStack(alignment: .leading, spacing: CheinRadius.xs)", bar)
        self.assertIn(".frame(width: CheinHit.minimum, height: CheinHit.minimum)", bar)
        self.assertIn(".padding(.bottom, writing ? 12 : 0)", bar)
        # replySlot keeps its result builder.
        self.assertIn("@ViewBuilder\n    private var replySlot: some View {", src)


if __name__ == "__main__":
    unittest.main()
