#!/usr/bin/env python3
"""check_native_rules.py — contract check for NATIVE-RULES.md (Questify / 城瘾 iOS app).

Scans Swift files under the given paths and reports, per rule, a count plus file:line
locations. Heuristic and static: a hit is a lead to open, not a proven violation. The
rulebook (NATIVE-RULES.md §5) explains each check and its allowed exceptions.

Usage
  python3 check_native_rules.py PATH [PATH ...]                 # JSON summary to stdout
  python3 check_native_rules.py PATH ... --text                  # human-readable table
  python3 check_native_rules.py PATH ... --write-baseline b.json # record current counts
  python3 check_native_rules.py PATH ... --baseline b.json       # ratchet: exit 1 if any count rose
  options: --max-locations N (per rule in JSON, default 200; 0 = all)
           --token-path SUBSTR (repeatable; files whose path contains SUBSTR may define colours)
           --allow-file PATH (repeatable; skip a file entirely, e.g. generated code)

Escape hatch: append `// native-ok: <reason>` to a line (or the line above it) to exempt it.
Every exemption is counted under `exemptions` so reviewers can see them.

Exit codes: 0 ok, 1 ratchet failure (a ratcheted count increased), 2 usage error.
Python 3.8+, standard library only.
"""
import argparse
import json
import os
import re
import sys

# --------------------------------------------------------------------------------------
# Rule catalogue. `ratchet: True` rules are violations the baseline must never grow.
# `ratchet: False` rules are adoption metrics (we want them to grow) or context counts.
# --------------------------------------------------------------------------------------
RULES = {
    "fixed_font_size": {
        "ratchet": True, "rule": "R4 typography",
        "desc": "Fixed point size: .system(size:), Font.system(size:), .custom(_, size:) without relativeTo:, UIFont.systemFont(ofSize:)",
    },
    "hidden_nav_bar": {
        "ratchet": True, "rule": "R1 navigation",
        "desc": ".navigationBarHidden(true) / .toolbar(.hidden, for: .navigationBar) / .toolbarVisibility(.hidden, for: .navigationBar)",
    },
    "back_button_hidden": {
        "ratchet": True, "rule": "R1 navigation",
        "desc": ".navigationBarBackButtonHidden(true) (system back replaced)",
    },
    "hand_close_button": {
        "ratchet": True, "rule": "R3 sheets",
        "desc": "xmark symbol inside a button that is not inside .toolbar/ToolbarItem",
    },
    "custom_back_button": {
        "ratchet": True, "rule": "R1 navigation",
        "desc": "chevron.left / chevron.backward / arrow.left symbol inside a button (hand-made back)",
    },
    "geometry_reader": {
        "ratchet": True, "rule": "R6 layout",
        "desc": "GeometryReader (use containerRelativeFrame / Layout / ViewThatFits / onGeometryChange)",
    },
    "glass_in_content": {
        "ratchet": True, "rule": "R5 Liquid Glass",
        "desc": ".glassEffect inside List / ScrollView / Lazy stack / ForEach / Section content (heuristic)",
    },
    "tap_gesture_not_button": {
        "ratchet": True, "rule": "R12 accessibility",
        "desc": ".onTapGesture without .accessibilityAddTraits(.isButton) nearby (should usually be a Button)",
    },
    "hardcoded_color": {
        "ratchet": True, "rule": "R7 colour",
        "desc": "Color(red:) / Color(.sRGB, red:) / Color(0x..) / hex: 0xRRGGBB / UIColor(red:) / \"#RRGGBB\" outside design-token files",
    },
    "fixed_text_height": {
        "ratchet": True, "rule": "R4 typography",
        "desc": ".frame(height: <literal>) applied to Text/Label/TextField/Button (clips at large Dynamic Type)",
    },
    "ui_sound": {
        "ratchet": True, "rule": "R11 haptics, no sound",
        "desc": "AudioServicesPlaySystemSound / AVAudioPlayer / SystemSoundID (owner: no UI sounds)",
    },
    "screen_bounds": {
        "ratchet": True, "rule": "R6 layout",
        "desc": "UIScreen.main / UIScreen.main.bounds (screen, not window/size class)",
    },
    # ---- adoption / context metrics (not ratcheted) ----
    "zstack": {"ratchet": False, "rule": "context", "desc": "ZStack count (context: hand-positioned layouts)"},
    "glass_effect_total": {"ratchet": False, "rule": "context", "desc": "all .glassEffect / GlassEffectContainer uses"},
    "glass_button_style": {"ratchet": False, "rule": "adoption", "desc": ".buttonStyle(.glass / .glassProminent)"},
    "zoom_transition": {"ratchet": False, "rule": "adoption", "desc": ".navigationTransition(.zoom"},
    "tipkit": {"ratchet": False, "rule": "adoption", "desc": "TipKit: import TipKit / TipView / .popoverTip"},
    "sensory_feedback": {"ratchet": False, "rule": "adoption", "desc": ".sensoryFeedback"},
    "swift_charts": {"ratchet": False, "rule": "adoption", "desc": "import Charts / Chart {"},
    "content_unavailable": {"ratchet": False, "rule": "adoption", "desc": "ContentUnavailableView"},
    "toolbar_placements": {"ratchet": False, "rule": "adoption", "desc": "ToolbarItem(placement: .cancellationAction/.confirmationAction/.topBarLeading/.topBarTrailing)"},
    "dynamic_type_scaled": {"ratchet": False, "rule": "adoption", "desc": "@ScaledMetric / relativeTo: (scaled custom metrics)"},
}

