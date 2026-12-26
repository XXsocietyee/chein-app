"""Offline source guards only. These do not compile Swift or prove rendered accessibility."""
import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def app(name):
    return (ROOT / "App" / name).read_text()


class NativeDesignMotionGuards(unittest.TestCase):
    def test_press_is_interruptible_native_feedback_and_respects_reduce_motion(self):
        source = app("QuestifyMotion.swift")
        self.assertIn("struct QuestifyCardButtonStyle: ButtonStyle", source)
        self.assertIn("accessibilityReduceMotion", source)
        self.assertIn("@propertyWrapper", source)
        # The scale/dim response moved to the shared kit modifier; the style still feeds it the pressed state and reduce-motion.
        self.assertIn("cyPressEffect(configuration.isPressed && isEnabled, reduceMotion: reduceMotion)", source)
        kit = app("DesignSystem/CYMotion.swift")
        self.assertIn("pressed && !reduceMotion ? scale : 1", kit)
        self.assertIn("reduceMotion ? CYMotion.reduced", kit)
        self.assertIn("duration: 0.12", source)
        self.assertIn("duration: 0.24, bounce: 0.08", source)
        self.assertIn("minHeight: 44", source)
        for forbidden in ("DragGesture", "Task.sleep", "asyncAfter", "repeatForever", "sensoryFeedback"):
            self.assertNotIn(forbidden, source)

    def test_reduce_motion_composes_system_local_and_debug_only_fixture(self):
        source = app("QuestifyMotion.swift")
        # Check each build branch, not merely the presence of a DEBUG directive.
        fixture = re.search(r"#if DEBUG\s+(private static let fixtureValue[^\n]+)\s+#endif", source)
        self.assertIsNotNone(fixture)
        self.assertIn('ProcessInfo.processInfo.arguments.contains("--uitesting-reduce-motion")', fixture[1])
        wrapped = re.search(r"var wrappedValue\s*:\s*Bool\s*\{\s*#if DEBUG\s+(.*?)\s*#else\s+(.*?)\s*#endif\s*\}", source, re.S)
        self.assertIsNotNone(wrapped)
        effective = "ReducedMotionPreference.effective(system: systemValue, local: localValue)"
        self.assertEqual(wrapped[1].strip(), "return " + effective + " || Self.fixtureValue")
        self.assertEqual(wrapped[2].strip(), "return " + effective)
        outside_fixture = source.replace(fixture[0], "").replace(wrapped[0], "")
        for token in ("fixtureValue", "--uitesting-reduce-motion", "ProcessInfo"):
            self.assertNotIn(token, outside_fixture)
        self.assertIn(r"@Environment(\.accessibilityReduceMotion) private var systemValue", source)
        self.assertIn("@AppStorage(ReducedMotionPreference.storageKey) private var localValue = ReducedMotionPreference.defaultValue", source)
        preference = (ROOT / "Core/ReducedMotionPreference.swift").read_text()
        self.assertRegex(preference, r"func effective\(system: Bool, local: Bool\) -> Bool\s*\{\s*system \|\| local\s*\}")
        self.assertIn("static let defaultValue = false", preference)

    def test_content_animation_is_local_and_not_a_refresh_success(self):
        source = app("QuestifyMotionComponents.swift")
        self.assertIn("contentTransition(.opacity)", source)
        self.assertIn("value: stateKey", source)
        self.assertIn("Transaction(animation: reduceMotion ? nil", source)
        for name in ("TicketWalletView.swift", "TicketWalletDetailView.swift"):
            self.assertNotIn("withAnimation", app(name))
        for name in ("HomeFeedView.swift", "TicketWalletView.swift", "TicketWalletDetailView.swift"):
            self.assertNotIn("sensoryFeedback", app(name))
        # Home now animates a few local gestures (jump scroll, banner turn, theme deck) since the redesign. Each one
        # is reduce-motion aware, and none wraps a read, a refresh or the loaded content, so a reload never animates
        # in as a success.
        home = app("HomeFeedView.swift")
        allowed = ("CYMotion.token(.smooth, reduceMotion: reduceMotion)", "CYMotion.token(.snappy, reduceMotion: reduceMotion)",
                   "CYFluidSpring.bubbleExpand(reduceMotion: reduceMotion)")
        sites = [match.start() for match in re.finditer(r"withAnimation\(", home)]
        self.assertTrue(sites)
        for start in sites:
            open_paren = start + len("withAnimation")
            depth, index = 0, open_paren
            while True:
                depth += {"(": 1, ")": -1}.get(home[index], 0)
                if depth == 0:
                    break
                index += 1
            self.assertIn(home[open_paren + 1:index], allowed)
            rest = home[index + 1:]
            self.assertTrue(rest.lstrip().startswith("{"), rest[:40])
            brace = index + 1 + rest.index("{")
            depth, end = 0, brace
            while True:
                depth += {"{": 1, "}": -1}.get(home[end], 0)
                if depth == 0:
                    break
                end += 1
            body = home[brace + 1:end]
            for forbidden in ("model", "reader", "snapshot", "load", "refresh", "state", "await", "Task"):
                self.assertNotIn(forbidden, body)

    def test_artwork_does_not_invent_content_or_send_account_headers(self):
        source = app("QuestifyMotionComponents.swift")
        for required in ('parts.scheme == "https"', "parts.user == nil", "parts.password == nil", "!host.isEmpty"):
            self.assertIn(required, source)
        self.assertIn("AsyncImage(url: url", source)
        self.assertNotIn("URLRequest", source)
        self.assertNotIn("Authorization", source)
        self.assertIn("if let url = QuestifyCardArtwork.safeURL(item.imageURL)", app("HomeFeedView.swift"))

    def test_home_live_updates_only_at_a_verified_boundary(self):
        # The Home redesign removed the live badge/countdown; the feed must stay free of timers and device-zone guesses.
        # The Core countdown helpers stay (covered by HomeSearchTabParityTests) and are not rendered by Home.
        source = app("HomeFeedView.swift")
        self.assertNotIn(".periodic(", source)
        self.assertNotIn("TimelineView", source)
        self.assertNotIn("upcomingCountdownText", source)
        self.assertNotIn("countdownScheduleDates", source)
        self.assertNotIn("TimeZone.current", source)

    def test_home_navigation_preserves_results_and_retires_scoped_reads(self):
        home = app("HomeFeedView.swift")
        for required in ("onDestination(item.id)", 'homeFeed.\\(section).\\(item.accessibilityKey)', "model.schedule(.page, reader: reader, permit: permit)", "model.suspend()", "model.canOpen(reader)"):
            self.assertIn(required, home)
        model = app("HomeFeedModel.swift")
        suspend = model.split("func suspend()", 1)[1].split("func resume(", 1)[0]
        self.assertIn("cancelScheduledReads()", suspend)
        self.assertIn("active = false; generation = UUID(); pageGeneration = UUID()", suspend)
        self.assertNotIn("pagination =", suspend)
        self.assertIn("if let existing = scheduled[slot] { return existing.task }", model)
        self.assertIn("expectedPage: pageTicket", model)
    def test_navigation_scope_pagination_and_duplicate_rows_stay_explicit(self):
        wallet = app("TicketWalletView.swift")
        # R9-MEM-NIT-1 (bd9469fe3): the MP wallet has no filter, so every ticket shows in source order.
        # Offset identity still keeps repeated server ids.
        # The `shown` alias went away; the list still walks snapshot.tickets itself, unfiltered, by offset.
        self.assertIn("ForEach(Array(snapshot.tickets.enumerated()), id: \\.offset) { rowIndex, ticket in", wallet)
        self.assertNotIn("snapshot.tickets.filter", wallet)
        self.assertIn("if ticket.action == .detail", wallet)
        # Check the native destination and arguments inside the detail-only branch (locked MP cards never open).
        route = re.search(r"if ticket.action == \.detail && !ticket.isWalletLocked\s*\{\s*NavigationLink\s*\{\s*TicketWalletDetailView\(([^()]*)\)\s*\} label:", wallet)
        self.assertIsNotNone(route)
        arguments = dict(part.strip().split(":", 1) for part in route[1].split(","))
        self.assertEqual({key: value.strip() for key, value in arguments.items()}, {
            "id": "ticket.id", "reader": "reader",
            "lifecycleCoordinator": "orderLifecycleCoordinator",
            "makeTeamCoordinator": "makeTeamCoordinator",
            # Hero transition (ticket row to pass) added on purpose; it adds no read or data argument.
            "heroNamespace": "walletHero", "heroID": "ticket.id",
        })
        detail = app("TicketWalletDetailView.swift")
        self.assertIn("ticket.id == id", detail)
        self.assertIn("try await reader.ticketDetail(id: id)", detail)
        self.assertIn('accessibilityIdentifier("ticketWallet.redemption.notice")', detail)

    def test_wallet_departure_retires_presentation_and_cancels_owned_reads(self):
        for name in ("TicketWalletView.swift", "TicketWalletDetailView.swift"):
            source = app(name)
            self.assertRegex(source, r"\.onDisappear\s*\{[^{}]*model\.endPresentation\(\)")
            self.assertIn("if phase == .background { refreshOnActive = true; model.endPresentation() }", source)
        adapter = app("TicketWalletModel.swift").split("func endPresentation(", 1)[1].split("func accepts(", 1)[0]
        self.assertIn("task?.cancel(); task = nil", adapter)
        self.assertIn("state.endPresentation(preservingValues: preservingValues)", adapter)
        core = (ROOT / "Core/TicketWalletReading.swift").read_text()
        end = core.split("public func endPresentation(", 1)[1].split("public func accepts(", 1)[0]
        self.assertIn("presentation = nil", end)
        self.assertIn("if preservingValues { cancelPending() } else { invalidate() }", end)
        accepts = core.split("public func accepts(", 1)[1].split("public func load(", 1)[0]
        self.assertIn("presentation == permit && permit.owner == currentOwner && currentOwner.canRead", accepts)

    def test_optional_wallet_providers_do_not_create_unguarded_destinations(self):
        wallet = app("TicketWalletView.swift")
        detail = app("TicketWalletDetailView.swift")
        pending = app("TicketWalletPendingOrderNavigation.swift")
        self.assertIn("static let defaultValue: TicketWalletPendingOrderProvider? = nil", pending)
        self.assertIn("static let defaultValue: TicketWalletPlayProvider? = nil", detail)
        for source, provider, entry, owner in (
            (wallet, "pendingOrderProvider", "pendingOrderEntry", "pendingOrderReadOwner"),
            (detail, "playProvider", "playEntry", "playReadOwner"),
        ):
            destination = source.split(".navigationDestination(item: $" + entry + ".target)", 1)[1].split(".refreshable", 1)[0].split(".onChange(of: scenePhase)", 1)[0]
            bound = "provider" if provider == "pendingOrderProvider" else "playProvider"
            binding = "if let provider = pendingOrderProvider" if bound == "provider" else "if let playProvider"
            self.assertIn(binding, destination)
            self.assertIn(owner + " == " + bound + ".owner", destination)
            self.assertIn("!model.isLoading", destination)
            self.assertIn(entry + ".matches(target,", destination)
            self.assertIn("let destination = " + bound + ".destination(target: target, reader: reader)", destination)
        # 6b940cb8c: owner-only destinations are additionally gated on the viewer owning the ticket.
        self.assertRegex(detail, r"if allowsOwnerActions\(ticket\), let lifecycleCoordinator\s*\{\s*Section\s*\{\s*NavigationLink\s*\{\s*OrderLifecycleView")
        self.assertRegex(detail, r"if allowsOwnerActions\(ticket\), let makeTeamCoordinator\s*\{\s*TicketWalletTeamEntrySection")
        self.assertIn("guard owner == target.owner, matches(reader: reader) else { return nil }", detail)
        self.assertIn("matches(reader: reader) else { return nil }", pending)

    def test_source_price_and_read_only_disclosures_remain(self):
        home = app("HomeFeedView.swift")
        # mp-home r3 continue 71: an unknown price is left out of the shelf line like the MP `metaParts` (never 0, never a "—" placeholder).
        card = app("QuestifyImageEntityCard.swift")
        self.assertIn('let price: String? = HomeFeedMoney.display(', home)
        self.assertNotIn('?? "0"', home)
        self.assertIn("guard let value, value >= 0 else { return nil }", card)
        self.assertNotIn(".currency(code:", home)
        self.assertNotIn(".currency(code:", card)
        self.assertIn("public var currencyCode: String? { nil }", (ROOT / "Core/HomeFeedContracts.swift").read_text())
        # X11: the developer read-only footnote is no longer shown to players (MP has none).
        self.assertNotIn('Text("ticketWallet.readOnly")', app("TicketWalletView.swift"))
        # The em-dash noCode placeholder is gone: the pass is only offered when ready, and the code comes from the injected factory.
        detail = app("TicketWalletDetailView.swift")
        self.assertIn("if ticket.status == .ready && ticket.clearedFlag != true && !ticket.isWalletLocked {", detail)
        self.assertIn('.accessibilityIdentifier("ticketWallet.present.open")', detail)

    def test_dynamic_type_and_semantic_color_are_explicit(self):
        for name in ("HomeFeedView.swift", "TicketWalletDetailView.swift", "TicketWalletModel.swift"):
            self.assertIn("dynamicTypeSize.isAccessibilitySize", app(name))
            self.assertNotIn("minimumScaleFactor", app(name))
        source = app("QuestifyMotionComponents.swift")
        self.assertIn(".secondarySystemGroupedBackground", source)
        self.assertIn("colorSchemeContrast", source)
        self.assertIn("accessibilityLabel(Text(label)", source)
        for status in ("ready", "pending", "verified", "cancelled", "expired", "unknown"):
            self.assertIn("case ." + status + ":", source)

    def test_titles_resolve_explicit_locale(self):
        kit = app("DesignSystem/CYPlayerKit.swift")
        # `cyLargePageTitle` is `appNavigationTitle` + large title, so the locale stays explicit there too.
        large = kit.split("func cyLargePageTitle(_ key: String.LocalizationValue) -> some View {", 1)[1].split("}", 1)[0]
        self.assertIn("appNavigationTitle(key)", large)
        for filename, key in (("TicketWalletView.swift", "ticketWallet.title"), ("TicketWalletDetailView.swift", "ticketWallet.detail")):
            # `cyPageTitle` is `appNavigationTitle` + inline (type-and-chrome §2), so the locale stays explicit.
            source = app(filename)
            self.assertTrue('.appNavigationTitle("' + key + '")' in source or '.cyPageTitle("' + key + '")' in source
                            or '.cyLargePageTitle("' + key + '")' in source, key)
        # Home's title moved to the shared root header (de796391e): without the full-bleed hero it is the 首页 tab title,
        # looked up with the explicit app locale; the hero page shows no title at all.
        home = app("HomeFeedView.swift")
        chrome = home.split("private struct HomeFeedTitleChrome: ViewModifier {", 1)[1].split("\n}\n", 1)[0]
        self.assertIn(".cyHeroRootChrome()", chrome)
        self.assertIn(".cyRootHeader(.home)", chrome)
        self.assertNotIn("navigationTitle(", home)
        root = kit.split("private struct CYRootHeaderModifier: ViewModifier {", 1)[1].split("\n}\n", 1)[0]
        self.assertIn(".navigationTitle(appLocalized(String.LocalizationValue(stringLiteral: titleKey ?? tab.titleKey), locale: locale))", root)
        self.assertIn("@Environment(\\.locale) private var locale", root)
        hero = kit.split("func cyHeroRootChrome() -> some View {", 1)[1].split("}", 1)[0]
        self.assertIn('.navigationTitle("")', hero)

    def test_new_copy_is_bilingual_and_does_not_require_catalog_write(self):
        additions = json.loads((ROOT / "docs/native-design-motion-localizations.json").read_text())
        self.assertEqual(len(additions), len({row["key"] for row in additions}))
        for row in additions:
            self.assertTrue(row["en"].strip())
            self.assertTrue(row["zh-Hans"].strip())
        catalog = json.loads((ROOT / "Resources/Localizable.xcstrings").read_text())["strings"]
        known = set(catalog) | {row["key"] for row in additions}
        for filename in ("HomeFeedView.swift", "TicketWalletView.swift", "TicketWalletDetailView.swift", "TicketWalletModel.swift", "QuestifyMotionComponents.swift"):
            source = re.sub(r'\.accessibilityIdentifier\("(?:\\.|[^"\\])*"\)', "", app(filename))
            # Home's join cards and search row take their accessibility identifier as an `identifier:` argument; it is
            # not visible copy, so it needs no catalog entry (checked below that it only feeds accessibilityIdentifier).
            source = re.sub(r'\bidentifier: "(?:\\.|[^"\\])*"', "", source)
            keys = {key for key in re.findall(r'"((?:homeFeed|ticketWallet)\.[A-Za-z0-9.]+)"', source) if not key.endswith(".")}
            self.assertFalse(keys - known, (filename, keys - known))
        home = app("HomeFeedView.swift")
        join = home.split("private struct HomeFeedJoinCard: View {", 1)[1].split("\nprivate struct ", 1)[0]
        self.assertEqual(re.findall(r"\bidentifier\b[^:\n]*", join.split("var body", 1)[1]),
                         ["identifier + \".action\")", "identifier)"])
        self.assertIn(".accessibilityIdentifier(identifier)", join)
        search_row = (ROOT / "App/DesignSystem/CYField.swift").read_text().split("struct CYFormSearchRow", 1)[1].split("\n}\n", 1)[0]
        self.assertIn(".accessibilityIdentifier(identifier)", search_row)


if __name__ == "__main__":
    unittest.main()
