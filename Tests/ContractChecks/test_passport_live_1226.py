"""漫游护照, 漫游记录, 本次漫游 on live data (all-in 05, 12-26): what a Swift test without a view cannot see."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


class PassportLive1226(unittest.TestCase):
    history = read("CheinUI/Sources/L04Passport/HistoryPage.swift")
    passport = read("CheinUI/Sources/L04Passport/PassportPage.swift")
    record = read("CheinUI/Sources/L04Passport/L04RecordLive.swift")
    share = read("CheinUI/Sources/L04Passport/RecordShareSheet.swift")
    adapter = read("App/CheinDataL04PassportLive.swift")

    def test_an_interrupted_first_read_does_not_load_for_ever(self):
        load = part(self.history, "private func loadLive(", "private var emptyState")
        interrupted = load[load.rindex("case .loading:"):]
        self.assertIn("interruptedReads < 2", interrupted)
        self.assertIn('mode = "error"', interrupted)

    def test_signing_out_clears_the_last_account(self):
        self.assertIn("live = nil", part(self.passport, "guard data.l04SignedIn else {", "return"))
        self.assertIn("forget()", part(self.history, "guard data.l04SignedIn else {", "return"))
        gone = part(self.history, "private func forget() {", "\n    }\n")
        for value in ("live = nil", "runs = []", "summary = nil", "loadedTick = nil", "showMore(from: nil)"):
            self.assertIn(value, gone)

    def test_the_history_hands_over_the_cursor_it_stopped_at(self):
        read_pages = part(self.adapter, "private static func serverHistory(", "private static func run(")
        self.assertIn("nextBefore: before", read_pages)
        first = part(self.adapter, "func l04History()", "func l04MoreHistory(")
        self.assertIn("nextBefore: nextBefore", first)
        more = part(self.history, "private func loadMoreLive()", "enum L04HistoryCopy")
        self.assertIn("l04MoreHistory(before: before)", more)
        self.assertIn("guard nextBefore == before", more)

    def test_the_native_passport_and_history_replace_the_old_screens(self):
        # The old hub and history open only where the live flag is off; every lane and link asks these three places.
        route = read("CheinUI/Sources/CheinRoute/CheinRoute.swift")
        native = part(route, "nativeWhenLive: Set<String> = [", "\n    ]")
        for page in ("roam-passport", "roam-history", "roam-start", "roam-map", "roam"):
            self.assertIn(f'"{page}"', native)
        self.assertIn("if CheinData.liveFlag, nativeWhenLive.contains(id) { return nil }", route)
        links = read("App/MPParityDeepLinkEntry.swift")
        self.assertIn('"subpackageRoam/history/index": Row(page: "roam-history")', links)
        self.assertIn('"pages/roam/index": .roam', links)

    def test_the_history_says_when_this_phones_records_are_unread(self):
        self.assertIn("error is RoamExperienceFailure { localUnread = true }", self.adapter)
        self.assertIn("mode = value.listState", self.history)

    def test_a_failed_return_keeps_the_passport(self):
        failed = part(self.passport, "case .failed:", "case .loading:")
        self.assertRegex(failed, r'if live != nil && mode == "normal" \{\s*if refreshing')

    def test_the_record_does_not_count_lists_the_app_never_kept(self):
        maps = part(self.adapter, "static func server(id:", "// MARK: - ui-1 walk-share")
        self.assertNotIn("footprintCount", maps)
        self.assertNotIn("photos.count", maps)
        self.assertEqual(maps.count("arrived: arrived("), 2)
        self.assertEqual(maps.count("stamps: stamps("), 2)
        self.assertEqual(len(re.findall(r"newPlaces: (?:local\?|record)\.newPois", maps)), 2)
        self.assertEqual(len(re.findall(r"newTiles: (?:local\?|record)\.newTiles", maps)), 2)

    def test_the_record_groups_follow_what_is_known(self):
        body = part(self.record, "private func recordBody(", "private func placeRow(")
        self.assertIn("if record.knowsPlaces {", body)
        self.assertIn("if record.knowsRewards {", body)

    def test_the_hidden_ends_are_fixed_while_the_link_is_made(self):
        self.assertIn(".disabled(imageOnly != nil || busy)", part(self.share, "private var trim:", "private var trimLabel"))
        self.assertIn(".disabled(busy)", part(self.share, "private var audiencePicker:", "private var note:"))

    def test_no_link_choice_without_a_publisher(self):
        only = part(self.adapter, "private func imageOnly(", "func recordShareWalk(")
        self.assertIn("offered(linkOpen: session?.makeRoamShareSnapshotPublisher() != nil, reason: reason)", only)
        self.assertIn("private var offersLink: Bool { loaded && imageOnly == nil }", self.share)
        self.assertIn("if offersLink { audiencePicker }", self.share)
        self.assertIn("if loaded && !linkClosed { trim }", self.share)
        # Opening the route is a decision of its own.
        paths = part(read("App/AppCompositionRoot.swift"), "static let writeApprovalPaths: Set<String> = [", "]")
        self.assertNotIn("roam/share/snapshot", paths)

    def test_goals_are_read_to_the_end_and_never_empty_while_busy(self):
        goals = part(self.adapter, "func l04Goals() async", "func l04GoalPeriods()")
        self.assertIn("while coordinator.phase == .ready, coordinator.hasMore", goals)
        self.assertLess(goals.index("guard coordinator.phase == .ready else"), goals.index("rows.isEmpty ? .empty"))
        whole = part(self.adapter, "func l04Goals() async", "func l04ExportRanges()")
        self.assertEqual(whole.count("return await goalsTurn {"), 4)
        self.assertEqual(whole.count("goals(for: account)"), 4)

    def test_a_cancelled_goal_or_export_request_ends(self):
        core = read("Core/RoamPassportPrivateCoordinators.swift").split("final class RoamGoalsCoordinator", 1)[1]
        self.assertNotIn("live(), !(error is CancellationError) else { return }", core)
        self.assertEqual(core.count("roamReadWasCancelled(error)"), 5)

    def test_voiceover_says_the_short_line(self):
        host = part(read("CheinUI/Sources/L04Passport/L04Chrome.swift"), "struct L04Host: View", "struct L04Push:")
        self.assertIn("AccessibilityNotification.Announcement(toast.text(lang)).post()", host)

    def test_the_largest_text_is_not_cut(self):
        wraps = "typeSize.isAccessibilitySize ? nil : "
        row = part(read("CheinUI/Sources/L04Passport/L04SealKit.swift"), "struct L04SealRow", "struct L04SealList")
        self.assertEqual(row.count(".lineLimit("), row.count(".lineLimit(" + wraps))
        self.assertIn(".lineLimit(" + wraps + "1)", part(self.history, "private func runRow(", "private func runSummary("))
        trip = part(self.passport, "private func trip(", "private var streak:")
        self.assertEqual(trip.count(".lineLimit("), trip.count(".lineLimit(" + wraps))


if __name__ == "__main__":
    unittest.main()