SWIFT_EXT = ".swift"
DEFAULT_TOKEN_PATHS = ["/CheinDesign/", "/DesignSystem/", "/Theme/", "Tokens", "Palette"]
EXEMPT_MARK = "native-ok:"

RE = {
    "font_fixed": re.compile(r"(?:\.system\(\s*size\s*:|Font\.system\(\s*size\s*:|UIFont\.systemFont\(\s*ofSize\s*:|UIFont\(name:[^)]*size\s*:)"),
    "font_custom": re.compile(r"\.custom\(\s*[^,()]+,\s*(?:fixedSize\s*:|size\s*:)"),
    "relative_to": re.compile(r"relativeTo\s*:"),
    "nav_hidden": re.compile(r"\.navigationBarHidden\(\s*true\s*\)|\.toolbar\(\s*\.hidden\s*,\s*for:\s*\.navigationBar|\.toolbarVisibility\(\s*\.hidden\s*,\s*for:\s*\.navigationBar|\.cheinHidesSystemBar\b"),
    "back_hidden": re.compile(r"\.navigationBarBackButtonHidden\(\s*(?:true)?\s*\)|\.cheinHidesSystemBack\b"),
    "xmark": re.compile(r"\"xmark(?:\.circle(?:\.fill)?)?\""),
    "back_sym": re.compile(r"\"(?:chevron\.left|chevron\.backward|arrow\.left|arrow\.backward|chevron\.left\.circle(?:\.fill)?|chevron\.backward\.circle(?:\.fill)?)\""),
    "button_call": re.compile(r"\b\w*Button\w*\s*\(|\bButton\s*\{|\.onTapGesture"),
    "geometry": re.compile(r"\bGeometryReader\b"),
    "glass": re.compile(r"\.glassEffect\s*\(|\bGlassEffectContainer\b"),
    "glass_mod": re.compile(r"\.glassEffect\s*\("),
    "tap": re.compile(r"\.onTapGesture\b"),
    "button_trait": re.compile(r"accessibilityAddTraits\(\s*\.isButton|accessibilityAction|\.accessibilityRepresentation|accessibilityHidden\(\s*true"),
    "color": re.compile(
        r"Color\(\s*red\s*:|Color\(\s*\.sRGB\s*,\s*red\s*:|Color\(\s*\.displayP3\s*,\s*red\s*:|Color\(\s*0x[0-9A-Fa-f]{6}"
        r"|\b(?:hex|rgb)\s*:\s*0x[0-9A-Fa-f]{6}|UIColor\(\s*red\s*:|\"#[0-9A-Fa-f]{6}(?:[0-9A-Fa-f]{2})?\"|Color\(\s*hex\s*:"),
    "frame_height": re.compile(r"\.frame\([^)]*(?<![A-Za-z])height\s*:\s*\d+(?:\.\d+)?\s*[,)]"),
    "text_base": re.compile(r"^\s*(?:Text|Label|TextField|SecureField|TextEditor)\s*\(|\bText\([^)]*\)\s*\.|\bLabel\("),
    "sound": re.compile(r"AudioServicesPlay(?:Alert|System)Sound|\bAVAudioPlayer\b|\bSystemSoundID\b"),
    "screen": re.compile(r"UIScreen\.main\b"),
    "zstack": re.compile(r"\bZStack\b"),
    "glass_style": re.compile(r"\.buttonStyle\(\s*\.glass(?:Prominent)?\b"),
    "zoom": re.compile(r"\.navigationTransition\(\s*\.zoom"),
    "tipkit": re.compile(r"^\s*import\s+TipKit\b|\bTipView\s*\(|\.popoverTip\s*\("),
    "sensory": re.compile(r"\.sensoryFeedback\s*\("),
    "charts": re.compile(r"^\s*import\s+Charts\b|\bChart\s*\{|\bChart\s*\("),
    "cuv": re.compile(r"\bContentUnavailableView\b"),
    "tb_place": re.compile(r"placement\s*:\s*\.(?:cancellationAction|confirmationAction|topBarLeading|topBarTrailing|primaryAction|destructiveAction)"),
    "scaled": re.compile(r"@ScaledMetric\b|relativeTo\s*:"),
}

