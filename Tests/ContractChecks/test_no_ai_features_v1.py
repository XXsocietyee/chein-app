"""Version 1.0 has no AI features: every way in reads PlayerLaunch.aiFeaturesEnabled, and nothing else switches AI."""
import re
import unittest
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FLAG = "PlayerLaunch.aiFeaturesEnabled"
CREATION = "PlayerLaunch.aiCreationEnabled"

# What leads to an AI feature, and the switch that must stand in front of it (at most `NEAR` characters before).
NEAR = 700
ENTRIES = [
    ("App/PlayExperienceView.swift", "AIGuideToolbarButton(", FLAG),
    ("App/RoamLiveSessionView.swift", "AIGuideToolbarButton(", FLAG),
    ("App/PublicMerchantHomeView.swift", "showsNPCChatSheet = true", FLAG),
    ("App/PublicMerchantHomeView.swift", "MemberMerchantNPCChatSheet(", FLAG),
    ("App/AppSession.swift", "return ShopNPCNodeHost(", "guard " + FLAG),
    ("App/AppSession.swift", "merchantPublicFactory?.chatGrants", FLAG),
    ("App/AppSession.swift", "? runtimeDependencies.shopNPCGrants", FLAG),
    ("App/AppSession.swift", "return factory.publishingAuxiliary(", "guard " + FLAG),
    ("App/AppSession.swift", "return merchantStoreCharacterDestination(", "!" + FLAG),
    ("App/ClubDetailView.swift", "SessionClubAIDesignView(", FLAG),
    ("App/ClubDetailView.swift", "openFromSettings(.aiDesign)", FLAG),
    ("App/ClubDetailR8Mounts.swift", "SessionClubAIDesignView(", FLAG),
    ("App/ClubHomeView.swift", "showingAIDesignSheet = true", FLAG),
    ("App/PublishTabRootView.swift", "SessionAICreationHubView(", CREATION),
    ("App/PublishingModesViews.swift", "SessionAICreationHubView(", CREATION),
    ("App/ProjectEditView.swift", "AISafetyPrecheckStatusSection(", CREATION),
    ("App/MerchantOperationsEditor.swift", '"merchant.assist.title"', FLAG),
    ("App/MerchantOperationsViews.swift", "[.character, .assets]", FLAG),
    ("App/MerchantMarketingView.swift", "return " + FLAG + " && model.homeAccess", FLAG),
    ("App/MerchantMarketingHomeSections.swift", '"merchantOps.marketing.tool.insight"), systemImage', FLAG),
    ("App/MerchantContentViews.swift", '"merchant.content.voice"', FLAG),
    ("App/MerchantContentViews.swift", '"merchant.content.enrollVoice"', FLAG),
    ("App/AINPCReleaseComposition.swift", "grants.server = true", "guard " + FLAG),
    ("App/ShopNPCMicrophonePermission.swift", "requestRecordPermission", "guard " + FLAG),
    ("App/ShopNPCMicrophonePermission.swift", "return ShopNPCPermissionedCapture(", "guard " + FLAG),
    ("App/ShopNPCVoiceProvider.swift", "try AVAudioRecorder(", FLAG),
    ("CheinUI/Sources/L08Clubs/ClubDetail.swift", 'go("club-ai-plan"', "L08Clubs.offersAIPlan"),
    ("CheinUI/Sources/L08Clubs/Chrome.swift", "ClubAIPlanPage(", "offersAIPlan"),
]


@lru_cache(maxsize=None)
def code(path):
    """The source without comment lines, so a mention in a comment proves nothing."""
    return "\n".join("" if line.lstrip().startswith("//") else line for line in (ROOT / path).read_text().splitlines())


def sources():
    for folder in ("App", "Core", "CheinUI/Sources", "CheinHost"):
        for path in sorted((ROOT / folder).rglob("*.swift")):
            name = path.relative_to(ROOT).as_posix()
            if "/DesignFixtures/" not in name:
                yield name


