#!/usr/bin/env python3
"""Side-by-side contact sheet for two folders of screenshots (lane maestro-flows).

    python3 tools/compare_shots.py LEFT_DIR RIGHT_DIR [-o OUT_DIR] [--left-label en] [--right-label zh-Hans]
                                   [--strip-lang] [--only PREFIX,...] [--diff] [--threshold 0.5]

Pairs PNG/JPG files by name (searched recursively). Typical uses:
- app en vs app zh-Hans: `--strip-lang` drops the `__<lang>` suffix (`d2-home__en.png` <-> `d2-home__zh-Hans.png`).
- app vs mini-program DevTools shots saved under the same names.
- before vs after runs of the same fixtures: add `--diff` for a pixel diff (needs Pillow).

Writes OUT_DIR/index.html (pairs side by side, unmatched files listed, diff images when asked) and
OUT_DIR/report.json: {"pairs": [...], "missing_right": [...], "missing_left": [...], "diffs": {...}}.
Exit status is 0; with `--fail-on-missing` it is 1 when either side has unmatched shots, and with `--diff`
plus `--fail-on-diff` it is 1 when any pair differs by more than `--threshold` percent of pixels.
"""
import argparse, html, json, os, pathlib, re, sys

EXTS = {'.png', '.jpg', '.jpeg'}
LANG_SUFFIX = re.compile(r'__(en-pseudo|en|zh-Hans|zh)$')


def collect(folder, strip_lang, only):
    shots = {}
    for path in sorted(pathlib.Path(folder).rglob('*')):
        if path.suffix.lower() not in EXTS or not path.is_file():
            continue
        key = path.stem
        if strip_lang:
            key = LANG_SUFFIX.sub('', key)
        if only and not any(key.startswith(p) for p in only):
            continue
        if key in shots:
            print(f'warning: duplicate shot {key} in {folder}: keeping {shots[key]}, ignoring {path}', file=sys.stderr)
            continue
        shots[key] = path
    return shots


def pixel_diff(left, right, out_path):
    from PIL import Image, ImageChops  # optional dependency, only for --diff
    a = Image.open(left).convert('RGB')
    b = Image.open(right).convert('RGB')
    size_note = None
    if a.size != b.size:
        size_note = f'{a.size[0]}x{a.size[1]} vs {b.size[0]}x{b.size[1]}'
        b = b.resize(a.size)
    delta = ImageChops.difference(a, b)
    mask = delta.convert('L').point(lambda v: 255 if v > 16 else 0)
    changed = mask.histogram()[255]
    percent = 100.0 * changed / (a.size[0] * a.size[1])
    overlay = Image.blend(a.convert('L').convert('RGB'), Image.new('RGB', a.size, (255, 255, 255)), 0.6)
    overlay.paste(Image.new('RGB', a.size, (230, 30, 60)), mask=mask)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    overlay.save(out_path)
    return round(percent, 3), size_note


