#!/usr/bin/env python3
"""v3-standard: owner standard ratchet for pop-ups and functional pages (cloud-1209 std-gate, owner 2026-12-10).

The standard is docs/design/chengyin-master-design-system-v3.md (§3 dark player domain, §5 buttons, §6 forms,
§7 5-tier modal taxonomy, §8 photo cards, §10.1 switching pop-ups). Text scan, not a Swift compiler.

Scope: the player App/**/*.swift files of check_design_consistency.py (skips paths with `Merchant`, `Fixture`,
`DesignFixtures/`, `Diagnostics`; comments and `#Preview { ... }` blocks are ignored). App/DesignSystem/ and
App/Theme/ define the components and are not counted, except for `dark root` (a player window hosted from the
design system is still a player root).

Counted per file:

 1. pop-up tiers (§7)
  raw sheet       a `.sheet(` whose content (the closure, plus one or two levels of the View types / local
                  `func` / `var` views it calls) sets no detents + grabber: no `.cySheet(` / `.cySheetFitDetent(` /
                  design-system sheet helper, and not both `.presentationDetents(` and
                  `.presentationDragIndicator(.visible)`  -> `.cyLayeredSheet` or `.cySheet()`
                  (`.cySheet(isPresented:)` / `.cySheet(item:)` from App/NativeR2/Motion/CYSheet.swift present a
                  plain system sheet and are read the same way)
  raw cover       a `.fullScreenCover(` / `.cyFullScreenCover(`  -> `.cyFullScreenGlassCover` (or `.cyCardSheet`
                  for a switching card)
  dimmed overlay  a hand-made scrim: `Color.black.opacity(…)` / `.black.opacity(…)` / `CYColor.bgOverlay` with
                  `.ignoresSafeArea` within 2 lines and `.onTapGesture` / `.transition` / `.zIndex` within 4 lines,
                  or `.accessibilityAddTraits(.isModal)`  -> one of the 5 tiers
  hand close      a drawn ✕: an `"xmark"` / `"xmark.circle(.fill)"` glyph in a `Button` that dismisses
                  (`dismiss(` / `isPresented = false` / `= nil` / `onClose` / `close(` within 6 lines), or
                  `CYGlassIconButton.close`, `CYPopCloseButton(`, `CYSheetHeader(… onClose:)`,
                  `CYSheetContainer(… onClose:)`  -> drag indicator / toolbar Close / Done (an xmark Close in a
                  `ToolbarItem` / `.toolbar` is the system bar's Close and is not counted)
  bare alert      an `.alert(` with no `role: .destructive` action: system alerts stay for destructive confirmations;
                  other flows use a tier (CYGlassSheetCard / CYFluidDialog / `.cyDialogSheet`, island toast)
 2. switching pop-ups (§7 note, §10.1)
  switch popup    a `.sheet` / `.fullScreenCover` / `.cyLayeredSheet` / `.cyFullScreenGlassCover` / `.popover`
                  whose resolved content holds a `TabView`, a segmented picker (`.pickerStyle(.segmented)`,
                  `.cyAdaptiveSegmented()`), `CYTabs(` / `CYPopupTabs` / `CYCardTabs` / `CYCardPager`, or step
                  state (`step += 1`, `currentStep = .x`)  -> `CYFloatingCard` + `.cyCardSheet`
 3. buttons (§5)
  extra primary   a second (third, …) solid primary in one View type (`struct …: View` plus its extensions):
                  `.cy()` / `.cy(.primary…)`, `.cyPrimary`, `.cyDomainPrimary`, `CYPrimaryButtonStyle(`,
                  `CYDomainPrimaryButtonStyle(`, `CYPillButtonStyle(` / `CYPillButton(` / `CYButton(` without a
                  non-primary style, `CYDSButtonStyle(kind: .primary`, `.borderedProminent`, `.glassProminent`,
                  `CYSheetPrimary(`  -> one white primary per screen
  raw button      `.buttonStyle(X)` where X is not a CY style (`.cy…` / `CY…`) nor `.plain` / `.borderless`
                  (rows and text links)  -> `.cy(.primary / .secondary / .destructive / .text)`
  link hue        a text link / tint in raw blue: `.foregroundStyle(.blue)`, `.foregroundColor(Color.blue)`,
                  `.tint(.blue)`, `.accentColor` foreground / tint, `systemBlue`  -> `CYDS.Tone.link` (#0A84FF)
 4. forms (§6, §4.1)
  bare form       a `Form {` whose modifier chain (or the chain of a container around it in the same view) has no
                  grouped dark surface: `.cyGroupedSurface()` / `.cyGroupedBackground()` / `.cyDocumentSurface()` /
                  `.cyScreenStyle()` / `.cyDomainScreen(` / `.scrollContentBackground(.hidden)`
  toggle tint     a `Toggle` whose chain sets `.tint(…)` (other than `nil`) or a `.toggleStyle(…)` other than
                  `.switch` / `.automatic` / `CYNativeSwitchToggleStyle`  -> Apple native green
 5. photo cards (§8)
  photo blur      a photo (`AsyncImage` / `CYAsyncImage` / `CYCachedAsyncImage` / `Image(uiImage:` / a
                  `.resizable()` image) with a title (`Text(` / `.cyText(`) laid over it by
                  `.overlay(alignment: .bottom…)` or `ZStack(alignment: .bottom…)`, and no `CYProgressiveCardBlur` /
                  `CYProgressiveBlur` / `CYPhotoCard` / `CYImageCard` in that card
 6. dark player domain (§3)
  dark root       a player root that is not forced dark: a `WindowGroup { … }` or `UIHostingController(rootView:)`
                  whose content (resolved like `raw sheet`) has no `.roleTheme(.player)` / `.cyPlayerRoot()` /
                  `.preferredColorScheme(.dark)` / `.themeDomain(.player)` / `overrideUserInterfaceStyle = .dark`;
                  or a player file that forces light (`.preferredColorScheme(.light)`, `\\.colorScheme, .light`)
                  with no merchant / creator-authoring root in it

Ratchet like the other gates: tools/v3_standard_baseline.json holds per-file limits ("baseline") and reasoned
exemptions ("allowed": {file: {kind: reason}}). New hits above a file's limit fail. `--update` lowers the limits
to the tree (never raises them unless `--allow-increase`), `--list` prints every hit, `--summary` the totals.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASELINE = ROOT / 'tools' / 'v3_standard_baseline.json'

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_design_consistency import SKIP_PARTS, code_lines  # noqa: E402

RAW_SHEET = 'raw sheet'
RAW_COVER = 'raw cover'
DIM_OVERLAY = 'dimmed overlay'
HAND_CLOSE = 'hand close'
BARE_ALERT = 'bare alert'
SWITCH_POPUP = 'switch popup'
EXTRA_PRIMARY = 'extra primary'
RAW_BUTTON = 'raw button'
LINK_HUE = 'link hue'
BARE_FORM = 'bare form'
TOGGLE_TINT = 'toggle tint'
PHOTO_BLUR = 'photo blur'
DARK_ROOT = 'dark root'
KINDS = (RAW_SHEET, RAW_COVER, DIM_OVERLAY, HAND_CLOSE, BARE_ALERT, SWITCH_POPUP, EXTRA_PRIMARY, RAW_BUTTON, LINK_HUE,
         BARE_FORM, TOGGLE_TINT, PHOTO_BLUR, DARK_ROOT)
# Brief category of each kind (docs/cloud-1209/std-gate.md items 1-6).
CATEGORY = {RAW_SHEET: 1, RAW_COVER: 1, DIM_OVERLAY: 1, HAND_CLOSE: 1, BARE_ALERT: 1, SWITCH_POPUP: 2, EXTRA_PRIMARY: 3,
            RAW_BUTTON: 3, LINK_HUE: 3, BARE_FORM: 4, TOGGLE_TINT: 4, PHOTO_BLUR: 5, DARK_ROOT: 6}

DS_PREFIXES = ('App/DesignSystem/', 'App/Theme/',
               'App/NativeR2/Motion/CYSheet.swift')  # defines `.cySheet(isPresented:)` / `.cyFullScreenCover(`

# ---------------------------------------------------------------------------------------------------------------
# Source model


class Source:
    """One Swift file: `code` (comments and #Preview blocks removed, strings kept) and `blank` (same, with string
    literal contents replaced by spaces) share offsets, so brackets are matched on `blank` and patterns on either."""

    def __init__(self, rel: str, text: str):
        self.rel = rel
        lines = text.split('\n')
        kept = dict(code_lines(text))
        self.code = '\n'.join(kept.get(i + 1, '') for i in range(len(lines)))
        self.blank = blank_strings(self.code)
        self._starts = [0]
        for i, ch in enumerate(self.code):
            if ch == '\n':
                self._starts.append(i + 1)

    def line_of(self, offset: int) -> int:
        lo, hi = 0, len(self._starts) - 1
        while lo < hi:
            mid = (lo + hi + 1) // 2
            if self._starts[mid] <= offset:
                lo = mid
            else:
                hi = mid - 1
        return lo + 1

    def line_text(self, number: int) -> str:
        start = self._starts[number - 1]
        end = self._starts[number] - 1 if number < len(self._starts) else len(self.code)
        return self.code[start:end]

    @property
    def line_count(self) -> int:
        return len(self._starts)


def blank_strings(code: str) -> str:
    """Replaces the contents of string literals with spaces (quotes and newlines kept, `\\(…)` blanked too)."""
    out = list(code)
    i, n = 0, len(code)
    while i < n:
        if code.startswith('"""', i):
            end = code.find('"""', i + 3)
            end = n if end < 0 else end
            for j in range(i + 3, end):
                if out[j] != '\n':
                    out[j] = ' '
            i = end + 3
            continue
        if code[i] == '"':
            j = i + 1
            while j < n and code[j] != '"' and code[j] != '\n':
                if code[j] == '\\':
                    out[j] = ' '
                    j += 1
                    if j < n and code[j] != '\n':
                        out[j] = ' '
                    j += 1
                    continue
                out[j] = ' '
                j += 1
            i = j + 1
            continue
        i += 1
    return ''.join(out)


