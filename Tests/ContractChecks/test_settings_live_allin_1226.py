"""The settings and privacy pages with live data (ui-1 all-in 11, 12-26): each test pins one repaired fault."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI/Sources/L15Account"


def read(path):
    return path.read_text(encoding="utf-8")


def func_body(text, header):
    """The source of one function, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if text[index] == "}" and depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class PrivacyPage(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "PrivacyScreen.swift")
        self.live = read(ROOT / "App/CheinDataL15SettingsLive.swift")

    def test_a_media_list_that_did_not_load_never_says_a_save_failed(self):
        self.assertNotIn("privacyMedia(", func_body(self.page, "fileprivate func loadLive() async"))
        media = func_body(self.page, "fileprivate func loadLiveMedia(")
        self.assertRegex(media, r"case \.failed:\s*liveMedia = \[\]\s*liveCursor = nil\s*liveMediaState = \.failed")
        self.assertNotIn("phase =", media)
        self.assertIn('case .failed: return "media-error"', func_body(self.page, "fileprivate var mediaPhase: String"))
        retry = self.page[self.page.index('} else if mediaPhase == "media-error" {'):]
        self.assertLess(retry.index("reloadLiveMedia()"), retry.index('afterSettle("media")'))

    def test_no_media_list_where_the_account_has_no_reader(self):
        self.assertIn("var showsMedia: Bool { L15SettingsSource.data?.privacyMediaOffered ?? true }", self.page)
        self.assertIn("return reader.isSignedIn && reader.isAvailable", func_body(self.live, "var privacyMediaOffered: Bool"))

    def test_a_nearby_value_that_was_read_can_be_turned_off_and_an_unread_one_has_no_row(self):
        load = func_body(self.page, "fileprivate func loadLive() async")
        self.assertNotIn("nearbyReadFailed", load)
        off = func_body(self.page, "private func turnNearbyOff()")
        self.assertLess(off.index("await data.privacyDisableNearby()"), off.index("guard done else {"))
        self.assertLess(off.index('phase = "presence-error"'), off.index("hub.nearby = false"))
        self.assertIn('if phase == "presence-error", L15SettingsSource.data != nil {', self.page)

    def test_nothing_here_turns_sharing_on(self):
        self.assertIn("guard !on else { return false }", func_body(self.page, "fileprivate var nearbySave"))
        self.assertNotIn("setRoamPresenceVisibility", self.live)
        self.assertNotIn("可在附近的人里开启位置分享", self.page)

    def test_the_check_answers_only_for_the_row_the_server_sent(self):
        body = func_body(self.page, "fileprivate func checkLiveStatus(")
        self.assertIn("guard let fresh else {", body)
        self.assertNotIn("MediaItem(live: current)", body)

    def test_the_agreement_step_does_not_cancel_its_own_read(self):
        step = self.page[self.page.index('guard phase == "submitting" else { return }'):self.page.index("// proto privacy bind")]
        self.assertIn("Task { @MainActor in await loadLive() }", step)

    def test_withdrawn_is_said_only_after_a_withdrawal_here(self):
        self.assertIn("private var roamNeverAgreed: Bool { livePrivacy?.roam == .withdrawn }", self.page)
        line = func_body(self.page, "private var roamLine: CheinCopy?")
        self.assertRegex(line, r'if hub\.roamWithdrawn, !roamNeverAgreed \{\s*return C\("已撤回，本机不再采集漫游位置"')
        self.assertIn("guard livePrivacy?.roamCollecting == true else { return nil }", line)
        self.assertIn("ledger.activePurposes.contains(.roam)", func_body(self.live, "func privacySettings() async"))

    def test_an_unread_switch_shows_no_position(self):
        self.assertEqual(self.page.count("reading: livePrivacyUnread, locked: saving"), 2)
        row = read(L15 / "AccountSupport.swift")
        row = row[row.index("struct AccountToggleRow"):row.index("struct AccountShareSheet")]
        self.assertRegex(row, r"if reading \{\s*AccountSpinner\([^\n]*\n\s*\} else \{\s*CheinSwitch\(")
        self.assertIn("guard next != isOn, !reading, !locked, !saving else { return }", row)

    def test_an_older_read_never_puts_an_old_value_back(self):
        load = func_body(self.page, "fileprivate func loadLive() async")
        self.assertLess(load.index("guard before == writes"), load.index("hub.homeCity ="))
        for save in ("func saveHomeCity(", "func saveNearbyOff("):
            self.assertIn("writes += 1", func_body(self.page, save))
        model = func_body(read(L15 / "PrivacyYourData.swift"), "func load(state: String) async")
        self.assertLess(model.index("if !saving, before == changes {"), model.index("usage = u"))
        usage = func_body(read(ROOT / "App/CheinDataPrivacyYourDataLive.swift"), "func privacyUsage() async")
        self.assertLess(usage.index("guard gate.memberChoice(account) == before else {"), usage.index("gate.recordServer("))

    def test_a_lost_answer_does_not_block_the_next_withdrawal(self):
        settle = func_body(self.live, "private func settleLocationWrite(")
        self.assertEqual(re.findall(r"event: \.(\w+)", settle), ["revoke", "agree"])
        for name, subject, write in (("func privacySetHomeCity(", ".homeCityLocation", "recordHomeCityLocationRevoke()"),
                                     ("func privacyWithdrawRoam(", ".roamLocation", "revokeRoam(")):
            body = func_body(self.live, name)
            self.assertLess(body.index(f"await settleLocationWrite({subject})"), body.index(write))


