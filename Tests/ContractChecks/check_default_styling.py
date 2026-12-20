#!/usr/bin/env python3
"""check_default_styling.py — ratchet for UI-STANDARD-1220 §2.1 "Native is not default".

Scans Swift files under the given paths and counts, per file and per rule, the places where a screen
shows default iOS styling instead of our tokens and kit (system blue, grey grouped List/Form, rounded-rect
text fields, bordered buttons, untinted toggles, unskinned segmented pickers, unstyled Links). Heuristic and
static: a hit is a lead to open, not a proven violation.

Usage (same shape as check_native_rules.py)
  python3 check_default_styling.py PATH [PATH ...]                 # JSON summary to stdout
  python3 check_default_styling.py PATH ... --text                  # human-readable table
  python3 check_default_styling.py PATH ... --write-baseline b.json # record current per-file counts
  python3 check_default_styling.py PATH ... --baseline b.json       # ratchet: exit 1 if any count rose
  options: --max-locations N (per rule in JSON, default 200; 0 = all)
           --kit-path SUBSTR (repeatable; files whose path contains SUBSTR are the approved kit, where
                              the segmented picker and the kit's own system controls live)
           --allow-file PATH (repeatable; skip a file entirely, e.g. generated code)

Ratchet: a rule's total AND every file's count for that rule may only go down. A file that is not in the
baseline starts at 0, so new code cannot add default styling. When a PR lowers counts it rewrites the
baseline in the same PR (--write-baseline) so the floor moves down. Moving code between files moves its
hits; rewrite the baseline in that PR and say so.

Escape hatch: append `// default-ok: <reason>` to a line (or the line above it) to exempt it. Every exemption
is listed under `exemptions` so reviewers can see them.

Exit codes: 0 ok, 1 ratchet failure, 2 usage error. Python 3.8+, standard library only.
"""
import argparse
import json
import os
import re
import sys

RULES = {
    "system_blue": "Color.blue / .blue / .systemBlue / accentColor (the app tint is our accent token)",
    "rounded_border_field": ".textFieldStyle(.roundedBorder) / RoundedBorderTextFieldStyle() (use CheinCapsuleField)",
    "bordered_button": ".buttonStyle(.bordered / .borderedProminent) (use CheinButtonStyle / CheinCapsuleButton)",
    "default_list_form": "Form / List whose modifier chain has neither .scrollContentBackground(.hidden), "
                         "a .listStyle + .listRowBackground, .cheinListCardRows() nor .cheinListSkin()",
    "untinted_toggle": "Toggle whose modifier chain has no .tint( / .toggleStyle( (use .toggleStyle(.chein))",
    "segmented_picker": ".pickerStyle(.segmented) / SegmentedPickerStyle() outside the approved kit",
    "unstyled_link": "Link whose modifier chain has no .buttonStyle( / .foregroundStyle( / .tint( from our tokens",
}

SWIFT_EXT = ".swift"
DEFAULT_KIT_PATHS = ["CheinUI/Sources/CheinDesign/"]
EXEMPT_MARK = "default-ok:"

RE = {
    "blue": re.compile(r"\b(?:Color|UIColor)\.(?:blue|systemBlue|accentColor)\b|(?<![\w)\]?!])\.(?:blue|systemBlue|accentColor)\b"),
    "rounded": re.compile(r"\.textFieldStyle\(\s*(?:\.roundedBorder|RoundedBorderTextFieldStyle\(\s*\))"),
    "bordered": re.compile(r"\.buttonStyle\(\s*(?:\.bordered(?:Prominent)?\b|Bordered(?:Prominent)?ButtonStyle\(\s*\))"),
    "segmented": re.compile(r"\.pickerStyle\(\s*(?:\.segmented\b|SegmentedPickerStyle\(\s*\))"),
    "list_open": re.compile(r"(?<![\w.])(?:List|Form)\s*(?=[({])"),
    "toggle_open": re.compile(r"(?<![\w.])Toggle\s*(?=\()"),
    "link_open": re.compile(r"(?<![\w.])Link\s*(?=\()"),
}
LIST_OK = re.compile(r"\.scrollContentBackground\(\s*\.hidden\s*\)|\.cheinListCardRows\b|\.cheinListSkin\b")
LIST_STYLE = re.compile(r"\.listStyle\(")
ROW_BG = re.compile(r"\.listRowBackground\(")
TOGGLE_OK = re.compile(r"\.tint\(|\.toggleStyle\(")
LINK_OK = re.compile(r"\.buttonStyle\(|\.foregroundStyle\(|\.foregroundColor\(|\.tint\(")