PAIRS = {'(': ')', '{': '}', '[': ']'}


def match_close(blank: str, index: int) -> int:
    """Offset of the bracket closing the one at `index` (or len(blank) when unbalanced)."""
    open_ch = blank[index]
    close_ch = PAIRS[open_ch]
    depth = 0
    for i in range(index, len(blank)):
        ch = blank[i]
        if ch == open_ch:
            depth += 1
        elif ch == close_ch:
            depth -= 1
            if depth == 0:
                return i
    return len(blank)


def skip_space(blank: str, index: int) -> int:
    while index < len(blank) and blank[index] in ' \t\n':
        index += 1
    return index


def call_span(src: Source, paren: int) -> tuple[int, int, int, int]:
    """For a call whose `(` is at `paren`: (args start, args end, trailing closure start, trailing closure end).
    The trailing closure is (-1, -1) when there is none."""
    close = match_close(src.blank, paren)
    after = skip_space(src.blank, close + 1)
    if after < len(src.blank) and src.blank[after] == '{':
        return paren + 1, close, after, match_close(src.blank, after)
    return paren + 1, close, -1, -1


def call_content(src: Source, paren: int) -> tuple[str, int]:
    """Presented content of `.sheet(…) { … }` / `.sheet(…, content: { … })`: (code text, end offset)."""
    args_start, args_end, tc_start, tc_end = call_span(src, paren)
    if tc_start >= 0:
        return src.code[tc_start:tc_end + 1], tc_end
    args = src.blank[args_start:args_end]
    m = re.search(r'\bcontent:\s*\{', args)
    if m:
        brace = args_start + m.end() - 1
        end = match_close(src.blank, brace)
        return src.code[brace:end + 1], args_end
    return src.code[args_start:args_end], args_end


