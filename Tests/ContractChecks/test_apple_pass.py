"""The platform pass sold through Apple (owner 2026-12-22, chengyin docs/api/apple-pass.md): source guards."""
import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


class ApplePass(unittest.TestCase):
    def test_only_the_united_states_is_on_the_list(self):
        self.assertIn('public static let sold: Set<String> = ["USA"]', read('Core/ApplePass.swift'))

    def test_the_other_switches_keep_their_value(self):
        self.assertIn('public static let v1NoPurchase = true', read('Core/ReleaseCommerce.swift'))
        self.assertIn('static let passesSoldOnIOS = false', read('App/MPParityKit.swift'))
        # Owner 12-25: the Apple pass is off in 1.0, in the US too, and the desk asks this switch.
        self.assertIn('static let applePassOnSale = false', read('App/MPParityKit.swift'))
        self.assertIn('sells: MPCommerceGate.applePassOnSale,', read('App/AppSession+ApplePass.swift'))
        self.assertIn('static let purchasesEnabled = false', read('App/MPParityKit.swift'))
        self.assertIn('static let passesSoldOnIOS = false', read('CheinUI/Sources/L12Passes/L12PassesData.swift'))

    def test_no_pass_text_promises_a_companion(self):
        """The server's terms: 仅本人可用，不含同行人."""
        for path in sorted((ROOT / 'CheinUI/Sources/L12Passes').glob('*.swift')):
            for zh, en in re.findall(r'zh: "([^"]*)", en: "([^"]*)"', path.read_text()):
                self.assertNotIn('同行', zh, path.name)
                self.assertNotRegex(en.lower(), r'companion|\bguests?\b|teammate', path.name)
        self.assertIn('memberOnly = CheinCopy(zh: "仅本人", en: "You only")', read('CheinUI/Sources/L12Passes/Copy.swift'))

    def test_a_transaction_is_finished_only_after_the_answer(self):
        desk = read('Core/ApplePassDesk.swift')
        self.assertEqual(desk.count('store.finish('), 1)
        self.assertIn('if answer.finishesTransaction { await store.finish(transaction.id) }', desk)
        store = read('App/ApplePassStoreKitStore.swift')
        self.assertEqual(store.count('.finish()'), 2)  # the transaction, and the end of the update stream
        self.assertEqual(store.count('await transaction.finish()'), 1)

    def test_the_two_listeners_keep_their_own_products(self):
        self.assertIn('guard ApplePassProducts.isPass(transaction.productID, offer: offer) else { return }', read('Core/ApplePassDesk.swift'))
        workshop = read('Core/WorkshopStoreKitLauncher.swift')
        self.assertNotIn('ApplePass', workshop)
        self.assertNotIn('.pass.', workshop)
        for call in re.findall(r'for await result in StoreKit\.Transaction\.\w+ \{.*?\n        \}', workshop, re.S):
            self.assertTrue('storeKitProductIDs.contains' in call or 'context: context' in call, call)

    def test_the_test_configuration_has_both_products_and_is_in_no_build(self):
        data = json.loads(read('Config/ApplePassTest.storekit'))
        products = {item['productID']: item for item in data['nonRenewingSubscriptions']}
        agreed = set(re.findall(r'"(com\.chengyinhub\.chengyinApp\.pass\.\w+)"', read('Core/ApplePass.swift')))
        self.assertEqual(set(products), agreed)
        self.assertEqual(len(agreed), 2)
        self.assertEqual({item['type'] for item in products.values()}, {'NonRenewingSubscription'})
        self.assertEqual(data['settings']['_storefront'], 'USA')
        self.assertNotIn('ApplePassTest', read('Questify.xcodeproj/project.pbxproj'))
        for scheme in (ROOT / 'Questify.xcodeproj/xcshareddata/xcschemes').glob('*.xcscheme'):
            self.assertNotIn('ApplePassTest', scheme.read_text())

    def test_new_files_are_in_the_project_once(self):
        project = read('Questify.xcodeproj/project.pbxproj')
        for path in ('Core/ApplePass.swift', 'Core/ApplePassDesk.swift', 'App/ApplePassStoreKitStore.swift',
                     'App/AppSession+ApplePass.swift', 'Tests/AppUnitTests/ApplePassAppTests.swift'):
            self.assertEqual(project.count(f'"path" = "{path}";'), 1, path)
            ref = re.search(r'"(\w+)" = \{\s*"isa" = "PBXFileReference";\s*"lastKnownFileType" = "sourcecode.swift";\s*"path" = "' + re.escape(path), project).group(1)
            build = re.search(r'"(\w+)" = \{\s*"isa" = "PBXBuildFile";\s*"fileRef" = "' + ref + '"', project).group(1)
            self.assertEqual(project.count(ref), 3, path)
            self.assertEqual(project.count(build), 2, path)


if __name__ == '__main__':
    unittest.main()