def rel(target, base):
    return pathlib.PurePosixPath(os.path.relpath(target, base)).as_posix()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('left')
    ap.add_argument('right')
    ap.add_argument('-o', '--out', default='artifacts/compare')
    ap.add_argument('--left-label')
    ap.add_argument('--right-label')
    ap.add_argument('--strip-lang', action='store_true', help='pair <name>__<lang> files across languages')
    ap.add_argument('--only', default='', help='comma-separated name prefixes')
    ap.add_argument('--diff', action='store_true', help='pixel diff each pair (Pillow)')
    ap.add_argument('--threshold', type=float, default=0.5, help='percent of changed pixels that counts as different')
    ap.add_argument('--fail-on-missing', action='store_true')
    ap.add_argument('--fail-on-diff', action='store_true')
    args = ap.parse_args()

    only = [p.strip() for p in args.only.split(',') if p.strip()]
    left = collect(args.left, args.strip_lang, only)
    right = collect(args.right, args.strip_lang, only)
    out = pathlib.Path(args.out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    left_label = args.left_label or pathlib.Path(args.left).name
    right_label = args.right_label or pathlib.Path(args.right).name

    pairs = sorted(set(left) & set(right))
    missing_right = sorted(set(left) - set(right))
    missing_left = sorted(set(right) - set(left))
    diffs = {}
    if args.diff:
        try:
            import PIL  # noqa: F401
        except ImportError:
            sys.exit('--diff needs Pillow: python3 -m pip install Pillow')
        for key in pairs:
            percent, size_note = pixel_diff(left[key], right[key], out / 'diff' / f'{key}.png')
            diffs[key] = {'changed_percent': percent, 'different': percent > args.threshold,
                          'size_mismatch': size_note, 'image': f'diff/{key}.png'}

    report = {
        'left': str(pathlib.Path(args.left).resolve()), 'right': str(pathlib.Path(args.right).resolve()),
        'left_label': left_label, 'right_label': right_label,
        'counts': {'left': len(left), 'right': len(right), 'pairs': len(pairs),
                   'missing_right': len(missing_right), 'missing_left': len(missing_left),
                   'different': sum(1 for d in diffs.values() if d['different'])},
        'pairs': [{'name': k, 'left': str(left[k]), 'right': str(right[k])} for k in pairs],
        'missing_right': [{'name': k, 'left': str(left[k])} for k in missing_right],
        'missing_left': [{'name': k, 'right': str(right[k])} for k in missing_left],
        'diffs': diffs,
    }
    (out / 'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    (out / 'index.html').write_text(render(report, left, right, pairs, missing_right, missing_left, diffs, out),
                                    encoding='utf-8')

    c = report['counts']
    print(f"{c['pairs']} pairs, {c['missing_right']} only in {left_label}, {c['missing_left']} only in {right_label}"
          + (f", {c['different']} differ > {args.threshold}%" if args.diff else '') + f' -> {out / "index.html"}')
    failed = (args.fail_on_missing and (missing_left or missing_right)) or (args.fail_on_diff and c['different'])
    return 1 if failed else 0


def render(report, left, right, pairs, missing_right, missing_left, diffs, out):
    e = html.escape
    ll, rl = e(report['left_label']), e(report['right_label'])
    rows = []
    for key in pairs:
        d = diffs.get(key)
        badge = ''
        cells = [f'<figure><img loading="lazy" src="{e(rel(left[key], out))}" alt="{e(key)} {ll}"><figcaption>{ll}</figcaption></figure>',
                 f'<figure><img loading="lazy" src="{e(rel(right[key], out))}" alt="{e(key)} {rl}"><figcaption>{rl}</figcaption></figure>']
        if d:
            cls = 'bad' if d['different'] else 'ok'
            badge = f'<span class="{cls}">{d["changed_percent"]}% changed</span>'
            if d['size_mismatch']:
                badge += f' <span class="bad">size {e(d["size_mismatch"])}</span>'
            cells.append(f'<figure><img loading="lazy" src="{e(d["image"])}" alt="{e(key)} diff"><figcaption>diff</figcaption></figure>')
        rows.append(f'<section data-name="{e(key)}" data-different="{1 if d and d["different"] else 0}">'
                    f'<h2>{e(key)} {badge}</h2><div class="row">{"".join(cells)}</div></section>')

    def missing_list(items, shots, label):
        if not items:
            return ''
        lis = ''.join(f'<li><a href="{e(rel(shots[k], out))}">{e(k)}</a></li>' for k in items)
        return f'<details open><summary>{len(items)} only in {label}</summary><ul>{lis}</ul></details>'

    c = report['counts']
    summary = (f'{c["pairs"]} pairs · {c["missing_right"]} only in {ll} · {c["missing_left"]} only in {rl}'
               + (f' · {c["different"]} different' if diffs else ''))
    return f'''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Shot comparison</title>
<style>
:root {{ --bg:#f6f4ef; --fg:#1d1b18; --muted:#6b665e; --line:#ddd7cc; --ok:#2f7a4f; --bad:#c0392b; }}
@media (prefers-color-scheme: dark) {{ :root {{ --bg:#151412; --fg:#ece8e1; --muted:#a39d93; --line:#34312c; --ok:#6fc28f; --bad:#ff7a6b; }} }}
body {{ margin:0; padding:16px; background:var(--bg); color:var(--fg); font:14px/1.4 -apple-system, system-ui, sans-serif; }}
header {{ position:sticky; top:0; background:var(--bg); padding:8px 0; border-bottom:1px solid var(--line); z-index:1; }}
header input {{ width:min(360px,100%); padding:6px 8px; }}
h1 {{ font-size:18px; margin:0 0 4px; }} h2 {{ font-size:14px; margin:16px 0 6px; word-break:break-all; }}
.row {{ display:flex; gap:12px; overflow-x:auto; }}
figure {{ margin:0; flex:0 0 auto; }} img {{ width:220px; height:auto; border:1px solid var(--line); border-radius:6px; }}
figcaption {{ color:var(--muted); font-size:12px; }}
.ok {{ color:var(--ok); font-weight:400; }} .bad {{ color:var(--bad); font-weight:600; }}
details {{ margin:12px 0; }} ul {{ columns:3 220px; }}
</style></head><body>
<header><h1>{ll} ↔ {rl}</h1><div>{summary}</div>
<label><input id="q" type="search" placeholder="filter by name"></label>
{'<label><input id="d" type="checkbox"> only different</label>' if diffs else ''}</header>
{missing_list(missing_right, left, ll)}{missing_list(missing_left, right, rl)}
{''.join(rows)}
<script>
const q = document.getElementById('q'), d = document.getElementById('d');
function f() {{ const t = q.value.trim(); document.querySelectorAll('section').forEach(s => {{
  s.hidden = (t && !s.dataset.name.includes(t)) || (d && d.checked && s.dataset.different !== '1'); }}); }}
q.addEventListener('input', f); if (d) d.addEventListener('change', f);
</script></body></html>
'''


if __name__ == '__main__':
    sys.exit(main())
