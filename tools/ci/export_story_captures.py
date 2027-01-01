"""Copy the 20 named StoryRun PNGs from an xcresulttool attachment export."""
import json
from pathlib import Path
import re
import shutil
import sys


def export(raw: Path, destination: Path) -> None:
    expected = set()
    for look in ("stardust", "paper", "survival", "cyber"):
        question = "q-choice-dot" if look in ("stardust", "survival") else "q-choice"
        for page in ("story-open", question, "dice-ready", "story-whole-end", "passport"):
            expected.add(f"A0-{look}-{page}")

    destination.mkdir(parents=True, exist_ok=True)
    for test in json.loads((raw / "manifest.json").read_text()):
        for item in test.get("attachments", []):
            filename = item["exportedFileName"]
            name = item.get("suggestedHumanReadableName") or filename
            # Xcode may append an index and UUID to an attachment name.
            stem = re.sub(r"(?:\.png)?(?:_\d+_[\da-fA-F-]+)?(?:\.png)?$", "", name)
            if stem not in expected:
                continue
            source = raw / Path(filename).name
            with source.open("rb") as stream:
                if stream.read(8) != b"\x89PNG\r\n\x1a\n":
                    raise ValueError(f"Invalid PNG: {name}")
            shutil.copyfile(source, destination / f"{stem}.png")
            expected.remove(stem)
    if expected:
        raise SystemExit("Missing StoryRun captures: " + ", ".join(sorted(expected)))


if __name__ == "__main__":
    export(Path(sys.argv[1]), Path(sys.argv[2]))
