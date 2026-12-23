"""tools/parity/crash_reports.py: a crash of the picture run names its page, its reason and the top frames."""
import contextlib
import importlib.util
import io
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("crash_reports", ROOT / "tools/parity/crash_reports.py")
crash_reports = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(crash_reports)

BODY = {
    "captureTime": "2026-12-22 22:26:11.4821 +0000",
    "exception": {"type": "EXC_BREAKPOINT", "signal": "SIGTRAP"},
    "termination": {"indicator": "Trace/BPT trap: 5"},
    "asi": {"SwiftUICore": ["Fatal error: No ObservableObject of type LaneDeck found."]},
    "faultingThread": 1,
    "usedImages": [{"name": "libswiftCore.dylib"}, {"name": "CheinHost.debug.dylib"}],
    "threads": [{"frames": []}, {"frames": [
        {"imageIndex": 0, "symbol": "_assertionFailure"},
        {"imageIndex": 1, "symbol": "LaneLevel.body.getter", "sourceFile": "AddressScreens.swift", "sourceLine": 906}]}],
}


class CrashReportsTests(unittest.TestCase):
    def run_tool(self, text):
        with tempfile.TemporaryDirectory() as folder:
            Path(folder, "CheinHost-1.ips").write_text(text, encoding="utf-8")
            times = Path(folder, "times.txt")
            times.write_text("2026-12-22T22:26:08Z support-requests\n2026-12-22T22:26:13Z support-requests@steps\n", encoding="utf-8")
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                crash_reports.main(folder, str(times))
            return out.getvalue()

    def test_names_the_page_the_reason_and_the_line(self):
        text = self.run_tool('{"app_name":"CheinHost"}\n' + json.dumps(BODY))
        self.assertIn("## Crash reports: 1", text)
        self.assertIn("### support-requests\n", text)
        self.assertIn("No ObservableObject of type LaneDeck found.", text)
        self.assertIn("LaneLevel.body.getter (AddressScreens.swift:906)", text)

    def test_an_unreadable_report_is_named(self):
        self.assertIn("CheinHost-1.ips", self.run_tool("not json"))


if __name__ == "__main__":
    unittest.main()