class LoginPasswordPage(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "LoginPassword.swift")

    def test_code_sent_is_said_only_after_a_confirmed_send(self):
        body = func_body(self.page, "public var body: some View")
        self.assertLess(body.index("guard was, !now, codeSent, codeError == nil else { return }"),
                        body.index("hub.say(LoginPasswordCopy.codeSent)"))

    def test_a_send_error_stands_under_the_code_field(self):
        model = read(ROOT / "App/LoginPasswordPage.swift")
        for issue in ("network", "refused"):
            self.assertIn(f"case .{issue}? where sentCodeLast:", func_body(model, "var codeError: CheinCopy?"))
            self.assertIn(f"case .{issue}? where !sentCodeLast:", func_body(model, "var passwordError: CheinCopy?"))

    def test_nothing_is_pinned_over_the_field_at_the_largest_text(self):
        body = func_body(self.page, "public var body: some View")
        self.assertRegex(body, r"if typeSize\.isAccessibilitySize \{\s*page\s*\} else \{\s*page\.cheinFormDock \{ dock \}")
        page = func_body(self.page, "private var page: some View")
        self.assertRegex(page, r"if typeSize\.isAccessibilitySize \{\s*VStack\(spacing: CheinFormMetrics\.buttonGap\) \{ dock \}")


class SignInFromAnAccountPage(unittest.TestCase):
    def test_login_opens_on_the_app_shell(self):
        support = read(L15 / "AccountSupport.swift")
        go = func_body(support, "func go(_ pageID: String")
        self.assertLess(go.index('frameOpen(CheinLink.to("login"))'), go.index("stack.append("))
        self.assertIn("hub.frameOpen = frameOpen.map", support)


class SettingsPage(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "SettingsScreen.swift")

    def test_each_appeal_keeps_its_own_text(self):
        self.assertNotIn("@State private var reason ", self.page)
        form = func_body(self.page, "private func appealForm(")
        self.assertIn('get: { reasons[id] ?? "" }', form)
        self.assertIn(".disabled(appealing != nil)", form)

    def test_a_guest_gets_no_account_switch_that_can_only_fail(self):
        sheet = self.page[self.page.index("private struct PrivacyLocationSheet"):]
        self.assertIn("L15SettingsSource.data?.isSignedIn ?? true", sheet)
        shown = sheet[sheet.index("if managesAccount {"):]
        self.assertLess(shown.index("closePresence()"), shown.index("withdrawRoam()"))

    def test_marketing_row_only_where_its_reader_exists(self):
        self.assertRegex(self.page, r'settingsHelpAvailable\("marketing"\) \?\? true \{\s*AccountRow\(title: C\("营销消息与优惠券"')
        self.assertIn("selectedMerchantMarketingConsentApproval(context) != nil", read(ROOT / "App/CheinDataL15SettingsLive.swift"))


