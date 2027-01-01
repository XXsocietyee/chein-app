"""Export the A10 attachments alongside the separately validated A0 set."""
import json
from pathlib import Path
import re
import shutil
import sys

LOOKS = ("stardust", "paper", "survival", "cyber")
PAGES = ("station", "q-image", "q-spell", "q-order", "q-match", "q-sorting", "q-story",
         "pet", "pickup", "bag", "chapters", "plain-story", "plain-choice", "ending-tail")


def export(raw, destination):
    remaining = {f"A10-{look}-{page}" for look in LOOKS for page in PAGES}
    destination.mkdir(parents=True, exist_ok=True)
    for test in json.loads((raw / "manifest.json").read_text()):
        for item in test.get("attachments", []):
            filename = item["exportedFileName"]
            name = item.get("suggestedHumanReadableName") or filename
            stem = re.sub(r"(?:\.png)?(?:_\d+_[\da-fA-F-]+)?(?:\.png)?$", "", name)
            if stem not in remaining:
                continue
            source = raw / Path(filename).name
            with source.open("rb") as stream:
                if stream.read(8) != b"\x89PNG\r\n\x1a\n":
                    raise ValueError(f"Invalid PNG: {name}")
            shutil.copyfile(source, destination / f"{stem}.png")
            remaining.remove(stem)
    if remaining:
        raise SystemExit("Missing A10 captures: " + ", ".join(sorted(remaining)))


if __name__ == "__main__":
    export(Path(sys.argv[1]), Path(sys.argv[2]))
