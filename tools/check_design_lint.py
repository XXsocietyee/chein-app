#!/usr/bin/env python3
"""CB61 design lint + G11 design-system lint. This is a text scan, not a Swift compiler or runtime test.

Part 1 (CB61). Fails when an App/*.swift file outside App/DesignSystem and App/Theme contains
a raw hex color, a fixed font size, or a violet color, unless that file is
allowlisted with the exact per-kind counts already present on this tree.
A new hit, including one added to an allowlisted file, fails. DesignSystem
and Theme keep the literal tokens the views are supposed to call.

Part 2 (G11, docs/design-ref/DESIGN-SYSTEM.md §5; usage guide docs/design-system.md). One design system:
  system button style   `.buttonStyle(.borderedProminent / .bordered / .borderless)`, `.buttonBorderShape(`,
                        `.controlSize(` on a button outside App/DesignSystem -> `CYButton` (ONE size, 52 pt;
                        4 kinds) or `.buttonStyle(.cy(kind))`
  custom button style   `struct …: ButtonStyle` / `PrimitiveButtonStyle` outside App/DesignSystem
  button size           a removed button size (owner verdict §6.1: one size): `size: .m / .s / .md / .sm / .xs`
                        on a CY button or button style, or `.cy(kind, .m)`. Drop the argument.
  raw material          `.ultraThinMaterial` / `.thinMaterial` / `.regularMaterial` / `.thickMaterial` /
                        `.ultraThickMaterial` / `.bar` drawn by a screen (§6.2: glass is Apple's native glass)
                        -> `.cyGlass(in:)`, `CYGlassIconButton`, `CYPhotoCard`
  option sheet          `CYOptionSheet(` outside App/DesignSystem (§7 native first: an action list is the native
                        `confirmationDialog` / `Menu`) -> `.cyOptionDialog(...)` or `CYOptionMenu`
  footer bar            `CYFooterBar(` outside App/DesignSystem (§6.3: the page primary floats with no bar or
                        background behind it) -> `.cyFloatingPrimary { CYButton(…) }`
  light background      a white / light surface or a forced light scheme in a player view (the player app is
                        always dark): `.background(Color.white…)`, `Color.white.ignoresSafeArea`,
                        `.presentationBackground(Color.white…)`, `.listRowBackground(Color.white…)`,
                        `.preferredColorScheme(.light)`, `.environment(\.colorScheme, .light)`,
                        `.toolbarColorScheme(.light…)`. Merchant files (path contains "Merchant") and DEBUG
                        fixtures (App/DesignFixtures/, App/NativeGallery/) are not player views.
The violations already on the tree are listed per file in tools/design_lint_baseline.json. A count above a
file's baseline fails; a count below it passes, and `--update` lowers the baseline (it never raises a count).
Migration lanes burn their files down to zero.

  python3 tools/check_design_lint.py                    # check (both parts, then the typography ratchet)
  python3 tools/check_design_lint.py --report App/Roam  # G11 hits, with lines, for files under a path prefix
  python3 tools/check_design_lint.py --update           # lower the G11 baseline to the current tree

Part 3 (G11 motion, docs/design-ref/DESIGN-MOTION-SPEC.md §6.2; docs/parity-g11/motion.md). One motion system:
  raw animation curve     `.spring(` / `.easeOut(` / `.easeIn(` / `.easeInOut(` / `.linear(` / `.snappy(` / `.smooth(` /
                          `.bouncy(` / `.timingCurve(` / `.interactiveSpring(` / `.interpolatingSpring(`, a bare system
                          curve (`withAnimation(.smooth)`, `.animation(.default, value:)`) or `withAnimation { }`
                          outside App/DesignSystem -> a `CYMotion` token
  raw animation duration  `duration:` / `withDuration:` / `response:` / `.delay(` with a number literal outside
                          App/DesignSystem -> `CYMotion.Duration` / `Delay` / `Stagger`
Per-file baseline in tools/motion_lint_baseline.json, same ratchet (`--update` lowers it; a new hit fails).

  python3 tools/check_design_lint.py --report-motion App/Roam   # motion hits, with lines
"""
import json
import re
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXCLUDED_PREFIXES = ('App/DesignSystem/', 'App/Theme/')
RAW_HEX = 'raw hex color'
FIXED_FONT = 'fixed font size'
VIOLET = 'violet color'
KINDS = (RAW_HEX, FIXED_FONT, VIOLET)

# Files that already violate the rule on this tree, with the hit count of
# each kind. Keyed by file so a clean file stays clean and a new hit fails.
ALLOWLIST = {}

HEX_COLOR = re.compile(
    r'(?<![\w])(?:"#[0-9A-Fa-f]{8}"|"#[0-9A-Fa-f]{6}"|"#[0-9A-Fa-f]{3}"'
    r'|#[0-9A-Fa-f]{8}\b|#[0-9A-Fa-f]{6}\b|\b0x[0-9A-Fa-f]{6}\b)'
)
FIXED_FONT_SIZE = re.compile(
    r'\.system\s*\(\s*size\s*:'
    r'|\bsystemFont\s*\(\s*ofSize\s*:'
    r'|\bboldSystemFont\s*\(\s*ofSize\s*:'
    r'|\bitalicSystemFont\s*\(\s*ofSize\s*:'
    r'|\bmonospacedSystemFont\s*\(\s*ofSize\s*:'
    r'|\bmonospacedDigitSystemFont\s*\(\s*ofSize\s*:'
    r'|\bUIFont\s*\(\s*name\s*:'
    r'|\bFont\.custom\s*\('
    r'|\.font\s*\(\s*\.custom\s*\('
)
VIOLET_NAME = re.compile(
    r'(?<![A-Za-z0-9_])(?:system)?(?:violet|purple)(?![A-Za-z0-9_])',
    re.IGNORECASE,
)
COLOR_CALL = re.compile(r'(?<![\w.])(?:Color|UIColor)\s*\(')
NUMBER = r'(?:\d+\.\d+|\d+|\.\d+)'


