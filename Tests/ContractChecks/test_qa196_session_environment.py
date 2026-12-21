"""QA-196 smoke check: pages the merchant workbench pushes read `@EnvironmentObject AppSession`.

`CheinNavigationRoot` reuses the shell's NavigationStack, so a pushed page is built in the stack's environment. The
session must be injected at the shell root (`NativeSessionRoot`) and handed to every workbench destination; dropping
either brings back "No ObservableObject of type AppSession found" on 更多 › 管理优惠券 / 收款账户.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8")


class SessionEnvironmentTests(unittest.TestCase):
    def test_shell_root_injects_session(self):
        src = read("App/QuestifyApp.swift")
        root = src[src.index("struct NativeSessionRoot"):]
        root = root[:root.index("extension MPParityRoute")]
        self.assertIn(".environmentObject(session)", root)

    def test_payout_account_reads_session(self):
        self.assertIn("@EnvironmentObject private var session: AppSession", read("App/MerchantPayoutAccountView.swift"))

    def test_every_workbench_destination_gets_the_session(self):
        src = read("App/MerchantHomeView.swift")
        body = src[src.index(".navigationDestination(item: $quickRoute)"):]
        body = body[:body.index(".refreshable")]
        destinations = len(re.findall(r"\.navigationDestination\(", body))
        self.assertEqual(destinations, 4)
        self.assertEqual(body.count(".merchantSessionEnvironment(reader as? AppSession)"), destinations)


if __name__ == "__main__":
    unittest.main()
