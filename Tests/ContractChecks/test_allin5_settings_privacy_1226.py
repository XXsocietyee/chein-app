"""Settings, privacy, copy of my data, devices, consent record and account deletion against the approved HTML (ui-1 all-in 5,
12-26). Each test pins one repaired difference or fault."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI/Sources/L15Account"


def read(name):
    return (L15 / name).read_text(encoding="utf-8")


def func_body(text, header):
    """The source of one function, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if text[index] == "}" and depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class PrivacyFailedChanges(unittest.TestCase):
    def setUp(self):
        self.page = read("PrivacyScreen.swift")

    def test_each_failed_change_says_which_one(self):
        self.assertIn('phase = "home-city-error"', func_body(self.page, "fileprivate func saveHomeCity("))
        self.assertIn('phase = "presence-error"', func_body(self.page, "fileprivate func saveNearbyOff()"))
        self.assertIn('phase = "roam-error"', func_body(self.page, "private func withdrawRoam("))
        self.assertNotIn('phase = "error"', self.page)

    def test_retry_sends_the_change_again(self):
        banner = self.page[self.page.index("if let locationError {"):self.page.index("// proto privacy `.group-foot`")]
        self.assertLess(banner.index("withdrawRoam(data)"), banner.index('afterSettle("loc")'))
        self.assertLess(banner.index("retryHomeCity()"), banner.index('afterSettle("loc")'))
        retry = func_body(self.page, "private func retryHomeCity()")
        self.assertIn("await saveHomeCity(wanted)", retry)
        self.assertLess(retry.index("guard done else {"), retry.index("hub.say("))


class PrivacyLook(unittest.TestCase):
    def setUp(self):
        self.page = read("PrivacyScreen.swift")

    def test_messages_on_the_page_are_neutral_and_stand_under_their_card(self):
        for text in (self.page, read("PrivacyYourData.swift")):
            self.assertEqual(re.findall(r"AccountBanner\(\s*tone: \.failure", text), [])

    def test_the_media_card_has_a_look_while_it_loads_and_never_waits_for_ever(self):
        self.assertIn('case .loading: return "media-loading"', self.page)
        self.assertIn('} else if mediaPhase == "media-loading" {', self.page)
        load = func_body(self.page, "fileprivate func loadLive() async")
        self.assertIn("if liveMediaState == .loading { await loadLiveMedia(data) }", load)

    def test_every_status_has_one_neutral_look(self):
        row = func_body(self.page, "private func mediaRow(")
        self.assertIn(".background(CheinPaper.fill, in: Capsule())", row)
        self.assertNotIn("statusColor", self.page)

    def test_the_small_buttons_keep_a_44_pt_target(self):
        small = func_body(self.page, "private func small(")
        self.assertLess(small.index("minHeight: PrivacyMetrics.smallButton"), small.index("minHeight: CheinHit.minimum"))

    def test_the_agreement_bar_is_pinned_with_agree_above_decline(self):
        bar = func_body(self.page, "private var consentBar: some View")
        self.assertLess(bar.index("agreementRow"), bar.index('C("同意并继续"'))
        self.assertLess(bar.index('C("同意并继续"'), bar.index('C("暂不同意？"'))
        body = self.page[self.page.index("    var body: some View {\n        AccountScreen"):]
        self.assertIn(".safeAreaInset(edge: .bottom", body)
        self.assertIn("if typeSize.isAccessibilitySize { consentBar }", body)


class Devices(unittest.TestCase):
    def setUp(self):
        self.page = read("SignedInDevicesScreen.swift")

    def test_states_without_a_list_use_the_plain_block(self):
        self.assertEqual(self.page.count("L15SettingsPlainStatus("), 3)
        self.assertEqual(read("MyDataCopyScreen.swift").count("L15SettingsPlainStatus("), 3)
        plain = read("L15SettingsPlainStatus.swift")
        self.assertIn("static let height: CGFloat = 420", plain)
        self.assertNotIn("Image(", plain)

    def test_the_drawn_phone_and_the_icons_are_white(self):
        self.assertIn("strokeBorder(CheinPaper.ink, lineWidth: SignedInDevicesMetrics.phoneBorder)", self.page)
        self.assertIn(".foregroundStyle(CheinPaper.ink)", func_body(self.page, "private func icon("))

    def test_the_loading_blocks_stand_where_the_page_comes(self):
        loading = func_body(self.page, "private var loadingView: some View")
        self.assertIn("SignedInDevicesMetrics.headerSide", loading)
        self.assertIn("SignedInDevicesMetrics.loadingList", loading)