class Finding:
    def __init__(self, line, kind, text):
        self.line = line
        self.kind = kind
        self.text = text


def line_number(text, index):
    return text.count('\n', 0, index) + 1


def line_text(text, index):
    start = text.rfind('\n', 0, index) + 1
    end = text.find('\n', index)
    if end < 0:
        end = len(text)
    snippet = text[start:end].strip()
    if len(snippet) > 180:
        return snippet[:177] + '...'
    return snippet


def hue_saturation_value(red, green, blue):
    maximum = max(red, green, blue)
    minimum = min(red, green, blue)
    delta = maximum - minimum
    if delta == 0:
        hue = 0.0
    elif maximum == red:
        hue = (60.0 * ((green - blue) / delta) + 360.0) % 360.0
    elif maximum == green:
        hue = 60.0 * ((blue - red) / delta) + 120.0
    else:
        hue = 60.0 * ((red - green) / delta) + 240.0
    saturation = 0.0 if maximum == 0 else delta / maximum
    return hue, saturation, maximum


def is_violet_rgb(red, green, blue):
    """Brand violet and SwiftUI purple sit around hue 245–295, not blue or pink."""
    if min(red, green, blue) < 0:
        return False
    if max(red, green, blue) > 1:
        if max(red, green, blue) > 255:
            return False
        red, green, blue = red / 255.0, green / 255.0, blue / 255.0
    hue, saturation, value = hue_saturation_value(red, green, blue)
    return 245.0 <= hue <= 295.0 and saturation >= 0.20 and value >= 0.20


def hex_digits(token):
    if token.startswith('"'):
        token = token[1:-1]
    if token.startswith('#'):
        token = token[1:]
    elif token.lower().startswith('0x'):
        token = token[2:]
    if len(token) == 3:
        token = ''.join(character * 2 for character in token)
    return token[:6]


def hex_is_violet(token):
    digits = hex_digits(token)
    red = int(digits[0:2], 16)
    green = int(digits[2:4], 16)
    blue = int(digits[4:6], 16)
    return is_violet_rgb(red, green, blue)


def component(arguments, name):
    match = re.search(
        rf'(?<![\w.]){name}\s*:\s*({NUMBER})(?:\s*/\s*({NUMBER}))?',
        arguments,
    )
    if match is None:
        return None
    value = float(match.group(1))
    if match.group(2) is not None:
        denominator = float(match.group(2))
        if denominator == 0:
            return None
        value /= denominator
    return value


def argument_list(text, open_paren):
    depth = 1
    index = open_paren + 1
    while index < len(text) and depth:
        if text[index] == '(':
            depth += 1
        elif text[index] == ')':
            depth -= 1
        index += 1
    if depth:
        return None
    return text[open_paren + 1:index - 1]


def violet_color_calls(text):
    found = []
    for match in COLOR_CALL.finditer(text):
        arguments = argument_list(text, match.end() - 1)
        if arguments is None:
            continue
        red, green, blue = component(arguments, 'red'), component(arguments, 'green'), component(arguments, 'blue')
        if None not in (red, green, blue) and is_violet_rgb(red, green, blue):
            found.append(match.start())
            continue
        hue = component(arguments, 'hue')
        saturation = component(arguments, 'saturation')
        brightness = component(arguments, 'brightness')
        if None in (hue, saturation, brightness):
            continue
        degrees = hue if hue > 1 else hue * 360.0
        if 245.0 <= degrees <= 295.0 and saturation >= 0.20 and brightness >= 0.20 and max(saturation, brightness) <= 1:
            found.append(match.start())
    return found


def findings_in(text):
    found = []
    for match in HEX_COLOR.finditer(text):
        found.append(Finding(line_number(text, match.start()), RAW_HEX, line_text(text, match.start())))
        if hex_is_violet(match.group(0)):
            found.append(Finding(line_number(text, match.start()), VIOLET, line_text(text, match.start())))
    for match in FIXED_FONT_SIZE.finditer(text):
        found.append(Finding(line_number(text, match.start()), FIXED_FONT, line_text(text, match.start())))
    for match in VIOLET_NAME.finditer(text):
        found.append(Finding(line_number(text, match.start()), VIOLET, line_text(text, match.start())))
    for index in violet_color_calls(text):
        found.append(Finding(line_number(text, index), VIOLET, line_text(text, index)))
    return found


def counts_of(items):
    counts = {}
    for item in items:
        counts[item.kind] = counts.get(item.kind, 0) + 1
    return counts


def swift_files(root):
    app = root / 'App'
    if not app.is_dir():
        return []
    files = []
    for path in app.rglob('*.swift'):
        if not path.is_file():
            continue
        relative = path.relative_to(root).as_posix()
        if relative.startswith(EXCLUDED_PREFIXES):
            continue
        files.append((relative, path))
    return sorted(files)


