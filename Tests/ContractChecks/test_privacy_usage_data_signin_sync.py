#!/usr/bin/env python3
"""st-privacy (#705 review): a 使用数据 choice made while signed out is sent at every sign-in, not only at app start.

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
        self.assertIn("sendSignedOutChoice()", live)

    def test_registration_does_not_send(self):
        live = read("App/CheinDataPrivacyYourDataLive.swift")
        reg = live[live.index("enum PrivacyYourDataLiveRegistration"):live.index("struct PrivacyAnalyticsSignInSync")]
        self.assertNotIn("sendSignedOutChoice", reg)

    def test_queue_dropped_without_a_client(self):
        live = read("App/CheinDataPrivacyYourDataLive.swift")
        self.assertNotIn("analyticsEventClient?.dropQueued()", live)
        self.assertRegex(live, re.escape("AnalyticsDefaultsQueueStore().save([], accountID: account)"))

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
