"""QA-589: a picked photo leaves the phone without place, time and device.

`L06PictureFile` draws it new; the new post, a post draft saved by an earlier version, the old square editor, refund
evidence and the scan overlay all go through it. The picture itself is tested in `PostComposeRulesTests` (Swift).
"""
from __future__ import annotations

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


class PicturesLeaveWithoutMetadata(unittest.TestCase):
    def test_a_picked_post_photo_is_always_drawn_new(self) -> None:
        rules = read("CheinUI/Sources/L06Messages/L06PostComposeRules.swift")
        body = rules.split("static func uploadImage(from data: Data)", 1)[1].split("\n    }\n", 1)[0]
        self.assertIn("guard let clean = L06PictureFile.redrawn(data) else { return nil }", body)
        self.assertNotIn("sized(data,", body)

    def test_the_request_checks_once_more(self) -> None:
        live = read("App/CheinDataL06MessagesLive.swift")
        self.assertIn("L06PictureFile.safeToSend(image.data, mimeType: image.mimeType) else { return .invalid }", live)
        self.assertNotIn("bytes: image.data", live)

    def test_the_old_paths_use_the_same_cleaner(self) -> None:
        self.assertNotIn("upload(bytes: selected.bytes", read("App/SquareWorkspaceView.swift"))
        evidence = read("App/MerchantEvidenceSelectionView.swift")
        self.assertEqual(evidence.count("let clean: Data = try await Self.clean(bytes)"), 2)
        self.assertEqual(evidence.count(".importing(clean)"), 2)
        self.assertNotIn(".importing(bytes)", evidence)
        self.assertNotIn("return (data: raw, png: true)", read("App/MPGap/AccountPublish/TemplateScanARViews.swift"))

    def test_videos_go_out_as_a_bare_copy(self) -> None:
        picker = read("App/IMVideoPicker.swift")
        self.assertIn("guard let copy = await L06VideoFile.withoutMetadata(url) else { throw IMVideoFailure.invalid }", picker)
        self.assertIn("FileHandle(forReadingFrom: copy)", picker)
        self.assertNotIn("FileHandle(forReadingFrom: url)", picker)
        chapter = read("App/ProjectEditDetailForms.swift").split("private func uploadChapterVideo(file url: URL", 1)[1].split("\n    @ViewBuilder", 1)[0]
        self.assertIn("await L06VideoFile.withoutMetadata(url)", chapter)
        self.assertNotIn("Data(contentsOf: url)", chapter)

    def test_nothing_of_the_original_is_copied(self) -> None:
        source = read("CheinUI/Sources/L06Messages/L06PictureFile.swift")
        for name in ("CGImageDestinationAddImageFromSource", "CGImageDestinationCopyImageSource", "CGImageDestinationAddImageAndMetadata"):
            self.assertNotIn(name, source)


if __name__ == "__main__":
    unittest.main()