def scan(root):
    """Return path -> findings for files that contain at least one hit."""
    result = {}
    for relative, path in swift_files(root):
        items = findings_in(path.read_text(encoding='utf-8'))
        if items:
            result[relative] = items
    return result


def validate_allowlist():
    seen = set()
    for path, counts in ALLOWLIST.items():
        if path in seen or not path.startswith('App/') or path.startswith(EXCLUDED_PREFIXES) or not path.endswith('.swift'):
            raise SystemExit('invalid design-lint allowlist path: ' + path)
        seen.add(path)
        if type(counts) is not dict or not counts:
            raise SystemExit('design-lint allowlist entry must name at least one kind: ' + path)
        for kind, count in counts.items():
            if kind not in KINDS or type(count) is not int or count < 1:
                raise SystemExit('invalid design-lint allowlist count: ' + path)


def problems(actual, existing):
    """actual maps a path to its findings. Missing allowlisted files are skipped."""
    issues = []
    paths = sorted(set(ALLOWLIST) | set(actual))
    for path in paths:
        if path not in existing and path not in actual:
            continue
        got = counts_of(actual.get(path, []))
        expected = ALLOWLIST.get(path, {})
        if got != expected:
            issues.append((path, expected, got, actual.get(path, [])))
    return issues


def check_rules():
    def kinds(sample):
        return sorted({item.kind for item in findings_in(sample)})

    expected = {
        '#725 command': [],
        'let color = "#2E6D5A"': [RAW_HEX],
        '// local #2F6DF0': [RAW_HEX],
        '#FFFFFF': [RAW_HEX],
        '#EDE9FE': [RAW_HEX],
        '.font(.body)': [],
        '.font(.system(size: 44))': [FIXED_FONT],
        '.listSectionSpacing(.custom(20))': [],
        'percent.font = .preferredFont(forTextStyle: .headline)': [],
        'tint: .purple': [VIOLET],
        '// the old AI token is purple.': [VIOLET],
        'Color(red: 0.36, green: 0.75, blue: 0.42)': [],
        'UIColor(red: 0.40, green: 0.72, blue: 1.0, alpha: 1)': [],
        'UIColor(red: 124.0/255, green: 1, blue: 138.0/255, alpha: 0.20)': [],
        'Color(red: min(1.0, (192.0 + shade * 52.0) / 255.0), green: 0.2, blue: 0.1)': [],
    }
    for sample, want in expected.items():
        got = kinds(sample)
        if got != want:
            raise SystemExit(f'design-lint rule mismatch for {sample!r}: {got} != {want}')
    for sample in ('#7A5CFF', '0x7A5CFF', '#6A4AF0', '#C4B5FD', 'Color(red: 122.0/255, green: 92.0/255, blue: 255.0/255)'):
        got = kinds(sample)
        if VIOLET not in got:
            raise SystemExit('design-lint missed a violet color: ' + sample)
    if RAW_HEX not in kinds('#7A5CFF') or RAW_HEX not in kinds('0x7A5CFF'):
        raise SystemExit('design-lint missed a raw hex color')
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        (root / 'App' / 'DesignSystem').mkdir(parents=True)
        (root / 'App' / 'Theme').mkdir()
        (root / 'App' / 'DesignSystem' / 'Token.swift').write_text('let c = "#7A5CFF"\n.font(.system(size: 40))\n', encoding='utf-8')
        (root / 'App' / 'Theme' / 'Theme.swift').write_text('let c = Color.purple\n', encoding='utf-8')
        (root / 'App' / 'Clean.swift').write_text('Text("hello").font(.body)\n', encoding='utf-8')
        (root / 'App' / 'Dirty.swift').write_text('let c = "#7A5CFF"\n', encoding='utf-8')
        found = scan(root)
        if set(found) != {'App/Dirty.swift'}:
            raise SystemExit('design-lint scanned DesignSystem, Theme, or a clean file: ' + repr(sorted(found)))
        if counts_of(found['App/Dirty.swift']) != {RAW_HEX: 1, VIOLET: 1}:
            raise SystemExit('design-lint miscounted a hex violet')
    if problems({}, set()):
        raise SystemExit('design-lint rejected a tree with no scanned hits')
    if not problems({'App/New.swift': [Finding(1, FIXED_FONT, '.system(size:')]}, {'App/New.swift'}):
        raise SystemExit('design-lint allowed a new fixed font size')
    welcome = [Finding(1, FIXED_FONT, '.system(size:')]
    # The production allowlist is empty. These two checks still prove a listed
    # file cannot grow a hit or keep an entry after the hit is gone.
    previous = ALLOWLIST.get('App/WelcomeView.swift')
    ALLOWLIST['App/WelcomeView.swift'] = {FIXED_FONT: 1}
    try:
        if not problems({'App/WelcomeView.swift': welcome * 2}, {'App/WelcomeView.swift'}):
            raise SystemExit('design-lint allowed an extra fixed font size in an allowlisted file')
        if not problems({}, {'App/WelcomeView.swift'}):
            raise SystemExit('design-lint kept a stale allowlist entry')
    finally:
        if previous is None:
            ALLOWLIST.pop('App/WelcomeView.swift', None)
        else:
            ALLOWLIST['App/WelcomeView.swift'] = previous


