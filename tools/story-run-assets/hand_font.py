#!/usr/bin/env python3
"""裁剪手写体（马善政楷书，SIL OFL 1.1，没有保留字体名，不用改名）。
用法：python3 tools/story-run-assets/hand_font.py <MaShanZheng-Regular.ttf>
来源：github.com/google/fonts 的 ofl/mashanzheng/。字集：通用规范汉字表一级 3500 字、ASCII、中文标点、全角。"""
import os, sys
from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "CheinUI/Sources/CheinAssets/assets/story-run/fonts/MaShanZheng-Regular.ttf")
level1 = {c for c in open(os.path.join(ROOT, "tools/fonts/tygf_level1.txt"), encoding="utf-8").read() if "\u3400" <= c <= "\u9fff"}
want = {ord(c) for c in level1} | {c for a, b in ((0x20, 0x7E), (0xA0, 0xFF), (0x2010, 0x2060), (0x3000, 0x303F), (0xFF00, 0xFFEF)) for c in range(a, b + 1)}
have = set(TTFont(sys.argv[1]).getBestCmap())
options = subset.Options(layout_features=["*"], name_IDs=["*"], notdef_outline=True, hinting=False)
font = subset.load_font(sys.argv[1], options)
sub = subset.Subsetter(options)
sub.populate(unicodes=want & have)
sub.subset(font)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
subset.save_font(font, OUT, options)
missing = sorted(level1 - {chr(c) for c in have})
print(f"一级字 {len(level1)}，原字体缺 {len(missing)}：{''.join(missing)[:80]}；{os.path.getsize(OUT)} 字节；{TTFont(OUT)['name'].getDebugName(6)}")
