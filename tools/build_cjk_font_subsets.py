#!/usr/bin/env python3
"""Build the bundled CJK font subsets (lane cloud-1209 cjk-serif).

iOS ships no Chinese serif and no Chinese hand face, so the 纸本 / 星尘 looks rendered Chinese titles in PingFang
while English used the look's serif. The prototype (chengyin design/prototype-web, src/world/*.css) uses
"Noto Serif SC" for 纸本/星尘 display + body text and "CY WenKai" (LXGW WenKai subset) for the paper story hand.

Character set: 通用规范汉字表 level 1 (tools/fonts/tygf_level1.txt, 3500 characters) + printable ASCII + Latin-1
punctuation + general punctuation + CJK symbols/punctuation + full-width forms + every CJK character used in the
zh-Hans values (and keys) of Resources/*.xcstrings and *.fragment.json, Resources/XmasHuntCatalog.json and
Resources/Story/*.json. Characters outside the subset fall back to the system face per glyph (CoreText cascade).

Usage (sources are the official OFL releases; nothing is downloaded by this script):
    pip install fonttools brotli
    python3 tools/build_cjk_font_subsets.py \
        --noto-regular  noto-cjk/Serif/SubsetOTF/SC/NotoSerifSC-Regular.otf \
        --noto-bold     noto-cjk/Serif/SubsetOTF/SC/NotoSerifSC-Bold.otf \
        --wenkai        LxgwWenKai/fonts/TTF/LXGWWenKai-Regular.ttf

LXGW WenKai's OFL reserves the names 'LXGW' / '霞鹜' for modified versions outside web-font delivery, so the
subset is renamed "CY WenKai" (PostScript CYWenKai-Regular), the same name the prototype gives its web subset.
"""
from __future__ import annotations

import argparse
import glob
import json
import os
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Resources", "Fonts")

RANGES = [
    (0x0020, 0x007E),  # ASCII
    (0x00A0, 0x00FF),  # Latin-1 (¥ · × ÷ « » …)
    (0x2010, 0x206F),  # general punctuation (— – ‘ ’ “ ” … ‧)
    (0x2190, 0x2193),  # arrows ← ↑ → ↓
    (0x2460, 0x2473),  # circled numbers ①–⑳
    (0x25A0, 0x25CF),  # geometric shapes used as bullets
    (0x3000, 0x303F),  # CJK symbols and punctuation 、。「」『』【】〈〉
    (0xFF01, 0xFF5E),  # full-width forms ！（）：；？
    (0xFFE0, 0xFFE6),  # full-width ￥ etc.
]


def is_cjk(ch: str) -> bool:
    cp = ord(ch)
    return (0x3400 <= cp <= 0x4DBF or 0x4E00 <= cp <= 0x9FFF or 0xF900 <= cp <= 0xFAFF
            or 0x20000 <= cp <= 0x3FFFF or 0x3000 <= cp <= 0x303F or 0xFF00 <= cp <= 0xFFEF)


def collect_zh(node, inside_zh: bool, out: set[str]) -> None:
    if isinstance(node, dict):
        for key, value in node.items():
            out.update(c for c in key if is_cjk(c))
            collect_zh(value, inside_zh or key == "zh-Hans", out)
    elif isinstance(node, list):
        for value in node:
            collect_zh(value, inside_zh, out)
    elif isinstance(node, str) and inside_zh:
        out.update(c for c in node if is_cjk(c))


def all_cjk(path: str, out: set[str]) -> None:
    with open(path, encoding="utf-8") as handle:
        out.update(c for c in handle.read() if is_cjk(c))


