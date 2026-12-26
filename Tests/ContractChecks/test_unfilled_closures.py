"""QA-1226 G: a visible control must not run a default closure that nobody fills in.

A view that declares `var onRetry: () -> Void = {}` (or `= { _ in }`, or an optional closure it calls with `onRetry?()`)
and calls it from a Button, row tap, menu item, swipe action, pull-to-refresh or `action:` draws a control that does
nothing when no caller passes `onRetry:`. The checker is check_unfilled_closures.py; the write-up is
docs/qa/qa-1226-dead-triggers-2.md.

Views are read in CheinUI/Sources (the native pages the shipped app shows, docs/qa/qa-1226-reachable-pages.md) and in
App/ (old screens, some of them still reached). Fill sites are looked for in CheinUI/Sources, App/ and Core/.

Every hit must be listed once below, keyed `path::Type::property` (lines move, keys do not):
- ALLOWED: judged harmless, with the reason.
- KNOWN_OPEN: a real finding of the report, still open. Repair it, then delete the line (the stale-entry test says so).
A new hit that is in neither list fails `test_every_hit_is_listed`. An entry that is no longer hit fails
`test_no_stale_entries`.
"""
import os
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import check_unfilled_closures as check  # noqa: E402

VIEW_PATHS = ("CheinUI/Sources", "App")
SEARCH_PATHS = ("Core",)

# Real findings of docs/qa/qa-1226-dead-triggers-2.md, still open on this branch. None: the sweep of 12-26 found no
# live control whose closure nobody fills in.
KNOWN_OPEN = {
}

ALLOWED = {
    # CheinUI: the control exists in the view, but no caller ever makes it visible.
    "CheinUI/Sources/L03RoamLive/L03Map.swift::L03Map::onTeam":
        "no caller passes `teams:`, so no team button is drawn",
    "CheinUI/Sources/L09ClubOffice/OfficeChrome.swift::OfficeSheet::onConfirm":
        "no caller sets `showsConfirm: true`, so the confirm button is never drawn",
    "CheinUI/Sources/L10Teams/Support.swift::L10Status::onSecondary":
        "no caller passes `secondary:`, so the second button is never drawn",
    "CheinUI/Sources/L14Wallet/L14Chrome.swift::L14PrimaryButton::onMissing":
        "an extra hook: a tap on the disabled button already shows the `missing` note itself",
    # App: reachable, but the control is hidden or does its work without the hook.
    "App/PlayHUD.swift::CYPlayOperatingSystemSheet::onRevokeTag":
        "the only caller (PlayHUD.swift:394) passes no `summary`, so the tag rows and their 撤回 never show",
    "App/PublishingModesViews.swift::PublishingOptionsPicker::onConfirmOptions":
        "an extra hook: 完成 also runs `onConfirm`, which the caller fills (trailing closure)",
    # App: views with no live caller at all (only previews or design fixtures), see qa-1226-reachable-pages.md.
    "App/EditorKitLists.swift::EditorAnswerOptionRow::onExpand": "no caller; a tap on the field still edits it",
    "App/HomeFeedView.swift::HomeTodayCard::onClubEvent": "only previews and design fixtures create it",
    "App/HomeSearchTabParityViews.swift::HomeHeroHeaderSectionView::onSelectBanner": "no live caller",
    "App/HomeSearchTabParityViews.swift::PlayContinuationBannerView::onOpen": "no live caller",
    "App/HomeSearchTabParityViews.swift::PublishTabFloatingSheetView::onSelectAction": "no live caller",
    "App/MapSearchPlayerViews.swift::UnifiedSearchResultsView::open": "no live caller",
    "App/DesignSystem/CYRoamKit.swift::CYRoamNearbyCard::onTap": "no live caller (design kit)",
    "App/DesignSystem/CYScan.swift::CYScanFailureBanner::onRetry": "no live caller (design kit)",
}


def key(hit):
    rel, _line, view, name, _use = hit
    return f"{rel}::{view}::{name}"


