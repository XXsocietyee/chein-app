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

    def test_no_shutter_where_the_camera_is_closed(self) -> None:
        self.assertIn("if liveFinder, blocked == nil {\n            shutter", self.page)

    def test_the_permission_is_asked_before_the_camera_opens(self) -> None:
        shoot = between(self.page, "private func shootLive() {", "private func took")
        self.assertLess(shoot.index("L05JourneyCameraAccess.ask()"), shoot.index('state = "cam-denied"'))


class StampAlbum(unittest.TestCase):
    def test_the_collage_keeps_its_place_while_it_reads(self) -> None:
        self.assertIn('.id(showsCollage ? "collage" : shown)', source("AlbumStamps.swift"))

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