def chain_after(src: Source, end: int, limit: int = 40) -> str:
    """Modifier chain that follows offset `end` (the close of a view expression): `.x(…)` links, brackets matched."""
    out = []
    i = end + 1
    for _ in range(limit):
        j = skip_space(src.blank, i)
        if j >= len(src.blank) or src.blank[j] != '.':
            break
        k = j + 1
        while k < len(src.blank) and (src.blank[k].isalnum() or src.blank[k] == '_'):
            k += 1
        k = skip_space(src.blank, k) if k < len(src.blank) and src.blank[k] in ' \t' else k
        while k < len(src.blank) and src.blank[k] in '({':
            k = match_close(src.blank, k) + 1
            nxt = skip_space(src.blank, k)
            if nxt < len(src.blank) and src.blank[nxt] == '{':
                k = nxt
        out.append(src.code[j:k])
        i = k
    return '\n'.join(out)


# ---------------------------------------------------------------------------------------------------------------
# Module index: View types and their bodies, for following a sheet's content one or two levels down.

VIEW_TYPE_DECL = re.compile(r'\bstruct\s+([A-Z]\w*)\b[^{\n]*:[^{\n]*\b(?:View|ViewModifier)\b[^{\n]*\{')
MEMBER_DECL = re.compile(r'\b(?:func|var)\s+([a-z_]\w*)\b[^{\n=]*\{')
EXTENSION_DECL = re.compile(r'\bextension\s+([A-Z]\w*)\b[^{\n]*\{')


class Module:
    """The module's own View / ViewModifier structs (plus their extensions); system types such as `Color` or
    `View` are never followed."""

    def __init__(self, sources: list[Source]):
        self.types: dict[str, list[str]] = {}
        extensions: dict[str, list[str]] = {}
        for src in sources:
            for m in VIEW_TYPE_DECL.finditer(src.blank):
                brace = m.end() - 1
                self.types.setdefault(m.group(1), []).append(src.code[brace:match_close(src.blank, brace) + 1])
            for m in EXTENSION_DECL.finditer(src.blank):
                brace = m.end() - 1
                extensions.setdefault(m.group(1), []).append(src.code[brace:match_close(src.blank, brace) + 1])
        for name, bodies in extensions.items():
            if name in self.types:
                self.types[name].extend(bodies)

    def type_text(self, name: str) -> str:
        return '\n'.join(self.types.get(name, ()))


def members(src: Source) -> dict[str, str]:
    out: dict[str, str] = {}
    for m in MEMBER_DECL.finditer(src.blank):
        brace = m.end() - 1
        end = match_close(src.blank, brace)
        out.setdefault(m.group(1), src.code[brace:end + 1])
    return out


TYPE_CALL = re.compile(r'(?<![\w.])([A-Z]\w*)\s*[({]')
# A same-file member used as a view: `name(…)` or a bare `name` that ends a line / closure.
MEMBER_USE = re.compile(r'(?<![\w.$])([a-z_]\w*)\s*(?=\(|$|\})', re.M)