def strip_code(text):
    """Blank comments and string-literal contents (keeping the quotes and newlines) so offsets and line numbers
    still match the source."""
    out = []
    i, n = 0, len(text)
    while i < n:
        if text.startswith("//", i):
            j = text.find("\n", i)
            j = n if j < 0 else j
            out.append(" " * (j - i))
            i = j
            continue
        if text.startswith("/*", i):
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
            out.append(re.sub(r"[^\n]", " ", text[i:j]))
            i = j
            continue
        if text.startswith('"""', i):
            j = text.find('"""', i + 3)
            j = n if j < 0 else j + 3
            out.append('"' + re.sub(r"[^\n]", " ", text[i + 1:j - 1]) + '"')
            i = j
            continue
        if text[i] == '"':
            j = i + 1
            while j < n and text[j] != '"' and text[j] != "\n":
                j += 2 if text[j] == "\\" else 1
            j = min(j, n - 1)
            out.append('"' + " " * (j - i - 1) + '"')
            i = j + 1
            continue
        out.append(text[i])
        i += 1
    return "".join(out)


def skip_balanced(code, i, open_ch, close_ch):
    """`code[i]` is `open_ch`; return the index just past its matching `close_ch`."""
    depth = 0
    n = len(code)
    while i < n:
        c = code[i]
        if c == open_ch:
            depth += 1
        elif c == close_ch:
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    return n


def skip_ws(code, i):
    while i < len(code) and code[i] in " \t\r\n":
        i += 1
    return i


def call_and_chain(code, i):
    """From the start of a call's argument list / trailing closure at `i`, skip the call (parens, then any
    trailing closures) and return (body, chain): the call's own text and the modifier chain that follows it
    (`.a(..) { .. } .b(..)`)."""
    i = skip_ws(code, i)
    begin = i
    if i < len(code) and code[i] == "(":
        i = skip_balanced(code, i, "(", ")")
    while True:
        j = skip_ws(code, i)
        if j < len(code) and code[j] == "{":
            i = skip_balanced(code, j, "{", "}")
            continue
        # labelled trailing closure: `} label: {`
        m = re.match(r"\w+\s*:\s*\{", code[j:j + 64])
        if m and j > 0 and code[i - 1] == "}":
            i = skip_balanced(code, j + m.end() - 1, "{", "}")
            continue
        break
    start = i
    while True:
        j = skip_ws(code, i)
        if j >= len(code) or code[j] != ".":
            break
        m = re.match(r"\.\s*[A-Za-z_]\w*", code[j:])
        if not m:
            break
        i = j + m.end()
        while True:
            k = skip_ws(code, i)
            if k < len(code) and code[k] == "(":
                i = skip_balanced(code, k, "(", ")")
            elif k < len(code) and code[k] == "{":
                i = skip_balanced(code, k, "{", "}")
            else:
                break
    return code[begin:start], code[start:i]


class Scan:
    def __init__(self, path, rel):
        self.rel = rel
        with open(path, encoding="utf-8", errors="replace") as fh:
            self.text = fh.read()
        self.raw = self.text.splitlines()
        self.code = strip_code(self.text)
        self.starts = [0]
        for m in re.finditer("\n", self.text):
            self.starts.append(m.end())

    def line_of(self, offset):
        lo, hi = 0, len(self.starts) - 1
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if self.starts[mid] <= offset:
                lo = mid
            else:
                hi = mid - 1
        return lo

    def exempt(self, line):
        if line < len(self.raw) and EXEMPT_MARK in self.raw[line]:
            return True
        return line > 0 and self.raw[line - 1].strip().startswith("//") and EXEMPT_MARK in self.raw[line - 1]


def scan_file(sc, is_kit, hits, exemptions):
    def hit(rule, offset):
        line = sc.line_of(offset)
        loc = "%s:%d" % (sc.rel, line + 1)
        if sc.exempt(line):
            exemptions.setdefault(rule, []).append(loc)
        else:
            hits[rule].append(loc)

    code = sc.code
    for m in RE["blue"].finditer(code):
        # `case .blue:` / `case (.paper, .blue):` match our own enum cases, not the system colour.
        line_start = code.rfind("\n", 0, m.start()) + 1
        head = code[line_start:m.start()]
        if re.search(r"(?:^|[{;])\s*case\b[^:{;]*$", head):
            continue
        hit("system_blue", m.start())
    for m in RE["rounded"].finditer(code):
        hit("rounded_border_field", m.start())
    for m in RE["bordered"].finditer(code):
        hit("bordered_button", m.start())
    if not is_kit:
        for m in RE["segmented"].finditer(code):
            hit("segmented_picker", m.start())
    for m in RE["list_open"].finditer(code):
        body, chain = call_and_chain(code, m.end())
        if LIST_OK.search(chain) or (LIST_STYLE.search(chain) and ROW_BG.search(body)):
            continue
        hit("default_list_form", m.start())
    for m in RE["toggle_open"].finditer(code):
        if not TOGGLE_OK.search(call_and_chain(code, m.end())[1]):
            hit("untinted_toggle", m.start())
    for m in RE["link_open"].finditer(code):
        if not LINK_OK.search(call_and_chain(code, m.end())[1]):
            hit("unstyled_link", m.start())


