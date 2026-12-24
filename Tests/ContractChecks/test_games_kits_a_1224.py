"""Play tasks A (answers, sorting, timed) to the page standard, 12-24.

Pins the repairs: haptics only through cyHaptic / HapticsService, the limit bar is not read every second,
and a fresh fail is spoken.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAMES = ROOT / "App/NativeR2/Games"
KIT_FILES = ["NativeGameShell", "NativeGameHUD", "NativeGameLimitBar", "NativeGameAnswerKits", "NativeGameSortKits",
             "NativeGameTimedKit", "NativeGameKitsB", "NativeGameKitsC", "ChoiceKits", "NativeGameBarterMixerKits"]
DIRECT = re.compile(r"\.sensoryFeedback\s*\(|\bUI(?:Impact|Notification|Selection)FeedbackGenerator\b")


def src(name):
    return (GAMES / f"{name}.swift").read_text(encoding="utf-8")


def code(text):
    return "\n".join(line.split("//", 1)[0] for line in text.splitlines())


class GamesKitsA(unittest.TestCase):
    def test_kits_play_haptics_only_through_the_service(self):
        hits = [f"{name}:{n}" for name in KIT_FILES for n, line in enumerate(code(src(name)).splitlines(), 1)
                if DIRECT.search(line)]
        self.assertEqual(hits, [], "use cyHaptic(_:trigger:) / CYHaptics.play(), which follow the haptics setting")

    def test_no_closure_literal_haptic_conditions(self):
        for name in KIT_FILES:
            self.assertNotRegex(code(src(name)), r"\.cyHaptic\([^{\n]*where:\s*\{", name)

    def test_stopwatch_measured_haptic_goes_through_the_service(self):
        timed = src("NativeGameTimedKit")
        self.assertIn("func measuredHaptic(_ old: Bool, _ now: Bool) -> CYHaptics?", timed)
        self.assertIn("measuredHaptic(old, now)?.play()", timed)

    def test_limit_bar_speaks_in_steps(self):
        bar = src("NativeGameLimitBar")
        self.assertIn('playkit.limit.secondsLeft \\(Self.spokenSeconds(remaining))', bar)
        self.assertNotIn('playkit.limit.secondsLeft \\(remaining)', bar)

        def spoken(remaining):  # mirror of NativeGameLimitBar.spokenSeconds
            if remaining <= 0:
                return 0
            step = 10 if remaining > 10 else 5
            return (remaining + step - 1) // step * step
        self.assertEqual([spoken(s) for s in (0, 1, 5, 6, 10, 11, 29, 60)], [0, 5, 5, 10, 10, 20, 30, 60])
        self.assertIn("let step = remaining > 10 ? 10 : 5", bar)

    def test_fresh_fail_is_spoken_once(self):
        shell = src("NativeGameShell")
        self.assertIn("guard next == .notPassed, old != .notPassed, (wrongReply ?? \"\").isEmpty else { return nil }", shell)
        self.assertIn('return timedOut ? "playVerdict.timeUp" : "playVerdict.failed"', shell)
        self.assertEqual(shell.count("celebrate: celebrate, timedOut: timedOut))"), 2)

    def test_choice_rows_play_one_pick_haptic(self):
        answer = src("NativeGameAnswerKits")
        self.assertIn("CYHaptics.selection.play()\n            nativeToggle(id, multi: multi)", answer)
        self.assertNotIn(".cyHaptic(.selection, trigger: selected)\n        .onChange(of: raw[\"attempts\"]", answer)
        self.assertEqual(answer.count(".cyHaptic(.selection, trigger: selected)"), 1)  # price pair only

    def test_states_and_results_are_spoken(self):
        answer = src("NativeGameAnswerKits")
        self.assertIn(".accessibilityAddTraits(option.id == mine ? .isSelected : [])", answer)
        self.assertIn(".accessibilityAddTraits(text == suggestion ? .isSelected : [])", answer)
        self.assertIn(".accessibilityAddTraits(text == preset ? .isSelected : [])", answer)
        self.assertIn(".onAppear { nativeAnnounceEstimateMiss(tier) }", answer)
        timed = src("NativeGameTimedKit")
        self.assertIn('let number = Text(verbatim: figure.big + " ") + Text("playkit.reaction.unit")', timed)
        music = src("ChoiceKits")
        self.assertIn(".accessibilityValue(Text(Duration.seconds(seconds), format: .units(", music)
        cooldown = (ROOT / "App/PlayKitMistakeCooldownViews.swift").read_text(encoding="utf-8")
        self.assertNotIn(".updatesFrequently", cooldown)

    def test_stopwatch_stage_is_the_only_tap_target(self):
        timed = src("NativeGameTimedKit")
        self.assertIn(".modifier(NativeTimedStageTap(active: kind == .stopwatch, action: { stopwatchStop() }))", timed)
        self.assertNotIn(".onTapGesture { stopwatchStop() }", timed)
        self.assertEqual(timed.count(".onSubmit { typingFocused = false }"), 2)

    def test_large_text_and_targets(self):
        answer = src("NativeGameAnswerKits")
        self.assertIn(".frame(minWidth: 32, minHeight: 32)", answer)
        self.assertNotIn(".frame(width: 32, height: 32)", answer)
        self.assertIn(".frame(minWidth: 44, minHeight: 44)", answer)
        questo = (ROOT / "App/PlayKitQuestoViews.swift").read_text(encoding="utf-8")
        self.assertNotIn(".frame(height: CYDS.Size.button)", questo)
        self.assertIn("maximum: max(64, keyTile)", questo)
        self.assertNotIn("CYNight.lanternHot", questo[questo.index("struct PlayKitLetterSlotFace"):questo.index("struct PlayKitLetterSlotFace") + 4000])
        self.assertIn(".frame(minWidth: 120, minHeight: 120)", src("NativeGameKitsB"))
        choice = src("ChoiceKits")
        self.assertIn("HStack(spacing: CYSpacing.sm) { dailyFooterParts }", choice)
        self.assertIn("VStack(spacing: CYSpacing.xs) { dailyFooterParts }", choice)

    def test_errors_use_the_standard_line(self):
        for name in ("NativeGameAnswerKits", "NativeGameTimedKit", "NativeGameKitsB", "NativeGameKitsC"):
            body = code(src(name))
            for old in ('"playkit.configurationInvalid"', '"playkit.imageUnavailable"', '"playkit.compare.invalid"'):
                self.assertNotIn(old, body, name)
        catalogue = (ROOT / "Resources/Localizable.xcstrings").read_text(encoding="utf-8")
        import json
        strings = json.loads(catalogue)["strings"]

        def value(key, lang):
            return strings[key]["localizations"][lang]["stringUnit"]["value"]
        self.assertEqual(value("mp.common.loadFailed", "zh-Hans"), "加载失败")
        for key, zh, en in (("playkit.match.fb.retryUnpair", "还有没连对的", "Some pairs are wrong"),
                            ("playkit.classify.someWrong", "还有分错的", "Some are in the wrong place."),
                            ("playkit.sort.fb.exhausted", "次数用完了", "No tries left"),
                            ("playkit.compare.reload", "载入上次提交", "Load last submission"),
                            ("playkit.compare.changed", "内容已更新", "Content updated")):
            self.assertEqual((value(key, "zh-Hans"), value(key, "en")), (zh, en), key)

    def test_no_helper_lines_on_screen(self):
        self.assertNotIn('Text("playkit.qa.tableCue")', src("NativeGameAnswerKits"))
        kits_c = src("NativeGameKitsC")
        self.assertNotIn('Text("playkit.jigsaw.instructions").foregroundStyle', kits_c)
        self.assertIn('.accessibilityHint(Text("playkit.jigsaw.instructions"))', kits_c)
        self.assertNotIn("尝好了，松手睁眼", code(src("NativeGameKitsB")))

    def test_colour_rule_no_green_text(self):
        self.assertIn('resultKey == "playkit.estimate.result.hit" ? Color.primary : CYColor.dangerText', src("NativeGameAnswerKits"))
        sort = src("NativeGameSortKits")
        self.assertIn(".foregroundStyle(feedback.ok ? Color.primary : CYColor.dangerText)", sort)
        self.assertNotIn(".tint(nativeReasoningPassed ? CYColor.successText : nil)", sort)
        timed = src("NativeGameTimedKit")
        self.assertIn("skin?.ok.swiftUIColor ?? Color.primary", timed)
        self.assertNotIn('Text("playkit.type.exact").font(.headline).foregroundStyle(CYColor.successText)', timed)
        self.assertNotIn(".foregroundStyle(done ? Color.green : Color.primary)\n                    .accessibilityAddTraits", src("NativeGameKitsB"))

    def test_barter_and_mixer(self):
        kit = src("NativeGameBarterMixerKits")
        self.assertNotIn(".lineLimit(1)", kit)
        self.assertNotIn(".frame(width: 28, height: 28)", kit)
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))", kit)
        self.assertNotIn("CYColor.successSoft", kit)
        self.assertNotIn('locale.pick("，开着", ", on")', kit)
        self.assertIn(".accessibilityLabel(Text(verbatim: track.label))", kit)
        self.assertNotIn("foregroundStyle(.tint)", kit)
        self.assertEqual(kit.count("AccessibilityNotification.Announcement(line).post()"), 2)

    def test_time_window(self):
        view = (ROOT / "App/NativeMotionReminderViews.swift").read_text(encoding="utf-8")
        window = view[view.index("struct NativeTimeWindowHostView"):]
        self.assertNotIn('Text("nativePlatform.reminder.boundary")', window)
        self.assertNotIn("role: .destructive", window)
        self.assertNotIn(".cy(.destructive)", window)
        self.assertNotIn(".foregroundStyle(.tint)", window)
        self.assertIn("Text(LocalizedStringKey(Self.issueKey(issue)))", window)
        self.assertIn('case .network: return "playkit.error.network"', window)
        import json
        strings = json.loads((ROOT / "Resources/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]

        def value(key, lang):
            return strings[key]["localizations"][lang]["stringUnit"]["value"]
        self.assertEqual(value("playkit.error.network", "zh-Hans"), "网络异常，请稍后重试")
        self.assertEqual(value("playkit.window.refresh", "zh-Hans"), "刷新")
        self.assertEqual(value("nativePlatform.reminder.cancel", "zh-Hans"), "取消提醒")


if __name__ == "__main__":
    unittest.main()
