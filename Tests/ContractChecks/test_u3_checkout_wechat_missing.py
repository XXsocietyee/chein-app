"""ui-3 checkout look: WeChat not installed is said on the Pay with row and a launch that never left the app is
not started, never the unknown payment that kept the player on 正在确认支付结果. Source guards only (not compiled)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


class WeChatMissingTests(unittest.TestCase):
    def test_adapter_reports_missing_wechat_and_starts_nothing(self):
        adapter = read("Core/WeChatSDKPaymentAdapter.swift")
        self.assertIn("guard isConfigured, driver?.isInstalledAndSupported == true else { return false }", adapter)
        opens = adapter.split("public func payIfWeChatOpens(")[1].split("public func acceptsURL")[0]
        self.assertIn("guard canOpenWeChat else { return nil }", opens)
        self.assertIn("return await pay(registrationID: registrationID, parameters: parameters)", opens)
        # Everything that did reach WeChat keeps its answers, `.unknown` included.
        self.assertIn("finish(.unknown, id: attempt)", adapter)

    def test_bridge_asks_the_installed_wechat(self):
        rows = read("App/RegistrationAppPayRows.swift")
        bridge = rows.split("enum RegistrationAppPayBridge")[1].split("struct RegistrationFreeTicketLink")[0]
        self.assertIn("isAvailable: { canOpen(session.registrationPaymentProvider) }", bridge)
        self.assertNotIn("isAvailable: { session.registrationPaymentProvider?.isConfigured == true }", bridge)
        self.assertIn("if let weChat = provider as? WeChatSDKPaymentAdapter { return weChat.canOpenWeChat }", bridge)
        self.assertIn("return await weChat.payIfWeChatOpens(registrationID: registrationID, parameters: parameters)", bridge)
        self.assertNotIn("else { return .unknown }", bridge)

    def test_not_started_ends_on_the_unavailable_stage(self):
        rows = read("App/RegistrationAppPayRows.swift")
        launch = rows.split("private func launch() async {")[1].split("private func refresh() async {")[0]
        self.assertIn("guard let providerReturn = await context.launch(registrationID, parameters) else {", launch)
        not_started = launch.split("guard let providerReturn = await context.launch(registrationID, parameters) else {")[1].split("}")[0]
        self.assertIn("stage = .weChatUnavailable", not_started)
        self.assertNotIn(".checking", not_started)
        self.assertIn("let launch: @MainActor (Int, [String: String]) async -> TopicSelfPlayProviderReturn?", rows)

    def test_pay_with_row_says_wechat_is_missing(self):
        section = read("App/RegistrationPayMethodSection.swift")
        self.assertIn('copy.t("未安装微信", "WeChat not installed")', section)
        self.assertIn("guard channel == .wechatPay, !weChatOpens else { return base }", section)
        sheet = read("App/RegistrationSheetView.swift")
        self.assertIn("weChatOpens: appPay.map { $0.isAvailable() } ?? true", sheet)
        self.assertIn("@Environment(\\.registrationAppPay) private var appPay", sheet)

    def test_swift_tests_cover_both_paths(self):
        core = read("Tests/CoreTests/WeChatSDKPaymentAdapterTests.swift")
        self.assertIn("func testMissingWeChatIsNotStartedAndSendsNothing()", core)
        self.assertIn("func testInstalledWeChatKeepsProviderAnswersIncludingUnknown()", core)
        app = read("Tests/AppUnitTests/WeChatNativePaymentDriverTests.swift")
        self.assertIn("func testRegistrationBridgeTreatsMissingWeChatAsNotStarted()", app)
        self.assertIn("func testRegistrationBridgeKeepsUnknownOnceWeChatTookTheOrder()", app)


if __name__ == "__main__":
    unittest.main()
