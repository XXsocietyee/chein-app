"""Activity presentation source guards. These do not compile Swift or prove UI behavior."""
import json
import pathlib
import re
import unittest


ROOT = pathlib.Path(__file__).resolve().parents[2]


def app(name):
    return (ROOT / "App" / name).read_text()


class ActivityDesignStructureTests(unittest.TestCase):
    def test_detail_sections_prioritize_real_summary_then_description_map_tickets(self):
        source = app("ActivityDetailView.swift")
        fold = source.split("private func detailContent", 1)[1].split("private func activityFullBleedHero", 1)[0]
        # Liquid Dark redesign (cd5a5c63a full-bleed hero, ca5d68c11 MP card structure): the hero still shows the
        # real summary first, then the facts (集合点 opens Maps), the tickets and the "more info" disclosure last.
        order = [fold.index(value) for value in (
            "activityFullBleedHero(detail.summary)",
            # mp-home r3 continue: MP detail has no map section; the facts (集合点 opens Maps) follow the hero.
            "ActivityDetailMetaSection(\n                    facts: ActivityDetailHeaderFacts(detail: detail),",
            # mp-home r3 continue 87: the row wraps the card with the MP ticket__more disclosure (onlyTicket open).
            "ActivityTicketRow(ticket: ticket, startsExpanded:",
            "if showsMoreInfo {\n                    CYGroupedSectionCard {\n                        moreInfoSections(detail)",
        )]
        self.assertEqual(order, sorted(order))
        # The description is still a real-source section (now its own grouped card) before the associated plays.
        self.assertIn('if let text = ActivityPresentation.nonempty(detail.summary.description) {\n                    CYGroupedSectionCard("activity.about")', fold)
        self.assertLess(fold.index('CYGroupedSectionCard("activity.about")'), fold.index("ActivityAssociatedPlaysSection"))
        # mp-home r3 continue 36: no map section; the 集合点 fact carries the shared static snippet (level B, P28).
        self.assertNotIn("Map(initialPosition", fold)
        self.assertNotIn("Map(initialPosition", source)
        self.assertIn("mapPoint: Self.meetingPointMapPoint(detail.summary),", fold)
        meta = source.split("private struct ActivityDetailMetaSection", 1)[1]
        self.assertIn("if let mapPoint {\n                standaloneMapCard(mapPoint)", meta)
        card = meta.split("private func standaloneMapCard(", 1)[1].split("\n    }\n", 1)[0]
        self.assertIn("HomeTodayMeetingPointMap(point: point, place: mapPlace)", card)
        self.assertIn('.accessibilityIdentifier("activity.detail.meetingPointMap")', card)
        self.assertNotIn("E1ActivityInfoCard", fold)
        # The inset-grouped list became one scroll of grouped dark cards (Liquid Dark).
        self.assertIn("ScrollView {\n            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {", fold)
        self.assertNotIn(".listStyle(", fold)
        # ds-consistency r3 run 26: the page inherits the one 24 pt section spacing from CYScreenStyle.
        self.assertNotIn(".listSectionSpacing(", source)

    def test_primary_action_preserves_allowed_detail_and_registration_gate(self):
        source = app("ActivityDetailView.swift")
        # native-r2 city orientation (3ec3d687f): a topic-linked allowed detail may render the city event list
        # behind the flag; both branches still only receive the allowed detail.
        ALLOWED = ("case .allowed(let detail):\n"
                   "                    if NativeR2Flags.cityOrientation, detail.summary.linkedTopicID != nil {\n"
                   "                        cityEventDetail(detail)\n"
                   "                    } else {\n"
                   "                        detailContent(detail)\n"
                   "                    }")
        self.assertIn(ALLOWED, source)
        # The city CTA is built only behind the same registrationEnabled gate, guest sign-in first.
        # Owner 2026-12-01 (v1 without IAP): the same gate, plus no paid-only sign-up CTA while payment is closed.
        self.assertIn("cta: cityEventCTAShown(detail) ? cityEventCTA(detail) : nil", source)
        shown = source.split("private func cityEventCTAShown(", 1)[1].split("private func cityEventCTA(", 1)[0]
        self.assertIn("guard registrationEnabled else { return false }", shown)
        self.assertIn("paidSignUpHidden(detail)", shown)
        city_cta = source.split("private func cityEventCTA(", 1)[1].split("/// Secondary sections", 1)[0]
        # Guest sign-in first, then the MP merchant block (商家用户不可报名活动), then the registration sheet.
        self.assertIn("if let guestSignIn { guestSignIn() }\n                else if isMerchantViewer { signUpToast = \"activity.signUp.merchantBlocked\" }\n                else { tileOpenedSheet = true; showsRegistration = true }", city_cta)
        self.assertIn("var registrationEnabled=false", source)
        # Liquid Dark bottom CTA (std-refs sec.5) replaced the bottom safeAreaInset footer.
        self.assertIn(".cyBottomCTA {\n            if showsFooter(detail) {", source)
        # mp-home r3 (19:50 sweep): the footer goes through showsFooter, which keeps the registrationEnabled gate and hides the dead MP "—" pill.
        footer = source.split(".cyBottomCTA {\n            if showsFooter(detail) {", 1)[1].split("\n            }\n        }", 1)[0]
        self.assertIn("registrationAction(detail)", footer)
        self.assertIn("private func showsFooter(_ detail: ActivityDetail) -> Bool {\n        guard registrationEnabled else { return false }", source)
        # v3 sec.5 (ff837b8b6): the footer's one white primary is built by footerPill(_:) and attached at one call site.
        pill = source.split("private func footerPill(_ detail: ActivityDetail) -> ActivityFooterPill {", 1)[1].split("/// fix-1128b-social #27", 1)[0]
        self.assertEqual(pill.count('identifier: "activity.openRegistration")'), 1)
        self.assertEqual(source.count("let pill = footerPill(detail)"), 1)
        self.assertIn("CYPillButton(LocalizedStringKey(pill.titleKey), action: pill.action)\n                    .disabled(pill.isDisabled)\n                    .accessibilityIdentifier(pill.identifier)", source)
        # MP scene-play-activity-detail/index.wxml:149-153: a cancelled activity is a disabled pill, the host
        # footer is 取消活动并退款, signup shows noTicketText or 立即报名 and is disabled when it cannot confirm,
        # and every other state is a disabled actionText pill.
        # index.js:396-399: a guest hits ensureLoginFor('signup') before the registration page opens.
        self.assertIn('Text(verbatim: appLocalized("activity.hostCancel.title", locale: locale))', source)
        self.assertIn('if primaryAction == .signUp, let block = detail.signUpBlock(now: Date()) {\n            // PC-C-1-3: nothing can be bought; the pill is disabled and names the reason (MP noTicketText).\n            return ActivityFooterPill(titleKey: block.titleKey, isDisabled: true,\n                                      identifier: "activity.openRegistration.blocked", action: {})', pill)
        self.assertIn('if primaryAction == .signUp {\n            return ActivityFooterPill(titleKey: primaryAction.titleKey, isDisabled: false,\n                                      identifier: "activity.openRegistration") {\n                if let guestSignIn { guestSignIn() }\n                // MP scene-play-activity-detail/index.js:400-401: a merchant account (userType 2) cannot register;\n                // the backend also refuses merchants on club activities (ClubWaitlistServiceImpl:44).\n                else if isMerchantViewer { signUpToast = \"activity.signUp.merchantBlocked\" }\n                else { showsRegistration = true }\n            }', pill)
        self.assertIn('if primaryAction == .unavailable {\n            return ActivityFooterPill(titleKey: primaryAction.titleKey, isDisabled: true,\n                                      identifier: "activity.primaryAction", action: {})', pill)
        # A registered or cancelled activity never reopens the registration sheet.
        self.assertIn("isDisabled: action == .cancelled || (!walletAvailable && !canPlay),", pill)
        self.assertIn("if canPlay { showsPlay = true }\n            else if action != .cancelled, walletAvailable { showsTicketWallet = true }", pill)
        # r11 R7-PC-B1-13: the allowed gate is unchanged; the sheet also gets the topic-page ticket resolved by name
        # (MP pages/topic/index/index.js:1312-1351).
        self.assertIn("if let access, case .allowed(let detail) = access {\n                SessionRegistrationSheet(activity: detail)", source)
        sheet = app("SessionRegistrationSheet.swift")
        self.assertIn("creationPolicy:Self.freeWhenUnapproved(session.registrationCreationPolicy(activityID:activity.summary.id))", sheet)
        self.assertIn("if case .disabled = issued { return .free }", sheet)
        self.assertIn("registrationApproval: RegistrationProductionApproval? = nil", app("AppSession.swift"))
        self.assertIn('registrationStorefront: @escaping () -> String? = { nil }', app("AppSession.swift"))
        # The primary action must not be attached to an error/loading/club-gate root.
        self.assertLess(source.index("private func detailContent"), source.index(".cyBottomCTA {"))
        self.assertLess(source.index(".cyBottomCTA {"), source.index("private func activityFullBleedHero"))

    def test_existing_accessibility_identifiers_are_preserved(self):
        sources = "\n".join(app(name) for name in (
            "ActivityBrowserView.swift", "ActivityDetailView.swift", "ActivityPresentationComponents.swift"
        ))
        for identifier in (
            "activity.list.error", "activity.list.retry", "activity.list.empty", "activity.list.loadMore",
            "activity.list.content", "activity.row.\\(item.id)", "activity.detail.error",
            "activity.detail.retry", "activity.detail.clubGate", "activity.detail.name",
            "activity.detail.content", "activity.detail.readOnly", "activity.openPlay",
            "activity.openRegistration", "activity.ticket.price.\\(ticket.id)",
            "activity.ticket.soldOut.\\(ticket.id)", "activity.ticket.inventoryUnknown.\\(ticket.id)",
        ):
            # Empty/error states pass their ids as component parameters (messageIdentifier/actionIdentifier);
            # the footer pill (cloud-1209 liquid-rest1, one white primary) passes `identifier:` the same way.
            self.assertTrue(('accessibilityIdentifier("' + identifier + '")') in sources
                            or ('Identifier: "' + identifier + '"') in sources
                            or ('identifier: "' + identifier + '"') in sources, identifier)

    def test_only_source_artwork_is_presented_through_shared_safe_loader(self):
        source = app("ActivityPresentationComponents.swift")
        self.assertIn("QuestifyCardArtwork.safeURL(item.imageURL)", source)
        self.assertIn("QuestifyCardArtwork.safeURL(summary.imageURL)", source)
        for forbidden in ("AsyncImage", "URLRequest", "Authorization", "Image(\"", "https://"):
            self.assertNotIn(forbidden, source)
        loader = app("QuestifyMotionComponents.swift")
        self.assertIn('parts.scheme == "https"', loader)
        self.assertIn(".accessibilityHidden(true)", loader)

    def test_nullable_ticket_values_do_not_gain_invented_availability_or_currency(self):
        source = app("ActivityPresentationComponents.swift")
        self.assertIn("E1Money.yuan(ticket.price, locale: locale)", source)
        self.assertIn('ticket.price == 0 ? appLocalized("activity.price.free", locale: locale)', source)
        self.assertIn(".accessibilityElement(children: .combine)", source)
        self.assertIn("if ticket.isSoldOut", source)
        self.assertIn("else if let left = ticket.remainingInventory", source)
        self.assertIn('appLocalized("activity.ticket.soldOut", locale: locale)', source)
        self.assertIn('appLocalized("activity.ticket.inventoryUnknown", locale: locale)', source)
        # mp-home r3 continue 87: the description moved into the MP ticket__more disclosure (ActivityTicketRow).
        self.assertIn("ActivityPresentation.nonempty(ticket.description)", app("ActivityTicketRegistrantRows.swift"))
        prices = app("ActivityBrowserView.swift")
        self.assertIn('appLocalized("activity.currencyUnconfirmed", locale: locale)', prices)
        self.assertIn('Text("activity.priceUnknown")', prices)
        for forbidden in (".currency(", "remainingInventory!", "Timer", "Date()", "rating", "countdown"):
            self.assertNotIn(forbidden, source)

    def test_semantic_type_wraps_and_shared_motion_respects_reduce_motion(self):
        source = app("ActivityPresentationComponents.swift")
        self.assertEqual(source.count("dynamicTypeSize.isAccessibilitySize"), 2)
        self.assertIn(".fixedSize(horizontal:false,vertical:true)", source)
        self.assertIn("QuestifyMetadataLine(label:", source)
        # 3d8c4652b / 3411d290c: list cards are the borderless dark stream; the card link is a plain button whose only
        # motion is the shared hero zoom, which resolves Reduce Motion (QuestifyCardButtonStyle is retired here).
        browser = app("ActivityBrowserView.swift")
        self.assertIn("NavigationLink(value: ActivityListDestination(id: item.id)) {\n                ActivityStreamCard(item: item, showsPlace: placeURL == nil)\n                    .cyHeroSource(item.id, in: hero, cornerRadius: CYDS.Radius.card)\n            }\n            .buttonStyle(.plain)\n            .accessibilityIdentifier(\"activity.row.\\(item.id)\")", browser)
        hero = app("DesignSystem/CYMotion.swift").split("private struct CYHeroSource<ID: Hashable>: ViewModifier {", 1)[1].split("\n}\n", 1)[0]
        self.assertIn("@QuestifyReduceMotion private var reduceMotion", hero)
        for forbidden in ("scaleEffect", ".animation(", "cyPressEffect"):
            self.assertNotIn(forbidden, browser)
        self.assertIn("@QuestifyReduceMotion private var reduceMotion", app("QuestifyMotion.swift"))
        for name in ("ActivityBrowserView.swift", "ActivityDetailView.swift", "ActivityPresentationComponents.swift"):
            content = app(name)
            # Restyled list cards clamp title/meta to two lines (home-card rules); nothing else may truncate.
            content = content.replace(".lineLimit(2)", "") if name == "ActivityPresentationComponents.swift" else content
            if name == "ActivityBrowserView.swift":
                # 3411d290c (aligned with the home activity stream): the stream card title clamps to one line only
                # below accessibility sizes, and the eyebrow and the two tag chips are one-line labels. Exactly these.
                self.assertEqual(content.count(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)"), 1)
                self.assertEqual(content.count(".lineLimit(1)"), 2)
                content = content.replace(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", "").replace(".lineLimit(1)", "")
            if name == "ActivityDetailView.swift":
                # The glass caption on the 集合点 map snippet is one line; the same place wraps in full in the 集合点
                # meta row above it (metaRow uses fixedSize vertical). Exactly this one, inside standaloneMapCard.
                self.assertEqual(content.count(".lineLimit("), 1)
                card = content.split("private func standaloneMapCard(", 1)[1].split("@ViewBuilder private var meetingPointValue", 1)[0]
                self.assertIn("meetingPointValue\n                    .cyText(.meta, weight: .semibold)\n                    .foregroundStyle(CYDS.Tone.text)\n                    .lineLimit(1)", card)
                self.assertIn("metaRow(\"activityParity.header.meetingPoint\") {\n                    meetingPointValue", content)
                self.assertIn("value()\n                .multilineTextAlignment(.trailing)\n                .fixedSize(horizontal: false, vertical: true)", content)
                content = content.replace(card, "")
            for forbidden in ("minimumScaleFactor", ".lineLimit(", "repeatForever", "sensoryFeedback", "accessibilityContrast", "environment(\\.accessibilityReduceMotion"):
                self.assertNotIn(forbidden, content)
            # Any animation must go through the shared reduce-motion resolver.
            for animation in re.finditer(r"withAnimation\(", content):
                self.assertTrue(content[animation.end():].startswith("CYMotion.resolve("), (name, "unresolved withAnimation"))

    def test_source_metadata_is_not_reinterpreted(self):
        source = app("ActivityPresentationComponents.swift")
        self.assertIn("nonempty(summary.addressName) ?? nonempty(summary.address)", source)
        self.assertIn("ActivityPresentation.nonempty(summary.startDate)", source)
        self.assertIn("address != place", source)
        self.assertIn("Text(verbatim:name)", source)
        self.assertNotIn("DateFormatter", source)
        self.assertNotIn("TimeZone(", source)
        # Dates are only re-displayed through the shared card formatter, never parsed here.
        self.assertIn("QuestifyCardText.date(item.startDate, locale: locale, displayTimeZone: timeZone)", source)

    def test_loading_search_pagination_and_map_contracts_remain(self):
        browser = app("ActivityBrowserView.swift")
        for required in ("appliedQuery = keyword", "let operation = generation", "generation == operation", "guard current()", "hasMore = result.count >= 10", "existing.insert($0.id).inserted", "try await reader.activities(page: next, keyword: appliedQuery)"):
            self.assertIn(required, browser)
        detail = app("ActivityDetailView.swift")
        self.assertIn(".task(id:id) { await loads.run { await load() } }", detail)
        self.assertIn(".onDisappear { loads.cancel();", detail)
        self.assertIn("try await reader.activityDetail(id:id)", detail)
        self.assertIn("detail.summary.hasValidCoordinates", detail)
        self.assertIn("try await reader.activityDetail(id:id)", detail)
        self.assertNotIn("Map(", app("ActivityPresentationComponents.swift"))

    def test_no_new_business_actions_or_requests_in_presentation_components(self):
        source = app("ActivityPresentationComponents.swift")
        for forbidden in ("Button", "NavigationLink", "Task", "URLSession", "URLRequest", "@State", "@EnvironmentObject", "payment", "createOrder", "submit"):
            self.assertNotIn(forbidden, source)

    def test_new_copy_is_bilingual_and_available_for_catalog_merge(self):
        additions = json.loads((ROOT / "docs/activity-design-localizations.json").read_text())
        self.assertEqual(len(additions), len({entry["key"] for entry in additions}))
        for entry in additions:
            self.assertTrue(entry["en"].strip())
            self.assertTrue(entry["zh-Hans"].strip())
        catalog = json.loads((ROOT / "Resources/Localizable.xcstrings").read_text())["strings"]
        known = set(catalog) | {entry["key"] for entry in additions}
        for name in ("ActivityBrowserView.swift", "ActivityDetailView.swift", "ActivityPresentationComponents.swift"):
            source = re.sub(r'\.accessibilityIdentifier\("(?:\\.|[^"\\])*"\)|(?:message|action)?[Ii]dentifier: "[^"]*"|\bid: "[^"]*"', "", app(name))
            keys = set(re.findall(r'"((?:activity|registration)\.[A-Za-z0-9.]+)"', source))
            self.assertFalse(keys - known, (name, keys - known))


if __name__ == "__main__":
    unittest.main()
