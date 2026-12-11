#!/usr/bin/env python3
"""Generate App/DesignSystem/CYMPTokens.generated.swift from the mini-program design tokens.

Source of truth (owner 12-11, docs/cloud-1209/mp-tokens.md): XXsocietyee/chengyin master
`chengyinhub-xcx/style/tokens.wxss`. Only the base `page { }` block is read: it is the player domain
(consumer-night) every page inherits. The merchant/light blocks stay with `Theme+Generated.swift` / `CYDomainPalette`.

Every `--cy-*` custom property becomes one typed Swift constant under `enum CYMP`:
  colours (hex, rgb/rgba, transparent)        -> `CYMP.Color.<name>: CYRGB`
  lengths (rpx, px)                           -> `CYMP.Length.<name>: CGFloat` (rpx scaled by `CYMP.scale`, px 1:1)
  unitless numbers (line height, opacity, …)  -> `CYMP.Number.<name>: CGFloat`
  durations (ms)                              -> `CYMP.Duration.<name>: Double` (seconds)
  cubic-bezier curves                         -> `CYMP.Curve.<name>: CYMPCurve`
  box shadows                                 -> `CYMP.Shadow.<name>: [CYMPShadow]`
  linear gradients                            -> `CYMP.Gradient.<name>: CYMPGradient`
  viewport heights (vh)                       -> `CYMP.Viewport.<name>: CGFloat` (fraction of the screen height)
  anything else (calc with env(), fonts, …)   -> `CYMP.Raw.<name>: String` (the resolved CSS text)

`var()` chains are resolved inside the block (forward references included); `var(--cy-type-scale)` is 1, so
`calc(28rpx * var(--cy-type-scale))` is 28rpx. Unit rule: pt = rpx × screenWidth / 750 (`CYMP.scale`), px = pt.

  python3 tools/gen_mp_tokens.py                       # regenerate from the committed snapshot
  python3 tools/gen_mp_tokens.py --tokens PATH         # regenerate from a chengyin checkout and refresh the snapshot
  python3 tools/gen_mp_tokens.py --stdout --tokens P   # print only (used by tools/check_mp_tokens.py)
"""
import argparse
import hashlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'App/DesignSystem/CYMPTokens.generated.swift'
SNAPSHOT = ROOT / 'docs/design/mp-tokens.snapshot.wxss'
SOURCE_LABEL = 'XXsocietyee/chengyin master chengyinhub-xcx/style/tokens.wxss, page { } block'

KINDS = ('Color', 'Length', 'Number', 'Duration', 'Curve', 'Shadow', 'Gradient', 'Viewport', 'Raw')


# MARK: - Parsing

def page_block(text):
    """The declarations of the first top-level `page {` rule, comments removed."""
    text = re.sub(r'/\*.*?\*/', '', text, flags=re.S)
    match = re.search(r'(?m)^page\s*\{', text)
    if not match:
        raise SystemExit('gen_mp_tokens: no `page {` block in tokens.wxss')
    depth, index = 1, match.end()
    while depth:
        if index >= len(text):
            raise SystemExit('gen_mp_tokens: unbalanced braces in the page block')
        depth += {'{': 1, '}': -1}.get(text[index], 0)
        index += 1
    return text[match.end():index - 1]


def declarations(block):
    tokens = {}
    for name, value in re.findall(r'(--cy-[\w-]+)\s*:\s*([^;]+);', block):
        tokens[name] = ' '.join(value.split())  # later declarations win, as in CSS
    return tokens


VAR = re.compile(r'var\(\s*(--[\w-]+)\s*(?:,\s*([^()]*(?:\([^()]*\))?[^()]*))?\)')


def resolve(name, tokens, stack=()):
    if name == '--cy-type-scale':
        return '1'
    if name in stack:
        raise SystemExit(f'gen_mp_tokens: var() cycle through {" -> ".join(stack + (name,))}')
    value = tokens[name]

    def substitute(match):
        ref, fallback = match.group(1), match.group(2)
        if ref in tokens or ref == '--cy-type-scale':
            return resolve(ref, tokens, stack + (name,))
        if fallback is not None:
            return fallback.strip()
        raise SystemExit(f'gen_mp_tokens: {name} reads undefined {ref}')

    previous = None
    while previous != value:
        previous, value = value, VAR.sub(substitute, value)
    # calc(Nrpx * 1) after the type scale is substituted.
    value = re.sub(r'calc\(\s*(-?[\d.]+(?:rpx|px))\s*\*\s*1\s*\)', r'\1', value)
    return ' '.join(value.split())


# MARK: - Values

NUMBER = r'-?(?:\d+\.?\d*|\.\d+)'


