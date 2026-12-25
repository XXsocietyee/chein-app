"""games-1224 chance tasks (coin, dice d6 / D20, cards, check) to the page standard.

Pins the repairs that live in view bodies of App/NativeR2/Games/ChanceKits.swift: haptics through the player's
setting, the coin and the dice floor as real buttons, no hint for a closed task, one spoken result, the card deck
at the largest text sizes, and the short copy of the check.
"""
from pathlib import Path
import json
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
KITS = ROOT / "App/NativeR2/Games/ChanceKits.swift"
CATALOG = ROOT / "Resources/Localizable.xcstrings"


def source():
    return KITS.read_text(encoding="utf-8")


def code(text):
    """The text without `//` comments."""
    return "\n".join(line.split("//", 1)[0] for line in text.splitlines())


def between(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


def entry(key):
    unit = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"][key]["localizations"]
    return unit["zh-Hans"]["stringUnit"]["value"], unit["en"]["stringUnit"]["value"]


class ChanceKitsC1224(unittest.TestCase):
    def test_haptics_follow_the_players_setting(self):
        body = code(source())
        self.assertNotIn(".sensoryFeedback(", body)
        self.assertNotRegex(body, r"UI(Impact|Notification|Selection)FeedbackGenerator")
        self.assertIn(".cyHaptic(.impactMedium, trigger: flips)", body)
        self.assertIn(".cyHapticEvent(.diceRoll, trigger: rolls)", body)
        self.assertIn(".cyHaptic(.success, trigger: model.receipt?.success == true, where: CYHapticTransition.turnedOn)", body)

    def test_coin_and_dice_floor_are_real_buttons(self):
        body = code(source())
        button = between(body, "private struct ChanceFieldButton", "\n}\n")
        self.assertIn("Button(action: action)", button)
        self.assertIn(".buttonStyle(.plain)", button)
        # one view for the whole visit: switching it while a throw is sent would end the spin (review, 12-24)
        self.assertIn("if isButton {", button)
        self.assertNotIn("if isButton, enabled", button)
        self.assertIn(".allowsHitTesting(enabled)", button)
        self.assertIn(".accessibilityRemoveTraits(enabled ? [] : .isButton)", button)
        self.assertNotIn(".disabled(", button)
        coin = between(body, "struct ChanceCoinFlipKit", "private struct ChanceCoinFace")
        self.assertNotIn(".onTapGesture", coin)
        self.assertIn("ChanceFieldButton(isButton: true, enabled: context.enabled", coin)
        self.assertIn("ChanceFieldButton(isButton: !context.inline, enabled: context.enabled", body)
        self.assertNotIn("ChanceDiceTapTarget", body)

    def test_one_submit_at_a_time_from_the_field(self):
        body = code(source())
        self.assertIn("guard context.enabled, !context.busy else { return }\n        flips += 1", body)
        self.assertIn("guard context.enabled, !context.busy else { return }\n        rolls += 1", body)

    def test_no_hint_for_a_closed_task(self):
        body = code(source())
        coin = between(body, "struct ChanceCoinFlipKit", "private struct ChanceCoinFace")
        self.assertLess(coin.index("if context.enabled {"), coin.index('"playkit.coin.flipAgain"'))
        self.assertIn('if !context.inline, context.enabled {\n                    Label(values.isEmpty ? LocalizedStringKey("playkit.chance.tapOrShake")', body)
        self.assertNotIn('"playkit.coin.again"', body)
        self.assertNotIn('"playkit.dice.again"', body)

    def test_result_is_spoken_once_when_it_settles(self):
        body = code(source())
        self.assertIn("AccessibilityNotification.Announcement(text).post()", body)
        settle = between(body, "private func settle(old: String, next: String)", "private var headsName")
        self.assertIn("ChanceAnnounce.post(spokenFace(next))", settle.split("Task { @MainActor in", 1)[1])
        tumble = between(body, "private func tumble(old: [Int], next: [Int])", "private func spokenRoll")
        self.assertIn("guard !reduceMotion else { ChanceAnnounce.post(spokenRoll(next)); return }", tumble)
        self.assertIn("rolling = false\n            ChanceAnnounce.post(spokenRoll(next))", tumble)
        land = between(body, "private func land(old: [Int], next: [Int], twoDice: Bool)", "private func keptValue")
        self.assertIn("d20Held = false\n            announceOutcome()", land)
        self.assertIn("announceDrawn(count - 1)", body)
        check = between(body, "struct ChanceJourneyCheckView", "private func breakdownLabel")
        self.assertIn(".onChange(of: model.receipt, announce)", check)
        self.assertIn("guard awaitingResult, let new, new != old else { return }", check)

    def test_card_deck_grows_and_never_cuts_server_text(self):
        body = code(source())
        face = between(body, "private func cardFace(_ card: Card)", "private func canOpen")
        self.assertNotIn(".lineLimit(", face)
        self.assertIn("minHeight: cardWidth * 430 / 270, maxHeight: .infinity", face)
        self.assertNotIn("height: deckWidth * 430 / 270", body)
        self.assertIn("private var cardWidth: CGFloat { min(deckWidth, 290) }", body)
        self.assertIn(".accessibilityAddTraits(canOpen(card) ? .isButton : [])", face)

    def test_back_to_deck_is_spoken_as_it_reads(self):
        self.assertNotIn('"playkit.random.backToDeck.a11y"', code(source()))

    def test_d20_meta_wraps_at_large_text(self):
        self.assertIn("ViewThatFits(in: .horizontal) {\n                    HStack(spacing: 12) { d20Meta(modifier) }", code(source()))

    def test_short_copy(self):
        body = code(source())
        for old in ('"journey.disabled"', '"journey.unknown"', '"journey.recover"', '"journey.rerollHint"',
                    '"playkit.dice.idle"', '"playkit.dice.sumLine'):
            self.assertNotIn(old, body)
        expected = {
            "playkit.chance.tapOrShake": ("轻点或摇一摇", "Tap or shake"),
            "playkit.coin.flipAgain": ("再抛一次", "Flip again"),
            "playkit.dice.rollAgain": ("再掷一次", "Roll again"),
            "journey.check.unknown": ("结果未确认", "Result not confirmed"),
            "journey.check.recover": ("找回结果", "Recover result"),
            "journey.check.unavailable": ("检定暂不可用", "This check isn't available"),
            "journey.check.rerollLeft": ("可重掷一次", "One reroll left"),
        }
        for key, pair in expected.items():
            self.assertEqual(entry(key), pair, key)
            self.assertIn('"%s"' % key, body)

    def test_outcome_cards_before_the_throw(self):
        body = code(source())
        cards = between(body, "private struct ChanceOutcomeCards", "@MainActor enum ChanceAnnounce")
        self.assertIn("if !items.isEmpty {", cards)
        self.assertIn("typeSize.isAccessibilitySize ? 1 : columns", cards)
        self.assertNotIn(".lineLimit(", cards)
        coin = between(body, "struct ChanceCoinFlipKit", "private struct ChanceCoinFace")
        self.assertIn("if key.isEmpty, !spinning {\n                    ChanceOutcomeCards(items: outcomeItems, columns: 2", coin)
        self.assertIn('["heads", "tails"].filter { !action($0).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }', coin)
        self.assertIn("if values.isEmpty, count == 1 {\n                    ChanceOutcomeCards(items: faceItems, columns: 3", body)
        self.assertIn('return task.isEmpty ? nil : Text(verbatim: "\\(index + 1) · " + task)', body)

    def test_tasks_sit_on_the_players_page_outside_a_look(self):
        palette = code((ROOT / "App/DesignSystem/CYChanceKitPalette.swift").read_text(encoding="utf-8"))
        self.assertNotIn("diceFloorStops", palette)
        for fn in ("coinField", "diceField"):
            self.assertIn("static func %s(_ look: CYThemeLook?) -> Color { look?.colors.bg.swiftUIColor ?? CYDS.Tone.bg }" % fn, palette)
        for fn in ("coinInk", "diceInk", "deckInk"):
            self.assertIn("static func %s(_ look: CYThemeLook?) -> Color { look?.colors.ink.swiftUIColor ?? CYDS.Tone.text }" % fn, palette)
        self.assertIn("guard let colors = look?.colors else { return CYDS.Tone.bg }", palette)
        for hex in ("0x0B6ADC", "0xD99A16", "0xC5372F", "0x6E6E73", "0xF6EAEA"):
            self.assertNotIn(hex, palette)
        body = code(source())
        self.assertNotIn("EllipticalGradient", body)
        self.assertIn("if !context.inline, look != nil {", body)
        self.assertEqual(body.count("ChanceOutcomeCards(items:"), 2)
        self.assertEqual(body.count(".opacity(0.08))"), 2)
        for word in ("qadark", "warm", "blue / yellow / red"):
            self.assertNotIn(word, source())
        unit = (ROOT / "Tests/AppUnitTests/ChanceKitPaletteTests.swift").read_text(encoding="utf-8")
        self.assertIn("XCTAssertEqual(CYChanceKitPalette.deckTheme(index, look: nil), CYDS.Tone.bg)", unit)

    def test_a_missed_check_is_an_outcome_not_an_error(self):
        check = between(code(source()), "struct ChanceJourneyCheckView", "private func breakdownLabel")
        self.assertNotIn("NativeGameSkin.danger", check)
        self.assertNotIn("natGold", check)
        self.assertIn("passed ? NativeGameSkin.success.swiftUIColor : Color.secondary", check)
        self.assertIn('Image(systemName: success ? "checkmark.seal.fill" : "xmark.seal").foregroundStyle(verdictTint(success))', check)
        self.assertIn(".foregroundStyle(verdictTint(passed))", check)

    def test_d20_outcome_is_held_from_the_send(self):
        body = code(source())
        self.assertIn(".onChange(of: context.busy, busyChanged)", body)
        busy = between(body, "private func busyChanged(", "private func land(")
        self.assertIn("if busy, !rolled { d20Start = Date(); d20Held = true; return }", busy)
        self.assertIn("if !busy, d20Held, !landing { d20Held = false }", busy)
        land = between(body, "private func land(", "private func keptValue")
        self.assertIn("else { d20Held = false; return }", land)
        self.assertIn("guard !reduceMotion else { d20Held = false; announceOutcome(); return }", land)

if __name__ == "__main__":
    unittest.main()