def resolve(text: str, module: Module, local: dict[str, str], depth: int = 2) -> str:
    """`text` plus the bodies of the View types and same-file members it names, `depth` levels down. Same-file
    members are followed only from the presenter's own file (a View type's body already holds its members)."""
    seen: set[str] = set()
    parts = [text]
    frontier = [(text, True)]
    for _ in range(depth):
        nxt = []
        for chunk, is_local in frontier:
            blank = blank_strings(chunk)
            for name in TYPE_CALL.findall(blank):
                if name not in seen and name in module.types:
                    seen.add(name)
                    body = module.type_text(name)
                    parts.append(body)
                    nxt.append((body, False))
            if not is_local:
                continue
            for name in set(MEMBER_USE.findall(blank)):
                key = 'm:' + name
                if key not in seen and name in local and name != 'body':
                    seen.add(key)
                    parts.append(local[name])
                    nxt.append((local[name], True))
        frontier = nxt
    return '\n'.join(parts)


# ---------------------------------------------------------------------------------------------------------------
# Patterns

SHEET_CALL = re.compile(r'\.sheet\s*\(')
COVER_CALL = re.compile(r'\.fullScreenCover\s*\(')
PRESENTATION_CALL = re.compile(r'\.(sheet|fullScreenCover|cySheet|cyFullScreenCover|cyLayeredSheet|cyFullScreenGlassCover|'
                               r'cyResizableSheet|cyMapSheet|popover)\s*\(')
# `.cySheet(isPresented:)` / `.cySheet(item:)` (App/NativeR2/Motion/CYSheet.swift) present a plain system sheet;
# `.cySheet()` / `.cySheet(detents:)` on the content is the detents + grabber helper (CYSheetModal.swift).
PRESENTING_ARGS = re.compile(r'^\s*(?:isPresented|item):')
PRESENTERS = frozenset(('cySheet', 'cyFullScreenCover', 'cyLayeredSheet', 'cyFullScreenGlassCover', 'cyResizableSheet',
                        'cyMapSheet', 'cyCardSheet'))
DETENT_HELPER = re.compile(r'\.cySheet\(\s*(?:\)|detents:|selection:)|\.cyDomainSheet\(|\.cySheetFitDetent\(|'
                           r'\.cySheetFitPart\(|(?<![\w.])CYSheet\s*[({]|\bCYResizableSheet\b|\bCYDSDialogSheet\b|'
                           r'\bCYConfirmSheet\b|\bCYOptionSheet\b')
ALERT_CALL = re.compile(r'\.alert\s*\(')
DESTRUCTIVE_ROLE = re.compile(r'role:\s*\.destructive\b')
DETENTS = re.compile(r'\.presentationDetents\s*\(')
GRABBER = re.compile(r'\.presentationDragIndicator\s*\(\s*\.visible\s*\)')
SWITCH_CONTENT = re.compile(
    r'\bTabView\b|\.pickerStyle\(\s*\.segmented\s*\)|\.cyAdaptiveSegmented\(|\bCYTabs\s*[({]|\bCYPopupTabs\b|'
    r'\bCYCardTabs\b|\bCYCardPager\b|\b\w*[sS]tep(?:Index)?\s*(?:\+=|-=)\s*1\b|'
    r'\b(?:step|currentStep|stepIndex)\s*=\s*\.[a-z]\w*\b')

SCRIM = re.compile(r'(?:Color\.black|(?<![\w.])\.black|Color\(\.black\)|Color\(uiColor:\s*\.black\))\.opacity\(\s*0?\.\d|'
                   r'\bCYColor\.bgOverlay\b')
SCRIM_SAFE = re.compile(r'\.ignoresSafeArea\b')
SCRIM_TAP = re.compile(r'\.onTapGesture\b|\.transition\(|\.zIndex\(')
MODAL_TRAIT = re.compile(r'\.accessibilityAddTraits\(\s*\.isModal\s*\)')

XMARK = re.compile(r'"xmark(?:\.circle(?:\.fill)?)?"')
XMARK_BUTTON = re.compile(r'\bButton\b|\blabel:|CYGlassIconButton')
XMARK_TOOLBAR = re.compile(r'\bToolbarItem\b|\.toolbar\s*\{|placement:\s*\.(?:cancellationAction|topBarLeading|topBarTrailing)')
XMARK_DISMISS = re.compile(r'\bdismiss\s*\(|\bonClose\b|\bclose\s*\(|\bonDismiss\b|'
                           r'\b\w*(?:[sS]heet|[pP]resent|[sS]how|[pP]opup|[oO]verlay|[dD]ialog|[pP]anel|[cC]ard)\w*\s*=\s*(?:nil|false)\b')
CLOSE_HELPER = re.compile(r'\bCYGlassIconButton\.close\b|(?<![\w.])\.close\s*\(\s*action:|\bCYPopCloseButton\s*\(')
CLOSE_HEADER = re.compile(r'\b(?:CYSheetHeader|CYSheetContainer)\s*\(')

