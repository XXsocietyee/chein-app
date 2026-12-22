"""CheinHost (the review app) must have a text for every privacy key of the main app.

iOS ends an app that asks for motion, camera, location, microphone or photo access without the matching
Info.plist text. CheinHost generates its Info.plist from its own build settings, so the keys of
Config/Base.xcconfig and Config/Info.plist do not reach it by themselves.
"""
import pathlib
import plistlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
KEY = r'INFOPLIST_KEY_(NS\w+UsageDescription)'


class CheinHostUsageStrings(unittest.TestCase):
    def test_every_configuration_has_a_text_for_each_main_app_key(self):
        base = (ROOT / 'Config/Base.xcconfig').read_text(encoding='utf-8')
        wanted = dict(re.findall(rf'^{KEY}\s*=\s*(.+?)\s*$', base, re.M))
        info = plistlib.loads((ROOT / 'Config/Info.plist').read_bytes())
        wanted.update({k: v for k, v in info.items() if re.fullmatch(r'NS\w+UsageDescription', k) and '$(' not in v})
        self.assertLessEqual({'NSMotionUsageDescription', 'NSPhotoLibraryAddUsageDescription'}, set(wanted))
        project = (ROOT / 'CheinHost/CheinHost.xcodeproj/project.pbxproj').read_text(encoding='utf-8')
        blocks = [b for b in re.findall(r'"?buildSettings"? = \{(.*?)\n\t\t\t\};', project, re.S)
                  if 'GENERATE_INFOPLIST_FILE' in b]
        self.assertEqual(len(blocks), 2, 'expected the Debug and Release settings of the CheinHost target')
        for block in blocks:
            texts = {k: v for k, v in re.findall(rf'"?{KEY}"? = "(.*)";', block) if v.strip()}
            self.assertEqual(set(wanted) - set(texts), set(), 'CheinHost would crash when it asks for these')


if __name__ == '__main__':
    unittest.main()