def parse_color(text):
    text = text.strip()
    if text == 'transparent':
        return (0, 0, 0, 0.0)
    m = re.fullmatch(r'#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})', text)
    if m:
        h = m.group(1)
        if len(h) == 3:
            h = ''.join(c * 2 for c in h)
        alpha = int(h[6:8], 16) / 255 if len(h) == 8 else 1.0
        return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)
    m = re.fullmatch(r'rgba?\(\s*(' + NUMBER + r')\s*,\s*(' + NUMBER + r')\s*,\s*(' + NUMBER + r')\s*(?:,\s*(' + NUMBER + r'))?\s*\)', text)
    if m:
        r, g, b = (int(round(float(m.group(i)))) for i in (1, 2, 3))
        return (r, g, b, float(m.group(4)) if m.group(4) is not None else 1.0)
    return None


def parse_length(text):
    m = re.fullmatch(r'(' + NUMBER + r')(rpx|px)', text.strip())
    if m:
        return float(m.group(1)), m.group(2)
    if text.strip() == '0':
        return 0.0, 'px'
    return None


def split_top(text, sep=','):
    parts, depth, current = [], 0, ''
    for ch in text:
        depth += {'(': 1, ')': -1}.get(ch, 0)
        if ch == sep and depth == 0:
            parts.append(current.strip())
            current = ''
        else:
            current += ch
    parts.append(current.strip())
    return parts


def parse_shadow(text):
    if text.strip() == 'none':
        return []
    shadows = []
    for part in split_top(text):
        inset = False
        words = split_top(part, ' ')
        words = [w for w in words if w]
        if words and words[0] == 'inset':
            inset, words = True, words[1:]
        color = None
        lengths = []
        for word in words:
            c = parse_color(word)
            if c is not None and not re.fullmatch(NUMBER, word):
                color = c
                continue
            length = parse_length(word)
            if length is None:
                return None
            lengths.append(length)
        if color is None or not 2 <= len(lengths) <= 4:
            return None
        while len(lengths) < 4:
            lengths.append((0.0, 'px'))
        shadows.append((inset, lengths, color))
    return shadows


def parse_gradient(text):
    m = re.fullmatch(r'linear-gradient\((.*)\)', text.strip())
    if not m:
        return None
    parts = split_top(m.group(1))
    direction = 'to bottom'
    if parts and not parse_color(split_top(parts[0], ' ')[0]):
        direction, parts = parts[0], parts[1:]
    angle = {'to bottom': 180.0, 'to top': 0.0, 'to right': 90.0, 'to left': 270.0}.get(direction)
    if angle is None:
        dm = re.fullmatch(r'(' + NUMBER + r')deg', direction)
        if not dm:
            return None
        angle = float(dm.group(1))
    stops = []
    for part in parts:
        words = split_top(part, ' ')
        color = parse_color(words[0])
        if color is None:
            return None
        location = None
        if len(words) > 1:
            lm = re.fullmatch(r'(' + NUMBER + r')%?', words[1])
            if not lm:
                return None
            location = float(lm.group(1)) / (100 if words[1].endswith('%') else 1)
            if not words[1].endswith('%') and location != 0:
                return None
        stops.append((color, location))
    return angle, stops


def classify(value):
    color = parse_color(value)
    if color is not None:
        return 'Color', color
    length = parse_length(value)
    if length is not None and value.strip() != '0':
        return 'Length', length
    if re.fullmatch(NUMBER, value):
        return 'Number', float(value)
    m = re.fullmatch(r'(' + NUMBER + r')ms', value)
    if m:
        return 'Duration', float(m.group(1)) / 1000
    m = re.fullmatch(r'(' + NUMBER + r')vh', value)
    if m:
        return 'Viewport', float(m.group(1)) / 100
    m = re.fullmatch(r'cubic-bezier\(\s*(' + NUMBER + r')\s*,\s*(' + NUMBER + r')\s*,\s*(' + NUMBER + r')\s*,\s*(' + NUMBER + r')\s*\)', value)
    if m:
        return 'Curve', tuple(float(m.group(i)) for i in range(1, 5))
    if value.startswith('linear-gradient('):
        gradient = parse_gradient(value)
        if gradient is not None:
            return 'Gradient', gradient
    shadow = parse_shadow(value)
    if shadow is not None:
        return 'Shadow', shadow
    return 'Raw', value


# MARK: - Swift

def swift_name(css_name):
    parts = css_name[len('--cy-'):].split('-')
    out = parts[0]
    for prev, part in zip(parts, parts[1:]):
        if part[:1].isdigit() and prev[-1:].isdigit():
            out += '_' + part
        else:
            out += part[:1].upper() + part[1:]
    return out


def num(value):
    text = f'{value:.6f}'.rstrip('0').rstrip('.')
    if text in ('', '-0'):
        text = '0'
    return text


