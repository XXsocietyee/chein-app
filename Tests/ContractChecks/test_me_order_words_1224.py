"""我的 shows the same order word as the order page and the ticket (QA-442)."""
from pathlib import Path
import unittest

LIVE = Path(__file__).resolve().parents[2] / "App/CheinDataL01FrameLive.swift"


class MeOrderWords(unittest.TestCase):
    def test_the_shared_word_comes_first(self):
        live = LIVE.read_text(encoding="utf-8")
        self.assertIn("L13LiveMap.statusTag(row.historyTagKey(now: now)) ?? state", live)
        self.assertIn("status: status,", live)


if __name__ == "__main__":
    unittest.main()
