"""Places and routes with live data (ui-1 allin-04, 12-26). Source checks: Swift cannot be built here."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


class PoiChallenge(unittest.TestCase):
    PAGE = "CheinUI/Sources/L20Play/Poi.swift"
    LIVE = "CheinUI/Sources/L20Play/L20PoiLive.swift"

    def test_retry_is_not_cancelled_by_its_own_skeleton(self):
        box = part(read(self.PAGE), "private func failure(system:", "private func retryFailed()")
        self.assertIn("if data == nil { cancelRetry() }", box)
        self.assertNotIn(".onDisappear { cancelRetry() }", box)

    def test_only_the_servers_verdict_marks_the_option_wrong(self):
        quiz = part(read(self.LIVE), "struct L20PoiLiveQuiz: View", "#if os(iOS)")
        self.assertIn(".onChange(of: live.wrongAnswers)", quiz)
        self.assertNotIn(".onChange(of: live.note)", quiz)
        page = read(self.PAGE)
        self.assertEqual(page.count("live.wrongAnswers += 1"), 1)
        self.assertIn("live.wrongAnswers += 1", part(page, "case .rejected(let message):", "case .retakePhoto"))

    def test_a_finished_place_is_not_read_again(self):
        task = part(read(self.PAGE), '.task(id: session.params["poiId"] ?? "")', "// MARK: - Live")
        self.assertIn("L20PoiLiveRule.keepsFinished(state: session.state, loaded: live.loadedID, wanted: poiID)", task)

    def test_a_refused_camera_says_so(self):
        photo = part(read(self.LIVE), "struct L20PoiLivePhoto: View", "/// Live quiz")
        self.assertIn("if allowed { showingCamera = true } else { cameraDenied = true }", photo)
        self.assertEqual(photo.count("showingCamera = true"), 1)
        self.assertIn("UIApplication.openSettingsURLString", photo)

    def test_no_location_is_not_called_too_far(self):
        nowhere = part(read(self.PAGE), "case .tooFar(.none, let message):", "case .tooFar(.some(let gap), _):")
        self.assertIn("live.note = message", nowhere)
        self.assertNotIn('setState("too-far")', nowhere)


class PlaceDetail(unittest.TestCase):
    PARTS = "CheinUI/Sources/L03RoamLive/POIDetailLiveParts.swift"

    def test_a_failed_check_in_goes_out_on_the_open_attempt(self):
        rows = part(read(self.PARTS), "@ViewBuilder private func failureRow(", "private func errorRow(")
        # Every 重试 goes through `again()`, which arms 重新核验 while an attempt is open.
        self.assertEqual(rows.count("progress.retry()"), 1)
        self.assertEqual(rows.count("{ again() }"), 3)
        self.assertIn("if L03CheckInAgain.reusesOpenAttempt(snap) { progress.armReverify() }", read(self.PARTS))
        # The app's model refuses a plain check-in while a record is open.
        model = part(read("App/RoamPOIActions.swift"), "private func openAttempt(", "private func applyReceipt(")
        self.assertIn("} else if existing != nil {\n            return .blocked", model)

    def test_a_refused_photo_is_taken_again(self):
        parts = read(self.PARTS)
        refused = part(parts, "case .photoRejected(let message) where needsPhoto", "case .rejected(let message), .photoRejected(let message):")
        self.assertIn('photo = ""', refused)
        self.assertIn("open(.photo)", refused)
        self.assertIn('if case .photoRejected? = next { photo = "" }', parts)
        app = read("App/CheinDataL03PlaceDetailPartsLive.swift")
        self.assertIn("photoRefusals.contains(message) ? .photoRejected(message) : .rejected(message)", app)
        # The words are the server's: each stands in the journal's refusal list.
        known = part(read("Core/MPGap/PlayRoam/PlayRoamRound2Models.swift"), "public static let prewriteRejections", "]")
        for words in ("请上传拍照打卡照片", "照片地址不合法，请重新上传"):
            self.assertIn(words, app)
            self.assertIn(words, known)

    def test_coming_back_keeps_the_place_and_offers_the_review(self):
        page = read("CheinUI/Sources/L03RoamLive/POIDetailLiveView.swift")
        load = part(page, "private func load() async {", "/// 查询当前状态")
        self.assertIn("if case .failed = result, loadedPlace != nil { return }", load)
        self.assertIn("if finishedNow { extras?.load() }", load)
        shop = part(page, "private func loadMerchant() async {", "private func back()")
        self.assertIn("if result == .failed, loadedMerchant?.id == id { return }", shop)
        self.assertIn("if next == .done || next == .already { finished() }", read(self.PARTS))

    def test_the_parts_belong_to_the_signed_in_account(self):
        adopt = part(read("CheinUI/Sources/L03RoamLive/POIDetailLiveView.swift"), "private func adoptParts(", "private func loadMerchant()")
        self.assertIn("guard partsFor != place.id || partsViewer != viewer else { return }", adopt)
        self.assertIn("CheinSafety.data?.viewerID", adopt)


class LargestText(unittest.TestCase):
    def test_list_rows_and_figures_are_not_cut(self):
        kit = read("CheinUI/Sources/L03RoamLive/L03R4Kit.swift")
        row = part(kit, "struct L03R4Row: View {", "struct L03R4RowStyle")
        self.assertEqual(row.count(".lineLimit(large ? nil : 2)"), 2)
        self.assertIn("if large, checked == nil, let value {", row)
        stats = part(kit, "struct L03R4Stats: View {", "struct L03R4Section")
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading", stats)


class RoamNearby(unittest.TestCase):
    PAGE = "CheinUI/Sources/L03RoamLive/RoamNearbyView.swift"

    def test_a_cut_off_read_and_the_sign_in_box_are_read_again(self):
        page = read(self.PAGE)
        self.assertIn("guard !liveStarted || L03NearbyRule.readsOnReturn(mode: mode, signedIn: data.isSignedIn) else { return }", page)
        self.assertNotIn("guard isLive, !liveStarted else { return }", page)
        self.assertIn("if located || data.locationAllowed { await loadLive() }", page)
        self.assertIn('guard phase == .active, isLive, mode == "no-permission"', page)

    def test_a_failed_read_is_never_shown_as_empty(self):
        page = read(self.PAGE)
        self.assertIn(".disabled(isLive && !L03NearbyRule.answered(mode: mode))", part(page, "private var modeSwitch", "private func modeButton("))
        self.assertIn('if shown == "loading" || (isLive && !L03NearbyRule.answered(mode: mode))', part(page, "private var stripHeader", "private var strip:"))
        self.assertIn('} else if isLive && shown == "no-permission" {', page)

    def test_live_teams_show_their_own_members_and_counts(self):
        page = read(self.PAGE)
        self.assertIn("faces: isLive ? (liveTeam(team.id)?.faces ?? []) :", page)
        app = read("App/CheinDataL03RoamLiveLive.swift")
        self.assertIn("joined: team.reportedJoinedCount,", app)
        self.assertIn("seats: team.reportedMaxMembers", app)

    def test_the_note_to_the_captain_is_sent(self):
        self.assertIn("data.applyToTeam(id: team.id, note: note)", read(self.PAGE))
        app = read("App/CheinDataL03RoamLiveLive.swift")
        self.assertIn("coordinator.prepare(action, note: note.isEmpty ? nil : note)", app)
        self.assertIn('body["message"] = trimmed', read("Core/NearbyTeamService.swift"))

    def test_no_answer_is_not_called_a_failure(self):
        app = read("App/CheinDataL03RoamLiveLive.swift")
        self.assertIn('coordinator.uncertain ? text("nearby.unknown") : ""', app)
        self.assertNotIn(".failed(message: coordinator.serverMessage)", app)
        self.assertIn('"nearby.unknown": {', read("Resources/Localizable.xcstrings"))

    def test_a_team_sheet_closes_when_its_team_is_gone(self):
        self.assertIn("if let id = sheet?.teamID, liveTeam(id) == nil { sheet = nil }", read(self.PAGE))


class OfficialRoutes(unittest.TestCase):
    PAGE = "CheinUI/Sources/L03RoamLive/OfficialViews.swift"

    def test_routes_and_topics_are_told_apart_by_the_row(self):
        page = read(self.PAGE)
        self.assertNotIn("liveTopics.contains(", page)
        self.assertIn("liveTopics = plan.topics.map { L03Wire.official($0) }", page)
        self.assertIn("liveRoutes = plan.routes.map { L03Wire.official($0) }", page)

    def test_a_cut_off_pull_keeps_the_list(self):
        load = part(read(self.PAGE), "private func loadLive(refreshing:", "private var showsHunt")
        self.assertIn('if liveRoutes == nil { mode = L03CutRead.mode(left: Task.isCancelled) }', load)


class PlaceCard(unittest.TestCase):
    def test_a_saved_place_is_never_taken_out_by_a_tap_on_save(self):
        card = read("CheinUI/Sources/L03RoamLive/PlaceCardSheet.swift")
        self.assertIn(".task { await loadFavourite() }", card)
        toggle = part(card, "private func toggleFavourite() {", "// MARK: 步行")
        self.assertLess(toggle.index("if !favouritedKnown {"), toggle.index("try await data.toggle(poiID: poi)"))
        self.assertIn("favouritedKnown = poi == nil || params[Key.favourited] != nil", read("CheinUI/Sources/L03RoamLive/PlaceCardModel.swift"))


if __name__ == "__main__":
    unittest.main()