TOOLBAR_CTX = re.compile(r"\.toolbar\b|ToolbarItem|ToolbarItemGroup|ToolbarSpacer")
CONTENT_CTX = re.compile(r"\bList\b|\bScrollView\b|\bLazyVStack\b|\bLazyHStack\b|\bLazyVGrid\b|\bLazyHGrid\b|\bForEach\b|\bSection\b|\bGrid\b")
CLOSE_INTENT = re.compile(r"dismiss|[Cc]lose|[Cc]ancel|关闭|取消|=\s*nil|[Cc]lear|finish|[Ee]xit")
BACK_INTENT = re.compile(r"dismiss|[Bb]ack\b|goBack|\bpop|返回|上一步|leave|[Cc]lose|[Ee]xit|navigate\(\s*\.back|path\.removeLast")
BUTTON_CTX = re.compile(r"\bButton\b|\w+Button\b|\.onTapGesture|Menu\b")


def strip_line(line, state):
    """Remove string-literal contents and // comments; track /* */ and \"\"\" across lines.
    Returns (code_with_strings_blanked, raw_strings_kept_line).
    `state` is a dict with keys in_block_comment, in_multiline_string."""
    out = []
    i, n = 0, len(line)
    while i < n:
        if state["in_block_comment"]:
            j = line.find("*/", i)
            if j < 0:
                return "".join(out)
            state["in_block_comment"] = False
            i = j + 2
            continue
        if state["in_ml_string"]:
            j = line.find('"""', i)
            if j < 0:
                return "".join(out)
            state["in_ml_string"] = False
            out.append('""')
            i = j + 3
            continue
        c = line[i]
        if line.startswith("//", i):
            break
        if line.startswith("/*", i):
            state["in_block_comment"] = True
            i += 2
            continue
        if line.startswith('"""', i):
            state["in_ml_string"] = True
            i += 3
            continue
        if c == '"':
            # single-line string; keep quotes, blank contents except keep them for symbol detection
            j = i + 1
            buf = []
            while j < n:
                if line[j] == "\\":
                    buf.append(line[j:j + 2])
                    j += 2
                    continue
                if line[j] == '"':
                    break
                buf.append(line[j])
                j += 1
            # keep content (symbol names live in strings) but neutralise braces
            content = "".join(buf).replace("{", "(").replace("}", ")")
            out.append('"' + content + '"')
            i = j + 1
            continue
        out.append(c)
        i += 1
    return "".join(out)


class FileScan:
    def __init__(self, path, rel):
        self.path = path
        self.rel = rel
        with open(path, encoding="utf-8", errors="replace") as fh:
            self.raw = fh.read().splitlines()
        state = {"in_block_comment": False, "in_ml_string": False}
        self.code = [strip_line(l, state) for l in self.raw]
        # enclosing-context labels for each line (text that opened each enclosing brace)
        self.ctx = []
        stack = []
        prev_nonblank = ""
        for code in self.code:
            line_ctx = list(stack)
            seg_start = 0
            for k, ch in enumerate(code):
                if ch == "{":
                    label = code[seg_start:k].strip()
                    if not label:
                        label = prev_nonblank.strip()
                    stack.append(label[-160:])
                    line_ctx.append(label[-160:])
                    seg_start = k + 1
                elif ch == "}":
                    if stack:
                        stack.pop()
                    seg_start = k + 1
            if code.strip():
                prev_nonblank = code
            # contexts opened on this line apply to this line too (e.g. `Button { Image(..xmark..) }`)
            self.ctx.append(line_ctx)

    def exempt(self, i):
        if EXEMPT_MARK in self.raw[i]:
            return True
        return i > 0 and EXEMPT_MARK in self.raw[i - 1] and self.raw[i - 1].strip().startswith("//")

    def in_ctx(self, i, pattern):
        return any(pattern.search(lbl) for lbl in self.ctx[i])

    def chain_base(self, i):
        """Walk up a modifier chain (lines starting with '.') to the base expression line."""
        j = i
        steps = 0
        while j > 0 and self.code[j].lstrip().startswith(".") and steps < 25:
            j -= 1
            steps += 1
        return self.code[j]

    def window(self, i, before=8, after=8):
        lo, hi = max(0, i - before), min(len(self.code), i + after + 1)
        return "\n".join(self.code[lo:hi])


