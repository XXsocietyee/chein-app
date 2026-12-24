"""G1/G2 (docs/games/GAME-HOST-1222.md): share or save a picture from the owner's games.

Source contracts only; they do not compile Swift. The page script itself is run on the real game files by
Tests/GamePictureWeb/game_picture_page.test.js (Node + Playwright)."""
import json
import plistlib
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PICTURE = 'CheinUI/Sources/L19Games/L19GamePicture.swift'
SHELL = 'CheinUI/Sources/L19Games/L19GameShell.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def code(path):
    return re.sub(r'//[^\n]*', '', read(path))


def page_script():
    match = re.search(r'static let page = #"""\n(.*?)\n    """#', read(PICTURE), re.S)
    assert match, 'page script not found'
    return match.group(1)


class GamePicture(unittest.TestCase):
    def test_the_shell_only_attaches_the_feature(self):
        shell = code(SHELL)
        self.assertIn('pictureGame: L19GamePicture.game(for: model.pageID), onPicture: { model.report($0, haptic: $1) }', shell)
        self.assertIn('relay.picture?.attach(to: configuration)', shell)
        self.assertIn('controller.removeScriptMessageHandler(forName: L19GamePicture.channel)', shell)
        # added before the guard loads the page
        configuration = shell.index('relay.picture?.attach(to: configuration)')
        self.assertLess(shell.index('L19WebBox.configuration(relay: context.coordinator'), shell.index('L19GameGuard.install(on: web'))
        self.assertGreater(configuration, shell.index('static func configuration(relay:'))

    def test_play_session_keeps_its_real_plays(self):
        picture = code(PICTURE)
        game = picture[picture.index('static func game(for pageID: String)'):picture.index('static func script(game:')]
        self.assertNotIn('play-session', game)
        self.assertIn('case "orienteering", "orient-world": return "world"', game)

    def test_messages_are_checked_before_use(self):
        picture = code(PICTURE)
        self.assertIn('message.frameInfo.isMainFrame', picture)
        self.assertIn('injectionTime: .atDocumentEnd, forMainFrameOnly: true', picture)
        self.assertIn('static let maxDataURLLength = 12 * 1024 * 1024', picture)
        self.assertIn('var LIMIT = 12 * 1024 * 1024;', page_script())
        self.assertIn('L19GamePicture.snapshotRect(area, viewport: viewport, bounds: web.bounds.size)', picture)
        # UIKit-only code is fenced for the macOS build of the package
        self.assertRegex(picture, r'#if os\(iOS\)\nimport Photos\nimport UIKit\n#endif')

    def test_a_continued_game_keeps_its_attached_relay(self):
        # G3 with G1/G2: the kept web view is wired to its first picture relay, so a continued game must not get a new one.
        shell = code('CheinUI/Sources/L19Games/L19GameShell.swift')
        self.assertIn('if let pictureGame, relay.picture == nil { relay.picture = L19GamePictureRelay(', shell)
        self.assertIn('relay.picture?.report = onPicture', shell)
        self.assertIn('relay.picture?.report = { _, _ in }', code('CheinUI/Sources/L19Games/L19GameKeeper.swift'))

    def test_every_button_in_the_script_is_known_to_the_app(self):
        script = page_script()
        posted = set(re.findall(r"id: '((?:monopoly|mist|world)\.[a-z-]+)'", script))
        posted |= set(re.findall(r"picture\('((?:world)\.[a-z-]+)'", script))
        known = set(re.findall(r'"((?:monopoly|mist|world)\.[a-z-]+)": Spec\(', read(PICTURE)))
        self.assertTrue(posted)
        self.assertEqual(posted, known)

    def test_no_sound_no_private_data_add_only_photos(self):
        picture = code(PICTURE)
        for word in ('AVAudio', 'AudioServices', 'SystemSoundID', 'CLLocation', '.readWrite', 'UIPasteboard'):
            self.assertNotIn(word, picture)
        self.assertIn('requestAuthorization(for: .addOnly)', picture)
        script = page_script()
        for word in ('geolocation', 'localStorage', 'fetch(', 'XMLHttpRequest', 'document.cookie', 'Audio('):
            self.assertNotIn(word, script)

    def test_copy_is_in_chinese_and_english(self):
        picture = read(PICTURE)
        self.assertIn('CheinCopy(zh: "图片生成失败", en: "Picture not created")', picture)
        self.assertIn('CheinCopy(zh: "保存失败", en: "Not saved")', picture)
        self.assertIn('(CheinPhotoSave.saved, .success)', picture)
        self.assertIn('(CheinPhotoSave.denied, .error)', picture)

    def test_photos_purpose_names_game_pictures(self):
        info = plistlib.loads((ROOT / 'Config/Info.plist').read_bytes())
        catalog = json.loads(read('Resources/InfoPlist.xcstrings'))['strings']['NSPhotoLibraryAddUsageDescription']['localizations']
        english = catalog['en']['stringUnit']['value']
        chinese = catalog['zh-Hans']['stringUnit']['value']
        self.assertEqual(info['NSPhotoLibraryAddUsageDescription'], english)
        self.assertIn('a game picture', english)
        self.assertIn('游戏图片', chinese)
        primer = read('App/DesignSystem/CYPermissionPrimer.swift')
        self.assertIn(english, primer)
        self.assertIn(chinese, primer)

    def test_games_never_report_a_share_or_save_that_did_not_happen(self):
        # A local trial's finish page and the Christmas card once said these and did nothing.
        sent = ('已发送给微信好友', '已分享到朋友圈', '已发到频道')
        saved = re.compile(r'已保存到相册|Saved to Photos|savedPhotos|CheinPhotoSave\.saved')
        found = []
        for path in sorted((ROOT / 'CheinUI/Sources/L19Games').glob('*.swift')):
            text = path.read_text(encoding='utf-8')
            if path.name == 'L19GamePicture.swift':
                text = text.replace(page_script(), '')  # the owner's page script keeps its own demo lines
            for word in sent:
                self.assertFalse(word in text, path.name + ': ' + word)
            found += [(path.name, line.strip()) for line in re.sub(r'//[^\n]*', '', text).splitlines() if saved.search(line)]
        # 'saved to Photos' only as the answer to a real save
        self.assertEqual(found, [('L19GamePicture.swift', 'case .saved: return (CheinPhotoSave.saved, .success)')])
        share = code('CheinUI/Sources/L19Games/L19SharePicture.swift')
        flow = share[share.index('func savePicture('):]
        self.assertLess(flow.index('let saved = await L19GamePicture.save(png)'), flow.index('L19GamePicture.note(for: saved)'))
        self.assertIn('self.report(note.copy, haptic: note.haptic)', flow)

    def test_the_web_test_runs_the_shipped_script(self):
        web = read('Tests/GamePictureWeb/game_picture_page.test.js')
        self.assertIn("'CheinUI/Sources/L19Games/L19GamePicture.swift'", web)
        self.assertIn('static let page = #"""', web)


if __name__ == '__main__':
    unittest.main()