def swift_color(color):
    r, g, b, a = color
    hex_value = f'0x{r:02X}{g:02X}{b:02X}'
    if a == 1.0:
        return f'CYRGB(hex: {hex_value})'
    return f'CYRGB(hex: {hex_value}, alpha: {num(a)})'


def swift_length(length):
    value, unit = length
    return f'rpx({num(value)})' if unit == 'rpx' else f'px({num(value)})'


def emit_value(kind, value):
    if kind == 'Color':
        return 'CYRGB', swift_color(value), False
    if kind == 'Length':
        return 'CGFloat', swift_length(value), True
    if kind == 'Number':
        return 'CGFloat', num(value), False
    if kind == 'Duration':
        return 'Double', num(value), False
    if kind == 'Viewport':
        return 'CGFloat', num(value), False
    if kind == 'Curve':
        return 'CYMPCurve', 'CYMPCurve({}, {}, {}, {})'.format(*(num(v) for v in value)), False
    if kind == 'Shadow':
        items = []
        for inset, lengths, color in value:
            x, y, blur, spread = (swift_length(l) for l in lengths)
            items.append(f'CYMPShadow(inset: {"true" if inset else "false"}, x: {x}, y: {y}, blur: {blur}, '
                         f'spread: {spread}, color: {swift_color(color)})')
        return '[CYMPShadow]', '[' + ', '.join(items) + ']', True
    if kind == 'Gradient':
        angle, stops = value
        items = []
        for color, location in stops:
            loc = 'nil' if location is None else num(location)
            items.append(f'CYMPGradient.Stop(color: {swift_color(color)}, location: {loc})')
        return 'CYMPGradient', f'CYMPGradient(angle: {num(angle)}, stops: [' + ', '.join(items) + '])', False
    escaped = value.replace('\\', '\\\\').replace('"', '\\"')
    return 'String', f'"{escaped}"', False


PRELUDE = '''import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The mini-program design tokens (`tokens.wxss`, player `page { }` block) as typed Swift constants.
/// The app's design system (`CYDS`, `CYColor`, the Liquid components) reads its values from here (owner 12-11:
/// "consistent with the mini program"). Lengths are computed: `rpx` scales with the screen width, `px` is 1:1.
enum CYMP {
    /// The mini-program canvas is 750 rpx wide whatever the device.
    static let canvasWidth: CGFloat = 750
    /// Width used before a window scene exists (the 375 pt design board of the mini-program).
    static let fallbackScreenWidth: CGFloat = 375

    /// Points per rpx: screen width / 750 (0.5 on a 375 pt phone, 0.52 on 390 pt, 0.5733 on 430 pt).
    static var scale: CGFloat { screenWidth / canvasWidth }

    /// The screen width in points (the shorter side, so landscape and iPad split views keep the phone scale).
    /// Read once from the first window scene and cached; `fallbackScreenWidth` until a scene exists.
    static var screenWidth: CGFloat {
        if cachedScreenWidth > 0 { return cachedScreenWidth }
        #if canImport(UIKit)
        if Thread.isMainThread {
            let width = MainActor.assumeIsolated { () -> CGFloat in
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return 0 }
                let bounds = scene.screen.bounds
                return min(bounds.width, bounds.height)
            }
            if width > 0 {
                cachedScreenWidth = width
                return width
            }
        }
        #endif
        return fallbackScreenWidth
    }

    private static var cachedScreenWidth: CGFloat = 0

    /// `N rpx` in points on this screen.
    static func rpx(_ value: CGFloat) -> CGFloat { value * scale }
    /// `N px` in points (1:1).
    static func px(_ value: CGFloat) -> CGFloat { value }
}

/// A CSS `cubic-bezier()` timing curve.
struct CYMPCurve: Equatable, Sendable {
    let x1: Double
    let y1: Double
    let x2: Double
    let y2: Double

    init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        self.x1 = x1
        self.y1 = y1
        self.x2 = x2
        self.y2 = y2
    }

    /// The curve as a SwiftUI animation of `duration` seconds.
    func animation(duration: Double) -> Animation {
        .timingCurve(x1, y1, x2, y2, duration: duration)
    }
}

/// One CSS `box-shadow` layer, lengths in points.
struct CYMPShadow: Equatable, Sendable {
    let inset: Bool
    let x: CGFloat
    let y: CGFloat
    let blur: CGFloat
    let spread: CGFloat
    let color: CYRGB

    /// SwiftUI `shadow(radius:)` takes a radius; CSS blur is about twice the Gaussian radius.
    var radius: CGFloat { blur / 2 }
}

/// A CSS `linear-gradient()`; `angle` in CSS degrees (180 = top to bottom), `location` nil = evenly spaced.
struct CYMPGradient: Equatable, Sendable {
    struct Stop: Equatable, Sendable {
        let color: CYRGB
        let location: Double?
    }

    let angle: Double
    let stops: [Stop]

    var startPoint: UnitPoint {
        switch angle {
        case 0: return .bottom
        case 90: return .leading
        case 270: return .trailing
        default: return .top
        }
    }

    var endPoint: UnitPoint {
        switch angle {
        case 0: return .top
        case 90: return .trailing
        case 270: return .leading
        default: return .bottom
        }
    }

    var linearGradient: LinearGradient {
        let count = stops.count
        let gradientStops = stops.enumerated().map { index, stop in
            Gradient.Stop(color: stop.color.swiftUIColor,
                          location: CGFloat(stop.location ?? (count > 1 ? Double(index) / Double(count - 1) : 0)))
        }
        return LinearGradient(stops: gradientStops, startPoint: startPoint, endPoint: endPoint)
    }
}
'''