class CheckerUnitTests(unittest.TestCase):
    def run_on(self, files):
        with tempfile.TemporaryDirectory() as tmp:
            for name, text in files.items():
                with open(os.path.join(tmp, name), "w", encoding="utf-8") as f:
                    f.write(text)
            return [(h[2], h[3]) for h in check.scan([tmp], [], base=tmp)]

    def test_unfilled_noop_default_is_found(self):
        hits = self.run_on({"A.swift": (
            "struct Card: View {\n    var onRetry: () -> Void = {}\n"
            "    var body: some View { Button(\"Retry\") { onRetry() } }\n}\n"
            "struct Page: View { var body: some View { Card() } }\n")})
        self.assertEqual(hits, [("Card", "onRetry")])

    def test_filled_by_label_is_not_found(self):
        hits = self.run_on({"A.swift": (
            "struct Card: View {\n    var onRetry: () -> Void = {}\n"
            "    var body: some View { Button(\"Retry\") { onRetry() } }\n}\n"
            "struct Page: View { var body: some View { Card(onRetry: { reload() }) } }\n")})
        self.assertEqual(hits, [])

    def test_trailing_closure_fills_the_first_closure_after_the_labels(self):
        # Swift's forward scan: `{ … }` goes to `onAction`, the first closure parameter, not the last one.
        src = ("struct Box: View {\n    var title: String\n    var onAction: () -> Void = {}\n"
               "    var onSecondary: () -> Void = {}\n"
               "    var body: some View { VStack { Button(title) { onAction() }; Button(title) { onSecondary() } } }\n}\n"
               "struct Page: View { var body: some View { Box(title: \"x\") { go() } } }\n")
        self.assertEqual(self.run_on({"A.swift": src}), [("Box", "onSecondary")])

    def test_gated_optional_is_not_found(self):
        hits = self.run_on({"A.swift": (
            "struct Note: View {\n    var action: (() -> Void)? = nil\n"
            "    var body: some View { if let action { Button(\"Go\", action: action) } }\n}\n"
            "struct Page: View { var body: some View { Note() } }\n")})
        self.assertEqual(hits, [])

    def test_ungated_optional_call_is_found(self):
        hits = self.run_on({"A.swift": (
            "struct Row: View {\n    var onTap: (() -> Void)?\n"
            "    var body: some View { Button(\"Open\") { onTap?() } }\n}\n"
            "struct Page: View { var body: some View { Row() } }\n")})
        self.assertEqual(hits, [("Row", "onTap")])

    HANDED_ON = ("struct Outer: View {\n    var action: (() -> Void)? = nil\n"
                 "    var body: some View { Inner(action: action) }\n}\n"
                 "struct Page: View { var body: some View { Outer() } }\n")

    def test_optional_handed_to_a_view_that_hides_its_control_is_not_found(self):
        inner = ("struct Inner: View {\n    var action: (() -> Void)? = nil\n"
                 "    var body: some View { if let action { Button(\"Go\", action: action) } }\n}\n")
        self.assertEqual(self.run_on({"A.swift": inner + self.HANDED_ON}), [])

    def test_optional_handed_to_a_view_that_shows_its_control_is_found(self):
        inner = ("struct Inner: View {\n    var action: (() -> Void)? = nil\n"
                 "    var body: some View { Button(\"Go\") { action?() } }\n}\n")
        self.assertEqual(self.run_on({"A.swift": inner + self.HANDED_ON}), [("Outer", "action")])

    def test_modifier_method_fills(self):
        hits = self.run_on({"A.swift": (
            "struct Card: View {\n    private var onRetry: () -> Void = {}\n"
            "    var body: some View { Button(\"Retry\") { onRetry() } }\n"
            "    func onRetry(_ run: @escaping () -> Void) -> Card { var c = self; c.onRetry = run; return c }\n}\n"
            "struct Page: View { var body: some View { Card().onRetry { reload() } } }\n")})
        self.assertEqual(hits, [])

    def test_preview_call_does_not_fill(self):
        hits = self.run_on({"A.swift": (
            "struct Card: View {\n    var onRetry: () -> Void = {}\n"
            "    var body: some View { Button(\"Retry\") { onRetry() } }\n}\n"
            "#Preview { Card(onRetry: {}) }\n")})
        self.assertEqual(hits, [("Card", "onRetry")])

    def test_escape_hatch(self):
        hits = self.run_on({"A.swift": (
            "struct Card: View {\n    // noop-closure-ok: decorative\n    var onRetry: () -> Void = {}\n"
            "    var body: some View { Button(\"Retry\") { onRetry() } }\n}\n")})
        self.assertEqual(hits, [])


class TreeTests(unittest.TestCase):
    hits = None

    @classmethod
    def setUpClass(cls):
        if TreeTests.hits is None:
            views = [os.path.join(ROOT, p) for p in VIEW_PATHS]
            search = [os.path.join(ROOT, p) for p in SEARCH_PATHS]
            TreeTests.hits = check.scan(views, search, base=ROOT)

    def test_lists_do_not_overlap(self):
        self.assertEqual(set(ALLOWED) & set(KNOWN_OPEN), set())

    def test_every_allowed_entry_has_a_reason(self):
        for k, reason in ALLOWED.items():
            self.assertTrue(reason.strip(), k)

    def test_every_hit_is_listed(self):
        new = sorted(f"{rel}:{line}: {view}.{name} (control at line {use})"
                     for rel, line, view, name, use in self.hits
                     if key((rel, line, view, name, use)) not in ALLOWED and key((rel, line, view, name, use)) not in KNOWN_OPEN)
        self.assertEqual(new, [], "a visible control runs a default closure that no caller fills in. Pass the action "
                                  "from the page, hide the control while it is nil, or list it with a reason:\n"
                         + "\n".join(new))

    def test_no_stale_entries(self):
        found = {key(h) for h in self.hits}
        stale = sorted(k for k in list(ALLOWED) + list(KNOWN_OPEN) if k not in found)
        self.assertEqual(stale, [], "these entries are no longer hit; delete them:\n" + "\n".join(stale))


if __name__ == "__main__":
    unittest.main()
