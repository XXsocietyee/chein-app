"""设置 › 触感反馈: one phone setting for every haptic.

The kit (CheinDesign `CheinHapticSetting`) and the app's HapticsService (Core `DefaultHapticsPreferenceReader`) read
the same UserDefaults key. Core cannot import CheinDesign, so the key is written twice; this keeps them equal and
checks that Core lets that switch decide once it has been used.
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class HapticsSettingKey(unittest.TestCase):
    def test_kit_and_core_read_one_key(self):
        kit = (ROOT / "CheinUI/Sources/CheinDesign/CheinTokens.swift").read_text(encoding="utf-8")
        core = (ROOT / "Core/HapticsService.swift").read_text(encoding="utf-8")
        kit_key = re.search(r'public static let defaultsKey = "([^"]+)"', kit[kit.index("enum CheinHapticSetting"):]).group(1)
        core_key = re.search(r'public static let settingKey = "([^"]+)"', core).group(1)
        self.assertEqual(kit_key, core_key)
        reader = core[core.index("public func isInAppHapticsEnabled()"):]
        self.assertIn("if let on = defaults.object(forKey: Self.settingKey) as? Bool { return on }",
                      reader[:reader.index("public func isSystemHapticsEnabled()")])


if __name__ == "__main__":
    unittest.main()