class DataCopy(unittest.TestCase):
    def setUp(self):
        self.page = read("MyDataCopyScreen.swift")

    def test_loading_draws_the_two_blocks(self):
        loading = func_body(self.page, "private var loadingView: some View")
        self.assertIn("MyDataCopyInk.loadingList", loading)
        self.assertNotIn("ProgressView", loading)

    def test_the_action_of_a_message_is_a_button_of_its_own(self):
        line = func_body(self.page, "@ViewBuilder private var lineView: some View")
        self.assertIn(".accessibilityElement(children: .contain)", line)
        self.assertIn("minHeight: CheinHit.minimum", func_body(self.page, "private func lineButton("))


class ConsentRecord(unittest.TestCase):
    def setUp(self):
        self.page = read("ConsentRecordScreen.swift")

    def test_the_sheet_carries_the_title_of_the_document(self):
        self.assertIn(".cheinSheetBar(original.title, close: dismiss)", self.page)

    def test_error_and_signed_out_say_the_line_of_the_page(self):
        self.assertIn('detail: C("网络异常，请稍后重试"', self.page)
        self.assertIn('detail: C("登录城瘾，同步你的票夹、俱乐部和城市印记"', self.page)


class Settings(unittest.TestCase):
    def setUp(self):
        self.page = read("SettingsScreen.swift")

    def test_the_account_row_has_the_sizes_of_the_page(self):
        header = func_body(self.page, "struct SettingsMeHeader: View")
        self.assertIn(".frame(width: 56, height: 56)", header)
        self.assertIn(".font(.chein(.body, weight: .medium))", header)

    def test_sign_out_stands_in_the_middle(self):
        row = func_body(self.page, "private var signOutRow: some View")
        self.assertIn(".frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)", row)
        self.assertNotIn("alignment: .leading", row)

    def test_the_appeal_form_opens_from_its_button(self):
        record = func_body(self.page, "private func record(_ row: GovRecord)")
        self.assertLess(record.index("appealOpen.contains(row.id)"), record.index("appealForm(row.id)"))
        self.assertIn("appealStart(row)", record)
        form = func_body(self.page, "private func appealForm(")
        self.assertIn("closeForm(id)", form)
        self.assertIn("/500", form)
        self.assertIn("appealMissing.contains(id)", form)

    def test_a_failed_change_in_the_sheet_has_one_way_to_send_it_again(self):
        sheet = self.page[self.page.index("private struct PrivacyLocationSheet"):self.page.index("struct SettingsMeHeader")]
        self.assertNotIn("AccountBanner(", sheet)
        self.assertEqual(sheet.count("hint(C("), 2)


class Deregister(unittest.TestCase):
    def setUp(self):
        self.page = read("DeregisterScreen.swift")

    def test_a_reason_of_the_server_shows_no_arrow_that_leads_nowhere(self):
        live = self.page[self.page.index("ForEach(liveBlockers.indices"):self.page.index("} else if L15SettingsSource.data == nil {")]
        self.assertIn("action: nil)", live)
        self.assertNotIn("rechecking", live)
        line = func_body(self.page, "private func blockedLine(")
        self.assertRegex(line, r'if opens \{\s*Image\(systemName: "chevron\.right"\)')

    def test_live_counts_no_day_of_the_cooling_off_period(self):
        self.assertIn("if !ended && L15SettingsSource.data == nil {", self.page)

    def test_messages_on_the_page_are_neutral(self):
        self.assertEqual(re.findall(r"AccountBanner\(\s*tone: \.failure", self.page), [])


