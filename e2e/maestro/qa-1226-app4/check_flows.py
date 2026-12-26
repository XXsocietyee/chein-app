#!/usr/bin/env python3
"""Checks the read-only flows of this folder. Usage, from the repository root:
    python3 -I e2e/maestro/qa-1226-app4/check_flows.py [git-ref]
YAML parses; every command and every tap is on the read-only list; every subflow exists; every identifier, text and
page id stands in a Swift source of the ref (default HEAD). It does not show that a text is drawn on a device.
"""
import pathlib, re, subprocess, sys
import yaml

HERE = pathlib.Path(__file__).resolve().parent
REF = sys.argv[1] if len(sys.argv) > 1 else "HEAD"
COMMANDS = {"launchApp", "runFlow", "extendedWaitUntil", "assertVisible", "assertNotVisible", "scrollUntilVisible", "takeScreenshot", "tapOn"}
TAPS = {"tab.home", "tab.roam", "tab.clubs", "tab.posts", "dock.avatar", "dock.channel", "me.settings", "authEntry.gate.agree"}
# Built in code as "tab.\(tab.rawValue)" (CheinUI/Sources/L01Frame/L01Dock.swift).
BUILT = {"tab.home", "tab.roam", "tab.clubs", "tab.posts"}
problems, seen = [], set()

def in_code(text):
    return subprocess.run(["git", "grep", "-qF", text, REF, "--", "App/*.swift", "Core/*.swift", "CheinUI/Sources/*.swift"],
                          capture_output=True).returncode == 0

def look(flow, kind, value):
    if value in ("${TEXT}", "${SHOT}", "${PAGE}") or (kind, value) in seen: return
    seen.add((kind, value))
    if kind == "id" and value in BUILT:
        found = in_code('accessibilityIdentifier("tab.\\(tab.rawValue)")') and in_code("enum CheinTab: String")
    elif kind == "page": found = in_code('id: "' + value.split("?")[0] + '"')
    elif kind == "id": found = in_code('"' + value + '"')
    else: found = in_code('"' + value.replace(".*", "") + ('"' if not value.endswith(".*") else ""))
    print(("ok   " if found else "MISS ") + kind + " " + value)
    if not found: problems.append(f"{flow}: {kind} {value} not in {REF}")

def selector(flow, value):
    if isinstance(value, str): look(flow, "text", value)
    else:
        for key in ("id", "text"):
            if key in value: look(flow, key, value[key])

def commands(path, flow, steps):
    for step in steps:
        name, value = (step, None) if isinstance(step, str) else next(iter(step.items()))
        if name not in COMMANDS: problems.append(f"{flow}: command {name} is not read-only"); continue
        if name == "tapOn":
            if not isinstance(value, dict) or value.get("id") not in TAPS: problems.append(f"{flow}: tap {value} is not allowed")
            selector(flow, value)
        elif name in ("assertVisible", "assertNotVisible"): selector(flow, value)
        elif name == "extendedWaitUntil": selector(flow, value.get("visible") or value["notVisible"])
        elif name == "scrollUntilVisible": selector(flow, value["element"])
        elif name == "launchApp" and (value.get("clearState") or value.get("clearKeychain")): problems.append(f"{flow}: clears the app")
        elif name == "runFlow":
            target = value if isinstance(value, str) else value.get("file")
            if target and not (path.parent / target).is_file(): problems.append(f"{flow}: subflow {target} is missing")
            if isinstance(value, dict):
                env = value.get("env", {})
                if "PAGE" in env: look(flow, "page", env["PAGE"]); look(flow, "text", env["TEXT"])
                commands(path, flow, value.get("commands", []))

files = sorted(HERE.rglob("*.yaml"))
for path in files:
    flow = path.relative_to(HERE).as_posix()
    try: docs = list(yaml.safe_load_all(path.read_text(encoding="utf-8")))
    except yaml.YAMLError as error: problems.append(f"{flow}: {error}"); continue
    if len(docs) != 2 or "appId" not in docs[0] or not isinstance(docs[1], list): problems.append(f"{flow}: not config + commands"); continue
    commands(path, flow, docs[1])
print(f"\n{len(files)} files, {len(seen)} ids, texts and pages, {len(problems)} problem(s)")
print("\n".join(problems))
sys.exit(1 if problems else 0)
