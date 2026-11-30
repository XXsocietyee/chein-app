"""G4-closeout: runnable mirror of CL-01 (OPTTriageClosureTests) and CL-02 (ConditionPackageClosureTests).

There is no Swift toolchain on the docs/CI host, so this re-runs every source-text and absence-check assertion of the two
XCTest files in Python, and checks that each matrix row still cites its test at the right line.

Rows: OWN-OPT-001, OWN-OPT-002, OWN-OPT-003, OWN-OPT-011, OWN-OPT-012, OWN-OPT-013, OWN-OPT-020, OWN-OPT-021,
OWN-OPT-023, OWN-OPT-030, OWN-OPT-031, OWN-OPT-033, OWN-OPT-040, OWN-OPT-041, OWN-OPT-050, OWN-OPT-051, OWN-OPT-053,
OWN-OPT-061, OWN-OPT-070, OWN-OPT-071, OWN-OPT-080, OWN-OPT-081 (CL-01); OWN-D-09, OWN-EXT-01, OWN-EXT-02, OWN-EXT-03,
OWN-EXT-04, OWN-EXT-05, OWN-EXT-06, OWN-EXT-07, OWN-EXT-08, OWN-EXT-09, OWN-EXT-11, OWN-22.1, OWN-22.2, OWN-十三,
OWN-十一, OWN-十四 (CL-02). Docs: docs/parity-g4/closeout.md.
"""
import csv
import importlib.util
import os
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
root = str(ROOT)
CONTRACT_RECORDS = {
    "Core/UnifiedOPT090To092AndEXT01To11ReleaseSignoffContract.swift",
    "Core/Legacy52TicketsAndMP01To21SliceParityContract.swift",
}


def src(p):
    return open(os.path.join(root, p), encoding="utf-8").read()


def hits(pat, excl):
    """`grep -rnE pat App Core` over Swift sources, skipping files `excl` names."""
    r = re.compile(pat)
    out = []
    for d in ("App", "Core"):
        for dp, _, fs in os.walk(os.path.join(root, d)):
            for f in fs:
                if not f.endswith(".swift"):
                    continue
                rel = os.path.relpath(os.path.join(dp, f), root)
                if excl(rel, f):
                    continue
                for i, l in enumerate(open(os.path.join(dp, f), encoding="utf-8").read().split("\n")):
                    if r.search(l):
                        out.append((f"{rel}:{i + 1}", l))
    return sorted(out)


def uo(rel, f):
    return f.startswith("UnifiedOPT")


def uol(rel, f):
    return f.startswith("UnifiedOPT") or f.startswith("Legacy52")


def crx(rel, f):
    return rel in CONTRACT_RECORDS