class NoAIFeaturesV1(unittest.TestCase):
    def test_the_flag_is_off_and_creation_needs_it(self):
        launch = code("Core/PlayerLaunch.swift")
        self.assertRegex(launch, r"static let aiFeaturesEnabled = false\b")
        self.assertRegex(launch, r"static let aiCreationEnabled = aiFeaturesEnabled && ")

    def test_every_entry_point_is_behind_the_flag(self):
        for path, entry, gate in ENTRIES:
            text = code(path)
            starts = [m.start() for m in re.finditer(re.escape(entry), text)]
            self.assertTrue(starts, f"{path}: {entry} moved; update ENTRIES")
            for start in starts:
                self.assertIn(gate, text[max(0, start - NEAR):start + len(entry)], f"{path}: {entry}")

    def test_no_new_file_opens_an_ai_page(self):
        pages = r"\b(AIGuideSheet|AIGuideToolbarButton|SessionAICreationHubView|SessionClubAIDesignView|CYClubAIDesignSheet|" \
                r"ShopNPCNodeHost|ShopNPCPermissionedCapture|ShopNPCAVCapture|MemberMerchantNPCChatSheet|MerchantTemplateAssistSheet|ClubAIPlanPage)\("
        known = {path for path, _, _ in ENTRIES}
        found = {name for name in sources() if re.search(pages, code(name))}
        self.assertEqual(found - known, set(), "a new way in needs the flag and a row in ENTRIES")

    def test_there_is_one_switch(self):
        switch = re.compile(r"\b(?:static|public)[^\n=]*\b(?:let|var) (\w*(?:ai|AI)(?:Features?|Creation)?\w*(?:Enabled|IsOn|Allowed|IsOpen))\b")
        found = {(name, m.group(1)) for name in sources() for m in switch.finditer(code(name))
                 if re.search(r"(^ai(?=[A-Z])|AI)", m.group(1))}
        self.assertEqual(found, {("Core/PlayerLaunch.swift", "aiFeaturesEnabled"), ("Core/PlayerLaunch.swift", "aiCreationEnabled")})
        live = code("App/CheinDataL08ClubAdminLive.swift")
        self.assertIn("var offersAIPlan: Bool { PlayerLaunch.aiFeaturesEnabled }", live)

    def test_links_and_addresses_read_the_flag(self):
        self.assertIn("PlayerLaunch.isClosedAIPage(page)", code("App/MPReviewedPageScreen.swift"))
        gate = code("Core/ChinaReviewedRouteCapability.swift").split("func refuseUnwiredChinaProduction(", 1)[1]
        self.assertLess(gate.index("AIFeatureRoutes.refuse(request)"), gate.index("targetsChinaProduction(url)"))
        routes = code("Core/AIFeatureRoutes.swift")
        self.assertIn("enabled: Bool = PlayerLaunch.aiFeaturesEnabled", routes)
        for kept in ("api/ai/npc/chat/data/export", "api/ai/npc/chat/data/delete"):
            self.assertIn(f'"{kept}"', routes)

    def test_own_records_stay_in_settings(self):
        settings = code("App/SettingsView.swift")
        row = settings.index("NPCChatDataReadSettingsEntry(")
        self.assertNotIn(FLAG, settings[max(0, row - NEAR):row])
        # The page people see (CheinUI): for accounts with records, on live data, never by the AI flag.
        page = code("CheinUI/Sources/L15Account/SettingsScreen.swift")
        self.assertLess(page.index("if showsChats {"), page.index('AccountRow(title: C("AI 对话记录"'))
        self.assertIn("return live.isSignedIn && chatRow.shows", page)
        self.assertIn(".onChange(of: deck.layers.isEmpty)", page)
        # The last answer is a yes/no and goes with the account.
        cleared = code("App/DeletedAccountLocalData.swift").split("func clearCaches", 1)[1].split("func remove", 1)[0]
        self.assertIn("NPCChatRecordsAsks.shared.reset(NPCChatRecordsAnswer(defaults: defaults))", cleared)
        sheet = page.split("struct AIHistorySheet", 1)[1].split("enum GovTone", 1)[0]
        self.assertIn("L15SettingsChatModel(source: L15SettingsSource.data?.settingsChats()", sheet)
        live = code("App/CheinDataL15ChatsLive.swift")
        self.assertIn("makeNPCChatDataReadCoordinator()", live)
        self.assertRegex(live, r"case \.deleted:\n[^\n]*Self\.save\(false, session\)[^\n]*\n\s+return \.cleared\n")
        self.assertEqual(live.count("return .cleared"), 1)
        # Settings asks the export address only through the rule in Core.
        self.assertIn("NPCChatRecordsAsks.shared.hasRecords(", live.split("func answer()", 1)[1].split("static func last", 1)[0])
        for source in (page, live, code("CheinUI/Sources/L15Account/L15SettingsChats.swift")):
            self.assertNotIn("aiFeaturesEnabled", source)


if __name__ == "__main__":
    unittest.main()
