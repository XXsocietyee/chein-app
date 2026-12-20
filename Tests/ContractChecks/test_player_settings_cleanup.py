import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI/Sources/L15Account"


class PlayerSettingsCleanupChecks(unittest.TestCase):
    def test_settings_has_no_appearance_row(self):
        """QA-113: the player app is dark-only, so 设置 offers no 外观 row that only toasts."""
        text = (L15 / "SettingsScreen.swift").read_text(encoding="utf-8")
        self.assertNotIn('C("外观", "Appearance")', text)

    def test_roam_history_hides_on_this_day(self):
        """QA-116: 那年今日 is hidden in this release; the roam history tools offer only 月度回顾 and 导出."""
        text = (ROOT / "CheinUI/Sources/L04Passport/HistoryPage.swift").read_text(encoding="utf-8")
        self.assertNotIn('CheinLink.to("tools-anniversary")', text)
        self.assertIn('CheinLink.to("tools-monthly-recap")', text)

    def test_about_version_is_never_a_dash(self):
        """QA-141: About reads the running bundle's version and build when the live read has none."""
        text = (L15 / "AboutScreen.swift").read_text(encoding="utf-8")
        self.assertNotIn('"版本 —"', text)
        self.assertNotIn('live.version ?? "—"', text)
        self.assertIn('info?["CFBundleShortVersionString"]', text)

    def test_live_invoice_email_starts_empty(self):
        """QA-133: the 发送到邮箱 field never pre-fills the design sample address with live data."""
        text = (ROOT / "CheinUI/Sources/L14Wallet/L14Model.swift").read_text(encoding="utf-8")
        self.assertIn('if live != nil { _email = Published(initialValue: "") }', text)

    def test_pages_pushed_from_settings_show_one_back(self):
        """QA-111: 我的收藏 / 投诉建议 / 我的申诉 / 我的举报 keep the system back and drop the lane chevron."""
        support = (L15 / "AccountSupport.swift").read_text(encoding="utf-8")
        catalog = (L15 / "Catalog.swift").read_text(encoding="utf-8")
        self.assertIn('static let systemBarPages: Set<String> = ["my-likes", "complaint", "appeal", "report-list"]', support)
        self.assertIn(".environment(\\.cheinSystemBack, Self.systemBarPages.contains(pageID) && (pushed || lanePop != nil))", support)
        self.assertIn("AccountPageBody(route: route, pushed: true)", catalog)
        for lane in ("L02Discover", "L16Growth"):
            for path in (ROOT / "CheinUI/Sources" / lane).glob("*.swift"):
                self.assertNotIn("toolbar(.hidden, for: .navigationBar)", path.read_text(encoding="utf-8"), path.name)


if __name__ == "__main__":
    unittest.main()