def run_checks():
    fails = []

    def chk(tag, cond):
        if not cond:
            fails.append(tag)

    def contains(tag, p, s, neg=False):
        try:
            t = src(p)
        except OSError:
            fails.append(f"{tag}: missing {p}")
            return
        if (s in t) == neg:
            fails.append(f"{tag}: {p} {'has' if neg else 'lacks'} {s!r}")

    # OPT-001
    m=src("docs/release/completeness-matrix.md"); s=m.split("## Sources read",1)[1].split("\n## ",1)[0]
    for x in ["3ac970ec20191014b4b9a8779a3a94b961e99c9c","5c2017eef","1ca6d3215beee96afdcdfd300dd9176f2d0ac5b3","capgraph"]: chk("001 "+x, x in s)
    for x in ["### NX-01: owner decisions (21 rows)","`OWN-D-09`","Counts: 21 decisions."]: contains("003","docs/owner-handover/SUPPLEMENT.md",x)
    contains("070","Tests/CoreTests/ContentContractV1Tests.swift","func testRequestIdempotencyVectorSeparatesFactKeyFromFingerprint")
    contains("070","Core/PlayExperienceService.swift",'name: "requestId", value: command.requestID')
    for x in ["static func installReleaseMoneyDerivation(host: String?)","#if DEBUG || TEST"]: contains("071","App/ReviewedAreaSwitch.swift",x)
    for x in ["public enum ReleaseMoneyWriteSwitch","testDerivation","case virtualGoods"]: contains("071","Core/ChinaReviewedRouteCapability.swift",x)
    contains("012","Core/OrderLifecycleCoordinator.swift",'case .refund: return "api/registration/cancel-refund"')
    contains("013","App/MerchantSettlementProgressView.swift","struct MerchantSettlementProgressView")
    for x in ["struct MerchantBusinessHomeView","ledgerRefundPreview"]: contains("013","App/MerchantBusinessViews.swift",x)
    for x in ["struct MerchantHomeView","Source pages/merchant/index order"]: contains("061","App/MerchantHomeView.swift",x)
    for x in ["struct MerchantPredictionInboxView","merchant.predict.title"]: contains("061","App/MerchantPredictionInboxView.swift",x)
    contains("020","App/AppCompositionRoot.swift","api/v1/community/")
    for x in ["api/v1/community/me/enforcements","api/v1/community/notifications","func enforcements(","func notifications("]: contains("021","Core/SquareGovernanceService.swift",x)
    for x in ["struct ProjectEditAutosaveObservation","struct ProjectEditView","observeDraftMutation()"]: contains("030","App/ProjectEditView.swift",x)
    contains("030","Core/ProjectEditCoordinator.swift","func fabuPageModel(")
    contains("031","Core/ProjectEditService.swift","enum PublishFabuPageModel")
    for x in ["func ending(scope: PlaySessionScope, token: String)",'request("api/play/ending"']: contains("031","Core/PlayExperienceService.swift",x)
    contains("031","Core/JourneyNarrativeContracts.swift","api/play/journey/ending")
    c=src("Core/PlayExperienceContracts.swift"); i=c.find("public struct PlayEndingDocument"); chk("031 ending doc",i>=0)
    b=c[i:]; j=b.find("public struct PlayCompanionLeaderboard"); b=b[:j] if j>=0 else b
    chk("031 fragments","public let fragments" in b); chk("031 nosort","sort(" not in b and "reorder" not in b)
    for x in ["assetcenter/earnings","func loadEarnings("]: contains("033","App/WalletCommerceViews.swift",x)
    contains("033","Core/G6CapabilitySource.swift","func authorRevenue(token: String)")
    contains("033","Core/G6CapabilitySource.swift","/api/marketing/revenue/author/mine")
    for x in ["throw PlayExperienceError.unknownResult","One request with no retry."]: contains("040","Core/PlayExperienceService.swift",x)
    contains("040","Core/PlayExperienceService.swift","retryHelp",neg=True)
    for x in ["func reconcileRun(","PlayPausedRecord.reconcile("]: contains("040","Core/PlayExperienceCoordinator.swift",x)
    for x in ["enum PlayLocationMeasurement","static func validate(accuracyMeters:"]: contains("041","Core/PlayDeviceTasks.swift",x)
    for x in ["class OfficialOrganizerConsoleModel","pages/activity/official-organizer"]: contains("051","App/OfficialOrganizerConsoleView.swift",x)
    for x in ["struct OfficialEventDetailView","pages/activity/official-detail/index"]: contains("051","App/OfficialEventDetailView.swift",x)
    for x in ["struct ClubOpsNotifyAudienceRows","pages/club/notify"]: contains("053","App/ClubOpsNotifySections.swift",x)
    for x in ["struct OfficialInboxView","pages/activity/official-inbox/index"]: contains("053","App/OfficialPrivateViews.swift",x)
    contains("080","Core/PublishingAuxiliaryService.swift",'request.path == "api/ai/safety/precheck"')
    contains("081","Core/NPCChatLogDeletion.swift","enum NPCChatLogDeletion"); contains("081","Core/NPCChatData.swift","struct NPCChatData")
    contains("081","Core/NPCChatLogDeletion.swift","api/ai/npc/chat/data/delete"); contains("081","Core/NPCChatData.swift","api/ai/npc/chat/data/export")
    contains("002","docs/release/cb70-gap-register.md","does not re-scan `App/` or `Core/`")
    chk("002 grep "+str(hits("totalLegacyClues|509Defect|legacyClueReview|509条",uo)), not hits("totalLegacyClues|509Defect|legacyClueReview|509条",uo))
    h=hits(r'"/?api/cart/(add|settlement|submit)',uo)
    exp=["Core/ChinaReviewedRouteCapability.swift"]*2+["Core/WalletCommerceSafety.swift","Core/WalletCommerceService.swift","Core/WalletCommerceSyntheticFixtures.swift"]
    chk("011 files "+str([x[0] for x in h]), [x[0].split(":")[0] for x in h]==exp)
    d=dict(h)
    chk("011 safety:323",'"api/cart/settlement"' in d.get("Core/WalletCommerceSafety.swift:323",""))
    chk("011 service:77",'send(path: "api/cart/settlement"' in d.get("Core/WalletCommerceService.swift:77",""))
    chk("011 fixtures:63",'"/api/cart/settlement"' in d.get("Core/WalletCommerceSyntheticFixtures.swift:63",""))
    contains("011","Core/WalletCommerceSafety.swift","never accepts cart mutations")
    h=hits("B-stack|bStack|contentChainSwitch|switchContentChain|flipSurfaceChain|chainMigration",uo); chk("023 "+str(h), not h)
    for x in ["api/v1/community/feeds/","no legacy fallback exists"]: contains("023","Core/SquareService.swift",x)
    h=hits("api/club/membership|会费|duesPlan|membershipFee|ClubDues",uol); chk("050 "+str(h), not h)
    # CL-02
    for p,ex in [("crowdfund|众筹",None),("multiLevel|MultiLevel|多级分销|二级分销|commissionTier|uplineCommission",None),
      ("二创|derivativeLicen|DerivativeLicen|takedownSettlement|TakedownSettlement",None),("RoleRoom|HostTransfer|hostAuthority",None),
      ("JSContext|WKWebView.*engine|import JavaScriptCore",None),("pointsExpire|expiringPoints|积分.*过期|pointsExpiry|PointsExpiry",None),
      ("CRDT|Automerge|openapi/|crowdAdjudicat|CrowdAdjudicat|众裁",None),("getwxbindphone",None),("储值|StoredValueCard|storedValueBalance",None)]:
        h=hits(p,crx); chk("CL02 "+p+" "+str(h[:5]), not h)
    h=[x for x in hits("MKTileOverlay|offlineMap|OfflineMapPack",crx) if not (x[0].startswith("App/SearchMapCanvas.swift:") and re.search(r'Text\("searchMap\.offlineMap"\)',x[1]))]; chk("EXT-02 "+str(h),not h)
    h=[x for x in hits("storedValue|StoredValue|储值",crx) if not re.search(r'(\bstoredValue\b|invalidStoredValue)',x[1])]; chk("EXT-03 "+str(h),not h)
    contains("EXT-04","App/PassMarketViews.swift","@MainActor struct PassMarketHost: View")
    contains("EXT-05","Core/JourneyLoopSource.swift",'JourneyCase(name: .issueReferral, method: "POST", path: "/api/marketing/referral/token"')
    contains("EXT-06","App/PassMembershipViews.swift","@MainActor struct PassMembershipHost: View")
    contains("EXT-06","App/PublisherLifecycleViews.swift","TopicPricingXcx.screen(")
    # flutter
    fl=[]
    for dp,dn,fs in os.walk(root):
        if "/.git" in dp: continue
        fl+= [os.path.join(dp,f) for f in fs if f=="pubspec.yaml" or f.endswith(".dart")]
    chk("D-09 flutter "+str(fl), not fl)
    pm=src("docs/parity/page-map.csv").split("\n")[1:]; pm=[r for r in pm if r]
    chk("D-09 rows>=163", len(pm)>=163)
    for r in pm:
        c=r.split(",",4)
        if len(c)<4 or not c[2] or c[3].split(":")[0] not in ["exists","partial","gated","merged-into","dropped"]: fails.append("D-09 pagemap "+r[:80])

    return fails


