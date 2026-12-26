"""allin11 signuplinks (batch 35): the rows the event sign-up pushes itself.

查看我的报名, 账号隐私 (twice) and 查看订单 were view-based NavigationLinks. Their push was not counted as covering
the sheet, so the sheet's onDisappear ran flow.leave(): typed name and phone, ticket, quote (and its countdown) were
cleared, and 返回 opened the flow anew and quoted again. They now push from the sheet's state to the native page
that owns them, with the old screen only as fallback.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHEET = "App/RegistrationSheetView.swift"
ROUTE = "CheinUI/Sources/CheinRoute/CheinRoute.swift"


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def between(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


class NoViewBasedLinkLeavesTheSheet(unittest.TestCase):
    def test_the_sheet_has_no_view_based_navigation_link(self):
        self.assertNotIn("NavigationLink", read(SHEET))

    def test_the_four_rows_set_the_sheet_state(self):
        sheet = read(SHEET)
        self.assertEqual(sheet.count("Button { ownPage = .mySignups }"), 1)
        self.assertEqual(sheet.count("Button { ownPage = .accountPrivacy }"), 2)
        self.assertEqual(sheet.count("Button { ownPage = .order(result.registrationID) }"), 1)

    def test_identifiers_and_labels_are_kept(self):
        sheet = read(SHEET)
        for kept in ['Text("registration.w206.viewMySignups") }\n                        .accessibilityIdentifier("registration.viewMySignups")',
                     'Text("compliance.title") }\n                        .accessibilityIdentifier("compliance.signup.reviewSource")',
                     '.accessibilityIdentifier("registration.result.viewOrder")']:
            self.assertIn(kept, sheet)


class ThePushCoversTheSheet(unittest.TestCase):
    def test_own_page_is_state_of_the_sheet(self):
        sheet = read(SHEET)
        self.assertIn("@State private var ownPage: RegistrationOwnPage?", sheet)
        self.assertIn(".navigationDestination(item: $ownPage) { page in ownPageView(page) }", sheet)
        # The result sections get the page's binding, not a state of their own.
        self.assertIn("uncertainOrderID: $uncertainOrderID, ownPage: $ownPage)", sheet)
        self.assertIn("@Binding var ownPage: RegistrationOwnPage?", sheet)

    def test_disappearing_under_it_is_no_leave(self):
        sheet = read(SHEET)
        self.assertIn("coveredByOwnPage: coveredByOwnPage || ownPage != nil", sheet)
        self.assertIn("if coveredByOwnPage { keptOpen = true } else { flow.leave() }", sheet)

    def test_coming_back_sends_nothing_new_for_a_kept_flow(self):
        lifecycle = between(read(SHEET), "private struct RegistrationOrderAndLifecycleModifier", "private struct RegistrationSelectionHaptics")
        kept = between(lifecycle, "if keptOpen {", "flow.open()")
        self.assertNotIn("create", kept)
        self.assertNotIn("submit", kept)
        self.assertIn("if flow.quoteState.quoteValue == nil { await flow.requestQuote() }", kept)

    def test_another_account_drops_the_push(self):
        self.assertIn(".onChange(of: flow.identity) { _, _ in uncertainOrderID = nil; ownPage = nil }", read(SHEET))


class EachRowOpensItsNativePage(unittest.TestCase):
    def own_page_type(self):
        return between(read(SHEET), "enum RegistrationOwnPage: Hashable {", "@MainActor\nprivate final class RegistrationSheetModel")

    def test_page_ids(self):
        kind = self.own_page_type()
        self.assertIn('case .mySignups: return "participation-list"', kind)
        self.assertIn('case .accountPrivacy: return "privacy"', kind)
        self.assertIn('case .order: return "order-detail"', kind)
        self.assertIn('if case .order(let id) = self { return ["id": String(id)] }', kind)

    def test_the_pages_are_native_when_live(self):
        route = read(ROUTE)
        native = between(route, "public static let nativeWhenLive: Set<String> = [", "]\n")
        for page in ["participation-list", "privacy", "order-detail"]:
            self.assertIn(f'"{page}"', native)

    def test_routed_with_the_old_screen_only_as_fallback(self):
        view = between(read(SHEET), "@ViewBuilder private func ownPageView(", "/// 选择票种")
        self.assertIn("CheinRoutedPage(id: page.pageID, params: page.params) {\n                if let mySignupsDestination { mySignupsDestination() }", view)
        self.assertIn("CheinRoutedPage(id: page.pageID, params: page.params) {\n                if let complianceSignupDestination { complianceSignupDestination() }", view)
        self.assertIn('CheinRoutedPage(id: "order-detail", params: ["id": String(id)]) {\n                    ProfileOrderDetailView(id: id, reader: orderReader)', view)
        # A pushed lane page keeps the system back and draws no back of its own.
        self.assertEqual(view.count(".environment(\\.cheinPushedPage, true)"), 3)

    def test_the_approved_already_state_pushes_participation_list(self):
        # proto/studio-1221 ticketing-a zzz-r2-1219f.js `checkout@already`; the native CheckoutView does the same.
        checkout = read("CheinUI/Sources/L11Checkout/CheckoutView.swift")
        self.assertIn('store.go(CheinLink.to("participation-list"))', checkout)


class RowsStayReadable(unittest.TestCase):
    def test_rows_are_plain_buttons_with_text(self):
        sheet = read(SHEET)
        # VoiceOver reads the text as the button's name; no icon-only row was added.
        for row in re.findall(r"Button \{ ownPage = [^}]*\} label: \{[^}]*\}", sheet):
            self.assertIn("Text(", row)


if __name__ == "__main__":
    unittest.main()
