"""Split the generated shard 04 plan and compare individual XCTest results."""
from pathlib import Path
import json
import re
import sys

TARGET = "QuestifyAppUnitTests"
PLANS = Path("Questify.xcodeproj/xcshareddata/xctestplans")
SHARDS = ("01", "02", "03", "04a", "04b")


def partition(plans):
    # The generator puts each class in exactly three exclusion lists.
    all_classes = set.union(*plans)
    groups = [all_classes - skipped for skipped in plans]
    if len(plans) != 4 or not all(groups) or sum(map(len, groups)) != len(all_classes):
        raise ValueError("Expected a complete, disjoint set of generated AppUnit plans")
    # Interleave names so related suites are spread across both runners.
    original = sorted(groups[3])
    a, b = set(original[::2]), set(original[1::2])
    if not a or not b or a & b or a | b != groups[3]:
        raise ValueError("Incomplete or overlapping shard 04")
    return a, b


def split(shard, directory=PLANS):
    paths = [directory / f"{TARGET}-Shard{i:02}.xctestplan" for i in range(1, 5)]
    plans = [json.loads(path.read_text()) for path in paths]
    skips = []
    for plan in plans:
        target, = plan["testTargets"]
        if target["target"]["name"] != TARGET or target.get("selectedTests"):
            raise ValueError("Unexpected AppUnit plan")
        skips.append(set(target["skippedTests"]))
    a, b = partition(skips)
    keep, other = {"04a": (a, b), "04b": (b, a)}[shard]
    plans[3]["testTargets"][0]["skippedTests"] = sorted(skips[3] | other)
    paths[3].write_text(json.dumps(plans[3], indent=2) + "\n")
    print(f"Shard 04 = {len(a)} + {len(b)} classes, running {shard} ({len(keep)})")


def results(log):
    cases = {}
    pattern = r"Test Case '-\[QuestifyAppUnitTests\.(\w+) (\w+)\]' (passed|failed|skipped)"
    for suite, method, status in re.findall(pattern, log):
        name = f"{suite}.{method}"
        if name in cases and cases[name] != status:
            raise ValueError(f"Conflicting outcomes for {name}")
        cases[name] = status
    return cases


def compare(directory, shards):
    incomplete = False
    for shard in shards:
        print(f"### AppUnit {shard}")
        base, head = [directory / f"{side}-{shard}.json" for side in ("base", "head")]
        if not base.exists() or not head.exists():
            print("缺少基线或分支结果，无法对照。")
            incomplete = True
            continue
        old, new = [json.loads(path.read_text()) for path in (base, head)]
        if not old or not new:
            print("未读到用例结果，无法对照。")
            incomplete = True
            continue
        print(f"基线 {len(old)} 条，分支 {len(new)} 条。下表省略两边均通过的用例。\n")
        print("| 用例 | 基线 | 分支 |\n|---|---|---|")
        for name in sorted(old.keys() | new.keys()):
            before, after = old.get(name, "未记录"), new.get(name, "未记录")
            if before == after == "passed":
                continue
            print(f"| `{name}` | {before} | {after} |")
            if after in {"未记录", "skipped"} or before == "skipped":
                incomplete = True
        print()
    if incomplete:
        raise SystemExit("Incomplete AppUnit comparison")


if __name__ == "__main__":
    command, *args = sys.argv[1:]
    if command == "split":
        split(*args)
    elif command == "record":
        source, destination = map(Path, args)
        cases = results(source.read_text(errors="replace"))
        destination.write_text(json.dumps(cases, sort_keys=True, indent=2))
        if not cases:
            raise SystemExit("No AppUnit results recorded")
    elif command == "compare":
        selected = {part.strip() for part in args[1].split(",")} if args[1] else set()
        compare(Path(args[0]), [s for s in SHARDS if not selected or s[:2] in selected])
    else:
        raise SystemExit("Expected split, record or compare")