OPT_TESTS = "Tests/CoreTests/OPTTriageClosureTests.swift"
CP_TESTS = "Tests/CoreTests/ConditionPackageClosureTests.swift"
CITED_TESTS = {
    **{f"OWN-OPT-{n}": (OPT_TESTS, f"CitesOWNOPT{n}") for n in
       "001 002 003 011 012 013 020 021 023 030 031 033 040 041 050 051 053 061 070 071 080 081".split()},
    "OWN-D-09": (CP_TESTS, "testOWN_D_09_"),
    **{f"OWN-EXT-{n}": (CP_TESTS, f"testOWN_EXT_{n}_") for n in "01 02 03 04 05 06 08 09 11".split()},
    "OWN-EXT-07": ("Tests/CoreTests/OwnerDecisionGuardTests.swift", "testOWND08c"),
}
ROLLUPS = ["OWN-22.1", "OWN-22.2", "OWN-十三", "OWN-十一", "OWN-十四"]


class G4CloseoutCL01CL02Tests(unittest.TestCase):
    def test_cl01_cl02_assertions_hold_on_current_tree(self):
        self.assertEqual(run_checks(), [])

    def test_matrix_rows_are_done_and_cite_their_test_at_the_current_line(self):
        rows = {r["requirement id"]: r for r in csv.DictReader(
            open(ROOT / "docs/release/completeness-matrix.csv", encoding="utf-8", newline=""))}
        for rid, (path, marker) in CITED_TESTS.items():
            with self.subTest(rid):
                self.assertEqual(rows[rid]["status"], "DONE")
                lines = src(path).split("\n")
                want = [i + 1 for i, l in enumerate(lines) if "func " in l and marker in l]
                self.assertEqual(len(want), 1, marker)
                cited = [int(n) for n in re.findall(re.escape(path) + r":(\d+)", rows[rid]["evidence"])]
                self.assertIn(want[0], cited, f"{rid} must cite {path}:{want[0]}")

    def test_rollups_satisfied_under_cl02r(self):
        spec = importlib.util.spec_from_file_location("completeness_rollups", ROOT / "tools/completeness_rollups.py")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        rows = list(csv.DictReader(open(ROOT / "docs/release/completeness-matrix.csv", encoding="utf-8", newline="")))
        report = mod.evaluate(rows)
        for rid in ROLLUPS:
            with self.subTest(rid):
                self.assertEqual(report[rid][2], [], f"{rid} has unsatisfied children")
                self.assertEqual(report[rid][4], "DONE")


if __name__ == "__main__":
    unittest.main()
