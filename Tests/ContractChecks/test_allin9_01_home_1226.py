"""allin9-01 (12-26): English, large text and mini-program parity of 首页, 帖文, 登录 and the 漫游 root, held at the source."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
FRAME = ROOT / "CheinUI/Sources/L01Frame"


def frame(name):
    return (FRAME / name).read_text(encoding="utf-8")


def live():
    return (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")


def part(text, start, end):
    return text[text.index(start):text.index(end, text.index(start))]


class Home(unittest.TestCase):
    def test_no_card_shows_the_servers_time_text(self):
        home = frame("L01HomeA1.swift")
        self.assertNotIn("CheinPaperDot(card.time", home)
        self.assertNotIn("parts.append(card.time)", home)
        self.assertNotIn('"Always open").text(lang) : card.time', home)
        self.assertNotIn("Locale.current", live())

    def test_an_upcoming_event_says_how_long_until_it_starts(self):
        self.assertIn("L01FrameLive.homeCard($0, upcoming: section == .upcoming)", live())
        self.assertIn("if let opensAt = card.opensAt { return opens(opensAt).text(lang) }", frame("L01HomeA1.swift"))

    def test_the_city_button_is_never_cut(self):
        home = frame("L01HomeA1.swift")
        self.assertIn("if !narrowBar {\n                if pin { L01APin(style: .footnote) }", home)
        self.assertIn('if pin || !narrowBar { Image(systemName: "chevron.down")', home)
        self.assertIn(".onGeometryChange(for: Bool.self) { $0.size.width < 350 } action: { narrowBar = $0 }", home)
        self.assertIn("Text(cityName ?? L01HomeCity.chooseShort.text(lang))", home)


class Roam(unittest.TestCase):
    def test_a_nearby_event_names_its_time_beside_the_place(self):
        roam = frame("L01Roam.swift")
        self.assertIn("when: L01Live.startCopy(item.startDate),", roam)
        self.assertNotIn("if !activity.place.zh.isEmpty { return activity.place }", roam)

    def test_themes_stand_in_the_band_when_no_event_is_near(self):
        self.assertIn("if nearby?.isEmpty == true { activities = await publicThemes(session) }", live())
        roam = frame("L01Roam.swift")
        self.assertIn('session.open(activity.page, params: ["id": activity.id])', roam)
        self.assertNotIn('"activity-detail"', roam)

    def test_an_unfinished_walk_makes_the_first_ticket_continue(self):
        self.assertIn('continuing: state == "continue" || walkUnfinished,', frame("L01RoamTickets.swift"))
        self.assertIn("walkUnfinished = provider.l01WalkUnfinished", frame("L01Roam.swift"))
        read = part(live(), "var l01WalkUnfinished: Bool {", "func l01Roam()")
        self.assertIn("return status == .unfinished", read)

    def test_the_teams_nearby_are_read_only_for_a_known_area(self):
        read = part(live(), "private func roamTeams(", "/// The first public themes")
        self.assertIn("guard session.account != nil, let area = session.roamArea else { return 0 }", read)
        self.assertNotIn("locate", read)

    def test_the_passport_gives_way_before_its_words_break(self):
        pane = frame("L01RoamPassportPane.swift")
        self.assertIn("private var largeWords: Bool { typeSize >= .xxxLarge }", pane)
        self.assertEqual(pane.count("largeWords"), 4)

    def test_a_large_ticket_fits_the_narrowest_screen(self):
        tickets = frame("L01RoamTickets.swift")
        self.assertIn("content.containerRelativeFrame(.horizontal) { room, _ in min(room, most) }", tickets)


class Posts(unittest.TestCase):
    def test_a_reposted_post_names_who_reposted_it(self):
        self.assertIn("reposter: item.isRepost ? item.reposterName : nil, ", live())
        card = part(frame("L01PostFeed.swift"), "struct L01ThreadCard: View {", "// MARK: avatar + follow badge")
        self.assertLess(card.index("                repostLine\n"), card.index("                    avatarColumn\n"))

    def test_the_header_of_a_post_stacks_before_its_words_break(self):
        header = part(frame("L01PostFeed.swift"), "// MARK: header", "// MARK: media")
        self.assertIn("private var stacksHeader: Bool { typeSize >= .xxLarge }", header)
        self.assertNotIn("isAccessibilitySize", header)

    def test_the_buttons_of_the_photo_viewer_stack_at_the_largest_text(self):
        viewer = part(frame("L01PostFeed.swift"), "private struct L01FeedViewer: View {", "// MARK: - 帖文 rows and pages")
        self.assertIn("footLayout {", viewer)
        self.assertIn("AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: CheinRadius.s))", viewer)


class SignIn(unittest.TestCase):
    def test_the_terms_have_the_name_of_their_page(self):
        self.assertNotIn("User Agreement", frame("L01Login.swift"))
        self.assertIn("[Terms of Service](chein-legal://terms)", frame("L01Login.swift"))

    def test_a_phone_number_has_one_name(self):
        for name in ("L01Login.swift", "L01PhoneRegion.swift", "L01PhoneLink.swift"):
            self.assertNotIn("mobile number", frame(name), name)
        # The kit's own words for this rule say "mobile number": the form gives its own.
        self.assertIn("rule: CheinFieldRule(pattern: .mobile, message: elevenDigits),", frame("L01PhoneRegion.swift"))


class Terms(unittest.TestCase):
    def test_one_english_word_per_term(self):
        for path in FRAME.glob("*.swift"):
            self.assertNotIn('"Free explore"', path.read_text(encoding="utf-8"), path.name)

    def test_the_passport_counts_roams(self):
        self.assertIn('PassStat(id: "trips", value: "4", label: CheinCopy(zh: "漫游", en: "Roams"))', frame("Fixtures.swift"))


if __name__ == "__main__":
    unittest.main()
