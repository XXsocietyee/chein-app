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

    def test_a_tick_redraws_only_the_clock(self):
        timed = src("NativeGameTimedKit")
        kit = timed[timed.index("struct NativeGameTimedKit"):timed.index("private extension NativeGameTimedKit")]
        self.assertNotIn("@State private var elapsed", kit)
        self.assertNotIn("clock.elapsed", kit)
        self.assertIn("if next != reaction { reaction = next }", kit)
        self.assertNotIn("reaction.tick(now: now) }", kit)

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
        self.assertEqual(value("playkit.error.network", "en"), "Network error. Please try again later.")
        self.assertEqual(value("playkit.window.refresh", "zh-Hans"), "刷新")
        self.assertEqual(value("nativePlatform.reminder.cancel", "zh-Hans"), "取消提醒")

    # Games lead answers on the PR (12-24).

    def test_lead_colours(self):
        answer = src("NativeGameAnswerKits")
        self.assertIn("(CYDS.Tone.raised, CYDS.Tone.text2)", answer)
        self.assertNotIn("CYAnswerKitPalette.pricePairPoster(", answer)
        sort = src("NativeGameSortKits")
        self.assertNotIn("playkitSilent", sort)
        silent = sort[sort.index('Text("playkitLegacy.silent.performed'):sort.index('Text("playkitLegacy.silent.giveUp")')]
        self.assertNotIn(".updatesFrequently", silent)
        self.assertNotIn("CYColor.warningText", src("NativeGameKitsB"))
        self.assertIn("static let unlitFace = Color.white.opacity(0.08)", sort)
        self.assertIn("if inLine || filled { return NativeBingoTone.litFace }", sort)
        for old in ("bingoDoneFace", "bingoLineFace", "bingoRibbonFace"):
            self.assertNotIn(old, sort)
        self.assertIn("if look != nil, palette.colorScheme == .dark {", src("NativeGameShell"))

    def test_bingo_lit_cell_is_not_a_button(self):
        sort = src("NativeGameSortKits")
        cell = sort[sort.index("func nativeBingoCell"):sort.index("// G11: the cell explains itself")]
        self.assertIn("if filled {\n                face\n            } else {\n                Button { nativeIndex = index } label: { face }", cell)
        self.assertIn(".accessibilityAddTraits(filled ? .isSelected : .isButton)", cell)

    def test_branch_rows_confirm_then_send(self):
        choice = src("ChoiceKits")
        branch = choice[choice.index("struct ChoiceBranchKit"):choice.index("// MARK: - musiccorner")]
        self.assertNotIn("Picker(", branch)
        self.assertIn(".confirmationDialog(", branch)
        self.assertIn('context.submit("CHOOSE", ["optionId": .string(option.id)])', branch)
        self.assertIn('Image(systemName: "chevron.right")', branch)
        kits_b = src("NativeGameKitsB")
        self.assertIn("each row confirms in the system dialog and sends; there is no bottom 确认选择.\n            return nil", kits_b)

    def test_accusation_grid_two_taps_and_way_on(self):
        kits_c = src("NativeGameKitsC")
        acc = kits_c[kits_c.index("struct NativeGameAccusationKit"):]
        self.assertNotIn("confirmOpen", acc)
        self.assertNotIn("playkit.questo.unavailable", acc)
        self.assertIn("count: dynamicTypeSize.isAccessibilitySize ? 1 : min(3, projection.suspects.count)", acc)
        self.assertIn("if armed == suspect.id {", acc)
        self.assertIn('appLocalized("playkit.accusation.confirmAsk \\(name)", locale: locale)', acc)
        self.assertIn("guard let suspect, accuse != nil else { return nil }", acc)
        self.assertIn('Label("playx.stop.cannotComplete", systemImage: "exclamationmark.triangle")', acc)
        self.assertIn('Button("playx.refresh", action: reload)', acc)
        self.assertIn('Button("mp.common.reload", action: reload)', kits_c)
        self.assertEqual(kits_c.count("reload: nativeReload)"), 3)  # compare, mixer, accusation
        screen = (ROOT / "App/PlayKitScreen.swift").read_text(encoding="utf-8")
        self.assertIn("await model.refreshAuthoritative()", screen[screen.index("var nativeReload"):])

    def test_hidden_object_nine_zones(self):
        kits_b = src("NativeGameKitsB")
        self.assertNotIn("playkit.hidden.center", kits_b)
        self.assertIn('nativePrepare("SUBMIT_HIDDEN_OBJECT", ["x": .number(zone.x), "y": .number(zone.y)])', kits_b)
        self.assertIn('[["topLeft", "top", "topRight"], ["left", "center", "right"], ["bottomLeft", "bottom", "bottomRight"]]', kits_b)
        self.assertIn("let centres = [1.0 / 6, 0.5, 5.0 / 6]", kits_b)

    def test_profile_keeps_the_keyboard(self):
        answer = src("NativeGameAnswerKits")
        self.assertIn(".focused($profileFocus, equals: key)", answer)
        self.assertIn('profileFocus = next.flatMap { $0["kind"].text == "pick" ? nil : $0["key"].text }', answer)
        self.assertIn("@FocusState var profileFocus: String?", (ROOT / "App/PlayKitScreen.swift").read_text(encoding="utf-8"))

    def test_time_window_hides_the_reminder_without_a_service(self):
        view = (ROOT / "App/NativeMotionReminderViews.swift").read_text(encoding="utf-8")
        window = view[view.index("struct NativeTimeWindowHostView"):]
        self.assertNotIn("nativePlatform.disabled", window)
        self.assertIn("} else if stage != nil, stage?.window == nil {", window)

    def test_spoken_steps_and_tries(self):
        kit = src("NativeGameBarterMixerKits")
        self.assertEqual(kit.count("playkit.cooldown.a11ySubmit \\(NativeGameLimitBar.spokenSeconds(cooldownLeft))"), 2)
        hud = src("NativeGameHUD")
        self.assertIn('.accessibilityValue(Text("nativeGames.hud.tryOf \\(NativeGameHUDModel.currentTry(left: left, cap: cap)) \\(cap)"))', hud)
        self.assertIn("static func currentTry(left: Int, cap: Int) -> Int { max(1, min(cap, cap - left + 1)) }", hud)

        def current_try(left, cap):  # mirror
            return max(1, min(cap, cap - left + 1))
        self.assertEqual([current_try(3, 3), current_try(1, 3), current_try(0, 3)], [1, 3, 3])

    def test_lead_copy(self):
        import json
        strings = json.loads((ROOT / "Resources/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]

        def value(key, lang):
            return strings[key]["localizations"][lang]["stringUnit"]["value"]
        expected = {
            "playkit.daily.saveFailed": ("保存失败", "Save failed"),
            "playkit.rewardNote.xpBadgeOnly": ("只记探索值和徽章", "Exploration points and badges only"),
            "nativeGames.hud.tryOf %lld %lld": ("第 %1$lld 次，共 %2$lld 次", "Try %1$lld of %2$lld"),
            "playkit.accusation.confirmAsk %@": ("确认指认 %@？", "Confirm accusing %@?"),
            "playkit.hidden.zone.topLeft": ("左上", "Top left"),
            "playkit.hidden.zone.bottomRight": ("右下", "Bottom right"),
        }
        for key, (zh, en) in expected.items():
            self.assertEqual((value(key, "zh-Hans"), value(key, "en")), (zh, en), key)
        self.assertNotIn("没存进相册", src("ChoiceKits"))
        tool = (ROOT / "tools/add_parity_g8_kits_sort_localizations.py").read_text(encoding="utf-8")
        self.assertIn("'playkit.match.fb.retryUnpair': ('Some pairs are wrong', '还有没连对的'),", tool)

    def test_countdown_starts_on_the_first_tap(self):
        """The mini-program starts it from the button and reports the end itself: no question in between."""
        host = (ROOT / "App/NativeR2/Games/NativeGameScreenHost.swift").read_text(encoding="utf-8")
        direct = host.split("static let directWriteKinds", 1)[1].split("]", 1)[0]
        self.assertIn(".countdown", direct)


if __name__ == "__main__":
    unittest.main()