class OwnersReview(unittest.TestCase):
    """Comment of the owner on #1499, 12-26."""

    def setUp(self):
        self.page = read("PrivacyScreen.swift")
        self.your_data = read("PrivacyYourData.swift")

    def test_no_nearby_row_that_release_can_only_refuse(self):
        leases = (ROOT / "App/ReviewedPlayerWriteLeases.swift").read_text(encoding="utf-8")
        allowed = func_body(leases, "private static func roamPresenceDisableAllowed(")
        extra = leases[leases.index("static let roamExtraPaths: Set<String> = ["):]
        refused = 'contains("api/roam/session/records")' in allowed and "session/records" not in extra[:extra.index("]")]
        self.assertTrue(refused, "Release admits 关闭 now: the row may show without an answer to the read")
        self.assertIn("L15NotInV1.nearbySharing && (L15SettingsSource.data == nil || livePrivacy?.nearby != nil)", self.page)
        sheet = read("SettingsScreen.swift")
        sheet = sheet[sheet.index("private struct PrivacyLocationSheet"):]
        self.assertLess(sheet.index("if nearbyOffered {"), sheet.index("closePresence()"))
        self.assertIn("nearbyOffered = L15NotInV1.nearbySharing && settings.nearby != nil", sheet)

    def test_the_photo_section(self):
        self.assertIn('C("我的照片审核", "Photo review")', self.page)
        self.assertNotIn("我的待审媒体", self.page)
        row = func_body(self.page, "private func mediaRow(")
        self.assertRegex(row, r'if item\.tone == \.warning \{\s*small\(C\("查询状态"')
        self.assertIn("if item.tone == .failure, let reason = item.reason {", row)

    def test_every_switch_of_the_page_has_a_name_and_a_state(self):
        self.assertEqual(self.page.count(".l15SpokenSwitch("), self.page.count("AccountToggleRow(title:"))
        self.assertEqual(self.your_data.count(".l15SpokenSwitch("), 1)
        spoken = read("L15SettingsSpokenSwitch.swift")
        self.assertIn("Text(title.text(lang))", spoken)
        self.assertIn("L15SpokenSwitch.on : L15SpokenSwitch.off", spoken)

    def test_the_symbol_of_usage_data_is_drawn_into_a_fixed_box(self):
        row = func_body(self.your_data, "private var usageRow: some View")
        self.assertLess(row.index(".resizable()"), row.index("PrivacyYourDataStyle.symbol, height: PrivacyYourDataStyle.symbol"))


class OwnPhotoPreviews(unittest.TestCase):
    """Owner decision 12-26: small previews of the person's own photos, inside narrow limits."""

    def setUp(self):
        self.leases = (ROOT / "App/ReleasePlayerReadLeases.swift").read_text(encoding="utf-8")
        self.selection = (ROOT / "App/OwnMediaImagePreviewSourceSelection.swift").read_text(encoding="utf-8")
        self.session = (ROOT / "App/AppSession+OwnMediaPreviews.swift").read_text(encoding="utf-8")
        self.live = (ROOT / "App/CheinDataL15SettingsLive.swift").read_text(encoding="utf-8")

    def test_only_a_listed_photo_of_this_account_gets_an_approval(self):
        issue = func_body(self.leases, "func ownMediaImagePreview(")
        for rule in ("ownAccount(context)", "asset.mediaType == .image", "listed.key == key(context)", "listed.seen[asset.id]"):
            self.assertIn(rule, issue)
        self.assertIn("static let ownMediaPreviewLife: TimeInterval = 300", self.leases)
        self.assertIn("productionGatesEnabled == true", func_body(self.selection, "func issueOwnMediaImagePreview("))

    def test_status_and_retry_stay_closed(self):
        self.assertIn("allowsStatus: false", func_body(self.leases, "func ownMediaList("))
        self.assertNotIn("allowsStatus: true", self.leases)

    def test_the_hosts_are_the_existing_list(self):
        issue = func_body(self.leases, "func ownMediaImagePreview(")
        self.assertIn('forInfoDictionaryKey: "CYStampImageOrigins"', issue)
        self.assertNotIn("https://", issue)

    def test_sign_out_and_account_change_drop_everything(self):
        self.assertIn("mediaWatch = session.$account", self.live)
        drop = func_body(self.live, "private func dropMediaPictures()")
        self.assertIn("dropOwnMediaImagePreviews()", drop)
        self.assertIn("L15SettingsMediaPicture.dropped", drop)
        self.assertIn("revokeAll()", func_body(self.selection, "func dropOwnMediaImagePreviews()"))

    def test_nothing_is_stored_or_logged(self):
        view = read("PrivacyMediaPicture.swift")
        for text in (func_body(self.session, "func ownMediaThumbnail("), self.selection, view):
            for word in ("write(", "FileManager", "UserDefaults", "URLCache", "print(", "Logger", "os_log"):
                self.assertNotIn(word, text)

    def test_a_row_asks_when_it_is_on_screen_and_says_nothing_when_it_fails(self):
        view = read("PrivacyMediaPicture.swift")
        self.assertIn(".task(id: id) { await follow() }", view)
        self.assertIn("sleep(until: next.until)", view)
        self.assertNotIn("hub.say", view)
        page = read("PrivacyScreen.swift")
        self.assertLess(page.index("LazyVStack(spacing: 0) {"), page.index("ForEach(media) { item in"))


if __name__ == "__main__":
    unittest.main()