BUTTON_STYLE = re.compile(r'\.buttonStyle\s*\(')
BUTTON_STYLE_OK = re.compile(r'^\s*(?:\.cy\w*|CY\w+|\.plain\b|\.borderless\b|PlainButtonStyle\b|BorderlessButtonStyle\b)')
NON_PRIMARY = re.compile(r'\.(?:secondary|destructive|text|tertiary|ghost|link|danger|outline|subtle|quiet)\b')
PRIMARY_CALL = re.compile(r'\.buttonStyle\s*\(\s*\.cy\s*\(|\bCYPillButtonStyle\s*\(|\bCYPillButton\s*\(|'
                          r'(?<![\w.])CYButton\s*\(|\bCYDSButtonStyle\s*\(')
PRIMARY_PLAIN = re.compile(r'\.buttonStyle\s*\(\s*\.cy\s*\)|\.cyPrimary\b|\.cyDomainPrimary\b|'
                           r'\bCYPrimaryButtonStyle\s*\(|\bCYDomainPrimaryButtonStyle\s*\(|'
                           r'\.buttonStyle\s*\(\s*\.(?:borderedProminent|glassProminent)\s*\)|\bCYSheetPrimary\s*\(')

LINK_BLUE = re.compile(r'\.(?:foregroundStyle|foregroundColor|tint)\(\s*(?:Color\.|\.)(?:blue|accentColor)\b|'
                       r'\bsystemBlue\b')

FORM_OPEN = re.compile(r'(?<![\w.])Form\s*\{')
FORM_SURFACE = re.compile(r'\.cyGroupedSurface\(|\.cyGroupedBackground\(|\.cyDocumentSurface\(|\.cyScreenStyle\(|'
                          r'\.cyDomainScreen\(|\.scrollContentBackground\(\s*\.hidden\s*\)')
CONTAINER_OPEN = re.compile(r'(?<![\w.])(?:NavigationStack|NavigationView|Group|ZStack|VStack)\s*(?:\([^)]*\)\s*)?\{')

TOGGLE_OPEN = re.compile(r'(?<![\w.])Toggle\s*[({]')
TOGGLE_TINT_SET = re.compile(r'\.tint\(\s*(?!nil\s*\))')
TOGGLE_STYLE = re.compile(r'\.toggleStyle\(\s*(?!\.switch\b|\.automatic\b|CYNativeSwitch|SwitchToggleStyle\b|\.cyNativeSwitch)')

BOTTOM_OVERLAY = re.compile(r'\.overlay\(\s*alignment:\s*\.bottom\w*\s*\)?\s*[,{)]?')
BOTTOM_ZSTACK = re.compile(r'(?<![\w.])ZStack\s*\(\s*alignment:\s*\.bottom\w*')
PHOTO = re.compile(r'\bAsyncImage\b|\bCYAsyncImage\b|\bCYCachedAsyncImage\b|\bImage\(\s*uiImage:|\.resizable\(\)|'
                   r'\bCYRemoteImage\b|\bKFImage\b')
TITLE = re.compile(r'(?<![\w.])Text\s*\(|\.cyText\(')
CARD_BLUR = re.compile(r'\bCYProgressiveCardBlur\b|\bCYProgressiveBlur\b|\bCYPhotoCard\b|\bCYImageCard\b')

ROOT_CALL = re.compile(r'(?<![\w.])WindowGroup\s*[({]|\bUIHostingController\s*\(\s*rootView:')
DARK_MARK = re.compile(r'\.roleTheme\(\s*\.player\s*\)|\.cyPlayerRoot\(\)|\.preferredColorScheme\(\s*\.dark\s*\)|'
                       r'\.themeDomain\(\s*\.player\s*\)|overrideUserInterfaceStyle\s*=\s*\.dark|'
                       r'\.environment\(\s*\\\.colorScheme\s*,\s*\.dark\s*\)')
FORCED_LIGHT = re.compile(r'\.preferredColorScheme\(\s*\.light\s*\)|\.environment\(\s*\\\.colorScheme\s*,\s*\.light\s*\)')
LIGHT_DOMAIN = re.compile(r'\.cyCreatorAuthoringRoot\(|\.cyMerchantRoot\(|\.roleTheme\(\s*\.merchant\s*\)|'
                          r'\.themeDomain\(\s*\.(?:merchant|creator|editor)\b|\.cyDomainScreen\(\s*\.(?:merchant|creator|editor)\b')

VIEW_DECL = re.compile(r'\b(?:struct|extension)\s+([A-Z]\w*)\b[^{\n]*\{')


def detent_helpers(sources: list[Source]) -> tuple[str, ...]:
    """Design-system `func cyX(` content modifiers that set detents (they count as the detents + grabber helper)."""
    found = set()
    for src in sources:
        if not src.rel.startswith(DS_PREFIXES):
            continue
        for name, body in members(src).items():
            if name.startswith('cy') and name not in PRESENTERS and (DETENTS.search(body) or DETENT_HELPER.search(body)):
                found.add(f'.{name}(')
    return tuple(sorted(found))


def has_detents(text: str, helpers: tuple[str, ...]) -> bool:
    if DETENT_HELPER.search(text) or any(h in text for h in helpers):
        return True
    return bool(DETENTS.search(text) and GRABBER.search(text))


# ---------------------------------------------------------------------------------------------------------------
# Per-file scan