def main():
    check_rules()
    validate_allowlist()
    files = swift_files(ROOT)
    actual = {}
    for relative, path in files:
        items = findings_in(path.read_text(encoding='utf-8'))
        if items:
            actual[relative] = items
    existing = {path for path in ALLOWLIST if (ROOT / path).is_file()} | set(actual)
    issues = problems(actual, existing)
    if issues:
        for path, expected, got, items in issues:
            if not items:
                print(f'{path}: allowlisted {expected} but no longer contains a raw hex color, fixed font size, or violet color')
                continue
            for item in items:
                print(f'{path}:{item.line}: {item.kind}: {item.text}')
            if path in ALLOWLIST and got != expected:
                print(f'{path}: allowlisted {expected} but found {got}')
        print(f'FAIL design lint: {len(issues)} file(s) differ from the allowlist of {len(ALLOWLIST)}')
        return 1
    hits = sum(sum(counts.values()) for counts in ALLOWLIST.values())
    print(
        f'PASS design lint: scanned {len(files)} App Swift files outside DesignSystem and Theme; '
        f'allowlist {len(ALLOWLIST)} files ({hits} existing violations)'
    )
    return 0


# ---------------------------------------------------------------------------------------------------------
# Part 2: G11 design-system rules with a per-file baseline.

G11_BASELINE = ROOT / 'tools' / 'design_lint_baseline.json'
SYSTEM_BUTTON = 'system button style'
CUSTOM_BUTTON = 'custom button style'
LIGHT_BACKGROUND = 'light background'
BUTTON_SIZE = 'button size'
RAW_MATERIAL = 'raw material'
FOOTER_BAR = 'footer bar'
OPTION_SHEET = 'option sheet'
G11_KINDS = (SYSTEM_BUTTON, CUSTOM_BUTTON, LIGHT_BACKGROUND, BUTTON_SIZE, RAW_MATERIAL, FOOTER_BAR, OPTION_SHEET)
NOT_PLAYER_PREFIXES = ('App/DesignFixtures/', 'App/NativeGallery/')

SYSTEM_BUTTON_PATTERNS = (
    re.compile(r'\.buttonStyle\s*\(\s*\.(?:borderedProminent|bordered|borderless)\b'),
    re.compile(r'\b(?:BorderedProminentButtonStyle|BorderedButtonStyle|BorderlessButtonStyle)\s*\('),
    re.compile(r'\.buttonBorderShape\s*\('),
)
# `.controlSize(` sizes a system button. A spinner's size (`ProgressView().controlSize(.small)`) is not a button.
CONTROL_SIZE_PATTERN = re.compile(r'\.controlSize\s*\(')
# v2 (owner verdicts, DESIGN-SYSTEM.md §6).
BUTTON_SIZE_PATTERNS = (
    re.compile(r'(?:CYButton|ButtonStyle)\b[^\n]*\bsize:\s*\.(?:m|s|md|sm|xs)\b'),
    re.compile(r'\.cy\(\s*\.\w+\s*,\s*\.(?:m|s|md|sm|xs)\b'),
)
RAW_MATERIAL_PATTERN = re.compile(r'\.(?:ultraThin|thin|regular|thick|ultraThick)Material\b')
FOOTER_BAR_PATTERN = re.compile(r'\bCYFooterBar\s*[({]')
OPTION_SHEET_PATTERN = re.compile(r'\bCYOptionSheet\s*\(')
CUSTOM_BUTTON_PATTERN = re.compile(r'\bstruct\s+\w+\s*(?:<[^>]*>)?\s*:\s*[^{]*\b(?:Primitive)?ButtonStyle\b')
WHITE = r'(?:Color\.white|\.white|Color\(\s*\.white\s*\)|Color\(\s*uiColor:\s*\.white\s*\)|Color\(\s*white:\s*(?:1(?:\.0+)?|0?\.9\d*)\s*\))'
LIGHT_BACKGROUND_PATTERNS = (
    re.compile(r'\.(?:background|presentationBackground|listRowBackground|toolbarBackground)\s*\(\s*' + WHITE + r'(?!\s*\.opacity)'),
    re.compile(r'Color\.white\s*\.ignoresSafeArea\b'),
    re.compile(r'\.preferredColorScheme\s*\(\s*\.light\s*\)'),
    re.compile(r'\.environment\s*\(\s*\\\.colorScheme\s*,\s*\.light\s*\)'),
    re.compile(r'\.toolbarColorScheme\s*\(\s*\.light\b'),
)


def is_player_view(relative):
    """Merchant files and DEBUG fixtures are not player views. Everything else in App/ is."""
    return 'Merchant' not in relative and not relative.startswith(NOT_PLAYER_PREFIXES)


def g11_findings_in(relative, text):
    found = []
    previous = ''
    for number, raw in enumerate(text.split('\n'), 1):
        line = raw.strip()
        if not line or line.startswith('//') or '#Preview' in line:
            continue
        code = line.split(' // ')[0]
        for pattern in SYSTEM_BUTTON_PATTERNS:
            for _ in pattern.finditer(code):
                found.append(Finding(number, SYSTEM_BUTTON, line[:180]))
        if CONTROL_SIZE_PATTERN.search(code) and 'ProgressView' not in code and 'ProgressView' not in previous:
            found.append(Finding(number, SYSTEM_BUTTON, line[:180]))
        previous = code
        if CUSTOM_BUTTON_PATTERN.search(code):
            found.append(Finding(number, CUSTOM_BUTTON, line[:180]))
        for pattern in BUTTON_SIZE_PATTERNS:
            for _ in pattern.finditer(code):
                found.append(Finding(number, BUTTON_SIZE, line[:180]))
        for _ in RAW_MATERIAL_PATTERN.finditer(code):
            found.append(Finding(number, RAW_MATERIAL, line[:180]))
        for _ in FOOTER_BAR_PATTERN.finditer(code):
            found.append(Finding(number, FOOTER_BAR, line[:180]))
        for _ in OPTION_SHEET_PATTERN.finditer(code):
            found.append(Finding(number, OPTION_SHEET, line[:180]))
        if is_player_view(relative):
            for pattern in LIGHT_BACKGROUND_PATTERNS:
                for _ in pattern.finditer(code):
                    found.append(Finding(number, LIGHT_BACKGROUND, line[:180]))
    return found


