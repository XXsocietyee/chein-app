"""Offline guard for docs/release/r17-launch.md (r17 L30 App Store track, self-check).

Keeps the paste-ready store text honest: no payment claims, no retired Questify labels in the
review notes, no committed secrets or member data, store field limits, and the L27 privacy merge.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
DOC = ROOT / 'docs/release/r17-launch.md'


def section(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


class R17LaunchDocTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.doc = DOC.read_text(encoding='utf-8')
        review = section(cls.doc, '## 7. App Review notes', '### Demo account')
        cls.notes = re.search(r'```text\n(.*?)```', review, re.S).group(1)

    def test_v1_takes_no_payment_of_any_kind(self):
        self.assertIn('App v1 has no in-app payment of any kind', self.doc)
        self.assertIn('NO PURCHASES', self.notes)
        for method in ['In-App Purchase', 'WeChat Pay', 'Alipay', 'Apple Pay', 'tips', 'withdrawals', 'payouts']:
            self.assertIn(method, self.notes.split('NO PURCHASES', 1)[1].split('\n\n', 1)[0])
        for invite in ['Pay with', 'buy on the mini program', '去小程序', '前往支付']:
            self.assertNotIn(invite, self.notes)

    def test_review_notes_use_shipped_cheinui_labels(self):
        for retired in ['Browse as a guest', 'Agree and turn on', 'tap "Go"', 'Hold "End roam"', '"Official routes"']:
            self.assertNotIn(retired, self.notes, retired)
        for shipped in ['"Start roaming"', '"Agree and start"', '"End Roam"', '"Recommended routes"', 'Delete account (账号注销)']:
            self.assertIn(shipped, self.notes, shipped)

    def test_account_deletion_notes_match_cooling_off_and_blockers(self):
        deletion = self.notes.split('ACCOUNT DELETION', 1)[1].split('\n\n', 1)[0]
        self.assertIn('7-day cooling-off', deletion)
        self.assertIn('withdrawn', deletion)
        self.assertIn('second demo account', deletion)
        self.assertIn('Second account (deletion test)', self.doc)

    def test_sign_in_with_apple_handled(self):
        self.assertIn('Sign in with Apple is also offered', self.notes)
        self.assertIn('Do not submit build 23', self.doc)
        self.assertIn('auth/revoke', self.doc)

    def test_r17_features_not_claimed_before_they_ship(self):
        for claim in ['character voice', 'call cards', 'AI 合成']:
            self.assertNotIn(claim, self.notes)

    def test_no_secrets_or_member_data(self):
        self.assertIsNone(re.search(r'(?<!\d)1[3-9]\d{9}(?!\d)', self.doc), 'mainland phone number')
        self.assertIsNone(re.search(r'[\w.+-]+@[\w-]+\.[\w.]+', self.doc), 'email address')
        for marker in ['BEGIN PRIVATE KEY', 'BEGIN EC PRIVATE KEY', 'AuthKey_', 'sk-']:
            self.assertNotIn(marker, self.doc)
        demo = section(self.doc, '### Demo account', '## 8.')
        for row in re.findall(r'^\| (User name|Password|Second account[^|]*) \| (.*?) \|$', demo, re.M):
            self.assertIn('<OWNER', row[1], row[0])
        self.assertIsNone(re.search(r'(?<![\d.])\d{6}(?![\d.])', self.notes), 'verification code in notes')

    def test_store_field_limits(self):
        meta = section(self.doc, '## 5. App Store metadata', '### Description: zh-Hans')
        rows = {m.group(1): (m.group(2), m.group(3)) for m in
                re.finditer(r'^\| (Name|Subtitle|Keywords|Promotional text) \| (.*?) \| (.*?) \|$', meta, re.M)}
        limits = {'Name': 30, 'Subtitle': 30, 'Keywords': 100, 'Promotional text': 170}
        for field, limit in limits.items():
            for cell in rows[field]:
                value = re.search(r'`([^`]+)`', cell)
                value = value.group(1) if value else re.sub(r'\s*\(\d+\)$', '', cell).split(' (')[0]
                self.assertLessEqual(len(value), limit, (field, value))

    def test_privacy_follows_l27_inventory(self):
        self.assertIn('Product Interaction = Analytics + App Functionality', self.doc)
        merge = section(self.doc, '### 6.1 Location string', '## 7.')
        self.assertIn('nearby sharing in a roam is hidden in 1.0', merge)
        self.assertIn('Team sharing during a team activity stays', merge)
        for text in (self.doc, (ROOT / 'docs/release/app-store-pack.md').read_text(encoding='utf-8')):
            for gone in ('Nearby players see your rough location', 'Nearby players can see a rough location', '附近玩家才会看到你的大致位置',
                         '同场队伍才会看到你的位置', 'Background audio plays',
                         # Team area sharing is off on the server in 1.0: the store copy does not promise it.
                         'Teammates see your approximate area', '本队队友才会看到你的大致位置', 'about 500 m', '约 500 米范围'):
                self.assertNotIn(gone, text)
        self.assertIn('亮屏游玩路线时', merge)
        self.assertIn('不可能的跳变', merge)

    def test_permission_table_lists_every_key(self):
        perms = section(self.doc, '## 6. Permission strings', '### 6.1')
        for key in ['NSLocationWhenInUseUsageDescription', 'NSCameraUsageDescription', 'NSPhotoLibraryAddUsageDescription',
                    'NSMicrophoneUsageDescription', 'NSMotionUsageDescription']:
            self.assertIn(key, perms)
        self.assertNotIn('NSLocationAlwaysAndWhenInUseUsageDescription` | ✓', perms)

    def test_correct_launch_base_documented(self):
        base = section(self.doc, '### 1.1 Correct base for r17 app work', 'L30 tried to cherry-pick')
        self.assertIn('**The correct base for any chein-app change that is meant to ship in 1.0.x is `origin/ui/preview-1220`, not `origin/main`.**', base)
        self.assertIn('git merge-base --is-ancestor origin/ui/preview-1220 HEAD', base)
        self.assertIn('origin/native/launch-1217', base)
        self.assertIn('feature/deregister-apple-proof-1222', base)
        self.assertIn('see \u00a71.1', self.doc.split('\n', 3)[2])

    def test_self_check_section_present(self):
        self.assertIn('## 10. Self-check', self.doc)


if __name__ == '__main__':
    unittest.main()