def scan_source(src: Source, module: Module, helpers: tuple[str, ...]) -> list[tuple[int, str, str]]:
    hits: list[tuple[int, str, str]] = []
    is_ds = src.rel.startswith(DS_PREFIXES)
    local = members(src)

    def hit(offset_or_line: int, kind: str, *, is_line: bool = False):
        number = offset_or_line if is_line else src.line_of(offset_or_line)
        hits.append((number, kind, src.line_text(number).strip()))

    if not is_ds:
        # 1. raw sheet / raw cover; 2. switch popup
        for m in PRESENTATION_CALL.finditer(src.blank):
            name = m.group(1)
            paren = m.end() - 1
            if name == 'cySheet' and not PRESENTING_ARGS.match(src.blank[paren + 1:paren + 200]):
                continue  # the content-side detents helper, not a presentation
            content, _ = call_content(src, paren)
            resolved = resolve(content, module, local)
            if name in ('sheet', 'cySheet') and not has_detents(resolved, helpers):
                hit(m.start(), RAW_SHEET)
            if name in ('fullScreenCover', 'cyFullScreenCover'):
                hit(m.start(), RAW_COVER)
            if SWITCH_CONTENT.search(blank_strings(resolved)):
                hit(m.start(), SWITCH_POPUP)

        # 1. dimmed overlay / hand close / raw button / link hue / toggle style (line based)
        total = src.line_count
        for number in range(1, total + 1):
            line = src.line_text(number)
            if not line.strip():
                continue
            if SCRIM.search(line):
                near = '\n'.join(src.line_text(k) for k in range(number, min(total, number + 2) + 1))
                wider = '\n'.join(src.line_text(k) for k in range(max(1, number - 2), min(total, number + 4) + 1))
                if SCRIM_SAFE.search(near) and SCRIM_TAP.search(wider):
                    hit(number, DIM_OVERLAY, is_line=True)
            if MODAL_TRAIT.search(line):
                hit(number, DIM_OVERLAY, is_line=True)
            if XMARK.search(line):
                before = '\n'.join(src.line_text(k) for k in range(max(1, number - 4), number + 1))
                around = '\n'.join(src.line_text(k) for k in range(max(1, number - 6), min(total, number + 6) + 1))
                toolbar = '\n'.join(src.line_text(k) for k in range(max(1, number - 6), number + 1))
                if XMARK_BUTTON.search(before) and XMARK_DISMISS.search(around) and not XMARK_TOOLBAR.search(toolbar):
                    hit(number, HAND_CLOSE, is_line=True)
            elif CLOSE_HELPER.search(line):
                hit(number, HAND_CLOSE, is_line=True)
            if LINK_BLUE.search(line):
                hit(number, LINK_HUE, is_line=True)
            if TOGGLE_STYLE.search(line):
                hit(number, TOGGLE_TINT, is_line=True)

        for m in ALERT_CALL.finditer(src.blank):
            args_start, args_end, tc_start, tc_end = call_span(src, m.end() - 1)
            body = src.code[args_start:args_end] + (src.code[tc_start:tc_end + 1] if tc_start >= 0 else '')
            if not DESTRUCTIVE_ROLE.search(body):
                hit(m.start(), BARE_ALERT)

        for m in CLOSE_HEADER.finditer(src.blank):
            args_start, args_end, _, _ = call_span(src, m.end() - 1)
            if re.search(r'\bonClose:', src.blank[args_start:args_end]):
                hit(m.start(), HAND_CLOSE)

        for m in BUTTON_STYLE.finditer(src.blank):
            args_start, args_end, _, _ = call_span(src, m.end() - 1)
            if not BUTTON_STYLE_OK.match(src.code[args_start:args_end]):
                hit(m.start(), RAW_BUTTON)

        # 3. extra primary, per View type
        primaries: dict[str, list[int]] = {}
        spans = [(mm.group(1), mm.end() - 1, match_close(src.blank, mm.end() - 1)) for mm in VIEW_DECL.finditer(src.blank)]

        def owner(offset: int) -> str:
            best, size = '<file>', None
            for name, start, end in spans:
                if start <= offset <= end and (size is None or end - start < size):
                    best, size = name, end - start
            return best

        for mm in PRIMARY_CALL.finditer(src.blank):
            args_start, args_end, _, _ = call_span(src, mm.end() - 1)
            args = src.code[args_start:args_end]
            if not NON_PRIMARY.search(blank_strings(args)) and not re.search(r'\bvariant:\s*\w+\s*[,)]', args):
                primaries.setdefault(owner(mm.start()), []).append(mm.start())
        for mm in PRIMARY_PLAIN.finditer(src.blank):
            primaries.setdefault(owner(mm.start()), []).append(mm.start())
        for offsets in primaries.values():
            for offset in sorted(offsets)[1:]:
                hit(offset, EXTRA_PRIMARY)

        # 4. bare form
        for mm in FORM_OPEN.finditer(src.blank):
            brace = mm.end() - 1
            end = match_close(src.blank, brace)
            chains = [chain_after(src, end)]
            # containers around the Form inside the same view
            for cm in CONTAINER_OPEN.finditer(src.blank, max(0, mm.start() - 4000), mm.start()):
                cbrace = cm.end() - 1
                cend = match_close(src.blank, cbrace)
                if cend > end:
                    chains.append(chain_after(src, cend))
            if not any(FORM_SURFACE.search(c) for c in chains):
                hit(mm.start(), BARE_FORM)

        # 4. toggle tint
        for mm in TOGGLE_OPEN.finditer(src.blank):
            bracket = mm.end() - 1
            close = match_close(src.blank, bracket)
            after = skip_space(src.blank, close + 1)
            while after < len(src.blank) and src.blank[after] == '{':
                close = match_close(src.blank, after)
                after = skip_space(src.blank, close + 1)
            # a trailing label closure after `Toggle(isOn:)`
            if TOGGLE_TINT_SET.search(chain_after(src, close, limit=8)):
                hit(mm.start(), TOGGLE_TINT)

        # 5. photo blur
        for mm in BOTTOM_OVERLAY.finditer(src.blank):
            paren = src.blank.find('(', mm.start())
            args_start, args_end, tc_start, tc_end = call_span(src, paren)
            overlay = src.code[tc_start:tc_end + 1] if tc_start >= 0 else src.code[args_start:args_end]
            if not TITLE.search(overlay):
                continue
            base_start = src._starts[max(0, src.line_of(mm.start()) - 25)]
            base = src.code[base_start:mm.start()]
            card = base + overlay
            if PHOTO.search(base) and not CARD_BLUR.search(card):
                hit(mm.start(), PHOTO_BLUR)
        for mm in BOTTOM_ZSTACK.finditer(src.blank):
            paren = src.blank.find('(', mm.start())
            _, _, tc_start, tc_end = call_span(src, paren)
            if tc_start < 0:
                continue
            body = src.code[tc_start:tc_end + 1]
            after = chain_after(src, tc_end, limit=12)
            if PHOTO.search(body) and TITLE.search(body) and not CARD_BLUR.search(body + after):
                hit(mm.start(), PHOTO_BLUR)

        # 6. forced light outside a light domain
        if FORCED_LIGHT.search(src.code) and not LIGHT_DOMAIN.search(src.code):
            for mm in FORCED_LIGHT.finditer(src.code):
                hit(mm.start(), DARK_ROOT)

    # 6. dark root (design system included)
    for mm in ROOT_CALL.finditer(src.blank):
        bracket = src.blank.find('(', mm.start()) if 'UIHostingController' in mm.group(0) else mm.end() - 1
        if src.blank[bracket] == '(':
            args_start, args_end, tc_start, tc_end = call_span(src, bracket)
            content = src.code[tc_start:tc_end + 1] if tc_start >= 0 else src.code[args_start:args_end]
            end = tc_end if tc_start >= 0 else args_end
        else:
            end = match_close(src.blank, bracket)
            content = src.code[bracket:end + 1]
        following = src.code[end:src._starts[min(src.line_count - 1, src.line_of(end) + 8)]]
        resolved = resolve(content + chain_after(src, end), module, local)
        if not DARK_MARK.search(resolved) and not DARK_MARK.search(following):
            hit(mm.start(), DARK_ROOT)
    return hits