def scan_file(fs, is_token_file, results, exemptions):
    def hit(rule, i):
        if fs.exempt(i):
            exemptions[rule] = exemptions.get(rule, 0) + 1
            return
        results[rule].append("%s:%d" % (fs.rel, i + 1))

    for i, code in enumerate(fs.code):
        if not code.strip():
            continue
        # R4 fixed fonts
        n_fixed = len(RE["font_fixed"].findall(code))
        if RE["font_custom"].search(code) and not RE["relative_to"].search(code):
            n_fixed += 1
        for _ in range(n_fixed):
            hit("fixed_font_size", i)
        if RE["nav_hidden"].search(code):
            hit("hidden_nav_bar", i)
        if RE["back_hidden"].search(code) and ("navigationBarBackButtonHidden" not in code or "false" not in code.split("navigationBarBackButtonHidden", 1)[1][:12]):
            hit("back_button_hidden", i)
        if RE["xmark"].search(code):
            in_button = RE["button_call"].search(code) or fs.in_ctx(i, BUTTON_CTX) or RE["button_call"].search("\n".join(fs.code[max(0, i - 3):i]))
            if in_button and not fs.in_ctx(i, TOOLBAR_CTX) and CLOSE_INTENT.search(fs.window(i, 6, 4)):
                hit("hand_close_button", i)
        if RE["back_sym"].search(code):
            in_button = RE["button_call"].search(code) or fs.in_ctx(i, BUTTON_CTX) or RE["button_call"].search("\n".join(fs.code[max(0, i - 3):i]))
            if in_button and BACK_INTENT.search(fs.window(i, 6, 4)):
                hit("custom_back_button", i)
        if RE["geometry"].search(code):
            hit("geometry_reader", i)
        if RE["glass_mod"].search(code):
            if fs.in_ctx(i, CONTENT_CTX) and not fs.in_ctx(i, TOOLBAR_CTX):
                hit("glass_in_content", i)
        if RE["tap"].search(code):
            if not RE["button_trait"].search(fs.window(i, 6, 8)):
                hit("tap_gesture_not_button", i)
        if not is_token_file:
            for _ in RE["color"].findall(code):
                hit("hardcoded_color", i)
        if RE["frame_height"].search(code):
            head = code.split(".frame(", 1)[0]
            base = head if RE["text_base"].search(head) else fs.chain_base(i)
            if RE["text_base"].search(base):
                hit("fixed_text_height", i)
        if RE["sound"].search(code):
            hit("ui_sound", i)
        if RE["screen"].search(code):
            hit("screen_bounds", i)
        # adoption / context metrics
        for rule, key in (("zstack", "zstack"), ("glass_effect_total", "glass"), ("glass_button_style", "glass_style"),
                          ("zoom_transition", "zoom"), ("tipkit", "tipkit"), ("sensory_feedback", "sensory"),
                          ("swift_charts", "charts"), ("content_unavailable", "cuv"),
                          ("toolbar_placements", "tb_place"), ("dynamic_type_scaled", "scaled")):
            for _ in RE[key].findall(code):
                results[rule].append("%s:%d" % (fs.rel, i + 1))


def iter_swift(paths, allow_files):
    allow = {os.path.abspath(p) for p in allow_files}
    for root in paths:
        root = os.path.abspath(os.path.expanduser(root))
        if os.path.isfile(root):
            if root.endswith(SWIFT_EXT) and root not in allow:
                yield root, os.path.basename(root)
            continue
        base = os.path.dirname(root)
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if not d.startswith(".") and d not in ("build", "DerivedData", ".build", "Pods")]
            for fn in sorted(filenames):
                if fn.endswith(SWIFT_EXT):
                    full = os.path.join(dirpath, fn)
                    if full in allow:
                        continue
                    yield full, os.path.relpath(full, base)


