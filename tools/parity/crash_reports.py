#!/usr/bin/env python3
"""Short summary of the CheinHost crash reports of a picture run: which page, the reason, the top frames.

    python3 crash_reports.py <folder with .ips files> [times.txt]

times.txt has one line per opened page, "2026-12-22T22:26:08Z support-requests@steps". A report belongs to the last page
opened before it. An .ips file is one line of JSON (the header) and then the JSON body. A file that can't be read is
named, never skipped silently.
"""
import datetime
import json
import os
import sys


def read_times(path):
    rows = []
    if path and os.path.exists(path):
        for line in open(path, encoding="utf-8"):
            stamp, _, spec = line.strip().partition(" ")
            try:
                at = datetime.datetime.strptime(stamp, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=datetime.timezone.utc)
            except ValueError:
                continue
            rows.append((at, spec))
    return rows


def crash_time(text):
    """captureTime, for example "2026-12-22 22:26:11.4821 +0000"."""
    date, clock, zone = text.split(" ")
    return datetime.datetime.strptime(f"{date} {clock.split('.')[0]} {zone}", "%Y-%m-%d %H:%M:%S %z")


def page_at(rows, at):
    before = [spec for opened, spec in rows if opened <= at]
    return before[-1] if before else "unknown page"


def summary(raw, rows, frames=12):
    body = json.loads(raw.split("\n", 1)[1])
    page = page_at(rows, crash_time(body["captureTime"])) if body.get("captureTime") else "unknown page"
    why = body.get("exception", {})
    lines = [f"### {page}", f"{why.get('type', '?')} {why.get('signal', '')} {body.get('termination', {}).get('indicator', '')}".strip()]
    for notes in body.get("asi", {}).values():
        lines += [f"> {note.strip()}" for note in notes]
    images = body.get("usedImages", [])
    threads = body.get("threads", [])
    index = body.get("faultingThread", 0)
    for frame in (threads[index].get("frames", []) if index < len(threads) else [])[:frames]:
        number = frame.get("imageIndex", -1)
        image = images[number].get("name", "?") if 0 <= number < len(images) else "?"
        where = f" ({frame['sourceFile']}:{frame.get('sourceLine', '?')})" if frame.get("sourceFile") else ""
        lines.append(f"- `{image}` {frame.get('symbol', '?')}{where}")
    return "\n".join(lines)


def main(folder, times=None):
    rows = read_times(times)
    files = sorted(f for f in os.listdir(folder) if f.endswith(".ips"))
    print(f"## Crash reports: {len(files)}")
    for name in files:
        try:
            with open(os.path.join(folder, name), encoding="utf-8") as handle:
                print("\n" + summary(handle.read(), rows))
        except (ValueError, KeyError, IndexError, AttributeError, TypeError) as error:
            print(f"\n### {name}\nnot readable here ({type(error).__name__}), open the file in the artifact")


if __name__ == "__main__":
    main(*sys.argv[1:3])