def player_sources() -> list[Source]:
    out = []
    for path in sorted((ROOT / 'App').rglob('*.swift')):
        rel = path.relative_to(ROOT).as_posix()
        if any(part in rel for part in SKIP_PARTS):
            continue
        out.append(Source(rel, path.read_text(encoding='utf-8', errors='replace')))
    return out


def module_sources(player: list[Source]) -> list[Source]:
    """Every App/ + Core/ file (merchant and fixtures included) for type resolution."""
    have = {s.rel for s in player}
    out = list(player)
    for base in ('App', 'Core'):
        for path in sorted((ROOT / base).rglob('*.swift')):
            rel = path.relative_to(ROOT).as_posix()
            if rel not in have:
                out.append(Source(rel, path.read_text(encoding='utf-8', errors='replace')))
    return out


def scan_sources(player: list[Source], module_list: list[Source] | None = None) -> dict[str, list]:
    module = Module(module_list if module_list is not None else player)
    helpers = detent_helpers(module_list if module_list is not None else player)
    result = {}
    for src in player:
        hits = scan_source(src, module, helpers)
        if hits:
            result[src.rel] = sorted(hits)
    return result


def scan() -> dict[str, list]:
    player = player_sources()
    return scan_sources(player, module_sources(player))


# ---------------------------------------------------------------------------------------------------------------
# Ratchet


def counts(hits) -> dict[str, int]:
    out: dict[str, int] = {}
    for _, kind, _ in hits:
        out[kind] = out.get(kind, 0) + 1
    return out


def load_baseline(path: Path = BASELINE) -> dict:
    if not path.exists():
        return {'allowed': {}, 'baseline': {}}
    data = json.loads(path.read_text(encoding='utf-8'))
    data.setdefault('allowed', {})
    data.setdefault('baseline', {})
    return data


