#!/usr/bin/env python3
"""st-account-delete: source checks for the apply gate and the Apple nonce on the delete page.

The exact field sets are unit-tested in Tests/CoreTests/AccountDeleteProofTests.swift (AccountDeleteApplyForm).
These checks make sure the composition gate uses that rule, keeps its old checks, and that no nonce,
token or code reaches a log.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(relative):
    return (ROOT / relative).read_text()


class AccountDeleteProofSets(unittest.TestCase):
    def test_form_gate_uses_the_exact_sets_and_rebuilds_the_body(self):
        glue = read("App/AccountComplianceContractGlue.swift")
        self.assertIn("AccountDeleteApplyForm.accepts(fields)", glue)
        self.assertIn("contract.httpBody == body", glue)
        self.assertIn("fields[parts[0]] == nil", glue, "duplicate keys stay refused")
        self.assertIn('fields["identityToken"] != nil || body.count <= 1024', glue,
                      "only an Apple proof may exceed the old 1 KiB form")

    def test_multipart_path_is_unchanged_sms_only(self):
        glue = read("App/AccountComplianceContractGlue.swift")
        self.assertIn('for key in ["smscode", "requestId"]', glue)
        self.assertIn("(try? AuthChannelInput.code(code)) == code", glue)

    def test_rule_lists_exactly_the_allowed_sets(self):
        core = read("Core/AccountComplianceContracts.swift")
        body = core[core.index("public enum AccountDeleteApplyForm"):core.index("public enum AccountDeleteAppleNonce")]
        sets = re.findall(r"case (\[[^\]]*\](?:, \[[^\]]*\])*): proof", body)
        self.assertEqual(sets, [
            '["smscode"]',
            '["wxcode"]',
            '["identityToken", "rawNonce"], ["identityToken", "rawNonce", "authorizationCode"]',
        ])
        self.assertIn("default: return false", body)

    def test_delete_page_sets_hashed_nonce_on_a_fresh_apple_request(self):
        live = read("App/CheinDataL15SettingsLive.swift")
        self.assertIn("request.nonce = AccountDeleteAppleNonce.sha256Hex(rawNonce)", live)
        self.assertIn("guard let rawNonce = await appleDeleteNonce()", live)
        self.assertIn("rawNonce: rawNonce, intent: intent", live)

    def test_no_secret_is_logged(self):
        for path in ["App/CheinDataL15SettingsLive.swift", "App/AccountComplianceViews.swift",
                     "App/AccountComplianceContractGlue.swift"]:
            for line in read(path).splitlines():
                if re.search(r"\b(print|NSLog|os_log|debugPrint)\(|Logger\(|\.(debug|info|error|notice)\(", line):
                    self.assertNotRegex(line, r"(?i)nonce|identityToken|authorizationCode|smscode|wxcode|credential",
                                        f"{path}: {line.strip()}")


if __name__ == "__main__":
    unittest.main()
