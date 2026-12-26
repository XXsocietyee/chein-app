"""Account pages (ui-1, all-in 10, part 06, 12-26): words, times, the camera for a new avatar, server refusals.

Each test pins one repaired fault or one proven rule of the server contract.
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI" / "Sources" / "L15Account"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def body(text: str, header: str) -> str:
    """The source of one declaration, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if text[index] == "}" and depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class Words(unittest.TestCase):
    def test_a_phone_number_has_one_name(self):
        for path in L15.glob("*.swift"):
            self.assertNotRegex(read(path), r'"[^"\n]*mobile number', path.name)
        self.assertIn('C("请输入 11 位手机号", "Enter an 11-digit phone number")', read(L15 / "ParticipantPhone.swift"))

class WithdrawIsOneWord(unittest.TestCase):
    def test_the_roam_question_and_its_button_say_withdraw(self):
        page = read(L15 / "PrivacyScreen.swift")
        self.assertIn('C("撤回漫游定位授权？", "Withdraw Roam location access?")', page)
        for chinese, english in re.findall(r'C\("([^"]*撤回[^"]*)", "([^"]*)"\)', page):
            self.assertNotRegex(english, r"(?i)revok", chinese)

class GovernanceTimes(unittest.TestCase):
    def test_times_follow_the_language_of_the_app(self):
        view = read(ROOT / "App" / "SettingsPostGovernanceView.swift")
        self.assertNotIn("locale: .current", view)
        self.assertIn("static func time(_ value: SquareGovernanceJSON, locale: Locale)", view)
        self.assertIn("locale: Locale = cheinLiveLocale) -> [PostGovernanceRow]", view)
        self.assertEqual(view.count("enforcements ?? [], locale: locale)"), 2)

    def test_each_language_of_the_settings_page_has_its_own_times(self):
        live = read(ROOT / "App" / "CheinDataL15SettingsLive.swift")
        records = body(live, "private func records(_ snapshot: SquareGovernanceSnapshot")
        self.assertIn("rows(snapshot.enforcements, locale: Self.zhLocale)", records)
        self.assertIn("rows(snapshot.enforcements, locale: Self.enLocale)", records)
        self.assertIn("metaZh: meta(row, Self.zhLocale), metaEn: meta(englishRow, Self.enLocale)", records)

class AvatarFromTheCamera(unittest.TestCase):
    live = read(ROOT / "App" / "CheinDataL15AccountProfileLive.swift")
    page = read(L15 / "ProfileEditScreen.swift")

    def test_the_menu_offers_the_camera_only_where_there_is_one(self):
        sheet = body(self.page, "private func avatarSheet()")
        self.assertIn("if !waiting, data.avatarCameraOffered {", sheet)
        self.assertLess(sheet.index("livePick(.avatar, camera: true)"), sheet.index("livePick(.avatar) }"))
        self.assertIn("isSourceTypeAvailable(.camera)", body(self.live, "var avatarCameraOffered: Bool"))

    def test_the_camera_is_asked_for_as_elsewhere(self):
        take = body(self.live, "func takeAvatarPhoto() async")
        self.assertLess(take.index("CheinSystemPopupGate.closed()"), take.index("guard let session"))
        self.assertLess(take.index("CYPermissionSystemPrompt.precede(.camera)"), take.index("requestAccess(for: .video)"))
        self.assertLess(take.index("requestAccess(for: .video)"), take.index("camera.take("))
        self.assertIn("return .cameraOff", take)
        self.assertIn("your profile", read(ROOT / "Config" / "Base.xcconfig"))
        self.assertIn("个人资料", read(ROOT / "Resources" / "InfoPlist.xcstrings"))

    def test_a_taken_picture_goes_the_way_of_a_chosen_one(self):
        for name in ("func pickPhoto(kind: L15AMediaKind)", "func takeAvatarPhoto() async"):
            self.assertIn("return await pick(", body(self.live, name))
        camera = body(self.live, "private final class L15AAvatarCamera")
        self.assertIn("RetainedImageSanitizer.sanitize(bytes)", camera)
        self.assertIn(".onDisappear { [weak self] in self?.finish(nil) }", camera)
        self.assertEqual(camera.count(".resume("), 1)

    def test_a_camera_that_is_off_leads_to_the_settings(self):
        self.assertIn("case .cameraOff:", body(self.page, "private func livePick("))
        self.assertIn("openSettingsURLString", body(self.page, "private func openSettings()"))

