#!/usr/bin/env python3
"""使用数据 is off until the person turns it on, and a choice made while signed out is sent at every sign-in (#705).

Structural check only (no simulator in the routine): the send runs from NativeSessionRoot, keyed by
session.sessionRevision (changes on sign-in, sign-out and account switch), and never from the one-time live registry.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


class PrivacyUsageDataSignInSync(unittest.TestCase):
    def test_send_runs_per_session_revision(self):
        root = read("App/QuestifyApp.swift")
        start = root.index("struct NativeSessionRoot")
        self.assertIn(".modifier(PrivacyAnalyticsSignInSync(session: session))", root[start:start + 6000])
        live = read("App/CheinDataPrivacyYourDataLive.swift")
        self.assertIn(".task(id: session.sessionRevision)", live)
        modifier = live[live.index("struct PrivacyAnalyticsSignInSync"):]
        self.assertIn("syncUsageChoice()", modifier)
        self.assertNotIn("deviceUnsent", modifier)  # runs for every member: an older queue goes, another phone's choice arrives
        sync = live[live.index("func syncUsageChoice()"):live.index("func sendSignedOutChoice()")]
        self.assertIn("await sendSignedOutChoice()", sync)
        self.assertLess(sync.index("if gate.memberChoice(account) != true { Self.dropQueue(account) }"), sync.index("await "))

    def test_registration_does_not_send(self):
        live = read("App/CheinDataPrivacyYourDataLive.swift")
        reg = live[live.index("enum PrivacyYourDataLiveRegistration"):live.index("struct PrivacyAnalyticsSignInSync")]
        self.assertNotIn("sendSignedOutChoice", reg)

    def test_queue_dropped_without_a_client(self):
        live = read("App/CheinDataPrivacyYourDataLive.swift")
        self.assertNotIn("analyticsEventClient?.dropQueued()", live)
        self.assertRegex(live, re.escape("AnalyticsDefaultsQueueStore().save([], accountID: account)"))

    def test_off_until_the_person_turns_it_on(self):
        core = read("Core/PrivacyAnalyticsPreference.swift")
        gate = core[core.index("public final class PrivacyAnalyticsGate"):]
        self.assertIn("return memberChoice(accountID) ?? false", gate)
        self.assertIn("guard state.source == .member else { forgetMember(accountID); return }", gate)
        live = read("App/CheinDataPrivacyYourDataLive.swift")
        self.assertIn(".onPhone(on: gate.deviceChoice ?? false)", live)
        row = read("CheinUI/Sources/L15Account/PrivacyYourData.swift")
        # The group's state lives in the page-owned model (the loader runs on the page, never on the empty group).
        self.assertIn("@Published var usageOn = false", row)
        for text in (gate, live, row):
            self.assertNotIn("?? true", text)

    def test_a_stored_on_does_not_count_where_the_switch_is_not_offered(self):
        gate = read("Core/PrivacyAnalyticsPreference.swift")
        track = gate[gate.index("public func mayTrack("):gate.index("public func mayFlush(")]
        self.assertLess(track.index("guard PlayerGapService.offersPrivacyAnalytics(baseURL: baseURL) else { return false }"),
                        track.index("deviceUnsent"))
        live = read("App/CheinDataPrivacyYourDataLive.swift")
        sync = live[live.index("func syncUsageChoice()"):live.index("func sendSignedOutChoice()")]
        closed = sync[sync.index("guard offered else {"):sync.index("return\n        }")]
        for step in ("gate.forgetMember(account)", "gate.forgetDevice()", "Self.dropQueue(account)"):
            self.assertIn(step, closed)
        self.assertLess(sync.index("guard offered else {"), sync.index("privacyAnalyticsState()"))

    def test_every_event_client_asks_the_gate(self):
        """One sender: nothing in the app builds a client, or posts a batch, past the switch."""
        built, posted = [], []
        for folder in ("App", "Core", "CheinUI/Sources"):
            for file in sorted((ROOT / folder).rglob("*.swift")):
                text = file.read_text(encoding="utf-8")
                rel = file.relative_to(ROOT).as_posix()
                for match in re.finditer(r"AnalyticsEventClient\(accountID:", text):
                    built.append(rel)
                    call = text[match.start():match.start() + 1200]
                    self.assertIn("mayTrack: { PrivacyAnalyticsGate.shared.mayTrack(accountID: account, baseURL: host) }", call, rel)
                    self.assertIn("mayFlush: { PrivacyAnalyticsGate.shared.mayFlush(accountID: account, baseURL: host) }", call, rel)
                if re.search(r"\.postAnalyticsBatch\(", text):
                    posted.append(rel)
        self.assertEqual(built, ["App/PlayerParityBViews.swift"])
        self.assertEqual(posted, ["App/PlayerParityBViews.swift"])

    def test_gate_on_top_of_batch_five(self):
        client = read("Core/AnalyticsEventClient.swift")
        self.assertIn("mayTrack(), var queue", client)
        self.assertIn("while isCurrent(), mayFlush()", client)
        self.assertIn("batchLimit", client)  # #614 shrinking batches kept
        views = read("App/PlayerParityBViews.swift")
        self.assertIn("UsageConsentEnvironment.policy.granted", views)  # #614 agreement check kept
        self.assertIn("analyticsBatchAttribution()", views)


if __name__ == "__main__":
    unittest.main()