def g11_scan(root):
    result = {}
    for relative, path in swift_files(root):
        items = g11_findings_in(relative, path.read_text(encoding='utf-8'))
        if items:
            result[relative] = items
    return result


def g11_counts(actual):
    return {path: counts_of(items) for path, items in sorted(actual.items())}


def g11_read_baseline(path=None):
    path = path or G11_BASELINE
    if not path.is_file():
        return {}
    data = json.loads(path.read_text(encoding='utf-8'))
    files = data.get('files', {})
    for relative, counts in files.items():
        if not relative.startswith('App/') or relative.startswith(EXCLUDED_PREFIXES) or not relative.endswith('.swift'):
            raise SystemExit('invalid G11 design-lint baseline path: ' + relative)
        for kind, count in counts.items():
            if kind not in G11_KINDS or type(count) is not int or count < 1:
                raise SystemExit('invalid G11 design-lint baseline count: ' + relative)
    return files


def g11_write_baseline(files, path=None):
    """One file per line, sorted, so two lanes that clean different files do not conflict."""
    path = path or G11_BASELINE
    lines = ['{', '  "note": "G11 design-system lint baseline: violations per file on this tree. Only lower it (python3 tools/check_design_lint.py --update). Target: empty.",']
    totals = {kind: 0 for kind in G11_KINDS}
    for counts in files.values():
        for kind, count in counts.items():
            totals[kind] += count
    lines.append('  "totals": ' + json.dumps(totals, ensure_ascii=False) + ',')
    lines.append('  "files": {')
    rows = ['    ' + json.dumps(relative) + ': ' + json.dumps(files[relative], ensure_ascii=False, sort_keys=True) for relative in sorted(files)]
    lines.append(',\n'.join(rows))
    lines.append('  }')
    lines.append('}')
    path.write_text('\n'.join(lines) + '\n', encoding='utf-8')


def g11_problems(actual_counts, baseline):
    """A kind above its file's baseline (0 when the file is not listed) is a problem."""
    issues = []
    for relative in sorted(actual_counts):
        for kind in G11_KINDS:
            got = actual_counts[relative].get(kind, 0)
            allowed = baseline.get(relative, {}).get(kind, 0)
            if got > allowed:
                issues.append((relative, kind, allowed, got))
    return issues


def g11_lowered(actual_counts, baseline):
    """The baseline after a ratchet: never above the old value, never above the tree."""
    lowered = {}
    for relative, counts in baseline.items():
        kept = {}
        for kind, allowed in counts.items():
            now = min(allowed, actual_counts.get(relative, {}).get(kind, 0))
            if now > 0:
                kept[kind] = now
        if kept:
            lowered[relative] = kept
    return lowered


