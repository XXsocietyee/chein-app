"""The 收集册 pages with live data (allin-07, 12-26): what a player meets and no unit test can reach in a view."""
import unittest
from pathlib import Path

LANE = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L05Journey"


def source(name: str) -> str:
    return (LANE / name).read_text(encoding="utf-8")


def between(text: str, start: str, end: str) -> str:
    rest = text.split(start, 1)[1]
    return rest.split(end, 1)[0]


class StampCamera(unittest.TestCase):
    def setUp(self) -> None:
        self.page = source("AlbumStamps.swift").split("struct StampCameraPage: View", 1)[1]

    def test_a_live_save_is_sent_once_and_never_cut_off(self) -> None:
        live = between(self.page, "private func armSave() {", "saveTask = Task")
        self.assertIn("guard !liveSave.running else { return }", live)
        self.assertIn("if liveSave.onScreen { l05.back() } else { state = \"normal\" }", live)
        self.assertNotIn("Task.isCancelled", live)

    def test_a_failed_save_says_why(self) -> None:
        live = between(self.page, "private func armSave() {", "saveTask = Task")
        for answer, state in (("noAnswer", "save-error"), ("unconfirmed", "pending"), ("notStored", "save-blocked")):
            with self.subTest(answer):
                self.assertIn(f'case .{answer}:\n                    state = "{state}"', live)
        self.assertIn("refusal = Self.refusalLine(message)", live)

    def test_no_shutter_where_the_camera_is_closed(self) -> None:
        self.assertIn("if liveFinder, blocked == nil {\n            shutter", self.page)

    def test_the_permission_is_asked_before_the_camera_opens(self) -> None:
        shoot = between(self.page, "private func shootLive() {", "private func took")
        self.assertLess(shoot.index("L05JourneyCameraAccess.ask()"), shoot.index('state = "cam-denied"'))


class StampSave(unittest.TestCase):
    """allin2-01: both stamp cameras save through one queue, which finishes a kept create first."""

    ROOT = Path(__file__).resolve().parents[2]

    def test_both_adapters_use_the_saver(self) -> None:
        for name in ("CheinDataL04PassportLive", "CheinDataL05JourneyLive"):
            with self.subTest(name):
                text = (self.ROOT / "App" / f"{name}.swift").read_text(encoding="utf-8")
                self.assertEqual(text.count("RoamStampSaver.shared.save("), 1)
                self.assertNotIn("coordinator.upload()", text)

    def test_the_kept_create_comes_before_the_new_upload(self) -> None:
        core = (self.ROOT / "Core/RetainedImageContracts.swift").read_text(encoding="utf-8")
        run = core.split("private func run(photo: Data", 1)[1]
        self.assertLess(run.index("await first.create()"), run.index("await work.upload()"))
        self.assertIn("scope.destination == .stamp else { return false }", core)

    def test_the_city_stamp_shows_the_reason(self) -> None:
        page = (self.ROOT / "CheinUI/Sources/L04Passport/CityStampPage.swift").read_text(encoding="utf-8")
        self.assertIn("case .failed(let message):\n                failLive(message.isEmpty", page)


class StampAlbum(unittest.TestCase):
    def test_the_collage_keeps_its_place_while_it_reads(self) -> None:
        self.assertIn('.id(showsCollage ? "collage" : shown)', source("AlbumStamps.swift"))

    def test_the_count_is_the_servers(self) -> None:
        page = source("AlbumStamps.swift")
        self.assertIn("total: L05AlbStampPages.count(read: (liveStamps ?? []).count, total: liveTotal)", page)
        self.assertEqual(page.count("liveTotal = (data as? L05StampAlbumData)?.l05StampTotal"), 2)
        app = (LANE.parents[2] / "App/CheinDataL05JourneyLive.swift").read_text(encoding="utf-8")
        self.assertIn("l05StampTotal = result.total", app)

    def test_no_sample_photo_for_a_live_stamp(self) -> None:
        text = source("AlbumStamps.swift")
        self.assertEqual(text.count("L05AlbPerf(picture: stamp.remote)"), 2)
        self.assertNotIn("stamp.picture", text)


class ObjectCards(unittest.TestCase):
    def test_a_failed_read_has_a_retry(self) -> None:
        error = between(source("AlbumObjects.swift"), 'case "error":', 'case "loading":')
        self.assertIn("action: live ? { retry() } : nil", error)
        self.assertIn('detail: live ? nil : CheinCopy(zh: "正在返回…"', error)


class LoadingFirst(unittest.TestCase):
    def test_the_three_pages_draw_the_shown_state(self) -> None:
        for name in ("AlbumBadges.swift", "AlbumStamps.swift", "AlbumObjects.swift"):
            with self.subTest(name):
                self.assertIn("private var stateBody: some View {\n        switch shown {", source(name))


if __name__ == "__main__":
    unittest.main()
