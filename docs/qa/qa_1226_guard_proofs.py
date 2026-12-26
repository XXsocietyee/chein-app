#!/usr/bin/env python3
"""Proves the QA-1226 guards: undo each repair in the working tree, run its guard, expect a failure, restore.

Run from the repository root:  python3 docs/qa/qa_1226_guard_proofs.py [QA-NNN ...]
It only writes the files it undoes and puts back their exact bytes afterwards (also on Ctrl-C). It is not in
Tests/ContractChecks, so the contract suite never runs it. Each entry: the QA number, the guard test id, and the
undo: a list of (file, regex, replacement, count). The undo is the repair taken back, as close to the code before
the repair as one edit allows.
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L = "Tests.ContractChecks.test_qa_1226_guard_lost_data"
F = "Tests.ContractChecks.test_qa_1226_guard_flows"
P = "Tests.ContractChecks.test_qa_1226_guard_people_amounts"
R = "Tests.ContractChecks.test_qa_1226_guard_rest"
ED = "CheinUI/Sources/L18Publish/TopicEditorScreen.swift"
SEND = "App/CheinDataL18TopicSendLive.swift"
PUB = "CheinUI/Sources/L18Publish/PublishActivityScreen.swift"
KITS = "CheinUI/Sources/L20Play/Kits.swift"
PLAY = "App/PlayExperienceView.swift"
CLUB = "CheinUI/Sources/L08Clubs/ClubDetail.swift"

PROOFS = [
    ("QA-479", f"{L}.ThemeDraftsKeepTheirText.test_qa_479_an_own_draft_in_edit_mode_is_saved_not_sent_to_review",
     [(ED, r"private var editsSentTheme: Bool \{ mode == \.edit && !liveCloudDraft \}", "private var editsSentTheme: Bool { mode == .edit }", 1)]),
    ("QA-479", f"{L}.ThemeDraftsKeepTheirText.test_qa_479_an_own_draft_in_edit_mode_is_saved_not_sent_to_review",
     [(ED, r"if editsSentTheme \{ askSave\(\) \} else \{ saveDraft\(thenLeave: true\) \}", "if mode == .edit { askSave() } else { saveDraft(thenLeave: true) }", 1)]),
    ("QA-485", f"{L}.ThemeDraftsKeepTheirText.test_qa_485_discard_drops_the_device_copy_of_an_own_theme",
     [(ED, r"(case \.discard:\n)\s*liveDropCopy\(\)\n", r"\1", 1)]),
    ("QA-485", f"{L}.ThemeDraftsKeepTheirText.test_qa_485_reopening_reads_the_server_copy_again",
     [(SEND, r"\} else if readBefore \{\n\s*await target\.load\(\)\n[^\n]*\n\s*\}", "}", 1)]),
    ("QA-491", f"{L}.ThemeDraftsKeepTheirText.test_qa_491_the_copy_of_a_cloud_save_reopens_as_saved",
     [(SEND, r"\n\s*seed\.pageSaved = Self\.l18PageSaved\(envelope\.draft\)", "", 1)]),
    ("QA-515", f"{L}.ThemeDraftsKeepTheirText.test_qa_514_515_the_row_map_travels_with_every_local_copy",
     [(SEND, r"\n\s*l18KeepRows\(&wire, topicID: topicID, session: session\)", "", 1)]),
    ("QA-515", f"{L}.ThemeDraftsKeepTheirText.test_qa_514_515_the_row_map_travels_with_every_local_copy",
     [(SEND, r"(wire\.baseRevision = fresh\.draft\.baseRevision\n\s*wire\.preserved\[Self\.l18PageSavedKey\] = \.string\(\"1\"\))\n\s*l18KeepRows\(&wire, topicID: topicID, session: session\)", r"\1", 1)]),
    ("QA-174", f"{L}.SessionAndAnswersAreKept.test_qa_174_offline_cold_start_signs_in_with_the_cached_account",
     [("App/AppSession.swift", r"\n[^\n]*if SessionRestorationRetryPolicy\.keepsSignedIn\(error\), let saved = try\? vault\.read\(\)[^\n]*", "", 1)]),
    ("QA-208", f"{L}.SessionAndAnswersAreKept.test_qa_208_an_age_gate_decline_is_kept_on_the_device",
     [("CheinUI/Sources/L01Frame/L01Login.swift", r"@AppStorage\(\"questify\.ageGate\.declined\.v1\"\) private var ageDeclined", "@State private var ageDeclined", 1)]),
    ("QA-330", f"{L}.SessionAndAnswersAreKept.test_qa_330_each_preference_question_has_its_own_answers",
     [(KITS, r"private let options = \[\n.*?\n\s*\]\n", 'private let options = ["安静坐着", "一直在走", "和人聊天"]\n', 1),
      (KITS, r"ForEach\(options\[min\(step, 3\) - 1\]", "ForEach(options", 1)]),
    ("QA-317", f"{L}.SessionAndAnswersAreKept.test_qa_317_the_typed_answer_kit_submits_and_ends_editing",
     [(KITS, r"CheinTextField\((L20Copy\.s\(\"把你找到的字填在这里\"\)\.text\(lang\)), text: \$text, submitLabel: \.done, focus: \$focused, onSubmit: submit\)", r"CheinField(\1, text: $text)", 1)]),
    ("QA-052", f"{L}.SessionAndAnswersAreKept.test_qa_052_message_times_with_fractional_seconds_are_read",
     [("App/CheinDataL06MessagesLive.swift", r"\n\s*iso\.formatOptions = \[\.withInternetDateTime, \.withFractionalSeconds\]\n\s*if let value = iso\.date\(from: raw\) \{ return value \}", "", 1)]),
    ("QA-447", f"{L}.PublishFormKeepsWhatWasMade.test_qa_447_the_template_sheet_reads_the_list_again_and_keeps_rows_on_failure",
     [(PUB, r"\n\s*\.task \{ await reloadTemplates\(\) \}", "", 1)]),
    ("QA-465", f"{L}.PublishFormKeepsWhatWasMade.test_qa_465_the_stored_cover_is_drawn_from_its_address",
     [(PUB, r"(\} else \{\n\s*)L18LivePicture\(path: path\)(\n\s*\}\n\s*#else\n\s*)L18LivePicture\(path: path\)", r"\1CheinPicture(path)\2CheinPicture(path)", 1)]),
    ("QA-197", f"{F}.SignInAndRestore.test_qa_197_the_home_waits_for_the_session_instead_of_failing",
     [("App/CheinDataL01FrameLive.swift", r"\n\s*if session\?\.restorationFinished == false \{ return \.loading \}", "", 1)]),
    ("QA-197", f"{F}.SignInAndRestore.test_qa_197_the_home_waits_for_the_session_instead_of_failing",
     [("App/CheinDataL01FrameLive.swift", r"return Self\.homeLoadIsCancelled\(error\) \? \.loading : \.failed\(message: \"\"\)", 'return .failed(message: "")', 1)]),
    ("QA-205", f"{F}.SignInAndRestore.test_qa_205_only_a_locked_keychain_keeps_the_restore_alert",
     [("App/SessionRestorationRetrySection.swift", r"if case \.status\(let status\) = storage \{ return status == errSecInteractionNotAllowed \}", "if case .status = storage { return true }", 1)]),
    ("QA-205", f"{F}.SignInAndRestore.test_qa_205_only_a_locked_keychain_keeps_the_restore_alert",
     [("App/AppSession.swift", r"\n\s*if SessionRestorationRetryPolicy\.isUnreadableKeychainAtLaunch\(error\) \{ return \}", "", 1)]),
    ("QA-230", f"{F}.SignInAndRestore.test_qa_230_a_guest_reader_is_signed_out_not_unconfigured",
     [("App/AppSession.swift", r"MessagingSessionReader\(service: account == nil \? messagingService : nil,", "MessagingSessionReader(service: nil,", 1)]),
    ("QA-212", f"{F}.SignInAndRestore.test_qa_212_213_214_a_guest_is_asked_to_sign_in",
     [("App/ClubHomeView.swift", r"accessibilityPrefix: \"club\.home\", requiresSignIn: true, ", 'accessibilityPrefix: "club.home", ', 1)]),
    ("QA-213", f"{F}.SignInAndRestore.test_qa_212_213_214_a_guest_is_asked_to_sign_in",
     [("App/SquareBrowserView.swift", r" && \(communityGate != nil \|\| reader\.isSignedIn\)", "", 1)]),
    ("QA-214", f"{F}.SignInAndRestore.test_qa_212_213_214_a_guest_is_asked_to_sign_in",
     [("App/MPReviewedPageScreen.swift", r"\"pages/publish/activity/index\", ", "", 1)]),
    ("QA-486", f"{F}.PublishAnEvent.test_qa_486_editing_an_event_skips_the_new_event_precheck",
     [(PUB, r"if !isEdit \{\n(\s*let access = await data\.l18ActivityAccess\(\)\n\s*guard access == \.allowed else \{ return applyAccess\(access\) \}\n)\s*\}\n", r"\1", 1)]),
    ("QA-486", f"{F}.PublishAnEvent.test_qa_486_editing_an_event_skips_the_new_event_precheck",
     [(PUB, r"pushPage\(\"my-projects\"\)", 'pushPage("club-apply")', 1)]),
    ("QA-466", f"{F}.PublishAnEvent.test_qa_466_the_ticket_step_has_done_and_no_publish_over_the_keyboard",
     [(PUB, r"if !\(index == 2 && pad\.wrappedValue != nil\) \{ stepDock\(index, pad\) \}", "stepDock(index, pad)", 1)]),
    ("QA-466", f"{F}.PublishAnEvent.test_qa_466_the_ticket_step_has_done_and_no_publish_over_the_keyboard",
     [(PUB, r"\n\s*UIApplication\.shared\.sendAction\(#selector\(UIResponder\.resignFirstResponder\)[^\n]*", "", 1)]),
    ("QA-474", f"{F}.PublishAnEvent.test_qa_474_a_publish_page_from_a_link_has_one_way_out",
     [("App/NativeEntryLandingView.swift", r"if !pageLeaves \{ ToolbarItem\(placement: \.cancellationAction\)", "if true { ToolbarItem(placement: .cancellationAction)", 1)]),
    ("QA-474", f"{F}.PublishAnEvent.test_qa_474_a_publish_page_from_a_link_has_one_way_out",
     [("App/SessionPublishingModesView.swift", r"\n\s*\.preference\(key: NativeEntryPageLeaves\.self, value: true\)", "", 1)]),
    ("QA-455", f"{F}.PlayARun.test_qa_455_story_routes_never_wait_for_a_title_card",
     [(PLAY, r"guard !NativeR2Flags\.storyFlow,\n\s*let topicID, topicID > 0, !PlayThemeTitleCardMemory", "guard let topicID, topicID > 0, !PlayThemeTitleCardMemory", 1)]),
    ("QA-457", f"{F}.PlayARun.test_qa_457_the_result_follows_the_last_stop_opened_from_the_map",
     [(PLAY, r"finishShownFor = model\.identity\n.*?guard showRouteMap else \{ finishScreen = true; return \}\n.*?if model\.identity == finished \{ finishScreen = true \}\n\s*\}", "finishShownFor = model.identity; finishScreen = true", 1)]),
    ("QA-450", f"{F}.PlayARun.test_qa_450_a_wrong_answer_stands_beside_submit_without_the_recovery_row",
     [(PLAY, r"if wrongAnswer == nil, (!arrivalToldHere, )?let state = model\.submitRecovery", r"if \1let state = model.submitRecovery", 1)]),
    ("QA-057", f"{F}.ClubChatAndReports.test_qa_057_191_open_channel_goes_to_the_live_group_chat_for_members",
     [(CLUB, r"(Button \{\n\s*)openChannel\(\)", r'\1go("channel", params: ["sel": L08DtLane.channel(for: club.id), "from": "club"])', 1)]),
    ("QA-191", f"{F}.ClubChatAndReports.test_qa_057_191_open_channel_goes_to_the_live_group_chat_for_members",
     [("Core/ReleaseReviewedRouteAdmission.swift", r"\n\s*\"POST /api/club/chat\",", "", 1)]),
    ("QA-165", f"{F}.ClubChatAndReports.test_qa_165_no_report_reason_is_chosen_for_the_reporter",
     [("App/UGCSafetyComponents.swift", r"if let picked = selectedReason, !loaded\.reasons\.contains\(picked\) \{\n(\s*)selectedReason = nil", r"if selectedReason == nil {\n\1selectedReason = loaded.reasons.first", 1)]),
    ("QA-165", f"{F}.ClubChatAndReports.test_qa_165_no_report_reason_is_chosen_for_the_reporter",
     [("App/ReleaseReviewedRouteAdmission.swift".replace("App/", "Core/"), r"\n\s*\"POST /api/community-trust/reports/submit\",", "", 1)]),
]


def run(test_id):
    done = subprocess.run([sys.executable, "-B", "-m", "unittest", test_id], cwd=ROOT, capture_output=True, text=True)
    return done.returncode == 0


def main(only):
    rows = []
    for qa, test_id, undo in PROOFS:
        if only and qa not in only:
            continue
        saved = {}
        try:
            for name, pattern, repl, count in undo:
                path = ROOT / name
                saved.setdefault(path, path.read_bytes())
                text = path.read_text(encoding="utf-8")
                new, n = re.subn(pattern, repl, text, count=count, flags=re.S if ".*?" in pattern else 0)
                if n == 0:
                    raise LookupError(f"{qa}: undo pattern not found in {name}")
                path.write_text(new, encoding="utf-8")
            passes_without = run(test_id)
        except LookupError as missing:
            rows.append((qa, test_id, f"UNDO NOT APPLIED ({missing})"))
            continue
        finally:
            for path, data in saved.items():
                path.write_bytes(data)
        passes_with = run(test_id)
        verdict = "proven" if (passes_with and not passes_without) else (
            "GUARD FAILS WITH THE REPAIR" if not passes_with else "NOT PROVEN (passes without the repair)")
        rows.append((qa, test_id.rsplit(".", 1)[-1], verdict))
    for row in rows:
        print(" | ".join(row))
    return 0 if all(r[2] == "proven" for r in rows) else 1


if __name__ == "__main__":
    sys.exit(main(set(sys.argv[1:])))