def g11_check_rules():
    def kinds(sample, relative='App/Home.swift'):
        return sorted({item.kind for item in g11_findings_in(relative, sample)})

    expected = {
        'Button("Go") {}.buttonStyle(.borderedProminent)': [SYSTEM_BUTTON],
        '.buttonStyle(.bordered)': [SYSTEM_BUTTON],
        '.buttonStyle(.borderless)': [SYSTEM_BUTTON],
        '.controlSize(.large)': [SYSTEM_BUTTON],
        'ProgressView().controlSize(.small)': [],
        'ProgressView()\n    .controlSize(.small)': [],
        '.buttonBorderShape(.capsule)': [SYSTEM_BUTTON],
        '.buttonStyle(.plain)': [],
        '.buttonStyle(.cy(.secondary))': [],
        '.buttonStyle(.cy(.secondary, .m))': [BUTTON_SIZE],
        '.buttonStyle(CYDSButtonStyle(kind: .primary, size: .l))': [],
        'CYButton("Go", variant: .primary, size: .l) {}': [],
        'CYButton("Go", variant: .secondary, size: .m) {}': [BUTTON_SIZE],
        '.buttonStyle(CYPrimaryButtonStyle(isFullWidth: true, size: .sm))': [BUTTON_SIZE],
        'CYAvatarView(url: nil, name: "A", size: .sm)': [],
        '.background(.ultraThinMaterial, in: Capsule())': [RAW_MATERIAL],
        '.cyGlass(in: Capsule())': [],
        'CYFooterBar { CYButton("Go") {} }': [FOOTER_BAR],
        '.cyFloatingPrimary { CYButton("Go") {} }': [],
        'CYOptionSheet(title: "More", items: items, onSelect: pick, onClose: close)': [OPTION_SHEET],
        '.cyOptionDialog("More", isPresented: $open, items: items, onSelect: pick)': [],
        'struct MyStyle: ButtonStyle {': [CUSTOM_BUTTON],
        'private struct Press<T>: PrimitiveButtonStyle {': [CUSTOM_BUTTON],
        'extension ButtonStyle where Self == CYDSButtonStyle {': [],
        '.background(Color.white)': [LIGHT_BACKGROUND],
        '.background(.white, in: Capsule())': [LIGHT_BACKGROUND],
        '.background(Color.white.opacity(0.08))': [],
        'Color.white.ignoresSafeArea()': [LIGHT_BACKGROUND],
        '.preferredColorScheme(.light)': [LIGHT_BACKGROUND],
        '.environment(\\.colorScheme, .light)': [LIGHT_BACKGROUND],
        '.preferredColorScheme(.dark)': [],
        '.foregroundStyle(Color.white)': [],
        '// .buttonStyle(.bordered) was here': [],
        '#Preview { V().preferredColorScheme(.light) }': [],
    }
    for sample, want in expected.items():
        got = kinds(sample)
        if got != want:
            raise SystemExit(f'G11 design-lint rule mismatch for {sample!r}: {got} != {want}')
    if kinds('.background(Color.white)', 'App/MerchantHomeView.swift') or kinds('.preferredColorScheme(.light)', 'App/DesignFixtures/A.swift'):
        raise SystemExit('G11 design-lint treated a merchant file or a fixture as a player view')
    if kinds('.buttonStyle(.bordered)', 'App/MerchantHomeView.swift') != [SYSTEM_BUTTON]:
        raise SystemExit('G11 design-lint skipped a button in a merchant file')
    one = {'App/A.swift': {SYSTEM_BUTTON: 2}}
    if g11_problems(one, {'App/A.swift': {SYSTEM_BUTTON: 2}}) or g11_problems({}, one):
        raise SystemExit('G11 design-lint rejected a tree at or below its baseline')
    if not g11_problems(one, {'App/A.swift': {SYSTEM_BUTTON: 1}}) or not g11_problems(one, {}):
        raise SystemExit('G11 design-lint allowed a new violation')
    if g11_lowered({'App/A.swift': {SYSTEM_BUTTON: 1}}, {'App/A.swift': {SYSTEM_BUTTON: 2, LIGHT_BACKGROUND: 1}, 'App/B.swift': {CUSTOM_BUTTON: 1}}) != {'App/A.swift': {SYSTEM_BUTTON: 1}}:
        raise SystemExit('G11 design-lint ratchet did not lower the baseline')
    if g11_lowered({'App/A.swift': {SYSTEM_BUTTON: 5}}, {'App/A.swift': {SYSTEM_BUTTON: 2}}) != {'App/A.swift': {SYSTEM_BUTTON: 2}}:
        raise SystemExit('G11 design-lint ratchet raised a count')
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        (root / 'App' / 'DesignSystem').mkdir(parents=True)
        (root / 'App' / 'DesignSystem' / 'Kit.swift').write_text('struct S: ButtonStyle {}\n', encoding='utf-8')
        (root / 'App' / 'Page.swift').write_text('x.buttonStyle(.bordered)\n.background(Color.white)\n', encoding='utf-8')
        found = g11_counts(g11_scan(root))
        if found != {'App/Page.swift': {SYSTEM_BUTTON: 1, LIGHT_BACKGROUND: 1}}:
            raise SystemExit('G11 design-lint scanned DesignSystem or miscounted: ' + repr(found))
        target = root / 'baseline.json'
        g11_write_baseline(found, target)
        if g11_read_baseline(target) != found:
            raise SystemExit('G11 design-lint baseline does not round-trip')


def g11_main(arguments):
    g11_check_rules()
    actual = g11_scan(ROOT)
    actual_counts = g11_counts(actual)
    baseline = g11_read_baseline()
    if '--report' in arguments:
        prefixes = tuple(a for a in arguments if not a.startswith('--')) or ('App/',)
        total = 0
        for relative, items in sorted(actual.items()):
            if not relative.startswith(prefixes):
                continue
            for item in items:
                total += 1
                print(f'{relative}:{item.line}: {item.kind}: {item.text}')
        print(f'G11 design lint report: {total} hit(s) under {", ".join(prefixes)}')
        return 0
    if '--update' in arguments:
        if '--init' in arguments:
            lowered = actual_counts
        else:
            lowered = g11_lowered(actual_counts, baseline)
        g11_write_baseline(lowered, G11_BASELINE)
        baseline = lowered
        print(f'G11 design lint baseline written: {len(lowered)} file(s)')
    issues = g11_problems(actual_counts, baseline)
    if issues:
        for relative, kind, allowed, got in issues:
            for item in actual[relative]:
                if item.kind == kind:
                    print(f'{relative}:{item.line}: {kind}: {item.text}')
            print(f'{relative}: {kind} {got} > baseline {allowed}')
        print(f'FAIL G11 design lint: {len(issues)} new violation group(s). Use CYButton / .buttonStyle(.cy(kind)), cyGlass and the '
              'dark player tokens (docs/design-system.md); tools/design_lint_baseline.json may only go down.')
        return 1
    remaining = {kind: 0 for kind in G11_KINDS}
    for counts in actual_counts.values():
        for kind, count in counts.items():
            remaining[kind] += count
    below = 0
    for relative, counts in baseline.items():
        for kind, allowed in counts.items():
            if actual_counts.get(relative, {}).get(kind, 0) < allowed:
                below += 1
    summary = ', '.join(f'{kind} {remaining[kind]}' for kind in G11_KINDS)
    print(f'PASS G11 design lint: {summary} remaining in {len(actual_counts)} file(s); '
          f'{below} count(s) below baseline (run --update to ratchet down)')
    return 0