def iter_swift(paths, allow_files):
    allow = {os.path.normpath(a) for a in allow_files}
    for p in paths:
        if os.path.isfile(p):
            if p.endswith(SWIFT_EXT) and os.path.normpath(p) not in allow:
                yield p, os.path.normpath(p)
            continue
        for root, dirs, files in os.walk(p):
            dirs[:] = sorted(d for d in dirs if not d.startswith(".") and d not in ("build", "DerivedData", ".build"))
            for f in sorted(files):
                if f.endswith(SWIFT_EXT):
                    full = os.path.join(root, f)
                    if os.path.normpath(full) not in allow:
                        yield full, os.path.normpath(full)


def main(argv=None):
    ap = argparse.ArgumentParser(description="Default-styling ratchet for SwiftUI sources (UI-STANDARD-1220 §2.1).")
    ap.add_argument("paths", nargs="+")
    ap.add_argument("--baseline", help="JSON from --write-baseline; exit 1 if any total or per-file count increased")
    ap.add_argument("--write-baseline", help="write current per-file counts to this JSON file")
    ap.add_argument("--text", action="store_true", help="print a human-readable table instead of JSON")
    ap.add_argument("--max-locations", type=int, default=200)
    ap.add_argument("--kit-path", action="append", default=None,
                    help="path substring marking the approved kit (default: %s)" % DEFAULT_KIT_PATHS)
    ap.add_argument("--allow-file", action="append", default=[])
    args = ap.parse_args(argv)

    kit_paths = args.kit_path or DEFAULT_KIT_PATHS
    hits = {k: [] for k in RULES}
    exemptions = {}
    per_file = {}
    files = 0
    for full, rel in iter_swift(args.paths, args.allow_file):
        files += 1
        before = {k: len(v) for k, v in hits.items()}
        scan_file(Scan(full, rel), any(k in full.replace(os.sep, "/") for k in kit_paths), hits, exemptions)
        row = {k: len(hits[k]) - before[k] for k in RULES if len(hits[k]) > before[k]}
        if row:
            per_file[rel.replace(os.sep, "/")] = row

    totals = {k: len(v) for k, v in hits.items()}
    hotspots = sorted(((f, sum(r.values())) for f, r in per_file.items()), key=lambda kv: (-kv[1], kv[0]))
    summary = {
        "tool": "check_default_styling.py",
        "paths": args.paths,
        "files_scanned": files,
        "totals": totals,
        "total": sum(totals.values()),
        "hotspots": hotspots[:15],
        "exemptions": exemptions,
        "rules": RULES,
        "locations": {k: (v if args.max_locations == 0 else v[:args.max_locations]) for k, v in hits.items()},
    }

    status = 0
    if args.baseline:
        try:
            with open(args.baseline) as fh:
                base = json.load(fh)
        except (OSError, ValueError) as e:
            print("cannot read baseline: %s" % e, file=sys.stderr)
            return 2
        base_totals = base.get("totals", {})
        base_files = base.get("files", {})
        regress, improved = {}, {}
        for k in RULES:
            b = base_totals.get(k, 0)
            if totals[k] > b:
                regress["total:" + k] = {"baseline": b, "now": totals[k]}
            elif totals[k] < b:
                improved["total:" + k] = {"baseline": b, "now": totals[k]}
        for f in sorted(set(per_file) | set(base_files)):
            now_row, base_row = per_file.get(f, {}), base_files.get(f, {})
            for k in RULES:
                now, b = now_row.get(k, 0), base_row.get(k, 0)
                if now > b:
                    regress["%s:%s" % (f, k)] = {"baseline": b, "now": now}
                elif now < b:
                    improved["%s:%s" % (f, k)] = {"baseline": b, "now": now}
        summary["ratchet"] = {"baseline": args.baseline, "regressions": regress, "improvements": improved,
                              "result": "FAIL" if regress else "PASS"}
        if regress:
            status = 1

    if args.write_baseline:
        with open(args.write_baseline, "w") as fh:
            json.dump({"tool": "check_default_styling.py", "paths": args.paths, "files_scanned": files,
                       "totals": totals, "total": summary["total"], "files": per_file},
                      fh, indent=2, sort_keys=True, ensure_ascii=False)
            fh.write("\n")

    if args.text:
        print("files scanned: %d" % files)
        print("%-22s %7s" % ("rule", "count"))
        for k in RULES:
            print("%-22s %7d" % (k, totals[k]))
        print("%-22s %7d" % ("total", summary["total"]))
        print("-- worst files --")
        for f, c in hotspots[:10]:
            print("%5d  %s  %s" % (c, f, per_file[f]))
        if "ratchet" in summary:
            r = summary["ratchet"]
            print("ratchet: %s" % r["result"])
            for k, v in sorted(r["regressions"].items()):
                print("  REGRESSION %s: %d -> %d" % (k, v["baseline"], v["now"]))
    else:
        json.dump(summary, sys.stdout, indent=2, ensure_ascii=False)
        print()
    return status


if __name__ == "__main__":
    sys.exit(main())