def generate(source_text):
    tokens = declarations(page_block(source_text))
    groups = {kind: [] for kind in KINDS}
    for name in sorted(tokens):
        if name == '--cy-type-scale':
            groups['Number'].append((name, 1.0, tokens[name]))
            continue
        value = resolve(name, tokens)
        kind, parsed = classify(value)
        groups[kind].append((name, parsed, value))
    sha = hashlib.sha256(source_text.encode('utf-8')).hexdigest()
    lines = [
        '// Generated by tools/gen_mp_tokens.py; DO NOT EDIT. Check: python3 tools/check_mp_tokens.py',
        f'// Source: {SOURCE_LABEL}',
        f'// Source SHA256: {sha}',
        f'// {len(tokens)} tokens. Unit rule: pt = rpx x screenWidth / 750 (CYMP.scale); px = pt.',
        PRELUDE,
    ]
    titles = {
        'Color': 'Colours (`CYRGB`; `.swiftUIColor` for SwiftUI).',
        'Length': 'Lengths in points (rpx scaled by `CYMP.scale`, px 1:1).',
        'Number': 'Unitless numbers: line heights, opacities, scales, z-order.',
        'Duration': 'Durations in seconds.',
        'Curve': 'Timing curves.',
        'Shadow': 'Box shadows (`[]` = none).',
        'Gradient': 'Linear gradients.',
        'Viewport': 'Fractions of the screen height (`vh` / 100).',
        'Raw': 'Values with no native equivalent (env(), calc(), fonts, transitions): the resolved CSS text.',
    }
    for kind in KINDS:
        entries = groups[kind]
        if not entries:
            continue
        lines.append('extension CYMP {')
        lines.append(f'    /// {titles[kind]}')
        lines.append(f'    enum {kind} {{')
        for name, parsed, css in entries:
            swift_type, expr, computed = emit_value(kind, parsed)
            ident = swift_name(name)
            css_doc = css.replace('*/', '* /')
            lines.append(f'        /// `{name}: {css_doc}`')
            if computed:
                lines.append(f'        static var {ident}: {swift_type} {{ {expr} }}')
            else:
                lines.append(f'        static let {ident}: {swift_type} = {expr}')
        lines.append('')
        lines.append('        private static func rpx(_ value: CGFloat) -> CGFloat { CYMP.rpx(value) }')
        lines.append('        private static func px(_ value: CGFloat) -> CGFloat { CYMP.px(value) }')
        lines.append('    }')
        lines.append('}')
        lines.append('')
    lines.append('extension CYMP {')
    lines.append('    /// A colour token by its CSS name (`"--cy-color-text-secondary"`), for palettes keyed by token name.')
    lines.append('    static func color(named name: String) -> CYRGB? {')
    lines.append('        switch name {')
    for name, _, _ in groups['Color']:
        lines.append(f'        case "{name}": return Color.{swift_name(name)}')
    lines.append('        default: return nil')
    lines.append('        }')
    lines.append('    }')
    lines.append('}')
    return '\n'.join(lines).rstrip('\n') + '\n', tokens, groups


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--tokens', type=Path, help='tokens.wxss of a chengyin checkout (default: the committed snapshot)')
    parser.add_argument('--stdout', action='store_true', help='print the Swift file instead of writing it')
    args = parser.parse_args(argv)
    source = args.tokens or SNAPSHOT
    text = source.read_text(encoding='utf-8')
    swift, tokens, groups = generate(text)
    if args.stdout:
        sys.stdout.write(swift)
        return 0
    OUTPUT.write_text(swift, encoding='utf-8')
    if args.tokens:
        SNAPSHOT.write_text(text, encoding='utf-8')
    counts = ', '.join(f'{kind.lower()} {len(groups[kind])}' for kind in KINDS if groups[kind])
    print(f'gen_mp_tokens: {len(tokens)} tokens -> {OUTPUT.relative_to(ROOT)} ({counts})')
    return 0


if __name__ == '__main__':
    sys.exit(main())