# ---------------------------------------------------------------------------------------------------------
# Part 3: G11 motion rules (docs/design-ref/DESIGN-MOTION-SPEC.md §6.2; docs/parity-g11/motion.md).

MOTION_BASELINE = ROOT / 'tools' / 'motion_lint_baseline.json'
RAW_CURVE = 'raw animation curve'
RAW_DURATION = 'raw animation duration'
MOTION_KINDS = (RAW_CURVE, RAW_DURATION)
CURVE_NAMES = r'(?:spring|easeIn|easeOut|easeInOut|linear|interactiveSpring|interpolatingSpring|snappy|smooth|bouncy|timingCurve)'
RAW_CURVE_PATTERNS = (
    # `.spring(response: …)`, `.easeOut(duration: …)`, `Animation.timingCurve(…)`
    re.compile(r'(?<![\w)\]])(?:Animation)?\.' + CURVE_NAMES + r'\s*\('),
    # a bare system curve handed to an animation call: `withAnimation(.smooth)`, `.animation(.default, value:)`
    re.compile(r'(?:\banimation|\bwithAnimation|\banimated|\bcyAnimation)\s*\(\s*(?:Animation)?\.(?:default|' + CURVE_NAMES + r')\s*[,)]'),
    # `withAnimation { … }` uses the system default curve
    re.compile(r'\bwithAnimation\s*(?:\(\s*\))?\s*\{'),
)
RAW_DURATION_PATTERNS = (
    # a labelled argument (`duration: 0.2`), not the else arm of a ternary (`ok ? duration : 4`)
    re.compile(r'\b(?:duration|withDuration|response):\s*-?(?:\d+\.?\d*|\.\d+)(?![\w.])'),
    # `.delay(0.1)` on an animation, not `CYMotion.Stagger.delay(3)` (an index)
    re.compile(r'(?<!Stagger)\.delay\s*\(\s*(?:\d+\.?\d*|\.\d+)(?![\w.])'),
)


def motion_findings_in(relative, text):
    found = []
    for number, raw in enumerate(text.split('\n'), 1):
        line = raw.strip()
        if not line or line.startswith('//') or '#Preview' in line:
            continue
        code = line.split(' // ')[0]
        for pattern in RAW_CURVE_PATTERNS:
            for _ in pattern.finditer(code):
                found.append(Finding(number, RAW_CURVE, line[:180]))
        for pattern in RAW_DURATION_PATTERNS:
            for _ in pattern.finditer(code):
                found.append(Finding(number, RAW_DURATION, line[:180]))
    return found


def motion_scan(root):
    result = {}
    for relative, path in swift_files(root):
        items = motion_findings_in(relative, path.read_text(encoding='utf-8'))
        if items:
            result[relative] = items
    return result


def motion_read_baseline(path=None):
    path = path or MOTION_BASELINE
    if not path.is_file():
        return {}
    files = json.loads(path.read_text(encoding='utf-8')).get('files', {})
    for relative, counts in files.items():
        if not relative.startswith('App/') or relative.startswith(EXCLUDED_PREFIXES) or not relative.endswith('.swift'):
            raise SystemExit('invalid motion-lint baseline path: ' + relative)
        for kind, count in counts.items():
            if kind not in MOTION_KINDS or type(count) is not int or count < 1:
                raise SystemExit('invalid motion-lint baseline count: ' + relative)
    return files


def motion_write_baseline(files, path=None):
    path = path or MOTION_BASELINE
    lines = ['{', '  "note": "G11 motion lint baseline: raw curves and durations per file outside App/DesignSystem. Only lower it (python3 tools/check_design_lint.py --update). Target: empty.",']
    totals = {kind: 0 for kind in MOTION_KINDS}
    for counts in files.values():
        for kind, count in counts.items():
            totals[kind] += count
    lines.append('  "totals": ' + json.dumps(totals, ensure_ascii=False) + ',')
    lines.append('  "files": {')
    rows = ['    ' + json.dumps(relative) + ': ' + json.dumps(files[relative], ensure_ascii=False, sort_keys=True) for relative in sorted(files)]
    lines.append(',\n'.join(rows))
    lines.append('  }')
    lines.append('}')
    path.write_text('\n'.join(lines) + '\n', encoding='utf-8')


def motion_problems(actual_counts, baseline):
    issues = []
    for relative in sorted(actual_counts):
        for kind in MOTION_KINDS:
            got = actual_counts[relative].get(kind, 0)
            allowed = baseline.get(relative, {}).get(kind, 0)
            if got > allowed:
                issues.append((relative, kind, allowed, got))
    return issues


