#!/usr/bin/env python3
"""QA-1226: parse every flow in this folder and look up each identifier and visible text it uses.

Usage (from the repository root): python3 -I e2e/maestro/qa-1226/check_flows.py [git-ref ...]
Each id / text must occur in a Swift or .xcstrings file of HEAD or of one of the given refs (e.g. a PR head).
Ids with a ${VAR} part are looked up by their fixed prefix (the code builds them, e.g. "playkit.open." + key).
Texts that are only a ${VAR} are test data and are skipped. Regex texts are reduced to their literal part.
"""
import re, subprocess, sys, pathlib
import yaml

HERE = pathlib.Path(__file__).resolve().parent
REFS = ["HEAD"] + sys.argv[1:]
SELECTOR_KEYS = {"tapOn", "assertVisible", "assertNotVisible"}

def docs(path):
    text = path.read_text(encoding="utf-8")
    return list(yaml.safe_load_all(text))

def walk(node, found):
    if isinstance(node, dict):
        for key, value in node.items():
            if key in SELECTOR_KEYS or key in ("visible", "notVisible"):
                selector(value, found)
            if key in ("below", "above", "childOf"):
                selector(value, found)
            walk(value, found)
    elif isinstance(node, list):
        for item in node:
            walk(item, found)

def env_ids(node, found):
    """Ids and game kinds a flow hands to a subflow through runFlow env (START_ID, AFTER_ID, KIND)."""
    if isinstance(node, dict):
        run = node.get("runFlow")
        if isinstance(run, dict) and isinstance(run.get("env"), dict):
            for key, value in run["env"].items():
                if key.endswith("_ID") and isinstance(value, str) and re.fullmatch(r"[A-Za-z]+(\.[A-Za-z]+)+", value):
                    found.add(("id", value))
                if key == "KIND" and isinstance(value, str):
                    found.add(("kind", value))
        for value in node.values(): env_ids(value, found)
    elif isinstance(node, list):
        for item in node: env_ids(item, found)

def selector(value, found):
    if isinstance(value, str):
        found.add(("text", value))
    elif isinstance(value, dict):
        if isinstance(value.get("id"), str): found.add(("id", value["id"]))
        if isinstance(value.get("text"), str): found.add(("text", value["text"]))

def literal(text):
    # the longest run without regex syntax
    parts = re.split(r"[.*^$?+()\[\]|\\]+", text)
    return max(parts, key=len).strip()

def exists(needle):
    for ref in REFS:
        out = subprocess.run(["git", "grep", "-F", "-l", "-q", needle, ref, "--", "*.swift", "*.xcstrings", "*.txt"],
                             capture_output=True)
        if out.returncode == 0:
            return ref
    return None

def main():
    flows = sorted(HERE.rglob("*.yaml"))
    failures = 0
    for flow in flows:
        try:
            parsed = docs(flow)
        except yaml.YAMLError as error:
            print(f"YAML ERROR {flow.relative_to(HERE)}: {error}"); failures += 1; continue
        if len(parsed) != 2 or not isinstance(parsed[0], dict) or not isinstance(parsed[1], list):
            print(f"SHAPE ERROR {flow.relative_to(HERE)}: expected config + command list"); failures += 1; continue
        found = set()
        walk(parsed[1], found)
        env_ids(parsed[1], found)
        for command in parsed[1]:
            if isinstance(command, dict) and "runFlow" in command:
                target = command["runFlow"] if isinstance(command["runFlow"], str) else command["runFlow"].get("file")
                if target and not (flow.parent / target).exists():
                    print(f"MISSING SUBFLOW {flow.relative_to(HERE)} -> {target}"); failures += 1
        print(f"== {flow.relative_to(HERE)}: YAML ok, {len(parsed[1])} commands, {len(found)} selectors")
        for kind, value in sorted(found):
            if re.fullmatch(r"\$\{[A-Z_]+\}", value):
                print(f"   skip  {kind:4} {value} (test data)"); continue
            needle = value.split("${")[0] if kind == "id" else literal(value.split("${")[0])
            if not needle:
                print(f"   skip  {kind:4} {value}"); continue
            if kind == "kind":
                # a PlayKitScreenKind case: playkit.open.<kind> / playkit.screen.<kind> are built from it
                where = None
                for ref in REFS:
                    src = subprocess.run(["git", "show", f"{ref}:Core/PlayKitScreenContracts.swift"], capture_output=True, text=True).stdout
                    cases = re.search(r"enum PlayKitScreenKind[^{]*\{(.*?)public static", src, re.S)
                    if cases and re.search(rf"\b{re.escape(value)}\b", cases.group(1)): where = ref; break
                print(f"   {'ok   ' if where else 'MISS '}kind {value!r} (PlayKitScreenKind case{' in ' + where if where else ''})")
                if not where: failures += 1
                continue
            where = exists(needle)
            if not where and kind == "id" and "." in needle:
                # built ids such as "playkit.sensor." + kind.rawValue
                prefix = needle.rsplit(".", 1)[0] + "."
                built = exists(f'"{prefix}" +')
                if built:
                    where = built + f" (built: {prefix!r} + name)"
            status = "ok   " if where else "MISS "
            if not where: failures += 1
            print(f"   {status}{kind:4} {value!r} (looked up {needle!r}{' in ' + where if where else ''})")
    print(f"\n{len(flows)} files, {failures} problem(s)")
    return 1 if failures else 0

if __name__ == "__main__":
    sys.exit(main())