class DeletionRefusals(unittest.TestCase):
    page = read(L15 / "DeregisterScreen.swift")

    def test_the_english_page_names_the_reason_of_a_refusal(self):
        words = body(self.page, "enum DeregisterRefusal")
        # The fixed sentences of ApiAccountDeregistrationController, AccountDeregistrationServiceImpl.cancel and the consent.
        for sentence in ("验证码输入有误", "请先同意账号注销须知", "协议版本不受支持，请更新后重新阅读",
                         "该确认方式不适用于当前账号，请重新进入注销页", "账号不存在",
                         "当前没有可撤销的注销申请", "注销申请状态已变化，请刷新后重试"):
            self.assertRegex(words, '"' + sentence + '": "[A-Z][^"\u3400-\u9fff]+"')
        self.assertEqual(self.page.count("L15ALive.serverCopy(message,"),
                         self.page.count("DeregisterRefusal.copy(message) ?? L15ALive.serverCopy(message,"))

    def test_a_blocked_check_of_a_closed_account_has_its_english(self):
        self.assertRegex(body(self.page, "enum DeregisterReason"), '"账号不存在或已注销": "[A-Z]')

class DeletionCodeNotSent(unittest.TestCase):
    def test_a_code_that_was_not_sent_is_not_an_action_without_an_answer(self):
        send = body(read(ROOT / "App" / "CheinDataL15SettingsLive.swift"), "func deregisterSendCode() async")
        self.assertIn('coordinator.state.error == "compliance.failed" ? nil : coordinator.state.error', send)
        self.assertIn('text(reason ?? "fixr3.deregister.smsFailed")', send)

class DevicesReadTooOften(unittest.TestCase):
    def test_a_first_list_refused_for_its_rate_says_so(self):
        page = read(L15 / "SignedInDevicesScreen.swift")
        self.assertIn("if devices.isEmpty { phase = .limited } else { setLine(Self.rateLine, error: false) }", page)
        self.assertIn('L15SettingsPlainStatus(title: Self.rateLine, actionTitle: C("重试", "Retry"))', page)

class PhotoReviewReason(unittest.TestCase):
    def test_the_automatic_refusal_has_its_english(self):
        page = read(L15 / "PrivacyScreen.swift")
        self.assertIn('["媒体未通过内容安全检测": "It didn\'t pass the content safety check"]', page)
        self.assertIn("C($0, Self.reasonEnglish[$0] ?? $0)", page)

class PictureOfAnotherAccount(unittest.TestCase):
    """`ApiUmsMemberController.updateUserInfo`: own uploads and the stored value pass, another account's picture is 403."""

    core = read(ROOT / "Core" / "ProfileEditContracts.swift")

    def test_an_unchanged_avatar_goes_back_as_it_was_read(self):
        self.assertIn("avatar = draft.avatarReplacement?.reference ?? snapshot.avatar", self.core)
        self.assertIn("avatar = try preserved(.avatar)", self.core)
        self.assertIn("removesCasePictures ? \"\" : (casePictureSubset?.wireValue ?? snapshot.casePics)", self.core)

    def test_the_refusal_keeps_its_reason_and_signs_nobody_out(self):
        self.assertIn("isUnauthorized: Bool { httpStatus == 401 || code == 401 }", read(ROOT / "Core" / "ParticipantService.swift"))
        live = read(ROOT / "App" / "CheinDataL15AccountProfileLive.swift")
        for name in ("private func sendProfile(", "private func saveWithPhotos("):
            self.assertRegex(body(live, name), r'case "profile\.edit\.rejected":\s*return \.rejected\(message: remote\)')
        copy = body(read(L15 / "L15AccountProfileData.swift"), "static func copy(_ result: L15AWriteResult)")
        self.assertIn('serverCopy(message, or: C("没有通过，请检查后重试", "Not accepted. Check and try again"))', copy)

if __name__ == "__main__":
    unittest.main()