class MarketingPage(unittest.TestCase):
    def test_a_failed_change_reads_the_list_again(self):
        write = func_body(read(L15 / "MarketingScreen.swift"), "fileprivate func write(")
        failed = write[write.index("case .failed:"):]
        self.assertLess(failed.index("await data.settingsMarketing()"), failed.index("writing = nil"))
        self.assertLess(failed.index("== on {"), failed.index('phase = "failed"'))

    def test_read_only_while_the_server_cannot_confirm_a_change(self):
        page = read(L15 / "MarketingScreen.swift")
        self.assertIn("var readOnly: Bool { L15SettingsSource.data?.settingsMarketingWritable == false }", page)
        row = func_body(page, "@ViewBuilder private func toggle(")
        self.assertLess(row.index("AccountRow(title: title"), row.index("} else {"))
        self.assertIn("data.settingsMarketingWritable, writing == nil", func_body(page, "fileprivate func write("))
        live = read(ROOT / "App/CheinDataL15SettingsLive.swift")
        self.assertIn("ShezhiMarketingIndexPageModel.routeIsLive(ShezhiMarketingIndexPageModel.resultPath)",
                      func_body(live, "var settingsMarketingWritable: Bool"))
        # Why: the write asks the result route before it sends anything.
        service = read(ROOT / "Core/AccountComplianceService.swift").split("public func setMarketing(", 1)[1]
        self.assertLess(service.index("let prior=try await client.result("), service.index("try await client.write("))

    def test_a_live_failure_never_blames_the_network(self):
        page = read(L15 / "MarketingScreen.swift")
        blamed = page.index('C("营销同意状态未更新：网络超时')
        self.assertIn("L15SettingsSource.data == nil", page[blamed - 80:blamed])

    def test_saved_needs_the_new_value_in_the_servers_list(self):
        body = func_body(read(ROOT / "App/CheinDataL15SettingsLive.swift"), "func settingsSetMarketing(")
        self.assertLess(body.index("saved.value(channel) == on"), body.index("return .saved("))


class AboutAndLegalPages(unittest.TestCase):
    def test_contact_does_not_wait_for_the_filing_number(self):
        about = read(L15 / "AboutScreen.swift")
        self.assertLess(about.index("live = data.settingsAboutNow()"), about.index("live = await data.settingsAbout()"))

    def test_live_legal_page_starts_loading(self):
        self.assertIn('case nil: return L15SettingsSource.data == nil ? state : "loading"', read(L15 / "LegalScreen.swift"))


class DeregisterPage(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "DeregisterScreen.swift")
        self.live = read(ROOT / "App/CheinDataL15SettingsLive.swift")

    def test_reading_the_notice_keeps_the_form(self):
        self.assertIn("L15SettingsSource.data?.deregisterResumed() == true { return }", self.page)
        resumed = func_body(self.live, "func deregisterResumed() -> Bool")
        self.assertLess(resumed.index("coordinator.state.step == .verify"), resumed.index("deregisterPageOpen = true"))

    def test_a_refused_try_drops_its_code(self):
        self.assertRegex(self.page, r"formNote = hub\.text\((?:DeregisterRefusal\.copy\(message\) \?\? )?L15ALive\.serverCopy\(message, or: [^\n]*\)\)\s*dropCode\(\)")

    def test_a_lost_answer_is_looked_up(self):
        submit = func_body(self.live, "func deregisterSubmit(code: String)")
        self.assertEqual(submit.count("== .unknown { return await deregisterLookup() }"), 2)
        lookup = func_body(self.live, "private func deregisterLookup()")
        self.assertRegex(lookup, r"case \.form, \.formViaWeChat: return \.failed\(")

    def test_the_execution_time_is_no_raw_server_text(self):
        self.assertIn("executeAfter: Self.executeAfterText(raw)", self.live)
        self.assertIn('TimeZone(identifier: "Asia/Shanghai")', func_body(self.live, "static func executeAfterText("))