def evaluate(found: dict[str, list], data: dict) -> dict:
    """Pure ratchet decision: failures (file, kind, n, limit, lines), stale allowed rows, totals, counts below."""
    allowed, baseline = data['allowed'], data['baseline']
    failures, current = [], {}
    totals = {k: 0 for k in KINDS}
    allowed_hits = 0
    for rel, hits in sorted(found.items()):
        file_allowed = allowed.get(rel, {})
        kept = [h for h in hits if h[1] not in file_allowed]
        allowed_hits += len(hits) - len(kept)
        c = counts(kept)
        if c:
            current[rel] = c
        for kind, n in c.items():
            totals[kind] += n
            limit = baseline.get(rel, {}).get(kind, 0)
            if n > limit:
                failures.append((rel, kind, n, limit, [f'{rel}:{num}: {code[:160]}' for num, k, code in kept if k == kind]))
    stale = []
    for rel, kinds in sorted(allowed.items()):
        present = {kind for _, kind, _ in found.get(rel, [])}
        stale.extend(f'{rel}: {kind}' for kind in kinds if kind not in present)
    below = sum(1 for rel, kinds in baseline.items() for kind, limit in kinds.items()
                if current.get(rel, {}).get(kind, 0) < limit)
    return {'failures': failures, 'stale': stale, 'totals': totals, 'current': current,
            'allowed_hits': allowed_hits, 'below': below}


def updated_baseline(data: dict, current: dict, allow_increase: bool) -> dict:
    baseline = data['baseline']
    new = {}
    for rel in sorted(set(baseline) | set(current)):
        row = {}
        for kind in KINDS:
            now = current.get(rel, {}).get(kind, 0)
            was = baseline.get(rel, {}).get(kind, 0)
            value = now if allow_increase else min(now, was)
            if value:
                row[kind] = value
        if row:
            new[rel] = row
    return new


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--list', action='store_true', help='print every current hit')
    parser.add_argument('--summary', action='store_true', help='print totals per kind and the top files')
    parser.add_argument('--update', action='store_true', help='lower the baseline to the current tree')
    parser.add_argument('--allow-increase', action='store_true', help='with --update, also raise counts')
    args = parser.parse_args(argv)

    data = load_baseline()
    found = scan()
    result = evaluate(found, data)
    allowed = data['allowed']

    if args.list:
        for rel, hits in sorted(found.items()):
            for number, kind, code in hits:
                tag = ' (allowed)' if kind in allowed.get(rel, {}) else ''
                print(f'{rel}:{number}: {kind}{tag}: {code[:160]}')
    if args.summary:
        for kind in KINDS:
            files = sorted(((n.get(kind, 0), rel) for rel, n in result['current'].items() if n.get(kind)), reverse=True)
            print(f'[{CATEGORY[kind]}] {kind}: {result["totals"][kind]} in {len(files)} file(s)')
            for n, rel in files[:5]:
                print(f'      {n:4d}  {rel}')

    if args.update:
        data['baseline'] = updated_baseline(data, result['current'], args.allow_increase)
        for row in result['stale']:
            rel, kind = row.split(': ', 1)
            allowed.get(rel, {}).pop(kind, None)
            if rel in allowed and not allowed[rel]:
                del allowed[rel]
        data['_doc'] = ('Ratchet for tools/check_v3_standard.py (design system v3 owner standard). Counts only go '
                        'down: run `python3 tools/check_v3_standard.py --update` after fixing hits.')
        BASELINE.write_text(json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True) + '\n', encoding='utf-8')
        total = sum(sum(r.values()) for r in data['baseline'].values())
        print(f'updated {BASELINE.relative_to(ROOT)}: {total} baselined hits')
        if not args.allow_increase and result['failures']:
            print('note: new violations were not baselined (use --allow-increase only after review)')
        return 0 if args.allow_increase or not result['failures'] else 1

    summary = ', '.join(f'{k} {result["totals"][k]}' for k in KINDS)
    if result['stale'] and not result['failures']:
        print('FAIL v3 standard: stale "allowed" entries (no hit left; remove them from the baseline):')
        for row in result['stale']:
            print(f'  {row}')
        return 1
    if result['failures']:
        print('FAIL v3 standard: new violations of the owner standard (design system v3 §3/§5/§6/§7/§8/§10.1):')
        for rel, kind, n, limit, lines in result['failures']:
            print(f'  {rel}: {kind} {n} > baseline {limit}')
            for line in lines[:8]:
                print(f'    {line}')
        print('Pop-ups: one of the 5 tiers (.cyLayeredSheet / .cySheet(), .cyFullScreenGlassCover, CYGlassSheetCard,')
        print('CYFluidMenu, CYDynamicIslandToast); switching pop-ups: CYFloatingCard + .cyCardSheet; one primary per')
        print('screen, .cy(...) button styles, CYDS.Tone.link; grouped dark forms; native Toggle; CYProgressiveCardBlur;')
        print('player roots dark. Intentional exceptions go in "allowed" with a reason.')
        return 1
    print(f'PASS v3 standard: {summary}; {result["allowed_hits"]} allowed hit(s); '
          f'{result["below"]} count(s) below baseline (run --update to ratchet down)')
    return 0


if __name__ == '__main__':
    sys.exit(main())