def motion_check_rules():
    def kinds(sample, relative='App/Home.swift'):
        return sorted({item.kind for item in motion_findings_in(relative, sample)})

    both = [RAW_CURVE, RAW_DURATION]
    expected = {
        'withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { on = true }': both,
        '.animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: shown)': both,
        '.animation(.easeOut(duration: EditorMotionSpec.revealSeconds), value: shown)': [RAW_CURVE],
        'let a = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.18)': both,
        '.animation(.default, value: look)': [RAW_CURVE],
        'withAnimation(.smooth) { rate = value }': [RAW_CURVE],
        '.animation(.snappy, value: value)': [RAW_CURVE],
        'withAnimation { open.toggle() }': [RAW_CURVE],
        'withAnimation(CYMotion.enter.delay(0.1)) { shown = true }': [RAW_DURATION],
        'SpringKeyframe(-8, duration: 0.12)': [RAW_DURATION],
        'UIView.animate(withDuration: 0.3) { }': [RAW_DURATION],
        'withAnimation(CYMotion.smooth) { on = true }': [],
        '.cyMotion(.smooth, value: step)': [],
        'CYMotion.animate(.enter, reduceMotion: reduceMotion) { shown = true }': [],
        'withAnimation(CYMotion.enter.delay(CYMotion.Delay.beat)) { shown = true }': [],
        'withAnimation(CYMotion.progress(seconds)) { progress = 1 }': [],
        '.animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: on)': [],
        'await draw.run(duration: seconds, reduceMotion: reduceMotion)': [],
        'let seconds = max(4, duration.isFinite ? duration : 4)': [],
        'try? await Task.sleep(for: .seconds(CYMotion.Stagger.delay(3)))': [],
        'ProgressView().progressViewStyle(.linear)': [],
        '// withAnimation(.easeOut(duration: 0.2)) was here': [],
        'let style = LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)': [],
    }
    for sample, want in expected.items():
        got = kinds(sample)
        if got != want:
            raise SystemExit(f'motion-lint rule mismatch for {sample!r}: {got} != {want}')
    one = {'App/A.swift': {RAW_CURVE: 2}}
    if motion_problems(one, {'App/A.swift': {RAW_CURVE: 2}}) or motion_problems({}, one):
        raise SystemExit('motion lint rejected a tree at or below its baseline')
    if not motion_problems(one, {'App/A.swift': {RAW_CURVE: 1}}) or not motion_problems(one, {}):
        raise SystemExit('motion lint allowed a new raw curve')
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        (root / 'App' / 'DesignSystem').mkdir(parents=True)
        (root / 'App' / 'DesignSystem' / 'CYMotion.swift').write_text('static let press = Animation.spring(duration: 0.2, bounce: 0)\n', encoding='utf-8')
        (root / 'App' / 'Page.swift').write_text('withAnimation(.easeOut(duration: 0.2)) { on = true }\n', encoding='utf-8')
        found = g11_counts(motion_scan(root))
        if found != {'App/Page.swift': {RAW_CURVE: 1, RAW_DURATION: 1}}:
            raise SystemExit('motion lint scanned DesignSystem or miscounted: ' + repr(found))
        target = root / 'baseline.json'
        motion_write_baseline(found, target)
        if motion_read_baseline(target) != found:
            raise SystemExit('motion-lint baseline does not round-trip')


def motion_lowered(actual_counts, baseline):
    lowered = {}
    for relative, counts in baseline.items():
        kept = {}
        for kind, allowed in counts.items():
            now = min(allowed, actual_counts.get(relative, {}).get(kind, 0))
            if now > 0:
                kept[kind] = now
        if kept:
            lowered[relative] = kept
    return lowered


def motion_main(arguments):
    motion_check_rules()
    actual = motion_scan(ROOT)
    actual_counts = g11_counts(actual)
    baseline = motion_read_baseline()
    if '--report-motion' in arguments:
        prefixes = tuple(a for a in arguments if not a.startswith('--')) or ('App/',)
        total = 0
        for relative, items in sorted(actual.items()):
            if not relative.startswith(prefixes):
                continue
            for item in items:
                total += 1
                print(f'{relative}:{item.line}: {item.kind}: {item.text}')
        print(f'G11 motion lint report: {total} hit(s) under {", ".join(prefixes)}')
        return 0
    if '--update' in arguments:
        lowered = actual_counts if '--init-motion' in arguments else motion_lowered(actual_counts, baseline)
        motion_write_baseline(lowered, MOTION_BASELINE)
        baseline = lowered
        print(f'G11 motion lint baseline written: {len(lowered)} file(s)')
    issues = motion_problems(actual_counts, baseline)
    if issues:
        for relative, kind, allowed, got in issues:
            for item in actual[relative]:
                if item.kind == kind:
                    print(f'{relative}:{item.line}: {kind}: {item.text}')
            print(f'{relative}: {kind} {got} > baseline {allowed}')
        print(f'FAIL G11 motion lint: {len(issues)} new violation group(s). Use the CYMotion tokens (cyMotion(_:value:), '
              'CYMotion.animate, CYMotion.Duration / Delay / Stagger; docs/parity-g11/motion.md); '
              'tools/motion_lint_baseline.json may only go down.')
        return 1
    remaining = {kind: 0 for kind in MOTION_KINDS}
    for counts in actual_counts.values():
        for kind, count in counts.items():
            remaining[kind] += count
    summary = ', '.join(f'{kind} {remaining[kind]}' for kind in MOTION_KINDS)
    print(f'PASS G11 motion lint: {summary} remaining in {len(actual_counts)} file(s) outside App/DesignSystem')
    return 0


def main_with_typography():
    """consist-1: the typography / back-button / title ratchet runs in the same gate."""
    arguments = sys.argv[1:]
    if '--report' in arguments:
        return g11_main(arguments)
    if '--report-motion' in arguments:
        return motion_main(arguments)
    status = main()
    status = g11_main(arguments) or status
    status = motion_main(arguments) or status
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import check_typography_lint
    return status or check_typography_lint.run()


if __name__ == '__main__':
    sys.exit(main_with_typography())