class DeregisterLargestText(unittest.TestCase):
    def test_the_bar_ends_the_page_instead_of_covering_the_code(self):
        page = read(L15 / "DeregisterScreen.swift")
        self.assertIn("if showsConfirm && typeSize.isAccessibilitySize { confirmBar }", page)
        self.assertRegex(page, r"if showsConfirm && !typeSize\.isAccessibilitySize \{\s*confirmBar\s*\.cheinBottomFade")


class ConsentRecordPage(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "ConsentRecordScreen.swift")

    def test_a_guest_is_asked_to_sign_in(self):
        load = func_body(self.page, "private func load(force: Bool = false) async")
        self.assertLess(load.index('phase = "signed-out"'), load.index("consentRecords(before: nil)"))
        self.assertNotIn('if phase == "signed-out" { return }', load)

    def test_earlier_records_that_failed_offer_a_retry(self):
        self.assertIn("moreFailed = true", func_body(self.page, "private func loadMore()"))
        footer = func_body(self.page, "private var footer: some View")
        self.assertLess(footer.index("if moreFailed, next != nil {"), footer.index("正在加载更早的记录"))


class SignedInDevicesPage(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "SignedInDevicesScreen.swift")

    def test_signed_out_drops_the_rows(self):
        self.assertIn("devices = []", func_body(self.page, "private func forget()"))
        self.assertEqual(self.page.count("phase = .signedOut"), 2)  # forget() and the sample state

    def test_sign_out_failed_only_while_the_device_is_still_listed(self):
        body = func_body(self.page, "private func handle(")
        failed = body[body.index("case .failed:"):]
        self.assertLess(failed.index("await data.devicesList()"), failed.index('C("退出失败"'))


class DataCopyPage(unittest.TestCase):
    def test_a_copy_of_another_session_does_not_bring_the_download_back(self):
        body = func_body(read(L15 / "MyDataCopyScreen.swift"), "private func download(")
        self.assertLess(body.index("== .otherSession { return }"), body.index("dataCopyGate()"))

    def test_the_row_asks_the_gate_of_the_page(self):
        body = func_body(read(ROOT / "App/CheinDataPrivacyYourDataLive.swift"), "func privacyDataCopyOffered()")
        self.assertRegex(body, r"case \.ready, \.failed: return true\s*case \.signedOut, \.unavailable: return false")


class SupportRequestsPage(unittest.TestCase):
    def test_back_from_a_request_keeps_the_older_pages(self):
        page = read(L15 / "SupportRequestsScreen.swift")
        self.assertIn(".task { await load(reset: false) }", page)
        self.assertIn("rows = keepsOlder ? SupportRequestsRules.merge(page.items, rows) : page.items", page)

    def test_signed_out_drops_the_rows(self):
        page = read(L15 / "SupportRequestsScreen.swift")
        self.assertIn("guard data.isSignedIn else { rows = []; next = nil; phase = .signedOut; return }", page)


class ChatRecordTimes(unittest.TestCase):
    def test_no_raw_time_in_the_ai_records(self):
        live = read(ROOT / "App/CheinDataL15ChatsLive.swift")
        self.assertIn("time: Self.time(record.sourceTime)", live)
        self.assertNotIn("time: record.sourceTime)", live)


class PrivacyLargestText(unittest.TestCase):
    def test_the_roam_row_stacks_like_the_rows_above_it(self):
        row = func_body(read(L15 / "PrivacyScreen.swift"), "private var roamRow: some View")
        self.assertIn("AccountRowLayout.line(typeSize, spacing: AccountMetrics.tight).callAsFunction {", row)


if __name__ == "__main__":
    unittest.main()