def character_set() -> tuple[set[str], dict[str, int]]:
    chars: set[str] = set()
    stats: dict[str, int] = {}
    with open(os.path.join(ROOT, "tools", "fonts", "tygf_level1.txt"), encoding="utf-8") as handle:
        level1 = {c for c in handle.read() if is_cjk(c)}
    stats["level1"] = len(level1)
    chars |= level1
    for start, end in RANGES:
        chars.update(chr(cp) for cp in range(start, end + 1))
    catalog: set[str] = set()
    for path in sorted(glob.glob(os.path.join(ROOT, "Resources", "*.xcstrings"))
                       + glob.glob(os.path.join(ROOT, "Resources", "*.fragment.json"))):
        with open(path, encoding="utf-8") as handle:
            collect_zh(json.load(handle), False, catalog)
    content: set[str] = set()
    for path in [os.path.join(ROOT, "Resources", "XmasHuntCatalog.json")] + sorted(
            glob.glob(os.path.join(ROOT, "Resources", "Story", "*.json"))):
        all_cjk(path, content)
    stats["catalog"] = len(catalog)
    stats["content"] = len(content)
    stats["beyond_level1"] = len({c for c in catalog | content if 0x3400 <= ord(c) <= 0x9FFF} - level1)
    chars |= catalog | content
    return chars, stats


def build(source: str, target: str, chars: set[str]) -> None:
    options = subset.Options()
    options.layout_features = ["*"]       # keep locl / vert / palt / kern so punctuation and Latin stay right
    options.name_IDs = ["*"]
    options.name_languages = ["*"]
    options.name_legacy = True
    options.notdef_outline = True
    options.recalc_bounds = True
    options.hinting = False               # iOS renders unhinted; saves ~10–15 %
    options.desubroutinize = False
    font = subset.load_font(source, options)
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=[ord(c) for c in chars])
    subsetter.subset(font)
    subset.save_font(font, target, options)


def rename(path: str, family: str, postscript: str, reserved: list[str]) -> None:
    """OFL §3: a modified version may not keep a Reserved Font Name. Copyright (0) and licence (13/14) stay."""
    font = TTFont(path)
    name = font["name"]
    keep = {0, 7, 8, 9, 10, 11, 12, 13, 14}
    for record in list(name.names):
        if record.nameID in keep:
            continue
        text = record.toUnicode()
        if record.nameID in (1, 4, 16, 18, 21):
            new = family
        elif record.nameID == 3:
            new = f"{postscript};subset"
        elif record.nameID == 6:
            new = postscript
        else:
            new = text
            for word in reserved:
                new = new.replace(word, "CY")
        if new != text:
            if record.langID not in (0x409, 0) and record.nameID in (1, 4, 16, 18, 21):
                name.removeNames(nameID=record.nameID, platformID=record.platformID,
                                 platEncID=record.platEncID, langID=record.langID)
                continue
            record.string = new
    if "CFF " in font:
        cff = font["CFF "].cff
        cff.fontNames = [postscript]
    font.save(path)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--noto-regular", required=True)
    parser.add_argument("--noto-bold", required=True)
    parser.add_argument("--wenkai", required=True)
    args = parser.parse_args()
    chars, stats = character_set()
    print(f"characters: {len(chars)} total; level-1 {stats['level1']}; catalog CJK {stats['catalog']}; "
          f"content CJK {stats['content']}; beyond level 1 {stats['beyond_level1']}")
    os.makedirs(OUT, exist_ok=True)
    outputs = [
        (args.noto_regular, "NotoSerifSC-Regular.otf"),
        (args.noto_bold, "NotoSerifSC-Bold.otf"),
        (args.wenkai, "CYWenKai-Regular.ttf"),
    ]
    for source, filename in outputs:
        target = os.path.join(OUT, filename)
        build(source, target, chars)
        if filename.startswith("CYWenKai"):
            rename(target, "CY WenKai", "CYWenKai-Regular",
                   ["LXGW WenKai", "LXGWWenKai", "LXGW", "霞鹜文楷", "霞鶩文楷", "落霞孤鹜", "落霞孤鶩", "霞鹜", "霞鶩"])
        cmap = TTFont(target).getBestCmap()
        missing = sorted(c for c in chars if ord(c) not in cmap and '一' <= c <= '鿿')
        print(f"{filename}: {os.path.getsize(target) / 1024 / 1024:.2f} MB, {len(cmap)} code points, "
              f"{len(missing)} CJK not in source")
    return 0


if __name__ == "__main__":
    sys.exit(main())
