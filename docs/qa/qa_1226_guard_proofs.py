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