def main(argv=None):
    ap = argparse.ArgumentParser(description="Native-rules contract check for SwiftUI sources.")
    ap.add_argument("paths", nargs="+")
    ap.add_argument("--baseline", help="JSON from --write-baseline; exit 1 if any ratcheted count increased")
    ap.add_argument("--write-baseline", help="write current counts to this JSON file")
    ap.add_argument("--text", action="store_true", help="print a human-readable table instead of JSON")
    ap.add_argument("--max-locations", type=int, default=200)
    ap.add_argument("--token-path", action="append", default=None,
                    help="path substring marking design-token files (default: %s)" % DEFAULT_TOKEN_PATHS)
    ap.add_argument("--allow-file", action="append", default=[])
    args = ap.parse_args(argv)

    token_paths = args.token_path or DEFAULT_TOKEN_PATHS
    results = {k: [] for k in RULES}
    exemptions = {}
    files = 0
    per_path = {}
    for full, rel in iter_swift(args.paths, args.allow_file):
        files += 1
        fs = FileScan(full, rel)
        is_token = any(t in full for t in token_paths)
        before = {k: len(v) for k, v in results.items()}
        scan_file(fs, is_token, results, exemptions)
        top = rel.split(os.sep)[0]
        agg = per_path.setdefault(top, {k: 0 for k in RULES})
        for k in RULES:
            agg[k] += len(results[k]) - before[k]

    counts = {k: len(v) for k, v in results.items()}
    # hotspot files per ratcheted rule
    hotspots = {}
    for k, locs in results.items():
        if not RULES[k]["ratchet"]:
            continue
        byfile = {}
        for loc in locs:
            f = loc.rsplit(":", 1)[0]
            byfile[f] = byfile.get(f, 0) + 1
        hotspots[k] = sorted(byfile.items(), key=lambda kv: -kv[1])[:5]

    summary = {
        "tool": "check_native_rules.py",
        "paths": args.paths,
        "files_scanned": files,
        "violations": {k: counts[k] for k in RULES if RULES[k]["ratchet"]},
        "violations_total": sum(counts[k] for k in RULES if RULES[k]["ratchet"]),
        "adoption": {k: counts[k] for k in RULES if not RULES[k]["ratchet"]},
        "by_top_level_path": per_path,
        "exemptions": exemptions,
        "hotspots": hotspots,
        "rules": {k: {"rule": v["rule"], "ratchet": v["ratchet"], "desc": v["desc"]} for k, v in RULES.items()},
        "locations": {k: (v if args.max_locations == 0 else v[:args.max_locations])
                      for k, v in results.items() if RULES[k]["ratchet"]},
    }

    status = 0
    if args.baseline:
        try:
            with open(args.baseline) as fh:
                base = json.load(fh)
        except (OSError, ValueError) as e:
            print("cannot read baseline: %s" % e, file=sys.stderr)
            return 2
        base_v = base.get("violations", base)
        regress = {}
        for k in RULES:
            if RULES[k]["ratchet"] and k in base_v and counts[k] > base_v[k]:
                regress[k] = {"baseline": base_v[k], "now": counts[k], "delta": counts[k] - base_v[k]}
        improved = {k: {"baseline": base_v[k], "now": counts[k]} for k in RULES
                    if RULES[k]["ratchet"] and k in base_v and counts[k] < base_v[k]}
        summary["ratchet"] = {"baseline": args.baseline, "regressions": regress, "improvements": improved,
                              "result": "FAIL" if regress else "PASS"}
        if regress:
            status = 1

    if args.write_baseline:
        with open(args.write_baseline, "w") as fh:
            json.dump({"violations": summary["violations"], "adoption": summary["adoption"],
                       "paths": args.paths, "files_scanned": files}, fh, indent=2, sort_keys=True)

    if args.text:
        print("files scanned: %d" % files)
        print("%-24s %7s  %s" % ("rule", "count", "worst files"))
        for k in RULES:
            if RULES[k]["ratchet"]:
                hs = ", ".join("%s(%d)" % (os.path.basename(f), c) for f, c in hotspots[k][:3])
                print("%-24s %7d  %s" % (k, counts[k], hs))
        print("-- adoption / context --")
        for k in RULES:
            if not RULES[k]["ratchet"]:
                print("%-24s %7d" % (k, counts[k]))
        if "ratchet" in summary:
            r = summary["ratchet"]
            print("ratchet: %s" % r["result"])
            for k, v in r["regressions"].items():
                print("  REGRESSION %s: %d -> %d (+%d)" % (k, v["baseline"], v["now"], v["delta"]))
    else:
        json.dump(summary, sys.stdout, indent=2, ensure_ascii=False)
        print()
    return status


if __name__ == "__main__":
    sys.exit(main())
